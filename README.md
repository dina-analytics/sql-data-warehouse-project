# SQL Data Warehouse and Analytics Project

Welcome to the **Data Warehouse and Analytics Project** repository!

---

## Project Overview

Businesses often keep customer, product, and sales data in separate systems that don't agree with each other. This project brings two source systems (ERP and CRM) into one trusted, analytics-ready model.

**What it covers**
- Data architecture design (medallion layers)
- ETL pipelines in T-SQL
- Data cleaning, standardization, and quality checks
- Dimensional modeling (star schema)
- Analytical SQL for business insights

---

## Architecture

![Data Architecture](docs/Architecture%20Diagram.png)

| Layer | Purpose | Object type | Load | Transformations |
|---|---|---|---|---|
| **Bronze** | Raw data, stored as-is from the source files | Tables | Batch, full load (truncate and insert) | None |
| **Silver** | Cleaned and standardized data | Tables | Batch, full load (truncate and insert) | Cleaning, standardization, normalization, derived columns, enrichment |
| **Gold** | Business-ready data for reporting and analysis | Views | No load (views over Silver) | Data integration, aggregations, business logic |

---

## Project Planning and Management

The project was planned and tracked in **Notion** using an epic and task structure, and the architecture and data flow diagrams were drawn in **Draw.io**. Every layer follows the same workflow: **Analyze, Code, Validate, Document, Commit**.


![Notion project board](docs/notion_project_board.png)

| # | Epic | Key tasks | Status |
|---|---|---|---|
| 1 | Requirements Analysis | Analyze and understand the requirements | Done |
| 2 | Design Data Architecture | Choose the data management approach, design the layers, draw the architecture | Done |
| 3 | Project Initialization | Create detailed tasks in Notion, define naming conventions, create the Git repo and structure, create the database and schemas | Done |
| 4 | Build Bronze Layer | Analyze source systems, code data ingestion, validate completeness and schema, document the data flow, commit code | Done |
| 5 | Build Silver Layer | Explore the data, code data cleansing, validate corrections, document and version in Git, commit code | Done |
| 6 | Build Gold Layer | Explore business objects, code data integration, validate integration, draw the star schema model, create the data catalog | Done |

---

## Data Sources

Two source systems deliver data as CSV files, which are loaded into SQL Server.

| Source | File | Content | Rows loaded |
|---|---|---|---|
| **CRM** | `cust_info.csv` | Customer information | 18,493 |
| **CRM** | `prd_info.csv` | Product information | 397 |
| **CRM** | `sales_details.csv` | Sales transactions | 60,398 |
| **ERP** | `cust_az12.csv` | Customer demographics (birthdate, gender) | 18,483 |
| **ERP** | `loc_a101.csv` | Customer locations (country) | 18,484 |
| **ERP** | `px_cat_g1v2.csv` | Product categories and subcategories | 37 |

- **6 files, about 116,000 rows in total.**
- Dataset origin: provided with the Data With Baraa SQL course. The data is synthetic sample data and contains no real customer information.

---

## Bronze Layer

The Bronze layer stores the raw source data exactly as received, with no transformation.

| Script | What it does |
|---|---|
| [`ddl_bronze.sql`](scripts/bronze/ddl_bronze.sql) | Creates the six Bronze tables (drops and recreates them if they exist) |
| [`load_bronze.sql`](scripts/bronze/load_bronze.sql) | Stored procedure `bronze.data_load`: truncates each table and loads its CSV with `BULK INSERT` |

**How the load procedure works**
- **Full refresh:** each table is truncated before loading, so reruns never create duplicate rows.
- **Logging:** prints a message for every step, the load duration per table, and the total batch duration.
- **Error handling:** wrapped in `TRY...CATCH`. On failure it prints the failed table, error message, number, line, and state, then re-throws the error so a calling job knows the load failed.

**Latest run (all six tables loaded successfully)**

