-- Oracle equivalents of the AdventureWorks2025 OLTP functions and procedures.
-- Run as SYSDBA after the schemas, tables, constraints, and data have been loaded.
--
-- Interface differences: result sets are returned as Oracle implicit results
-- (DBMS_SQL.RETURN_RESULT); callers use the Oracle object/collection types for
-- ufnGetContactInformation. SQL Server full-text search has no portable Oracle
-- equivalent here, so candidate search uses case-insensitive literal substring
-- matching and a fixed rank of 1000; inflectional/thesaurus/language options are
-- accepted but do not alter that search. uspLogError accepts the Oracle error
-- context as optional arguments because Oracle has no ambient T-SQL CATCH
-- context; callers bind its output log ID and return status. Oracle error
-- numbers, transaction state, severity/state, and line numbers are not SQL
-- Server equivalents. OrganizationNode hierarchyid values are stored as
-- textual paths; manager/BOM recursion is capped at depth 25 rather than
-- raising SQL Server's MAXRECURSION error. The hire-info procedure uses a
-- savepoint instead of SQL Server's nested transaction.
WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK
WHENEVER OSERROR EXIT FAILURE ROLLBACK
SET DEFINE OFF
SET SERVEROUTPUT ON SIZE UNLIMITED

ALTER SESSION SET CONTAINER = FREEPDB1;

-- Definer-rights routines need direct object grants (role grants do not suffice).
GRANT SELECT ON HUMANRESOURCES.EMPLOYEE TO DBO;
GRANT SELECT ON HUMANRESOURCES.JOBCANDIDATE TO DBO;
GRANT SELECT ON PERSON.PERSON TO DBO;
GRANT SELECT ON PERSON.BUSINESSENTITYCONTACT TO DBO;
GRANT SELECT ON PERSON.CONTACTTYPE TO DBO;
GRANT SELECT ON PRODUCTION.BILLOFMATERIALS TO DBO;
GRANT SELECT ON PRODUCTION.PRODUCT TO DBO;
GRANT SELECT ON PRODUCTION.PRODUCTCOSTHISTORY TO DBO;
GRANT SELECT ON PRODUCTION.PRODUCTLISTPRICEHISTORY TO DBO;
GRANT SELECT ON PRODUCTION.PRODUCTINVENTORY TO DBO;
GRANT SELECT ON PURCHASING.VENDOR TO DBO;
GRANT SELECT ON SALES.STORE TO DBO;
GRANT SELECT ON SALES.CUSTOMER TO DBO;

-- CREATE TYPE is not replaceable when dependent objects exist. Create these
-- schema-level SQL types once, and leave them intact on subsequent executions.
DECLARE
    l_count PLS_INTEGER;
BEGIN
    SELECT COUNT(*) INTO l_count
      FROM ALL_TYPES
     WHERE OWNER = 'DBO' AND TYPE_NAME = 'CONTACTINFORMATIONROW';
    IF l_count = 0 THEN
        EXECUTE IMMEDIATE
            'CREATE TYPE DBO.ContactInformationRow AS OBJECT (' ||
            'PersonID NUMBER(10,0), FirstName NVARCHAR2(50), ' ||
            'LastName NVARCHAR2(50), JobTitle NVARCHAR2(50), ' ||
            'BusinessEntityType NVARCHAR2(50))';
    END IF;

    SELECT COUNT(*) INTO l_count
      FROM ALL_TYPES
     WHERE OWNER = 'DBO' AND TYPE_NAME = 'CONTACTINFORMATIONTAB';
    IF l_count = 0 THEN
        EXECUTE IMMEDIATE
            'CREATE TYPE DBO.ContactInformationTab AS TABLE OF DBO.ContactInformationRow';
    END IF;
END;
/

CREATE OR REPLACE FUNCTION DBO.ufnGetAccountingStartDate
RETURN TIMESTAMP
IS
BEGIN
    RETURN TIMESTAMP '2003-07-01 00:00:00';
END;
/

CREATE OR REPLACE FUNCTION DBO.ufnGetAccountingEndDate
RETURN TIMESTAMP
IS
BEGIN
    RETURN TIMESTAMP '2004-07-01 00:00:00' - INTERVAL '0.003' SECOND;
