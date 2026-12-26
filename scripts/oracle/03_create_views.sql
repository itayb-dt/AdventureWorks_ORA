-- Oracle translations of the 20 AdventureWorks2025 OLTP views.
-- After creating schemas/tables, connect as a PDB administrator to FREEPDB1
-- and run from the repository root:
--   @scripts/oracle/03_create_views.sql
-- XML is queried with XMLTABLE; Oracle DATE is used for SQL Server datetime
-- conversions. SQL Server SCHEMABINDING has no direct Oracle equivalent.
-- Oracle's empty-string-is-NULL behavior also applies to results.
WHENEVER SQLERROR EXIT SQL.SQLCODE
SET DEFINE OFF

-- Views owned by one schema need direct SELECT grants for referenced
-- cross-schema tables (Oracle does not use roles to resolve view privileges).
GRANT SELECT ON Person.Person TO HumanResources;
GRANT SELECT ON Person.BusinessEntityAddress TO HumanResources;
GRANT SELECT ON Person.Address TO HumanResources;
GRANT SELECT ON Person.StateProvince TO HumanResources;
GRANT SELECT ON Person.CountryRegion TO HumanResources;
GRANT SELECT ON Person.PersonPhone TO HumanResources;
GRANT SELECT ON Person.PhoneNumberType TO HumanResources;
GRANT SELECT ON Person.EmailAddress TO HumanResources;

GRANT SELECT ON Person.BusinessEntityAddress TO Purchasing;
GRANT SELECT ON Person.Address TO Purchasing;
GRANT SELECT ON Person.StateProvince TO Purchasing;
GRANT SELECT ON Person.CountryRegion TO Purchasing;
GRANT SELECT ON Person.AddressType TO Purchasing;
GRANT SELECT ON Person.BusinessEntityContact TO Purchasing;
GRANT SELECT ON Person.ContactType TO Purchasing;
GRANT SELECT ON Person.Person TO Purchasing;
GRANT SELECT ON Person.EmailAddress TO Purchasing;
GRANT SELECT ON Person.PersonPhone TO Purchasing;
GRANT SELECT ON Person.PhoneNumberType TO Purchasing;

GRANT SELECT ON HumanResources.Employee TO Sales;
GRANT SELECT ON Person.Person TO Sales;
GRANT SELECT ON Person.BusinessEntityAddress TO Sales;
GRANT SELECT ON Person.Address TO Sales;
GRANT SELECT ON Person.StateProvince TO Sales;
GRANT SELECT ON Person.CountryRegion TO Sales;
GRANT SELECT ON Person.AddressType TO Sales;
GRANT SELECT ON Person.EmailAddress TO Sales;
GRANT SELECT ON Person.PersonPhone TO Sales;
GRANT SELECT ON Person.PhoneNumberType TO Sales;
GRANT SELECT ON Person.BusinessEntityContact TO Sales;
GRANT SELECT ON Person.ContactType TO Sales;

CREATE OR REPLACE VIEW HumanResources.vEmployee (
  "BusinessEntityID", "Title", "FirstName", "MiddleName", "LastName", "Suffix",
  "JobTitle", "PhoneNumber", "PhoneNumberType", "EmailAddress", "EmailPromotion",
  "AddressLine1", "AddressLine2", "City", "StateProvinceName", "PostalCode",
  "CountryRegionName", "AdditionalContactInfo"
) AS
SELECT e.BusinessEntityID, p.Title, p.FirstName, p.MiddleName, p.LastName, p.Suffix,
       e.JobTitle, pp.PhoneNumber, pnt.Name, ea.EmailAddress, p.EmailPromotion,
       a.AddressLine1, a.AddressLine2, a.City, sp.Name, a.PostalCode, cr.Name,
       p.AdditionalContactInfo
FROM HumanResources.Employee e
JOIN Person.Person p ON p.BusinessEntityID = e.BusinessEntityID
JOIN Person.BusinessEntityAddress bea ON bea.BusinessEntityID = e.BusinessEntityID
JOIN Person.Address a ON a.AddressID = bea.AddressID
JOIN Person.StateProvince sp ON sp.StateProvinceID = a.StateProvinceID
JOIN Person.CountryRegion cr ON cr.CountryRegionCode = sp.CountryRegionCode
LEFT JOIN Person.PersonPhone pp ON pp.BusinessEntityID = p.BusinessEntityID
LEFT JOIN Person.PhoneNumberType pnt ON pnt.PhoneNumberTypeID = pp.PhoneNumberTypeID
LEFT JOIN Person.EmailAddress ea ON ea.BusinessEntityID = p.BusinessEntityID;

CREATE OR REPLACE VIEW HumanResources.vEmployeeDepartment (
  "BusinessEntityID", "Title", "FirstName", "MiddleName", "LastName", "Suffix",
  "JobTitle", "Department", "GroupName", "StartDate"
) AS
SELECT e.BusinessEntityID, p.Title, p.FirstName, p.MiddleName, p.LastName, p.Suffix,
       e.JobTitle, d.Name, d.GroupName, edh.StartDate