| Table | Rows loaded |
|---|---|
| `bronze.crm_customer_info` | 18,493 |
| `bronze.crm_product_info` | 397 |
| `bronze.crm_sales_details` | 60,398 |
| `bronze.erp_cust_az12` | 18,483 |
| `bronze.erp_loc_a101` | 18,484 |
| `bronze.erp_px_cat_g1v2` | 37 |

Total load time: under 1 second (durations are measured in whole seconds, so each table shows 0).

---

## Silver Layer

The Silver layer cleans and standardizes the Bronze data. It contains the same six tables as Bronze, plus a technical column `dwh_create_date` that records when each row was loaded.

| Script | What it does |
|---|---|
| [`ddl_silver.sql`](scripts/silver/ddl_silver.sql) | Creates the six Silver tables (drops and recreates them if they exist) |
| [`load_silver.sql`](scripts/silver/load_silver.sql) | Stored procedure `silver.data_load`: truncates each table, transforms the Bronze data, and loads it |

**Main transformations**

| Table | What the load does |
|---|---|
| `crm_customer_info` | Removes rows with a NULL id, keeps the newest record per customer, trims names, standardizes gender and marital status (`N/A` for missing) |
| `crm_product_info` | Splits the product key into a category id and a product number, replaces a missing cost with 0, maps product line codes to names, builds the end date from the next start date |
| `crm_sales_details` | Converts integer dates to `DATE`, recalculates sales and price when they are missing or inconsistent |
| `erp_cust_az12` | Removes the `NAS` prefix from ids, sets future birthdates to NULL, standardizes gender |
| `erp_loc_a101` | Removes dashes from ids, standardizes country names |
| `erp_px_cat_g1v2` | Loaded as-is (already clean) |

**Result example:** `silver.crm_customer_info` holds 18,484 customers. That is 18,493 Bronze rows minus 6 older duplicate rows and 3 rows with a NULL id.

---

## Gold Layer

The Gold layer is a **star schema** built as three views over Silver. It integrates the CRM and ERP data into business-friendly objects.

| Script | What it does |
|---|---|
| [`ddl_gold.sql`](scripts/gold/ddl_gold.sql) | Creates the dimension and fact views |

| Object | Type | Description |
|---|---|---|
| `gold.dim_customers` | Dimension | Customer attributes combined from CRM and ERP (country, gender, birthdate) |
| `gold.dim_products` | Dimension | Current product versions with category, subcategory, cost, and product line |
| `gold.fact_sales` | Fact | Sales transactions at order-line grain, linked to the dimensions with surrogate keys |

Every column, data type, and allowed value is documented in the [data catalog](docs/data_catalog.md).

![Star Schema](docs/SQL%20DWH%20project%20Diagrams-Data%20Mart%20%28star%20schema%29.png)

---

## Data Quality Checks

Quality checks live in the `tests/` folder.

| Script | Purpose |
|---|---|
| [`profiling_bronze_for_silver.sql`](tests/profiling_bronze_for_silver.sql) | Explores the raw data to find problems. Returned rows are expected here, and they decided the Silver cleaning rules |
| [`quality_checks_silver.sql`](tests/quality_checks_silver.sql) | Validates the Silver layer after loading (duplicates, NULL ids, spaces, standard values, dates, sales math, orphan keys) |
| [`quality_checks_gold.sql`](tests/quality_checks_gold.sql) | Validates the star schema (unique keys, row count reconciliation, foreign key integrity, fact measures) |

Checks marked "Expectation: no rows" are pass/fail tests: any returned row means a failure.

**Known data limitations** (documented, not hidden)
- Some customer birthdates are before 1920. They are kept as-is, because handling them is a business rule that has not been defined.
- Some products have no matching category, so their category fields are NULL.
- Some customers have a missing first name, last name, or country.

---

## Documentation

| File | Content |
|---|---|
| [`docs/data_catalog.md`](docs/data_catalog.md) | Gold layer tables, columns, data types, descriptions, and example values |
| [`docs/naming_conventions.md`](docs/naming_conventions.md) | Naming rules for schemas, tables, views, columns, procedures, and files |

