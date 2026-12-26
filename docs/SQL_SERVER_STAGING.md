# SQL Server 2025 staging environment

This guide creates a local SQL Server 2025 container and restores Microsoft's AdventureWorks2025 OLTP backup. SQL Server is a staging source for the Oracle conversion; the Oracle database will not depend on this container at runtime.

This is an infrequent setup: do it once to prepare the source database, or repeat it if the staging environment breaks or Microsoft publishes a newer sample version. It is not part of routine Oracle development.

The container appears under **Containers** in Rancher Desktop. It is a Docker container, not a separate VM.

## Prerequisites

- macOS with Rancher Desktop or Docker Desktop installed and running
- Docker CLI and Docker Compose
- The Docker engine/context you intend to use (Rancher Desktop uses the `rancher-desktop` context)

Rancher Desktop must use the Moby (`dockerd`) container engine for these Docker Compose commands. On Apple Silicon, this project runs SQL Server's `linux/amd64` image under emulation; enable Rosetta or the equivalent virtualization option if needed.

Check that the intended Docker engine is active:

```bash
docker context show
docker info --format 'OS={{.OSType}} Arch={{.Architecture}} Server={{.ServerVersion}}'
```

If using Rancher Desktop and another context is selected:

```bash
docker context use rancher-desktop
```

## 1. Prepare the staging directory

From the repository root:

```bash
cd scripts/staging
mkdir -p backup
```

The included [`docker-compose.yml`](../scripts/staging/docker-compose.yml) defines the SQL Server 2025 Developer container:

- Container name: `adventureworks-mssql-2025`
- Host port: `1433`
- Database files: persistent named Docker volume
- Backup mount: local `backup/` directory
- Test login: `sa`
- Test password: `AdventureWorks123!`

This password is for a local test environment only. Do not reuse it in a shared or production environment.

## 2. Download the AdventureWorks2025 backup

Download the current Microsoft OLTP backup into the mounted backup directory:

```bash
curl -fL --retry 3 \
  -o backup/AdventureWorks2025.bak \
  https://github.com/Microsoft/sql-server-samples/releases/download/adventureworks/AdventureWorks2025.bak
ls -lh backup/AdventureWorks2025.bak
```

The `.bak` file is ignored by Git and remains on the host if the container is removed.

## 3. Start SQL Server

Pull the SQL Server 2025 image and start the container:

```bash
docker compose pull
docker compose up -d
docker compose ps
```

In Rancher Desktop, refresh **Containers** and confirm `adventureworks-mssql-2025` is running. Wait for SQL Server initialization and inspect its log if it is not ready:

```bash
docker compose logs --tail=100 sqlserver
```

Verify SQL Server accepts a connection:

```bash
docker compose exec sqlserver /opt/mssql-tools18/bin/sqlcmd \
  -S localhost \
  -U sa \
  -P 'AdventureWorks123!' \
  -C \
  -Q "SELECT @@VERSION;"
```

The `-C` option trusts the container's development certificate. If the `mssql-tools18` path is unavailable, try `/opt/mssql-tools/bin/sqlcmd`.

## 4. Inspect and restore the backup

Check the backup's logical file names before restoring:

```bash
docker compose exec sqlserver /opt/mssql-tools18/bin/sqlcmd \
  -S localhost \
  -U sa \
  -P 'AdventureWorks123!' \
  -C \
  -Q "RESTORE FILELISTONLY FROM DISK='/var/opt/mssql/backup/AdventureWorks2025.bak';"
```

The current AdventureWorks2025 backup has logical names `AdventureWorks` and `AdventureWorks_log`. Restore it as `AdventureWorks2025`:

```bash
docker compose exec sqlserver /opt/mssql-tools18/bin/sqlcmd \
  -S localhost \
  -U sa \
  -P 'AdventureWorks123!' \
  -C \
  -Q "RESTORE DATABASE [AdventureWorks2025] FROM DISK='/var/opt/mssql/backup/AdventureWorks2025.bak' WITH FILE=1, MOVE 'AdventureWorks' TO '/var/opt/mssql/data/AdventureWorks2025.mdf', MOVE 'AdventureWorks_log' TO '/var/opt/mssql/data/AdventureWorks2025_log.ldf', NOUNLOAD, REPLACE, STATS=5;"
```

`REPLACE` overwrites an existing `AdventureWorks2025` database in this staging container. If the backup reports different logical file names, use the values returned by `RESTORE FILELISTONLY` in the `MOVE` clauses.

## 5. Verify the restored database

Check that SQL Server recognizes the database, inspect its file sizes, count user tables, and check a known table's row count:

