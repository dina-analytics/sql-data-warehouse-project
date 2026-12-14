/*
===============================================================================
DDL Script: Create Gold Views
===============================================================================

Creates the Gold layer as three VIEWS that form a star schema:
        - gold.dim_customers   (dimension)
        - gold.dim_products    (dimension)
        - gold.fact_sales      (fact)
The views integrate and reshape the cleaned Silver data into
analytics-ready objects with business-friendly names. there is no load step for this layer.

Lineage (Silver sources):
    gold.dim_customers  <-  silver.crm_customer_info   (master customer data)
                            silver.erp_cust_az12       (birthdate, backup gender)
                            silver.erp_loc_a101        (country)
    gold.dim_products   <-  silver.crm_product_info    (product data)
                            silver.erp_px_cat_g1v2     (category details)
    gold.fact_sales     <-  silver.crm_sales_details   (sales transactions)
                            gold.dim_customers, gold.dim_products (keys)

Prerequisites:
    - The Silver layer is built and loaded (EXEC silver.data_load;).
    - The gold schema exists.

WARNING:
    - Each view is DROPPED and recreated. Permissions granted on a view,
      and reports that depend on it, are lost or broken until the views
      are recreated and permissions are granted again.
    - Surrogate keys (customer_key, product_key) are generated with
      ROW_NUMBER() each time the view is queried. They are NOT permanent:
      if the Silver data changes (new or removed customers or products),
      the same customer or product can receive a different key. Never store
      these keys in other tables or exports as lasting identifiers. Use
      customer_id / customer_number and product_id / product_number for
      that.
    - Create order matters: the dimension views must exist before
      gold.fact_sales, because the fact view reads from them.

Usage:
    Run the whole script once during setup, or when a view definition
    changes. Then run the Gold checks in tests/ and query the views.

Notes:
    - gold.fact_sales uses LEFT JOINs. A sale with no matching customer or
      product keeps its row with a NULL key. Validate this after creation.
    - gold.dim_products keeps only the CURRENT version of each product
      (end date is NULL). Historical versions are not exposed.
    - Views recompute their results (including the key generation) on every
      query. For very large data, consider materializing them as tables.
===============================================================================
*/

USE DataWarehouse;   -- must match the name of your database
GO


/* ===========================================================================
    gold.dim_customers
=========================================================================== */

IF OBJECT_ID('gold.dim_customers', 'V') IS NOT NULL
    DROP VIEW gold.dim_customers;
GO

CREATE VIEW gold.dim_customers AS
SELECT
    -- Surrogate key: sequential number used to link the fact table
    ROW_NUMBER() OVER (ORDER BY ci.cst_id) AS customer_key,

    ci.cst_id           AS customer_id,
    ci.cst_key          AS customer_number,
    ci.cst_firstname    AS first_name,
    ci.cst_lastname     AS last_name,
    cl.cntry            AS country,              -- from ERP location
    ci.cst_marital_status AS marital_status,

    -- Gender: CRM is the master. Use the ERP value only when CRM has none.
    CASE
        WHEN ci.cst_gndr != 'N/A' THEN ci.cst_gndr
        ELSE COALESCE(cs.gen, 'N/A')
    END                 AS gender,

    cs.bdate            AS birthdate,            -- from ERP (kept as-is, see data catalog)
    ci.cst_create_date  AS create_date
FROM silver.crm_customer_info AS ci
LEFT JOIN silver.erp_cust_az12 AS cs      -- LEFT JOIN: keep customers missing in ERP
    ON ci.cst_key = cs.cid
LEFT JOIN silver.erp_loc_a101 AS cl
    ON ci.cst_key = cl.cid;
GO


/* ===========================================================================
    gold.dim_products
=========================================================================== */

IF OBJECT_ID('gold.dim_products', 'V') IS NOT NULL
    DROP VIEW gold.dim_products;
GO

CREATE VIEW gold.dim_products AS
SELECT
    -- Surrogate key: sequential number used to link the fact table
    ROW_NUMBER() OVER (ORDER BY pn.prd_id, pn.prd_start_dt) AS product_key,

    pn.prd_id           AS product_id,
    pn.prd_key          AS product_number,
    pn.prd_nm           AS product_name,
    pn.cat_id           AS category_id,
    ct.cat              AS category,             -- NULL if the category has no match
    ct.subcat           AS subcategory,          -- NULL if the category has no match
    ct.maintenance      AS maintenance,          -- NULL if the category has no match
    pn.prd_cost         AS cost,
    pn.prd_line         AS product_line,
    pn.prd_start_dt     AS start_date
FROM silver.crm_product_info AS pn
LEFT JOIN silver.erp_px_cat_g1v2 AS ct    -- LEFT JOIN: keep products without a category
    ON pn.cat_id = ct.id
WHERE pn.prd_end_dt IS NULL;                 -- current version of each product only
GO


/* ===========================================================================
   gold.fact_sales
=========================================================================== */

IF OBJECT_ID('gold.fact_sales', 'V') IS NOT NULL
    DROP VIEW gold.fact_sales;
GO

CREATE VIEW gold.fact_sales AS
SELECT
    sd.sls_ord_num      AS order_number,

    -- Foreign keys to the dimensions
    dp.product_key      AS product_key,
    dc.customer_key     AS customer_key,

    sd.sls_order_dt     AS order_date,
    sd.sls_ship_dt      AS shipping_date,
    sd.sls_due_dt       AS due_date,

    -- Measures
    sd.sls_sales        AS sales_amount,
    sd.sls_quantity     AS quantity,
    sd.sls_price        AS price
FROM silver.crm_sales_details AS sd
LEFT JOIN gold.dim_customers AS dc        -- LEFT JOIN: never lose a sale row
    ON sd.sls_cust_id = dc.customer_id
LEFT JOIN gold.dim_products AS dp
    ON sd.sls_prd_key = dp.product_number;
GO
