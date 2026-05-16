-- =============================================================
-- upsert_dim_customer.sql
-- SCD Type 2 upsert for dim_customer
-- Preserves full history; new row on any attribute change.
-- =============================================================

CREATE OR REPLACE PROCEDURE upsert_dim_customer(
    p_customer_id   VARCHAR,
    p_full_name     VARCHAR,
    p_email         VARCHAR,
    p_country       VARCHAR,
    p_city          VARCHAR,
    p_segment       VARCHAR
)
LANGUAGE plpgsql AS $$
DECLARE
    v_existing_sk   BIGINT;
    v_changed       BOOLEAN := FALSE;
BEGIN
    -- Check if current row exists and has changed
    SELECT customer_sk
    INTO   v_existing_sk
    FROM   dim_customer
    WHERE  customer_id = p_customer_id
      AND  is_current  = TRUE;

    IF FOUND THEN
        SELECT TRUE INTO v_changed
        FROM   dim_customer
        WHERE  customer_sk = v_existing_sk
          AND  (
              full_name IS DISTINCT FROM p_full_name  OR
              email     IS DISTINCT FROM p_email       OR
              country   IS DISTINCT FROM p_country     OR
              city      IS DISTINCT FROM p_city         OR
              segment   IS DISTINCT FROM p_segment
          );
    END IF;

    IF NOT FOUND THEN
        -- Brand-new customer
        INSERT INTO dim_customer
            (customer_id, full_name, email, country, city, segment)
        VALUES
            (p_customer_id, p_full_name, p_email, p_country, p_city, p_segment);

    ELSIF v_changed THEN
        -- Expire the current row
        UPDATE dim_customer
           SET effective_to = CURRENT_DATE - INTERVAL '1 day',
               is_current   = FALSE
         WHERE customer_sk  = v_existing_sk;

        -- Insert new current row
        INSERT INTO dim_customer
            (customer_id, full_name, email, country, city, segment, effective_from)
        VALUES
            (p_customer_id, p_full_name, p_email, p_country, p_city, p_segment, CURRENT_DATE);

    END IF;
    -- If found and unchanged: no-op (idempotent)
END;
$$;


-- Helper: call upsert_dim_customer for a batch via a staging table
-- Usage: CALL batch_upsert_customers();
CREATE OR REPLACE PROCEDURE batch_upsert_customers()
LANGUAGE plpgsql AS $$
DECLARE
    r RECORD;
BEGIN
    FOR r IN SELECT * FROM staging_customers LOOP
        CALL upsert_dim_customer(
            r.customer_id,
            r.full_name,
            r.email,
            r.country,
            r.city,
            r.segment
        );
    END LOOP;
    TRUNCATE staging_customers;
    RAISE NOTICE 'Batch customer upsert complete';
END;
$$;
