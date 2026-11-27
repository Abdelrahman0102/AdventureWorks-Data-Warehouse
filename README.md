AdventureWorks Data Warehouse
An end-to-end Data Warehouse project built with Microsoft SQL Server and the AdventureWorks2025 sample database. The project demonstrates a layered data architecture using Bronze, Silver, and Gold schemas, T-SQL stored procedures, data cleansing, validation, and ETL orchestration.
Project Overview
The project extracts sales and product data from AdventureWorks2025, stages it in a Bronze layer, prepares cleaner data in Silver, and models analytics-ready data in Gold.
AdventureWorks2025
       |
       v
   Bronze Layer
   Raw ingestion
       |
       v
   Silver Layer
   Cleaning, deduplication,
   and data quality checks
       |
       v
    Gold Layer
   Dimensional model
   (Star Schema)
       |
       v
 Analytics and reporting
Technology Stack
- Microsoft SQL Server
- T-SQL
- SQL Server Management Studio (SSMS)
- Stored Procedures
- Common Table Expressions (CTEs)
- Window Functions (ROW_NUMBER)
- Transactions (BEGIN TRANSACTION, COMMIT, ROLLBACK)
- Error handling (TRY...CATCH, THROW, XACT_ABORT)
- MERGE
- Watermark-based incremental extraction
Data Warehouse Layers
1. Bronze Layer
The Bronze schema contains raw copies of selected source tables:
- SalesOrderHeader
- SalesOrderDetail
- Product
- ProductSubcategory
- ProductCategory
The stored procedure bronze.usp_load_bronze performs a full load by truncating the Bronze tables and loading the source data from AdventureWorks2025.

A separate procedure, bronze.usp_Extract_Product, implements watermark-based incremental extraction for the Product table. It:
- Reads the last processed ModifiedDate from dbo.etl_watermark.
- Retrieves the current maximum source ModifiedDate.
- Uses MERGE to update matching Product records and insert new ones.
- Updates the watermark after the extraction succeeds.
- Uses a transaction and TRY...CATCH error handling.
Current implementation note: The Product incremental extraction procedure is defined separately. The master ETL procedure currently calls the Bronze full-load procedure, not the Product incremental procedure.

2. Silver Layer
The Silver schema contains the prepared versions of the Bronze tables.

The stored procedure silver.usp_load_silver currently performs a full reload and includes:
- Removing duplicate records using ROW_NUMBER().
- Keeping the latest record according to ModifiedDate (and RevisionNumber for sales order headers).
- Cleaning text columns using TRIM and NULLIF.
- Checking data quality, including duplicate keys, invalid prices, invalid order dates, and missing product names.
The validation queries compare Bronze and Silver row counts and check for selected data quality issues.
3. Gold Layer
The Gold schema contains a dimensional model:

Dimension tables
- gold.DimProduct — product attributes enriched with subcategory and category names.
- gold.DimDate — calendar attributes such as day, month, quarter, year, and weekend flag.
Fact table
- gold.FactSales — sales order line measures and foreign keys to the Date and Product dimensions.
The fact table includes measures such as:
- Order quantity
- Unit price
- Unit price discount
- Extended amount
- Discount amount
- Sales amount
The stored procedure gold.usp_load_gold reloads the Gold tables, creates the date dimension range from the available sales order dates, validates fact references, and loads the sales fact records.
ETL Orchestration
The master procedure is:
EXEC dbo.usp_run_etl;
It currently runs these steps in order:
1. bronze.usp_load_bronze
2. silver.usp_load_silver
3. gold.usp_load_gold
Each layer's load procedure uses transaction handling and TRY...CATCH error handling.
The current master pipeline is a full-load pipeline. The separate Product watermark procedure demonstrates incremental extraction, but it is not yet wired into dbo.usp_run_etl.

Prerequisites
- Microsoft SQL Server.
- SQL Server Management Studio (SSMS) or another SQL Server client.
- The AdventureWorks2025 source database restored and accessible to the SQL Server login.
- Permission to create databases, schemas, tables, and stored procedures.
How to Run
1. Make sure AdventureWorks2025 exists on the same SQL Server instance and is accessible.
2. Open the project SQL script in SSMS.
3. Review the script and confirm the target database name AdventureWorks_DW.
4. Execute the script in the intended order. The script creates the target database, schemas, tables, stored procedures, performs sample loads, and includes validation queries.
5. To run the master ETL procedure after the objects have been created, execute:
   USE AdventureWorks_DW;
   GO
   EXEC dbo.usp_run_etl;
   GO
Important: The supplied SQL file is a development/setup script containing CREATE TABLE statements and sample execution statements. It is not fully idempotent as a whole and is not intended to be run repeatedly from the first line against an already-populated database without reviewing/resetting the objects. The load procedures themselves have their own reload behavior.

Repository Contents
- dwh project.sql — SQL Server database setup, table definitions, stored procedures, ETL logic, and validation queries.
- README.md — project documentation.
Future Improvements
- Connect the Product incremental extraction to the master ETL orchestration.
- Extend incremental loading to the other source tables.
- Add incremental processing for Silver and Gold instead of full reloads.
- Add ETL execution logging and row-count auditing.
- Add automated data quality tests and deployment scripts.
- Add architecture and Star Schema diagrams.
Author
Abdelrahman Ismail

GitHub: Abdelrahman0102
