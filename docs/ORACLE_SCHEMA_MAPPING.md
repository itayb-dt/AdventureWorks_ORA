# AdventureWorks2025 Oracle schema mapping

This document describes the current empty-table Oracle implementation generated from the AdventureWorks2025 OLTP catalog. The SQL Server staging database is a source for structure only; no source rows are loaded by these scripts.

## Current inventory

The six SQL Server schemas are represented by six Oracle owners:

| Oracle owner | Tables |
| --- | ---: |
| `DBO` | 3 |
| `HUMANRESOURCES` | 6 |
| `PERSON` | 13 |
| `PRODUCTION` | 25 |
| `PURCHASING` | 5 |
| `SALES` | 19 |
| **Total** | **71** |

The table definitions contain 486 columns, including 39 identity columns and 10 computed columns implemented as Oracle virtual columns. Referential integrity is in `scripts/oracle/02_create_constraints.sql`: 71 primary keys, one unique key, 90 foreign keys, 87 static check constraints, and 11 additional checks to preserve SQL Server `bit` value restrictions. Two SQL Server date-relative checks on `HumanResources.Employee` are deferred to trigger work because Oracle does not allow `SYSDATE` in a check constraint.

Views, functions, procedures, triggers, and seed data are not part of this initial schema release. The tables remain empty after installation.

## Datatype and feature adaptations

| SQL Server source | Oracle representation | Notes |
| --- | --- | --- |
| `tinyint`, `smallint`, `int`, `bigint` | `NUMBER(3,0)`, `NUMBER(5,0)`, `NUMBER(10,0)`, `NUMBER(19,0)` | Preserves the source integer capacity; Oracle `NUMBER` does not inherently enforce the SQL Server integer range. |
| `bit` | `NUMBER(1,0)` | Source flags also receive `CHECK (column IN (0,1))` constraints because Oracle `NUMBER(1,0)` alone permits other single-digit values. |
| `decimal` / `numeric` | `NUMBER(p,s)` | Source precision and scale are retained where supported. |
| `money`, `smallmoney` | `NUMBER(19,4)`, `NUMBER(10,4)` | Fixed-point precision and scale are retained. |
| `char`, `varchar`, `nchar`, `nvarchar` | `CHAR`, `VARCHAR2`, `NCHAR`, `NVARCHAR2` | Oversized character columns use a LOB type. |
| `varchar(max)`, `text` | `CLOB` | Large character data. |
| `nvarchar(max)`, `ntext` | `NCLOB` | Large national-character data. |
| `date` | `DATE` | Oracle `DATE` also stores a time; the source date-only convention is midnight. |
| `datetime`, `datetime2` | `TIMESTAMP(3)` or the mapped source fractional precision | SQL Server legacy `datetime` rounding differs from Oracle timestamp precision. |
| `time` | `INTERVAL DAY(0) TO SECOND(7)` | Represents a time-of-day as an interval from midnight. |
| `uniqueidentifier` | `RAW(16)` | `NEWID()`/row-guid defaults use `SYS_GUID()`; GUID byte ordering and textual formatting are Oracle-specific. |
| `varbinary(max)`, `image` | `BLOB` | Large binary data. |
| `xml` | `XMLTYPE` | Oracle XML storage/query behavior is not identical to SQL Server XML. |
| `geography` | `MDSYS.SDO_GEOMETRY` | Requires Oracle Spatial support in the target database. |
| `hierarchyid` | `VARCHAR2(4000)` | Stores a textual hierarchy path; SQL Server hierarchy methods are not present in this table-only release. |
| SQL Server alias types | Their declared base type | Examples include `Name`, `Flag`, and `AccountNumber`. |
| `IDENTITY(seed, increment)` | Oracle identity column | Source seed and increment are carried into the DDL. |
| Computed column | Oracle virtual column | The expression is rewritten in Oracle SQL. |

Defaults are translated to Oracle expressions where applicable, including `GETDATE()` to `SYSTIMESTAMP` and `NEWID()` to `SYS_GUID()`. Oracle dictionary views report several `XMLTYPE` columns as virtual; the verification script excludes those when counting the 10 source computed columns.

## Naming and integrity differences

- Oracle owners and unquoted identifiers are uppercase; source table and column names are otherwise retained where possible.
- The source column `Database Version` is named `DatabaseVersion` in Oracle because a space would require a quoted identifier.
- Oracle reserved/problematic column names are quoted in the table DDL (for example, `"GROUP"`, `"SIZE"`, and `"COMMENT"`).
- Oracle Database 19c limits identifiers to 30 bytes. Constraint names that exceed this limit are shortened to a stable prefix plus an eight-character hash. Table names and column names are not shortened.
- Cross-owner `REFERENCES` grants are included before the foreign keys are created.
- SQL Server's `ProductInventory.Shelf LIKE '[A-Za-z]'` check is expressed using Oracle string-length and uppercase range checks.
- The source checks `CK_Employee_BirthDate` and `CK_Employee_HireDate` depend on the current date. They cannot be Oracle `CHECK` constraints and will need row triggers when trigger objects are implemented.

## Installation and verification

Run the schema scripts against the target PDB as a suitably privileged administrator:

1. `scripts/oracle/00_create_schemas.sql`
2. `scripts/oracle/01_create_tables.sql`
3. `scripts/oracle/02_create_constraints.sql`
4. `scripts/oracle/tests/verify_tables.sql`

The verification script checks all 486 expected owner/table/column combinations, empty tables, identity and virtual-column counts, and enabled/validated key, foreign-key, and check constraints. It is a basic schema sanity check, not a data-load or application behavior test.
