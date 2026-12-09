# SQL Data Warehouse and Analytics Project

Welcome to the **Data Warehouse and Analytics Project** repository! 

> **Status:** In progress. Requirements, architecture design, and the Bronze layer are complete. The Silver and Gold layers are being built next.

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

![Data Architecture](docs/data_architecture.png)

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
| 5 | Build Silver Layer | Explore the data, code data cleansing, validate corrections, document and version in Git, commit code | Planned |
| 6 | Build Gold Layer | Explore business objects, code data integration, validate integration, draw the star schema model, create the data catalog | Planned |

*Status as of [09-12-2026]. Updated as the project progresses.*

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
| [`proc_load_bronze.sql`](scripts/bronze/load_bronze.sql) | Stored procedure `bronze.data_load`: truncates each table and loads its CSV with `BULK INSERT` |
 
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

## Project Epics

- [x] Requirements analysis
- [x] Data architecture design (medallion approach, layers, Draw.io diagram)
- [x] Project planning in Notion and naming conventions
- [x] Repository structure, database, and schemas
- [x] Bronze layer: ingest raw ERP and CRM CSV files
- [ ] Silver layer: clean and standardize the data
- [ ] Gold layer: star-schema views for analytics
- [ ] Data quality checks and documentation (data catalog)
- [ ] Analytical SQL queries and insights

---

## Data Model (Gold Layer)

Star schema:

| Object | Type | Description |
|---|---|---|
| `gold.dim_customers` | Dimension | [Customer attributes combined from CRM and ERP] |
| `gold.dim_products` | Dimension | [Product attributes and categories] |
| `gold.fact_sales` | Fact | [Sales transactions at order-line grain] |

Include your data model diagram here: `![Data Model](docs/data_model.png)`

---

## Analytics and Insights

Example questions answered with SQL:
- [Sales trend over time]
- [Top customers and products by revenue]
- [Customer segmentation by spend or location]
- [Product performance by category]

Key findings:
- [Insight 1, with a number]
- [Insight 2, with a number]

---

## Repository Structure

```
sql-data-warehouse-project/
├── datasets/          # Source CSV files (ERP and CRM)
├── docs/              # Architecture, data model, data catalog, naming conventions
├── scripts/
│   ├── init_database.sql    # Creates the DataWarehouse database and schemas
│   ├── bronze/              # ddl_bronze.sql, load_bronze.sql
│   ├── silver/              # Cleaning and transformation scripts
│   └── gold/                # Star-schema views
├── tests/             # Data quality checks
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
3. **Update the 6 file paths** inside `scripts/bronze/load_bronze.sql`
4. Run the scripts in order: Bronze, Silver, Gold.
5. Run the quality checks in `tests/`.
6. Query the Gold views.

---

## Tools and Skills

SQL Server, T-SQL, SSMS, Notion (project planning), Draw.io (architecture diagrams), ETL design, data cleaning, data modeling (star schema), medallion architecture, data quality testing, Git and GitHub.
---

## Credits

I built this project while following the SQL Data Warehouse project from Data With Baraa's free SQL course. The datasets, project brief, and planning template come from the course. The course's original repository is [DataWithBaraa/sql-data-warehouse-project](https://github.com/DataWithBaraa/sql-data-warehouse-project) (MIT License).

**What I did myself:** [ wrote and tested the SQL scripts, added extra data quality checks, built a Power BI dashboard on the Gold layer, wrote my own analysis queries and insights].

---

## About Me

Hi, I'm **Dina**, an aspiring data scientist with a background in ERP implementation and Business Analaysis. I used to gather requirements and turn business processes into working systems. Now I use SQL, Python, and machine learning to turn business data into decisions. I'm currently building skills in data modeling, machine learning, and AI agents, and this is one of my portfolio projects.

- LinkedIn: [www.linkedin.com/in/dina-fouad-753557274]
- GitHub: [dina-analytics](https://github.com/dina-analytics)
- Email: [dinafouad549@gmail.com]

---

## License

This project is licensed under the [MIT License](LICENSE).
