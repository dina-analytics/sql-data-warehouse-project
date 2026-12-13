/*
===============================================================================
DDL Script: Create Silver Tables
===============================================================================

Purpose:
    Creates the Silver layer tables in the DataWarehouse database. These tables
    hold data that has been cleaned and standardized from the Bronze layer
    (deduplicated, trimmed, standardized codes, converted data types).
    This script only creates the table structures. The data is loaded
    afterwards by the Silver load script in load_silver.sql.

Prerequisites:
    - The DataWarehouse database and the silver schema exist.
    - The Bronze layer is built (ddl_bronze.sql) and loaded (bronze.data_load).

WARNING:
    Each table is DROPPED if it already exists and then recreated.
    All data inside these tables is permanently lost.
    Reload the data afterwards with the Silver load script.

Usage:
    Run once during setup, or whenever a Silver table structure changes.
    Do NOT rerun it just to refresh data. Use the load script for that.

Notes:
    - Silver is derived data. It can always be rebuilt from Bronze.
    - If you change a column type here, update the Silver load script to
      match, or the load will fail with a conversion error.
===============================================================================
*/

IF OBJECT_ID('silver.crm_customer_info','U') 
	IS NOT NULL
		DROP TABLE silver.crm_customer_info;

		CREATE TABLE silver.crm_customer_info (
			cst_id INT,
			cst_key NVARCHAR(50),
			cst_firstname NVARCHAR(50),
			cst_lastname NVARCHAR(50),
			cst_marital_status NVARCHAR(50),
			cst_gndr NVARCHAR(50),
			cst_create_date DATE,
			dwh_create_date DATETIME2 DEFAULT GETDATE(),
);


IF OBJECT_ID('silver.crm_product_info','U') 
	IS NOT NULL
		DROP TABLE silver.crm_product_info;

		CREATE TABLE silver.crm_product_info (
			prd_id INT,
			prd_key NVARCHAR(50),
			cat_id NVARCHAR(50),
			prd_nm NVARCHAR(50),
			prd_cost INT,
			prd_line NVARCHAR(50),
			prd_start_dt DATE,
			prd_end_dt DATE,
			dwh_create_date DATETIME2 DEFAULT GETDATE(),
);


IF OBJECT_ID('silver.crm_sales_details','U') 
	IS NOT NULL
		DROP TABLE silver.crm_sales_details;

		CREATE TABLE silver.crm_sales_details (
			sls_ord_num NVARCHAR(50),
			sls_prd_key NVARCHAR(50),
			sls_cust_id INT,
			sls_order_dt DATE,
			sls_ship_dt DATE,
			sls_due_dt DATE,
			sls_sales INT,
			sls_quantity INT,
			sls_price INT,
			dwh_create_date DATETIME2 DEFAULT GETDATE(),
);

IF OBJECT_ID('silver.erp_loc_a101','U') 
	IS NOT NULL
		DROP TABLE silver.erp_loc_a101;

		CREATE TABLE silver.erp_loc_a101 (
			cid NVARCHAR(50),
			cntry NVARCHAR(50),
			dwh_create_date DATETIME2 DEFAULT GETDATE(),
);

IF OBJECT_ID('silver.erp_cust_az12','U') 
	IS NOT NULL
		DROP TABLE silver.erp_cust_az12;

		CREATE TABLE silver.erp_cust_az12 (
			cid NVARCHAR(50),
			bdate date,
			gen NVARCHAR(50),
			dwh_create_date DATETIME2 DEFAULT GETDATE(),
);

IF OBJECT_ID('silver.erp_px_cat_g1v2','U') 
	IS NOT NULL
		DROP TABLE silver.erp_px_cat_g1v2;
		CREATE TABLE silver.erp_px_cat_g1v2 (
			id NVARCHAR(50),
			cat NVARCHAR(50),
			subcat NVARCHAR(50),
			maintenance NVARCHAR(50),
			dwh_create_date DATETIME2 DEFAULT GETDATE(),
);