END;
/

CREATE OR REPLACE FUNCTION DBO.ufnGetDocumentStatusText(p_Status IN NUMBER)
RETURN NVARCHAR2
IS
BEGIN
    RETURN CASE p_Status
        WHEN 1 THEN N'Pending approval'
        WHEN 2 THEN N'Approved'
        WHEN 3 THEN N'Obsolete'
        ELSE N'** Invalid **'
    END;
END;
/

CREATE OR REPLACE FUNCTION DBO.ufnGetPurchaseOrderStatusText(p_Status IN NUMBER)
RETURN NVARCHAR2
IS
BEGIN
    RETURN CASE p_Status
        WHEN 1 THEN N'Pending'
        WHEN 2 THEN N'Approved'
        WHEN 3 THEN N'Rejected'
        WHEN 4 THEN N'Complete'
        ELSE N'** Invalid **'
    END;
END;
/

CREATE OR REPLACE FUNCTION DBO.ufnGetSalesOrderStatusText(p_Status IN NUMBER)
RETURN NVARCHAR2
IS
BEGIN
    RETURN CASE p_Status
        WHEN 1 THEN N'In process'
        WHEN 2 THEN N'Approved'
        WHEN 3 THEN N'Backordered'
        WHEN 4 THEN N'Rejected'
        WHEN 5 THEN N'Shipped'
        WHEN 6 THEN N'Cancelled'
        ELSE N'** Invalid **'
    END;
END;
/

CREATE OR REPLACE FUNCTION DBO.ufnGetProductDealerPrice(
    p_ProductID IN NUMBER,
    p_OrderDate IN TIMESTAMP
)
RETURN NUMBER
IS
    l_price NUMBER(19,4);
BEGIN
    SELECT pl.ListPrice * 0.60
      INTO l_price
      FROM PRODUCTION.Product p
      JOIN PRODUCTION.ProductListPriceHistory pl
        ON pl.ProductID = p.ProductID
     WHERE p.ProductID = p_ProductID
       AND p_OrderDate BETWEEN pl.StartDate
                           AND NVL(pl.EndDate, DATE '9999-12-31');
    RETURN l_price;
EXCEPTION
    WHEN NO_DATA_FOUND THEN RETURN NULL;
END;
/

CREATE OR REPLACE FUNCTION DBO.ufnGetProductListPrice(
    p_ProductID IN NUMBER,
    p_OrderDate IN TIMESTAMP
)
RETURN NUMBER
IS
    l_price NUMBER(19,4);
BEGIN
    SELECT pl.ListPrice
      INTO l_price
      FROM PRODUCTION.Product p
      JOIN PRODUCTION.ProductListPriceHistory pl
        ON pl.ProductID = p.ProductID
     WHERE p.ProductID = p_ProductID
       AND p_OrderDate BETWEEN pl.StartDate
                           AND NVL(pl.EndDate, DATE '9999-12-31');
    RETURN l_price;
EXCEPTION
    WHEN NO_DATA_FOUND THEN RETURN NULL;
END;
/

CREATE OR REPLACE FUNCTION DBO.ufnGetProductStandardCost(
    p_ProductID IN NUMBER,
    p_OrderDate IN TIMESTAMP
)
RETURN NUMBER
IS
    l_cost NUMBER(19,4);
BEGIN
    SELECT pc.StandardCost
      INTO l_cost
      FROM PRODUCTION.Product p
      JOIN PRODUCTION.ProductCostHistory pc
        ON pc.ProductID = p.ProductID
     WHERE p.ProductID = p_ProductID
       AND p_OrderDate BETWEEN pc.StartDate
                           AND NVL(pc.EndDate, DATE '9999-12-31');
    RETURN l_cost;
EXCEPTION
    WHEN NO_DATA_FOUND THEN RETURN NULL;
END;
/

CREATE OR REPLACE FUNCTION DBO.ufnGetStock(p_ProductID IN NUMBER)
RETURN NUMBER
IS
    l_stock NUMBER;
BEGIN
    SELECT NVL(SUM(Quantity), 0)
      INTO l_stock
      FROM PRODUCTION.ProductInventory
     WHERE ProductID = p_ProductID
       AND LocationID = 6;
    RETURN l_stock;
