/*
===============================================================================
Quality Checks: Silver Layer (post-load validation)
===============================================================================
Purpose:
    Validates the Silver layer after the load procedure has run, and proves
    the cleaning rules worked. Checks cover:
        - Duplicate and NULL identifiers
        - Unwanted spaces in text columns
        - Standardized values (gender, marital status, product line, country)
        - Valid date ranges and date order
        - Consistency of sales, quantity, and price
        - Referential integrity between tables (orphan keys)

Tables covered:
    silver.crm_customer_info, silver.crm_product_info,
    silver.crm_sales_details, silver.erp_cust_az12,
    silver.erp_loc_a101, silver.erp_px_cat_g1v2

How to read the results:
    - Checks marked "Expectation: no rows" are PASS/FAIL tests.
      ANY row returned means the check FAILED and needs investigation.
    - Checks marked "Inspect" (DISTINCT lists, row counts) are reviewed by
      eye against the expected values written next to them.
    - Checks marked "Review" may legitimately return a few rows (for example
      categories that exist in only one source). Document any such rows.
    - Checks marked "Known issue" return rows ON PURPOSE. The data is kept
      as-is (see the section below). Returned rows there are not a failure.

Known issues (intentionally NOT handled in the Silver layer):
    - silver.erp_cust_az12.bdate: some customers have birthdates before
      1920-01-01 (for example 1916 to 1919), which would make them over
      100 years old. These values are kept exactly as they come from the
      source. They are NOT corrected, removed, or set to NULL in the load
      procedure, because deciding what to do with them is a BUSINESS RULE,
      not a technical cleaning step. Options for the business to decide:
      keep them, treat them as invalid, or exclude them from age-based
      analysis. Until a rule is defined, analysis that uses age or birth
      year must account for these records.
      (Only birthdates in the FUTURE are handled: they are set to NULL.)

Usage:
    Connect to the data warehouse database, run the load, then this script:
        EXEC silver.data_load;
    Review the results of each section.

Notes:
    - Expected values (such as the customer row count of 18,484) belong to the
      current dataset. Update them if the source data changes.
    - A failed check is a signal to fix the cleaning logic in the Silver
      load procedure, never to edit the Silver data by hand.
    - Orphan checks use NOT EXISTS, not NOT IN, because NOT IN returns no rows
      at all when the subquery contains a NULL (a false PASS).
===============================================================================
*/

/* ===========================================================================
   1. silver.crm_customer_info
=========================================================================== */

-- Expectation: no rows (no duplicate ids)
SELECT cst_id, COUNT(*) AS RowsPerId
FROM silver.crm_customer_info
GROUP BY cst_id
HAVING COUNT(*) > 1;

-- Expectation: no rows (no NULL ids)
SELECT * FROM silver.crm_customer_info WHERE cst_id IS NULL;

-- Expectation: no rows (names are trimmed)
SELECT cst_firstname FROM silver.crm_customer_info WHERE cst_firstname != TRIM(cst_firstname);
SELECT cst_lastname  FROM silver.crm_customer_info WHERE cst_lastname  != TRIM(cst_lastname);

-- Expectation: no rows (only standardized values)
SELECT *
FROM silver.crm_customer_info
WHERE cst_gndr NOT IN ('Male', 'Female', 'N/A')
   OR cst_marital_status NOT IN ('Single', 'Married', 'N/A');

-- Inspect: Male, Female, N/A
SELECT DISTINCT cst_gndr FROM silver.crm_customer_info;

-- Inspect: Single, Married (and N/A if any kept row had no status)
SELECT DISTINCT cst_marital_status FROM silver.crm_customer_info;

-- Inspect: expected 18,484
SELECT COUNT(*) AS TotalCustomers FROM silver.crm_customer_info;


/* ===========================================================================
   2. silver.crm_product_info
=========================================================================== */

-- Expectation: no rows (no duplicate or NULL product ids)
SELECT prd_id, COUNT(*) AS RowsPerId
FROM silver.crm_product_info
GROUP BY prd_id
HAVING COUNT(*) > 1 OR prd_id IS NULL;

-- Review: category ids with no match in the category table
-- (a known unmatched category such as CO_PE may appear: document it)
SELECT DISTINCT p.cat_id
FROM silver.crm_product_info p
WHERE NOT EXISTS (
    SELECT 1 FROM silver.erp_px_cat_g1v2 c WHERE c.id = p.cat_id
);

