/*
===============================================================================
Stored Procedure: Load Bronze Layer (Source -> Bronze)
===============================================================================

This script Loads raw data from the external sources [.CSV] files (CRM and ERP) into the Bronze layer tables.
For each table it:
        1. Truncates the table (full refresh, so reruns never duplicate rows).
        2. Loads the CSV file with BULK INSERT.
        3. Prints the load duration of the table.
At the end it prints the total duration of the whole batch.

*** ACTION REQUIRED BEFORE RUNNING ***
    The file paths in the BULK INSERT statements below are examples from the
    author's machine (D:\Study\sql-data-warehouse-project\...).
    REPLACE EVERY PATH with the current location of the CSV files on your
    machine. 

Prerequisites:
    - Bronze tables exist (run ddl_bronze.sql first).
    - The CSV files exist at the paths you set, and the SQL Server service
      account has read permission on them.

Behavior to be aware of:
    - Tables are loaded one after another. If one load fails, the tables
      before it keep their new data, the failed table stays empty, and the
      tables after it are not loaded.

===============================================================================
*/

USE data_warehouse;

GO
  
CREATE OR ALTER PROCEDURE bronze.data_load
AS
	BEGIN

		  DECLARE
        @table_name   NVARCHAR(128),
        @start_time   DATETIME,
        @end_time     DATETIME,
        @batch_start  DATETIME = GETDATE(),
        @batch_end    DATETIME;

		BEGIN TRY

			PRINT '==============================================';
			PRINT 'loading bronze layer';
			PRINT '==============================================';


			PRINT '----------------------------------------------';
			PRINT 'loading CRM data ';
			PRINT '----------------------------------------------';

      -- ---------- crm_customer_info ----------
			SET @table_name = 'bronze.crm_customer_info';
			SET @start_time = GETDATE();

				PRINT '>> Truncating table: ' + @table_name;
				TRUNCATE TABLE bronze.crm_customer_info;

				PRINT '>> Inserting data Into ' + @table_name;
				BULK INSERT bronze.crm_customer_info
				FROM 'D:\Study\sql-data-warehouse-project\sql-data-warehouse-project\datasets\source_crm\cust_info.csv'
					WITH (
						FIRST_ROW = 2,
						FIELDTERMINATOR =',',
						TABLOCK
				);

			SET @end_time = GETDATE();
			PRINT '>> ' + @table_name + ' Load Duration: ' + CAST(DATEDIFF(SECOND, @start_time, @end_time) AS NVARCHAR(20)) + ' seconds';


      -- ---------- crm_product_info ----------
			SET @table_name = 'bronze.crm_product_info';
			SET @start_time = GETDATE();

				PRINT '>> Truncating table: ' + @table_name;
				TRUNCATE TABLE bronze.crm_product_info;

				PRINT '>> Inserting data Into '+ @table_name;
				BULK INSERT bronze.crm_product_info
				FROM 'D:\Study\sql-data-warehouse-project\sql-data-warehouse-project\datasets\source_crm\prd_info.csv'
					WITH (
						FIRST_ROW = 2,
						FIELDTERMINATOR =',',
						TABLOCK
				);

			SET @end_time = GETDATE();
			PRINT '>> ' + @table_name + ' Load Duration: ' + CAST(DATEDIFF(SECOND, @start_time, @end_time) AS NVARCHAR(20)) + ' seconds';


      -- ---------- crm_sales_details ----------
			SET @table_name = 'bronze.crm_sales_details';
			SET @start_time = GETDATE();

				PRINT '>> Truncating table: ' + @table_name;
				TRUNCATE TABLE bronze.crm_sales_details;

				PRINT '>> Inserting data Into '+ @table_name;
				BULK INSERT bronze.crm_sales_details
				FROM 'D:\Study\sql-data-warehouse-project\sql-data-warehouse-project\datasets\source_crm\sales_details.csv'
					WITH (
						FIRST_ROW = 2,
						FIELDTERMINATOR =',',
						TABLOCK
				);

			SET @end_time = GETDATE();
			PRINT '>> ' + @table_name + ' Load Duration: ' + CAST(DATEDIFF(SECOND, @start_time, @end_time) AS NVARCHAR(20)) + ' seconds';


	  -- ---------- First Source Loading is Done ----------


			PRINT '----------------------------------------------';
			PRINT 'loading ERP data ';
			PRINT '----------------------------------------------';

      -- ---------- erp_cust_az12 ----------
			SET @table_name = 'bronze.erp_cust_az12';
			SET @start_time = GETDATE();

				PRINT '>> Truncating table: ' + @table_name;
				TRUNCATE TABLE bronze.erp_cust_az12;

				PRINT '>> Inserting data Into '+ @table_name;
				BULK INSERT bronze.erp_cust_az12
				FROM 'D:\Study\sql-data-warehouse-project\sql-data-warehouse-project\datasets\source_erp\cust_az12.csv'
					WITH (
						FIRST_ROW = 2,
						FIELDTERMINATOR =',',
						TABLOCK
				);
			SET @end_time = GETDATE();
			PRINT '>> ' + @table_name + ' Load Duration: ' + CAST(DATEDIFF(SECOND, @start_time, @end_time) AS NVARCHAR(20)) + ' seconds';

      -- ---------- erp_loc_a101 ----------
			SET @table_name = 'bronze.erp_loc_a101';
			SET @start_time = GETDATE();

				PRINT '>> Truncating table: ' + @table_name;
				TRUNCATE TABLE bronze.erp_loc_a101;

				PRINT '>> Inserting data Into '+ @table_name;
				BULK INSERT bronze.erp_loc_a101
				FROM 'D:\Study\sql-data-warehouse-project\sql-data-warehouse-project\datasets\source_erp\loc_a101.csv'
					WITH (
						FIRST_ROW = 2,
						FIELDTERMINATOR =',',
						TABLOCK
				);

			SET @end_time = GETDATE();
			PRINT '>> ' + @table_name + ' Load Duration: ' + CAST(DATEDIFF(SECOND, @start_time, @end_time) AS NVARCHAR(20)) + ' seconds';


		  -- ---------- erp_px_cat_g1v2 ----------
			SET @table_name = 'bronze.erp_px_cat_g1v2';
			SET @start_time = GETDATE();

				PRINT '>> Truncating table: ' + @table_name;
				TRUNCATE TABLE bronze.erp_px_cat_g1v2;

				PRINT '>> Inserting data Into '+ @table_name;
				BULK INSERT bronze.erp_px_cat_g1v2
				FROM 'D:\Study\sql-data-warehouse-project\sql-data-warehouse-project\datasets\source_erp\px_cat_g1v2.csv'
					WITH (
						FIRST_ROW = 2,
						FIELDTERMINATOR =',',
						TABLOCK
				);

			SET @end_time = GETDATE();
			PRINT '>> ' + @table_name + ' Load Duration: ' + CAST(DATEDIFF(SECOND, @start_time, @end_time) AS NVARCHAR(20)) + ' seconds';

	-- ---------- Done ----------
			PRINT '----------------------------------------------';

 /* ===================================================================
           Batch summary
   =================================================================== */
			   SET @batch_end = GETDATE();

        PRINT '==============================================';
        PRINT 'Loading Bronze Layer is Completed';
        PRINT '   - Total load duration: '
              + CAST(DATEDIFF(SECOND, @batch_start, @batch_end) AS NVARCHAR(20)) + ' seconds';
        PRINT '==============================================';

    END TRY

 /* -----------------------------------------------------------------------
       Error handling: report which table failed, then re-throw to the caller
    ----------------------------------------------------------------------- */
    BEGIN CATCH
        PRINT '==============================================';
        PRINT '>> AN ERROR OCCURRED DURING LOADING BRONZE LAYER';
        PRINT 'FAILED TABLE : ' + ISNULL(@table_name, 'unknown');
        PRINT 'ERROR MESSAGE: ' + ERROR_MESSAGE();
        PRINT 'ERROR NUMBER : ' + CAST(ERROR_NUMBER() AS NVARCHAR(50));
        PRINT 'ERROR LINE   : ' + CAST(ERROR_LINE()   AS NVARCHAR(50));
        PRINT 'ERROR STATE  : ' + CAST(ERROR_STATE()  AS NVARCHAR(50));
        PRINT '==============================================';
        THROW;
    END CATCH

END;

GO

EXEC bronze.data_load;
