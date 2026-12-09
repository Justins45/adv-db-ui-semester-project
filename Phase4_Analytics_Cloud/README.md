# Phase 4 - Data Warehouse & Analytics Project

A cloud-hosted data warehouse built on Neon PostgreSQL and visualized using Power BI Desktop.

## Tools & Environment

- **Database Engine:** PostgreSQL 18.7 (aarch64, 64-bit)
- **Cloud Hosting:** Neon DB (Free Plan) — AWS `us-east-2` (Ohio)
- **BI & Visualization:** Power BI Desktop (Windows), connected directly to Neon via SQL over TLS

---

## Warehouse Setup & Rebuild Instructions

Follow these steps in order using your preferred SQL client or the Neon SQL Editor to rebuild the data warehouse from scratch:

1. **Initialize the Schema**  
   Execute `dw_schema.sql` to drop any existing tables and rebuild the clean warehouse schema. _(Note: This step removes all previously loaded data)._
2. **Run Data Profiling**  
   Execute `dw_profiling.sql` to inspect the staging environment and identify any data quality issues prior to loading.
3. **Deploy ETL Procedures**  
   Execute `dw_etl.sql` to create the stored procedures responsible for transforming and loading data into the warehouse.

---

## Credentials & Security

- **No Hardcoded Secrets:** This repository does not contain passwords, API keys, or database connection strings.
- **Supplying Credentials:** To run the SQL scripts or refresh the Power BI reports, supply your own Neon DB connection string and user credentials locally via your SQL client or Power BI's encrypted data source settings (using SSL/TLS). Do not commit `.env` files or credential configurations to version control.

---

## Dashboards & Visualizations

### Visualization 1: Net Revenue by Month

![net revenue by month](Analytics_Dashboard/net-revenue.png)

### Visualization 2: Net Revenue by Promo Code

![Net Revenue by Promo Code](Analytics_Dashboard/net-revenue-by-promo-code.png)

### Visualization 3: Occupancy Rate by Event

![Occupancy Rate by Event](Analytics_Dashboard/occupancy-rate-by-event.png)
