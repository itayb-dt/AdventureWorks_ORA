# Oracle Data Pump backup

The primary database artifact is an Oracle Data Pump schema export (`.dmp`),
not Microsoft's SQL Server `.bak` file. It contains the six AdventureWorks
owners and their data and Oracle objects. SQL Server is not needed to restore
this export.

## Create a backup from local Oracle Free

After loading the data, applying the integrity constraints, creating
secondary indexes and installing the Oracle program objects, run:

```sh
bash scripts/oracle/export_datapump.sh
```

The script prompts for the local Oracle `SYSTEM` password, exports the six
owners, copies the dump and log into `backups/`, and prints the dump size and
SHA-256 checksum. It excludes Oracle user definitions so schema password
hashes are not embedded; create the six owner accounts separately when
restoring. It uses the database's native Data Pump compatibility level so XML
columns are included. It defaults to the container name `oracle-free` and PDB
`FREEPDB1`. Override these if needed:

```sh
ORACLE_CONTAINER=adventureworks-oracle-free ORACLE_PDB=FREEPDB1 \
  bash scripts/oracle/export_datapump.sh
```

Dump, ZIP archive, and log files in `backups/` are ignored by Git so large
binaries are not added to normal source history. A validated AdventureWorks2025
export is available as a [GitHub Release asset](https://github.com/itayb-dt/AdventureWorks_ORA/releases/download/oracle-backup-20261226/AdventureWorks2025_Oracle_20261226T234849Z.dmp).
It contains 71 tables and 760,167 rows and was exported from Oracle AI Database
26ai. It is not certified for older Oracle releases.

SHA-256:
`05dfbf961efe389013e67a8f358f6469eaecc6687bd6c95411417b57a71506a8`

## High-volume 2026 backup

The latest [GitHub Release](https://github.com/itayb-dt/AdventureWorks_ORA/releases/tag/oracle-backup-20261227)
offers the same verified export in two formats:

- [ZIP archive](https://github.com/itayb-dt/AdventureWorks_ORA/releases/download/oracle-backup-20261227/AdventureWorks2025_Oracle_20261227T131113Z.dmp.zip):
  **183,248,455 bytes** (about 174.8 MiB). Extract this file locally to get the
  `.dmp` before restoring.
- [Uncompressed Data Pump dump](https://github.com/itayb-dt/AdventureWorks_ORA/releases/download/oracle-backup-20261227/AdventureWorks2025_Oracle_20261227T131113Z.dmp):
  **695,660,544 bytes** (about 663.5 MiB).

Both contain the same 760,167-row Microsoft sample baseline plus one million
synthetic 2026 order headers, four million order details, and four million
matching transaction-history rows: **9,760,225 rows total**, including DDL
audit records. Sales-order headers are monthly interval-partitioned and
details are reference-partitioned.

SHA-256 (uncompressed `.dmp`):
`f70d855b5be8c96ac18c2879cf9496f2a257dc85117b15e7e99f81147bf1f8eb`

SHA-256 (ZIP archive):
`e9faacf68a29e3d583020c95982fc76431b22ecd6758baefe900b9e84a275437`

## Restore

Restore into a new or empty Oracle PDB. Create the six owner accounts first
with `scripts/oracle/00_create_schemas.sql`; do **not** pre-create the tables
or constraints, because those objects and their data are in the dump.

For the local Oracle Free container, first locate its Data Pump directory:

```sql
ALTER SESSION SET CONTAINER = FREEPDB1;
SELECT directory_path
FROM dba_directories
WHERE directory_name = 'DATA_PUMP_DIR';
```

If you downloaded the ZIP option, extract it first. For example:

```sh
unzip AdventureWorks2025_Oracle_20261227T131113Z.dmp.zip
```

Copy the resulting dump into that directory in the Oracle container:

```sh
docker cp backups/AdventureWorks2025_Oracle_<timestamp>.dmp \
  oracle-free:<DATA_PUMP_DIR>
```

Replace `<DATA_PUMP_DIR>` with the directory path returned by the SQL query.

Then connect to the target PDB and import the six schemas:

```sh
impdp system@//localhost:1521/FREEPDB1 \
  schemas=DBO,HUMANRESOURCES,PERSON,PRODUCTION,PURCHASING,SALES \
  directory=DATA_PUMP_DIR \
  dumpfile=AdventureWorks2025_Oracle_<timestamp>.dmp \
  logfile=AdventureWorks2025_Oracle_import.log
```

Enter the `SYSTEM` password when prompted. For other Oracle installations, use
their Data Pump directory and PDB service. The generated artifact is from the
current Oracle Database Free release and is not certified for import into
older Oracle releases; use the SQL migration scripts when targeting an older
database. After import, run
`scripts/oracle/07_create_ddl_audit_trigger.sql` as SYSDBA
to ensure the database-level trigger is installed; schema-mode exports do not
include SYS-owned database-level trigger metadata. Then run
`verify_tables.sql`, `verify_data.sql`, and `verify_objects.sql`.
The target must have the Oracle Spatial capability used by
`MDSYS.SDO_GEOMETRY`.

## Verify an export

The export log should end with a successful job-completion message. Record the
SHA-256 printed by the export script alongside any published release asset.
The dump can also be parsed without importing or changing objects by running
Data Pump Import with `SQLFILE=<output.sql>` against a test PDB; `SQLFILE`
writes the DDL preview without executing it.
