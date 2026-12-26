-- Oracle equivalents of all 10 AdventureWorks2025 OLTP triggers.
-- Run with SQL*Plus as SYSDBA from CDB$ROOT; target database must already
-- contain the schemas, tables, and constraints.
WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK
SET DEFINE OFF
SET SERVEROUTPUT ON

ALTER SESSION SET CONTAINER = FREEPDB1;

-- Definer-rights triggers need direct grants for cross-owner DML.
GRANT INSERT ON PRODUCTION.TRANSACTIONHISTORY TO PURCHASING;
GRANT INSERT ON PRODUCTION.TRANSACTIONHISTORY TO SALES;
GRANT UPDATE ON PERSON.PERSON TO SALES;

ALTER SESSION SET CURRENT_SCHEMA = HUMANRESOURCES;

CREATE OR REPLACE TRIGGER dEmployee
BEFORE INSERT OR UPDATE OR DELETE ON HUMANRESOURCES.EMPLOYEE
FOR EACH ROW
BEGIN
    IF DELETING THEN
        RAISE_APPLICATION_ERROR(
            -20001,
            'Employees cannot be deleted. They can only be marked as not current.'
        );
    END IF;

    -- The source CHECK constraints use BirthDate >= 1930-01-01 and
    -- BirthDate <= DATEADD(year, -18, GETDATE()).
    IF :NEW.BIRTHDATE < DATE '1930-01-01'
       OR :NEW.BIRTHDATE > ADD_MONTHS(SYSDATE, -216) THEN
        RAISE_APPLICATION_ERROR(-20002, 'CK_Employee_BirthDate violated');
    END IF;

    -- The source CHECK constraint uses HireDate >= 1996-07-01 and
    -- HireDate <= DATEADD(day, 1, GETDATE()).
    IF :NEW.HIREDATE < DATE '1996-07-01'
       OR :NEW.HIREDATE > SYSDATE + 1 THEN
        RAISE_APPLICATION_ERROR(-20003, 'CK_Employee_HireDate violated');
    END IF;
END;
/

ALTER SESSION SET CURRENT_SCHEMA = PERSON;

CREATE OR REPLACE TRIGGER iuPerson
FOR INSERT OR UPDATE ON PERSON.PERSON
COMPOUND TRIGGER
    TYPE t_id_table IS TABLE OF NUMBER INDEX BY PLS_INTEGER;
    g_entity_ids t_id_table;
    g_count PLS_INTEGER := 0;

    AFTER EACH ROW IS
    BEGIN
        IF INSERTING
           OR UPDATING('BUSINESSENTITYID')
           OR UPDATING('DEMOGRAPHICS') THEN
            g_count := g_count + 1;
            g_entity_ids(g_count) := :NEW.BUSINESSENTITYID;
        END IF;
    END AFTER EACH ROW;

    AFTER STATEMENT IS
    BEGIN
        FOR i IN 1 .. g_count LOOP
            UPDATE PERSON.PERSON p
               SET p.DEMOGRAPHICS = XMLTYPE(
                   q'~<IndividualSurvey xmlns="http://schemas.microsoft.com/sqlserver/2004/07/adventure-works/IndividualSurvey"><TotalPurchaseYTD>0.00</TotalPurchaseYTD></IndividualSurvey>~'
               )
             WHERE p.BUSINESSENTITYID = g_entity_ids(i)
               AND p.DEMOGRAPHICS IS NULL;

            IF SQL%ROWCOUNT = 0 THEN
                UPDATE PERSON.PERSON p
                   SET p.DEMOGRAPHICS = XMLQuery(
                       q'~declare namespace aw="http://schemas.microsoft.com/sqlserver/2004/07/adventure-works/IndividualSurvey";
                           let $r := $d/aw:IndividualSurvey
                           return element {node-name($r)} {
                               $r/@*,
                               element {QName("http://schemas.microsoft.com/sqlserver/2004/07/adventure-works/IndividualSurvey", "TotalPurchaseYTD")} {"0.00"},
                               $r/node()
                           }~'
                       PASSING p.DEMOGRAPHICS AS "d"
                       RETURNING CONTENT
                   )
                 WHERE p.BUSINESSENTITYID = g_entity_ids(i)
                   AND XMLExists(
                       q'~declare namespace aw="http://schemas.microsoft.com/sqlserver/2004/07/adventure-works/IndividualSurvey";
                           $d/aw:IndividualSurvey[not(aw:TotalPurchaseYTD)]~'
                       PASSING p.DEMOGRAPHICS AS "d"
                   );
            END IF;
        END LOOP;
    END AFTER STATEMENT;
