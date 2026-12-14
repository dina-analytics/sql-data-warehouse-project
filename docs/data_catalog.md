# Data Catalog: Gold Layer

## Overview

The Gold layer is the business-ready layer of the data warehouse. It is built as **views** over the Silver layer and follows a **star schema**.

| Object | Type | Purpose |
|---|---|---|
| `gold.dim_customers` | Dimension | Customer attributes combined from the CRM and ERP sources |
| `gold.dim_products` | Dimension | Product attributes, categories, and product lines |
| `gold.fact_sales` | Fact | Sales transactions, one row per order line |

**Relationships**

| Fact column | References | Relationship |
|---|---|---|
| `gold.fact_sales.customer_key` | `gold.dim_customers.customer_key` | Many sales to one customer |
| `gold.fact_sales.product_key` | `gold.dim_products.product_key` | Many sales to one product |

---

## 1. gold.dim_customers

**Purpose:** one row per customer, with personal and geographic attributes for analysis.

| Column | Data type | Description | Example / allowed values |
|---|---|---|---|
| `customer_key` | BIGINT | Surrogate key (generated number). Primary key of the dimension and the link used by the fact table | `1` |
| `customer_id` | INT | Customer identifier from the CRM source system | `29433` |
| `customer_number` | NVARCHAR(50) | Business key of the customer (alphanumeric code) | `AW00029433` |
| `first_name` | NVARCHAR(50) | Customer first name, trimmed of extra spaces | `Lance` |
| `last_name` | NVARCHAR(50) | Customer last name, trimmed of extra spaces | `Jimenez` |
| `country` | NVARCHAR(50) | Country of residence, standardized (codes such as US and DE expanded to full names). Missing values are `N/A` | `Australia`, `Canada`, `France`, `Germany`, `United Kingdom`, `United States`, `N/A` |
| `marital_status` | NVARCHAR(50) | Marital status of the customer. Missing or unrecognized values map to `N/A` by rule (none exist in the current data) | `Single`, `Married` |
| `gender` | NVARCHAR(50) | Gender of the customer. Missing or unrecognized values are `N/A` | `Male`, `Female`, `N/A` |
| `birthdate` | DATE | Date of birth. Birthdates in the future were set to NULL | `1971-10-06` |
| `create_date` | DATE | Date the customer record was created in the CRM | `2026-01-25` |

**Notes**
- `N/A` means the value was missing or unrecognized in the source.
- Some birthdates are before 1920-01-01 (for example 1916 to 1919). They are **kept as-is**, because handling them is a business rule that has not been defined yet.
- Duplicate customer records in the source were resolved by keeping the record with the latest `create_date`.

---

## 2. gold.dim_products

**Purpose:** one row per product, with its category hierarchy, cost, and product line.

| Column | Data type | Description | Example / allowed values |
|---|---|---|---|
| `product_key` | BIGINT | Surrogate key (generated number). Primary key of the dimension and the link used by the fact table | `1` |
| `product_id` | INT | Product identifier from the CRM source system | `210` |
| `product_number` | NVARCHAR(50) | Business key of the product (alphanumeric code) | `HL-U509-R` |
| `product_name` | NVARCHAR(50) | Descriptive name of the product | `Mountain-200 Black` |
| `category_id` | NVARCHAR(50) | Identifier linking the product to its category (derived from the product key) | `CO_PE` |
| `category` | NVARCHAR(50) | Main product category. NULL when the product's category id has no match in the ERP category table | `Accessories`, `Bikes`, `Clothing`, `Components`, `NULL` |
| `subcategory` | NVARCHAR(50) | More detailed classification inside the category. NULL when the category has no match | `Bib-Shorts`, `Bike Racks`, `Bike Stands`, `Brakes`, `Caps` (and others), `NULL` |
| `maintenance` | NVARCHAR(50) | Whether the product requires maintenance. NULL when the category has no match | `Yes`, `No`, `NULL` |
| `cost` | INT | Cost of the product. A missing cost was set to 0 | `12` |
| `product_line` | NVARCHAR(50) | Product line the product belongs to. Unrecognized codes are `N/A` | `Mountain`, `Road`, `Touring`, `Other sales`, `N/A` |
| `start_date` | DATE | Date the product version became available | `2023-07-01` |

**Notes**
- `category`, `subcategory`, and `maintenance` come from the ERP category table. Products whose category id is not found there have NULL in all three columns.
- Only the current version of each product should appear in the dimension. Confirm this against the view definition.

---

## 3. gold.fact_sales

**Purpose:** one row per sales order line. Holds the measures (amount, quantity, price) and the keys that connect to the dimensions.

| Column | Data type | Description | Example / allowed values |
|---|---|---|---|
| `order_number` | NVARCHAR(50) | Identifier of the sales order. One order can have several rows | `SO43697` |
| `product_key` | BIGINT | Foreign key to `gold.dim_products.product_key` | `1` |
| `customer_key` | BIGINT | Foreign key to `gold.dim_customers.customer_key` | `1` |
| `order_date` | DATE | Date the order was placed | `2010-12-29` |
| `shipping_date` | DATE | Date the order was shipped | `2011-01-05` |
| `due_date` | DATE | Date the payment was due | `2011-01-10` |
| `sales_amount` | INT | Total sales value of the line (quantity multiplied by price) | `3578` |
| `quantity` | INT | Number of units ordered | `1` |
| `price` | INT | Price per unit | `3578` |

**Notes**
- Invalid or missing dates from the source are NULL.
- `sales_amount`, `quantity`, and `price` were validated in the Silver layer: all positive, and `sales_amount = quantity * price`.
- To analyze sales by customer or product, join the fact view to the dimensions on the surrogate keys:

  ```sql
  SELECT c.country, SUM(f.sales_amount) AS total_sales
  FROM gold.fact_sales AS f
  JOIN gold.dim_customers AS c ON f.customer_key = c.customer_key
  GROUP BY c.country;
  ```

---

## Known Limitations

| Area | Limitation | Handling |
|---|---|---|
| `dim_customers.birthdate` | Some birthdates are before 1920-01-01 | Kept as-is. A business rule is needed before using age in analysis |
| `dim_customers` names | Some first or last names are NULL | Kept as NULL |
| `dim_products` category fields | NULL for products with no matching category | Kept as NULL |
| `dim_products.cost` | Missing cost was set to 0 | Documented. Treat 0 with care in averages |
| `dim_customers.country` | Some customers have `N/A` | Kept as `N/A` |
