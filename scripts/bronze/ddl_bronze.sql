/*
===============================================================================
DDL Script: Create Bronze Tables
===============================================================================
Layer:
    Bronze (raw data layer)

Purpose:
    Creates the Bronze layer tables in the DataWarehouse database. These tables
    store raw data exactly as received from the source systems (CSV files).

Prerequisites:
    - The data_warehouse database exists.
    - The bronze schema exists.

WARNING:
    Each table is DROPPED if it already exists and then recreated.
    All data inside these tables is permanently lost.
    Reload the data afterwards with:  EXEC bronze.data_load;
    Run once during setup, or whenever the table structure changes.
===============================================================================
*/

USE data_warehouse;
GO


/* ---------------------------------------------------------------------------
   CRM Source Tables
--------------------------------------------------------------------------- */

-- Customer master data (source file: cust_info.csv)
IF OBJECT_ID('bronze.crm_customer_info', 'U') IS NOT NULL
    DROP TABLE bronze.crm_customer_info;
GO

CREATE TABLE bronze.crm_customer_info (
    cst_id              INT,
    cst_key             NVARCHAR(50),
    cst_firstname       NVARCHAR(50),
    cst_lastname        NVARCHAR(50),
    cst_marital_status  NVARCHAR(50),
    cst_gndr            NVARCHAR(50),
    cst_create_date     DATE
);
GO

-- Product master data (source file: prd_info.csv)
IF OBJECT_ID('bronze.crm_product_info', 'U') IS NOT NULL
    DROP TABLE bronze.crm_product_info;
GO

CREATE TABLE bronze.crm_product_info (
    prd_id          INT,
    prd_key         NVARCHAR(50),
    prd_nm          NVARCHAR(50),
    prd_cost        INT,
    prd_line        NVARCHAR(50),
    prd_start_dt    DATETIME,
    prd_end_dt      DATETIME
);
GO

-- Sales transactions (source file: sales_details.csv)
IF OBJECT_ID('bronze.crm_sales_details', 'U') IS NOT NULL
    DROP TABLE bronze.crm_sales_details;
GO

CREATE TABLE bronze.crm_sales_details (
    sls_ord_num     NVARCHAR(50),
    sls_prd_key     NVARCHAR(50),
    sls_cust_id     INT,
    sls_order_dt    INT,
    sls_ship_dt     INT,
    sls_due_dt      INT,
    sls_sales       INT,
    sls_quantity    INT,
    sls_price       INT
);
GO


/* ---------------------------------------------------------------------------
   ERP Source Tables
--------------------------------------------------------------------------- */

-- Customer locations (source file: loc_a101.csv)
IF OBJECT_ID('bronze.erp_loc_a101', 'U') IS NOT NULL
    DROP TABLE bronze.erp_loc_a101;
GO

CREATE TABLE bronze.erp_loc_a101 (
    cid     NVARCHAR(50),
    cntry   NVARCHAR(50)
);
GO

-- Customer demographics (source file: cust_az12.csv)
IF OBJECT_ID('bronze.erp_cust_az12', 'U') IS NOT NULL
    DROP TABLE bronze.erp_cust_az12;
GO

CREATE TABLE bronze.erp_cust_az12 (
    cid     NVARCHAR(50),
    bdate   DATE,
    gen     NVARCHAR(50)
);
GO

-- Product categories (source file: px_cat_g1v2.csv)
IF OBJECT_ID('bronze.erp_px_cat_g1v2', 'U') IS NOT NULL
    DROP TABLE bronze.erp_px_cat_g1v2;
GO

CREATE TABLE bronze.erp_px_cat_g1v2 (
    id           NVARCHAR(50),
    cat          NVARCHAR(50),
    subcat       NVARCHAR(50),
    maintenance  NVARCHAR(50)
);
GO
