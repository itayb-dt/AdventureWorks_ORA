-- Generate synthetic 2026 sales orders after the base data, constraints, and indexes exist.
-- Run from SQL*Plus or SQLcl connected to the target PDB:
--   @scripts/oracle/08_generate_sales_orders.sql 333333 333333 333334
-- Arguments are header counts for October, November, and December respectively.
-- Existing complete orders are retained, allowing a month to be extended to the requested count.
-- Generated dates, quantities, and prices are demo data, not additional Microsoft source rows.
-- Run while the demo database has no concurrent writers.
SET SERVEROUTPUT ON SIZE UNLIMITED
SET FEEDBACK ON
SET VERIFY OFF
SET DEFINE ON
WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK

DECLARE
  c_october_orders CONSTANT PLS_INTEGER := &1;
  c_november_orders CONSTANT PLS_INTEGER := &2;
  c_december_orders CONSTANT PLS_INTEGER := &3;
  c_lines_per_order CONSTANT PLS_INTEGER := 4;
  c_special_offer_id CONSTANT PLS_INTEGER := 1;

  PROCEDURE ensure_monthly_partitions IS
    l_partitioned all_tables.partitioned%TYPE;
    l_partitioning_type all_part_tables.partitioning_type%TYPE;
    l_interval all_part_tables.interval%TYPE;
    l_reference_constraint all_part_tables.ref_ptn_constraint_name%TYPE;
    l_count PLS_INTEGER;
  BEGIN
    SELECT partitioned
      INTO l_partitioned
      FROM all_tables
     WHERE owner = 'SALES'
       AND table_name = 'SALESORDERHEADER';

    IF l_partitioned = 'NO' THEN
      EXECUTE IMMEDIATE q'[
        ALTER TABLE SALES.SALESORDERHEADER
        MODIFY PARTITION BY RANGE (ORDERDATE)
        INTERVAL (NUMTOYMINTERVAL(1, 'MONTH'))
        (
          PARTITION P_HISTORY VALUES LESS THAN (TIMESTAMP '2026-10-01 00:00:00')
        )
        UPDATE INDEXES
      ]';
    END IF;

    SELECT partitioning_type, interval
      INTO l_partitioning_type, l_interval
      FROM all_part_tables
     WHERE owner = 'SALES'
       AND table_name = 'SALESORDERHEADER';

    IF l_partitioning_type <> 'RANGE' OR l_interval IS NULL THEN
      RAISE_APPLICATION_ERROR(-20201, 'SALESORDERHEADER must use monthly interval range partitioning.');
    END IF;

    SELECT COUNT(*)
      INTO l_count
      FROM all_tab_partitions
     WHERE table_owner = 'SALES'
       AND table_name = 'SALESORDERHEADER'
       AND partition_name = 'P_HISTORY';

    IF l_count <> 1 THEN
      RAISE_APPLICATION_ERROR(-20202, 'Expected the P_HISTORY partition on SALESORDERHEADER.');
    END IF;

    SELECT partitioned
      INTO l_partitioned
      FROM all_tables
     WHERE owner = 'SALES'
       AND table_name = 'SALESORDERDETAIL';

    IF l_partitioned = 'NO' THEN
      EXECUTE IMMEDIATE
        'ALTER TABLE SALES.SALESORDERDETAIL ' ||
        'MODIFY PARTITION BY REFERENCE (FK_SALESORDERDETAIL_S_76C6C1DB) UPDATE INDEXES';
    END IF;

    SELECT partitioning_type, ref_ptn_constraint_name
      INTO l_partitioning_type, l_reference_constraint
      FROM all_part_tables
     WHERE owner = 'SALES'
       AND table_name = 'SALESORDERDETAIL';

    IF l_partitioning_type <> 'REFERENCE'
       OR l_reference_constraint <> 'FK_SALESORDERDETAIL_S_76C6C1DB' THEN
      RAISE_APPLICATION_ERROR(-20203, 'SALESORDERDETAIL must be reference-partitioned by its order foreign key.');
    END IF;
  END ensure_monthly_partitions;

  PROCEDURE generate_month(
    p_month_start IN TIMESTAMP,
    p_days_in_month IN PLS_INTEGER,
    p_order_count IN PLS_INTEGER,
    p_period_code IN VARCHAR2
  ) IS
    l_prefix VARCHAR2(20);
    l_existing_headers PLS_INTEGER;
    l_existing_details PLS_INTEGER;
    l_existing_order_num PLS_INTEGER;
    l_first_order_id NUMBER;
    l_customer_count PLS_INTEGER;
    l_address_count PLS_INTEGER;
    l_ship_method_count PLS_INTEGER;
    l_product_count PLS_INTEGER;
    l_inserted_rows PLS_INTEGER;
    l_remaining_orders PLS_INTEGER;
  BEGIN
    IF p_order_count <= 0 OR p_order_count > 99999999 THEN
      RAISE_APPLICATION_ERROR(-20204, 'Each monthly order count must be between 1 and 99,999,999.');
    END IF;

    l_prefix := 'AWGEN-' || p_period_code || '-';

    LOCK TABLE SALES.SALESORDERHEADER IN EXCLUSIVE MODE;

    SELECT COUNT(*)
      INTO l_existing_headers
      FROM SALES.SALESORDERHEADER
     WHERE PurchaseOrderNumber LIKE l_prefix || '%';

    SELECT NVL(MAX(TO_NUMBER(SUBSTR(PurchaseOrderNumber, LENGTH(l_prefix) + 1))), 0)
      INTO l_existing_order_num
      FROM SALES.SALESORDERHEADER
     WHERE PurchaseOrderNumber LIKE l_prefix || '%';

    SELECT COUNT(*)
      INTO l_existing_details
      FROM SALES.SALESORDERDETAIL d
      JOIN SALES.SALESORDERHEADER h ON h.SalesOrderID = d.SalesOrderID
     WHERE h.PurchaseOrderNumber LIKE l_prefix || '%';

    IF l_existing_headers > p_order_count THEN
      RAISE_APPLICATION_ERROR(-20205, p_period_code || ' already has more orders than requested.');
    ELSIF l_existing_order_num <> l_existing_headers THEN
      RAISE_APPLICATION_ERROR(-20205, p_period_code || ' has a gap in its generated order sequence.');
    ELSIF l_existing_headers = p_order_count
       AND l_existing_details = p_order_count * c_lines_per_order THEN
      DBMS_OUTPUT.PUT_LINE(p_period_code || ': already complete; skipped.');
      RETURN;
    ELSIF l_existing_details <> l_existing_headers * c_lines_per_order THEN
      RAISE_APPLICATION_ERROR(
        -20205,
        p_period_code || ' has an incomplete order or detail batch. ' ||
        'Remove only its AWGEN-' || p_period_code || '- orders before retrying.'
      );
    END IF;

    l_remaining_orders := p_order_count - l_existing_headers;
    IF l_remaining_orders = 0 THEN
      RAISE_APPLICATION_ERROR(-20205, p_period_code || ' has an inconsistent generated batch.');
    END IF;

    SELECT COUNT(*) INTO l_customer_count FROM SALES.CUSTOMER;
    IF l_customer_count = 0 THEN
      RAISE_APPLICATION_ERROR(-20206, 'SALES.CUSTOMER is empty.');
    END IF;
    SELECT COUNT(*) INTO l_address_count FROM PERSON.ADDRESS;
    IF l_address_count = 0 THEN
      RAISE_APPLICATION_ERROR(-20207, 'PERSON.ADDRESS is empty.');
    END IF;
    SELECT COUNT(*) INTO l_ship_method_count FROM PURCHASING.SHIPMETHOD;
    IF l_ship_method_count = 0 THEN
      RAISE_APPLICATION_ERROR(-20208, 'PURCHASING.SHIPMETHOD is empty.');
    END IF;
    SELECT COUNT(*)
      INTO l_product_count
      FROM SALES.SPECIALOFFERPRODUCT sop
      JOIN PRODUCTION.PRODUCT p ON p.ProductID = sop.ProductID
     WHERE sop.SpecialOfferID = c_special_offer_id
       AND p.ListPrice > 0;
    IF l_product_count = 0 THEN
      RAISE_APPLICATION_ERROR(-20209, 'No priced products exist for the selected special offer.');
    END IF;

    SELECT NVL(MAX(SalesOrderID), 0) + 1
      INTO l_first_order_id
      FROM SALES.SALESORDERHEADER;

    INSERT INTO SALES.SALESORDERHEADER (
      SalesOrderID,
      RevisionNumber,
      OrderDate,
      DueDate,
      Status,
      OnlineOrderFlag,
      PurchaseOrderNumber,
      CustomerID,
      TerritoryID,
      BillToAddressID,
      ShipToAddressID,
      ShipMethodID,
      SubTotal,
      TaxAmt,
      Freight
    )
    WITH order_numbers AS (
      SELECT l_existing_headers + LEVEL AS order_num
        FROM dual
      CONNECT BY LEVEL <= l_remaining_orders
    ),
    line_numbers AS (
      SELECT LEVEL AS line_num
        FROM dual
      CONNECT BY LEVEL <= c_lines_per_order
    ),
    -- Materialize small lookups and use fixed counts to keep modulo joins hashable.
    customers AS (
      SELECT /*+ MATERIALIZE */
             CustomerID,
             TerritoryID,
             ROW_NUMBER() OVER (ORDER BY CustomerID) AS row_num
        FROM SALES.CUSTOMER
    ),
    addresses AS (
      SELECT /*+ MATERIALIZE */
             AddressID,
             ROW_NUMBER() OVER (ORDER BY AddressID) AS row_num
        FROM PERSON.ADDRESS
    ),
    ship_methods AS (
      SELECT /*+ MATERIALIZE */
             ShipMethodID,
             ROW_NUMBER() OVER (ORDER BY ShipMethodID) AS row_num
        FROM PURCHASING.SHIPMETHOD
    ),
    products AS (
      SELECT /*+ MATERIALIZE */
             sop.SpecialOfferID,
             sop.ProductID,
             p.ListPrice,
             so.DiscountPct,
             ROW_NUMBER() OVER (ORDER BY sop.ProductID) AS row_num
        FROM SALES.SPECIALOFFERPRODUCT sop
        JOIN PRODUCTION.PRODUCT p ON p.ProductID = sop.ProductID
        JOIN SALES.SPECIALOFFER so ON so.SpecialOfferID = sop.SpecialOfferID
       WHERE sop.SpecialOfferID = c_special_offer_id
         AND p.ListPrice > 0
    ),
    order_lines AS (
      SELECT /*+ USE_HASH(p) */
             n.order_num,
             p.ListPrice,
             p.DiscountPct,
             MOD(n.order_num + l.line_num, 5) + 1 AS order_qty
        FROM order_numbers n
        CROSS JOIN line_numbers l
        JOIN products p
          ON p.row_num = MOD(
               (n.order_num - 1) * c_lines_per_order + l.line_num - 1,
               l_product_count
             ) + 1
    ),
    order_totals AS (
      SELECT order_num,
             ROUND(SUM(ListPrice * (1 - DiscountPct) * order_qty), 4) AS subtotal
        FROM order_lines
       GROUP BY order_num
    ),
    order_dates AS (
      SELECT n.order_num,
             CAST(
               p_month_start +
               NUMTODSINTERVAL(
                 MOD((n.order_num - 1) * 7919, p_days_in_month * 86400),
                 'SECOND'
               )
               AS TIMESTAMP(3)
             ) AS order_date
        FROM order_numbers n
    )
    SELECT /*+ USE_HASH(c bill ship sm) */
           l_first_order_id + d.order_num - l_existing_headers - 1,
           0,
           d.order_date,
           d.order_date + INTERVAL '7' DAY,
           1,
           1,
           l_prefix || LPAD(d.order_num, 8, '0'),
           c.CustomerID,
           c.TerritoryID,
           bill.AddressID,
           ship.AddressID,
           sm.ShipMethodID,
           totals.subtotal,
           ROUND(totals.subtotal * 0.0825, 4),
           ROUND(5 + MOD(d.order_num, 100) * 0.25, 4)
      FROM order_dates d
      JOIN order_totals totals ON totals.order_num = d.order_num
      JOIN customers c
        ON c.row_num = MOD(d.order_num - 1, l_customer_count) + 1
      JOIN addresses bill
        ON bill.row_num = MOD(d.order_num * 17 - 1, l_address_count) + 1
      JOIN addresses ship
        ON ship.row_num = MOD(d.order_num * 23 - 1, l_address_count) + 1
      JOIN ship_methods sm
        ON sm.row_num = MOD(d.order_num - 1, l_ship_method_count) + 1;

    l_inserted_rows := SQL%ROWCOUNT;
    IF l_inserted_rows <> l_remaining_orders THEN
      RAISE_APPLICATION_ERROR(-20210, p_period_code || ' inserted an unexpected number of order headers.');
    END IF;

    INSERT INTO SALES.SALESORDERDETAIL (
      SalesOrderID,
      OrderQty,
      ProductID,
      SpecialOfferID,
      UnitPrice,
      UnitPriceDiscount
    )
    WITH generated_orders AS (
      SELECT SalesOrderID,
             TO_NUMBER(SUBSTR(PurchaseOrderNumber, LENGTH(l_prefix) + 1)) AS order_num
        FROM SALES.SALESORDERHEADER
       WHERE PurchaseOrderNumber LIKE l_prefix || '%'
         AND TO_NUMBER(SUBSTR(PurchaseOrderNumber, LENGTH(l_prefix) + 1)) > l_existing_headers
    ),
    line_numbers AS (
      SELECT LEVEL AS line_num
        FROM dual
      CONNECT BY LEVEL <= c_lines_per_order
    ),
    products AS (
      SELECT /*+ MATERIALIZE */
             sop.SpecialOfferID,
             sop.ProductID,
             p.ListPrice,
             so.DiscountPct,
             ROW_NUMBER() OVER (ORDER BY sop.ProductID) AS row_num
        FROM SALES.SPECIALOFFERPRODUCT sop
        JOIN PRODUCTION.PRODUCT p ON p.ProductID = sop.ProductID
        JOIN SALES.SPECIALOFFER so ON so.SpecialOfferID = sop.SpecialOfferID
       WHERE sop.SpecialOfferID = c_special_offer_id
         AND p.ListPrice > 0
    )
    SELECT /*+ USE_HASH(p) */
           o.SalesOrderID,
           MOD(o.order_num + l.line_num, 5) + 1,
           p.ProductID,
           p.SpecialOfferID,
           p.ListPrice,
           p.DiscountPct
      FROM generated_orders o
      CROSS JOIN line_numbers l
      JOIN products p
        ON p.row_num = MOD(
             (o.order_num - 1) * c_lines_per_order + l.line_num - 1,
             l_product_count
           ) + 1;

    l_inserted_rows := SQL%ROWCOUNT;
    IF l_inserted_rows <> l_remaining_orders * c_lines_per_order THEN
      RAISE_APPLICATION_ERROR(-20211, p_period_code || ' inserted an unexpected number of order details.');
    END IF;

    INSERT INTO PRODUCTION.TRANSACTIONHISTORY (
      ProductID,
      ReferenceOrderID,
      ReferenceOrderLineID,
      TransactionType,
      TransactionDate,
      Quantity,
      ActualCost
    )
    SELECT d.ProductID,
           d.SalesOrderID,
           d.SalesOrderDetailID,
           'S',
           SYSTIMESTAMP,
           d.OrderQty,
           d.UnitPrice
      FROM SALES.SALESORDERDETAIL d
      JOIN SALES.SALESORDERHEADER h ON h.SalesOrderID = d.SalesOrderID
     WHERE h.PurchaseOrderNumber LIKE l_prefix || '%'
       AND TO_NUMBER(SUBSTR(h.PurchaseOrderNumber, LENGTH(l_prefix) + 1)) > l_existing_headers;

    l_inserted_rows := SQL%ROWCOUNT;
    IF l_inserted_rows <> l_remaining_orders * c_lines_per_order THEN
      RAISE_APPLICATION_ERROR(-20213, p_period_code || ' inserted an unexpected number of transaction-history rows.');
    END IF;

    MERGE INTO PERSON.PERSON p
    USING (
      SELECT c.PersonID,
             SUM(d.LineTotal) AS purchase_delta
        FROM SALES.SALESORDERHEADER h
        JOIN SALES.CUSTOMER c ON c.CustomerID = h.CustomerID
        JOIN SALES.SALESORDERDETAIL d ON d.SalesOrderID = h.SalesOrderID
       WHERE h.PurchaseOrderNumber LIKE l_prefix || '%'
         AND TO_NUMBER(SUBSTR(h.PurchaseOrderNumber, LENGTH(l_prefix) + 1)) > l_existing_headers
         AND c.PersonID IS NOT NULL
       GROUP BY c.PersonID
    ) totals
       ON (p.BusinessEntityID = totals.PersonID)
     WHEN MATCHED THEN UPDATE
       SET p.Demographics = XMLQuery(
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
         PASSING p.Demographics AS "d",
                 totals.purchase_delta AS "delta"
         RETURNING CONTENT
       )
       WHERE XMLExists(
         q'~declare namespace aw="http://schemas.microsoft.com/sqlserver/2004/07/adventure-works/IndividualSurvey";
             $d/aw:IndividualSurvey/aw:TotalPurchaseYTD~'
         PASSING p.Demographics AS "d"
       );

    COMMIT;
    DBMS_OUTPUT.PUT_LINE(
      p_period_code || ': added ' || l_remaining_orders || ' headers, ' ||
      (l_remaining_orders * c_lines_per_order) || ' details, and matching transaction-history rows.'
    );
  END generate_month;

