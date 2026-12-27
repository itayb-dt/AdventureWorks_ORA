# Project progress

Last updated: 2026-12-27

## Completed

| Date | Milestone |
| --- | --- |
| 2026-12-27 | Created the Oracle schema baseline: six domain owners, 71 tables, and 486 columns. |
| 2026-12-27 | Migrated and verified 760,167 rows across all 71 tables. |
| 2026-12-27 | Added and verified integrity constraints, 20 views, 11 functions, 10 procedures, 10 table triggers, one database DDL audit trigger, and 92 secondary indexes. |
| 2026-12-27 | Partitioned sales-order headers monthly and details by reference; generated and verified one million 2026 order headers, four million details, and four million matching transaction-history rows. |
| 2026-12-27 | Published the validated Oracle Data Pump export in the [backup release](https://github.com/itayb-dt/AdventureWorks_ORA/releases/tag/oracle-backup-20261226). |
| 2026-12-27 | Published the 663.5 MiB high-volume Oracle Data Pump backup in the [2026 backup release](https://github.com/itayb-dt/AdventureWorks_ORA/releases/tag/oracle-backup-20261227). |

## Planned

No target dates have been set.

1. Explore a standalone seed-data package and loader for cloud deployments without SQL Server staging.
