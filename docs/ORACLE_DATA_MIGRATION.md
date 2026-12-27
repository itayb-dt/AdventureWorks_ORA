# Load AdventureWorks2025 into Oracle

This guide copies the latest AdventureWorks2025 OLTP sample from the optional
SQL Server staging database into the Oracle schemas. SQL Server is used only
as a migration source; the completed Oracle database is independent.

## Prerequisites

- Restore Microsoft's current `AdventureWorks2025.bak` into a SQL Server 2025
  database named `AdventureWorks2025`. See
  [SQL Server staging](SQL_SERVER_STAGING.md).
- Create an Oracle target that has the six owners and 71 tables. For a fresh
  target, run `00_create_schemas.sql` and then `01_create_tables.sql`; **do not
  run the constraints script yet**.
- Use Python 3.9 or later and SQL*Plus or SQLcl.
- The migration account must read the source tables and query SQL Server
  metadata. The Oracle account must see all six owners, insert into their
  tables, and alter identity columns. `SYSTEM` works for the local Oracle Free
  setup; use an appropriately privileged administrator in a cloud database.
- The target tables must be empty. The loader refuses to insert into populated
  tables rather than risk duplicating data.

For an optional local Oracle Free container, see
[Oracle Database Free setup](ORACLE_DATABASE_FREE.md). A cloud Oracle
connection can be used instead by changing `ORACLE_DSN`.

## Install the migration dependencies

From the repository root:

```sh
python3 -m venv /tmp/adventureworks-migration-venv
source /tmp/adventureworks-migration-venv/bin/activate
python -m pip install -r scripts/oracle/requirements-migration.txt
```

## Configure connection credentials

Set the SQL Server and Oracle connection details in the current terminal. The
password prompts below avoid putting credentials in shell history:

```sh
export MSSQL_HOST=localhost
export MSSQL_PORT=1433
export MSSQL_USER=sa
export MSSQL_DATABASE=AdventureWorks2025
read -s MSSQL_PASSWORD
export MSSQL_PASSWORD

export ORACLE_DSN=localhost:1521/FREEPDB1
export ORACLE_USER=SYSTEM
read -s ORACLE_PASSWORD
export ORACLE_PASSWORD
```

Enter the respective database password when prompted. Change the host, port,
service name, and user to match your setup. Do not save credentials in this
repository.

## Create and load the database

Connect to the Oracle PDB as an administrator, create the owners and tables:

```text
sqlplus system@//localhost:1521/FREEPDB1
@scripts/oracle/00_create_schemas.sql
@scripts/oracle/01_create_tables.sql
```

Return to the repository-root terminal where the migration variables are set.
First check source/target compatibility and the parent-first load order:

```sh
/tmp/adventureworks-migration-venv/bin/python scripts/oracle/load_from_mssql.py --dry-run
```

The dry run reports all 71 source tables and the number of rows in each. It
does not insert data and can be run even if the Oracle tables are already
populated. When the inventory check succeeds, run the load:

```sh
/tmp/adventureworks-migration-venv/bin/python scripts/oracle/load_from_mssql.py
```

The loader transfers data in foreign-key-safe order, compares fetched row
counts with the source, and reseeds all 39 Oracle identity columns. The load
uses one Oracle transaction; on an insert or row-count error, it rolls back
the data transaction and reports the table and error. Identity reseeding
occurs after the data commit.

After the data load, apply integrity constraints, create the Oracle program
objects and indexes, then run the verification scripts:

```text
@scripts/oracle/02_create_constraints.sql
@scripts/oracle/03_create_views.sql
@scripts/oracle/04_create_routines.sql
@scripts/oracle/05_create_triggers.sql
@scripts/oracle/06_create_indexes.sql
@scripts/oracle/07_create_ddl_audit_trigger.sql
@scripts/oracle/tests/verify_tables.sql
@scripts/oracle/tests/verify_data.sql
@scripts/oracle/tests/verify_objects.sql
```

The loader reads trusted foreign-key relationships from SQL Server when the
Oracle constraints have not yet been created. If all 90 Oracle foreign keys
already exist and are enabled and validated, it instead derives the load
order from Oracle. A partial Oracle foreign-key installation is rejected.

## Basic verification

All three verification scripts must print `PASS` and finish successfully:

- `verify_tables.sql` checks six owners, 71 tables, 486 columns, identity and
  virtual-column counts, and enabled/validated keys and checks.
- `verify_data.sql` compares exact row counts for every table against the
  current Microsoft backup (**760,167 baseline rows**), accounting for the
  optional generated sales workload and additional DDL audit records. It also
  verifies all 90 foreign keys and 72 primary/unique keys are enabled and
  validated.
- The index script creates 92 B-tree indexes. The eight source XML indexes
  are omitted, and one redundant unique source index is already enforced by
  an Oracle unique constraint. See the
  [schema mapping](ORACLE_SCHEMA_MAPPING.md) for details.
- `verify_objects.sql` checks all 20 views, 11 functions, 10 procedures, 10
  table triggers, one database DDL audit trigger, and 164 usable indexes,
  including partition-level usability for partitioned indexes; it also queries
  each view.

The sample has 70 nonempty tables. `DBO.ERRORLOG` is intentionally empty in
the Microsoft backup. See the
[table catalog](ORACLE_TABLE_CATALOG.md) for the per-table counts and
migration notes. These are basic structural and data-presence checks, not a
full application behavior or performance test.

## Optional partitioned sales workload

The optional generator adds one million synthetic 2026 order headers and four
million detail lines, with one monthly batch for October, November, and
December (through December 27). Each order has four detail lines. The existing
sample data stays in place.

It converts `SALES.SALESORDERHEADER` to monthly interval partitioning on
`OrderDate` and reference-partitions `SALES.SALESORDERDETAIL` by its order
foreign key. Older sample orders are retained in a history partition. Each
generated detail also receives the transaction-history row and customer
purchase-total update normally produced by the sales-detail trigger; the
trigger is temporarily disabled during bulk inserts and re-enabled afterward.

Run this only when the database has no concurrent writers. Connect to the
target PDB as an administrator, after creating the schemas and loading the
base data, then applying constraints, triggers, and indexes:

```text
@scripts/oracle/08_generate_sales_orders.sql 333333 333333 333334
@scripts/oracle/tests/verify_generated_sales_orders.sql
@scripts/oracle/tests/verify_data.sql
```

The three arguments are the October, November, and December header counts.
The script can be rerun with the same counts; it skips complete months and
extends complete orders if a monthly target is larger. The verifier checks
row counts, month partitions, generated totals, transaction-history rows,
and referential integrity.

Oracle AI Database 26ai Free supports partitioning. Other Oracle editions and
cloud services differ; check the target's
[partitioning availability](https://docs.oracle.com/en/database/oracle/oracle-database/26/dblic/Licensing-Information.html)
before using this optional workload.

If Microsoft publishes a different AdventureWorks2025 backup, regenerate the
expected counts in `verify_data.sql` and the
[table catalog](ORACLE_TABLE_CATALOG.md) from that exact source before
publishing the updated migration.
