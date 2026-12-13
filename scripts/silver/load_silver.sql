/*
===============================================================================
Stored Procedure: Load Silver Layer (Bronze -> Silver)
===============================================================================

Purpose:
    Cleans and standardizes the raw data of the Bronze layer and loads it into
    the Silver layer tables. For each table it:
        1. Truncates the Silver table (full refresh, so reruns never duplicate).
        2. Inserts the transformed data from the matching Bronze table.
        3. Prints the load duration. At the end it prints the total duration.

Transformations applied:
    silver.crm_customer_info
        - Removes rows with a NULL cst_id.
        - Keeps only the newest record per customer (latest cst_create_date).
        - Trims first and last names.
        - Marital status: S -> Single, M -> Married; anything else -> 'N/A'.
        - Gender: F -> Female, M -> Male; anything else -> 'N/A'.

    silver.crm_product_info
        - Splits prd_key into cat_id (first 5 characters, '-' replaced with
          '_') and prd_key (from the 7th character onward).
        - Replaces a missing cost with 0.
        - Product line: R -> Road, S -> Other sales, M -> Mountain,
          T -> Touring; anything else -> 'N/A'.
        - Converts dates to DATE and recalculates prd_end_dt as the day
          before the next start date of the same product. The latest version
          of each product keeps a NULL end date (still valid).

    silver.crm_sales_details
        - Converts integer dates (yyyymmdd) to DATE; invalid values -> NULL.
        - Recalculates sls_sales (quantity * absolute price) when it is
          missing, not positive, or inconsistent with price * quantity.
        - Recalculates sls_price (sales / quantity) when it is missing or
          not positive.

      silver.erp_cust_az12
        - Removes the 'NAS' prefix from cid so it matches the CRM keys.
        - Birthdates in the future -> NULL.
        - Birthdates before 1920-01-01 are NOT handled. They are kept as-is,
          because treating them is a business rule (see the known issues
          in tests/quality_checks_silver.sql).
        - Gender standardized to Female / Male / 'N/A'.

    silver.erp_loc_a101
        - Removes '-' from cid so it matches the CRM keys.
        - Country codes standardized (US/USA -> United States,
          DE -> Germany); blank or NULL -> 'N/A'; other values trimmed.

    silver.erp_px_cat_g1v2
        - Loaded as-is. The source data is already clean.


Error handling:
    Any error is caught and printed (failed table, message, number, line,
    state), then re-thrown with THROW so the caller knows the load FAILED.

Prerequisites:
    - Silver tables exist (run ddl_silver.sql first).
    - The Bronze layer is loaded (EXEC bronze.data_load;). Silver reads
      from Bronze, so an empty Bronze layer gives an empty Silver layer.

WARNING:
    - Every Silver table is TRUNCATED at the start of its load. A failure
      midway leaves the earlier tables refreshed, the failed table empty,
      and the later tables untouched.
    - Rows removed during cleaning (NULL ids, older duplicates) are not
      stored anywhere. They stay only in Bronze.

Notes:
    - Cleaning rules (such as "keep the newest customer record" and
      "missing cost = 0") are business decisions. Document any change to
      them in the data catalog.
    - Run the checks in tests/ after each load. They should return zero rows.

Usage:
    EXEC silver.data_load;
===============================================================================
*/