END;
/

CREATE OR REPLACE FUNCTION DBO.ufnLeadingZeros(p_Value IN NUMBER)
RETURN VARCHAR2
IS
    l_value VARCHAR2(32);
BEGIN
    IF p_Value IS NULL THEN
        RETURN NULL;
    END IF;
    l_value := TO_CHAR(TRUNC(p_Value), 'FM9999999990',
                       'NLS_NUMERIC_CHARACTERS=''.,''');
    RETURN SUBSTR(LPAD(l_value, 8, '0'), 1, 8);
END;
/

CREATE OR REPLACE FUNCTION DBO.ufnGetContactInformation(p_PersonID IN NUMBER)
RETURN DBO.ContactInformationTab PIPELINED
IS
BEGIN
    IF p_PersonID IS NOT NULL THEN
        FOR r IN (
            SELECT p.BusinessEntityID AS PersonID, p.FirstName, p.LastName,
                   e.JobTitle, N'Employee' AS BusinessEntityType
              FROM HUMANRESOURCES.Employee e
              JOIN PERSON.Person p
                ON p.BusinessEntityID = e.BusinessEntityID
             WHERE e.BusinessEntityID = p_PersonID
            UNION ALL
            SELECT p.BusinessEntityID, p.FirstName, p.LastName, ct.Name,
                   N'Vendor Contact'
              FROM PURCHASING.Vendor v
              JOIN PERSON.BusinessEntityContact bec
                ON bec.BusinessEntityID = v.BusinessEntityID
              JOIN PERSON.ContactType ct
                ON ct.ContactTypeID = bec.ContactTypeID
              JOIN PERSON.Person p
                ON p.BusinessEntityID = bec.PersonID
             WHERE bec.PersonID = p_PersonID
            UNION ALL
            SELECT p.BusinessEntityID, p.FirstName, p.LastName, ct.Name,
                   N'Store Contact'
              FROM SALES.Store s
              JOIN PERSON.BusinessEntityContact bec
                ON bec.BusinessEntityID = s.BusinessEntityID
              JOIN PERSON.ContactType ct
                ON ct.ContactTypeID = bec.ContactTypeID
              JOIN PERSON.Person p
                ON p.BusinessEntityID = bec.PersonID
             WHERE bec.PersonID = p_PersonID
            UNION ALL
            SELECT p.BusinessEntityID, p.FirstName, p.LastName,
                   CAST(NULL AS NVARCHAR2(50)), N'Consumer'
              FROM PERSON.Person p
              JOIN SALES.Customer c
                ON c.PersonID = p.BusinessEntityID
             WHERE p.BusinessEntityID = p_PersonID
               AND c.StoreID IS NULL
        ) LOOP
            PIPE ROW (DBO.ContactInformationRow(
                r.PersonID, r.FirstName, r.LastName, r.JobTitle,
                r.BusinessEntityType));
        END LOOP;
    END IF;
    RETURN;
END;
/

CREATE OR REPLACE PROCEDURE DBO.uspGetBillOfMaterials(
    p_StartProductID IN NUMBER,
    p_CheckDate IN TIMESTAMP
)
IS
    l_result SYS_REFCURSOR;
