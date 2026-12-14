"""
Load the raw Olist CSV files into a local DuckDB warehouse.

What this does:
  1. Reads each CSV in data/raw/
  2. Loads it, unchanged, into a table in the `raw` schema of data/olist.duckdb
  3. Adds two audit columns: when it was loaded and from which file
  4. Checks each table's row count against the published dataset size

Run it from the repo root:
    python scripts/load_raw.py
"""

from datetime import datetime, timezone
from pathlib import Path
import sys

import duckdb

REPO_ROOT = Path(__file__).resolve().parent.parent
RAW_DIR = REPO_ROOT / "data" / "raw"
DB_PATH = REPO_ROOT / "data" / "olist.duckdb"

# file name -> (table name, expected row count from the Kaggle dataset)
SOURCES = {
    "olist_customers_dataset.csv": ("customers", 99_441),
    "olist_geolocation_dataset.csv": ("geolocation", 1_000_163),
    "olist_order_items_dataset.csv": ("order_items", 112_650),
    "olist_order_payments_dataset.csv": ("order_payments", 103_886),
    "olist_order_reviews_dataset.csv": ("order_reviews", 99_224),
    "olist_orders_dataset.csv": ("orders", 99_441),
    "olist_products_dataset.csv": ("products", 32_951),
    "olist_sellers_dataset.csv": ("sellers", 3_095),
    "product_category_name_translation.csv": ("category_translation", 71),
}


def main() -> int:
    missing = [f for f in SOURCES if not (RAW_DIR / f).exists()]
    if missing:
        print(f"Missing files in {RAW_DIR}: {missing}")
        return 1

    loaded_at = datetime.now(timezone.utc).isoformat(timespec="seconds")
    con = duckdb.connect(str(DB_PATH))
    con.execute("CREATE SCHEMA IF NOT EXISTS raw")

    problems = []
    print(f"{'table':<24}{'rows':>12}{'expected':>12}  status")
    for file_name, (table, expected) in SOURCES.items():
        path = RAW_DIR / file_name
        # read_csv detects column types; review comments contain line breaks,
        # so quoted newlines must be allowed.
        con.execute(
            f"""
            CREATE OR REPLACE TABLE raw.{table} AS
            SELECT
                *,
                TIMESTAMP '{loaded_at[:19]}' AS _loaded_at,
                '{file_name}' AS _source_file
            FROM read_csv(?, header = true, auto_detect = true,
                          strict_mode = false, sample_size = -1)
            """,
            [str(path)],
        )
        rows = con.execute(f"SELECT count(*) FROM raw.{table}").fetchone()[0]
        status = "ok" if rows == expected else "CHECK"
        if rows != expected:
            problems.append(table)
        print(f"{table:<24}{rows:>12,}{expected:>12,}  {status}")

    con.close()
    print(f"\nWarehouse: {DB_PATH}")
    if problems:
        print(f"Row counts differ for: {problems}. Re-download the data or tell Claude.")
        return 1
    print("All tables loaded with the expected row counts.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