FROM HumanResources.Employee e
JOIN Person.Person p ON p.BusinessEntityID = e.BusinessEntityID
JOIN HumanResources.EmployeeDepartmentHistory edh
  ON edh.BusinessEntityID = e.BusinessEntityID
JOIN HumanResources.Department d ON d.DepartmentID = edh.DepartmentID
WHERE edh.EndDate IS NULL;

CREATE OR REPLACE VIEW HumanResources.vEmployeeDepartmentHistory (
  "BusinessEntityID", "Title", "FirstName", "MiddleName", "LastName", "Suffix",
  "Shift", "Department", "GroupName", "StartDate", "EndDate"
) AS
SELECT e.BusinessEntityID, p.Title, p.FirstName, p.MiddleName, p.LastName, p.Suffix,
       s.Name, d.Name, d.GroupName, edh.StartDate, edh.EndDate
FROM HumanResources.Employee e
JOIN Person.Person p ON p.BusinessEntityID = e.BusinessEntityID
JOIN HumanResources.EmployeeDepartmentHistory edh
  ON edh.BusinessEntityID = e.BusinessEntityID
JOIN HumanResources.Department d ON d.DepartmentID = edh.DepartmentID
JOIN HumanResources.Shift s ON s.ShiftID = edh.ShiftID;

CREATE OR REPLACE VIEW HumanResources.vJobCandidate (
  "JobCandidateID", "BusinessEntityID", "Name.Prefix", "Name.First", "Name.Middle",
  "Name.Last", "Name.Suffix", "Skills", "Addr.Type", "Addr.Loc.CountryRegion",
  "Addr.Loc.State", "Addr.Loc.City", "Addr.PostalCode", "EMail", "WebSite",
  "ModifiedDate"
) AS
SELECT jc.JobCandidateID, jc.BusinessEntityID, r.NamePrefix, r.NameFirst,
       r.NameMiddle, r.NameLast, r.NameSuffix, r.Skills, r.AddrType,
       r.CountryRegion, r.StateName, r.CityName, r.PostalCode, r.Email, r.WebSite,
       jc.ModifiedDate
FROM HumanResources.JobCandidate jc
CROSS APPLY XMLTABLE(
  XMLNAMESPACES(DEFAULT 'http://schemas.microsoft.com/sqlserver/2004/07/adventure-works/Resume'),
  '/Resume' PASSING jc.Resume
  COLUMNS
    NamePrefix    VARCHAR2(30)  PATH 'string((Name/Name.Prefix)[1])',
    NameFirst     VARCHAR2(30)  PATH 'string((Name/Name.First)[1])',
    NameMiddle    VARCHAR2(30)  PATH 'string((Name/Name.Middle)[1])',
    NameLast      VARCHAR2(30)  PATH 'string((Name/Name.Last)[1])',
    NameSuffix    VARCHAR2(30)  PATH 'string((Name/Name.Suffix)[1])',
    Skills        NCLOB         PATH 'string((Skills)[1])',
    AddrType      VARCHAR2(30)  PATH 'string((Address/Addr.Type)[1])',
    CountryRegion VARCHAR2(100) PATH 'string((Address/Addr.Location/Location/Loc.CountryRegion)[1])',
    StateName     VARCHAR2(100) PATH 'string((Address/Addr.Location/Location/Loc.State)[1])',
    CityName      VARCHAR2(100) PATH 'string((Address/Addr.Location/Location/Loc.City)[1])',
    PostalCode    VARCHAR2(20)  PATH 'string((Address/Addr.PostalCode)[1])',
    Email         NCLOB         PATH 'string((EMail)[1])',
    WebSite       NCLOB         PATH 'string((WebSite)[1])'
) r;

CREATE OR REPLACE VIEW HumanResources.vJobCandidateEducation (
  "JobCandidateID", "Edu.Level", "Edu.StartDate", "Edu.EndDate", "Edu.Degree",
  "Edu.Major", "Edu.Minor", "Edu.GPA", "Edu.GPAScale", "Edu.School",
  "Edu.Loc.CountryRegion", "Edu.Loc.State", "Edu.Loc.City"
) AS
SELECT jc.JobCandidateID, edu.EduLevel,
       TO_DATE(SUBSTR(REPLACE(edu.StartDateText, 'Z', ''), 1, 10), 'YYYY-MM-DD'),
       TO_DATE(SUBSTR(REPLACE(edu.EndDateText, 'Z', ''), 1, 10), 'YYYY-MM-DD'),
       edu.DegreeName, edu.MajorName, edu.MinorName, edu.GPA, edu.GPAScale,
       edu.SchoolName, edu.CountryRegion, edu.StateName, edu.CityName