BEGIN
    OPEN l_result FOR
        WITH bom_cte (ProductAssemblyID, ComponentID, ComponentDesc,
                      PerAssemblyQty, StandardCost, ListPrice, BOMLevel,
                      RecursionLevel) AS (
            SELECT b.ProductAssemblyID, b.ComponentID, p.Name,
                   b.PerAssemblyQty, p.StandardCost, p.ListPrice,
                   b.BOMLevel, 0
              FROM PRODUCTION.BillOfMaterials b
              JOIN PRODUCTION.Product p ON p.ProductID = b.ComponentID
             WHERE b.ProductAssemblyID = p_StartProductID
               AND p_CheckDate >= b.StartDate
               AND p_CheckDate <= NVL(b.EndDate, p_CheckDate)
            UNION ALL
            SELECT b.ProductAssemblyID, b.ComponentID, p.Name,
                   b.PerAssemblyQty, p.StandardCost, p.ListPrice,
                   b.BOMLevel, c.RecursionLevel + 1
              FROM bom_cte c
              JOIN PRODUCTION.BillOfMaterials b
                ON b.ProductAssemblyID = c.ComponentID
              JOIN PRODUCTION.Product p ON p.ProductID = b.ComponentID
             WHERE p_CheckDate >= b.StartDate
               AND p_CheckDate <= NVL(b.EndDate, p_CheckDate)
               AND c.RecursionLevel < 25
        )
        SELECT ProductAssemblyID, ComponentID, ComponentDesc,
               SUM(PerAssemblyQty) AS TotalQuantity, StandardCost, ListPrice,
               BOMLevel, RecursionLevel
          FROM bom_cte
         GROUP BY ComponentID, ComponentDesc, ProductAssemblyID, BOMLevel,
                  RecursionLevel, StandardCost, ListPrice
         ORDER BY BOMLevel, ProductAssemblyID, ComponentID;
    DBMS_SQL.RETURN_RESULT(l_result);
END;
/

CREATE OR REPLACE PROCEDURE DBO.uspGetWhereUsedProductID(
    p_StartProductID IN NUMBER,
    p_CheckDate IN TIMESTAMP
)
IS
    l_result SYS_REFCURSOR;
BEGIN
    OPEN l_result FOR
        WITH bom_cte (ProductAssemblyID, ComponentID, ComponentDesc,
                      PerAssemblyQty, StandardCost, ListPrice, BOMLevel,
                      RecursionLevel) AS (
            SELECT b.ProductAssemblyID, b.ComponentID, p.Name,
                   b.PerAssemblyQty, p.StandardCost, p.ListPrice,
                   b.BOMLevel, 0
              FROM PRODUCTION.BillOfMaterials b
              JOIN PRODUCTION.Product p ON p.ProductID = b.ProductAssemblyID
             WHERE b.ComponentID = p_StartProductID
               AND p_CheckDate >= b.StartDate
               AND p_CheckDate <= NVL(b.EndDate, p_CheckDate)
            UNION ALL
            SELECT b.ProductAssemblyID, b.ComponentID, p.Name,
                   b.PerAssemblyQty, p.StandardCost, p.ListPrice,
                   b.BOMLevel, c.RecursionLevel + 1
              FROM bom_cte c
              JOIN PRODUCTION.BillOfMaterials b
                ON c.ProductAssemblyID = b.ComponentID
              JOIN PRODUCTION.Product p ON p.ProductID = b.ProductAssemblyID
             WHERE p_CheckDate >= b.StartDate
               AND p_CheckDate <= NVL(b.EndDate, p_CheckDate)
               AND c.RecursionLevel < 25
        )
        SELECT ProductAssemblyID, ComponentID, ComponentDesc,
               SUM(PerAssemblyQty) AS TotalQuantity, StandardCost, ListPrice,
               BOMLevel, RecursionLevel
          FROM bom_cte
         GROUP BY ComponentID, ComponentDesc, ProductAssemblyID, BOMLevel,
                  RecursionLevel, StandardCost, ListPrice
         ORDER BY BOMLevel, ProductAssemblyID, ComponentID;
    DBMS_SQL.RETURN_RESULT(l_result);
END;
/

CREATE OR REPLACE PROCEDURE DBO.uspGetEmployeeManagers(
    p_BusinessEntityID IN NUMBER
)
IS
    l_result SYS_REFCURSOR;
