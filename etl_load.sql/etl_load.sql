-- sql-data-warehouse / etl_load.sql
-- ETL: extract (from staging), transform (clean and conform),
-- load (into the star-schema warehouse defined in schema.sql).
-- Run schema.sql first, then this script. Re-running it is safe:
-- loads use INSERT ... SELECT with NOT EXISTS guards, so rows
-- are not duplicated.

-- ------------------------------------------------------------------
-- 1. EXTRACT: staging tables mirror the raw source files
-- ------------------------------------------------------------------

CREATE TABLE IF NOT EXISTS stg_sales (
    sale_id       INTEGER,
    sale_date     DATE,
    product_id    VARCHAR(20),
    product_name  VARCHAR(100),
    category      VARCHAR(50),
    brand         VARCHAR(50),
    unit_price    DECIMAL(10, 2),
    quantity      INTEGER,
    customer_id   VARCHAR(20),
    customer_name VARCHAR(100),
    email         VARCHAR(100),
    city          VARCHAR(50),
    state         VARCHAR(50),
    country       VARCHAR(50)
);

-- Example extract: load raw rows into staging (from a CSV export,
-- an API dump, or a source-system extract).
INSERT INTO stg_sales VALUES
    (1, '2026-01-05', 'P100', 'Wireless Mouse',  'Accessories', 'LogiTech',  29.99, 2, 'C001', 'Ava Chen',   'ava@example.com',   'Baltimore', 'MD', 'USA'),
    (2, '2026-01-05', 'P200', 'Laptop Stand',   'Accessories', 'ErgoDesk',  49.99, 1, 'C002', 'Liam Patel', 'liam@example.com',  'Washington', 'DC', 'USA'),
    (3, '2026-01-06', 'P300', 'Mechanical Keyboard', 'Electronics', 'KeyPro', 89.99, 1, 'C001', 'Ava Chen', 'ava@example.com', 'Baltimore', 'MD', 'USA');

-- ------------------------------------------------------------------
-- 2. TRANSFORM: clean and conform the staged rows
-- ------------------------------------------------------------------

-- Trim text, normalise case and drop rows missing a key field.
DELETE FROM stg_sales
WHERE sale_id IS NULL
   OR product_id IS NULL
   OR customer_id IS NULL
   OR sale_date IS NULL;

UPDATE stg_sales
SET product_name  = TRIM(product_name),
    customer_name = TRIM(customer_name),
    email         = LOWER(TRIM(email)),
    country       = COALESCE(NULLIF(TRIM(country), ''), 'USA');

-- ------------------------------------------------------------------
-- 3. LOAD: dimensions first, then the fact table
-- ------------------------------------------------------------------

-- dim_date: one row per distinct sale date (date_key = YYYYMMDD).
INSERT INTO dim_date (date_key, full_date, year, quarter, month, month_name, day, day_of_week)
SELECT DISTINCT
    CAST(strftime('%Y%m%d', sale_date) AS INTEGER),
    sale_date,
    CAST(strftime('%Y', sale_date) AS INTEGER),
    (CAST(strftime('%m', sale_date) AS INTEGER) - 1) / 3 + 1,
    CAST(strftime('%m', sale_date) AS INTEGER),
    CASE CAST(strftime('%m', sale_date) AS INTEGER)
        WHEN 1 THEN 'January' WHEN 2 THEN 'February' WHEN 3 THEN 'March'
        WHEN 4 THEN 'April' WHEN 5 THEN 'May' WHEN 6 THEN 'June'
        WHEN 7 THEN 'July' WHEN 8 THEN 'August' WHEN 9 THEN 'September'
        WHEN 10 THEN 'October' WHEN 11 THEN 'November' ELSE 'December' END,
    CAST(strftime('%d', sale_date) AS INTEGER),
    CASE CAST(strftime('%w', sale_date) AS INTEGER)
        WHEN 0 THEN 'Sunday' WHEN 1 THEN 'Monday' WHEN 2 THEN 'Tuesday'
        WHEN 3 THEN 'Wednesday' WHEN 4 THEN 'Thursday'
        WHEN 5 THEN 'Friday' ELSE 'Saturday' END
FROM stg_sales s
WHERE NOT EXISTS (
    SELECT 1 FROM dim_date d
    WHERE d.date_key = CAST(strftime('%Y%m%d', s.sale_date) AS INTEGER)
);

-- dim_product: one row per product.
INSERT INTO dim_product (product_key, product_id, product_name, category, brand, unit_price)
SELECT
    ROW_NUMBER() OVER (ORDER BY product_id) + (SELECT COALESCE(MAX(product_key), 0) FROM dim_product),
    product_id, MAX(product_name), MAX(category), MAX(brand), MAX(unit_price)
FROM stg_sales s
WHERE NOT EXISTS (SELECT 1 FROM dim_product p WHERE p.product_id = s.product_id)
GROUP BY product_id;

-- dim_customer: one row per customer.
INSERT INTO dim_customer (customer_key, customer_id, customer_name, email, city, state, country)
SELECT
    ROW_NUMBER() OVER (ORDER BY customer_id) + (SELECT COALESCE(MAX(customer_key), 0) FROM dim_customer),
    customer_id, MAX(customer_name), MAX(email), MAX(city), MAX(state), MAX(country)
FROM stg_sales s
WHERE NOT EXISTS (SELECT 1 FROM dim_customer c WHERE c.customer_id = s.customer_id)
GROUP BY customer_id;

-- fact_sales: one row per sale, with surrogate keys and the amount.
INSERT INTO fact_sales (sale_id, date_key, product_key, customer_key, quantity, unit_price, sales_amount)
SELECT
    s.sale_id,
    CAST(strftime('%Y%m%d', s.sale_date) AS INTEGER),
    p.product_key,
    c.customer_key,
    s.quantity,
    s.unit_price,
    s.quantity * s.unit_price
FROM stg_sales s
JOIN dim_product p  ON p.product_id  = s.product_id
JOIN dim_customer c ON c.customer_id = s.customer_id
WHERE NOT EXISTS (SELECT 1 FROM fact_sales f WHERE f.sale_id = s.sale_id);

-- ------------------------------------------------------------------
-- 4. VALIDATE the load
-- ------------------------------------------------------------------

SELECT 'fact_sales rows' AS check_name, COUNT(*) AS row_count FROM fact_sales
UNION ALL
SELECT 'total sales', SUM(sales_amount) FROM fact_sales;
