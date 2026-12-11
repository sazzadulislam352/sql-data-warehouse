# sql-data-warehouse

A SQL data warehouse with ETL scripts and a star-schema model for sales analytics.

## What this project does

This project builds a small, clean sales data warehouse from raw sales, product and customer data. It defines dimension and fact tables, loads them with repeatable ETL scripts, and answers common business questions with SQL — total sales, sales by product and region, and monthly trends.

## Structure

```text
sql-data-warehouse/
├── README.md       # Project overview, model and how to run it
├── schema.sql      # Star-schema DDL: fact_sales, dim_date, dim_product, dim_customer
└── etl_load.sql    # ETL: staging, cleaning and loading the warehouse tables
```

## Data model (star schema)

- `fact_sales` — one row per sale: `sale_id`, `date_key`, `product_key`, `customer_key`, `quantity`, `unit_price`, `sales_amount`.
- `dim_date` — `date_key`, `full_date`, `year`, `quarter`, `month`, `month_name`, `day`, `day_of_week`.
- `dim_product` — `product_key`, `product_id`, `product_name`, `category`, `brand`, `unit_price`.
- `dim_customer` — `customer_key`, `customer_id`, `customer_name`, `email`, `city`, `state`, `country`.

The fact table joins to each dimension on its surrogate key, so reports can slice sales by date, product or customer without joining raw source tables.

## How to run it

1. Create a database (PostgreSQL, SQL Server or SQLite — the DDL uses standard SQL types).
2. Run the schema:

   ```sql
   \i schema.sql
   ```

   or paste `schema.sql` into your SQL client and execute it.
3. Run the ETL:

   ```sql
   \i etl_load.sql
   ```

4. Check the load:

   ```sql
   SELECT COUNT(*) FROM fact_sales;
   SELECT category, SUM(sales_amount) AS total_sales
   FROM fact_sales f
   JOIN dim_product p ON f.product_key = p.product_key
   GROUP BY category
   ORDER BY total_sales DESC;
   ```

## Skills demonstrated

- Data warehouse design and star-schema modelling
- SQL DDL, surrogate keys and foreign-key relationships
- ETL design: staging, deduplication, cleaning and incremental-style loads
- Analytical SQL: aggregations, joins, window functions and date dimensions
- Documentation and reproducible, scripted data pipelines
