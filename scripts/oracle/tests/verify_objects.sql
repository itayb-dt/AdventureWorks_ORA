-- Verify ported program objects and translated secondary indexes.
-- Run after the 03-07 object/index scripts as a PDB administrator.
WHENEVER SQLERROR EXIT SQL.SQLCODE
SET SERVEROUTPUT ON
SET DEFINE OFF
DECLARE
  l_count PLS_INTEGER;
  l_missing PLS_INTEGER := 0;
  l_view_errors PLS_INTEGER := 0;
BEGIN
  FOR r IN (
    SELECT owner_name, object_name, object_type FROM (
      SELECT 'HUMANRESOURCES' owner_name, 'VEMPLOYEE' object_name, 'VIEW' object_type FROM dual
      UNION ALL SELECT 'HUMANRESOURCES', 'VEMPLOYEEDEPARTMENT', 'VIEW' FROM dual
      UNION ALL SELECT 'HUMANRESOURCES', 'VEMPLOYEEDEPARTMENTHISTORY', 'VIEW' FROM dual
      UNION ALL SELECT 'HUMANRESOURCES', 'VJOBCANDIDATE', 'VIEW' FROM dual
      UNION ALL SELECT 'HUMANRESOURCES', 'VJOBCANDIDATEEDUCATION', 'VIEW' FROM dual
      UNION ALL SELECT 'HUMANRESOURCES', 'VJOBCANDIDATEEMPLOYMENT', 'VIEW' FROM dual
      UNION ALL SELECT 'PERSON', 'VADDITIONALCONTACTINFO', 'VIEW' FROM dual
      UNION ALL SELECT 'PERSON', 'VSTATEPROVINCECOUNTRYREGION', 'VIEW' FROM dual
      UNION ALL SELECT 'PRODUCTION', 'VPRODUCTANDDESCRIPTION', 'VIEW' FROM dual
      UNION ALL SELECT 'PRODUCTION', 'VPRODUCTMODELCATALOGDESCRIPTION', 'VIEW' FROM dual
      UNION ALL SELECT 'PRODUCTION', 'VPRODUCTMODELINSTRUCTIONS', 'VIEW' FROM dual
      UNION ALL SELECT 'PURCHASING', 'VVENDORWITHADDRESSES', 'VIEW' FROM dual
      UNION ALL SELECT 'PURCHASING', 'VVENDORWITHCONTACTS', 'VIEW' FROM dual
      UNION ALL SELECT 'SALES', 'VINDIVIDUALCUSTOMER', 'VIEW' FROM dual
      UNION ALL SELECT 'SALES', 'VPERSONDEMOGRAPHICS', 'VIEW' FROM dual
      UNION ALL SELECT 'SALES', 'VSALESPERSON', 'VIEW' FROM dual
      UNION ALL SELECT 'SALES', 'VSALESPERSONSALESBYFISCALYEARS', 'VIEW' FROM dual
      UNION ALL SELECT 'SALES', 'VSTOREWITHADDRESSES', 'VIEW' FROM dual
      UNION ALL SELECT 'SALES', 'VSTOREWITHCONTACTS', 'VIEW' FROM dual
      UNION ALL SELECT 'SALES', 'VSTOREWITHDEMOGRAPHICS', 'VIEW' FROM dual
      UNION ALL SELECT 'DBO', 'UFNGETACCOUNTINGENDDATE', 'FUNCTION' FROM dual
      UNION ALL SELECT 'DBO', 'UFNGETACCOUNTINGSTARTDATE', 'FUNCTION' FROM dual
      UNION ALL SELECT 'DBO', 'UFNGETDOCUMENTSTATUSTEXT', 'FUNCTION' FROM dual
      UNION ALL SELECT 'DBO', 'UFNGETPRODUCTDEALERPRICE', 'FUNCTION' FROM dual
      UNION ALL SELECT 'DBO', 'UFNGETPRODUCTLISTPRICE', 'FUNCTION' FROM dual
      UNION ALL SELECT 'DBO', 'UFNGETPRODUCTSTANDARDCOST', 'FUNCTION' FROM dual
      UNION ALL SELECT 'DBO', 'UFNGETPURCHASEORDERSTATUSTEXT', 'FUNCTION' FROM dual
      UNION ALL SELECT 'DBO', 'UFNGETSALESORDERSTATUSTEXT', 'FUNCTION' FROM dual
      UNION ALL SELECT 'DBO', 'UFNGETSTOCK', 'FUNCTION' FROM dual
      UNION ALL SELECT 'DBO', 'UFNLEADINGZEROS', 'FUNCTION' FROM dual
      UNION ALL SELECT 'DBO', 'UFNGETCONTACTINFORMATION', 'FUNCTION' FROM dual
      UNION ALL SELECT 'DBO', 'USPGETBILLOFMATERIALS', 'PROCEDURE' FROM dual
      UNION ALL SELECT 'DBO', 'USPGETEMPLOYEEMANAGERS', 'PROCEDURE' FROM dual
      UNION ALL SELECT 'DBO', 'USPGETMANAGEREMPLOYEES', 'PROCEDURE' FROM dual
      UNION ALL SELECT 'DBO', 'USPGETWHEREUSEDPRODUCTID', 'PROCEDURE' FROM dual
      UNION ALL SELECT 'DBO', 'USPLOGERROR', 'PROCEDURE' FROM dual
      UNION ALL SELECT 'DBO', 'USPPRINTERROR', 'PROCEDURE' FROM dual
      UNION ALL SELECT 'DBO', 'USPSEARCHCANDIDATERESUMES', 'PROCEDURE' FROM dual
      UNION ALL SELECT 'HUMANRESOURCES', 'USPUPDATEEMPLOYEEHIREINFO', 'PROCEDURE' FROM dual
      UNION ALL SELECT 'HUMANRESOURCES', 'USPUPDATEEMPLOYEELOGIN', 'PROCEDURE' FROM dual
      UNION ALL SELECT 'HUMANRESOURCES', 'USPUPDATEEMPLOYEEPERSONALINFO', 'PROCEDURE' FROM dual
      UNION ALL SELECT 'HUMANRESOURCES', 'DEMPLOYEE', 'TRIGGER' FROM dual
      UNION ALL SELECT 'PERSON', 'IUPERSON', 'TRIGGER' FROM dual
      UNION ALL SELECT 'PRODUCTION', 'IWORKORDER', 'TRIGGER' FROM dual
      UNION ALL SELECT 'PRODUCTION', 'UWORKORDER', 'TRIGGER' FROM dual
      UNION ALL SELECT 'PURCHASING', 'DVENDOR', 'TRIGGER' FROM dual
      UNION ALL SELECT 'PURCHASING', 'IPURCHASEORDERDETAIL', 'TRIGGER' FROM dual
      UNION ALL SELECT 'PURCHASING', 'UPURCHASEORDERDETAIL', 'TRIGGER' FROM dual
      UNION ALL SELECT 'PURCHASING', 'UPURCHASEORDERHEADER', 'TRIGGER' FROM dual
      UNION ALL SELECT 'SALES', 'IDUSALESORDERDETAIL', 'TRIGGER' FROM dual
      UNION ALL SELECT 'SALES', 'USALESORDERHEADER', 'TRIGGER' FROM dual
    )
  ) LOOP
    SELECT COUNT(*) INTO l_count
    FROM all_objects
    WHERE owner = r.owner_name
      AND object_name = r.object_name
      AND object_type = r.object_type
      AND status = 'VALID';
    IF l_count = 0 THEN
      DBMS_OUTPUT.PUT_LINE('Missing or invalid ' || r.object_type || ': ' || r.owner_name || '.' || r.object_name);
      l_missing := l_missing + 1;
    END IF;
    IF r.object_type = 'VIEW' THEN
      BEGIN
        EXECUTE IMMEDIATE 'SELECT COUNT(*) FROM "' || r.owner_name || '"."' || r.object_name || '"' INTO l_count;
      EXCEPTION
        WHEN OTHERS THEN
          DBMS_OUTPUT.PUT_LINE('View query failed: ' || r.owner_name || '.' || r.object_name || ': ' || SQLERRM);
          l_view_errors := l_view_errors + 1;
      END;
    END IF;
  END LOOP;

  SELECT COUNT(*) INTO l_count
  FROM all_objects
  WHERE owner IN ('DBO','HUMANRESOURCES','PERSON','PRODUCTION','PURCHASING','SALES')
    AND object_type = 'VIEW'
    AND status = 'VALID';
  IF l_count <> 20 THEN RAISE_APPLICATION_ERROR(-20201, 'Expected 20 valid views; found ' || l_count); END IF;
  SELECT COUNT(*) INTO l_count
  FROM all_objects
  WHERE owner IN ('DBO','HUMANRESOURCES','PERSON','PRODUCTION','PURCHASING','SALES')
    AND object_type = 'FUNCTION'
    AND status = 'VALID';
  IF l_count <> 11 THEN RAISE_APPLICATION_ERROR(-20202, 'Expected 11 valid functions; found ' || l_count); END IF;
  SELECT COUNT(*) INTO l_count
  FROM all_objects
  WHERE owner IN ('DBO','HUMANRESOURCES','PERSON','PRODUCTION','PURCHASING','SALES')
    AND object_type = 'PROCEDURE'
    AND status = 'VALID';
  IF l_count <> 10 THEN RAISE_APPLICATION_ERROR(-20203, 'Expected 10 valid procedures; found ' || l_count); END IF;
  SELECT COUNT(*) INTO l_count
  FROM all_objects
  WHERE owner IN ('DBO','HUMANRESOURCES','PERSON','PRODUCTION','PURCHASING','SALES')
    AND object_type = 'TRIGGER'
    AND status = 'VALID';
  IF l_count <> 10 THEN RAISE_APPLICATION_ERROR(-20204, 'Expected 10 valid table triggers; found ' || l_count); END IF;
  SELECT COUNT(*) INTO l_count
  FROM all_objects
  WHERE owner = 'SYS'
    AND object_name = 'DDL_DATABASE_TRIGGER_LOG'
    AND object_type = 'TRIGGER'
    AND status = 'VALID';
  IF l_count <> 1 THEN RAISE_APPLICATION_ERROR(-20209, 'Expected one valid SYS database DDL audit trigger; found ' || l_count); END IF;
  SELECT COUNT(*) INTO l_count
  FROM all_indexes
  WHERE owner IN ('DBO','HUMANRESOURCES','PERSON','PRODUCTION','PURCHASING','SALES');
  IF l_count <> 164 THEN RAISE_APPLICATION_ERROR(-20205, 'Expected 164 valid indexes including constraint indexes; found ' || l_count); END IF;
  SELECT COUNT(*) INTO l_count
  FROM all_indexes i
  WHERE i.owner IN ('DBO','HUMANRESOURCES','PERSON','PRODUCTION','PURCHASING','SALES')
    AND (
      (i.partitioned = 'NO' AND i.status <> 'VALID')
      OR (
        i.partitioned = 'YES'
        AND (
          NOT EXISTS (
            SELECT 1
            FROM all_ind_partitions p
            WHERE p.index_owner = i.owner
              AND p.index_name = i.index_name
          )
          OR EXISTS (
            SELECT 1
            FROM all_ind_partitions p
            WHERE p.index_owner = i.owner
              AND p.index_name = i.index_name
              AND p.status <> 'USABLE'
          )
          OR EXISTS (
            SELECT 1
            FROM all_ind_subpartitions sp
            WHERE sp.index_owner = i.owner
              AND sp.index_name = i.index_name
              AND sp.status <> 'USABLE'
          )
        )
      )
    );
  IF l_count <> 0 THEN
    RAISE_APPLICATION_ERROR(-20206, 'Found ' || l_count || ' unusable indexes or index partitions.');
  END IF;

  IF l_missing <> 0 THEN RAISE_APPLICATION_ERROR(-20207, 'Missing or invalid program objects: ' || l_missing); END IF;
  IF l_view_errors <> 0 THEN RAISE_APPLICATION_ERROR(-20208, 'Views that could not be queried: ' || l_view_errors); END IF;
  DBMS_OUTPUT.PUT_LINE('PASS: 20 queryable views, 11 functions, 10 procedures, 10 table triggers, one database DDL trigger and 164 usable indexes.');
END;
/
