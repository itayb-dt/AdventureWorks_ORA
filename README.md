# AdventureWorks for Oracle

AdventureWorks_ORA is an educational Oracle Database implementation based on Microsoft's AdventureWorks sample database.

The Oracle model and seed data will use the latest available Microsoft sample as the reference: **AdventureWorks2025 OLTP**. The Microsoft data warehouse and lightweight editions may be used as secondary references for compatibility and data coverage.

The goal is to preserve the familiar AdventureWorks business domains and learning experience while using Oracle-native objects and conventions. This project is not a byte-for-byte import or a drop-in replacement for the Microsoft SQL Server implementation.

## Purpose

This repository is intended to provide a small, repeatable sample database for:

- Learning SQL and Oracle Database concepts
- Practicing joins, aggregation, transactions, analytics, and data modeling
- Developing Oracle applications and reports
- Running SQL tutorials and integration tests
- Comparing an enterprise OLTP data model across database platforms
- Testing database monitoring, alerts, performance, and observability
- Demonstrating the Oracle database and sample applications

## Unified demo environment

Database monitoring tests and application demonstrations must use the same Oracle database build and seed-data set. This creates a unified demo experience across tutorials, applications, monitoring dashboards, and integration tests.

The demo environment should provide:

- A repeatable Oracle database setup
- A consistent set of known records and data relationships
- Representative read, write, transaction, and reporting workloads
- Simple monitoring scenarios that exercise SQL activity, wait events, locks, errors, and resource usage
- An application configuration that connects to the Oracle database without environment-specific changes
- Test data that can be reset to a known state before demonstrations or test runs

Monitoring demonstrations should include both normal activity and controlled scenarios that produce measurable events, such as a running transaction, a blocked session, a slow query, or a recorded constraint violation. Avoid destructive or infrastructure-dependent scenarios unless they are documented and optional.

## Project status

The repository currently contains project documentation and the SQL Server staging Compose configuration. Oracle schema creation, seed data, and Oracle build scripts have not yet been published.

## Intended scope

The sample database will model the main AdventureWorks business areas as closely as practical:

- **HumanResources** - employees, departments, and organization
- **Person** - people, addresses, contacts, and phone numbers
- **Production** - products, categories, bills of materials, inventory, and work orders
- **Purchasing** - vendors, purchase orders, and vendor relationships
- **Sales** - customers, stores, sales orders, territories, and sales people

Future releases may add views, stored procedures, functions, triggers, indexes, constraints, and a larger data set.

## Microsoft source reference

The project is based on Microsoft's [AdventureWorks installation and configuration guide](https://learn.microsoft.com/en-us/sql/samples/adventureworks-install-configure?view=sql-server-ver17&tabs=ssms).

The latest reference editions published by Microsoft include:

