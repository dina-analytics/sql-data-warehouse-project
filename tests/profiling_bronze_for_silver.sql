/*
===============================================================================
Data Profiling: Bronze Layer (pre-load exploration for Silver)
===============================================================================

How to read the results:
    - Unlike the Silver quality checks, returned rows here are EXPECTED.
      They are the problems that the Silver layer must fix.
    - Review the results manually. These queries are not pass/fail tests.

Usage:
    Connect to the data warehouse database, load Bronze first
    (EXEC bronze.data_load;), then run the sections you need.
    Rerun when the source files change, to see whether new problems appear.

Notes:
    - Nothing in this script modifies data. It is read-only.
    - Keep this file as the evidence for each cleaning rule. If someone asks
      "why does Silver do this?", the answer is in the queries here.
    - "Observed" notes record what the current dataset returned.
===============================================================================
*/


/* ===========================================================================
   1. bronze.crm_customer_info
=========================================================================== */

-- Duplicate or NULL ids
-- Observed: 5 duplicated customers (29433, 29449, 29466, 29473, 29483)
-- and 3 rows with a NULL id
SELECT cst_id, COUNT(*) AS RowsPerId
FROM bronze.crm_customer_info
GROUP BY cst_id
HAVING COUNT(*) > 1 OR cst_id IS NULL;

-- Duplicate or NULL keys
-- Observed: the same 5 customers, and no NULL keys
SELECT cst_key, COUNT(*) AS RowsPerKey
FROM bronze.crm_customer_info
GROUP BY cst_key
HAVING COUNT(*) > 1 OR cst_key IS NULL;

-- Does one id have several keys?
-- Observed: no rows (id and key match one-to-one)
SELECT cst_id, COUNT(DISTINCT cst_key) AS KeysPerId
FROM bronze.crm_customer_info
WHERE cst_id IS NOT NULL
GROUP BY cst_id
HAVING COUNT(DISTINCT cst_key) > 1;

-- Does one key have several ids?
-- Observed: no rows
SELECT cst_key, COUNT(DISTINCT cst_id) AS IdsPerKey
FROM bronze.crm_customer_info
WHERE cst_key IS NOT NULL
GROUP BY cst_key
HAVING COUNT(DISTINCT cst_id) > 1;

-- Customers that appear more than once
SELECT cst_id, COUNT(*) AS RowsPerCustomer
FROM bronze.crm_customer_info
WHERE cst_id IS NOT NULL
GROUP BY cst_id
HAVING COUNT(*) > 1
ORDER BY RowsPerCustomer DESC;

-- Inspect: number of distinct customers (Observed: 18,484)
SELECT COUNT(DISTINCT cst_id) AS DistinctCustomers
FROM bronze.crm_customer_info
WHERE cst_id IS NOT NULL;

-- Unwanted spaces in names
SELECT cst_firstname FROM bronze.crm_customer_info WHERE cst_firstname != TRIM(cst_firstname);
SELECT cst_lastname  FROM bronze.crm_customer_info WHERE cst_lastname  != TRIM(cst_lastname);

-- Inspect: coded values that need standardizing
SELECT DISTINCT cst_gndr           FROM bronze.crm_customer_info;
SELECT DISTINCT cst_marital_status FROM bronze.crm_customer_info;

-- NULL marital status: how many, and how many sit in NULL-id rows?
-- Observed: 6 rows, 3 of them in NULL-id rows
SELECT
    COUNT(*) AS NullStatusRows,
    COALESCE(SUM(CASE WHEN cst_id IS NULL THEN 1 ELSE 0 END), 0) AS InNullIdRows
FROM bronze.crm_customer_info
WHERE cst_marital_status IS NULL;


/* ===========================================================================
   2. bronze.crm_product_info
=========================================================================== */

-- Duplicate or NULL product ids
SELECT prd_id, COUNT(*) AS RowsPerId
FROM bronze.crm_product_info
GROUP BY prd_id
HAVING COUNT(*) > 1 OR prd_id IS NULL;

-- Category ids derived from prd_key that have no match in the ERP categories
SELECT DISTINCT REPLACE(SUBSTRING(p.prd_key, 1, 5), '-', '_') AS cat_id
FROM bronze.crm_product_info p
WHERE NOT EXISTS (
    SELECT 1
    FROM bronze.erp_px_cat_g1v2 c
    WHERE c.id = REPLACE(SUBSTRING(p.prd_key, 1, 5), '-', '_')
);