FROM HumanResources.JobCandidate jc
CROSS APPLY XMLTABLE(
  XMLNAMESPACES(DEFAULT 'http://schemas.microsoft.com/sqlserver/2004/07/adventure-works/Resume'),
  '/Resume/Education' PASSING jc.Resume
  COLUMNS
    EduLevel      NCLOB         PATH 'string((Edu.Level)[1])',
    StartDateText VARCHAR2(40)  PATH 'string((Edu.StartDate)[1])',
    EndDateText   VARCHAR2(40)  PATH 'string((Edu.EndDate)[1])',
    DegreeName    VARCHAR2(50)  PATH 'string((Edu.Degree)[1])',
    MajorName     VARCHAR2(50)  PATH 'string((Edu.Major)[1])',
    MinorName     VARCHAR2(50)  PATH 'string((Edu.Minor)[1])',
    GPA           VARCHAR2(5)   PATH 'string((Edu.GPA)[1])',
    GPAScale      VARCHAR2(5)   PATH 'string((Edu.GPAScale)[1])',
    SchoolName    VARCHAR2(100) PATH 'string((Edu.School)[1])',
    CountryRegion VARCHAR2(100) PATH 'string((Edu.Location/Location/Loc.CountryRegion)[1])',
    StateName     VARCHAR2(100) PATH 'string((Edu.Location/Location/Loc.State)[1])',
    CityName      VARCHAR2(100) PATH 'string((Edu.Location/Location/Loc.City)[1])'
) edu;

CREATE OR REPLACE VIEW HumanResources.vJobCandidateEmployment (
  "JobCandidateID", "Emp.StartDate", "Emp.EndDate", "Emp.OrgName", "Emp.JobTitle",
  "Emp.Responsibility", "Emp.FunctionCategory", "Emp.IndustryCategory",
  "Emp.Loc.CountryRegion", "Emp.Loc.State", "Emp.Loc.City"
) AS
SELECT jc.JobCandidateID,
       TO_DATE(SUBSTR(REPLACE(emp.StartDateText, 'Z', ''), 1, 10), 'YYYY-MM-DD'),
       TO_DATE(SUBSTR(REPLACE(emp.EndDateText, 'Z', ''), 1, 10), 'YYYY-MM-DD'),
       emp.OrgName, emp.JobTitle, emp.Responsibility, emp.FunctionCategory,
       emp.IndustryCategory, emp.CountryRegion, emp.StateName, emp.CityName
FROM HumanResources.JobCandidate jc
CROSS APPLY XMLTABLE(
  XMLNAMESPACES(DEFAULT 'http://schemas.microsoft.com/sqlserver/2004/07/adventure-works/Resume'),
  '/Resume/Employment' PASSING jc.Resume
  COLUMNS
    StartDateText   VARCHAR2(40)  PATH 'string((Emp.StartDate)[1])',
    EndDateText     VARCHAR2(40)  PATH 'string((Emp.EndDate)[1])',
    OrgName         VARCHAR2(100) PATH 'string((Emp.OrgName)[1])',
    JobTitle        VARCHAR2(100) PATH 'string((Emp.JobTitle)[1])',
    Responsibility  NCLOB         PATH 'string((Emp.Responsibility)[1])',
    FunctionCategory NCLOB        PATH 'string((Emp.FunctionCategory)[1])',
    IndustryCategory NCLOB        PATH 'string((Emp.IndustryCategory)[1])',
    CountryRegion   NCLOB         PATH 'string((Emp.Location/Location/Loc.CountryRegion)[1])',
    StateName       NCLOB         PATH 'string((Emp.Location/Location/Loc.State)[1])',
    CityName        NCLOB          PATH 'string((Emp.Location/Location/Loc.City)[1])'
) emp;

CREATE OR REPLACE VIEW Person.vAdditionalContactInfo (
  "BusinessEntityID", "FirstName", "MiddleName", "LastName", "TelephoneNumber",
  "TelephoneSpecialInstructions", "Street", "City", "StateProvince", "PostalCode",
  "CountryRegion", "HomeAddressSpecialInstructions", "EMailAddress",
  "EMailSpecialInstructions", "EMailTelephoneNumber", "rowguid", "ModifiedDate"
) AS
SELECT p.BusinessEntityID, p.FirstName, p.MiddleName, p.LastName,
       ci.TelephoneNumber, TRIM(ci.TelephoneInstructions), ci.Street, ci.City,
       ci.StateProvince, ci.PostalCode, ci.CountryRegion,
       ci.HomeInstructions, ci.EmailAddress, TRIM(ci.EmailInstructions),
       ci.EmailTelephone, p.rowguid, p.ModifiedDate