CREATE OR ALTER PROCEDURE silver.data_load AS
BEGIN
	BEGIN TRY 
		DECLARE
			@table_name VARCHAR(120), 
			@start_time DATETIME, @end_time DATETIME, 
			@batch_start DATETIME = GETDATE(), 
			@batch_end DATETIME;

		-- =================================================================
		-- SILVER LAYER DATA LOADING AND APPLYING NCESSARY TRANSFORMATIONS
		-- =================================================================

		-- --------------------------------------
		-- silver.crm_customer_info data loading
		-- --------------------------------------

		
		PRINT '==============================================';
		PRINT 'Loading Silver Layer';
		PRINT '==============================================';


		PRINT '----------------------------------------------';
		PRINT 'loading CRM data ';
		PRINT '----------------------------------------------';

		SET @start_time = GETDATE();

		SET @table_name ='silver.crm_customer_info';

		PRINT ' >> Truncating data from Table: ' + @table_name;
		TRUNCATE TABLE silver.crm_customer_info;

		PRINT ' >> Loading Data To ' + @table_name;

		WITH deduplicated AS (
		SELECT
			cst_id,
			cst_key,
			cst_firstname,
			cst_lastname,
			cst_gndr,
			cst_marital_status,
			cst_create_date,
			ROW_NUMBER() OVER
					(PARTITION BY cst_id 
					ORDER BY cst_create_date DESC, cst_key) rn
		FROM bronze.crm_customer_info
		WHERE cst_id IS NOT NULL
				)

		INSERT INTO silver.crm_customer_info (
			cst_id, cst_key, cst_firstname, cst_lastname,
			cst_marital_status, cst_gndr, cst_create_date
			)

		SELECT 
			cst_id,
			cst_key,
			TRIM(cst_firstname)cst_firstname,
			TRIM(cst_lastname)cst_lastname,
			CASE UPPER(TRIM(cst_marital_status))
				WHEN 'S' THEN 'Single'
				WHEN 'M' THEN 'Married'
				ELSE 'N/A'
			END cst_marital_status,
			CASE UPPER(TRIM(cst_gndr))
				WHEN 'F' THEN 'Female'
				WHEN 'M' THEN 'Male'
				ELSE 'N/A'
			END cst_gndr,
			cst_create_date
		FROM deduplicated
		WHERE rn = 1;

		SET @end_time = GETDATE();
		PRINT '>> ' + @table_name + ' Load Duration: ' + CAST(DATEDIFF(SECOND, @start_time, @end_time) AS NVARCHAR(20)) + ' seconds';

		-- --------------------------------------
		-- silver.crm_product_info data loading
		-- --------------------------------------
		SET @start_time = GETDATE();

		SET @table_name ='silver.crm_product_info';

		PRINT ' >> Truncating data from Table: ' + @table_name;
		TRUNCATE TABLE silver.crm_product_info;

		PRINT ' >> Loading Data To ' + @table_name;

		INSERT INTO silver.crm_product_info
		(
			prd_id, prd_key,
			cat_id, prd_nm,
			prd_cost, prd_line,
			prd_start_dt, prd_end_dt
		)

		SELECT 
			prd_id,
			SUBSTRING(prd_key, 7, LEN(prd_key)) prd_key,
			REPLACE(SUBSTRING(prd_key, 1, 5),'-','_') cat_id,
			prd_nm,
			COALESCE(prd_cost,0) prd_cost,
			CASE UPPER(TRIM(prd_line))
				WHEN 'R' THEN 'Road'
				WHEN 'S' THEN 'Other sales'
				WHEN 'M' THEN 'Mountain'
				WHEN 'T' THEN 'Touring'
				ELSE 'N/A' 
			END prd_line,
			CAST(prd_start_dt AS DATE) prd_start_dt,
			CAST(LEAD(prd_start_dt) OVER(PARTITION BY prd_key ORDER BY prd_start_dt)-1 AS DATE) prd_end_dt
		FROM bronze.crm_product_info;

		SET @end_time = GETDATE();
		PRINT '>> ' + @table_name + ' Load Duration: ' + CAST(DATEDIFF(SECOND, @start_time, @end_time) AS NVARCHAR(20)) + ' seconds';

		-- --------------------------------------
		-- silver.crm_sales_details data loading
		-- --------------------------------------

		SET @start_time = GETDATE();

		SET @table_name ='silver.crm_sales_details';

		PRINT ' >> Truncating data from Table: ' + @table_name;
		TRUNCATE TABLE silver.crm_sales_details;

		PRINT ' >> Loading Data To ' + @table_name;

		INSERT INTO silver.crm_sales_details
		(
			sls_ord_num, sls_prd_key, sls_cust_id,
			sls_order_dt, sls_ship_dt, sls_due_dt,
			sls_sales, sls_quantity, sls_price
		)

		SELECT 
			sls_ord_num,
			sls_prd_key,
			sls_cust_id,
			CASE 
				WHEN sls_order_dt <=0 OR LEN(sls_order_dt)!=8 THEN NULL
				ELSE CAST(CAST(sls_order_dt AS NVARCHAR)AS DATE)
			END sls_order_dt,
			CASE 
				WHEN sls_ship_dt <=0 OR LEN(sls_ship_dt)!=8 THEN NULL
				ELSE CAST(CAST(sls_ship_dt AS NVARCHAR)AS DATE)
			END sls_ship_dt,
			CASE 
				WHEN sls_due_dt <=0 OR LEN(sls_due_dt)!=8 THEN NULL
				ELSE CAST(CAST(sls_due_dt AS NVARCHAR)AS DATE)
			END sls_due_dt,
			CASE
				WHEN sls_sales IS NULL OR sls_sales <= 0 OR sls_sales != ABS(sls_price) * sls_quantity 
				THEN ABS(sls_price) * sls_quantity
				ELSE sls_sales 
			END sls_sales,
			sls_quantity,
			CASE 
				WHEN sls_price IS NULL OR sls_price <= 0 
				THEN sls_sales / NULLIF(sls_quantity,0)
				ELSE sls_price 
			END sls_price
		FROM bronze.crm_sales_details;

		SET @end_time = GETDATE();
		PRINT '>> ' + @table_name + ' Load Duration: ' + CAST(DATEDIFF(SECOND, @start_time, @end_time) AS NVARCHAR(20)) + ' seconds';




		PRINT '----------------------------------------------';
		PRINT 'loading ERP data ';
		PRINT '----------------------------------------------';
		-- --------------------------------------
		-- silver.erp_cust_az12 data loading
		-- --------------------------------------
		
		SET @start_time = GETDATE();

		SET @table_name ='silver.erp_cust_az12';

		PRINT ' >> Truncating data from Table: ' + @table_name;
		TRUNCATE TABLE silver.erp_cust_az12;

		PRINT ' >> Loading Data To ' + @table_name;

		INSERT INTO silver.erp_cust_az12
		(cid, bdate, gen)

		SELECT 
			CASE 
				WHEN cid LIKE 'NAS%' THEN SUBSTRING(cid,4,LEN(cid))
				ELSE cid
			END cid,
				CASE WHEN bdate > GETDATE() THEN NULL
				ELSE bdate
			END bdate,
			CASE 
				WHEN UPPER(TRIM(gen)) IN ('F','FEMALE') THEN 'Female' 
				WHEN UPPER(TRIM(gen)) IN ('M','MALE') THEN 'Male' 
				ELSE 'N/A'
			END gen
		FROM bronze.erp_cust_az12;

		SET @end_time = GETDATE();
		PRINT '>> ' + @table_name + ' Load Duration: ' + CAST(DATEDIFF(SECOND, @start_time, @end_time) AS NVARCHAR(20)) + ' seconds';


		-- --------------------------------------
		-- silver.erp_loc_a101 data loading
		-- --------------------------------------

		SET @start_time = GETDATE();

		SET @table_name ='silver.erp_loc_a101';

		PRINT ' >> Truncating data from Table: ' + @table_name;
		TRUNCATE TABLE silver.erp_loc_a101;

		PRINT ' >> Loading Data To ' + @table_name;

		INSERT INTO silver.erp_loc_a101
		(cid, cntry)

		SELECT
			REPLACE (cid, '-','') cid, 
			CASE 
				WHEN UPPER(TRIM(cntry)) IN ('USA','US') THEN 'United States'
				WHEN UPPER(TRIM(cntry)) IN ('DE') THEN 'Germany'
				WHEN TRIM(cntry) ='' OR CNTRY IS NULL THEN 'N/A'
				ELSE TRIM(cntry)
			END cntry
		FROM bronze.erp_loc_a101;

		SET @end_time = GETDATE();
		PRINT '>> ' + @table_name + ' Load Duration: ' + CAST(DATEDIFF(SECOND, @start_time, @end_time) AS NVARCHAR(20)) + ' seconds';


		-- --------------------------------------
		-- silver.erp_px_cat_g1v2 data loading
		-- --------------------------------------

		SET @start_time = GETDATE();

		SET @table_name ='silver.erp_px_cat_g1v2';

		PRINT ' >> Truncating data from Table: ' + @table_name;
		TRUNCATE TABLE silver.erp_px_cat_g1v2;

		PRINT ' >> Loading Data To ' + @table_name;

		INSERT INTO silver.erp_px_cat_g1v2
		(id, cat, subcat, maintenance)

		SELECT 
			id,
			cat,
			subcat,
			maintenance
		FROM bronze.erp_px_cat_g1v2;

		SET @end_time = GETDATE();
		PRINT '>> ' + @table_name + ' Load Duration: ' + CAST(DATEDIFF(SECOND, @start_time, @end_time) AS NVARCHAR(20)) + ' seconds';




		-- ---------- Done ----------
		PRINT '----------------------------------------------';

		SET @batch_end = GETDATE();
		PRINT '==============================================';
		PRINT 'Loading Silver Layer is Completed';
		PRINT '==============================================';
		PRINT '      - Total Load Duration: ' + CAST(DATEDIFF(SECOND, @batch_start, @batch_end) AS NVARCHAR(20)) + ' seconds';

	END TRY

	BEGIN CATCH
		PRINT '==============================================';
		PRINT ' >> ERROR OCCURED WHILE LOADING DATA TO SILVER LAYER ';
		PRINT 'FAILED TABLE: ' + ISNULL(@table_name, 'unknown');
		PRINT 'ERROR MESSAGE: ' + ERROR_MESSAGE() ;
		PRINT 'ERROR NUM: ' + CAST(ERROR_NUMBER() AS NVARCHAR(50));
		PRINT 'ERROR LINE: ' + CAST(ERROR_LINE() AS NVARCHAR(50));
		PRINT 'ERROR STATE: ' + CAST(ERROR_STATE() AS NVARCHAR(50));
		PRINT '==============================================';
		THROW;
	END CATCH

END;

--GO
--EXEC silver.data_load;