END iuPerson;
/

ALTER SESSION SET CURRENT_SCHEMA = PRODUCTION;

CREATE OR REPLACE TRIGGER iWorkOrder
AFTER INSERT ON PRODUCTION.WORKORDER
FOR EACH ROW
BEGIN
    INSERT INTO PRODUCTION.TRANSACTIONHISTORY (
        PRODUCTID,
        REFERENCEORDERID,
        TRANSACTIONTYPE,
        TRANSACTIONDATE,
        QUANTITY,
        ACTUALCOST
    ) VALUES (
        :NEW.PRODUCTID,
        :NEW.WORKORDERID,
        'W',
        SYSTIMESTAMP,
        :NEW.ORDERQTY,
        0
    );
END;
/

CREATE OR REPLACE TRIGGER uWorkOrder
AFTER UPDATE ON PRODUCTION.WORKORDER
FOR EACH ROW
BEGIN
    IF UPDATING('PRODUCTID') OR UPDATING('ORDERQTY') THEN
        INSERT INTO PRODUCTION.TRANSACTIONHISTORY (
            PRODUCTID,
            REFERENCEORDERID,
            TRANSACTIONTYPE,
            TRANSACTIONDATE,
            QUANTITY,
            ACTUALCOST
        ) VALUES (
            :NEW.PRODUCTID,
            :NEW.WORKORDERID,
            'W',
            SYSTIMESTAMP,
            :NEW.ORDERQTY,
            0
        );
    END IF;
END;
/

ALTER SESSION SET CURRENT_SCHEMA = PURCHASING;

CREATE OR REPLACE TRIGGER dVendor
BEFORE DELETE ON PURCHASING.VENDOR
FOR EACH ROW
BEGIN
    RAISE_APPLICATION_ERROR(
        -20004,
        'Vendors cannot be deleted. They can only be marked as not active.'
    );
END;
/

CREATE OR REPLACE TRIGGER iPurchaseOrderDetail
FOR INSERT ON PURCHASING.PURCHASEORDERDETAIL
COMPOUND TRIGGER
    TYPE t_number_table IS TABLE OF NUMBER INDEX BY PLS_INTEGER;
    TYPE t_timestamp_table IS TABLE OF TIMESTAMP INDEX BY PLS_INTEGER;
    TYPE t_order_map IS TABLE OF NUMBER INDEX BY VARCHAR2(40);

    g_product_ids t_number_table;
    g_order_ids t_number_table;
    g_line_ids t_number_table;
    g_quantities t_number_table;
    g_costs t_number_table;
    g_transaction_dates t_timestamp_table;
    g_transaction_count PLS_INTEGER := 0;
    g_orders t_order_map;

    AFTER EACH ROW IS
        v_key VARCHAR2(40);
    BEGIN
        g_transaction_count := g_transaction_count + 1;
        g_product_ids(g_transaction_count) := :NEW.PRODUCTID;
        g_order_ids(g_transaction_count) := :NEW.PURCHASEORDERID;
        g_line_ids(g_transaction_count) := :NEW.PURCHASEORDERDETAILID;
        g_quantities(g_transaction_count) := :NEW.ORDERQTY;
        g_costs(g_transaction_count) := :NEW.UNITPRICE;
        g_transaction_dates(g_transaction_count) := SYSTIMESTAMP;

        v_key := TO_CHAR(:NEW.PURCHASEORDERID, 'TM9');
        g_orders(v_key) := :NEW.PURCHASEORDERID;
    END AFTER EACH ROW;

    AFTER STATEMENT IS
        v_key VARCHAR2(40);
    BEGIN
        IF g_transaction_count > 0 THEN
            FORALL i IN 1 .. g_transaction_count
                INSERT INTO PRODUCTION.TRANSACTIONHISTORY (
                    PRODUCTID,
                    REFERENCEORDERID,
                    REFERENCEORDERLINEID,
                    TRANSACTIONTYPE,
                    TRANSACTIONDATE,
                    QUANTITY,
                    ACTUALCOST
                ) VALUES (
                    g_product_ids(i),
                    g_order_ids(i),
                    g_line_ids(i),
                    'P',
                    g_transaction_dates(i),
                    g_quantities(i),
                    g_costs(i)
                );
        END IF;

        v_key := g_orders.FIRST;
        WHILE v_key IS NOT NULL LOOP
            UPDATE PURCHASING.PURCHASEORDERHEADER h
               SET h.SUBTOTAL = (
                   SELECT SUM(d.LINETOTAL)
                     FROM PURCHASING.PURCHASEORDERDETAIL d
                    WHERE d.PURCHASEORDERID = h.PURCHASEORDERID
               )
             WHERE h.PURCHASEORDERID = g_orders(v_key);
            v_key := g_orders.NEXT(v_key);
        END LOOP;
    END AFTER STATEMENT;
