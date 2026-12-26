#!/usr/bin/env python3
"""Load AdventureWorks2025 rows into the empty Oracle schema."""

from __future__ import annotations

import argparse
import datetime as dt
import heapq
import os
import sys
import uuid
from dataclasses import dataclass
from typing import Any

import oracledb
import pymssql


OWNERS = ("DBO", "HUMANRESOURCES", "PERSON", "PRODUCTION", "PURCHASING", "SALES")
OWNER_LIST = ", ".join(f"'{owner}'" for owner in OWNERS)

SOURCE_COLUMNS_SQL = """
SELECT s.name,
       t.name,
       c.name,
       CASE WHEN declared_type.is_assembly_type = 1
            THEN declared_type.name
            ELSE COALESCE(base_type.name, declared_type.name)
       END,
       c.is_computed
FROM sys.tables AS t
JOIN sys.schemas AS s ON s.schema_id = t.schema_id
JOIN sys.columns AS c ON c.object_id = t.object_id
JOIN sys.types AS declared_type ON declared_type.user_type_id = c.user_type_id
LEFT JOIN sys.types AS base_type
  ON base_type.user_type_id = c.system_type_id
 AND base_type.system_type_id = c.system_type_id
WHERE t.is_ms_shipped = 0
ORDER BY s.name, t.name, c.column_id
"""

SOURCE_FOREIGN_KEYS_SQL = """
SELECT child_schema.name,
       child_table.name,
       parent_schema.name,
       parent_table.name
FROM sys.foreign_keys AS fk
JOIN sys.tables AS child_table ON child_table.object_id = fk.parent_object_id
JOIN sys.schemas AS child_schema ON child_schema.schema_id = child_table.schema_id
JOIN sys.tables AS parent_table ON parent_table.object_id = fk.referenced_object_id
JOIN sys.schemas AS parent_schema ON parent_schema.schema_id = parent_table.schema_id
WHERE fk.is_disabled = 0
  AND fk.is_not_trusted = 0
ORDER BY child_schema.name, child_table.name, fk.name
"""

ORACLE_COLUMNS_SQL = f"""
SELECT c.owner, c.table_name, c.column_name, c.data_type
FROM all_tab_columns c
JOIN all_tables t ON t.owner = c.owner AND t.table_name = c.table_name
WHERE c.owner IN ({OWNER_LIST})
"""

ORACLE_TABLES_SQL = f"""
SELECT owner, table_name
FROM all_tables
WHERE owner IN ({OWNER_LIST})
"""

ORACLE_FOREIGN_KEYS_SQL = f"""
SELECT c.owner, c.table_name, p.owner, p.table_name
FROM all_constraints c
JOIN all_constraints p
  ON p.owner = c.r_owner
 AND p.constraint_name = c.r_constraint_name
WHERE c.owner IN ({OWNER_LIST})
  AND c.constraint_type = 'R'
  AND c.status = 'ENABLED'
  AND c.validated = 'VALIDATED'
"""

ORACLE_IDENTITIES_SQL = f"""
SELECT owner, table_name, column_name
FROM all_tab_identity_cols
WHERE owner IN ({OWNER_LIST})
ORDER BY owner, table_name, column_name
"""


@dataclass(frozen=True)
class SourceColumn:
    source_name: str
    target_name: str
    source_type: str
    target_type: str
    is_computed: bool


def required_env(name: str, default: str | None = None) -> str:
    value = os.environ.get(name, default)
    if not value:
        raise RuntimeError(f"Set the {name} environment variable before running this loader.")
    return value


def target_column_name(source_name: str) -> str:
    if source_name == "Database Version":
        return "DATABASEVERSION"
    return source_name.upper()


def sqlserver_identifier(name: str) -> str:
    return "[" + name.replace("]", "]]") + "]"


def oracle_identifier(name: str) -> str:
    return '"' + name.replace('"', '""') + '"'


def qualified_sqlserver_name(schema: str, table: str) -> str:
    return f"{sqlserver_identifier(schema)}.{sqlserver_identifier(table)}"


def qualified_oracle_name(schema: str, table: str) -> str:
    return f"{oracle_identifier(schema)}.{oracle_identifier(table)}"