FROM Person.Person p
OUTER APPLY XMLTABLE(
  XMLNAMESPACES(
    'http://schemas.microsoft.com/sqlserver/2004/07/adventure-works/ContactInfo' AS "ci",
    'http://schemas.microsoft.com/sqlserver/2004/07/adventure-works/ContactTypes' AS "act"
  ),
  '/ci:AdditionalContactInfo' PASSING p.AdditionalContactInfo
  COLUMNS
    TelephoneNumber      VARCHAR2(50)  PATH 'string((act:telephoneNumber/act:number)[1])',
    TelephoneInstructions NCLOB        PATH 'string((act:telephoneNumber/act:SpecialInstructions/text())[1])',
    Street               VARCHAR2(50)  PATH 'string((act:homePostalAddress/act:Street)[1])',
    City                 VARCHAR2(50)  PATH 'string((act:homePostalAddress/act:City)[1])',
    StateProvince        VARCHAR2(50)  PATH 'string((act:homePostalAddress/act:StateProvince)[1])',
    PostalCode           VARCHAR2(50)  PATH 'string((act:homePostalAddress/act:PostalCode)[1])',
    CountryRegion        VARCHAR2(50)  PATH 'string((act:homePostalAddress/act:CountryRegion)[1])',
    HomeInstructions     NCLOB         PATH 'string((act:homePostalAddress/act:SpecialInstructions/text())[1])',
    EmailAddress         VARCHAR2(128) PATH 'string((act:eMail/act:eMailAddress)[1])',
    EmailInstructions    NCLOB         PATH 'string((act:eMail/act:SpecialInstructions/text())[1])',
    EmailTelephone       VARCHAR2(50)  PATH 'string((act:eMail/act:SpecialInstructions/act:telephoneNumber/act:number)[1])'
) ci
WHERE p.AdditionalContactInfo IS NOT NULL;

CREATE OR REPLACE VIEW Person.vStateProvinceCountryRegion (
  "StateProvinceID", "StateProvinceCode", "IsOnlyStateProvinceFlag",
  "StateProvinceName", "TerritoryID", "CountryRegionCode", "CountryRegionName"
) AS
SELECT sp.StateProvinceID, sp.StateProvinceCode, sp.IsOnlyStateProvinceFlag,
       sp.Name, sp.TerritoryID, cr.CountryRegionCode, cr.Name
FROM Person.StateProvince sp
JOIN Person.CountryRegion cr ON cr.CountryRegionCode = sp.CountryRegionCode;

CREATE OR REPLACE VIEW Production.vProductAndDescription (
  "ProductID", "Name", "ProductModel", "CultureID", "Description"
) AS
SELECT p.ProductID, p.Name, pm.Name, pmx.CultureID, pd.Description
FROM Production.Product p
JOIN Production.ProductModel pm ON pm.ProductModelID = p.ProductModelID
JOIN Production.ProductModelProductDescriptionCulture pmx
  ON pmx.ProductModelID = pm.ProductModelID
JOIN Production.ProductDescription pd
  ON pd.ProductDescriptionID = pmx.ProductDescriptionID;

CREATE OR REPLACE VIEW Production.vProductModelCatalogDescription (
  "ProductModelID", "Name", "Summary", "Manufacturer", "Copyright", "ProductURL",
  "WarrantyPeriod", "WarrantyDescription", "NoOfYears", "MaintenanceDescription",
  "Wheel", "Saddle", "Pedal", "BikeFrame", "Crankset", "PictureAngle",
  "PictureSize", "ProductPhotoID", "Material", "Color", "ProductLine", "Style",
  "RiderExperience", "rowguid", "ModifiedDate"
) AS
SELECT pm.ProductModelID, pm.Name, x.Summary, x.Manufacturer, x.Copyright,
       x.ProductURL, x.WarrantyPeriod, x.WarrantyDescription, x.NoOfYears,
       x.MaintenanceDescription, x.Wheel, x.Saddle, x.Pedal, x.BikeFrame,
       x.Crankset, x.PictureAngle, x.PictureSize, x.ProductPhotoID, x.Material,
       x.Color, x.ProductLine, x.Style, x.RiderExperience, pm.rowguid, pm.ModifiedDate