-- Expectation: no rows (names are trimmed)
SELECT * FROM silver.crm_product_info WHERE prd_nm != TRIM(prd_nm);

-- Expectation: no rows (no NULL or negative cost)
SELECT * FROM silver.crm_product_info WHERE prd_cost IS NULL OR prd_cost < 0;

-- Inspect: Road, Mountain, Touring, Other sales, N/A
SELECT DISTINCT prd_line FROM silver.crm_product_info;

-- Expectation: no rows (a product never ends before it starts)
SELECT * FROM silver.crm_product_info WHERE prd_start_dt > prd_end_dt;


/* ===========================================================================
   3. silver.crm_sales_details
=========================================================================== */

-- Expectation: no rows (every sale has a valid product)
SELECT s.*
FROM silver.crm_sales_details s
WHERE NOT EXISTS (
    SELECT 1 FROM silver.crm_product_info p WHERE p.prd_key = s.sls_prd_key
);

-- Expectation: no rows (every sale has a valid customer)
SELECT s.*
FROM silver.crm_sales_details s
WHERE NOT EXISTS (
    SELECT 1 FROM silver.crm_customer_info c WHERE c.cst_id = s.sls_cust_id
);

-- Expectation: no rows (valid order dates; dates are DATE type in Silver)
SELECT *
FROM silver.crm_sales_details
WHERE  sls_order_dt > GETDATE()
       OR sls_order_dt < '1900-01-01';

-- Expectation: no rows (an order is never shipped or due before it is placed)
SELECT *
FROM silver.crm_sales_details
WHERE sls_order_dt > sls_ship_dt OR sls_order_dt > sls_due_dt;

-- Expectation: no rows (sales = quantity * price, and all values positive)
SELECT sls_sales, sls_quantity, sls_price
FROM silver.crm_sales_details
WHERE sls_sales != sls_quantity * sls_price
   OR sls_sales IS NULL OR sls_quantity IS NULL OR sls_price IS NULL
   OR sls_sales <= 0 OR sls_quantity <= 0 OR sls_price <= 0;


/* ===========================================================================
   4. silver.erp_cust_az12
=========================================================================== */

-- Expectation: no rows (future birthdates are set to NULL by the load)
SELECT bdate
FROM silver.erp_cust_az12
WHERE bdate > GETDATE();

-- Known issue: returns rows ON PURPOSE (birthdates before 1920-01-01).
-- Kept as-is. Handling them is a business rule, not done in the queries.
SELECT bdate
FROM silver.erp_cust_az12
WHERE bdate < '1920-01-01';

-- Inspect: Male, Female, N/A
SELECT DISTINCT gen FROM silver.erp_cust_az12;

-- Review: ids that do not match any CRM customer key
SELECT e.cid
FROM silver.erp_cust_az12 e
WHERE NOT EXISTS (
    SELECT 1 FROM silver.crm_customer_info c WHERE c.cst_key = e.cid
);


/* ===========================================================================
   5. silver.erp_loc_a101
=========================================================================== */

-- Expectation: no rows (every location id matches a CRM customer key)
SELECT l.cid, l.cntry
FROM silver.erp_loc_a101 l
WHERE NOT EXISTS (
    SELECT 1 FROM silver.crm_customer_info c WHERE c.cst_key = l.cid
);

-- Expectation: no rows (no unwanted spaces)
SELECT cntry FROM silver.erp_loc_a101 WHERE cntry != TRIM(cntry);

-- Inspect: standardized country names, with N/A for missing values
SELECT DISTINCT cntry FROM silver.erp_loc_a101;


/* ===========================================================================
   6. silver.erp_px_cat_g1v2
=========================================================================== */

-- Expectation: no rows (no duplicate ids)
SELECT id, COUNT(*) AS RowsPerId
FROM silver.erp_px_cat_g1v2
GROUP BY id
HAVING COUNT(*) > 1;

-- Expectation: no rows (no unwanted spaces)
SELECT cat    FROM silver.erp_px_cat_g1v2 WHERE cat    != TRIM(cat);
SELECT subcat FROM silver.erp_px_cat_g1v2 WHERE subcat != TRIM(subcat);

-- Inspect: distinct values
SELECT DISTINCT cat         FROM silver.erp_px_cat_g1v2;
SELECT DISTINCT subcat      FROM silver.erp_px_cat_g1v2;
SELECT DISTINCT maintenance FROM silver.erp_px_cat_g1v2;