-- Inspect: look up one unmatched category by hand
SELECT * FROM bronze.erp_px_cat_g1v2 WHERE id = 'CO_PE';

-- Unwanted spaces in product names
SELECT * FROM bronze.crm_product_info WHERE prd_nm != TRIM(prd_nm);

-- NULL or non-positive costs
SELECT * FROM bronze.crm_product_info WHERE prd_cost IS NULL OR prd_cost <= 0;

-- Inspect: coded values in the product line
SELECT DISTINCT prd_line FROM bronze.crm_product_info;

-- Products whose start date is after their end date
SELECT * FROM bronze.crm_product_info WHERE prd_start_dt > prd_end_dt;


/* ===========================================================================
   3. bronze.crm_sales_details
   Note: product keys are compared after removing the category prefix
         (first 6 characters), the same way the Silver load does it.
=========================================================================== */

-- Sales rows whose product does not exist
SELECT s.*
FROM bronze.crm_sales_details s
WHERE NOT EXISTS (
    SELECT 1
    FROM bronze.crm_product_info p
    WHERE SUBSTRING(p.prd_key, 7, LEN(p.prd_key)) = s.sls_prd_key
);

-- Sales rows whose customer does not exist
SELECT s.*
FROM bronze.crm_sales_details s
WHERE NOT EXISTS (
    SELECT 1
    FROM bronze.crm_customer_info c
    WHERE c.cst_id = s.sls_cust_id
);

-- Invalid order, ship, or due dates (stored as integers, format yyyymmdd)
SELECT *
FROM bronze.crm_sales_details
WHERE sls_order_dt <= 0 OR LEN(sls_order_dt) != 8
   OR sls_order_dt > 20500101 OR sls_order_dt < 19000101
   OR sls_ship_dt  <= 0 OR LEN(sls_ship_dt)  != 8
   OR sls_due_dt   <= 0 OR LEN(sls_due_dt)   != 8;

-- Inconsistent or invalid sales, quantity, and price
SELECT *
FROM bronze.crm_sales_details
WHERE sls_sales != sls_quantity * sls_price
   OR sls_sales IS NULL OR sls_quantity IS NULL OR sls_price IS NULL
   OR sls_sales <= 0 OR sls_quantity <= 0 OR sls_price <= 0;


/* ===========================================================================
   4. bronze.erp_cust_az12
=========================================================================== */

-- Birthdates that are too old or in the future
-- Observed: birthdates between 1916 and 1919 exist. Decision: kept as-is
-- in Silver, pending a business rule. Future dates are set to NULL.SELECT bdate
FROM bronze.erp_cust_az12
WHERE bdate < '1920-01-01' OR bdate > GETDATE();

-- Inspect: coded values in gender
SELECT DISTINCT gen FROM bronze.erp_cust_az12;

-- Inspect: ids with a 'NAS' prefix that must be removed to match the CRM keys
SELECT cid FROM bronze.erp_cust_az12 WHERE cid LIKE 'NAS%';


/* ===========================================================================
   5. bronze.erp_loc_a101
=========================================================================== */

-- Ids that do not match any CRM customer key (expected: dashes in the id)
SELECT l.cid, l.cntry
FROM bronze.erp_loc_a101 l
WHERE NOT EXISTS (
    SELECT 1
    FROM bronze.crm_customer_info c
    WHERE c.cst_key = l.cid
);

-- Unwanted spaces in country
SELECT cntry FROM bronze.erp_loc_a101 WHERE cntry != TRIM(cntry);

-- Inspect: country codes and names that need standardizing
SELECT DISTINCT cntry FROM bronze.erp_loc_a101;


/* ===========================================================================
   6. bronze.erp_px_cat_g1v2
=========================================================================== */

-- Duplicate ids
SELECT id, COUNT(*) AS RowsPerId
FROM bronze.erp_px_cat_g1v2
GROUP BY id
HAVING COUNT(*) > 1;

-- Unwanted spaces
SELECT cat    FROM bronze.erp_px_cat_g1v2 WHERE cat    != TRIM(cat);
SELECT subcat FROM bronze.erp_px_cat_g1v2 WHERE subcat != TRIM(subcat);

-- Inspect: distinct values
SELECT DISTINCT cat         FROM bronze.erp_px_cat_g1v2;
SELECT DISTINCT subcat      FROM bronze.erp_px_cat_g1v2;
SELECT DISTINCT maintenance FROM bronze.erp_px_cat_g1v2;
