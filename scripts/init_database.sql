/*
=====================================================================
This script creates the 'data_warehouse' database and the three medallion-architecture schemas
[bronze - silver - gold] used in the project.

Notes:    - Run in SQL Server Management Studio (SSMS).
          - Fails if 'data_warehouse' already exists. To rebuild it,
            uncomment the optional reset block below.

WARNING:  The reset block permanently deletes the database and all its data.
=====================================================================
*/

USE master;
GO

-- uncomment to drop and recreate the database
/*
IF EXISTS (SELECT 1 FROM sys.databases WHERE name = 'data_warehouse')
BEGIN
    ALTER DATABASE data_warehouse SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE data_warehouse;
END;
GO
*/

-- Create the database
CREATE DATABASE data_warehouse;
GO

USE data_warehouse;
GO

-- Create the layer schemas
CREATE SCHEMA bronze;  -- raw data
GO

CREATE SCHEMA silver;  -- cleaned and standardized data
GO

CREATE SCHEMA gold;    -- business-ready views
GO
