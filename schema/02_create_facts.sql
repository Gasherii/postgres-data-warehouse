-- =============================================================
-- 02_create_facts.sql
-- Central fact table: fact_sales
-- =============================================================

CREATE TABLE IF NOT EXISTS fact_sales (
    sale_sk         BIGSERIAL   PRIMARY KEY,
    order_id        VARCHAR(50) NOT NULL UNIQUE,   -- natural key for upsert
    -- Foreign keys
    customer_sk     BIGINT      REFERENCES dim_customer (customer_sk),
    product_sk      BIGINT      REFERENCES dim_product  (product_sk),
    date_key        INTEGER     REFERENCES dim_date      (date_key),
    region_sk       INTEGER     REFERENCES dim_region    (region_sk),
    -- Degenerate dimensions
    customer_id     VARCHAR(50) NOT NULL,
    product_id      VARCHAR(50) NOT NULL,
    -- Measures
    quantity        INTEGER     NOT NULL CHECK (quantity > 0),
    unit_price_usd  NUMERIC(12,4) NOT NULL,
    total_amount    NUMERIC(14,2) NOT NULL,
    profit_margin   NUMERIC(14,2),
    -- Audit
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Indexes for common query patterns
CREATE INDEX idx_fact_sales_date      ON fact_sales (date_key);
CREATE INDEX idx_fact_sales_customer  ON fact_sales (customer_sk);
CREATE INDEX idx_fact_sales_product   ON fact_sales (product_sk);
CREATE INDEX idx_fact_sales_region    ON fact_sales (region_sk);

-- BRIN index for time-range scans on large tables (very low storage cost)
CREATE INDEX idx_fact_sales_created_brin ON fact_sales USING BRIN (created_at);

-- Partial index: recent 90 days — dramatically faster for dashboards
CREATE INDEX idx_fact_sales_recent ON fact_sales (date_key)
    WHERE date_key >= (
        EXTRACT(YEAR FROM NOW())::int * 10000 +
        EXTRACT(MONTH FROM NOW())::int * 100 +
        EXTRACT(DAY FROM NOW())::int - 90
    );

-- Aggregate table for fast dashboard queries (refreshed by stored procedure)
CREATE TABLE IF NOT EXISTS agg_daily_sales (
    date_key        INTEGER     NOT NULL REFERENCES dim_date (date_key),
    region_sk       INTEGER     REFERENCES dim_region (region_sk),
    total_orders    INTEGER     NOT NULL DEFAULT 0,
    total_revenue   NUMERIC(16,2) NOT NULL DEFAULT 0,
    total_profit    NUMERIC(16,2) NOT NULL DEFAULT 0,
    avg_order_value NUMERIC(12,2),
    refreshed_at    TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (date_key, region_sk)
);