BEGIN
    OPEN l_result FOR
        WITH emp_cte (BusinessEntityID, OrganizationNode, FirstName,
                      LastName, JobTitle, RecursionLevel) AS (
            SELECT e.BusinessEntityID, e.OrganizationNode, p.FirstName,
                   p.LastName, e.JobTitle, 0
              FROM HUMANRESOURCES.Employee e
              JOIN PERSON.Person p
                ON p.BusinessEntityID = e.BusinessEntityID
             WHERE e.BusinessEntityID = p_BusinessEntityID
            UNION ALL
            SELECT e.BusinessEntityID, e.OrganizationNode, p.FirstName,
                   p.LastName, e.JobTitle, c.RecursionLevel + 1
              FROM emp_cte c
              JOIN HUMANRESOURCES.Employee e
                ON e.OrganizationNode =
                   REGEXP_REPLACE(c.OrganizationNode, '[^/]+/$', '')
              JOIN PERSON.Person p
                ON p.BusinessEntityID = e.BusinessEntityID
             WHERE c.OrganizationNode IS NOT NULL
               AND c.RecursionLevel < 25
        )
        SELECT c.RecursionLevel, c.BusinessEntityID, c.FirstName, c.LastName,
               c.JobTitle, c.OrganizationNode,
               p.FirstName AS ManagerFirstName,
               p.LastName AS ManagerLastName
          FROM emp_cte c
          JOIN HUMANRESOURCES.Employee e
            ON REGEXP_REPLACE(c.OrganizationNode, '[^/]+/$', '') =
               e.OrganizationNode
          JOIN PERSON.Person p
            ON p.BusinessEntityID = e.BusinessEntityID
         ORDER BY c.RecursionLevel, c.OrganizationNode;
    DBMS_SQL.RETURN_RESULT(l_result);
END;
/

CREATE OR REPLACE PROCEDURE DBO.uspGetManagerEmployees(
    p_BusinessEntityID IN NUMBER
)
IS
    l_result SYS_REFCURSOR;
BEGIN
    OPEN l_result FOR
        WITH emp_cte (BusinessEntityID, OrganizationNode, FirstName,
                      LastName, RecursionLevel) AS (
            SELECT e.BusinessEntityID, e.OrganizationNode, p.FirstName,
                   p.LastName, 0
              FROM HUMANRESOURCES.Employee e
              JOIN PERSON.Person p
                ON p.BusinessEntityID = e.BusinessEntityID
             WHERE e.BusinessEntityID = p_BusinessEntityID
            UNION ALL
            SELECT e.BusinessEntityID, e.OrganizationNode, p.FirstName,
                   p.LastName, c.RecursionLevel + 1
              FROM emp_cte c
              JOIN HUMANRESOURCES.Employee e
                ON REGEXP_REPLACE(e.OrganizationNode, '[^/]+/$', '') =
                   c.OrganizationNode
              JOIN PERSON.Person p
                ON p.BusinessEntityID = e.BusinessEntityID
             WHERE c.OrganizationNode IS NOT NULL
               AND c.RecursionLevel < 25
        )
        SELECT c.RecursionLevel, c.OrganizationNode,
               p.FirstName AS ManagerFirstName,
               p.LastName AS ManagerLastName, c.BusinessEntityID,
               c.FirstName, c.LastName
          FROM emp_cte c
          JOIN HUMANRESOURCES.Employee e
            ON REGEXP_REPLACE(c.OrganizationNode, '[^/]+/$', '') =
               e.OrganizationNode
          JOIN PERSON.Person p
            ON p.BusinessEntityID = e.BusinessEntityID
         ORDER BY c.RecursionLevel, c.OrganizationNode;
    DBMS_SQL.RETURN_RESULT(l_result);
END;
/

CREATE OR REPLACE PROCEDURE DBO.uspPrintError(
    p_ErrorNumber IN NUMBER DEFAULT NULL,
    p_ErrorSeverity IN NUMBER DEFAULT NULL,
    p_ErrorState IN NUMBER DEFAULT NULL,
    p_ErrorProcedure IN NVARCHAR2 DEFAULT NULL,
    p_ErrorLine IN NUMBER DEFAULT NULL,
    p_ErrorMessage IN NVARCHAR2 DEFAULT NULL
)
IS
BEGIN
    IF p_ErrorNumber IS NOT NULL THEN
        DBMS_OUTPUT.PUT_LINE(
            'Error ' || p_ErrorNumber ||
            ', Severity ' || NVL(TO_CHAR(p_ErrorSeverity), '-') ||
            ', State ' || NVL(TO_CHAR(p_ErrorState), '-') ||
            ', Procedure ' || NVL(p_ErrorProcedure, '-') ||
            ', Line ' || NVL(TO_CHAR(p_ErrorLine), '-'));
        DBMS_OUTPUT.PUT_LINE(p_ErrorMessage);
    END IF;
