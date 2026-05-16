"""
Seed Data Generator
-------------------
Generates realistic synthetic data for local development and demos.
Populates: dim_date, dim_customer, dim_product, fact_sales.

Usage:
    python scripts/seed_data.py --rows 50000 --years 2
"""

import argparse
import os
import random
from datetime import date, timedelta

import psycopg2
from psycopg2.extras import execute_values
from faker import Faker

fake = Faker()
random.seed(42)

DB_CONFIG = {
    "host":     os.getenv("DB_HOST", "localhost"),
    "port":     int(os.getenv("DB_PORT", "5432")),
    "user":     os.getenv("DB_USER", "airflow"),
    "password": os.getenv("DB_PASSWORD", "airflow"),
    "dbname":   os.getenv("DB_NAME", "warehouse"),
}

REGIONS    = ["EAST", "WEST", "NORTH", "SOUTH"]
SEGMENTS   = ["Enterprise", "SMB", "Consumer"]
CATEGORIES = {
    "Electronics":  ["Laptop", "Phone", "Tablet", "Headphones", "Camera"],
    "Clothing":     ["T-Shirt", "Jeans", "Jacket", "Sneakers", "Watch"],
    "Food & Beverage": ["Coffee", "Tea", "Snacks", "Juice", "Supplement"],
}


def seed_dim_date(conn, start: date, end: date):
    print(f"Seeding dim_date ({start} → {end}) ...")
    rows = []
    d = start
    while d <= end:
        rows.append((
            int(d.strftime("%Y%m%d")), d,
            d.year, (d.month - 1) // 3 + 1, d.month,
            d.strftime("%B"), d.isocalendar()[1],
            d.day, d.isoweekday(),
            d.strftime("%A"),
            d.isoweekday() >= 6, False,
        ))
        d += timedelta(days=1)
    sql = """
        INSERT INTO dim_date
            (date_key, full_date, year, quarter, month, month_name,
             week, day_of_month, day_of_week, day_name, is_weekend, is_holiday)
        VALUES %s
        ON CONFLICT (date_key) DO NOTHING
    """
    with conn.cursor() as cur:
        execute_values(cur, sql, rows)
    conn.commit()
    print(f"  {len(rows)} date rows inserted.")


def seed_dimensions(conn, n_customers=200, n_products=80):
    print("Seeding dim_customer ...")
    customers = []
    for _ in range(n_customers):
        customers.append((
            f"CUST-{fake.unique.random_int(1000, 9999)}",
            fake.name(), fake.email(),
            random.choice(["Kenya", "Nigeria", "Ghana", "South Africa", "Egypt"]),
            fake.city(),
            random.choice(SEGMENTS),
        ))
    with conn.cursor() as cur:
        execute_values(cur, """
            INSERT INTO dim_customer
                (customer_id, full_name, email, country, city, segment)
            VALUES %s ON CONFLICT DO NOTHING
        """, customers)
    conn.commit()

    print("Seeding dim_product ...")
    products = []
    for cat, items in CATEGORIES.items():
        for item in items:
            products.append((
                f"PROD-{fake.unique.random_int(100, 999)}",
                item, cat,
                item.split()[0],
                fake.company(),
                round(random.uniform(5, 200), 2),
            ))
    with conn.cursor() as cur:
        execute_values(cur, """
            INSERT INTO dim_product
                (product_id, product_name, category, subcategory, brand, unit_cost)
            VALUES %s ON CONFLICT (product_id) DO NOTHING
        """, products)
    conn.commit()
    print(f"  {len(customers)} customers, {len(products)} products.")
    return customers, products


def seed_fact_sales(conn, customers, products, n_rows, start: date, end: date):
    print(f"Seeding fact_sales ({n_rows} rows) ...")
    date_range = (end - start).days

    rows = []
    for _ in range(n_rows):
        cust = random.choice(customers)
        prod = random.choice(products)
        qty  = random.randint(1, 20)
        price = round(prod[5] * random.uniform(1.1, 2.5), 2)
        sale_date = start + timedelta(days=random.randint(0, date_range))
        rows.append((
            f"ORD-{fake.unique.random_int(10000, 999999)}",
            cust[0], prod[0],
            int(sale_date.strftime("%Y%m%d")),
            qty, price,
            round(qty * price, 2),
            round(qty * price * 0.35, 2),
            random.choice(REGIONS),
        ))

    with conn.cursor() as cur:
        execute_values(cur, """
            INSERT INTO fact_sales
                (order_id, customer_id, product_id, date_key,
                 quantity, unit_price_usd, total_amount, profit_margin, region)
            VALUES %s ON CONFLICT (order_id) DO NOTHING
        """, rows)
    conn.commit()
    print(f"  {len(rows)} sales rows inserted.")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--rows",  type=int, default=10000)
    parser.add_argument("--years", type=int, default=2)
    args = parser.parse_args()

    end   = date.today()
    start = date(end.year - args.years, 1, 1)

    conn = psycopg2.connect(**DB_CONFIG)
    try:
        seed_dim_date(conn, start, end)
        customers, products = seed_dimensions(conn)
        seed_fact_sales(conn, customers, products, args.rows, start, end)
        print("Seed complete.")
    finally:
        conn.close()


if __name__ == "__main__":
    main()
