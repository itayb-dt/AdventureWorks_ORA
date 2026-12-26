# AdventureWorks program-object mapping

This document summarizes the Oracle equivalents of the AdventureWorks2025
OLTP program objects. The scripts are intended to be run after the tables,
data, and integrity constraints. Exact object names, compilation status, and
basic view execution are checked by
[`verify_objects.sql`](../scripts/oracle/tests/verify_objects.sql).

## Object inventory

| Oracle object type | Count | Script |
| --- | ---: | --- |
| Views | 20 | `scripts/oracle/03_create_views.sql` |
| Functions | 11 (10 scalar, 1 pipelined table function) | `scripts/oracle/04_create_routines.sql` |
| Procedures | 10 | `scripts/oracle/04_create_routines.sql` |
| Table triggers | 10 | `scripts/oracle/05_create_triggers.sql` |
| Database DDL audit trigger | 1 | `scripts/oracle/07_create_ddl_audit_trigger.sql` |
| Secondary B-tree indexes | 92 | `scripts/oracle/06_create_indexes.sql` |

The 20 views are distributed across `HUMANRESOURCES` (6), `PERSON` (2),
`PRODUCTION` (3), `PURCHASING` (2), and `SALES` (7). All 11 functions are
owned by `DBO`; the procedures are split between `DBO` (7) and
`HUMANRESOURCES` (3). The ten table triggers are owned by `HUMANRESOURCES` (1), `PERSON` (1),
`PRODUCTION` (2), `PURCHASING` (4), and `SALES` (2). The database DDL trigger
is owned by `SYS`, filters events to the six sample owners, and writes them to
`DBO.DATABASELOG`.

## Behavioral adaptations

- SQL Server `SCHEMABINDING` has no direct Oracle equivalent.
- SQL Server XML methods in views are translated to Oracle `XMLTABLE` and
  Oracle XML operations. Long text values use `NCLOB`; XML storage and query
  behavior are not identical across the engines.
- SQL Server date conversions use Oracle date/timestamp types. Oracle's
  `DATE` includes a time component, and legacy SQL Server rounding may differ.
- The table-valued function is a pipelined Oracle function with SQL collection
  types. Query it through Oracle's `TABLE(...)` collection syntax.
- SQL Server procedures that return implicit result sets use Oracle result-set
  mechanisms. Search behavior is approximated with Oracle text matching;
  results are not guaranteed to rank or match identically to SQL Server.
- Hierarchical data uses the textual paths stored in the migrated
  `OrganizationNode` column; SQL Server `hierarchyid` methods are not present.
- Error logging uses Oracle error handling. Trigger errors use Oracle
  application errors rather than SQL Server severity-10 messages, and an
  Oracle trigger cannot roll back the caller's entire transaction or reproduce
  all SQL Server error-context behavior.
- The two employee date-relative rules that cannot be expressed as Oracle
  `CHECK` constraints are enforced by Oracle trigger logic.
- The SQL Server database-level DDL audit trigger is implemented as a SYS-owned
  Oracle `AFTER DDL ON DATABASE` trigger (run its setup script as SYSDBA). It
  records DDL only for the six sample schemas so unrelated PDB activity is not
  collected. Its event XML records Oracle event,
  dictionary object, login, and SQL-text fields rather than SQL Server's
  `EVENTDATA()` XML shape.
- The purchase-detail update trigger preserves the source audit-row
  multiplicity.

These scripts port the current source objects; they do not reproduce SQL
Server-specific execution plans, optimizer hints, security contexts, or every
error-message detail. See the source-to-Oracle datatype and schema notes in
[`ORACLE_SCHEMA_MAPPING.md`](ORACLE_SCHEMA_MAPPING.md).