def source_expressions(column: SourceColumn) -> list[str]:
    name = sqlserver_identifier(column.source_name)
    source_type = column.source_type.lower()
    if source_type == "xml":
        return [f"CONVERT(nvarchar(max), {name})"]
    if source_type == "hierarchyid":
        return [f"CONVERT(nvarchar(4000), {name}.ToString())"]
    if source_type == "geography":
        return [f"{name}.Long", f"{name}.Lat", f"{name}.STSrid"]
    if source_type == "geometry":
        return [f"{name}.STX", f"{name}.STY", f"{name}.STSrid"]
    if source_type == "time":
        return [f"CONVERT(varchar(16), {name}, 114)"]
    return [name]


def normalize_guid(value: Any) -> bytes | None:
    if value is None:
        return None
    if isinstance(value, uuid.UUID):
        parsed = value
    else:
        parsed = uuid.UUID(str(value))
    return parsed.bytes


def normalize_time(value: Any) -> str | None:
    if value is None:
        return None
    if isinstance(value, dt.time):
        value = value.strftime("%H:%M:%S.%f") + "0"
    return "0 " + str(value)


def normalize_value(column: SourceColumn, value: Any) -> Any:
    if value is None:
        return None
    if isinstance(value, str) and value == "":
        return None
    source_type = column.source_type.lower()
    if source_type == "uniqueidentifier":
        return normalize_guid(value)
    if source_type == "time":
        return normalize_time(value)
    if source_type == "date" and isinstance(value, dt.date) and not isinstance(value, dt.datetime):
        return dt.datetime.combine(value, dt.time.min)
    if source_type in ("binary", "varbinary", "image", "timestamp", "rowversion"):
        return bytes(value)
    if source_type == "bit":
        return int(value)
    return value


def geometry_type_counts(cursor: Any, schema: str, table: str, column: str) -> dict[str, int]:
    qualified = qualified_sqlserver_name(schema, table)
    name = sqlserver_identifier(column)
    cursor.execute(
        f"SELECT {name}.STGeometryType(), COUNT_BIG(*) "
        f"FROM {qualified} WHERE {name} IS NOT NULL GROUP BY {name}.STGeometryType()"
    )
    return {str(kind): int(count) for kind, count in cursor.fetchall()}


def read_source_catalog(cursor: Any) -> dict[tuple[str, str], list[SourceColumn]]:
    cursor.execute(SOURCE_COLUMNS_SQL)
    result: dict[tuple[str, str], list[SourceColumn]] = {}
    for schema, table, name, source_type, is_computed in cursor.fetchall():
        owner = str(schema).upper()
        table_name = str(table).upper()
        source_name = str(name)
        key = (owner, table_name)
        result.setdefault(key, []).append(
            SourceColumn(
                source_name=source_name,
                target_name=target_column_name(source_name),
                source_type=str(source_type).lower(),
                target_type="",
                is_computed=bool(is_computed),
            )
        )
    return result


def attach_target_types(
    source: dict[tuple[str, str], list[SourceColumn]],
    oracle_cursor: Any,
) -> dict[tuple[str, str], list[SourceColumn]]:
    oracle_cursor.execute(ORACLE_COLUMNS_SQL)
    target_columns: dict[tuple[str, str], dict[str, str]] = {}
    for owner, table, column, data_type in oracle_cursor.fetchall():
        target_columns.setdefault((owner, table), {})[column] = data_type

    target_tables = set(target_columns)
    if set(source) != target_tables:
        missing = sorted(set(source) - target_tables)
        extra = sorted(target_tables - set(source))
        raise RuntimeError(f"Source and Oracle table inventories differ. Missing={missing}; extra={extra}")

    result: dict[tuple[str, str], list[SourceColumn]] = {}
    for key, columns in source.items():
        target = target_columns[key]
        missing_columns = [column.target_name for column in columns if column.target_name not in target]
        if missing_columns:
            raise RuntimeError(f"Target columns missing from {key[0]}.{key[1]}: {missing_columns}")
        result[key] = [
            SourceColumn(
                source_name=column.source_name,
                target_name=column.target_name,
                source_type=column.source_type,
                target_type=target[column.target_name],
                is_computed=column.is_computed,
            )
            for column in columns
        ]
    return result


