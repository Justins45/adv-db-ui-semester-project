# ETL transformation log

Warehouse: schema `dw` in Neon (Postgres). Source: the operational theater database (phases 1-3).
Process: SQL, full refresh, one stored procedure: `CALL dw.run_etl();` (file `dw_etl.sql`).

How to read "How it was checked": **A#** is a numbered check in Section A of `theater_dw_checks.sql`, **P#** is a numbered row of `dw_profiling.sql`, and **Log** means the row counts in `dw.etl_row_count`.

## Part 1: Transformations

| # | What was wrong (source problem) | What the ETL does | How it was checked |
|---|---|---|---|
| 1 | Normalized source: a seat's venue is four joins away (seat, section, stage, venue). BI tools need one flat table. | `dim_seat` flattens seat, section, stage and venue (with city and province) into one row per seat. | Log step 3 (seat rows in = rows out); A2; hierarchy query B4 returns no rows. |
| 2 | A ticket row exists as soon as a seat is put in a cart, so tickets include unpaid carts. | Only tickets whose order has a payment row load into `fact_ticket_sales`. The excluded count is split by reason in the log note (no cart, cart without order, order without payment). | Log step 9 (source tickets minus excluded plus 0 equals loaded; the `CHECK` constraint enforces this); A8, A9, A21; P1, P7, P8. |
| 3 | The promo code is stored on the order, not on each ticket, so there is no per-ticket discount. | The discount is allocated to tickets: `p_off` (fraction) is applied to the price, and `d_off` (dollars) is prorated by each ticket's share of the order total. It is capped at the ticket price. | A10, A11, A12; A13 (warehouse net per order equals `payment.amount`). |
| 4 | Orders without a promo have `promo_code_id` NULL, which leaves a NULL foreign key in the fact. | `dim_promo` gets a "NO PROMO" row with key 0, and the fact uses key 0 instead of NULL. | A15; Log step 5 (rows_added = 1). |
| 5 | Event and genre are many-to-many, so joining genre to sales would repeat tickets and overstate revenue. | `bridge_performance_genre` links each performance to its genres with `weight = 1 / number of genres`. Reports multiply revenue by the weight. | A16, A18; P16; Log step 8. |
| 6 | Some events have no genre, so they would vanish from genre reports. | Such performances get one bridge row to an "UNKNOWN" genre (key 0) with weight 1. | A17; P15; Log step 7 (rows_added = 1). |
| 7 | Timestamps are stored in UTC (`timestamptz`), so an evening order can fall on the next calendar day. | Order and performance dates are converted to local time (`America/Edmonton`) before the date key is built. `time_of_day` (MATINEE before 17:00, otherwise EVENING) uses the same conversion. | Late-order query in Part 3; A19 (no gaps in `dim_date`). |
| 8 | Patron preferences are nested JSONB, which BI tools cannot read directly. | `needs_wheelchair_access` is extracted from `preferences #>> '{accessibility,wheelchair_accessible}'`; missing values become false. | Extra check E1 in Part 3; P20. |
| 9 | Loyalty tier and membership expiry are NULL for many patrons. | `loyalty_tier` NULL becomes `'NONE'`. `membership_status` is derived as NONE / ACTIVE / EXPIRED as of load time. | Extra check E2; P18, P19. |
| 10 | The patron data comes from `person`, which holds names, emails, phones and password hashes. Tableau Public is public. | None of those columns are copied. `dim_patron` is keyed by `patron_id` only. | Extra check E3 (no such columns in `dw`). |
| 11 | The source has no table that records unsold seats, so "how full was the show?" cannot be answered from sales alone. | `fact_seat_inventory` copies every `performance_seat` row with a `sold_flag`. | A7, A20; Log step 10. |
| 12 | Surrogate keys (`SERIAL`) could be assigned in a different order on a reload. | Tables are emptied with `TRUNCATE ... RESTART IDENTITY` and every dimension insert uses `ORDER BY` the source id. | Log comparison (Part 2); identical `fact_checksum` on each run. |

Add any extra problems from `dw_profiling.sql` that show a non-zero count in your data as new rows in this table (for example, "N orders had no payment" or "N patrons had empty preferences"), using the same three columns.

## Part 2: Row counts and re-run proof

Run the ETL twice, then use the query below and paste its output into the report.

```sql
CALL dw.run_etl();
CALL dw.run_etl();

-- Source -> warehouse counts for the latest run
SELECT step_no, target_table, source_rows, rows_excluded, rows_added, loaded_rows, note
FROM dw.etl_row_count
WHERE run_id = (SELECT MAX(run_id) FROM dw.etl_run WHERE status = 'SUCCESS')
ORDER BY step_no;
```

The "same counts when run twice" query and the checksum query are at the bottom of `dw_etl.sql`. The row counts must show `SAME` for every step, and both runs must have the same `fact_checksum`.

## Part 3: Extra check queries

```sql
-- E1. Wheelchair flag: source and warehouse counts should match
SELECT (SELECT COUNT(*) FROM patron
        WHERE preferences @> '{"accessibility":{"wheelchair_accessible":true}}') AS source,
       (SELECT COUNT(*) FROM dw.dim_patron WHERE needs_wheelchair_access)        AS warehouse;

-- E2. NULL loyalty tiers became 'NONE': counts should match
SELECT (SELECT COUNT(*) FROM patron WHERE loyalty_tier IS NULL)       AS source_null,
       (SELECT COUNT(*) FROM dw.dim_patron WHERE loyalty_tier = 'NONE') AS warehouse_none;

-- E3. No personal data in the warehouse: expect 0 rows
SELECT table_name, column_name
FROM information_schema.columns
WHERE table_schema = 'dw'
  AND column_name ~* '(first_name|last_name|email|phone|password)';

-- E4. Orders where the local date differs from the UTC date (shows why transformation 7 matters)
SELECT o.id AS order_id, o.date_time AS stored_utc,
       dd.full_date AS warehouse_date, (o.date_time AT TIME ZONE 'UTC')::date AS utc_date
FROM dw.fact_ticket_sales f
JOIN "ORDER" o      ON o.id = f.order_id
JOIN dw.dim_date dd ON dd.date_key = f.order_date_key
WHERE dd.full_date <> (o.date_time AT TIME ZONE 'UTC')::date
GROUP BY 1, 2, 3, 4;
```