BEGIN
  IF c_october_orders IS NULL OR c_november_orders IS NULL OR c_december_orders IS NULL THEN
    RAISE_APPLICATION_ERROR(-20212, 'Pass the three monthly order counts as script arguments.');
  END IF;

  ensure_monthly_partitions;

  DECLARE
    l_trigger_status all_triggers.status%TYPE;
    l_trigger_managed BOOLEAN := FALSE;
  BEGIN
    SELECT status
      INTO l_trigger_status
      FROM all_triggers
     WHERE owner = 'SALES'
       AND trigger_name = 'IDUSALESORDERDETAIL';
    IF l_trigger_status <> 'ENABLED' THEN
      RAISE_APPLICATION_ERROR(-20214, 'SALES.IDUSALESORDERDETAIL must be enabled before generation.');
    END IF;

    EXECUTE IMMEDIATE 'ALTER TRIGGER SALES.IDUSALESORDERDETAIL DISABLE';
    l_trigger_managed := TRUE;

    generate_month(TIMESTAMP '2026-10-01 00:00:00', 31, c_october_orders, '202610');
    generate_month(TIMESTAMP '2026-11-01 00:00:00', 30, c_november_orders, '202611');
    generate_month(TIMESTAMP '2026-12-01 00:00:00', 27, c_december_orders, '202612');

    EXECUTE IMMEDIATE 'ALTER TRIGGER SALES.IDUSALESORDERDETAIL ENABLE';
    l_trigger_managed := FALSE;

    EXECUTE IMMEDIATE
      'ALTER TABLE SALES.SALESORDERHEADER MODIFY ' ||
      '(SALESORDERID GENERATED BY DEFAULT AS IDENTITY (START WITH LIMIT VALUE))';
    EXECUTE IMMEDIATE 'ALTER TRIGGER SALES.IDUSALESORDERDETAIL COMPILE';

    DBMS_OUTPUT.PUT_LINE('Monthly partitioning and synthetic sales-order generation completed.');
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK;
      IF l_trigger_managed THEN
        EXECUTE IMMEDIATE 'ALTER TRIGGER SALES.IDUSALESORDERDETAIL ENABLE';
      END IF;
      RAISE;
  END;

END;
/
