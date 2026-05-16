-- =============================================================
-- 01_create_dimensions.sql
-- Kimball-style dimension tables for the sales data warehouse
-- =============================================================

-- Date dimension (pre-populated via seed script)
CREATE TABLE IF NOT EXISTS dim_date (
    date_key        INTEGER PRIMARY KEY,          -- YYYYMMDD
    full_date       DATE        NOT NULL,
    year            SMALLINT    NOT NULL,
    quarter         SMALLINT    NOT NULL CHECK (quarter BETWEEN 1 AND 4),
    month           SMALLINT    NOT NULL CHECK (month  BETWEEN 1 AND 12),
    month_name      VARCHAR(10) NOT NULL,
    week            SMALLINT    NOT NULL,
    day_of_month    SMALLINT    NOT NULL,
    day_of_week     SMALLINT    NOT NULL,         -- 1=Mon … 7=Sun
    day_name        VARCHAR(10) NOT NULL,
    is_weekend      BOOLEAN     NOT NULL DEFAULT FALSE,
    is_holiday      BOOLEAN     NOT NULL DEFAULT FALSE
);

-- Customer dimension (SCD Type 2)
CREATE TABLE IF NOT EXISTS dim_customer (
    customer_sk     BIGSERIAL   PRIMARY KEY,
    customer_id     VARCHAR(50) NOT NULL,
    full_name       VARCHAR(200),
    email           VARCHAR(200),
    country         VARCHAR(100),
    city            VARCHAR(100),
    segment         VARCHAR(50),                  -- e.g. Enterprise, SMB, Consumer
    -- SCD Type 2 columns
    effective_from  DATE        NOT NULL DEFAULT CURRENT_DATE,
    effective_to    DATE        NOT NULL DEFAULT '9999-12-31',
    is_current      BOOLEAN     NOT NULL DEFAULT TRUE,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_dim_customer_id     ON dim_customer (customer_id);
CREATE INDEX idx_dim_customer_curr   ON dim_customer (customer_id) WHERE is_current = TRUE;

-- Product dimension
CREATE TABLE IF NOT EXISTS dim_product (
    product_sk      BIGSERIAL   PRIMARY KEY,
    product_id      VARCHAR(50) NOT NULL UNIQUE,
    product_name    VARCHAR(200),
    category        VARCHAR(100),
    subcategory     VARCHAR(100),
    brand           VARCHAR(100),
    unit_cost       NUMERIC(10,2),
    effective_from  DATE        NOT NULL DEFAULT CURRENT_DATE,
    effective_to    DATE        NOT NULL DEFAULT '9999-12-31',
    is_current      BOOLEAN     NOT NULL DEFAULT TRUE,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_dim_product_id ON dim_product (product_id);

-- Region dimension
CREATE TABLE IF NOT EXISTS dim_region (
    region_sk       SERIAL      PRIMARY KEY,
    region_code     VARCHAR(20) NOT NULL UNIQUE,
    region_name     VARCHAR(100),
    country         VARCHAR(100),
    continent       VARCHAR(50)
);

INSERT INTO dim_region (region_code, region_name, country, continent) VALUES
    ('EAST',  'East Africa',   'Kenya',   'Africa'),
    ('WEST',  'West Africa',   'Nigeria', 'Africa'),
    ('NORTH', 'North Africa',  'Egypt',   'Africa'),
    ('SOUTH', 'Southern Africa','South Africa','Africa'),
    ('UNKNOWN','Unknown',      NULL,      NULL)
ON CONFLICT (region_code) DO NOTHING;
