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

The first Oracle schema release creates six AdventureWorks domain owners and 71 empty tables with 486 columns. Primary/unique keys, foreign keys, and static check constraints are provided separately. Seed data and views, functions, procedures, and triggers are not included yet. See [the Oracle schema mapping](docs/ORACLE_SCHEMA_MAPPING.md) for datatype adaptations and current limitations.

## Intended scope

The sample database will model the main AdventureWorks business areas as closely as practical:

- **HumanResources** - employees, departments, and organization
- **Person** - people, addresses, contacts, and phone numbers
- **Production** - products, categories, bills of materials, inventory, and work orders
- **Purchasing** - vendors, purchase orders, and vendor relationships
- **Sales** - customers, stores, sales orders, territories, and sales people

Future releases may add views, stored procedures, functions, triggers, indexes, and a larger data set.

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
5. Upload source data in dependency-safe batches when seed-data support is added.
6. Add primary keys, foreign keys, unique constraints, and check constraints after a bulk load, or immediately for the current empty schema.
7. Create indexes and views.
8. Validate row counts and relationships.
9. Export or package the resulting Oracle scripts and seed data.

Creating referential constraints after a future data load is intentional. It makes bulk loading predictable and allows a failed import to be corrected before relationships are enabled. For the current empty schema, run the constraint script immediately after creating the tables. Oracle constraints should be enabled and enforced in the completed database.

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
├── docs/
│   ├── ORACLE_DATABASE_FREE.md
│   ├── ORACLE_SCHEMA_MAPPING.md
│   └── SQL_SERVER_STAGING.md
└── scripts/
    ├── oracle/
    │   ├── 00_create_schemas.sql
    │   ├── 01_create_tables.sql
    │   ├── 02_create_constraints.sql
    │   ├── free/
    │   │   ├── .env.example
    │   │   └── docker-compose.yml
    │   └── tests/
    │       └── verify_tables.sql
    └── staging/
        ├── .gitignore
        └── docker-compose.yml
```

Additional directories may be introduced for seed data, other Oracle object types, and sample applications.

## Prerequisites

You need access to an Oracle Database instance. A local installation is optional; if you already have a cloud Oracle Database, use its connection details and skip local setup. For an optional local Oracle Database Free container, see [the setup guide](docs/ORACLE_DATABASE_FREE.md).

The project implementation will require:

- Oracle Database 19c or later, or a compatible Oracle Database environment
- An Oracle user with permission to create the required schemas and objects
- SQLcl or SQL*Plus
- An Oracle service name or an Easy Connect connection string

## Getting started

The current Oracle build creates an empty schema. Connect to the target pluggable database as an administrator with privileges to create users and objects in other schemas (for example, `SYSTEM` with the `DBA` role), then run the scripts in order:

```text
sqlplus system@//localhost:1521/FREEPDB1
@scripts/oracle/00_create_schemas.sql
@scripts/oracle/01_create_tables.sql
@scripts/oracle/02_create_constraints.sql
@scripts/oracle/tests/verify_tables.sql
```

SQL*Plus prompts for the administrator password, then `00_create_schemas.sql` prompts once for a password shared by the six sample schema owners. Use a test-only password for local development; never commit passwords. For a cloud database, replace the service address and use its authorized PDB administrator. Run the verification script as an administrator so its catalog queries can see all six owners.

The scripts create tables without importing data. Run `02_create_constraints.sql` after the table script; all created constraints are enabled and validated. The test fails if any table contains rows or if the expected table, column, and constraint inventory is missing.

## Data and compatibility

Seed data is intended to be representative and sufficient for examples, not an exact copy of every dataset distributed by Microsoft. Names, addresses, identifiers, and amounts should be treated as fictional sample data.

Some AdventureWorks features cannot or should not be reproduced exactly on Oracle. Differences may include:

- SQL Server identity columns versus Oracle identity columns
- SQL Server computed columns versus Oracle virtual columns or views
- SQL Server hierarchical identifiers versus Oracle relational or hierarchical alternatives
- SQL Server-specific CLR, geography, or file-stream objects
- SQL Server database roles versus Oracle users and roles
- Different identifier, string, date, and precision behavior

See [the Oracle schema mapping](docs/ORACLE_SCHEMA_MAPPING.md) for the current object inventory, datatype mappings, and known differences.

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
