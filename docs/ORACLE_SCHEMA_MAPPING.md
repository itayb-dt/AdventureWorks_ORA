# AdventureWorks2025 Oracle schema mapping

This document describes the Oracle implementation generated from the
AdventureWorks2025 OLTP catalog. SQL Server is used as a staging source for
both structure and data; it is not required by the resulting Oracle database.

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

The table definitions contain 486 columns, including 39 identity columns and
10 computed columns implemented as Oracle virtual columns. The current load
copies **760,167 rows** from the Microsoft sample into all 71 tables; `DBO.ERRORLOG`
is empty in that source backup. See the
[table catalog](ORACLE_TABLE_CATALOG.md) for descriptions and exact per-table
counts.

Referential integrity is in `scripts/oracle/02_create_constraints.sql`: 71
primary keys, one unique key, 90 foreign keys, 87 static check constraints,
and 11 additional checks to preserve SQL Server `bit` value restrictions. Two
SQL Server date-relative checks on `HumanResources.Employee` are implemented
by Oracle triggers because Oracle does not allow `SYSDATE` in a check
constraint. The current object scripts also provide all 20 source views, 11
functions, 10 procedures, 10 table triggers, and one database DDL audit
trigger.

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
| `hierarchyid` | `VARCHAR2(4000)` | Stores a textual hierarchy path; SQL Server hierarchy methods are not present. |
| SQL Server alias types | Their declared base type | Examples include `Name`, `Flag`, and `AccountNumber`. |
| `IDENTITY(seed, increment)` | Oracle identity column | Source seed and increment are carried into the DDL. |
| Computed column | Oracle virtual column | The expression is rewritten in Oracle SQL. |

Defaults are translated to Oracle expressions where applicable, including `GETDATE()` to `SYSTIMESTAMP` and `NEWID()` to `SYS_GUID()`. Oracle dictionary views report several `XMLTYPE` columns as virtual; the verification script excludes those when counting the 10 source computed columns.

## Naming and integrity differences

- Oracle owners and unquoted identifiers are uppercase; source table and column names are otherwise retained where possible.
- The source column `Database Version` is named `DatabaseVersion` in Oracle because a space would require a quoted identifier.
- Oracle reserved/problematic column names are quoted in the table DDL (for example, `"GROUP"`, `"SIZE"`, and `"COMMENT"`).
- Oracle Database 19c limits identifiers to 30 bytes. Constraint names that exceed this limit are shortened to a stable prefix plus an eight-character hash. Table names and column names are not shortened.
- Oracle treats zero-length character strings as `NULL`. The source has 10 empty values in nullable `dbo.DatabaseLog.Schema` and 4 in non-nullable `Production.Document.FileExtension`; Oracle normalizes empty strings to `NULL`, so `Production.Document.FileExtension` is nullable in Oracle.
- Cross-owner `REFERENCES` grants are included before the foreign keys are created.
- SQL Server's `ProductInventory.Shelf LIKE '[A-Za-z]'` check is expressed using Oracle string-length and uppercase range checks.
- The source checks `CK_Employee_BirthDate` and `CK_Employee_HireDate` depend on the current date. They cannot be Oracle `CHECK` constraints and are enforced by row triggers.
- `scripts/oracle/06_create_indexes.sql` creates 92 Oracle B-tree indexes. The source has 93 non-constraint B-tree indexes and eight XML indexes; one source unique index duplicates the `Production.Document.RowGuid` unique constraint, and the eight SQL Server XML indexes have no direct counterpart in this build. The `ProductReview` source index's included `Comments` column maps to `NCLOB`, which Oracle cannot store as an index key or included column; its searchable key columns are indexed.

## Installation and verification

Follow the step-by-step
[Oracle data migration guide](ORACLE_DATA_MIGRATION.md). For a fresh
installation, the order is:

1. `scripts/oracle/00_create_schemas.sql`
2. `scripts/oracle/01_create_tables.sql`
3. `scripts/oracle/load_from_mssql.py`
4. `scripts/oracle/02_create_constraints.sql`
5. `scripts/oracle/03_create_views.sql`
6. `scripts/oracle/04_create_routines.sql`
7. `scripts/oracle/05_create_triggers.sql`
8. `scripts/oracle/06_create_indexes.sql`
9. `scripts/oracle/07_create_ddl_audit_trigger.sql`
10. `scripts/oracle/tests/verify_tables.sql`
11. `scripts/oracle/tests/verify_data.sql`
12. `scripts/oracle/tests/verify_objects.sql`

The schema test checks table/column, identity, virtual-column, and constraint
inventories. The data test compares exact Oracle row counts with the current
Microsoft source and checks that keys are enabled and validated. The object
test checks the source object inventory, compilation, and basic view
execution. These are basic schema/data checks, not full application behavior
or performance tests.
