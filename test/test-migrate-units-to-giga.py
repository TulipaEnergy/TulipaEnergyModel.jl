import importlib.util
import tempfile
import unittest
from decimal import Decimal
from pathlib import Path

import duckdb

SCRIPT = Path(__file__).resolve().parents[1] / "utils" / "scripts" / "migrate-units-to-giga.py"
spec = importlib.util.spec_from_file_location("migrate_units", SCRIPT)
migration = importlib.util.module_from_spec(spec)
spec.loader.exec_module(migration)


class MigrationTest(unittest.TestCase):
    def test_scaling_preserves_other_values_and_bid_capacity(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "asset.csv"
            path.write_text(
                "asset,type,capacity,unit_commitment,unit_commitment_integer,fraction\n"
                "bid1,consumer,1.0,basic,true,0.2\n"
                "consumer,consumer,1000,basic,true,0.3\n"
                "producer,producer,0,none,false,\n",
                encoding="utf-8",
            )
            with duckdb.connect() as connection:
                _, rows, changed = migration.prepare_file(
                    connection, path, {"capacity": Decimal("0.001")}, {"bid1"}
                )
            self.assertEqual(changed, 1)
            self.assertEqual(rows[1][2], "1.0")
            self.assertEqual(rows[2][2], "1")
            self.assertEqual(rows[3][2], "0")
            self.assertEqual([row[-1] for row in rows[1:]], ["0.2", "0.3", ""])

    def test_invalid_number_reports_location_without_writing(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "asset.csv"
            original = "asset,capacity\nproducer,invalid\n"
            path.write_text(original, encoding="utf-8")
            with duckdb.connect() as connection:
                with self.assertRaisesRegex(ValueError, r":2: invalid number in capacity"):
                    migration.prepare_file(connection, path, {"capacity": Decimal("0.001")})
            self.assertEqual(path.read_text(encoding="utf-8"), original)

    def test_currency_and_missing_values(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "asset-milestone.csv"
            path.write_text("asset,start_up_cost,dr_shifting_cost\nx,12,NA\ny,,0.001\n")
            with duckdb.connect() as connection:
                _, rows, _ = migration.prepare_file(
                    connection,
                    path,
                    {"start_up_cost": Decimal("0.000001"), "dr_shifting_cost": Decimal("0.001")},
                )
            self.assertEqual(rows[1], ["x", "0.000012", "NA"])
            self.assertEqual(rows[2], ["y", "", "0.000001"])


if __name__ == "__main__":
    unittest.main()