```bash
docker compose exec sqlserver /opt/mssql-tools18/bin/sqlcmd \
  -S localhost \
  -U sa \
  -P 'AdventureWorks123!' \
  -C \
  -d AdventureWorks2025 \
  -Q "SELECT DB_NAME() AS database_name; SELECT state_desc FROM sys.databases WHERE name=DB_NAME(); SELECT COUNT(*) AS user_table_count FROM sys.tables WHERE is_ms_shipped=0; SELECT COUNT(*) AS enabled_trusted_foreign_keys FROM sys.foreign_keys WHERE is_disabled=0 AND is_not_trusted=0; SELECT COUNT_BIG(*) AS sales_order_count FROM Sales.SalesOrderHeader; SELECT COUNT_BIG(*) AS product_count FROM Production.Product; SELECT COUNT_BIG(*) AS person_count FROM Person.Person; SELECT name, type_desc, CAST(size * 8.0 / 1024 AS decimal(12,2)) AS file_size_mb FROM sys.database_files; EXEC sp_spaceused;"
```

For the current AdventureWorks2025 backup, expected results include:

- Database: `AdventureWorks2025`
- State: `ONLINE`
- User tables: **71**
- Enabled and trusted foreign keys: **90**
- Total rows across user tables: **760,167**
- Nonempty tables: **70**; the only empty table is `dbo.ErrorLog`
- Rows in `Sales.SalesOrderHeader`: **31,465**
- Rows in `Production.Product`: **504**
- Rows in `Person.Person`: **19,972**
- Data file: approximately **264 MB**
- Log file: approximately **72 MB**
- Total database file allocation: approximately **336 MB**
- `sp_spaceused` reports approximately **221,152 KB reserved** and **48.03 MB unallocated**

Allocated file sizes can vary after database growth or if the backup changes.

To check row counts for every table without scanning the table contents, query SQL Server's partition statistics:

```sql
SELECT s.name AS schema_name,
       t.name AS table_name,
       COALESCE(SUM(p.row_count), 0) AS row_count
FROM sys.tables AS t
JOIN sys.schemas AS s ON s.schema_id = t.schema_id
LEFT JOIN sys.dm_db_partition_stats AS p
  ON p.object_id = t.object_id
 AND p.index_id IN (0, 1)
WHERE t.is_ms_shipped = 0
GROUP BY s.name, t.name
ORDER BY s.name, t.name;
```

For the current backup, all tables except `dbo.ErrorLog` should have rows. The aggregate row count above is an exact `COUNT_BIG(*)` total from this restored copy; partition-statistics counts are intended as a quick verification and can be refreshed by SQL Server after modifications.

To list table names:

```bash
docker compose exec sqlserver /opt/mssql-tools18/bin/sqlcmd \
  -S localhost \
  -U sa \
  -P 'AdventureWorks123!' \
  -C \
  -d AdventureWorks2025 \
  -Q "SELECT s.name AS schema_name, t.name AS table_name FROM sys.tables AS t JOIN sys.schemas AS s ON s.schema_id=t.schema_id WHERE t.is_ms_shipped=0 ORDER BY s.name, t.name;"
```

Optional deeper check: run SQL Server's full database consistency check from the `master` database:

```bash
docker compose exec sqlserver /opt/mssql-tools18/bin/sqlcmd \
  -S localhost \
  -U sa \
  -P 'AdventureWorks123!' \
  -C \
  -d master \
  -Q "DBCC CHECKDB ('AdventureWorks2025');"
```

A clean database reports **0 allocation errors and 0 consistency errors**. This additional check was run against the restored sample database; the table and data checks above are the basic sanity check.

## 6. Connect from a client

Use these connection settings in Azure Data Studio, the SQL Server extension for Visual Studio Code, or another SQL Server client:

| Setting | Value |
| --- | --- |
| Server / host | `localhost` |
| Port | `1433` |
| Authentication | SQL Login |
| User | `sa` |
| Password | `AdventureWorks123!` |
| Database | `AdventureWorks2025` |
| Encrypt / trust server certificate | Enable trust for the local development certificate |

If `sqlcmd` is installed on the host, connect with:

```bash
sqlcmd -S localhost,1433 -U sa -P 'AdventureWorks123!' -C -d AdventureWorks2025
```

An application connection string can use:

```text
Server=localhost,1433;Database=AdventureWorks2025;User Id=sa;Password=AdventureWorks123!;Encrypt=True;TrustServerCertificate=True;
```

## 7. Stop, restart, or remove the environment

Stop and restart the container while retaining its database:

```bash
docker compose stop
docker compose start
```

Remove the container and network while retaining the named database volume:

```bash
docker compose down
```

To delete the container **and its database volume**, run this only when the database can be discarded:

```bash
docker compose down -v
```

The downloaded backup remains in `scripts/staging/backup/` in either case.

## Troubleshooting

- **Container does not start on Apple Silicon:** confirm the Docker engine supports amd64 emulation and enable Rosetta or equivalent virtualization.
- **Port 1433 is already in use:** stop the other service using that port or change the host side of the Compose port mapping, then connect using the new port.
- **SQL Server is not ready:** inspect `docker compose logs --tail=100 sqlserver` and wait for initialization to finish.
- **Backup file is not visible in SQL Server:** confirm it exists at `scripts/staging/backup/AdventureWorks2025.bak` on the host and re-create the container after verifying the Compose bind mount.
- **Restore reports a file-name mismatch:** run `RESTORE FILELISTONLY` and substitute its logical file names in both `MOVE` clauses.
