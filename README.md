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

![Data Architecture](docs/data_architecture.png)

| Layer | Purpose | Object type | Load | Transformations |
|---|---|---|---|---|
| **Bronze** | Raw data, stored as-is from the source files | Tables | Batch, full load (truncate and insert) | None |
| **Silver** | Cleaned and standardized data | Tables | Batch, full load (truncate and insert) | Cleaning, standardization, normalization, derived columns, enrichment |
| **Gold** | Business-ready data for reporting and analysis | Views | No load (views over Silver) | Data integration, aggregations, business logic |

---

## Data Sources

| Source | Format | Content |
|---|---|---|
| **CRM** | CSV files | [e.g., customer information, product information, sales details] |
| **ERP** | CSV files | [e.g., customer demographics, locations, product categories] |

- Files are loaded from folders into SQL Server.
- Data volume: [approximate number of files and rows].
- Dataset origin: [source, such as a course or public dataset]. The data is synthetic or sample data and contains no real customer information.

---

## Project Steps

1. **Requirements and design:** defined the sources, the layers, and the target data model.
2. **Bronze layer:** created tables and loaded the raw CSV files using `BULK INSERT` into the Bronze schema, with no transformations.
3. **Silver layer:** cleaned and standardized the data: [for example, removed duplicates, handled NULLs, trimmed text, standardized codes and dates, derived new columns].
4. **Gold layer:** built views that integrate CRM and ERP data into a star schema (fact and dimension views).
5. **Data quality checks:** wrote SQL tests to validate keys, duplicates, NULLs, and consistency between layers.
6. **Analytics:** wrote SQL queries to answer business questions on [customers, products, and sales].
7. **Documentation:** documented the architecture, data model, naming conventions, and data catalog.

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
│   ├── bronze/        # Raw data load scripts
│   ├── silver/        # Cleaning and transformation scripts
│   └── gold/          # Star-schema views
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
2. Create the database and the `bronze`, `silver`, and `gold` schemas.
3. Update the file paths in the Bronze load script to point to your local `datasets` folder.
4. Run the scripts in order: Bronze, Silver, Gold.
5. Run the quality checks in `tests/`.
6. Query the Gold views.

---

## Tools and Skills

SQL Server, T-SQL, SSMS, ETL design, data cleaning, data modeling (star schema), medallion architecture, data quality testing, Git and GitHub.

---

## About Me

Hi, I'm **Dina**, an aspiring data scientist with a background in ERP implementation. I used to gather requirements and turn business processes into working systems. Now I use SQL, Python, and machine learning to turn business data into decisions. I'm currently building skills in data modeling, machine learning, and AI agents, and this is one of my portfolio projects.

- LinkedIn: [www.linkedin.com/in/dina-fouad-753557274]
- GitHub: [dina-analytics](https://github.com/dina-analytics)
- Email: [dinafouad549@gmail.com]
