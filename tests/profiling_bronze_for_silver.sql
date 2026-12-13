/*
===============================================================================
Data Profiling: Bronze Layer (pre-load exploration for Silver)
===============================================================================
Purpose:
    Explores the raw Bronze tables to discover data quality problems BEFORE
    writing the Silver cleaning logic. The findings from these queries
    decided the transformation rules in silver.data_load, for example:
        - Duplicate customers and NULL ids  -> keep the newest record
        - Codes such as 'M' and 'F'         -> standardized to full words
        - Integer dates (yyyymmdd)          -> converted to DATE
        - Prefixes and dashes in ERP keys   -> removed so tables can join

How to read the results:
    - Unlike the Silver quality checks, returned rows here are EXPECTED.
      They are the problems that the Silver layer must fix.
    - Review the results manually. These queries are not pass/fail tests.

Usage:
    Run after the Bronze layer is loaded (EXEC bronze.data_load;).
    Rerun when the source files change, to see whether new problems appear.

Notes:
    - Nothing in this script modifies data. It is read-only.
    - Keep this file as the evidence for each cleaning rule. If someone asks
      "why does Silver do this?", the answer is in the queries here.
===============================================================================
*/