FROM Production.ProductModel pm
CROSS APPLY XMLTABLE(
  XMLNAMESPACES(
    'http://schemas.microsoft.com/sqlserver/2004/07/adventure-works/ProductModelDescription' AS "p1",
    'http://www.w3.org/1999/xhtml' AS "html",
    'http://schemas.microsoft.com/sqlserver/2004/07/adventure-works/ProductModelWarrAndMain' AS "wm",
    'http://www.adventure-works.com/schemas/OtherFeatures' AS "wf"
  ),
  '/p1:ProductDescription' PASSING pm.CatalogDescription
  COLUMNS
    Summary               NCLOB         PATH 'string((/p1:ProductDescription/p1:Summary/html:p)[1])',
    Manufacturer          NCLOB         PATH 'string((/p1:ProductDescription/p1:Manufacturer/p1:Name)[1])',
    Copyright             VARCHAR2(30)  PATH 'string((/p1:ProductDescription/p1:Manufacturer/p1:Copyright)[1])',
    ProductURL            VARCHAR2(256) PATH 'string((/p1:ProductDescription/p1:Manufacturer/p1:ProductURL)[1])',
    WarrantyPeriod        VARCHAR2(256) PATH 'string((/p1:ProductDescription/p1:Features/wm:Warranty/wm:WarrantyPeriod)[1])',
    WarrantyDescription   VARCHAR2(256) PATH 'string((/p1:ProductDescription/p1:Features/wm:Warranty/wm:Description)[1])',
    NoOfYears             VARCHAR2(256) PATH 'string((/p1:ProductDescription/p1:Features/wm:Maintenance/wm:NoOfYears)[1])',
    MaintenanceDescription VARCHAR2(256) PATH 'string((/p1:ProductDescription/p1:Features/wm:Maintenance/wm:Description)[1])',
    Wheel                 VARCHAR2(256) PATH 'string((/p1:ProductDescription/p1:Features/wf:wheel)[1])',
    Saddle                VARCHAR2(256) PATH 'string((/p1:ProductDescription/p1:Features/wf:saddle)[1])',
    Pedal                 VARCHAR2(256) PATH 'string((/p1:ProductDescription/p1:Features/wf:pedal)[1])',
    BikeFrame             NCLOB         PATH 'string((/p1:ProductDescription/p1:Features/wf:BikeFrame)[1])',
    Crankset              VARCHAR2(256) PATH 'string((/p1:ProductDescription/p1:Features/wf:crankset)[1])',
    PictureAngle          VARCHAR2(256) PATH 'string((/p1:ProductDescription/p1:Picture/p1:Angle)[1])',
    PictureSize           VARCHAR2(256) PATH 'string((/p1:ProductDescription/p1:Picture/p1:Size)[1])',
    ProductPhotoID        VARCHAR2(256) PATH 'string((/p1:ProductDescription/p1:Picture/p1:ProductPhotoID)[1])',
    Material              VARCHAR2(256) PATH 'string((/p1:ProductDescription/p1:Specifications/Material)[1])',
    Color                 VARCHAR2(256) PATH 'string((/p1:ProductDescription/p1:Specifications/Color)[1])',
    ProductLine           VARCHAR2(256) PATH 'string((/p1:ProductDescription/p1:Specifications/ProductLine)[1])',
    Style                 VARCHAR2(256) PATH 'string((/p1:ProductDescription/p1:Specifications/Style)[1])',
    RiderExperience       VARCHAR2(1024) PATH 'string((/p1:ProductDescription/p1:Specifications/RiderExperience)[1])'
) x
WHERE pm.CatalogDescription IS NOT NULL;

CREATE OR REPLACE VIEW Production.vProductModelInstructions (
  "ProductModelID", "Name", "Instructions", "LocationID", "SetupHours",
  "MachineHours", "LaborHours", "LotSize", "Step", "rowguid", "ModifiedDate"
) AS
SELECT pm.ProductModelID, pm.Name, instr.Instructions, loc.LocationID,
       loc.SetupHours, loc.MachineHours, loc.LaborHours, loc.LotSize,
       stepinfo.Step, pm.rowguid, pm.ModifiedDate
FROM Production.ProductModel pm
CROSS APPLY XMLTABLE(
  XMLNAMESPACES(DEFAULT 'http://schemas.microsoft.com/sqlserver/2004/07/adventure-works/ProductModelManuInstructions'),
  '/root/Location' PASSING pm.Instructions
  COLUMNS
    LocationXml XMLTYPE      PATH '.',
    LocationID  NUMBER(10,0) PATH '@LocationID',
    SetupHours  NUMBER(9,4)  PATH '@SetupHours',
    MachineHours NUMBER(9,4) PATH '@MachineHours',
    LaborHours  NUMBER(9,4)  PATH '@LaborHours',
    LotSize     NUMBER(10,0) PATH '@LotSize'
) loc
CROSS APPLY XMLTABLE(
  XMLNAMESPACES(DEFAULT 'http://schemas.microsoft.com/sqlserver/2004/07/adventure-works/ProductModelManuInstructions'),
  '/root' PASSING pm.Instructions
  COLUMNS Instructions NCLOB PATH 'string((text())[1])'
) instr
CROSS APPLY XMLTABLE(
  XMLNAMESPACES(DEFAULT 'http://schemas.microsoft.com/sqlserver/2004/07/adventure-works/ProductModelManuInstructions'),
  '/Location/step' PASSING loc.LocationXml
  COLUMNS Step VARCHAR2(1024) PATH 'string(.)'
) stepinfo;

CREATE OR REPLACE VIEW Purchasing.vVendorWithAddresses (
  "BusinessEntityID", "Name", "AddressType", "AddressLine1", "AddressLine2",
  "City", "StateProvinceName", "PostalCode", "CountryRegionName"
) AS
SELECT v.BusinessEntityID, v.Name, at.Name, a.AddressLine1, a.AddressLine2,
       a.City, sp.Name, a.PostalCode, cr.Name