def load_order(
    source_cursor: Any,
    oracle_cursor: Any,
    tables: set[tuple[str, str]],
) -> list[tuple[str, str]]:
    oracle_cursor.execute(
        f"SELECT COUNT(*) FROM all_constraints WHERE owner IN ({OWNER_LIST}) AND constraint_type = 'R'"
    )
    target_fk_count = int(oracle_cursor.fetchone()[0])
    if target_fk_count == 90:
        require_enabled_constraints(oracle_cursor)
        oracle_cursor.execute(ORACLE_FOREIGN_KEYS_SQL)
        foreign_keys = oracle_cursor.fetchall()
    elif target_fk_count == 0:
        source_cursor.execute(SOURCE_FOREIGN_KEYS_SQL)
        foreign_keys = [
            (child_owner.upper(), child_table.upper(), parent_owner.upper(), parent_table.upper())
            for child_owner, child_table, parent_owner, parent_table in source_cursor.fetchall()
        ]
        if len(foreign_keys) != 90:
            raise RuntimeError(f"Expected 90 enabled and trusted source foreign keys; found {len(foreign_keys)}.")
    else:
        raise RuntimeError(
            f"Expected no Oracle foreign keys before loading or all 90 after setup; found {target_fk_count}."
        )

    children: dict[tuple[str, str], set[tuple[str, str]]] = {table: set() for table in tables}
    in_degree = {table: 0 for table in tables}
    for child_owner, child_table, parent_owner, parent_table in foreign_keys:
        child = (child_owner, child_table)
        parent = (parent_owner, parent_table)
        if child not in tables or parent not in tables:
            raise RuntimeError(f"Foreign key references an unknown sample table: {parent} -> {child}")
        if child not in children[parent]:
            children[parent].add(child)
            in_degree[child] += 1

    ready = [table for table, degree in in_degree.items() if degree == 0]
    heapq.heapify(ready)
    order: list[tuple[str, str]] = []
    while ready:
        parent = heapq.heappop(ready)
        order.append(parent)
        for child in sorted(children[parent]):
            in_degree[child] -= 1
            if in_degree[child] == 0:
                heapq.heappush(ready, child)
    if len(order) != len(tables):
        cyclic = sorted(table for table, degree in in_degree.items() if degree > 0)
        raise RuntimeError(f"Enabled foreign keys contain a cycle; cannot load parent-first: {cyclic}")
    return order


def make_insert_plan(
    owner: str,
    table: str,
    columns: list[SourceColumn],
) -> tuple[str, dict[str, Any]]:
    insert_columns: list[str] = []
    expressions: list[str] = []
    bind_types: dict[str, Any] = {}
    bind_name_number = 0
    insertable = [column for column in columns if not column.is_computed]

    for column in insertable:
        insert_columns.append(oracle_identifier(column.target_name))
        source_type = column.source_type.lower()
        target_type = column.target_type.upper()
        if source_type in ("geography", "geometry"):
            srid_bind = f"b{bind_name_number}"
            x_bind = f"b{bind_name_number + 1}"
            y_bind = f"b{bind_name_number + 2}"
            bind_name_number += 3
            expressions.append(
                f"CASE WHEN :{srid_bind} IS NULL THEN NULL ELSE "
                f"MDSYS.SDO_GEOMETRY(2001, :{srid_bind}, "
                f"MDSYS.SDO_POINT_TYPE(:{x_bind}, :{y_bind}, NULL), NULL, NULL) END"
            )
            bind_types[srid_bind] = oracledb.DB_TYPE_NUMBER
            bind_types[x_bind] = oracledb.DB_TYPE_NUMBER
            bind_types[y_bind] = oracledb.DB_TYPE_NUMBER
            continue

        bind_name = f"b{bind_name_number}"
        bind_name_number += 1
        if source_type == "xml" or target_type == "XMLTYPE":
            expressions.append(
                f"CASE WHEN :{bind_name} IS NULL THEN NULL ELSE XMLTYPE(:{bind_name}) END"
            )
            bind_types[bind_name] = oracledb.DB_TYPE_NCLOB
        elif source_type == "time":
            expressions.append(f"TO_DSINTERVAL(:{bind_name})")
        else:
            expressions.append(f":{bind_name}")
            if target_type == "CLOB":
                bind_types[bind_name] = oracledb.DB_TYPE_CLOB
            elif target_type == "NCLOB":
                bind_types[bind_name] = oracledb.DB_TYPE_NCLOB
            elif target_type == "BLOB":
                bind_types[bind_name] = oracledb.DB_TYPE_BLOB
            elif target_type == "RAW":
                bind_types[bind_name] = oracledb.DB_TYPE_RAW

    if not insertable:
        raise RuntimeError(f"Table has no insertable source columns: {owner}.{table}")
    column_sql = ", ".join(insert_columns)
    value_sql = ", ".join(expressions)
    statement = (
        f"INSERT INTO {qualified_oracle_name(owner, table)} ({column_sql}) "
        f"VALUES ({value_sql})"
    )
    return statement, bind_types