---

## Project Epics

- [x] Requirements analysis
- [x] Data architecture design (medallion approach, layers, Draw.io diagram)
- [x] Project planning in Notion and naming conventions
- [x] Repository structure, database, and schemas
- [x] Bronze layer: ingest raw ERP and CRM CSV files
- [x] Silver layer: clean and standardize the data
- [x] Gold layer: star-schema views for analytics
- [x] Data quality checks and documentation (data catalog)

---

## Repository Structure

```
sql-data-warehouse-project/
├── datasets/                        # Source CSV files (ERP and CRM)
├── docs/                            # Diagrams, data catalog, naming conventions
│   ├── data_catalog.md
│   └── naming_conventions.md
├── scripts/
│   ├── init_database.sql            # Creates the DataWarehouse database and schemas
│   ├── bronze/                      # ddl_bronze.sql, load_bronze.sql
│   ├── silver/                      # ddl_silver.sql, load_silver.sql
│   └── gold/                        # ddl_gold.sql
├── tests/                           # Data quality checks
│   ├── profiling_bronze_for_silver.sql
│   ├── quality_checks_silver.sql
│   └── quality_checks_gold.sql
├── LICENSE
└── README.md
```

---

## How to Run

**Requirements**
- SQL Server (Express or Developer edition)
- SQL Server Management Studio (SSMS)

**Steps**
1. Clone the repository.
2. Run [`scripts/init_database.sql`](scripts/init_database.sql) to create the `DataWarehouse` database and the `bronze`, `silver`, and `gold` schemas.
3. **Update the 6 file paths** inside `scripts/bronze/load_bronze.sql` so they point to the `datasets` folder on your machine. `BULK INSERT` needs literal paths, so this edit is required.
4. **Bronze:** run `scripts/bronze/ddl_bronze.sql`, then `scripts/bronze/load_bronze.sql`, then load the data:
   ```sql
   EXEC bronze.data_load;
   ```
5. **Silver:** run `scripts/silver/ddl_silver.sql`, then `scripts/silver/load_silver.sql`, then load the data:
   ```sql
   EXEC silver.data_load;
   ```
6. **Gold:** run `scripts/gold/ddl_gold.sql` to create the views.
7. Run the quality checks in `tests/` and review the results.
8. Query the Gold views.

---

## Tools and Skills

SQL Server, T-SQL, SSMS, Notion (project planning), Draw.io (architecture diagrams), ETL design, data cleaning, data modeling (star schema), medallion architecture, data quality testing, Git and GitHub.

---

## Credits

I built this project while following the SQL Data Warehouse project from Data With Baraa's free SQL course. The datasets, project brief, and planning template come from the course. The course's original repository is [DataWithBaraa/sql-data-warehouse-project](https://github.com/DataWithBaraa/sql-data-warehouse-project) (MIT License).

**What I did myself:** this is my **first SQL project**. I wrote, ran, and documented the SQL scripts for all three layers on my own SQL Server instance. Beyond the course material, I added my own quality checks: row count reconciliation between layers, foreign key integrity checks on the fact table, and a comparison of CRM and ERP gender values. I wrote profiling and validation scripts for each layer, I also documented known data limitations instead of hiding them. Along the way I learned window functions, NULL handling, and how to validate a pipeline with checks that prove each cleaning rule worked.

---

## About Me

Hi, I'm **Dina**, an aspiring data scientist with a background in ERP implementation and business analysis. I used to gather requirements and turn business processes into working systems. Now I use SQL, Python, and machine learning to turn business data into decisions. I'm currently building skills in data modeling, machine learning, and AI agents, and this is one of my portfolio projects.

- LinkedIn: [Dina Fouad](https://www.linkedin.com/in/dina-fouad-753557274)
- GitHub: [dina-analytics](https://github.com/dina-analytics)
- Email: dinafouad549@gmail.com

---

## License

This project is licensed under the [MIT License](LICENSE).
