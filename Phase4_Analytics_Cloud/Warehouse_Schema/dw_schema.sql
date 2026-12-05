-- =============================================================================
-- dw_schema.sql - run ONCE to (re)create the empty warehouse (schema "dw")
-- plus the ETL logging tables. Loading is done by dw_etl.sql (CALL dw.run_etl()).
-- Same tables, grain and keys as the earlier theater_dw.sql, minus the load.
-- WARNING: drops the dw schema and everything in it.
-- =============================================================================
DROP SCHEMA IF EXISTS dw CASCADE;
CREATE SCHEMA dw;

-- -----------------------------------------------------------------------------
-- DIMENSIONS
-- -----------------------------------------------------------------------------

-- Hierarchy: day -> month -> quarter -> year (also day -> week-day/weekend)
CREATE TABLE dw.dim_date (
    date_key      INTEGER PRIMARY KEY,            -- YYYYMMDD
    full_date     DATE        NOT NULL UNIQUE,
    day_of_month  SMALLINT    NOT NULL,
    day_of_week   SMALLINT    NOT NULL,           -- ISO: 1 = Monday ... 7 = Sunday
    day_name      VARCHAR(10) NOT NULL,
    is_weekend    BOOLEAN     NOT NULL,
    month_num     SMALLINT    NOT NULL,
    month_name    VARCHAR(10) NOT NULL,
    quarter_num   SMALLINT    NOT NULL,
    year_num      SMALLINT    NOT NULL
);

-- Hierarchy: event -> performance
CREATE TABLE dw.dim_performance (
    performance_key    SERIAL PRIMARY KEY,
    performance_id     INTEGER      NOT NULL UNIQUE,   -- natural key (source)
    event_id           INTEGER      NOT NULL,
    event_title        VARCHAR(100) NOT NULL,
    event_status       VARCHAR(50)  NOT NULL,
    performance_status VARCHAR(50)  NOT NULL,
    performance_start  TIMESTAMPTZ  NOT NULL,
    time_of_day        VARCHAR(10)  NOT NULL            -- MATINEE / EVENING
);

-- Hierarchy: province -> city -> venue -> stage -> section -> row -> seat
CREATE TABLE dw.dim_seat (
    seat_key     SERIAL PRIMARY KEY,
    seat_id      INTEGER      NOT NULL UNIQUE,
    seat_row     VARCHAR(5)   NOT NULL,
    seat_number  INTEGER      NOT NULL,
    section_name VARCHAR(50)  NOT NULL,
    stage_name   VARCHAR(50)  NOT NULL,
    venue_name   VARCHAR(50)  NOT NULL,
    city         VARCHAR(100) NOT NULL,
    province     VARCHAR(50)  NOT NULL
);

-- No personal data (names, email, phone, password) on purpose.
CREATE TABLE dw.dim_patron (
    patron_key              SERIAL PRIMARY KEY,
    patron_id               INTEGER     NOT NULL UNIQUE,
    loyalty_tier            VARCHAR(50) NOT NULL,       -- 'NONE' when null in source
    membership_status       VARCHAR(10) NOT NULL,       -- NONE / ACTIVE / EXPIRED (as of load)
    needs_wheelchair_access BOOLEAN     NOT NULL        -- from patron.preferences JSONB
);

CREATE TABLE dw.dim_promo (
    promo_key     SERIAL PRIMARY KEY,
    promo_id      INTEGER UNIQUE,                       -- NULL for the "no promo" row
    code          VARCHAR(50) NOT NULL,
    discount_type VARCHAR(10) NOT NULL,                 -- NONE / PERCENT / DOLLAR / BOTH
    p_off         NUMERIC(5,2),
    d_off         NUMERIC(10,2)
);

CREATE TABLE dw.dim_payment_method (
    payment_method_key SERIAL PRIMARY KEY,
    method             VARCHAR(50) NOT NULL UNIQUE
);

-- Genre is many-to-many with event, so it hangs off performance through a bridge.
CREATE TABLE dw.dim_genre (
    genre_key  SERIAL PRIMARY KEY,
    genre_id   INTEGER UNIQUE,                          -- NULL for UNKNOWN
    genre_name VARCHAR(50) NOT NULL
);

CREATE TABLE dw.bridge_performance_genre (
    performance_key INTEGER      NOT NULL REFERENCES dw.dim_performance(performance_key),
    genre_key       INTEGER      NOT NULL REFERENCES dw.dim_genre(genre_key),
    weight          NUMERIC(9,8) NOT NULL,              -- 1 / (number of genres on the event)
    PRIMARY KEY (performance_key, genre_key)
);