def convert_row(row: tuple[Any, ...], columns: list[SourceColumn]) -> dict[str, Any]:
    converted: dict[str, Any] = {}
    source_index = 0
    bind_index = 0
    for column in columns:
        if column.is_computed:
            continue
        source_type = column.source_type.lower()
        if source_type in ("geography", "geometry"):
            x, y, srid = row[source_index : source_index + 3]
            converted[f"b{bind_index}"] = None if srid is None else int(srid)
            converted[f"b{bind_index + 1}"] = None if x is None else float(x)
            converted[f"b{bind_index + 2}"] = None if y is None else float(y)
            source_index += 3
            bind_index += 3
        else:
            converted[f"b{bind_index}"] = normalize_value(column, row[source_index])
            source_index += 1
            bind_index += 1
    return converted


def require_enabled_constraints(oracle_cursor: Any) -> None:
    oracle_cursor.execute(
        f"""
        SELECT constraint_type, COUNT(*)
        FROM all_constraints
        WHERE owner IN ({OWNER_LIST})
          AND constraint_type IN ('P', 'U', 'R')
        GROUP BY constraint_type
        """
    )
    found = {str(constraint_type): int(count) for constraint_type, count in oracle_cursor.fetchall()}
    expected = {"P": 71, "U": 1, "R": 90}
    if found != expected:
        raise RuntimeError(f"Expected constraint counts {expected}; found {found}.")

    oracle_cursor.execute(
        f"""
        SELECT COUNT(*)
        FROM all_constraints
        WHERE owner IN ({OWNER_LIST})
          AND (constraint_type IN ('P', 'U', 'R')
               OR (constraint_type = 'C' AND generated = 'USER NAME'))
          AND (status <> 'ENABLED' OR validated <> 'VALIDATED')
        """
    )
    disabled = int(oracle_cursor.fetchone()[0])
    if disabled:
        raise RuntimeError(f"Found {disabled} disabled or unvalidated constraints; run the integrity script first.")


def require_empty_tables(oracle_cursor: Any, tables: set[tuple[str, str]]) -> None:
    populated: list[str] = []
    for owner, table in sorted(tables):
        oracle_cursor.execute(f"SELECT COUNT(*) FROM {qualified_oracle_name(owner, table)}")
        row_count = int(oracle_cursor.fetchone()[0])
        if row_count:
            populated.append(f"{owner}.{table}={row_count}")
    if populated:
        raise RuntimeError(
            "Oracle sample tables must be empty before loading. "
            "No data was changed. Populated tables: " + ", ".join(populated)
        )


def count_source_rows(source_cursor: Any, owner: str, table: str) -> int:
    source_cursor.execute(f"SELECT COUNT_BIG(*) FROM {qualified_sqlserver_name(owner, table)}")
    return int(source_cursor.fetchone()[0])


def reseed_identity_columns(oracle_connection: Any, identities: list[tuple[str, str, str]]) -> None:
    cursor = oracle_connection.cursor()
    try:
        for owner, table, column in identities:
            cursor.execute(
                f"ALTER TABLE {qualified_oracle_name(owner, table)} MODIFY "
                f"({oracle_identifier(column)} GENERATED BY DEFAULT AS IDENTITY (START WITH LIMIT VALUE))"
            )
    except Exception as error:
        raise RuntimeError(
            "Rows were committed, but at least one Oracle identity could not be reseeded. "
            "Do not rerun the loader; inspect ALL_TAB_IDENTITY_COLS and the failed ALTER TABLE."
        ) from error
    finally:
        cursor.close()


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--batch-size", type=int, default=1000)
    parser.add_argument(
        "--dry-run",
        action="store_true",
        help="Check the source/target inventory and print the parent-first load plan without inserting rows.",
    )
    args = parser.parse_args()
    if args.batch_size < 1:
        parser.error("--batch-size must be greater than zero")
    return args


