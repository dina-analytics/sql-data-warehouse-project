/*
===============================================================================
Quality Checks: Gold Layer (validation of the star schema)
===============================================================================
Validates the Gold views after they are created, and proves that the
joins and integration rules did not damage the data. Checks cover:
        - Uniqueness of surrogate keys and business keys (no join fan-out)
        - Row count reconciliation between Silver and Gold
        - Referential integrity between the fact and the dimensions
        - Data integration (gender from CRM and ERP, country)
        - Validity of sales measures and dates in the fact view

Objects covered:
    gold.dim_customers, gold.dim_products, gold.fact_sales

How to read the results:
    - "Expectation: no rows"      -> PASS/FAIL test. Any row means FAIL.
    - "Expectation: counts equal" -> the two numbers must be identical.
    - "Inspect"                   -> review the result by eye.
    - "Review"                    -> may return rows legitimately. Document them.

Usage:
    Run after creating or changing the Gold views, and after every reload:
        EXEC silver.data_load;   (then run this script)

Notes:
    - Gold is made of views. Fix problems in the view definitions
      (ddl_gold.sql) or in the Silver load, never in the data by hand.
===============================================================================
*/


/* ===========================================================================
   1. gold.dim_customers
=========================================================================== */

-- Expectation: no rows (surrogate key is unique)
SELECT customer_key, COUNT(*) AS RowCount
FROM gold.dim_customers
GROUP BY customer_key
HAVING COUNT(*) > 1;

-- Expectation: no rows (one row per customer: the ERP joins did not duplicate)
SELECT customer_id, COUNT(*) AS RowCount
FROM gold.dim_customers
GROUP BY customer_id
HAVING COUNT(*) > 1;

-- Expectation: no rows (root cause: no repeated ids in the ERP source tables)
SELECT cid, COUNT(*) AS RowCount FROM silver.erp_cust_az12 GROUP BY cid HAVING COUNT(*) > 1;
SELECT cid, COUNT(*) AS RowCount FROM silver.erp_loc_a101  GROUP BY cid HAVING COUNT(*) > 1;

-- Expectation: counts equal (18,484)
SELECT
    (SELECT COUNT(*) FROM silver.crm_customer_info) AS silver_customers,
    (SELECT COUNT(*) FROM gold.dim_customers)       AS gold_customers;

-- Inspect: gender values from CRM and ERP side by side
SELECT DISTINCT
    ci.cst_gndr AS crm_gender,
    cs.gen      AS erp_gender
FROM silver.crm_customer_info AS ci
LEFT JOIN silver.erp_cust_az12 AS cs
    ON ci.cst_key = cs.cid;

-- Inspect: gender after integration (Male, Female, N/A)
SELECT DISTINCT
    CASE
        WHEN ci.cst_gndr != 'N/A' THEN ci.cst_gndr
        ELSE COALESCE(cs.gen, 'N/A')
    END AS gender
FROM silver.crm_customer_info AS ci
LEFT JOIN silver.erp_cust_az12 AS cs
    ON ci.cst_key = cs.cid;

-- Review: customers where CRM and ERP both know the gender but DISAGREE
-- (the Gold rule keeps the CRM value, since CRM is the master source)
SELECT ci.cst_key, ci.cst_gndr AS crm_gender, cs.gen AS erp_gender
FROM silver.crm_customer_info AS ci
JOIN silver.erp_cust_az12 AS cs
    ON ci.cst_key = cs.cid
WHERE ci.cst_gndr != 'N/A'
  AND cs.gen      != 'N/A'
  AND ci.cst_gndr != cs.gen;

-- Inspect: customers per country (how many are N/A?)
SELECT country, COUNT(*) AS customers
FROM gold.dim_customers
GROUP BY country
ORDER BY customers DESC;


/* ===========================================================================
   2. gold.dim_products
=========================================================================== */

-- Expectation: no rows (surrogate key is unique)
SELECT product_key, COUNT(*) AS RowCount
FROM gold.dim_products
GROUP BY product_key
HAVING COUNT(*) > 1;

-- Expectation: no rows (one current row per product id)
SELECT product_id, COUNT(*) AS RowCount
FROM gold.dim_products
GROUP BY product_id
HAVING COUNT(*) > 1;

-- Expectation: no rows (product_number is the join column of the fact view,
-- so it must be unique too)
SELECT product_number, COUNT(*) AS RowCount
FROM gold.dim_products
GROUP BY product_number
HAVING COUNT(*) > 1;

-- Expectation: counts equal (current product versions only)
SELECT
    (SELECT COUNT(*) FROM silver.crm_product_info WHERE prd_end_dt IS NULL) AS silver_current_products,
    (SELECT COUNT(*) FROM gold.dim_products)                                AS gold_products;

-- Review: products with no matching category (category fields are NULL)
SELECT product_id, product_number, category_id
FROM gold.dim_products
WHERE category IS NULL;

-- Review: products with a cost of 0 (can mean "free" or "unknown")
SELECT product_id, product_number, cost
FROM gold.dim_products
WHERE cost = 0;


/* ===========================================================================
   3. gold.fact_sales
=========================================================================== */

-- Expectation: counts equal (the joins must not add or remove sales rows)
SELECT
    (SELECT COUNT(*) FROM silver.crm_sales_details) AS silver_sales,
    (SELECT COUNT(*) FROM gold.fact_sales)          AS gold_sales;

-- Expectation: no rows (foreign key integrity: every sale has a customer and a product)
-- Foreign Key Integrity (Dimensions)
SELECT *
FROM gold.fact_sales f
LEFT JOIN gold.dim_customers c
    ON c.customer_key = f.customer_key
LEFT JOIN gold.dim_products p
    ON p.product_key = f.product_key
WHERE c.customer_key IS NULL OR p.product_key IS NULL;

-- Expectation: no rows (an order is never shipped or due before it is placed)
SELECT *
FROM gold.fact_sales
WHERE order_date > shipping_date
   OR order_date > due_date;

-- Expectation: no rows (sales = quantity * price, and all values positive)
SELECT *
FROM gold.fact_sales
WHERE sales_amount != quantity * price
   OR sales_amount IS NULL OR quantity IS NULL OR price IS NULL
   OR sales_amount <= 0   OR quantity <= 0     OR price <= 0;

-- Expectation: no rows (every row has an order number)
SELECT * FROM gold.fact_sales WHERE order_number IS NULL;

-- Inspect: customers and products with no sales (normal, but good to know)
SELECT COUNT(*) AS customers_without_sales
FROM gold.dim_customers AS c
WHERE NOT EXISTS (SELECT 1 FROM gold.fact_sales AS f WHERE f.customer_key = c.customer_key);

SELECT COUNT(*) AS products_without_sales
FROM gold.dim_products AS p
WHERE NOT EXISTS (SELECT 1 FROM gold.fact_sales AS f WHERE f.product_key = p.product_key);
