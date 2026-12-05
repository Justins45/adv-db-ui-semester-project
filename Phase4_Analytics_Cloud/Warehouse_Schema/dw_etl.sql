-- =============================================================================
-- dw_etl.sql - repeatable ETL for the theater warehouse (full refresh)
--
--   1. Run dw_schema.sql once (creates empty dw tables + log tables).
--   2. Run this file to create the procedure dw.run_etl().
--   3. CALL dw.run_etl();   -- as many times as you like
--
-- Design
--   * Full refresh: empties every dw table, then reloads from the source.
--     Same source data in -> same rows out, so re-running is safe.
--   * Dimension inserts use ORDER BY the source id, so surrogate keys are
--     assigned in the same order every run (TRUNCATE ... RESTART IDENTITY).
--   * The whole procedure is one transaction: any error rolls everything back
--     and leaves the previous load untouched.
--   * Every step writes source -> loaded row counts to dw.etl_row_count.
--     A CHECK constraint makes steps that do not reconcile fail the run.
--
-- Assumptions (same as theater_dw.sql)
--   * A ticket is "sold" only when its order has a payment row.
--   * Order-level promo codes are allocated across the order's tickets.
--   * Dates are bucketed in America/Edmonton local time.
-- =============================================================================

CREATE OR REPLACE PROCEDURE dw.run_etl()
LANGUAGE plpgsql
AS $$
DECLARE
    v_run      INTEGER;
    v_src      INTEGER;
    v_n        INTEGER;
    v_n2       INTEGER;
    v_min      DATE;
    v_max      DATE;
    v_nocart   INTEGER;
    v_noorder  INTEGER;
    v_nopay    INTEGER;