-- -----------------------------------------------------------------------------
-- FACT TABLES
-- -----------------------------------------------------------------------------

-- Grain: one row per ticket sold (ticket belonging to a paid order)
CREATE TABLE dw.fact_ticket_sales (
    ticket_id            INTEGER PRIMARY KEY,           -- degenerate dimension (one row per ticket)
    order_id             INTEGER       NOT NULL,        -- degenerate dimension
    order_date_key       INTEGER       NOT NULL REFERENCES dw.dim_date(date_key),
    performance_date_key INTEGER       NOT NULL REFERENCES dw.dim_date(date_key),
    performance_key      INTEGER       NOT NULL REFERENCES dw.dim_performance(performance_key),
    seat_key             INTEGER       NOT NULL REFERENCES dw.dim_seat(seat_key),
    patron_key           INTEGER       NOT NULL REFERENCES dw.dim_patron(patron_key),
    promo_key            INTEGER       NOT NULL REFERENCES dw.dim_promo(promo_key),
    payment_method_key   INTEGER       NOT NULL REFERENCES dw.dim_payment_method(payment_method_key),
    ticket_price         NUMERIC(10,2) NOT NULL,        -- list price on the ticket
    discount_amount      NUMERIC(10,2) NOT NULL,        -- allocated promo discount
    net_price            NUMERIC(10,2) NOT NULL         -- ticket_price - discount_amount
);

-- Grain: one row per seat per performance (what exists to sell, sold or not)
CREATE TABLE dw.fact_seat_inventory (
    performance_key      INTEGER     NOT NULL REFERENCES dw.dim_performance(performance_key),
    seat_key             INTEGER     NOT NULL REFERENCES dw.dim_seat(seat_key),
    performance_date_key INTEGER     NOT NULL REFERENCES dw.dim_date(date_key),
    seat_status          VARCHAR(25) NOT NULL,          -- AVAILABLE / HELD / SOLD / UNAVAILABLE
    seat_count           SMALLINT    NOT NULL DEFAULT 1,-- always 1; sum it for capacity
    sold_flag            SMALLINT    NOT NULL,          -- 1 if SOLD, else 0
    PRIMARY KEY (performance_key, seat_key)
);

-- Postgres does not index foreign keys automatically.
CREATE INDEX idx_fts_order_date  ON dw.fact_ticket_sales (order_date_key);
CREATE INDEX idx_fts_perf_date   ON dw.fact_ticket_sales (performance_date_key);
CREATE INDEX idx_fts_performance ON dw.fact_ticket_sales (performance_key);
CREATE INDEX idx_fts_seat        ON dw.fact_ticket_sales (seat_key);
CREATE INDEX idx_fts_patron      ON dw.fact_ticket_sales (patron_key);
CREATE INDEX idx_fts_promo       ON dw.fact_ticket_sales (promo_key);
CREATE INDEX idx_fsi_seat        ON dw.fact_seat_inventory (seat_key);
CREATE INDEX idx_fsi_perf_date   ON dw.fact_seat_inventory (performance_date_key);
CREATE INDEX idx_bridge_genre    ON dw.bridge_performance_genre (genre_key);


-- -----------------------------------------------------------------------------
-- ETL LOGGING
-- -----------------------------------------------------------------------------
CREATE TABLE dw.etl_run (
    run_id         SERIAL PRIMARY KEY,
    started_at     TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    finished_at    TIMESTAMPTZ,
    status         VARCHAR(10) NOT NULL DEFAULT 'RUNNING',
    fact_checksum  TEXT                       -- md5 of every fact row, proves identical reloads
);

-- One row per load step. The CHECK forces the counts to reconcile:
--   loaded_rows = source_rows - rows_excluded + rows_added
-- so a step whose numbers do not add up makes the whole ETL fail and roll back.
CREATE TABLE dw.etl_row_count (
    run_id        INTEGER      NOT NULL REFERENCES dw.etl_run(run_id),
    step_no       SMALLINT     NOT NULL,
    target_table  VARCHAR(50)  NOT NULL,
    source_rows   INTEGER      NOT NULL,   -- rows in the source that feed this table
    rows_excluded INTEGER      NOT NULL,   -- source rows deliberately not loaded
    rows_added    INTEGER      NOT NULL,   -- rows the ETL creates (unknown / no-promo / bridge rows)
    loaded_rows   INTEGER      NOT NULL,   -- rows actually inserted
    note          TEXT,
    PRIMARY KEY (run_id, step_no),
    CONSTRAINT chk_counts_reconcile
        CHECK (loaded_rows = source_rows - rows_excluded + rows_added)
);
