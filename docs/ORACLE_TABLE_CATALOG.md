# AdventureWorks2025 Oracle table catalog

This catalog describes the 71 Oracle tables populated from the Microsoft
AdventureWorks2025 OLTP sample. Row counts were compared exactly with the
SQL Server source; the complete check is in
[`verify_data.sql`](../scripts/oracle/tests/verify_data.sql). General datatype
conversions are documented once in
[`ORACLE_SCHEMA_MAPPING.md`](ORACLE_SCHEMA_MAPPING.md).

The row counts below describe the Microsoft source dataset. The optional
high-volume generator adds synthetic rows to `SALES.SALESORDERHEADER`,
`SALES.SALESORDERDETAIL`, and `PRODUCTION.TRANSACTIONHISTORY`; DDL audit rows
also vary with setup operations.

| Oracle owner | Table | Description | Rows | Table-specific migration notes |
| --- | --- | --- | ---: | --- |
| `DBO` | `AWBUILDVERSION` | Sample database version and release metadata. | 1 | Source column `Database Version` is `DATABASEVERSION` in Oracle. |
| `DBO` | `DATABASELOG` | Audit records for database definition changes. | 927 | Ten source empty strings in `Schema` become Oracle `NULL`. |
| `DBO` | `ERRORLOG` | Error details recorded by the sample's error-logging routine. | 0 | Empty in the supplied sample backup. |
| `HUMANRESOURCES` | `DEPARTMENT` | Department names and groupings. | 16 | — |
| `HUMANRESOURCES` | `EMPLOYEE` | Employee identity, job, organization, and compensation details. | 290 | `OrganizationNode` is stored as a textual hierarchy path; two date-relative source checks still need trigger equivalents. |
| `HUMANRESOURCES` | `EMPLOYEEDEPARTMENTHISTORY` | Effective-dated employee department and role assignments. | 296 | — |
| `HUMANRESOURCES` | `EMPLOYEEPAYHISTORY` | Effective-dated employee pay rates. | 316 | — |
| `HUMANRESOURCES` | `JOBCANDIDATE` | Applicant and résumé records. | 13 | — |
| `HUMANRESOURCES` | `SHIFT` | Work shift definitions and hours. | 3 | — |
| `PERSON` | `ADDRESS` | Street and postal addresses. | 19,614 | `SpatialLocation` uses `MDSYS.SDO_GEOMETRY` and requires Oracle Spatial support. |
| `PERSON` | `ADDRESSTYPE` | Address category lookup values. | 6 | — |
| `PERSON` | `BUSINESSENTITY` | Shared identifiers for people, stores, and vendors. | 20,777 | — |
| `PERSON` | `BUSINESSENTITYADDRESS` | Links business entities to addresses and address types. | 19,614 | — |
| `PERSON` | `BUSINESSENTITYCONTACT` | Links business entities to people and contact roles. | 909 | — |
| `PERSON` | `CONTACTTYPE` | Business contact role lookup values. | 20 | — |
| `PERSON` | `COUNTRYREGION` | Country and region codes and names. | 238 | — |
| `PERSON` | `EMAILADDRESS` | Email addresses associated with people. | 19,972 | — |
| `PERSON` | `PASSWORD` | One-way password hashes and related authentication metadata. | 19,972 | — |
| `PERSON` | `PERSON` | People represented in employee, customer, and vendor relationships. | 19,972 | `AdditionalContactInfo` uses Oracle `XMLTYPE`. |
| `PERSON` | `PERSONPHONE` | Phone numbers and phone types associated with people. | 19,972 | — |
| `PERSON` | `PHONENUMBERTYPE` | Phone number category lookup values. | 3 | — |
| `PERSON` | `STATEPROVINCE` | State and province names, codes, and country links. | 181 | — |
| `PRODUCTION` | `BILLOFMATERIALS` | Parent/component relationships used to assemble products. | 2,679 | — |
| `PRODUCTION` | `CULTURE` | Language and culture codes. | 8 | — |
| `PRODUCTION` | `DOCUMENT` | Product-related maintenance documents and metadata. | 12 | Four empty source `FileExtension` values become `NULL`; the Oracle column is nullable. `DocumentSummary` uses `XMLTYPE`. |
| `PRODUCTION` | `ILLUSTRATION` | Product assembly illustrations. | 5 | `Diagram` uses Oracle `XMLTYPE`. |
| `PRODUCTION` | `LOCATION` | Manufacturing and inventory locations. | 14 | — |
| `PRODUCTION` | `PRODUCT` | Products sold or used to manufacture other products. | 504 | — |
| `PRODUCTION` | `PRODUCTCATEGORY` | Top-level product categories. | 4 | — |
| `PRODUCTION` | `PRODUCTCOSTHISTORY` | Effective-dated product standard costs. | 395 | — |
| `PRODUCTION` | `PRODUCTDESCRIPTION` | Product descriptions in multiple languages. | 762 | — |
| `PRODUCTION` | `PRODUCTDOCUMENT` | Links products to supporting documents. | 32 | — |
| `PRODUCTION` | `PRODUCTINVENTORY` | Product quantities at individual locations. | 1,069 | — |
| `PRODUCTION` | `PRODUCTLISTPRICEHISTORY` | Effective-dated product list prices. | 395 | — |
| `PRODUCTION` | `PRODUCTMODEL` | Product model and catalog information. | 128 | `CatalogDescription` uses Oracle `XMLTYPE`. |
| `PRODUCTION` | `PRODUCTMODELILLUSTRATION` | Links product models to illustrations. | 7 | — |
| `PRODUCTION` | `PRODUCTMODELPRODUCTDESCRIPTIONCULTURE` | Links model descriptions to their cultures. | 762 | — |
| `PRODUCTION` | `PRODUCTPHOTO` | Product image content and metadata. | 101 | Large binary values use Oracle `BLOB`. |
| `PRODUCTION` | `PRODUCTPRODUCTPHOTO` | Links products to product photos. | 504 | — |
| `PRODUCTION` | `PRODUCTREVIEW` | Customer reviews of products. | 4 | The source index's included `Comments` column maps to `NCLOB` and cannot be indexed in Oracle; the key columns are retained. |
| `PRODUCTION` | `PRODUCTSUBCATEGORY` | Product subcategories within a category. | 37 | — |
| `PRODUCTION` | `SCRAPREASON` | Manufacturing scrap reason lookup values. | 16 | — |
| `PRODUCTION` | `TRANSACTIONHISTORY` | Current-year product inventory transaction records. | 113,443 | — |
| `PRODUCTION` | `TRANSACTIONHISTORYARCHIVE` | Archived product inventory transactions. | 89,253 | — |
| `PRODUCTION` | `UNITMEASURE` | Unit of measure codes and names. | 38 | — |
| `PRODUCTION` | `WORKORDER` | Manufacturing work orders for products. | 72,591 | — |
| `PRODUCTION` | `WORKORDERROUTING` | Work-order operations, locations, and scheduled times. | 67,131 | — |
| `PURCHASING` | `PRODUCTVENDOR` | Links products to the vendors that supply them. | 460 | — |
| `PURCHASING` | `PURCHASEORDERDETAIL` | Product lines, quantities, and prices on purchase orders. | 8,845 | — |
| `PURCHASING` | `PURCHASEORDERHEADER` | Supplier, status, and date details for purchase orders. | 4,012 | — |
| `PURCHASING` | `SHIPMETHOD` | Purchase-order shipping method lookup values. | 5 | — |
| `PURCHASING` | `VENDOR` | Supplier details and purchasing status. | 104 | — |
| `SALES` | `COUNTRYREGIONCURRENCY` | Links countries and regions to their currencies. | 109 | — |
| `SALES` | `CREDITCARD` | Credit card metadata used in sample sales records. | 19,118 | — |
| `SALES` | `CURRENCY` | Currency codes and names. | 105 | — |
| `SALES` | `CURRENCYRATE` | Dated currency exchange rates. | 13,532 | — |
| `SALES` | `CUSTOMER` | Individual and reseller customer records. | 19,820 | — |
| `SALES` | `PERSONCREDITCARD` | Links people to their stored credit card records. | 19,118 | — |
| `SALES` | `SALESORDERDETAIL` | Product, quantity, price, and discount lines for orders. | 121,317 | — |
| `SALES` | `SALESORDERHEADER` | Customer, dates, totals, and status for sales orders. | 31,465 | — |
| `SALES` | `SALESORDERHEADERSALESREASON` | Links sales orders to recorded purchase reasons. | 27,647 | — |
| `SALES` | `SALESPERSON` | Sales representative, territory, and quota details. | 17 | — |
| `SALES` | `SALESPERSONQUOTAHISTORY` | Sales representative quota history. | 163 | — |
| `SALES` | `SALESREASON` | Sales order reason codes and descriptions. | 10 | — |
| `SALES` | `SALESTAXRATE` | Tax rates associated with sales territories. | 29 | — |
| `SALES` | `SALESTERRITORY` | Sales territory names, regions, and targets. | 10 | — |
| `SALES` | `SALESTERRITORYHISTORY` | Effective-dated sales representative territory assignments. | 17 | — |
| `SALES` | `SHOPPINGCARTITEM` | Items in online carts not yet submitted as orders. | 3 | — |
| `SALES` | `SPECIALOFFER` | Discount offers and their validity periods. | 16 | — |
| `SALES` | `SPECIALOFFERPRODUCT` | Links products to applicable special offers. | 538 | — |
| `SALES` | `STORE` | Reseller customer and sales territory details. | 701 | — |
| **Total** | **71 tables** |  | **760,167** | **70 nonempty tables; `DBO.ERRORLOG` is empty.** |

The counts describe Microsoft's AdventureWorks2025 OLTP backup. The Oracle
verification script checks the loaded row count for each table, rather than
relying on potentially stale Oracle optimizer statistics.

On the local Oracle Free instance used to validate this migration, the six
schema owners occupy approximately **159 MB** of Oracle segments after loading
the data, constraints, program objects, and secondary indexes. Oracle's
tablespace datafiles are larger because they also include shared database
infrastructure; storage allocation varies by Oracle version and configuration.

The database-level DDL audit trigger is installed after the migration scripts,
so the catalog's `DBO.DATABASELOG` count is the imported baseline. Subsequent
DDL against the six sample owners appends Oracle audit records to that table.