FROM Purchasing.Vendor v
JOIN Person.BusinessEntityAddress bea ON bea.BusinessEntityID = v.BusinessEntityID
JOIN Person.Address a ON a.AddressID = bea.AddressID
JOIN Person.StateProvince sp ON sp.StateProvinceID = a.StateProvinceID
JOIN Person.CountryRegion cr ON cr.CountryRegionCode = sp.CountryRegionCode
JOIN Person.AddressType at ON at.AddressTypeID = bea.AddressTypeID;

CREATE OR REPLACE VIEW Purchasing.vVendorWithContacts (
  "BusinessEntityID", "Name", "ContactType", "Title", "FirstName", "MiddleName",
  "LastName", "Suffix", "PhoneNumber", "PhoneNumberType", "EmailAddress",
  "EmailPromotion"
) AS
SELECT v.BusinessEntityID, v.Name, ct.Name, p.Title, p.FirstName, p.MiddleName,
       p.LastName, p.Suffix, pp.PhoneNumber, pnt.Name, ea.EmailAddress,
       p.EmailPromotion
FROM Purchasing.Vendor v
JOIN Person.BusinessEntityContact bec ON bec.BusinessEntityID = v.BusinessEntityID
JOIN Person.ContactType ct ON ct.ContactTypeID = bec.ContactTypeID
JOIN Person.Person p ON p.BusinessEntityID = bec.PersonID
LEFT JOIN Person.EmailAddress ea ON ea.BusinessEntityID = p.BusinessEntityID
LEFT JOIN Person.PersonPhone pp ON pp.BusinessEntityID = p.BusinessEntityID
LEFT JOIN Person.PhoneNumberType pnt ON pnt.PhoneNumberTypeID = pp.PhoneNumberTypeID;

CREATE OR REPLACE VIEW Sales.vIndividualCustomer (
  "BusinessEntityID", "Title", "FirstName", "MiddleName", "LastName", "Suffix",
  "PhoneNumber", "PhoneNumberType", "EmailAddress", "EmailPromotion", "AddressType",
  "AddressLine1", "AddressLine2", "City", "StateProvinceName", "PostalCode",
  "CountryRegionName", "Demographics"
) AS
SELECT p.BusinessEntityID, p.Title, p.FirstName, p.MiddleName, p.LastName, p.Suffix,
       pp.PhoneNumber, pnt.Name, ea.EmailAddress, p.EmailPromotion, at.Name,
       a.AddressLine1, a.AddressLine2, a.City, sp.Name, a.PostalCode, cr.Name,
       p.Demographics
FROM Person.Person p
JOIN Person.BusinessEntityAddress bea ON bea.BusinessEntityID = p.BusinessEntityID
JOIN Person.Address a ON a.AddressID = bea.AddressID
JOIN Person.StateProvince sp ON sp.StateProvinceID = a.StateProvinceID
JOIN Person.CountryRegion cr ON cr.CountryRegionCode = sp.CountryRegionCode
JOIN Person.AddressType at ON at.AddressTypeID = bea.AddressTypeID
JOIN Sales.Customer c ON c.PersonID = p.BusinessEntityID
LEFT JOIN Person.EmailAddress ea ON ea.BusinessEntityID = p.BusinessEntityID
LEFT JOIN Person.PersonPhone pp ON pp.BusinessEntityID = p.BusinessEntityID
LEFT JOIN Person.PhoneNumberType pnt ON pnt.PhoneNumberTypeID = pp.PhoneNumberTypeID
WHERE c.StoreID IS NULL;

CREATE OR REPLACE VIEW Sales.vPersonDemographics (
  "BusinessEntityID", "TotalPurchaseYTD", "DateFirstPurchase", "BirthDate",
  "MaritalStatus", "YearlyIncome", "Gender", "TotalChildren",
  "NumberChildrenAtHome", "Education", "Occupation", "HomeOwnerFlag",
  "NumberCarsOwned"
) AS
SELECT p.BusinessEntityID, d.TotalPurchaseYTD,
       TO_DATE(SUBSTR(REPLACE(d.DateFirstPurchaseText, 'Z', ''), 1, 10), 'YYYY-MM-DD'),
       TO_DATE(SUBSTR(REPLACE(d.BirthDateText, 'Z', ''), 1, 10), 'YYYY-MM-DD'),
       d.MaritalStatus, d.YearlyIncome, d.Gender, d.TotalChildren,
       d.NumberChildrenAtHome, d.Education, d.Occupation, d.HomeOwnerFlag,
       d.NumberCarsOwned
