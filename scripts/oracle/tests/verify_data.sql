-- Compare Oracle row counts against AdventureWorks2025 plus optional generated sales-order data.
-- Run after the base load or the synthetic sales-order generator as a PDB administrator.
WHENEVER SQLERROR EXIT SQL.SQLCODE
SET SERVEROUTPUT ON
SET DEFINE OFF
DECLARE
  l_actual PLS_INTEGER;
  l_total_rows NUMBER := 0;
  l_mismatches PLS_INTEGER := 0;
  l_generated_headers NUMBER := 0;
  l_generated_details NUMBER := 0;
  l_database_log_extra NUMBER := 0;
  l_expected_rows NUMBER;
BEGIN
  SELECT COUNT(*)
    INTO l_generated_headers
    FROM SALES.SALESORDERHEADER
   WHERE PurchaseOrderNumber LIKE 'AWGEN-2026%';

  SELECT COUNT(*)
    INTO l_generated_details
    FROM SALES.SALESORDERDETAIL d
    JOIN SALES.SALESORDERHEADER h ON h.SalesOrderID = d.SalesOrderID
   WHERE h.PurchaseOrderNumber LIKE 'AWGEN-2026%';

  FOR r IN (
    SELECT owner_name, table_name, expected_rows FROM (
      SELECT 'DBO' owner_name, 'AWBUILDVERSION' table_name, 1 expected_rows FROM dual
      UNION ALL SELECT 'DBO' owner_name, 'DATABASELOG' table_name, 927 expected_rows FROM dual
      UNION ALL SELECT 'DBO' owner_name, 'ERRORLOG' table_name, 0 expected_rows FROM dual
      UNION ALL SELECT 'HUMANRESOURCES' owner_name, 'DEPARTMENT' table_name, 16 expected_rows FROM dual
      UNION ALL SELECT 'HUMANRESOURCES' owner_name, 'EMPLOYEE' table_name, 290 expected_rows FROM dual
      UNION ALL SELECT 'HUMANRESOURCES' owner_name, 'EMPLOYEEDEPARTMENTHISTORY' table_name, 296 expected_rows FROM dual
      UNION ALL SELECT 'HUMANRESOURCES' owner_name, 'EMPLOYEEPAYHISTORY' table_name, 316 expected_rows FROM dual
      UNION ALL SELECT 'HUMANRESOURCES' owner_name, 'JOBCANDIDATE' table_name, 13 expected_rows FROM dual
      UNION ALL SELECT 'HUMANRESOURCES' owner_name, 'SHIFT' table_name, 3 expected_rows FROM dual
      UNION ALL SELECT 'PERSON' owner_name, 'ADDRESS' table_name, 19614 expected_rows FROM dual
      UNION ALL SELECT 'PERSON' owner_name, 'ADDRESSTYPE' table_name, 6 expected_rows FROM dual
      UNION ALL SELECT 'PERSON' owner_name, 'BUSINESSENTITY' table_name, 20777 expected_rows FROM dual
      UNION ALL SELECT 'PERSON' owner_name, 'BUSINESSENTITYADDRESS' table_name, 19614 expected_rows FROM dual
      UNION ALL SELECT 'PERSON' owner_name, 'BUSINESSENTITYCONTACT' table_name, 909 expected_rows FROM dual
      UNION ALL SELECT 'PERSON' owner_name, 'CONTACTTYPE' table_name, 20 expected_rows FROM dual
      UNION ALL SELECT 'PERSON' owner_name, 'COUNTRYREGION' table_name, 238 expected_rows FROM dual
      UNION ALL SELECT 'PERSON' owner_name, 'EMAILADDRESS' table_name, 19972 expected_rows FROM dual
      UNION ALL SELECT 'PERSON' owner_name, 'PASSWORD' table_name, 19972 expected_rows FROM dual
      UNION ALL SELECT 'PERSON' owner_name, 'PERSON' table_name, 19972 expected_rows FROM dual
      UNION ALL SELECT 'PERSON' owner_name, 'PERSONPHONE' table_name, 19972 expected_rows FROM dual
      UNION ALL SELECT 'PERSON' owner_name, 'PHONENUMBERTYPE' table_name, 3 expected_rows FROM dual
      UNION ALL SELECT 'PERSON' owner_name, 'STATEPROVINCE' table_name, 181 expected_rows FROM dual
      UNION ALL SELECT 'PRODUCTION' owner_name, 'BILLOFMATERIALS' table_name, 2679 expected_rows FROM dual
      UNION ALL SELECT 'PRODUCTION' owner_name, 'CULTURE' table_name, 8 expected_rows FROM dual
      UNION ALL SELECT 'PRODUCTION' owner_name, 'DOCUMENT' table_name, 12 expected_rows FROM dual
      UNION ALL SELECT 'PRODUCTION' owner_name, 'ILLUSTRATION' table_name, 5 expected_rows FROM dual
      UNION ALL SELECT 'PRODUCTION' owner_name, 'LOCATION' table_name, 14 expected_rows FROM dual
      UNION ALL SELECT 'PRODUCTION' owner_name, 'PRODUCT' table_name, 504 expected_rows FROM dual
      UNION ALL SELECT 'PRODUCTION' owner_name, 'PRODUCTCATEGORY' table_name, 4 expected_rows FROM dual
      UNION ALL SELECT 'PRODUCTION' owner_name, 'PRODUCTCOSTHISTORY' table_name, 395 expected_rows FROM dual
      UNION ALL SELECT 'PRODUCTION' owner_name, 'PRODUCTDESCRIPTION' table_name, 762 expected_rows FROM dual
      UNION ALL SELECT 'PRODUCTION' owner_name, 'PRODUCTDOCUMENT' table_name, 32 expected_rows FROM dual
      UNION ALL SELECT 'PRODUCTION' owner_name, 'PRODUCTINVENTORY' table_name, 1069 expected_rows FROM dual
      UNION ALL SELECT 'PRODUCTION' owner_name, 'PRODUCTLISTPRICEHISTORY' table_name, 395 expected_rows FROM dual
      UNION ALL SELECT 'PRODUCTION' owner_name, 'PRODUCTMODEL' table_name, 128 expected_rows FROM dual
      UNION ALL SELECT 'PRODUCTION' owner_name, 'PRODUCTMODELILLUSTRATION' table_name, 7 expected_rows FROM dual
      UNION ALL SELECT 'PRODUCTION' owner_name, 'PRODUCTMODELPRODUCTDESCRIPTIONCULTURE' table_name, 762 expected_rows FROM dual
      UNION ALL SELECT 'PRODUCTION' owner_name, 'PRODUCTPHOTO' table_name, 101 expected_rows FROM dual
      UNION ALL SELECT 'PRODUCTION' owner_name, 'PRODUCTPRODUCTPHOTO' table_name, 504 expected_rows FROM dual
      UNION ALL SELECT 'PRODUCTION' owner_name, 'PRODUCTREVIEW' table_name, 4 expected_rows FROM dual
      UNION ALL SELECT 'PRODUCTION' owner_name, 'PRODUCTSUBCATEGORY' table_name, 37 expected_rows FROM dual
      UNION ALL SELECT 'PRODUCTION' owner_name, 'SCRAPREASON' table_name, 16 expected_rows FROM dual
      UNION ALL SELECT 'PRODUCTION' owner_name, 'TRANSACTIONHISTORY' table_name, 113443 expected_rows FROM dual
      UNION ALL SELECT 'PRODUCTION' owner_name, 'TRANSACTIONHISTORYARCHIVE' table_name, 89253 expected_rows FROM dual
      UNION ALL SELECT 'PRODUCTION' owner_name, 'UNITMEASURE' table_name, 38 expected_rows FROM dual
      UNION ALL SELECT 'PRODUCTION' owner_name, 'WORKORDER' table_name, 72591 expected_rows FROM dual
      UNION ALL SELECT 'PRODUCTION' owner_name, 'WORKORDERROUTING' table_name, 67131 expected_rows FROM dual
      UNION ALL SELECT 'PURCHASING' owner_name, 'PRODUCTVENDOR' table_name, 460 expected_rows FROM dual
      UNION ALL SELECT 'PURCHASING' owner_name, 'PURCHASEORDERDETAIL' table_name, 8845 expected_rows FROM dual
      UNION ALL SELECT 'PURCHASING' owner_name, 'PURCHASEORDERHEADER' table_name, 4012 expected_rows FROM dual
      UNION ALL SELECT 'PURCHASING' owner_name, 'SHIPMETHOD' table_name, 5 expected_rows FROM dual
      UNION ALL SELECT 'PURCHASING' owner_name, 'VENDOR' table_name, 104 expected_rows FROM dual
      UNION ALL SELECT 'SALES' owner_name, 'COUNTRYREGIONCURRENCY' table_name, 109 expected_rows FROM dual
      UNION ALL SELECT 'SALES' owner_name, 'CREDITCARD' table_name, 19118 expected_rows FROM dual
      UNION ALL SELECT 'SALES' owner_name, 'CURRENCY' table_name, 105 expected_rows FROM dual
      UNION ALL SELECT 'SALES' owner_name, 'CURRENCYRATE' table_name, 13532 expected_rows FROM dual
      UNION ALL SELECT 'SALES' owner_name, 'CUSTOMER' table_name, 19820 expected_rows FROM dual
      UNION ALL SELECT 'SALES' owner_name, 'PERSONCREDITCARD' table_name, 19118 expected_rows FROM dual
      UNION ALL SELECT 'SALES' owner_name, 'SALESORDERDETAIL' table_name, 121317 expected_rows FROM dual
      UNION ALL SELECT 'SALES' owner_name, 'SALESORDERHEADER' table_name, 31465 expected_rows FROM dual
      UNION ALL SELECT 'SALES' owner_name, 'SALESORDERHEADERSALESREASON' table_name, 27647 expected_rows FROM dual
      UNION ALL SELECT 'SALES' owner_name, 'SALESPERSON' table_name, 17 expected_rows FROM dual
      UNION ALL SELECT 'SALES' owner_name, 'SALESPERSONQUOTAHISTORY' table_name, 163 expected_rows FROM dual
      UNION ALL SELECT 'SALES' owner_name, 'SALESREASON' table_name, 10 expected_rows FROM dual
      UNION ALL SELECT 'SALES' owner_name, 'SALESTAXRATE' table_name, 29 expected_rows FROM dual
      UNION ALL SELECT 'SALES' owner_name, 'SALESTERRITORY' table_name, 10 expected_rows FROM dual
      UNION ALL SELECT 'SALES' owner_name, 'SALESTERRITORYHISTORY' table_name, 17 expected_rows FROM dual
      UNION ALL SELECT 'SALES' owner_name, 'SHOPPINGCARTITEM' table_name, 3 expected_rows FROM dual
      UNION ALL SELECT 'SALES' owner_name, 'SPECIALOFFER' table_name, 16 expected_rows FROM dual
      UNION ALL SELECT 'SALES' owner_name, 'SPECIALOFFERPRODUCT' table_name, 538 expected_rows FROM dual
      UNION ALL SELECT 'SALES' owner_name, 'STORE' table_name, 701 expected_rows FROM dual
    )
  ) LOOP
    EXECUTE IMMEDIATE 'SELECT COUNT(*) FROM "' || r.owner_name || '"."' || r.table_name || '"' INTO l_actual;
    l_expected_rows := r.expected_rows;
    IF r.owner_name = 'DBO' AND r.table_name = 'DATABASELOG' THEN
      IF l_actual < r.expected_rows THEN
        l_expected_rows := r.expected_rows;
      ELSE
        l_database_log_extra := l_actual - r.expected_rows;
        l_expected_rows := l_actual;
      END IF;
    ELSIF r.owner_name = 'SALES' AND r.table_name = 'SALESORDERHEADER' THEN
      l_expected_rows := l_expected_rows + l_generated_headers;
    ELSIF r.owner_name = 'SALES' AND r.table_name = 'SALESORDERDETAIL' THEN
      l_expected_rows := l_expected_rows + l_generated_details;
    ELSIF r.owner_name = 'PRODUCTION' AND r.table_name = 'TRANSACTIONHISTORY' THEN
      l_expected_rows := l_expected_rows + l_generated_details;
    END IF;
    IF l_actual <> l_expected_rows THEN DBMS_OUTPUT.PUT_LINE(r.owner_name || '.' || r.table_name || ': expected ' || l_expected_rows || ' rows, found ' || l_actual); l_mismatches := l_mismatches + 1; END IF;
    l_total_rows := l_total_rows + l_actual;
  END LOOP;
  IF l_mismatches <> 0 THEN RAISE_APPLICATION_ERROR(-20101, 'Oracle row-count mismatches: ' || l_mismatches); END IF;
  IF l_total_rows <> 760167 + l_database_log_extra + l_generated_headers + (2 * l_generated_details) THEN
    RAISE_APPLICATION_ERROR(-20102, 'Unexpected total row count: ' || l_total_rows);
  END IF;
  SELECT COUNT(*) INTO l_actual FROM all_constraints WHERE owner IN ('DBO','HUMANRESOURCES','PERSON','PRODUCTION','PURCHASING','SALES') AND constraint_type = 'R' AND status = 'ENABLED' AND validated = 'VALIDATED';
  IF l_actual <> 90 THEN RAISE_APPLICATION_ERROR(-20103, 'Expected 90 enabled and validated foreign keys; found ' || l_actual); END IF;
  SELECT COUNT(*) INTO l_actual FROM all_constraints WHERE owner IN ('DBO','HUMANRESOURCES','PERSON','PRODUCTION','PURCHASING','SALES') AND constraint_type IN ('P','U') AND status = 'ENABLED' AND validated = 'VALIDATED';
  IF l_actual <> 72 THEN RAISE_APPLICATION_ERROR(-20104, 'Expected 72 enabled and validated primary/unique keys; found ' || l_actual); END IF;
  DBMS_OUTPUT.PUT_LINE(
    'PASS: all 71 tables match AdventureWorks2025 plus ' || l_generated_headers ||
    ' generated headers and ' || l_generated_details ||
    ' generated details/transaction-history rows, plus ' || l_database_log_extra ||
    ' DDL audit records (' || l_total_rows ||
    ' total rows); all 90 foreign keys and 72 primary/unique keys are enabled and validated.'
  );
END;
/
