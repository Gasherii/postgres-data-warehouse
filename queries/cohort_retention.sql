-- =============================================================
-- cohort_retention.sql
-- Monthly cohort retention analysis
-- Shows what % of customers from each acquisition month
-- returned to purchase in subsequent months.
-- =============================================================

WITH cohorts AS (
    -- Identify each customer's first purchase month (acquisition cohort)
    SELECT
        c.customer_id,
        DATE_TRUNC('month', MIN(d.full_date))::DATE AS cohort_month
    FROM fact_sales  fs
    JOIN dim_customer c ON fs.customer_sk = c.customer_sk AND c.is_current = TRUE
    JOIN dim_date     d ON fs.date_key    = d.date_key
    GROUP BY c.customer_id
),

customer_activity AS (
    -- All purchase months per customer
    SELECT
        c.customer_id,
        DATE_TRUNC('month', d.full_date)::DATE AS activity_month
    FROM fact_sales  fs
    JOIN dim_customer c ON fs.customer_sk = c.customer_sk AND c.is_current = TRUE
    JOIN dim_date     d ON fs.date_key    = d.date_key
    GROUP BY c.customer_id, activity_month
),

cohort_size AS (
    SELECT cohort_month, COUNT(DISTINCT customer_id) AS cohort_customers
    FROM   cohorts
    GROUP  BY cohort_month
),

retention AS (
    SELECT
        co.cohort_month,
        ca.activity_month,
        -- Number of months since acquisition
        EXTRACT(YEAR  FROM AGE(ca.activity_month, co.cohort_month)) * 12 +
        EXTRACT(MONTH FROM AGE(ca.activity_month, co.cohort_month))  AS months_since_acquisition,
        COUNT(DISTINCT ca.customer_id) AS returning_customers
    FROM   cohorts          co
    JOIN   customer_activity ca USING (customer_id)
    GROUP  BY co.cohort_month, ca.activity_month
)

SELECT
    r.cohort_month,
    cs.cohort_customers,
    r.months_since_acquisition,
    r.returning_customers,
    ROUND(100.0 * r.returning_customers / cs.cohort_customers, 1) AS retention_rate_pct
FROM   retention    r
JOIN   cohort_size  cs USING (cohort_month)
WHERE  r.months_since_acquisition BETWEEN 0 AND 11
ORDER  BY r.cohort_month, r.months_since_acquisition;