FROM Person.Person p
CROSS APPLY XMLTABLE(
  XMLNAMESPACES(DEFAULT 'http://schemas.microsoft.com/sqlserver/2004/07/adventure-works/IndividualSurvey'),
  '/IndividualSurvey' PASSING p.Demographics
  COLUMNS
    TotalPurchaseYTD     NUMBER(19,4)  PATH 'TotalPurchaseYTD',
    DateFirstPurchaseText VARCHAR2(40) PATH 'string(DateFirstPurchase)',
    BirthDateText        VARCHAR2(40) PATH 'string(BirthDate)',
    MaritalStatus        VARCHAR2(1)  PATH 'MaritalStatus',
    YearlyIncome         VARCHAR2(30) PATH 'YearlyIncome',
    Gender               VARCHAR2(1)  PATH 'Gender',
    TotalChildren        NUMBER(10,0) PATH 'TotalChildren',
    NumberChildrenAtHome NUMBER(10,0) PATH 'NumberChildrenAtHome',
    Education            VARCHAR2(30) PATH 'Education',
    Occupation           VARCHAR2(30) PATH 'Occupation',
    HomeOwnerFlag        NUMBER(1,0)  PATH 'HomeOwnerFlag',
    NumberCarsOwned      NUMBER(10,0) PATH 'NumberCarsOwned'
) d
WHERE p.Demographics IS NOT NULL;

CREATE OR REPLACE VIEW Sales.vSalesPerson (
  "BusinessEntityID", "Title", "FirstName", "MiddleName", "LastName", "Suffix",
  "JobTitle", "PhoneNumber", "PhoneNumberType", "EmailAddress", "EmailPromotion",
  "AddressLine1", "AddressLine2", "City", "StateProvinceName", "PostalCode",
  "CountryRegionName", "TerritoryName", "TerritoryGroup", "SalesQuota", "SalesYTD",
  "SalesLastYear"
) AS
SELECT s.BusinessEntityID, p.Title, p.FirstName, p.MiddleName, p.LastName, p.Suffix,
       e.JobTitle, pp.PhoneNumber, pnt.Name, ea.EmailAddress, p.EmailPromotion,
       a.AddressLine1, a.AddressLine2, a.City, sp.Name, a.PostalCode, cr.Name,
       st.Name, st."GROUP", s.SalesQuota, s.SalesYTD, s.SalesLastYear
FROM Sales.SalesPerson s
JOIN HumanResources.Employee e ON e.BusinessEntityID = s.BusinessEntityID
JOIN Person.Person p ON p.BusinessEntityID = s.BusinessEntityID
JOIN Person.BusinessEntityAddress bea ON bea.BusinessEntityID = s.BusinessEntityID
JOIN Person.Address a ON a.AddressID = bea.AddressID
JOIN Person.StateProvince sp ON sp.StateProvinceID = a.StateProvinceID
JOIN Person.CountryRegion cr ON cr.CountryRegionCode = sp.CountryRegionCode
LEFT JOIN Sales.SalesTerritory st ON st.TerritoryID = s.TerritoryID
LEFT JOIN Person.EmailAddress ea ON ea.BusinessEntityID = p.BusinessEntityID
LEFT JOIN Person.PersonPhone pp ON pp.BusinessEntityID = p.BusinessEntityID
LEFT JOIN Person.PhoneNumberType pnt ON pnt.PhoneNumberTypeID = pp.PhoneNumberTypeID;

CREATE OR REPLACE VIEW Sales.vSalesPersonSalesByFiscalYears (
  "SalesPersonID", "FullName", "JobTitle", "SalesTerritory", "2002", "2003", "2004"
) AS
SELECT SalesPersonID, FullName, JobTitle, SalesTerritory, "2002", "2003", "2004"
FROM (
  SELECT soh.SalesPersonID,
         p.FirstName || N' ' || COALESCE(p.MiddleName, N'') || N' ' || p.LastName AS FullName,
         e.JobTitle, st.Name AS SalesTerritory, soh.SubTotal,
         EXTRACT(YEAR FROM ADD_MONTHS(soh.OrderDate, 6)) AS FiscalYear
  FROM Sales.SalesPerson sp
  JOIN Sales.SalesOrderHeader soh ON soh.SalesPersonID = sp.BusinessEntityID
  JOIN Sales.SalesTerritory st ON st.TerritoryID = sp.TerritoryID
  JOIN HumanResources.Employee e ON e.BusinessEntityID = soh.SalesPersonID
  JOIN Person.Person p ON p.BusinessEntityID = sp.BusinessEntityID
)
PIVOT (
  SUM(SubTotal) FOR FiscalYear IN (
    2002 AS "2002", 2003 AS "2003", 2004 AS "2004"
  )
);

CREATE OR REPLACE VIEW Sales.vStoreWithAddresses (
  "BusinessEntityID", "Name", "AddressType", "AddressLine1", "AddressLine2",
  "City", "StateProvinceName", "PostalCode", "CountryRegionName"
) AS
SELECT s.BusinessEntityID, s.Name, at.Name, a.AddressLine1, a.AddressLine2,
       a.City, sp.Name, a.PostalCode, cr.Name
FROM Sales.Store s
JOIN Person.BusinessEntityAddress bea ON bea.BusinessEntityID = s.BusinessEntityID
JOIN Person.Address a ON a.AddressID = bea.AddressID
JOIN Person.StateProvince sp ON sp.StateProvinceID = a.StateProvinceID
JOIN Person.CountryRegion cr ON cr.CountryRegionCode = sp.CountryRegionCode
JOIN Person.AddressType at ON at.AddressTypeID = bea.AddressTypeID;

