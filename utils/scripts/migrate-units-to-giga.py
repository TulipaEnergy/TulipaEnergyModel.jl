"""Migrate input data from Mega/CUR units to Giga/MCUR units (issue #1679).

Physical quantities: MW -> GW, MWh -> GWh (divide by 1e3).
Monetary quantities: CUR -> MCUR, so per-MW/MWh costs divide by 1e3
(e.g. CUR/MW -> MCUR/GW) and per-unit costs divide by 1e6
(CUR/unit -> MCUR/unit, CUR/p.u./h -> MCUR/p.u./h).

Column factors are derived from the `unit_of_measure` entries in
src/input-schemas.json, plus the explicit extras below for columns that
have no schema unit. Only the converted cells are rewritten; all other
bytes of each CSV are preserved.

Note: docs/src/data/obz raw data is already in GW/GWh, so only its
`variable_cost` (EUR/MWh -> MEUR/GWh) is converted there.
Bid assets (consumer with basic integer unit commitment) keep
`capacity = 1.0`: it is a dimensionless normalization for the loop
flow (incoming flow = loop flow * peak_demand), not 1 MW.

Run from the repository root:

    python utils/scripts/migrate-units-to-giga.py
"""

import csv
import glob
import json
import os

# Factor by (new) unit_of_measure in src/input-schemas.json. The schema
# already uses Giga/MCUR units; this script converts legacy Mega/CUR data
# values to match. Do not run it twice on the same data.
UNIT_FACTORS = {
    "GW": 1e-3,
    "GWh": 1e-3,
    "GWh/year": 1e-3,
    "MCUR/GW": 1e-3,
    "MCUR/GWh": 1e-3,
    "MCUR/GW/year": 1e-3,
    "MCUR/GWh/year": 1e-3,
    "MCUR/GWh or other units depending on the commodity": 1e-3,
    "MCUR/unit": 1e-6,
    "MCUR/p.u./h": 1e-6,
}

# Columns without a schema unit_of_measure, as {table: {column: factor}}.
EXTRA_FACTORS = {
    # Legacy column in some asset-milestone.csv files (CUR/MWh).
    "asset_milestone": {"commodity_price": 1e-3},
    # Group constraint expression is coefficient * units, in MW.
    "investment_group_asset": {"rhs": 1e-3},
    "investment_group_asset_membership": {"coefficient": 1e-3},
    # MVA -> GVA, to match flows in GW in the DC power flow constraint.
    "model_parameters": {"power_system_base": 1e-3},
    # DEMOSES bids input (peak_demand in MW, operational_cost in CUR/MWh).
    "bids": {"peak_demand": 1e-3, "operational_cost": 1e-3},
}

# Raw obz data is already in GW/GWh; only variable_cost is EUR/MWh.
OBZ_FACTORS = {"flows-assets-connections-yearly-data": {"variable_cost": 1e-3}}


def schema_factors():
    with open("src/input-schemas.json") as f:
        schema = json.load(f)
    factors = {}
    for table, columns in schema.items():
        for column, spec in columns.items():
            unit = spec.get("unit_of_measure")
            if unit in UNIT_FACTORS:
                factors.setdefault(table, {})[column] = UNIT_FACTORS[unit]
    for table, columns in EXTRA_FACTORS.items():
        factors.setdefault(table, {}).update(columns)
    return factors


def format_value(text, factor):
    # Exact decimal scaling of the original text, so 18.0 * 1e-3 stays
    # "0.018" instead of the binary-float artifact 0.018000000000000002.
    from decimal import Decimal

    value = Decimal(text) * Decimal(str(factor))
    return format(value.normalize(), "f")


def migrate_file(path, column_factors, table=None):
    with open(path, newline="") as f:
        rows = list(csv.reader(f))
    if not rows:
        return 0
    header = rows[0]
    targets = {
        header.index(column): factor
        for column, factor in column_factors.items()
        if column in header
    }
    if not targets:
        return 0
    # Bid assets keep capacity = 1.0 (dimensionless normalization).
    bid_capacity_index = None
    if table == "asset" and "capacity" in header:
        bid_capacity_index = header.index("capacity")
    type_index = header.index("type") if "type" in header else None
    uc_index = (
        header.index("unit_commitment") if "unit_commitment" in header else None
    )
    uc_int_index = (
        header.index("unit_commitment_integer")
        if "unit_commitment_integer" in header
        else None
    )
    changed = 0
    for row in rows[1:]:
        is_bid = (
            bid_capacity_index is not None
            and type_index is not None
            and uc_index is not None
            and uc_int_index is not None
            and row[type_index] == "consumer"
            and row[uc_index] == "basic"
            and row[uc_int_index] == "true"
        )
        for index, factor in targets.items():
            if is_bid and index == bid_capacity_index:
                continue
            if index >= len(row) or row[index] in ("", "NA", "missing"):
                continue
            if float(row[index]) == 0:
                continue
            row[index] = format_value(row[index], factor)
            changed += 1
    if changed:
        with open(path, "w", newline="") as f:
            csv.writer(f, lineterminator="\n").writerows(rows)
    return changed


def migrate_folder(folder, factors, label):
    total = 0
    for path in sorted(glob.glob(os.path.join(folder, "*.csv"))):
        table = os.path.basename(path)[:-4].replace("-", "_")
        if table in factors:
            changed = migrate_file(path, factors[table], table)
            if changed:
                print(f"{label}: {path}: {changed} values")
                total += changed
    return total


def main():
    factors = schema_factors()
    total = 0
    for folder in sorted(glob.glob("test/inputs/*")):
        if os.path.isdir(folder):
            total += migrate_folder(folder, factors, "test")
    total += migrate_folder("benchmark/EU", factors, "benchmark")
    for folder in sorted(
        glob.glob("docs/src/10-tutorials/my-awesome-energy-system/*")
    ):
        if os.path.isdir(folder):
            total += migrate_folder(folder, factors, "tutorial")
    obz = {
        table.replace("-", "_"): columns for table, columns in OBZ_FACTORS.items()
    }
    total += migrate_folder("docs/src/data/obz", obz, "obz")
    print(f"Total converted values: {total}")


if __name__ == "__main__":
    main()
