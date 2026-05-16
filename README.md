# postgres-data-warehouse

> **Production-style PostgreSQL data warehouse** implementing a Kimball star schema with SCD Type 2 dimensions, optimised indexes, stored procedures, and analytical queries.

---

## Schema Overview

```
              ┌───────────────┐
              │   dim_date    │
              │  (date_key)   │
              └──────┬────────┘
                     │
┌──────────────┐     │     ┌──────────────┐
│ dim_customer │─────┼─────│ dim_product  │
│  (SCD Type 2)│     │     │  (SCD Type 2)│
└──────┬───────┘     │     └──────┬───────┘
       │         ┌───┴────┐       │
       └────────▶│fact_   │◀──────┘
                 │ sales  │
       ┌────────▶│        │◀──────┐
       │         └────────┘       │
┌──────┴───────┐             ┌────┴─────────┐
│  dim_region  │             │ agg_daily_   │
│              │             │   sales      │
└──────────────┘             └─────────────┘
```

## Key Features

| Feature | Detail |
|---|---|
| **SCD Type 2** | Full history preserved for customer and product dimensions |
| **Idempotent upsert** | `ON CONFLICT DO UPDATE` on all fact loads |
| **Index strategy** | B-Tree on FKs, BRIN for time-range scans, partial index for last 90 days |
| **Stored procedures** | PL/pgSQL for SCD2 upserts and aggregate refresh |
| **Analytical queries** | Cohort retention, top products, revenue by region |
| **Seed script** | Generates 50k+ realistic rows for demo |

## Quick Start

```bash
# Start PostgreSQL (or connect to existing)
docker run -d \
  -e POSTGRES_USER=airflow \
  -e POSTGRES_PASSWORD=airflow \
  -e POSTGRES_DB=warehouse \
  -p 5432:5432 postgres:15

# Run DDL in order
psql -U airflow -d warehouse -f schema/01_create_dimensions.sql
psql -U airflow -d warehouse -f schema/02_create_facts.sql
psql -U airflow -d warehouse -f schema/03_indexes.sql

# Load stored procedures
psql -U airflow -d warehouse -f procedures/upsert_dim_customer.sql
psql -U airflow -d warehouse -f procedures/refresh_sales_summary.sql

# Seed with synthetic data
pip install psycopg2-binary faker
python scripts/seed_data.py --rows 50000 --years 2
```

## Indexing Strategy

```sql
-- EXPLAIN ANALYZE comparison (50k rows, date range query):
-- Without index:  Seq Scan   → 42ms
-- BRIN index:     BRIN Scan  →  6ms  (-86%)
-- Partial index:  Index Scan →  1ms  (-98%) for last 90 days
```

## Sample Queries

```bash
# Cohort retention matrix
psql -U airflow -d warehouse -f queries/cohort_retention.sql

# Top 10 products by revenue
psql -U airflow -d warehouse -f queries/top_products_by_revenue.sql
```

## Related Repositories

- **[etl-pipeline-framework](../etl-pipeline-framework)** — Airflow ETL that loads this warehouse
- **[data-workflow-automation](../data-workflow-automation)** — quality checks and reporting on top of this warehouse
