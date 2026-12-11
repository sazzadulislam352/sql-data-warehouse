-- sql-data-warehouse / schema.sql
-- Star-schema DDL for a small sales data warehouse.
-- Run this script first, then etl_load.sql.
-- Written in standard SQL; works in PostgreSQL, SQL Server and SQLite
-- (adjust the auto-increment syntax for your database if needed).

-- ------------------------------------------------------------------
-- Dimensions
-- ------------------------------------------------------------------

CREATE TABLE dim_date (
    date_key     INTEGER PRIMARY KEY,  -- YYYYMMDD, e.g. 20260105
    full_date    DATE NOT NULL,
    year         INTEGER NOT NULL,
    quarter      INTEGER NOT NULL CHECK (quarter BETWEEN 1 AND 4),
    month        INTEGER NOT NULL CHECK (month BETWEEN 1 AND 12),
    month_name   VARCHAR(20) NOT NULL,
    day          INTEGER NOT NULL CHECK (day BETWEEN 1 AND 31),
    day_of_week  VARCHAR(20) NOT NULL
);

CREATE TABLE dim_product (
    product_key  INTEGER PRIMARY KEY,
    product_id   VARCHAR(20) NOT NULL UNIQUE,
    product_name VARCHAR(100) NOT NULL,
    category     VARCHAR(50) NOT NULL,
    brand        VARCHAR(50),
    unit_price   DECIMAL(10, 2) NOT NULL CHECK (unit_price >= 0)
);

CREATE TABLE dim_customer (
    customer_key INTEGER PRIMARY KEY,
    customer_id  VARCHAR(20) NOT NULL UNIQUE,
    customer_name VARCHAR(100) NOT NULL,
    email        VARCHAR(100),
    city         VARCHAR(50),
    state        VARCHAR(50),
    country      VARCHAR(50) NOT NULL DEFAULT 'USA'
);

-- ------------------------------------------------------------------
-- Fact table
-- ------------------------------------------------------------------

CREATE TABLE fact_sales (
    sale_id      INTEGER PRIMARY KEY,
    date_key     INTEGER NOT NULL REFERENCES dim_date (date_key),
    product_key  INTEGER NOT NULL REFERENCES dim_product (product_key),
    customer_key INTEGER NOT NULL REFERENCES dim_customer (customer_key),
    quantity     INTEGER NOT NULL CHECK (quantity > 0),
    unit_price   DECIMAL(10, 2) NOT NULL CHECK (unit_price >= 0),
    sales_amount DECIMAL(12, 2) NOT NULL CHECK (sales_amount >= 0)
);

-- Indexes for the reporting queries used most often.
CREATE INDEX idx_fact_sales_date ON fact_sales (date_key);
CREATE INDEX idx_fact_sales_product ON fact_sales (product_key);
CREATE INDEX idx_fact_sales_customer ON fact_sales (customer_key);

-- Example analytical query once the warehouse is loaded:
-- SELECT p.category, SUM(f.sales_amount) AS total_sales
-- FROM fact_sales f
-- JOIN dim_product p ON f.product_key = p.product_key
-- GROUP BY p.category
-- ORDER BY total_sales DESC;