- [AdventureWorks2025 OLTP](https://github.com/Microsoft/sql-server-samples/releases/download/adventureworks/AdventureWorks2025.bak) for transactional modeling
- [AdventureWorksDW2025](https://github.com/Microsoft/sql-server-samples/releases/download/adventureworks/AdventureWorksDW2025.bak) for analytical modeling
- [AdventureWorksLT2025](https://github.com/Microsoft/sql-server-samples/releases/download/adventureworks/AdventureWorksLT2025.bak) for a lightweight model

Microsoft also publishes [OLTP installation scripts](https://github.com/Microsoft/sql-server-samples/releases/download/adventureworks/AdventureWorks-oltp-install-script.zip) and [data warehouse installation scripts](https://github.com/Microsoft/sql-server-samples/releases/download/adventureworks/AdventureWorksDW-data-warehouse-install-script.zip).

This Oracle project will use the OLTP scripts and schema as the primary source of table structure and business relationships. The Microsoft backup files cannot be restored directly into Oracle. The Oracle implementation will require native Oracle DDL and seed-data conversion.

## Oracle conversion approach

The recommended build process uses SQL Server only as a staging source. It does not make SQL Server a runtime requirement for the Oracle sample database.

1. Start a local SQL Server 2025 Docker container.
2. Download and restore the latest `AdventureWorks2025` OLTP backup.
3. Inspect or generate Oracle-compatible table and column definitions from the staging database.
4. Create the Oracle schemas and tables.
5. Upload the source data in dependency-safe batches.
6. Add primary keys, foreign keys, unique constraints, and check constraints.
7. Create indexes and views.
8. Validate row counts and relationships.
9. Export or package the resulting Oracle scripts and seed data.

Creating referential constraints after the data load is intentional. It makes bulk loading predictable and allows a failed import to be corrected before relationships are enabled. Oracle constraints should still be enabled and enforced in the completed database.

This staged approach provides a reliable starting point for implementing the Oracle model while avoiding direct dependency on SQL Server-specific data types, procedures, or backup formats.

## Create the SQL Server 2025 staging environment

Docker is used only to restore the Microsoft sample and generate the Oracle conversion inputs. The resulting Oracle database does not require SQL Server.

For a standalone step-by-step guide to creating the container, restoring the backup, checking database size and table counts, and connecting from a client, see [SQL Server 2025 staging environment](docs/SQL_SERVER_STAGING.md).

### 1. Install Docker

Install and start Docker Desktop or Rancher Desktop for macOS. Rancher Desktop must use its Moby (`dockerd`) container engine for the Docker CLI and Compose instructions below.

Verify the installation:

```bash
docker --version
docker info
```

For Apple Silicon Macs, the SQL Server Linux image runs as `linux/amd64` under emulation. Enable Rosetta or the equivalent virtualization setting in Docker Desktop or Rancher Desktop if the container cannot start.

### 2. Use the Docker Compose file

The repository includes [`scripts/staging/docker-compose.yml`](scripts/staging/docker-compose.yml). It defines a SQL Server 2025 Developer container, maps port `1433`, persists database files in a named volume, and mounts `scripts/staging/backup` for the downloaded backup.

`AdventureWorks123!` is a test-only password. It meets SQL Server password complexity requirements and must be changed for any shared or publicly accessible environment.

### 3. Download the AdventureWorks2025 backup

From the repository root, create the staging backup directory and download the latest OLTP backup:

```bash
mkdir -p scripts/staging/backup
curl -L \
  -o scripts/staging/backup/AdventureWorks2025.bak \
  https://github.com/Microsoft/sql-server-samples/releases/download/adventureworks/AdventureWorks2025.bak
ls -lh scripts/staging/backup/AdventureWorks2025.bak
```

### 4. Start SQL Server

Change to `scripts/staging/`, then start the container:

```bash
cd scripts/staging
docker compose up -d
docker compose ps
```

Allow the container up to one minute to initialize. Check the SQL Server log:

```bash
docker compose logs --tail=100 sqlserver
```

The container is ready when SQL Server reports that it is accepting connections.

To stop and start the environment:

```bash
docker compose stop
docker compose start
```

The named volume retains the database between restarts. To remove both the container and its database volume:

```bash
docker compose down -v
```

This is destructive and should only be used when the staging database may be discarded.

### 5. Verify the SQL Server connection

Connect with SQL Server's `sqlcmd` tool inside the container:

```bash
docker compose exec sqlserver /opt/mssql-tools18/bin/sqlcmd \
  -S localhost \
  -U sa \
  -P 'AdventureWorks123!' \
  -C \
  -Q "SELECT @@VERSION;"
```

If `sqlcmd` uses the older tool path in a published image, try:

```bash
docker compose exec sqlserver /opt/mssql-tools/bin/sqlcmd \
  -S localhost \
  -U sa \
  -P 'AdventureWorks123!' \
  -C \
  -Q "SELECT @@VERSION;"
```

The host can also connect through port `1433` with Azure Data Studio, Visual Studio Code, or another SQL Server client.

### 6. Restore AdventureWorks2025

Inspect the backup metadata:

```bash
docker compose exec sqlserver /opt/mssql-tools18/bin/sqlcmd \
  -S localhost \
  -U sa \
  -P 'AdventureWorks123!' \
  -C \
  -Q "RESTORE HEADERONLY FROM DISK='/var/opt/mssql/backup/AdventureWorks2025.bak';"
```

Restore the database. The current AdventureWorks2025 backup uses the logical file names `AdventureWorks` and `AdventureWorks_log`:

```bash
docker compose exec sqlserver /opt/mssql-tools18/bin/sqlcmd \
  -S localhost \
  -U sa \
  -P 'AdventureWorks123!' \
  -C \
  -Q "RESTORE DATABASE [AdventureWorks2025] FROM DISK='/var/opt/mssql/backup/AdventureWorks2025.bak' WITH FILE=1, MOVE 'AdventureWorks' TO '/var/opt/mssql/data/AdventureWorks2025.mdf', MOVE 'AdventureWorks_log' TO '/var/opt/mssql/data/AdventureWorks2025_log.ldf', NOUNLOAD, REPLACE, STATS=5;"
```

The logical data and log file names can vary between releases. If the restore reports a mismatch, run `RESTORE FILELISTONLY` first and use the logical names returned for the `MOVE` clauses:

```bash
docker compose exec sqlserver /opt/mssql-tools18/bin/sqlcmd \
  -S localhost \
  -U sa \
  -P 'AdventureWorks123!' \
  -C \
  -Q "RESTORE FILELISTONLY FROM DISK='/var/opt/mssql/backup/AdventureWorks2025.bak';"
```

### 7. Validate the restored database

```bash
docker compose exec sqlserver /opt/mssql-tools18/bin/sqlcmd \
  -S localhost \
  -U sa \
  -P 'AdventureWorks123!' \
  -C \
  -d AdventureWorks2025 \
  -Q "SELECT name FROM sys.tables ORDER BY name;"
```

Verify a known business table:

```bash
docker compose exec sqlserver /opt/mssql-tools18/bin/sqlcmd \
  -S localhost \
  -U sa \
  -P 'AdventureWorks123!' \
  -C \
  -d AdventureWorks2025 \
  -Q "SELECT TOP (10) * FROM Sales.SalesOrderHeader;"
```

After validation, inspect SQL Server metadata to generate Oracle definitions. The staging database can be used to export table definitions, constraints, indexes, and seed data, but Oracle DDL must be written and validated separately.

## Oracle design approach

Where the source model differs from Oracle capabilities or conventions, this project will prefer clear Oracle-compatible design:

- Oracle identifiers are stored in uppercase unless quoted
- Schemas represent the main business domains
- Surrogate keys use `NUMBER` values and Oracle sequences
- Code and descriptive values use Oracle-supported character types
- Referential integrity is enforced with primary and foreign keys
- Check constraints are used for domain and status rules
- Dates use `DATE`; fractional-second timestamps use `TIMESTAMP`
- Oracle data types, naming conventions, and DDL replace SQL Server-specific types
- Microsoft-specific features such as `MONEY`, `UNIQUEIDENTIFIER`, and `XML` types are adapted to Oracle equivalents

Familiar AdventureWorks names should be retained where practical, but some names may change to avoid Oracle identifier limits or quoted-name ambiguity.

## Repository layout

The planned layout is:

```text
AdventureWorks_ORA/
├── README.md
├── LICENSE
├── docs/
│   └── SQL_SERVER_STAGING.md
└── scripts/
    ├── oracle/
    │   ├── 01_create_schemas.sql
    │   ├── 02_create_tables.sql
    │   ├── 03_create_sequences.sql
    │   ├── 04_load_seed_data.sql
    │   ├── 05_create_constraints.sql
    │   └── 06_create_example_objects.sql
    └── staging/
        ├── docker-compose.yml
        ├── restore_adventureworks.sql
        └── export_adventureworks.sql
```

Additional directories may be introduced for tests, Docker configuration, and sample applications.

## Prerequisites

An implementation will require:

- Oracle Database 19c or later, or a compatible Oracle Database environment
- An Oracle user with permission to create the required schemas and objects
- SQLcl or SQL*Plus
- An Oracle service name or an Easy Connect connection string
- Docker for the optional SQL Server staging environment
- SQL Server tools such as `sqlcmd` for restoring and querying the staging database

Oracle Database Free can also be used for local development if it supports the features used by the repository.

## Getting started

Detailed installation instructions will be included with the schema scripts.

The intended workflow is to create a dedicated Oracle database or pluggable database, create separate application and domain schemas, and run the ordered scripts from the `scripts/oracle/` directory.

For the SQL Server staging source:

1. Start Docker and create the SQL Server container.
2. Download `AdventureWorks2025.bak` from the Microsoft sample repository.
3. Restore it into SQL Server using `restore_adventureworks.sql`.
4. Query or export the source structure and data using `export_adventureworks.sql`.
5. Convert the output into Oracle-compatible DDL and seed-data files.

In Oracle, load the seed data before enabling referential constraints. Run constraint creation only after all required parent and child records exist. Passwords and connection values should be supplied for each environment and must not be committed to the repository.

Example connection commands will use SQLcl or SQL*Plus in this form:

```text
sql -user adventureworks/your_password@host:1521/service_name
sqlplus adventureworks/your_password@host:1521/service_name
```

An administrator can create the required users and grant their privileges before the build scripts are run.

## Data and compatibility

Seed data is intended to be representative and sufficient for examples, not an exact copy of every dataset distributed by Microsoft. Names, addresses, identifiers, and amounts should be treated as fictional sample data.

Some AdventureWorks features cannot or should not be reproduced exactly on Oracle. Differences may include:

- SQL Server identity columns versus Oracle sequences
- SQL Server computed columns versus Oracle virtual columns or views
- SQL Server hierarchical identifiers versus Oracle relational or hierarchical alternatives
- SQL Server-specific CLR, geography, or file-stream objects
- SQL Server database roles versus Oracle users and roles
- Different identifier, string, date, and precision behavior

## Contributing

Contributions are welcome. Changes should include:

- Oracle 19c-compatible SQL unless a newer feature is explicitly required
- Idempotent or clearly documented setup scripts
- Primary and foreign key constraints
- Representative seed data
- Comments or documentation for non-obvious Oracle adaptations
- No real customer data or credentials

## License

This project is licensed under the [MIT License](LICENSE).
