import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from load_from_mssql import load_order


class OracleCursor:
    def __init__(self, foreign_key_count):
        self.foreign_key_count = foreign_key_count

    def execute(self, _statement):
        pass

    def fetchone(self):
        return (self.foreign_key_count,)


class SourceCursor:
    def __init__(self, foreign_keys):
        self.foreign_keys = foreign_keys
        self.statement = None

    def execute(self, statement):
        self.statement = statement

    def fetchall(self):
        return self.foreign_keys


class LoadOrderTests(unittest.TestCase):
    def test_uses_source_foreign_keys_before_oracle_constraints_exist(self):
        tables = {("S", f"T{index:02}") for index in range(71)}
        foreign_keys = [
            ("S", f"T{index:02}", "S", "T00")
            for index in range(1, 71)
        ]
        foreign_keys.extend(
            ("S", "T21", "S", f"T{index:02}")
            for index in range(1, 21)
        )
        source_cursor = SourceCursor(foreign_keys)

        order = load_order(source_cursor, OracleCursor(0), tables)

        positions = {table: index for index, table in enumerate(order)}
        self.assertEqual(71, len(order))
        self.assertIn("sys.foreign_keys", source_cursor.statement)
        for child_owner, child_table, parent_owner, parent_table in foreign_keys:
            self.assertLess(
                positions[(parent_owner, parent_table)],
                positions[(child_owner, child_table)],
            )

    def test_rejects_partially_created_oracle_foreign_keys(self):
        tables = {("S", "T00")}

        with self.assertRaisesRegex(RuntimeError, "found 1"):
            load_order(SourceCursor([]), OracleCursor(1), tables)


if __name__ == "__main__":
    unittest.main()
