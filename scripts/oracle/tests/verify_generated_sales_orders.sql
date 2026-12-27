-- Verify the optional 2026 synthetic sales-order dataset after generation.
WHENEVER SQLERROR EXIT SQL.SQLCODE
SET SERVEROUTPUT ON
DECLARE
  c_expected_headers CONSTANT PLS_INTEGER := 1000000;
  c_expected_details CONSTANT PLS_INTEGER := 4000000;
  l_headers PLS_INTEGER;
  l_details PLS_INTEGER;
  l_transactions PLS_INTEGER;
  l_bad_rows PLS_INTEGER;
  l_partitions PLS_INTEGER;
  l_partitioning_type VARCHAR2(20);
  l_interval VARCHAR2(100);
  l_reference_constraint VARCHAR2(128);
  l_trigger_status VARCHAR2(8);
BEGIN
  SELECT COUNT(*)
    INTO l_headers
    FROM SALES.SALESORDERHEADER
   WHERE PurchaseOrderNumber LIKE 'AWGEN-2026%';
  IF l_headers <> c_expected_headers THEN
    RAISE_APPLICATION_ERROR(-20301, 'Expected 1,000,000 generated order headers; found ' || l_headers);
  END IF;

  SELECT COUNT(*)
    INTO l_details
    FROM SALES.SALESORDERDETAIL d
    JOIN SALES.SALESORDERHEADER h ON h.SalesOrderID = d.SalesOrderID
   WHERE h.PurchaseOrderNumber LIKE 'AWGEN-2026%';
  IF l_details <> c_expected_details THEN
    RAISE_APPLICATION_ERROR(-20302, 'Expected 4,000,000 generated order details; found ' || l_details);
  END IF;

  FOR r IN (
    SELECT '202610' period_code,
           TIMESTAMP '2026-10-01 00:00:00' month_start,
           TIMESTAMP '2026-11-01 00:00:00' next_month,
           333333 expected_headers
      FROM dual
    UNION ALL
    SELECT '202611',
           TIMESTAMP '2026-11-01 00:00:00',
           TIMESTAMP '2026-12-01 00:00:00',
           333333
      FROM dual
    UNION ALL
    SELECT '202612',
           TIMESTAMP '2026-12-01 00:00:00',
           TIMESTAMP '2027-01-01 00:00:00',
           333334
      FROM dual
  ) LOOP
    SELECT COUNT(*)
      INTO l_bad_rows
      FROM SALES.SALESORDERHEADER
     WHERE PurchaseOrderNumber LIKE 'AWGEN-' || r.period_code || '-%'
       AND OrderDate >= r.month_start
       AND OrderDate < r.next_month;
    IF l_bad_rows <> r.expected_headers THEN
      RAISE_APPLICATION_ERROR(-20303, r.period_code || ' has an incorrect header count or date range.');
    END IF;

    SELECT COUNT(*)
      INTO l_partitions
      FROM (
        SELECT DISTINCT o.subobject_name
          FROM SALES.SALESORDERHEADER h
          JOIN all_objects o
            ON o.owner = 'SALES'
           AND o.object_type = 'TABLE PARTITION'
           AND o.data_object_id = DBMS_ROWID.ROWID_OBJECT(h.ROWID)
         WHERE h.PurchaseOrderNumber LIKE 'AWGEN-' || r.period_code || '-%'
      );
    IF l_partitions <> 1 THEN
      RAISE_APPLICATION_ERROR(-20304, r.period_code || ' headers do not map to exactly one monthly partition.');
    END IF;

    SELECT COUNT(*)
      INTO l_bad_rows
      FROM SALES.SALESORDERHEADER h
     WHERE h.PurchaseOrderNumber LIKE 'AWGEN-' || r.period_code || '-%'
       AND (
         SELECT COUNT(*)
           FROM SALES.SALESORDERDETAIL d
          WHERE d.SalesOrderID = h.SalesOrderID
       ) <> 4;
    IF l_bad_rows <> 0 THEN
      RAISE_APPLICATION_ERROR(-20305, r.period_code || ' contains orders without exactly four details.');
    END IF;
  END LOOP;

  SELECT partitioning_type, interval
    INTO l_partitioning_type, l_interval
    FROM all_part_tables
   WHERE owner = 'SALES'
     AND table_name = 'SALESORDERHEADER';
  IF l_partitioning_type <> 'RANGE' OR l_interval IS NULL THEN
    RAISE_APPLICATION_ERROR(-20306, 'SALESORDERHEADER is not monthly interval range-partitioned.');
  END IF;

  SELECT partitioning_type, ref_ptn_constraint_name
    INTO l_partitioning_type, l_reference_constraint
    FROM all_part_tables
   WHERE owner = 'SALES'
     AND table_name = 'SALESORDERDETAIL';
  IF l_partitioning_type <> 'REFERENCE'
     OR l_reference_constraint <> 'FK_SALESORDERDETAIL_S_76C6C1DB' THEN
    RAISE_APPLICATION_ERROR(-20307, 'SALESORDERDETAIL is not reference-partitioned by its order foreign key.');
  END IF;

  SELECT COUNT(*)
    INTO l_bad_rows
    FROM SALES.SALESORDERDETAIL d
   WHERE NOT EXISTS (
     SELECT 1
       FROM SALES.SALESORDERHEADER h
      WHERE h.SalesOrderID = d.SalesOrderID
   );
  IF l_bad_rows <> 0 THEN
    RAISE_APPLICATION_ERROR(-20308, 'Found orphaned order details: ' || l_bad_rows);
  END IF;

  SELECT COUNT(*)
    INTO l_bad_rows
    FROM SALES.SALESORDERHEADER h
   WHERE h.PurchaseOrderNumber LIKE 'AWGEN-2026%'
     AND (
       NOT EXISTS (SELECT 1 FROM SALES.CUSTOMER c WHERE c.CustomerID = h.CustomerID)
       OR NOT EXISTS (SELECT 1 FROM PERSON.ADDRESS a WHERE a.AddressID = h.BillToAddressID)
       OR NOT EXISTS (SELECT 1 FROM PERSON.ADDRESS a WHERE a.AddressID = h.ShipToAddressID)
       OR NOT EXISTS (SELECT 1 FROM PURCHASING.SHIPMETHOD s WHERE s.ShipMethodID = h.ShipMethodID)
     );
  IF l_bad_rows <> 0 THEN
    RAISE_APPLICATION_ERROR(-20309, 'Found generated headers with missing dimension references.');
  END IF;

  SELECT COUNT(*)
    INTO l_bad_rows
    FROM SALES.SALESORDERDETAIL d
    JOIN SALES.SALESORDERHEADER h ON h.SalesOrderID = d.SalesOrderID
   WHERE h.PurchaseOrderNumber LIKE 'AWGEN-2026%'
     AND NOT EXISTS (
       SELECT 1
         FROM SALES.SPECIALOFFERPRODUCT sop
        WHERE sop.SpecialOfferID = d.SpecialOfferID
          AND sop.ProductID = d.ProductID
     );
  IF l_bad_rows <> 0 THEN
    RAISE_APPLICATION_ERROR(-20310, 'Found generated details with invalid product/offer references.');
  END IF;

  SELECT COUNT(*)
    INTO l_bad_rows
    FROM SALES.SALESORDERHEADER h
   WHERE h.PurchaseOrderNumber LIKE 'AWGEN-2026%'
     AND h.SubTotal <> (
       SELECT ROUND(SUM(d.LineTotal), 4)
         FROM SALES.SALESORDERDETAIL d
        WHERE d.SalesOrderID = h.SalesOrderID
     );
  IF l_bad_rows <> 0 THEN
    RAISE_APPLICATION_ERROR(-20311, 'Found generated order totals that do not match their detail lines.');
  END IF;

  SELECT COUNT(*)
    INTO l_transactions
    FROM PRODUCTION.TRANSACTIONHISTORY t
    JOIN SALES.SALESORDERDETAIL d
      ON d.SalesOrderID = t.ReferenceOrderID
     AND d.SalesOrderDetailID = t.ReferenceOrderLineID
    JOIN SALES.SALESORDERHEADER h ON h.SalesOrderID = d.SalesOrderID
   WHERE h.PurchaseOrderNumber LIKE 'AWGEN-2026%'
     AND t.TransactionType = 'S';
  IF l_transactions <> c_expected_details THEN
    RAISE_APPLICATION_ERROR(-20312, 'Expected one sales transaction per generated detail; found ' || l_transactions);
  END IF;

  SELECT COUNT(*)
    INTO l_bad_rows
    FROM all_constraints
   WHERE owner IN ('DBO', 'HUMANRESOURCES', 'PERSON', 'PRODUCTION', 'PURCHASING', 'SALES')
     AND constraint_type = 'R'
     AND (status <> 'ENABLED' OR validated <> 'VALIDATED');
  IF l_bad_rows <> 0 THEN
    RAISE_APPLICATION_ERROR(-20313, 'Found disabled or unvalidated foreign keys: ' || l_bad_rows);
  END IF;

  SELECT status
    INTO l_trigger_status
    FROM all_triggers
   WHERE owner = 'SALES'
     AND trigger_name = 'IDUSALESORDERDETAIL';
  IF l_trigger_status <> 'ENABLED' THEN
    RAISE_APPLICATION_ERROR(-20314, 'SALES.IDUSALESORDERDETAIL is not enabled.');
  END IF;

  DBMS_OUTPUT.PUT_LINE(
    'PASS: 1,000,000 monthly-partitioned order headers, 4,000,000 reference-partitioned details, ' ||
    'matching sales transaction-history rows, valid references, and matching order totals.'
  );
END;
/