END iPurchaseOrderDetail;
/

CREATE OR REPLACE TRIGGER uPurchaseOrderDetail
FOR UPDATE ON PURCHASING.PURCHASEORDERDETAIL
COMPOUND TRIGGER
    TYPE t_number_table IS TABLE OF NUMBER INDEX BY PLS_INTEGER;
    TYPE t_timestamp_table IS TABLE OF TIMESTAMP INDEX BY PLS_INTEGER;
    TYPE t_order_map IS TABLE OF NUMBER INDEX BY VARCHAR2(40);
    TYPE t_line_map IS TABLE OF NUMBER INDEX BY VARCHAR2(80);

    g_product_ids t_number_table;
    g_order_ids t_number_table;
    g_line_ids t_number_table;
    g_quantities t_number_table;
    g_costs t_number_table;
    g_transaction_dates t_timestamp_table;
    g_transaction_count PLS_INTEGER := 0;
    g_orders t_order_map;
    g_modified_lines t_line_map;
    g_modified_count PLS_INTEGER := 0;

    AFTER EACH ROW IS
        v_key VARCHAR2(40);
        v_line_key VARCHAR2(80);
    BEGIN
        IF UPDATING('PRODUCTID') OR UPDATING('ORDERQTY') OR UPDATING('UNITPRICE') THEN
            g_transaction_count := g_transaction_count + 1;
            g_product_ids(g_transaction_count) := :NEW.PRODUCTID;
            g_order_ids(g_transaction_count) := :NEW.PURCHASEORDERID;
            g_line_ids(g_transaction_count) := :NEW.PURCHASEORDERDETAILID;
            g_quantities(g_transaction_count) := :NEW.ORDERQTY;
            g_costs(g_transaction_count) := :NEW.UNITPRICE;
            g_transaction_dates(g_transaction_count) := SYSTIMESTAMP;

            v_key := TO_CHAR(:NEW.PURCHASEORDERID, 'TM9');
            g_orders(v_key) := :NEW.PURCHASEORDERID;

            g_modified_count := g_modified_count + 1;
            v_line_key := TO_CHAR(:NEW.PURCHASEORDERID, 'TM9') || ':' ||
                          TO_CHAR(:NEW.PURCHASEORDERDETAILID, 'TM9');
            g_modified_lines(v_line_key) := :NEW.PURCHASEORDERDETAILID;
        END IF;
    END AFTER EACH ROW;

    AFTER STATEMENT IS
        v_key VARCHAR2(40);
        v_line_key VARCHAR2(80);
        v_multiplier PLS_INTEGER;
    BEGIN
        -- The source UPDATE trigger joins inserted to all detail rows by
        -- PurchaseOrderID alone. Keep its resulting per-order audit multiplicity.
        IF g_transaction_count > 0 THEN
            FOR i IN 1 .. g_transaction_count LOOP
                SELECT COUNT(*)
                  INTO v_multiplier
                  FROM PURCHASING.PURCHASEORDERDETAIL d
                 WHERE d.PURCHASEORDERID = g_order_ids(i);

                FOR j IN 1 .. v_multiplier LOOP
                    INSERT INTO PRODUCTION.TRANSACTIONHISTORY (
                        PRODUCTID,
                        REFERENCEORDERID,
                        REFERENCEORDERLINEID,
                        TRANSACTIONTYPE,
                        TRANSACTIONDATE,
                        QUANTITY,
                        ACTUALCOST
                    ) VALUES (
                        g_product_ids(i),
                        g_order_ids(i),
                        g_line_ids(i),
                        'P',
                        g_transaction_dates(i),
                        g_quantities(i),
                        g_costs(i)
                    );
                END LOOP;
            END LOOP;
        END IF;

        v_key := g_orders.FIRST;
        WHILE v_key IS NOT NULL LOOP
            UPDATE PURCHASING.PURCHASEORDERHEADER h
               SET h.SUBTOTAL = (
                   SELECT SUM(d.LINETOTAL)
                     FROM PURCHASING.PURCHASEORDERDETAIL d
                    WHERE d.PURCHASEORDERID = h.PURCHASEORDERID
               )
             WHERE h.PURCHASEORDERID = g_orders(v_key);
            v_key := g_orders.NEXT(v_key);
        END LOOP;

        v_line_key := g_modified_lines.FIRST;
        WHILE v_line_key IS NOT NULL LOOP
            UPDATE PURCHASING.PURCHASEORDERDETAIL d
               SET d.MODIFIEDDATE = SYSTIMESTAMP
             WHERE d.PURCHASEORDERID = g_orders(
                       SUBSTR(v_line_key, 1, INSTR(v_line_key, ':') - 1)
                   )
               AND d.PURCHASEORDERDETAILID = g_modified_lines(v_line_key);
            v_line_key := g_modified_lines.NEXT(v_line_key);
        END LOOP;
    END AFTER STATEMENT;