END;
/

CREATE OR REPLACE PROCEDURE DBO.uspLogError(
    p_ErrorLogID IN OUT NUMBER,
    p_ErrorNumber IN NUMBER DEFAULT NULL,
    p_ErrorSeverity IN NUMBER DEFAULT NULL,
    p_ErrorState IN NUMBER DEFAULT NULL,
    p_ErrorProcedure IN NVARCHAR2 DEFAULT NULL,
    p_ErrorLine IN NUMBER DEFAULT NULL,
    p_ErrorMessage IN NVARCHAR2 DEFAULT NULL,
    p_ReturnStatus OUT NUMBER
)
IS
BEGIN
    p_ErrorLogID := 0;
    p_ReturnStatus := 0;
    IF p_ErrorNumber IS NULL THEN
        RETURN;
    END IF;

    INSERT INTO DBO.ErrorLog
        (UserName, ErrorNumber, ErrorSeverity, ErrorState, ErrorProcedure,
         ErrorLine, ErrorMessage)
    VALUES
        (SYS_CONTEXT('USERENV', 'CURRENT_USER'), ABS(p_ErrorNumber),
         p_ErrorSeverity, p_ErrorState, SUBSTR(p_ErrorProcedure, 1, 126),
         p_ErrorLine, p_ErrorMessage)
    RETURNING ErrorLogID INTO p_ErrorLogID;
EXCEPTION
    WHEN OTHERS THEN
        p_ErrorLogID := 0;
        p_ReturnStatus := -1;
        DBMS_OUTPUT.PUT_LINE(
            'An error occurred in stored procedure uspLogError.');
        DBO.uspPrintError(
            p_ErrorNumber => SQLCODE,
            p_ErrorMessage => SQLERRM);
END;
/

CREATE OR REPLACE PROCEDURE DBO.uspSearchCandidateResumes(
    p_SearchString IN NVARCHAR2,
    p_UseInflectional IN NUMBER DEFAULT 0,
    p_UseThesaurus IN NUMBER DEFAULT 0,
    p_Language IN NUMBER DEFAULT 0
)
IS
    l_result SYS_REFCURSOR;
BEGIN
    OPEN l_result FOR
        SELECT jc.JobCandidateID, 1000 AS "RANK"
          FROM HUMANRESOURCES.JobCandidate jc
         WHERE p_SearchString IS NOT NULL
           AND jc.Resume IS NOT NULL
            AND XMLExists(
                  '//text()[contains(lower-case(.), lower-case($term))]'
                  PASSING jc.Resume, p_SearchString AS "term")
         ORDER BY jc.JobCandidateID;
    DBMS_SQL.RETURN_RESULT(l_result);
END;
/

GRANT EXECUTE ON DBO.uspLogError TO HUMANRESOURCES;

CREATE OR REPLACE PROCEDURE HUMANRESOURCES.uspUpdateEmployeeHireInfo(
    p_BusinessEntityID IN NUMBER,
    p_JobTitle IN NVARCHAR2,
    p_HireDate IN DATE,
    p_RateChangeDate IN TIMESTAMP,
    p_Rate IN NUMBER,
    p_PayFrequency IN NUMBER,
    p_CurrentFlag IN NUMBER
)
IS
    l_error_id NUMBER := 0;
    l_status NUMBER := 0;
BEGIN
    SAVEPOINT EmployeeHireInfoSave;
    UPDATE HUMANRESOURCES.Employee
       SET JobTitle = p_JobTitle,
           HireDate = p_HireDate,
           CurrentFlag = p_CurrentFlag
     WHERE BusinessEntityID = p_BusinessEntityID;

    INSERT INTO HUMANRESOURCES.EmployeePayHistory
        (BusinessEntityID, RateChangeDate, Rate, PayFrequency)
    VALUES
        (p_BusinessEntityID, p_RateChangeDate, p_Rate, p_PayFrequency);
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK TO EmployeeHireInfoSave;
        DBO.uspLogError(
            l_error_id, SQLCODE, NULL, NULL,
            'HumanResources.uspUpdateEmployeeHireInfo', NULL, SQLERRM,
            l_status);
END;
/