CREATE OR REPLACE VIEW Sales.vStoreWithContacts (
  "BusinessEntityID", "Name", "ContactType", "Title", "FirstName", "MiddleName",
  "LastName", "Suffix", "PhoneNumber", "PhoneNumberType", "EmailAddress",
  "EmailPromotion"
) AS
SELECT s.BusinessEntityID, s.Name, ct.Name, p.Title, p.FirstName, p.MiddleName,
       p.LastName, p.Suffix, pp.PhoneNumber, pnt.Name, ea.EmailAddress,
       p.EmailPromotion
FROM Sales.Store s
JOIN Person.BusinessEntityContact bec ON bec.BusinessEntityID = s.BusinessEntityID
JOIN Person.ContactType ct ON ct.ContactTypeID = bec.ContactTypeID
JOIN Person.Person p ON p.BusinessEntityID = bec.PersonID
LEFT JOIN Person.EmailAddress ea ON ea.BusinessEntityID = p.BusinessEntityID
LEFT JOIN Person.PersonPhone pp ON pp.BusinessEntityID = p.BusinessEntityID
LEFT JOIN Person.PhoneNumberType pnt ON pnt.PhoneNumberTypeID = pp.PhoneNumberTypeID;

CREATE OR REPLACE VIEW Sales.vStoreWithDemographics (
  "BusinessEntityID", "Name", "AnnualSales", "AnnualRevenue", "BankName",
  "BusinessType", "YearOpened", "Specialty", "SquareFeet", "Brands", "Internet",
  "NumberEmployees"
) AS
SELECT s.BusinessEntityID, s.Name, d.AnnualSales, d.AnnualRevenue, d.BankName,
       d.BusinessType, d.YearOpened, d.Specialty, d.SquareFeet, d.Brands,
       d.Internet, d.NumberEmployees
FROM Sales.Store s
OUTER APPLY XMLTABLE(
  XMLNAMESPACES(DEFAULT 'http://schemas.microsoft.com/sqlserver/2004/07/adventure-works/StoreSurvey'),
  '/StoreSurvey' PASSING s.Demographics
  COLUMNS
    AnnualSales    NUMBER(19,4)  PATH 'AnnualSales',
    AnnualRevenue  NUMBER(19,4)  PATH 'AnnualRevenue',
    BankName       VARCHAR2(50) PATH 'BankName',
    BusinessType   VARCHAR2(5)  PATH 'BusinessType',
    YearOpened     NUMBER(10,0) PATH 'YearOpened',
    Specialty      VARCHAR2(50) PATH 'Specialty',
    SquareFeet     NUMBER(10,0) PATH 'SquareFeet',
    Brands         VARCHAR2(30) PATH 'Brands',
    Internet       VARCHAR2(30) PATH 'Internet',
    NumberEmployees NUMBER(10,0) PATH 'NumberEmployees'
) d;

DECLARE
  l_valid_views PLS_INTEGER;
BEGIN
  SELECT COUNT(*)
  INTO l_valid_views
  FROM dba_objects
  WHERE object_type = 'VIEW'
    AND status = 'VALID'
    AND (owner, object_name) IN (
      ('HUMANRESOURCES','VEMPLOYEE'),
      ('HUMANRESOURCES','VEMPLOYEEDEPARTMENT'),
      ('HUMANRESOURCES','VEMPLOYEEDEPARTMENTHISTORY'),
      ('HUMANRESOURCES','VJOBCANDIDATE'),
      ('HUMANRESOURCES','VJOBCANDIDATEEDUCATION'),
      ('HUMANRESOURCES','VJOBCANDIDATEEMPLOYMENT'),
      ('PERSON','VADDITIONALCONTACTINFO'),
      ('PERSON','VSTATEPROVINCECOUNTRYREGION'),
      ('PRODUCTION','VPRODUCTANDDESCRIPTION'),
      ('PRODUCTION','VPRODUCTMODELCATALOGDESCRIPTION'),
      ('PRODUCTION','VPRODUCTMODELINSTRUCTIONS'),
      ('PURCHASING','VVENDORWITHADDRESSES'),
      ('PURCHASING','VVENDORWITHCONTACTS'),
      ('SALES','VINDIVIDUALCUSTOMER'),
      ('SALES','VPERSONDEMOGRAPHICS'),
      ('SALES','VSALESPERSON'),
      ('SALES','VSALESPERSONSALESBYFISCALYEARS'),
      ('SALES','VSTOREWITHADDRESSES'),
      ('SALES','VSTOREWITHCONTACTS'),
      ('SALES','VSTOREWITHDEMOGRAPHICS')
    );

  IF l_valid_views <> 20 THEN
    RAISE_APPLICATION_ERROR(-20001, 'Expected 20 valid views; found ' || l_valid_views);
  END IF;
END;
/