END uPurchaseOrderDetail;
/

CREATE OR REPLACE TRIGGER uPurchaseOrderHeader
FOR UPDATE ON PURCHASING.PURCHASEORDERHEADER
COMPOUND TRIGGER
    BEFORE EACH ROW IS
    BEGIN
        IF NOT UPDATING('STATUS') THEN
            :NEW.REVISIONNUMBER := :OLD.REVISIONNUMBER + 1;
        END IF;
    END BEFORE EACH ROW;
END uPurchaseOrderHeader;
/

ALTER SESSION SET CURRENT_SCHEMA = SALES;

CREATE OR REPLACE TRIGGER iduSalesOrderDetail
FOR INSERT OR UPDATE OR DELETE ON SALES.SALESORDERDETAIL
COMPOUND TRIGGER
    TYPE t_number_table IS TABLE OF NUMBER INDEX BY PLS_INTEGER;
    TYPE t_timestamp_table IS TABLE OF TIMESTAMP INDEX BY PLS_INTEGER;
    TYPE t_num_map IS TABLE OF NUMBER INDEX BY VARCHAR2(40);

    g_product_ids t_number_table;
    g_order_ids t_number_table;
    g_line_ids t_number_table;
    g_quantities t_number_table;
    g_costs t_number_table;
    g_transaction_dates t_timestamp_table;
    g_transaction_count PLS_INTEGER := 0;
    g_orders t_num_map;
    g_person_ids t_num_map;
    g_person_deltas t_num_map;

    PROCEDURE add_person_delta(p_person_id NUMBER, p_delta NUMBER) IS
        v_key VARCHAR2(40);
    BEGIN
        IF p_person_id IS NOT NULL THEN
            v_key := TO_CHAR(p_person_id, 'TM9');
            g_person_ids(v_key) := p_person_id;
            IF g_person_deltas.EXISTS(v_key) THEN
                g_person_deltas(v_key) := g_person_deltas(v_key) + p_delta;
            ELSE
                g_person_deltas(v_key) := p_delta;
            END IF;
        END IF;
    END add_person_delta;

    AFTER EACH ROW IS
        v_person_id NUMBER;
        v_key VARCHAR2(40);
        v_amount NUMBER;
    BEGIN
        IF INSERTING OR UPDATING THEN
            v_key := TO_CHAR(:NEW.SALESORDERID, 'TM9');
            g_orders(v_key) := :NEW.SALESORDERID;
        END IF;

        IF INSERTING OR UPDATING('PRODUCTID')
           OR UPDATING('ORDERQTY')
           OR UPDATING('UNITPRICE')
           OR UPDATING('UNITPRICEDISCOUNT') THEN
            g_transaction_count := g_transaction_count + 1;
            g_product_ids(g_transaction_count) := :NEW.PRODUCTID;
            g_order_ids(g_transaction_count) := :NEW.SALESORDERID;
            g_line_ids(g_transaction_count) := :NEW.SALESORDERDETAILID;
            g_quantities(g_transaction_count) := :NEW.ORDERQTY;
            g_costs(g_transaction_count) := :NEW.UNITPRICE;
            g_transaction_dates(g_transaction_count) := SYSTIMESTAMP;

            BEGIN
                SELECT c.PERSONID
                  INTO v_person_id
                  FROM SALES.SALESORDERHEADER h
                  JOIN SALES.CUSTOMER c ON c.CUSTOMERID = h.CUSTOMERID
                 WHERE h.SALESORDERID = :NEW.SALESORDERID;
            EXCEPTION
                WHEN NO_DATA_FOUND THEN
                    v_person_id := NULL;
            END;

            v_amount := :NEW.ORDERQTY * :NEW.UNITPRICE *
                        (1 - :NEW.UNITPRICEDISCOUNT);
            add_person_delta(v_person_id, v_amount);
        END IF;

        IF UPDATING OR DELETING THEN
            BEGIN
                SELECT c.PERSONID
                  INTO v_person_id
                  FROM SALES.SALESORDERHEADER h
                  JOIN SALES.CUSTOMER c ON c.CUSTOMERID = h.CUSTOMERID
                 WHERE h.SALESORDERID = :OLD.SALESORDERID;
            EXCEPTION
                WHEN NO_DATA_FOUND THEN
                    v_person_id := NULL;
            END;

            v_amount := :OLD.ORDERQTY * :OLD.UNITPRICE *
                        (1 - :OLD.UNITPRICEDISCOUNT);
            add_person_delta(v_person_id, -v_amount);
        END IF;
    END AFTER EACH ROW;

    AFTER STATEMENT IS
        v_key VARCHAR2(40);
    BEGIN
        IF g_transaction_count > 0 THEN
            FORALL i IN 1 .. g_transaction_count
                INSERT INTO PRODUCTION.TRANSACTIONHISTORY (
                    PRODUCTID,
                    REFERENCEORDERID,
                    REFERENCEORDERLINEID,
                    TRANSACTIONTYPE,
                    TRANSACTIONDATE,
                    QUANTITY,
                    ACTUALCOST
                ) VALUES (
                    g_product_ids(i),
                    g_order_ids(i),
                    g_line_ids(i),
                    'S',
                    g_transaction_dates(i),
                    g_quantities(i),
                    g_costs(i)
                );
        END IF;

        v_key := g_orders.FIRST;
        WHILE v_key IS NOT NULL LOOP
            UPDATE SALES.SALESORDERHEADER h
               SET h.SUBTOTAL = (
                   SELECT SUM(d.LINETOTAL)
                     FROM SALES.SALESORDERDETAIL d
                    WHERE d.SALESORDERID = h.SALESORDERID
               )
             WHERE h.SALESORDERID = g_orders(v_key);
            v_key := g_orders.NEXT(v_key);
        END LOOP;

        v_key := g_person_deltas.FIRST;
        WHILE v_key IS NOT NULL LOOP
            UPDATE PERSON.PERSON p
               SET p.DEMOGRAPHICS = XMLQuery(
                   q'~declare namespace aw="http://schemas.microsoft.com/sqlserver/2004/07/adventure-works/IndividualSurvey";
                       declare namespace xs="http://www.w3.org/2001/XMLSchema";
                       let $r := $d/aw:IndividualSurvey
                       return element {node-name($r)} {
                           $r/@*,
                           for $n in $r/node()
                           return
                               if ($n/self::aw:TotalPurchaseYTD and $n is $r/aw:TotalPurchaseYTD[1])
                               then element {node-name($n)} {
                                   $n/@*,
                                   xs:decimal(data($n)) + xs:decimal($delta)
                               }
                               else $n
                       }~'
                   PASSING p.DEMOGRAPHICS AS "d",
                           g_person_deltas(v_key) AS "delta"
                   RETURNING CONTENT
               )
             WHERE p.BUSINESSENTITYID = g_person_ids(v_key)
               AND XMLExists(
                   q'~declare namespace aw="http://schemas.microsoft.com/sqlserver/2004/07/adventure-works/IndividualSurvey";
                       $d/aw:IndividualSurvey/aw:TotalPurchaseYTD~'
                   PASSING p.DEMOGRAPHICS AS "d"
               );
            v_key := g_person_deltas.NEXT(v_key);
        END LOOP;
    END AFTER STATEMENT;