CREATE OR REPLACE PROCEDURE HUMANRESOURCES.uspUpdateEmployeeLogin(
    p_BusinessEntityID IN NUMBER,
    p_OrganizationNode IN VARCHAR2,
    p_LoginID IN NVARCHAR2,
    p_JobTitle IN NVARCHAR2,
    p_HireDate IN DATE,
    p_CurrentFlag IN NUMBER
)
IS
    l_error_id NUMBER := 0;
    l_status NUMBER := 0;
BEGIN
    IF p_OrganizationNode IS NOT NULL
       AND NOT REGEXP_LIKE(
           p_OrganizationNode, '^(/(-?[0-9]+/)+|/)$') THEN
        RAISE_APPLICATION_ERROR(-20001, 'Invalid OrganizationNode path');
    END IF;

    UPDATE HUMANRESOURCES.Employee
       SET OrganizationNode = p_OrganizationNode,
           LoginID = p_LoginID,
           JobTitle = p_JobTitle,
           HireDate = p_HireDate,
           CurrentFlag = p_CurrentFlag
     WHERE BusinessEntityID = p_BusinessEntityID;
EXCEPTION
    WHEN OTHERS THEN
        DBO.uspLogError(
            l_error_id, SQLCODE, NULL, NULL,
            'HumanResources.uspUpdateEmployeeLogin', NULL, SQLERRM,
            l_status);
END;
/

CREATE OR REPLACE PROCEDURE HUMANRESOURCES.uspUpdateEmployeePersonalInfo(
    p_BusinessEntityID IN NUMBER,
    p_NationalIDNumber IN NVARCHAR2,
    p_BirthDate IN DATE,
    p_MaritalStatus IN NCHAR,
    p_Gender IN NCHAR
)
IS
    l_error_id NUMBER := 0;
    l_status NUMBER := 0;
BEGIN
    UPDATE HUMANRESOURCES.Employee
       SET NationalIDNumber = p_NationalIDNumber,
           BirthDate = p_BirthDate,
           MaritalStatus = p_MaritalStatus,
           Gender = p_Gender
     WHERE BusinessEntityID = p_BusinessEntityID;
EXCEPTION
    WHEN OTHERS THEN
        DBO.uspLogError(
            l_error_id, SQLCODE, NULL, NULL,
            'HumanResources.uspUpdateEmployeePersonalInfo', NULL, SQLERRM,
            l_status);
END;
/

DECLARE
    l_errors PLS_INTEGER;
BEGIN
    SELECT COUNT(*)
      INTO l_errors
      FROM ALL_ERRORS
     WHERE (OWNER = 'DBO' AND NAME IN (
                'UFNGETACCOUNTINGSTARTDATE', 'UFNGETACCOUNTINGENDDATE',
                'UFNGETDOCUMENTSTATUSTEXT', 'UFNGETPURCHASEORDERSTATUSTEXT',
                'UFNGETSALESORDERSTATUSTEXT', 'UFNGETPRODUCTDEALERPRICE',
                'UFNGETPRODUCTLISTPRICE', 'UFNGETPRODUCTSTANDARDCOST',
                'UFNGETSTOCK', 'UFNLEADINGZEROS', 'UFNGETCONTACTINFORMATION',
                'USPGETBILLOFMATERIALS', 'USPGETWHEREUSEDPRODUCTID',
                'USPGETEMPLOYEEMANAGERS', 'USPGETMANAGEREMPLOYEES',
                'USPPRINTERROR', 'USPLOGERROR', 'USPSEARCHCANDIDATERESUMES'))
        OR (OWNER = 'HUMANRESOURCES' AND NAME IN (
                'USPUPDATEEMPLOYEEHIREINFO', 'USPUPDATEEMPLOYEELOGIN',
                'USPUPDATEEMPLOYEEPERSONALINFO'));
    IF l_errors > 0 THEN
        RAISE_APPLICATION_ERROR(-20002,
            'One or more AdventureWorks routines have compilation errors; inspect ALL_ERRORS.');
    END IF;
END;
/

PROMPT Oracle routines created: 11 functions (10 scalar, 1 pipelined) and 10 procedures.
EXIT SUCCESS
