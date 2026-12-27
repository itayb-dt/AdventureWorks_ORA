# AdventureWorks for Oracle

AdventureWorks_ORA is an educational Oracle Database implementation based on Microsoft's AdventureWorks sample database.

The Oracle model and seed data will use the latest available Microsoft sample as the reference: **AdventureWorks2025 OLTP**. The Microsoft data warehouse and lightweight editions may be used as secondary references for compatibility and data coverage.

The goal is to preserve the familiar AdventureWorks business domains and learning experience while using Oracle-native objects and conventions. This project is not a byte-for-byte import or a drop-in replacement for the Microsoft SQL Server implementation.

## Get the database

- **Populated database (ZIP):** Download the [compressed Oracle backup](https://github.com/itayb-dt/AdventureWorks_ORA/releases/download/oracle-backup-20261227/AdventureWorks2025_Oracle_20261227T131113Z.dmp.zip) (about 174.8 MiB). Extract it locally before following the [restore guide](docs/ORACLE_BACKUP.md).
- **Populated database (uncompressed):** Download the [Oracle Data Pump backup](https://github.com/itayb-dt/AdventureWorks_ORA/releases/download/oracle-backup-20261227/AdventureWorks2025_Oracle_20261227T131113Z.dmp) (about 663.5 MiB) and follow the [restore guide](docs/ORACLE_BACKUP.md).
- **Empty schema:** Run [`00_create_schemas.sql`](scripts/oracle/00_create_schemas.sql) and [`01_create_tables.sql`](scripts/oracle/01_create_tables.sql); see the [migration guide](docs/ORACLE_DATA_MIGRATION.md) for the full process. No standalone base seed-data files are provided, so loading the Microsoft sample requires SQL Server staging. The optional high-volume sales workload is generated separately by an Oracle SQL script after the base load.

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

At Dynatrace, we focus on database monitoring across vendors. These related
projects provide AdventureWorks databases and monitoring demos for different
database platforms:

- **Microsoft SQL Server (original Dynatrace demo):** [mssql_demo](https://github.com/itayb-dt/mssql_demo)
- **PostgreSQL:** [AdventureWorks for Postgres](https://github.com/lorint/AdventureWorks-for-Postgres) (community project)
- **MySQL:** [MySQL AdventureWorks](https://github.com/ISBIG-UH/adventureworks-mysql) (community project)

This repository provides the corresponding Oracle implementation.

## Project status

- **Schemas and tables:** Six AdventureWorks domain owners; 71 tables and 486 columns.
- **Data:** The Microsoft source baseline has **760,167 rows**. The optional 2026 workload adds 1,000,000 order headers, 4,000,000 details, and 4,000,000 corresponding transaction-history rows.
- **Partitioning:** Sales order headers use monthly interval partitions; details use reference partitioning by their order foreign key.
- **Integrity:** 71 primary keys, one unique key, 90 foreign keys, and check constraints.
- **Program objects:** 20 views, 11 functions, 10 procedures, 10 table triggers, and one database DDL audit trigger.
- **Indexes:** 92 secondary B-tree indexes.
- **Documentation:**
  - [Oracle table catalog](docs/ORACLE_TABLE_CATALOG.md): per-table descriptions and row counts.
  - [Object mapping](docs/ORACLE_OBJECT_MAPPING.md): program-object adaptations.
  - [Oracle schema mapping](docs/ORACLE_SCHEMA_MAPPING.md): datatype adaptations and known limitations.

## What's next

See [project progress](docs/PROJECT_PROGRESS.md) for completed milestones,
dates, and planned work.

## Intended scope

The sample database will model the main AdventureWorks business areas as closely as practical:

- **HumanResources** - employees, departments, and organization
- **Person** - people, addresses, contacts, and phone numbers
- **Production** - products, categories, bills of materials, inventory, and work orders
- **Purchasing** - vendors, purchase orders, and vendor relationships
- **Sales** - customers, stores, sales orders, territories, and sales people

SQL Server XML index differences and other Oracle-specific adaptations are documented.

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
5. Load source data in dependency-safe batches with the Oracle migration script.
6. Add primary keys, foreign keys, unique constraints, and check constraints after the bulk load.
7. Create Oracle equivalents of source views, routines, and triggers.
8. Create Oracle secondary indexes, then validate table and row counts, constraints, and objects.
9. Export or package the resulting Oracle database.

Creating integrity constraints after the data load makes bulk loading predictable. The loader uses trusted relationships in SQL Server to order inserts, and the completed Oracle constraints are enabled and validated.

This staged approach provides a reliable starting point for implementing the Oracle model while avoiding direct dependency on SQL Server-specific data types, procedures, or backup formats.

## Oracle design approach

Where the source model differs from Oracle capabilities or conventions, this project will prefer clear Oracle-compatible design:

- Oracle identifiers are stored in uppercase unless quoted
- Schemas represent the main business domains
- Surrogate keys use `NUMBER` values and Oracle identity columns where applicable
- Code and descriptive values use Oracle-supported character types
- Referential integrity is enforced with primary and foreign keys
- Check constraints are used for domain and status rules
- Dates use `DATE`; fractional-second timestamps use `TIMESTAMP`
- Oracle data types, naming conventions, and DDL replace SQL Server-specific types
- Microsoft-specific features such as `MONEY`, `UNIQUEIDENTIFIER`, and `XML` types are adapted to Oracle equivalents

Familiar AdventureWorks names should be retained where practical, but some names may change to avoid Oracle identifier limits or quoted-name ambiguity.

## Repository layout

The current layout is:

```text
AdventureWorks_ORA/
├── README.md
├── LICENSE
├── backups/
│   └── .gitignore
├── docs/
│   ├── ORACLE_DATABASE_FREE.md
│   ├── ORACLE_BACKUP.md
│   ├── ORACLE_DATA_MIGRATION.md
│   ├── ORACLE_OBJECT_MAPPING.md
│   ├── PROJECT_PROGRESS.md
│   ├── ORACLE_SCHEMA_MAPPING.md
│   ├── ORACLE_TABLE_CATALOG.md
│   └── SQL_SERVER_STAGING.md
└── scripts/
    ├── oracle/
    │   ├── 00_create_schemas.sql
    │   ├── 01_create_tables.sql
    │   ├── 02_create_constraints.sql
    │   ├── 03_create_views.sql
    │   ├── 04_create_routines.sql
    │   ├── 05_create_triggers.sql
    │   ├── 06_create_indexes.sql
    │   ├── 07_create_ddl_audit_trigger.sql
    │   ├── 08_generate_sales_orders.sql
    │   ├── export_datapump.sh
    │   ├── load_from_mssql.py
    │   ├── requirements-migration.txt
    │   ├── free/
    │   │   ├── .env.example
    │   │   └── docker-compose.yml
    │   └── tests/
    │       ├── test_load_from_mssql.py
    │       ├── verify_data.sql
    │       ├── verify_generated_sales_orders.sql
    │       ├── verify_objects.sql
    │       └── verify_tables.sql
    └── staging/
        ├── .gitignore
        └── docker-compose.yml
```

Additional directories may be introduced for generated data artifacts and sample applications.

## Prerequisites

You need access to an Oracle Database instance. A local installation is optional; if you already have a cloud Oracle Database, use its connection details and skip local setup. For an optional local Oracle Database Free container, see [the setup guide](docs/ORACLE_DATABASE_FREE.md).

For the Oracle schema scripts, you need:

- Oracle Database 19c or later, or a compatible Oracle Database environment
- An Oracle user with permission to create the required schemas and objects
- SQLcl or SQL*Plus
- An Oracle service name or an Easy Connect connection string

To migrate the sample data, you also need the latest AdventureWorks2025 OLTP
database restored to SQL Server 2025, Python 3.9+, and the packages listed in
`scripts/oracle/requirements-migration.txt`.

## Getting started

For a complete populated Oracle database, follow
[the Oracle data migration guide](docs/ORACLE_DATA_MIGRATION.md). It includes
schema setup, protected credential entry, data loading, integrity constraints,
and basic table/row-count verification. If you already have a cloud Oracle
database, use it as the target and skip the optional local Oracle setup.

To generate a portable Oracle Data Pump backup after the full build, see
[the backup guide](docs/ORACLE_BACKUP.md), or download the
[prebuilt high-volume Oracle Data Pump backup](https://github.com/itayb-dt/AdventureWorks_ORA/releases/download/oracle-backup-20261227/AdventureWorks2025_Oracle_20261227T131113Z.dmp).
The `.dmp` file is kept out of normal Git history.

## Data and compatibility

The base load uses Microsoft's AdventureWorks2025 OLTP sample data. The
optional high-volume workload is synthetic demo data for October through
December 2026; it is not additional Microsoft source data. This project is
not a byte-for-byte SQL Server database copy.

Some AdventureWorks features cannot or should not be reproduced exactly on Oracle. Differences may include:

- SQL Server identity columns versus Oracle identity columns
- SQL Server computed columns versus Oracle virtual columns or views
- SQL Server hierarchical identifiers versus Oracle relational or hierarchical alternatives
- SQL Server-specific CLR, geography, or file-stream objects
- SQL Server database roles versus Oracle users and roles
- Different identifier, string, date, and precision behavior

See [the Oracle schema mapping](docs/ORACLE_SCHEMA_MAPPING.md) for datatype
mappings and known differences, and the
[table catalog](docs/ORACLE_TABLE_CATALOG.md) for row counts and table notes.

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