END iduSalesOrderDetail;
/

CREATE OR REPLACE TRIGGER uSalesOrderHeader
FOR UPDATE ON SALES.SALESORDERHEADER
COMPOUND TRIGGER
    TYPE t_num_map IS TABLE OF NUMBER INDEX BY VARCHAR2(40);
    g_salespeople t_num_map;
    g_territories t_num_map;

    BEFORE EACH ROW IS
    BEGIN
        IF NOT UPDATING('STATUS') THEN
            :NEW.REVISIONNUMBER := :OLD.REVISIONNUMBER + 1;
        END IF;
    END BEFORE EACH ROW;

    AFTER EACH ROW IS
        v_key VARCHAR2(40);
    BEGIN
        IF UPDATING('SUBTOTAL')
           AND :NEW.ORDERDATE BETWEEN TIMESTAMP '2003-07-01 00:00:00'
                                  AND TIMESTAMP '2004-06-30 23:59:59.997' THEN
            IF :NEW.SALESPERSONID IS NOT NULL THEN
                v_key := TO_CHAR(:NEW.SALESPERSONID, 'TM9');
                g_salespeople(v_key) := :NEW.SALESPERSONID;
            END IF;
            IF :NEW.TERRITORYID IS NOT NULL THEN
                v_key := TO_CHAR(:NEW.TERRITORYID, 'TM9');
                g_territories(v_key) := :NEW.TERRITORYID;
            END IF;
        END IF;
    END AFTER EACH ROW;

    AFTER STATEMENT IS
        v_key VARCHAR2(40);
    BEGIN
        v_key := g_salespeople.FIRST;
        WHILE v_key IS NOT NULL LOOP
            UPDATE SALES.SALESPERSON sp
               SET sp.SALESYTD = (
                   SELECT SUM(h.SUBTOTAL)
                     FROM SALES.SALESORDERHEADER h
                    WHERE h.SALESPERSONID = sp.BUSINESSENTITYID
                      AND h.STATUS = 5
                      AND h.ORDERDATE BETWEEN TIMESTAMP '2003-07-01 00:00:00'
                                          AND TIMESTAMP '2004-06-30 23:59:59.997'
               )
             WHERE sp.BUSINESSENTITYID = g_salespeople(v_key);
            v_key := g_salespeople.NEXT(v_key);
        END LOOP;

        v_key := g_territories.FIRST;
        WHILE v_key IS NOT NULL LOOP
            UPDATE SALES.SALESTERRITORY st
               SET st.SALESYTD = (
                   SELECT SUM(h.SUBTOTAL)
                     FROM SALES.SALESORDERHEADER h
                    WHERE h.TERRITORYID = st.TERRITORYID
                      AND h.STATUS = 5
                      AND h.ORDERDATE BETWEEN TIMESTAMP '2003-07-01 00:00:00'
                                          AND TIMESTAMP '2004-06-30 23:59:59.997'
               )
             WHERE st.TERRITORYID = g_territories(v_key);
            v_key := g_territories.NEXT(v_key);
        END LOOP;
    END AFTER STATEMENT;
