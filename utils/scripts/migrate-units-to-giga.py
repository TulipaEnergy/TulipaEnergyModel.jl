"""Convert legacy Mega/CUR CSV data to Giga/MCUR units.

Run once, from the repository root, on unconverted data:

    uv run --with duckdb python utils/scripts/migrate-units-to-giga.py

The script cannot detect previously converted data. Restore the original CSVs
before rerunning it. OBZ physical data is already in Giga units; only its
variable cost is converted.
"""

import csv
import json
from decimal import Decimal, localcontext
from pathlib import Path

import duckdb

UNIT_FACTORS = {
    "GW": Decimal("0.001"),
    "GWh": Decimal("0.001"),
    "GWh/year": Decimal("0.001"),
    "MCUR/GW": Decimal("0.001"),
    "MCUR/GWh": Decimal("0.001"),
    "MCUR/GW/year": Decimal("0.001"),
    "MCUR/GWh/year": Decimal("0.001"),
    "MCUR/GWh or other units depending on the commodity": Decimal("0.001"),
    "MCUR/unit": Decimal("0.000001"),
    "MCUR/p.u./h": Decimal("0.000001"),
}
EXTRA_FACTORS = {
    "asset_milestone": {"commodity_price": Decimal("0.001")},
    "investment_group_asset": {"rhs": Decimal("0.001")},
    "investment_group_asset_membership": {"coefficient": Decimal("0.001")},
    "model_parameters": {"power_system_base": Decimal("0.001")},
    "bids": {
        "peak_demand": Decimal("0.001"),
        "operational_cost": Decimal("0.001"),
    },
}
OBZ_FACTORS = {"variable_cost": Decimal("0.001")}
MISSING = {"", "NA", "missing"}


def schema_factors():
    with Path("src/input-schemas.json").open(encoding="utf-8") as file:
        schema = json.load(file)
    factors = {}
    for table, columns in schema.items():
        for column, spec in columns.items():
            unit = spec.get("unit_of_measure")
            if unit in UNIT_FACTORS:
                factors.setdefault(table, {})[column] = UNIT_FACTORS[unit]
    for table, columns in EXTRA_FACTORS.items():
        factors.setdefault(table, {}).update(columns)
    return factors


def bid_assets(folder):
    path = folder / "bids.csv"
    if not path.exists():
        return set()
    with path.open(newline="", encoding="utf-8") as file:
        reader = csv.DictReader(file)
        if not reader.fieldnames or "asset" not in reader.fieldnames:
            raise ValueError(f"{path}: bids must identify their asset")
        assets = [row["asset"] for row in reader]
    if any(not asset for asset in assets) or len(assets) != len(set(assets)):
        raise ValueError(f"{path}: bid assets must be nonempty and unique")
    return set(assets)


def validate_values(connection, path, columns):
    values = ", ".join(
        f"('{column}', \"{column.replace(chr(34), chr(34) * 2)}\")"
        for column in columns
    )
    invalid = connection.execute(
        f"""
        WITH source AS (
            SELECT row_number() OVER () + 1 AS row_number, *
            FROM read_csv(?, header = true, all_varchar = true)
        )
        SELECT source.row_number, cells.name, cells.value
        FROM source, LATERAL (VALUES {values}) AS cells(name, value)
        WHERE cells.value IS NOT NULL AND cells.value NOT IN ('', 'NA', 'missing')
          AND (TRY_CAST(cells.value AS DOUBLE) IS NULL
               OR NOT isfinite(TRY_CAST(cells.value AS DOUBLE)))
        ORDER BY source.row_number, cells.name
        LIMIT 1
        """,
        [str(path)],
    ).fetchone()
    if invalid:
        row, column, value = invalid
        raise ValueError(f"{path}:{row}: invalid number in {column}: {value!r}")


def convert_value(text, factor):
    value = Decimal(text)
    if not value.is_finite():
        raise ValueError(f"Non-finite number: {text!r}")
    if value.is_zero():
        return text
    with localcontext() as context:
        context.prec = max(28, len(value.as_tuple().digits) + 10)
        return format((value * factor).normalize(), "f")


def prepare_file(connection, path, column_factors, bid_names=frozenset()):
    with path.open(newline="", encoding="utf-8") as file:
        rows = list(csv.reader(file, strict=True))
    if not rows:
        return None
    header = rows[0]
    if len(header) != len(set(header)):
        raise ValueError(f"{path}: duplicate column names")
    targets = {header.index(col): factor for col, factor in column_factors.items() if col in header}
    if not targets:
        return None
    for row_number, row in enumerate(rows[1:], 2):
        if len(row) != len(header):
            raise ValueError(f"{path}:{row_number}: expected {len(header)} columns, got {len(row)}")
    validate_values(connection, path, [header[index] for index in targets])

    asset_index = header.index("asset") if "asset" in header else None
    capacity_index = header.index("capacity") if "capacity" in header else None
    found_bids = set()
    changed = 0
    for row_number, row in enumerate(rows[1:], 2):
        is_bid = asset_index is not None and row[asset_index] in bid_names
        if is_bid:
            required = {
                "type": "consumer",
                "unit_commitment": "basic",
                "unit_commitment_integer": "true",
                "capacity": "1.0",
            }
            if any(col not in header or row[header.index(col)] != val for col, val in required.items()):
                raise ValueError(f"{path}:{row_number}: bid asset has unexpected normalization")
            found_bids.add(row[asset_index])
        for index, factor in targets.items():
            if (is_bid and index == capacity_index) or row[index] in MISSING:
                continue
            converted = convert_value(row[index], factor)
            if converted != row[index]:
                row[index] = converted
                changed += 1
    if bid_names and found_bids != bid_names:
        raise ValueError(f"{path}: missing bid assets: {sorted(bid_names - found_bids)}")
    return (path, rows, changed)


def main():
    factors = schema_factors()
    folders = sorted(path for path in Path("test/inputs").iterdir() if path.is_dir())
    folders.append(Path("benchmark/EU"))
    folders.extend(
        sorted(
            path
            for path in Path("docs/src/10-tutorials/my-awesome-energy-system").iterdir()
            if path.is_dir()
        )
    )
    jobs = []
    with duckdb.connect() as connection:
        for folder in folders:
            bids = bid_assets(folder)
            for path in sorted(folder.glob("*.csv")):
                table = path.stem.replace("-", "_")
                if table in factors:
                    result = prepare_file(
                        connection, path, factors[table], bids if table == "asset" else frozenset()
                    )
                    if result:
                        jobs.append(result)
        obz = Path("docs/src/data/obz/flows-assets-connections-yearly-data.csv")
        result = prepare_file(connection, obz, OBZ_FACTORS)
        if result:
            jobs.append(result)

    total = 0
    for path, rows, changed in jobs:
        if changed:
            with path.open("w", newline="", encoding="utf-8") as file:
                csv.writer(file, lineterminator="\n").writerows(rows)
            print(f"{path}: {changed} values")
            total += changed
    print(f"Total converted values: {total}")


if __name__ == "__main__":
    main()