def main() -> int:
    args = parse_args()
    source_connection = None
    oracle_connection = None
    current_table = "initialization"
    committed = False
    try:
        source_connection = pymssql.connect(
            server=required_env("MSSQL_HOST", "localhost"),
            port=int(required_env("MSSQL_PORT", "1433")),
            user=required_env("MSSQL_USER", "sa"),
            password=required_env("MSSQL_PASSWORD"),
            database=required_env("MSSQL_DATABASE", "AdventureWorks2025"),
            charset="UTF-8",
            login_timeout=15,
            timeout=0,
        )
        oracle_connection = oracledb.connect(
            user=required_env("ORACLE_USER", "SYSTEM"),
            password=required_env("ORACLE_PASSWORD"),
            dsn=required_env("ORACLE_DSN", "localhost:1521/FREEPDB1"),
        )
        oracle_connection.autocommit = False

        source_cursor = source_connection.cursor()
        oracle_cursor = oracle_connection.cursor()
        source_catalog = read_source_catalog(source_cursor)
        columns = attach_target_types(source_catalog, oracle_cursor)
        tables = set(columns)
        if len(tables) != 71:
            raise RuntimeError(f"Expected 71 source tables; found {len(tables)}.")
        order = load_order(source_cursor, oracle_cursor, tables)
        oracle_cursor.execute(ORACLE_IDENTITIES_SQL)
        identities = [(str(owner), str(table), str(column)) for owner, table, column in oracle_cursor.fetchall()]

        geometry_columns = [
            (owner, table, column)
            for (owner, table), table_columns in columns.items()
            for column in table_columns
            if not column.is_computed and column.source_type in ("geography", "geometry")
        ]
        for owner, table, column in geometry_columns:
            kinds = geometry_type_counts(source_cursor, owner, table, column.source_name)
            unsupported = {kind: count for kind, count in kinds.items() if kind != "Point"}
            if unsupported:
                raise RuntimeError(
                    f"Only point spatial values are supported by this loader; "
                    f"{owner}.{table}.{column.source_name} has {unsupported}"
                )

        if args.dry_run:
            for owner, table in order:
                print(f"{owner}.{table}: {count_source_rows(source_cursor, owner, table)} source rows")
            print(f"Dry run passed: {len(order)} tables, {len(identities)} identity columns.")
            return 0

        require_empty_tables(oracle_cursor, tables)
        total_rows = 0
        for owner, table in order:
            current_table = f"{owner}.{table}"
            table_columns = columns[(owner, table)]
            source_select: list[str] = []
            for column in table_columns:
                if not column.is_computed:
                    source_select.extend(source_expressions(column))
            query = (
                f"SELECT {', '.join(source_select)} "
                f"FROM {qualified_sqlserver_name(owner, table)}"
            )
            source_cursor.execute(query)
            insert_sql, bind_types = make_insert_plan(owner, table, table_columns)
            oracle_insert_cursor = oracle_connection.cursor()
            if bind_types:
                oracle_insert_cursor.setinputsizes(**bind_types)
            table_rows = 0
            try:
                while True:
                    batch = source_cursor.fetchmany(args.batch_size)
                    if not batch:
                        break
                    bind_rows = [convert_row(row, table_columns) for row in batch]
                    oracle_insert_cursor.executemany(insert_sql, bind_rows, batcherrors=True)
                    batch_errors = oracle_insert_cursor.getbatcherrors()
                    if batch_errors:
                        first_error = batch_errors[0]
                        raise RuntimeError(
                            f"Oracle rejected batch row offset {first_error.offset}: {first_error.message}"
                        )
                    table_rows += len(batch)
            except Exception as error:
                oracle_connection.rollback()
                raise RuntimeError(
                    f"Loading {current_table} failed; the Oracle load transaction was rolled back."
                ) from error
            finally:
                oracle_insert_cursor.close()

            expected_rows = count_source_rows(source_cursor, owner, table)
            if table_rows != expected_rows:
                oracle_connection.rollback()
                raise RuntimeError(
                    f"Row count mismatch for {current_table}: fetched {table_rows}, source has {expected_rows}."
                )
            total_rows += table_rows
            print(f"{current_table}: {table_rows} rows staged")

        oracle_connection.commit()
        committed = True
        reseed_identity_columns(oracle_connection, identities)
        print(f"Load complete: {total_rows} rows across {len(order)} tables; reseeded {len(identities)} identity columns.")
        return 0
    except Exception as error:
        if oracle_connection is not None and not committed:
            oracle_connection.rollback()
        print(f"ERROR during {current_table}: {error}", file=sys.stderr)
        raise
    finally:
        if source_connection is not None:
            source_connection.close()
        if oracle_connection is not None:
            oracle_connection.close()


if __name__ == "__main__":
    raise SystemExit(main())