BEGIN
    INSERT INTO dw.etl_run DEFAULT VALUES RETURNING run_id INTO v_run;

    -- Empty the warehouse. All tables are listed in ONE statement because
    -- they reference each other through foreign keys.
    TRUNCATE dw.fact_ticket_sales, dw.fact_seat_inventory,
             dw.bridge_performance_genre,
             dw.dim_date, dw.dim_performance, dw.dim_seat, dw.dim_patron,
             dw.dim_promo, dw.dim_payment_method, dw.dim_genre
             RESTART IDENTITY;

    -- ---------------------------------------------------------------- step 1
    -- dim_date: one row per calendar day from the first to the last order or
    -- performance date (local time), so days with no sales still exist.
    SELECT LEAST(MIN(date_time AT TIME ZONE 'America/Edmonton')::date,
                 (SELECT MIN(date_time AT TIME ZONE 'America/Edmonton')::date FROM performance)),
           GREATEST(MAX(date_time AT TIME ZONE 'America/Edmonton')::date,
                    (SELECT MAX(date_time AT TIME ZONE 'America/Edmonton')::date FROM performance))
    INTO v_min, v_max
    FROM "ORDER";

    IF v_min IS NULL OR v_max IS NULL THEN
        RAISE EXCEPTION 'ETL stopped: no orders or performances found in the source';
    END IF;
    v_src := v_max - v_min + 1;

    INSERT INTO dw.dim_date
    SELECT to_char(d, 'YYYYMMDD')::int, d::date,
           EXTRACT(DAY FROM d), EXTRACT(ISODOW FROM d), trim(to_char(d, 'Day')),
           EXTRACT(ISODOW FROM d) IN (6, 7),
           EXTRACT(MONTH FROM d), trim(to_char(d, 'Month')),
           EXTRACT(QUARTER FROM d), EXTRACT(YEAR FROM d)
    FROM generate_series(v_min::timestamp, v_max::timestamp, interval '1 day') AS d
    ORDER BY d;
    GET DIAGNOSTICS v_n = ROW_COUNT;
    INSERT INTO dw.etl_row_count VALUES
        (v_run, 1, 'dim_date', v_src, 0, 0, v_n, 'generated: one row per calendar day in range');

    -- ---------------------------------------------------------------- step 2
    SELECT COUNT(*) INTO v_src FROM performance;
    INSERT INTO dw.dim_performance
           (performance_id, event_id, event_title, event_status, performance_status,
            performance_start, time_of_day)
    SELECT p.id, e.id, e.title, e.status, p.status, p.date_time,
           CASE WHEN EXTRACT(HOUR FROM p.date_time AT TIME ZONE 'America/Edmonton') < 17
                THEN 'MATINEE' ELSE 'EVENING' END
    FROM performance p
    JOIN event e ON e.id = p.event_id
    ORDER BY p.id;
    GET DIAGNOSTICS v_n = ROW_COUNT;
    INSERT INTO dw.etl_row_count VALUES
        (v_run, 2, 'dim_performance', v_src, v_src - v_n, 0, v_n, 'performance joined to event');

    -- ---------------------------------------------------------------- step 3
    SELECT COUNT(*) INTO v_src FROM seat;
    INSERT INTO dw.dim_seat
           (seat_id, seat_row, seat_number, section_name, stage_name, venue_name, city, province)
    SELECT s.id, s.row, s.seat_number, sec.name, st.name, v.name, v.city, v.province
    FROM seat s
    JOIN section sec ON sec.id = s.section_id
    JOIN stage st    ON st.id  = sec.stage_id
    JOIN venue v     ON v.id   = st.venue_id
    ORDER BY s.id;
    GET DIAGNOSTICS v_n = ROW_COUNT;
    INSERT INTO dw.etl_row_count VALUES
        (v_run, 3, 'dim_seat', v_src, v_src - v_n, 0, v_n,
         'seat flattened with section, stage and venue');

    -- ---------------------------------------------------------------- step 4
    SELECT COUNT(*) INTO v_src FROM patron;
    INSERT INTO dw.dim_patron (patron_id, loyalty_tier, membership_status, needs_wheelchair_access)
    SELECT p.id,
           COALESCE(p.loyalty_tier, 'NONE'),
           CASE WHEN p.membership_expiry IS NULL  THEN 'NONE'
                WHEN p.membership_expiry >= NOW() THEN 'ACTIVE'
                ELSE 'EXPIRED' END,
           COALESCE((p.preferences #>> '{accessibility,wheelchair_accessible}')::boolean, FALSE)
    FROM patron p
    ORDER BY p.id;
    GET DIAGNOSTICS v_n = ROW_COUNT;
    INSERT INTO dw.etl_row_count VALUES
        (v_run, 4, 'dim_patron', v_src, v_src - v_n, 0, v_n,
         'no names/email/phone/password copied; JSONB flag flattened');

    -- ---------------------------------------------------------------- step 5
    SELECT COUNT(*) INTO v_src FROM promo_code;
    INSERT INTO dw.dim_promo (promo_key, promo_id, code, discount_type)
    VALUES (0, NULL, 'NO PROMO', 'NONE');
    INSERT INTO dw.dim_promo (promo_id, code, discount_type, p_off, d_off)
    SELECT id, code,
           CASE WHEN p_off IS NOT NULL AND d_off IS NOT NULL THEN 'BOTH'
                WHEN p_off IS NOT NULL THEN 'PERCENT'
                WHEN d_off IS NOT NULL THEN 'DOLLAR'
                ELSE 'NONE' END,
           p_off, d_off
    FROM promo_code
    ORDER BY id;
    GET DIAGNOSTICS v_n = ROW_COUNT;
    INSERT INTO dw.etl_row_count VALUES
        (v_run, 5, 'dim_promo', v_src, v_src - v_n, 1, v_n + 1,
         '+1 "NO PROMO" row (key 0) so fact keys are never NULL');

    -- ---------------------------------------------------------------- step 6
    SELECT COUNT(DISTINCT method) INTO v_src FROM payment;
    INSERT INTO dw.dim_payment_method (method)
    SELECT DISTINCT method FROM payment ORDER BY method;
    GET DIAGNOSTICS v_n = ROW_COUNT;
    INSERT INTO dw.etl_row_count VALUES
        (v_run, 6, 'dim_payment_method', v_src, v_src - v_n, 0, v_n,
         'distinct payment methods actually used');

    -- ---------------------------------------------------------------- step 7
    SELECT COUNT(*) INTO v_src FROM genre;
    INSERT INTO dw.dim_genre (genre_key, genre_id, genre_name)
    VALUES (0, NULL, 'UNKNOWN');
    INSERT INTO dw.dim_genre (genre_id, genre_name)
    SELECT id, name FROM genre ORDER BY id;
    GET DIAGNOSTICS v_n = ROW_COUNT;
    INSERT INTO dw.etl_row_count VALUES
        (v_run, 7, 'dim_genre', v_src, v_src - v_n, 1, v_n + 1,
         '+1 "UNKNOWN" row (key 0) for events with no genre');

    -- ---------------------------------------------------------------- step 8
    -- One row per performance-genre pair; weight = 1 / number of genres.
    SELECT COUNT(*) INTO v_src FROM dw.dim_performance;
    INSERT INTO dw.bridge_performance_genre (performance_key, genre_key, weight)
    SELECT dp.performance_key,
           COALESCE(dg.genre_key, 0),
           1.0 / COUNT(*) OVER (PARTITION BY dp.performance_key)
    FROM dw.dim_performance dp
    LEFT JOIN event_genre eg  ON eg.event_id = dp.event_id
    LEFT JOIN dw.dim_genre dg ON dg.genre_id = eg.genre_id
    ORDER BY dp.performance_key, COALESCE(dg.genre_key, 0);
    GET DIAGNOSTICS v_n = ROW_COUNT;
    INSERT INTO dw.etl_row_count VALUES
        (v_run, 8, 'bridge_performance_genre', v_src, 0, v_n - v_src, v_n,
         'one row per performance-genre pair (rows_added = extra rows from multi-genre events)');

    -- ---------------------------------------------------------------- step 9
    -- fact_ticket_sales. Source = every ticket; only tickets in a PAID order load.
    SELECT COUNT(*) INTO v_src FROM ticket;

    -- Why tickets are excluded (logged in the note so the counts are explainable)
    SELECT COUNT(*) FILTER (WHERE ci.id IS NULL),
           COUNT(*) FILTER (WHERE ci.id IS NOT NULL AND o.id IS NULL),
           COUNT(*) FILTER (WHERE o.id IS NOT NULL AND pay.id IS NULL)
    INTO v_nocart, v_noorder, v_nopay
    FROM ticket t
    LEFT JOIN cart_item ci ON ci.ticket_id = t.id
    LEFT JOIN cart c       ON c.id = ci.cart_id
    LEFT JOIN "ORDER" o    ON o.cart_id = c.id
    LEFT JOIN payment pay  ON pay.order_id = o.id;

    WITH sold AS (
        SELECT t.id AS ticket_id, t.price AS ticket_price,
               o.id AS order_id, o.date_time AS order_dt, o.promo_code_id,
               c.patron_id, ps.seat_id, ps.performance_id, pay.method,
               SUM(t.price) OVER (PARTITION BY o.id) AS order_total
        FROM ticket t
        JOIN cart_item ci        ON ci.ticket_id = t.id
        JOIN cart c              ON c.id = ci.cart_id
        JOIN "ORDER" o           ON o.cart_id = c.id
        JOIN payment pay         ON pay.order_id = o.id
        JOIN performance_seat ps ON ps.id = t.performance_seat_id
    ),
    priced AS (
        SELECT s.*,
               ROUND(LEAST(s.ticket_price,
                     COALESCE(s.ticket_price * pc.p_off, 0)
                   + COALESCE(pc.d_off * s.ticket_price / NULLIF(s.order_total, 0), 0)), 2)
                   AS discount_amount
        FROM sold s
        LEFT JOIN promo_code pc ON pc.id = s.promo_code_id
    )
    INSERT INTO dw.fact_ticket_sales
           (ticket_id, order_id, order_date_key, performance_date_key, performance_key,
            seat_key, patron_key, promo_key, payment_method_key,
            ticket_price, discount_amount, net_price)
    SELECT pr.ticket_id, pr.order_id,
           to_char(pr.order_dt AT TIME ZONE 'America/Edmonton', 'YYYYMMDD')::int,
           to_char(perf.date_time AT TIME ZONE 'America/Edmonton', 'YYYYMMDD')::int,
           dperf.performance_key, dseat.seat_key, dpat.patron_key,
           COALESCE(dpromo.promo_key, 0), dpm.payment_method_key,
           pr.ticket_price, pr.discount_amount, pr.ticket_price - pr.discount_amount
    FROM priced pr
    JOIN performance perf          ON perf.id = pr.performance_id
    JOIN dw.dim_performance dperf  ON dperf.performance_id = pr.performance_id
    JOIN dw.dim_seat dseat         ON dseat.seat_id = pr.seat_id
    JOIN dw.dim_patron dpat        ON dpat.patron_id = pr.patron_id
    LEFT JOIN dw.dim_promo dpromo  ON dpromo.promo_id = pr.promo_code_id
    JOIN dw.dim_payment_method dpm ON dpm.method = pr.method
    ORDER BY pr.ticket_id;
    GET DIAGNOSTICS v_n = ROW_COUNT;
    INSERT INTO dw.etl_row_count VALUES
        (v_run, 9, 'fact_ticket_sales', v_src, v_nocart + v_noorder + v_nopay, 0, v_n,
         format('excluded: %s not in any cart, %s in a cart with no order, %s in an order with no payment',
                v_nocart, v_noorder, v_nopay));

    -- --------------------------------------------------------------- step 10
    SELECT COUNT(*) INTO v_src FROM performance_seat;
    INSERT INTO dw.fact_seat_inventory
           (performance_key, seat_key, performance_date_key, seat_status, seat_count, sold_flag)
    SELECT dperf.performance_key, dseat.seat_key,
           to_char(perf.date_time AT TIME ZONE 'America/Edmonton', 'YYYYMMDD')::int,
           ps.status, 1, CASE WHEN ps.status = 'SOLD' THEN 1 ELSE 0 END
    FROM performance_seat ps
    JOIN performance perf         ON perf.id = ps.performance_id
    JOIN dw.dim_performance dperf ON dperf.performance_id = ps.performance_id
    JOIN dw.dim_seat dseat        ON dseat.seat_id = ps.seat_id
    ORDER BY dperf.performance_key, dseat.seat_key;
    GET DIAGNOSTICS v_n = ROW_COUNT;
    INSERT INTO dw.etl_row_count VALUES
        (v_run, 10, 'fact_seat_inventory', v_src, v_src - v_n, 0, v_n,
         'one row per performance seat');

    -- Finish: fingerprint of the fact table (proves identical content, not just counts)
    UPDATE dw.etl_run
    SET finished_at   = clock_timestamp(),
        status        = 'SUCCESS',
        fact_checksum = (SELECT md5(COALESCE(string_agg(
                             concat_ws(':', ticket_id, order_id, order_date_key,
                                       performance_date_key, performance_key, seat_key,
                                       patron_key, promo_key, payment_method_key,
                                       ticket_price, discount_amount, net_price),
                             ',' ORDER BY ticket_id), ''))
                         FROM dw.fact_ticket_sales)
    WHERE run_id = v_run;
END;
$$;


-- =============================================================================
-- HOW TO USE (run each statement on its own)
-- =============================================================================

-- Run the ETL twice
-- CALL dw.run_etl();
-- CALL dw.run_etl();

-- 1) Row counts for the latest run: source -> warehouse
SELECT step_no, target_table, source_rows, rows_excluded, rows_added, loaded_rows, note
FROM dw.etl_row_count
WHERE run_id = (SELECT MAX(run_id) FROM dw.etl_run WHERE status = 'SUCCESS')
ORDER BY step_no;

-- 2) Prove a re-run gives the same result: latest run vs the one before it
WITH runs AS (
    SELECT run_id, LAG(run_id) OVER (ORDER BY run_id) AS prev_run
    FROM dw.etl_run WHERE status = 'SUCCESS'
),
latest AS (SELECT * FROM runs ORDER BY run_id DESC LIMIT 1)
SELECT a.step_no, a.target_table,
       b.loaded_rows AS previous_run, a.loaded_rows AS latest_run,
       CASE WHEN a.source_rows = b.source_rows
             AND a.rows_excluded = b.rows_excluded
             AND a.rows_added = b.rows_added
             AND a.loaded_rows = b.loaded_rows THEN 'SAME' ELSE 'DIFFERENT' END AS status
FROM latest l
JOIN dw.etl_row_count a ON a.run_id = l.run_id
JOIN dw.etl_row_count b ON b.run_id = l.prev_run AND b.step_no = a.step_no
ORDER BY a.step_no;

-- 3) Same fact content too? (checksums should be identical)
SELECT run_id, status, started_at, fact_checksum
FROM dw.etl_run
ORDER BY run_id DESC
LIMIT 5;