END uSalesOrderHeader;
/

DECLARE
    v_count PLS_INTEGER;
BEGIN
    SELECT COUNT(*)
      INTO v_count
      FROM DBA_TRIGGERS
     WHERE TABLE_OWNER IN (
               'HUMANRESOURCES', 'PERSON', 'PRODUCTION', 'PURCHASING', 'SALES'
           )
       AND TRIGGER_NAME IN (
               'DEMPLOYEE', 'IUPERSON', 'IWORKORDER', 'UWORKORDER',
               'DVENDOR', 'IPURCHASEORDERDETAIL', 'UPURCHASEORDERDETAIL',
               'UPURCHASEORDERHEADER', 'IDUSALESORDERDETAIL',
               'USALESORDERHEADER'
           )
       AND STATUS = 'ENABLED';
    IF v_count <> 10 THEN
        RAISE_APPLICATION_ERROR(-20010, 'Expected all 10 OLTP triggers to be enabled');
    END IF;

    SELECT COUNT(*)
      INTO v_count
      FROM DBA_ERRORS
     WHERE TYPE = 'TRIGGER'
       AND NAME IN (
               'DEMPLOYEE', 'IUPERSON', 'IWORKORDER', 'UWORKORDER',
               'DVENDOR', 'IPURCHASEORDERDETAIL', 'UPURCHASEORDERDETAIL',
               'UPURCHASEORDERHEADER', 'IDUSALESORDERDETAIL',
               'USALESORDERHEADER'
           )
       AND OWNER IN (
               'HUMANRESOURCES', 'PERSON', 'PRODUCTION', 'PURCHASING', 'SALES'
           );
    IF v_count <> 0 THEN
        RAISE_APPLICATION_ERROR(-20011, 'One or more OLTP triggers did not compile');
    END IF;
END;
/

ALTER SESSION SET CURRENT_SCHEMA = SYS;
