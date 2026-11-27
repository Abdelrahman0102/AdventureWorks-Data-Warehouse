CREATE DATABASE AdventureWorks_DW;
GO


USE AdventureWorks_DW;
GO

CREATE SCHEMA bronze;
GO

CREATE SCHEMA silver;
GO

CREATE SCHEMA gold;
GO


CREATE TABLE bronze.SalesOrderHeader
(
    SalesOrderID INT,
    RevisionNumber TINYINT,
    OrderDate DATETIME,
    DueDate DATETIME,
    ShipDate DATETIME,
    Status TINYINT,
    OnlineOrderFlag BIT,
    SalesOrderNumber NVARCHAR(25),
    PurchaseOrderNumber NVARCHAR(25),
    AccountNumber NVARCHAR(15),
    CustomerID INT,
    SalesPersonID INT,
    TerritoryID INT,
    BillToAddressID INT,
    ShipToAddressID INT,
    ShipMethodID INT,
    CreditCardID INT,
    CreditCardApprovalCode VARCHAR(15),
    CurrencyRateID INT,
    SubTotal MONEY,
    TaxAmt MONEY,
    Freight MONEY,
    TotalDue MONEY,
    Comment NVARCHAR(128),
    rowguid UNIQUEIDENTIFIER,
    ModifiedDate DATETIME
);



CREATE TABLE bronze.SalesOrderDetail
(
    SalesOrderID INT,
    SalesOrderDetailID INT,
    CarrierTrackingNumber NVARCHAR(25),
    OrderQty SMALLINT,
    ProductID INT,
    SpecialOfferID INT,
    UnitPrice MONEY,
    UnitPriceDiscount MONEY,
    LineTotal NUMERIC(38,6),
    rowguid UNIQUEIDENTIFIER,
    ModifiedDate DATETIME
);


CREATE TABLE bronze.Product
(
    ProductID INT,
    Name NVARCHAR(50),
    ProductNumber NVARCHAR(25),
    MakeFlag BIT,
    FinishedGoodsFlag BIT,
    Color NVARCHAR(15),
    SafetyStockLevel SMALLINT,
    ReorderPoint SMALLINT,
    StandardCost MONEY,
    ListPrice MONEY,
    Size NVARCHAR(5),
    SizeUnitMeasureCode NCHAR(3),
    WeightUnitMeasureCode NCHAR(3),
    Weight DECIMAL(8,2),
    DaysToManufacture INT,
    ProductLine NCHAR(2),
    Class NCHAR(2),
    Style NCHAR(2),
    ProductSubcategoryID INT,
    ProductModelID INT,
    SellStartDate DATETIME,
    SellEndDate DATETIME,
    DiscontinuedDate DATETIME,
    rowguid UNIQUEIDENTIFIER,
    ModifiedDate DATETIME
);

CREATE TABLE bronze.ProductSubcategory
(
    ProductSubcategoryID INT,
    ProductCategoryID INT,
    Name NVARCHAR(50),
    rowguid UNIQUEIDENTIFIER,
    ModifiedDate DATETIME
);



CREATE TABLE bronze.ProductCategory
(
    ProductCategoryID INT,
    Name NVARCHAR(50),
    rowguid UNIQUEIDENTIFIER,
    ModifiedDate DATETIME
);



USE AdventureWorks_DW;
GO

CREATE OR ALTER PROCEDURE bronze.usp_load_bronze
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY

        PRINT '================================';
        PRINT 'Starting Bronze Full Load';
        PRINT '================================';

        BEGIN TRANSACTION;

        -- Step 1: Clear existing Bronze data

        

        TRUNCATE TABLE bronze.SalesOrderHeader;
        TRUNCATE TABLE bronze.SalesOrderDetail;
        TRUNCATE TABLE bronze.Product;
        TRUNCATE TABLE bronze.ProductSubcategory;
        TRUNCATE TABLE bronze.ProductCategory;


        -- Step 2: Load SalesOrderHeader

        

        INSERT INTO bronze.SalesOrderHeader
        SELECT *
        FROM AdventureWorks2025.Sales.SalesOrderHeader;


        -- Step 3: Load SalesOrderDetail

        

        INSERT INTO bronze.SalesOrderDetail
        SELECT *
        FROM AdventureWorks2025.Sales.SalesOrderDetail;


        -- Step 4: Load Product

       

        INSERT INTO bronze.Product
        SELECT *
        FROM AdventureWorks2025.Production.Product;


        -- Step 5: Load ProductSubcategory

        

        INSERT INTO bronze.ProductSubcategory
        SELECT *
        FROM AdventureWorks2025.Production.ProductSubcategory;


        -- Step 6: Load ProductCategory

       

        INSERT INTO bronze.ProductCategory
        SELECT *
        FROM AdventureWorks2025.Production.ProductCategory;


        -- Step 7: Commit Transaction

        COMMIT TRANSACTION;

        PRINT '================================';
        PRINT 'Bronze Full Load Completed!';
        PRINT '================================';

    END TRY

    BEGIN CATCH

        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;

        PRINT 'Bronze Full Load Failed!';

        THROW;

    END CATCH

END;
GO



EXEC bronze.usp_load_bronze;
GO


USE AdventureWorks_DW;
GO

SELECT 'SalesOrderHeader' AS TableName,
       (SELECT COUNT(*)
        FROM AdventureWorks2025.Sales.SalesOrderHeader) AS SourceCount,
       (SELECT COUNT(*)
        FROM bronze.SalesOrderHeader) AS BronzeCount

UNION ALL

SELECT 'SalesOrderDetail',
       (SELECT COUNT(*)
        FROM AdventureWorks2025.Sales.SalesOrderDetail),
       (SELECT COUNT(*)
        FROM bronze.SalesOrderDetail)

UNION ALL

SELECT 'Product',
       (SELECT COUNT(*)
        FROM AdventureWorks2025.Production.Product),
       (SELECT COUNT(*)
        FROM bronze.Product)

UNION ALL

SELECT 'ProductSubcategory',
       (SELECT COUNT(*)
        FROM AdventureWorks2025.Production.ProductSubcategory),
       (SELECT COUNT(*)
        FROM bronze.ProductSubcategory)

UNION ALL

SELECT 'ProductCategory',
       (SELECT COUNT(*)
        FROM AdventureWorks2025.Production.ProductCategory),
       (SELECT COUNT(*)
        FROM bronze.ProductCategory); 
        









CREATE TABLE dbo.etl_watermark
(
    TableName VARCHAR(100) PRIMARY KEY,
    LastModifiedDate DATETIME2
);
GO



INSERT INTO dbo.etl_watermark
(
    TableName,
    LastModifiedDate
)
VALUES
('SalesOrderHeader', '1900-01-01'),
('SalesOrderDetail', '1900-01-01'),
('Product', '1900-01-01'),
('ProductSubcategory', '1900-01-01'),
('ProductCategory', '1900-01-01');
GO



USE AdventureWorks_DW;
GO

CREATE OR ALTER PROCEDURE bronze.usp_Extract_Product
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @lastwatermark DATETIME2;
    DECLARE @newwatermark DATETIME2;

    BEGIN TRY

        BEGIN TRANSACTION;

        -- Step 1: Get Last Watermark

        SELECT @lastwatermark = LastModifiedDate
        FROM dbo.etl_watermark WITH (UPDLOCK, HOLDLOCK)
        WHERE TableName = 'Product';

        IF @lastwatermark IS NULL
            SET @lastwatermark = '1900-01-01';

        -- Step 2: Get New Watermark

        SELECT @newwatermark = MAX(ModifiedDate)
        FROM AdventureWorks2025.Production.Product;

        -- Step 3: Incremental Load using MERGE

        MERGE bronze.Product AS TARGET
        USING
        (
            SELECT *
            FROM AdventureWorks2025.Production.Product
            WHERE ModifiedDate >= @lastwatermark
        ) AS SOURCE

        ON TARGET.ProductID = SOURCE.ProductID

        -- Update existing records

        WHEN MATCHED THEN
            UPDATE SET
                TARGET.Name = SOURCE.Name,
                TARGET.ProductNumber = SOURCE.ProductNumber,
                TARGET.MakeFlag = SOURCE.MakeFlag,
                TARGET.FinishedGoodsFlag = SOURCE.FinishedGoodsFlag,
                TARGET.Color = SOURCE.Color,
                TARGET.SafetyStockLevel = SOURCE.SafetyStockLevel,
                TARGET.ReorderPoint = SOURCE.ReorderPoint,
                TARGET.StandardCost = SOURCE.StandardCost,
                TARGET.ListPrice = SOURCE.ListPrice,
                TARGET.Size = SOURCE.Size,
                TARGET.SizeUnitMeasureCode = SOURCE.SizeUnitMeasureCode,
                TARGET.WeightUnitMeasureCode = SOURCE.WeightUnitMeasureCode,
                TARGET.Weight = SOURCE.Weight,
                TARGET.DaysToManufacture = SOURCE.DaysToManufacture,
                TARGET.ProductLine = SOURCE.ProductLine,
                TARGET.Class = SOURCE.Class,
                TARGET.Style = SOURCE.Style,
                TARGET.ProductSubcategoryID = SOURCE.ProductSubcategoryID,
                TARGET.ProductModelID = SOURCE.ProductModelID,
                TARGET.SellStartDate = SOURCE.SellStartDate,
                TARGET.SellEndDate = SOURCE.SellEndDate,
                TARGET.DiscontinuedDate = SOURCE.DiscontinuedDate,
                TARGET.rowguid = SOURCE.rowguid,
                TARGET.ModifiedDate = SOURCE.ModifiedDate

        -- Insert new records

        WHEN NOT MATCHED BY TARGET THEN
            INSERT
            (
                ProductID,
                Name,
                ProductNumber,
                MakeFlag,
                FinishedGoodsFlag,
                Color,
                SafetyStockLevel,
                ReorderPoint,
                StandardCost,
                ListPrice,
                Size,
                SizeUnitMeasureCode,
                WeightUnitMeasureCode,
                Weight,
                DaysToManufacture,
                ProductLine,
                Class,
                Style,
                ProductSubcategoryID,
                ProductModelID,
                SellStartDate,
                SellEndDate,
                DiscontinuedDate,
                rowguid,
                ModifiedDate
            )
            VALUES
            (
                SOURCE.ProductID,
                SOURCE.Name,
                SOURCE.ProductNumber,
                SOURCE.MakeFlag,
                SOURCE.FinishedGoodsFlag,
                SOURCE.Color,
                SOURCE.SafetyStockLevel,
                SOURCE.ReorderPoint,
                SOURCE.StandardCost,
                SOURCE.ListPrice,
                SOURCE.Size,
                SOURCE.SizeUnitMeasureCode,
                SOURCE.WeightUnitMeasureCode,
                SOURCE.Weight,
                SOURCE.DaysToManufacture,
                SOURCE.ProductLine,
                SOURCE.Class,
                SOURCE.Style,
                SOURCE.ProductSubcategoryID,
                SOURCE.ProductModelID,
                SOURCE.SellStartDate,
                SOURCE.SellEndDate,
                SOURCE.DiscontinuedDate,
                SOURCE.rowguid,
                SOURCE.ModifiedDate
            );

        -- Step 4: Update Watermark after successful load

        UPDATE dbo.etl_watermark
        SET LastModifiedDate =
            CASE
                WHEN @newwatermark > @lastwatermark
                    THEN @newwatermark
                ELSE @lastwatermark
            END
        WHERE TableName = 'Product';

        COMMIT TRANSACTION;

        PRINT 'Product Incremental Load Completed Successfully';

    END TRY

    BEGIN CATCH

        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;

        THROW;

    END CATCH
END;
GO




-----------------------------------

EXEC bronze.usp_Extract_Product;
GO

--------------------------------------
SELECT *
FROM dbo.etl_watermark
WHERE TableName = 'Product';


--check records 

SELECT
    (SELECT COUNT(*)
     FROM AdventureWorks2025.Production.Product) AS SourceCount,

    (SELECT COUNT(*)
     FROM bronze.Product) AS BronzeCount;




--test Idempotency

EXEC bronze.usp_Extract_Product;
GO

EXEC bronze.usp_Extract_Product;
GO
-------------------------
SELECT
    ProductID,
    COUNT(*) AS DuplicateCount
FROM bronze.Product
GROUP BY ProductID
HAVING COUNT(*) > 1;


-- silver layer 

USE AdventureWorks_DW;
GO

SELECT *
INTO silver.SalesOrderHeader
FROM bronze.SalesOrderHeader
WHERE 1 = 0;

SELECT *
INTO silver.SalesOrderDetail
FROM bronze.SalesOrderDetail
WHERE 1 = 0;

SELECT *
INTO silver.Product
FROM bronze.Product
WHERE 1 = 0;

SELECT *
INTO silver.ProductSubcategory
FROM bronze.ProductSubcategory
WHERE 1 = 0;

SELECT *
INTO silver.ProductCategory
FROM bronze.ProductCategory
WHERE 1 = 0;
GO




--load bronze into silver 

USE AdventureWorks_DW;
GO

CREATE OR ALTER PROCEDURE silver.usp_load_silver
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY

        PRINT 'Starting Silver Load...';

        BEGIN TRANSACTION;

        -- =====================================
        -- STEP 1: TRUNCATE SILVER TABLES
        -- =====================================

        TRUNCATE TABLE silver.SalesOrderHeader;
        TRUNCATE TABLE silver.SalesOrderDetail;
        TRUNCATE TABLE silver.Product;
        TRUNCATE TABLE silver.ProductSubcategory;
        TRUNCATE TABLE silver.ProductCategory;


        -- =====================================
        -- STEP 2: LOAD DATA FROM BRONZE
        -- =====================================

        INSERT INTO silver.SalesOrderHeader
        SELECT *
        FROM bronze.SalesOrderHeader;

        INSERT INTO silver.SalesOrderDetail
        SELECT *
        FROM bronze.SalesOrderDetail;

        INSERT INTO silver.Product
        SELECT *
        FROM bronze.Product;

        INSERT INTO silver.ProductSubcategory
        SELECT *
        FROM bronze.ProductSubcategory;

        INSERT INTO silver.ProductCategory
        SELECT *
        FROM bronze.ProductCategory;


        -- =====================================
        -- STEP 3: REMOVE DUPLICATES
        -- =====================================

        -- SalesOrderHeader

        WITH DuplicateRows AS
        (
            SELECT *,
                ROW_NUMBER() OVER
                (
                    PARTITION BY SalesOrderID
                    ORDER BY ModifiedDate DESC, RevisionNumber DESC
                ) AS rn
            FROM silver.SalesOrderHeader
        )
        DELETE FROM DuplicateRows
        WHERE rn > 1;


        -- SalesOrderDetail

        WITH DuplicateRows AS
        (
            SELECT *,
                ROW_NUMBER() OVER
                (
                    PARTITION BY SalesOrderID, SalesOrderDetailID
                    ORDER BY ModifiedDate DESC
                ) AS rn
            FROM silver.SalesOrderDetail
        )
        DELETE FROM DuplicateRows
        WHERE rn > 1;


        -- Product

        WITH DuplicateRows AS
        (
            SELECT *,
                ROW_NUMBER() OVER
                (
                    PARTITION BY ProductID
                    ORDER BY ModifiedDate DESC
                ) AS rn
            FROM silver.Product
        )
        DELETE FROM DuplicateRows
        WHERE rn > 1;


        -- ProductSubcategory

        WITH DuplicateRows AS
        (
            SELECT *,
                ROW_NUMBER() OVER
                (
                    PARTITION BY ProductSubcategoryID
                    ORDER BY ModifiedDate DESC
                ) AS rn
            FROM silver.ProductSubcategory
        )
        DELETE FROM DuplicateRows
        WHERE rn > 1;


        -- ProductCategory

        WITH DuplicateRows AS
        (
            SELECT *,
                ROW_NUMBER() OVER
                (
                    PARTITION BY ProductCategoryID
                    ORDER BY ModifiedDate DESC
                ) AS rn
            FROM silver.ProductCategory
        )
        DELETE FROM DuplicateRows
        WHERE rn > 1;


        -- =====================================
        -- STEP 4: CLEAN TEXT DATA
        -- =====================================

        -- Product

        UPDATE silver.Product
        SET
            Name = NULLIF(TRIM(Name), ''),
            ProductNumber = NULLIF(TRIM(ProductNumber), ''),
            Color = NULLIF(TRIM(Color), ''),
            Size = NULLIF(TRIM(Size), '');


        -- ProductSubcategory

        UPDATE silver.ProductSubcategory
        SET Name = NULLIF(TRIM(Name), '');


        -- ProductCategory

        UPDATE silver.ProductCategory
        SET Name = NULLIF(TRIM(Name), '');


        -- SalesOrderHeader

        UPDATE silver.SalesOrderHeader
        SET
            SalesOrderNumber = NULLIF(TRIM(SalesOrderNumber), ''),
            Comment = NULLIF(TRIM(Comment), '');


        -- SalesOrderDetail

        UPDATE silver.SalesOrderDetail
        SET CarrierTrackingNumber =
            NULLIF(TRIM(CarrierTrackingNumber), '');


        -- =====================================
        -- STEP 5: COMMIT
        -- =====================================

        COMMIT TRANSACTION;

        PRINT 'Silver Load Completed Successfully!';

    END TRY

    BEGIN CATCH

        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;

        PRINT 'Silver Load Failed!';

        THROW;

    END CATCH

END;
GO


EXEC silver.usp_load_silver;
GO


-- validate silver data 

SELECT 'SalesOrderHeader' AS TableName,
       (SELECT COUNT(*) FROM bronze.SalesOrderHeader) AS BronzeCount,
       (SELECT COUNT(*) FROM silver.SalesOrderHeader) AS SilverCount

UNION ALL

SELECT 'SalesOrderDetail',
       (SELECT COUNT(*) FROM bronze.SalesOrderDetail),
       (SELECT COUNT(*) FROM silver.SalesOrderDetail)

UNION ALL

SELECT 'Product',
       (SELECT COUNT(*) FROM bronze.Product),
       (SELECT COUNT(*) FROM silver.Product)

UNION ALL

SELECT 'ProductSubcategory',
       (SELECT COUNT(*) FROM bronze.ProductSubcategory),
       (SELECT COUNT(*) FROM silver.ProductSubcategory)

UNION ALL

SELECT 'ProductCategory',
       (SELECT COUNT(*) FROM bronze.ProductCategory),
       (SELECT COUNT(*) FROM silver.ProductCategory);




-- check Duplicate Products

SELECT ProductID, COUNT(*) AS DuplicateCount
FROM silver.Product
GROUP BY ProductID
HAVING COUNT(*) > 1;


-- check invalid product price 

SELECT *
FROM silver.Product
WHERE ListPrice < 0
   OR StandardCost < 0;


-- check invalid order dates 

SELECT *
FROM silver.SalesOrderHeader
WHERE DueDate < OrderDate
   OR (ShipDate < OrderDate AND ShipDate IS NOT NULL);


-- check null product name 

SELECT *
FROM silver.Product
WHERE Name IS NULL;


CREATE TABLE gold.DimProduct
(
    ProductKey INT IDENTITY(1,1) PRIMARY KEY,
    ProductID INT NOT NULL,
    ProductName NVARCHAR(50),
    ProductNumber NVARCHAR(25),
    Color NVARCHAR(15),
    StandardCost MONEY,
    ListPrice MONEY,
    FinishedGoodsFlag BIT,
    ProductSubcategoryID INT,
    SubcategoryName NVARCHAR(50),
    ProductCategoryID INT,
    CategoryName NVARCHAR(50),

    CONSTRAINT UQ_DimProduct_ProductID
        UNIQUE (ProductID)
);
GO

-----------------------

CREATE TABLE gold.DimDate
(
    DateKey INT PRIMARY KEY,
    FullDate DATE NOT NULL UNIQUE,
    DayNumber TINYINT,
    DayName NVARCHAR(10),
    MonthNumber TINYINT,
    MonthName NVARCHAR(10),
    QuarterNumber TINYINT,
    CalendarYear SMALLINT,
    IsWeekend BIT
);
GO

-------------------------

CREATE TABLE gold.FactSales
(
    SalesLineKey BIGINT IDENTITY(1,1) PRIMARY KEY,

    SalesOrderID INT NOT NULL,
    SalesOrderDetailID INT NOT NULL,

    OrderDateKey INT NOT NULL,
    ProductKey INT NOT NULL,

    OrderQty SMALLINT NOT NULL,
    UnitPrice MONEY NOT NULL,
    UnitPriceDiscount MONEY NOT NULL,

    ExtendedAmount DECIMAL(19,4),
    DiscountAmount DECIMAL(19,4),
    SalesAmount DECIMAL(19,4),

    CONSTRAINT UQ_FactSales_OrderLine
        UNIQUE (SalesOrderID, SalesOrderDetailID),

    CONSTRAINT FK_FactSales_DimDate
        FOREIGN KEY (OrderDateKey)
        REFERENCES gold.DimDate(DateKey),

    CONSTRAINT FK_FactSales_DimProduct
        FOREIGN KEY (ProductKey)
        REFERENCES gold.DimProduct(ProductKey)
);
GO

------------------------------------------
-- load data 

INSERT INTO gold.DimProduct
(
    ProductID,
    ProductName,
    ProductNumber,
    Color,
    StandardCost,
    ListPrice,
    FinishedGoodsFlag,
    ProductSubcategoryID,
    SubcategoryName,
    ProductCategoryID,
    CategoryName
)
SELECT
    p.ProductID,
    p.Name,
    p.ProductNumber,
    p.Color,
    p.StandardCost,
    p.ListPrice,
    p.FinishedGoodsFlag,
    p.ProductSubcategoryID,
    ps.Name,
    pc.ProductCategoryID,
    pc.Name

FROM silver.Product p

LEFT JOIN silver.ProductSubcategory ps
    ON p.ProductSubcategoryID = ps.ProductSubcategoryID

LEFT JOIN silver.ProductCategory pc
    ON ps.ProductCategoryID = pc.ProductCategoryID;
GO


-----------------------------------------
DECLARE @StartDate DATE;
DECLARE @EndDate DATE;

SELECT
    @StartDate = MIN(CAST(OrderDate AS DATE)),
    @EndDate = MAX(CAST(OrderDate AS DATE))
FROM silver.SalesOrderHeader;

;WITH DateSeries AS
(
    SELECT @StartDate AS FullDate

    UNION ALL

    SELECT DATEADD(DAY, 1, FullDate)
    FROM DateSeries
    WHERE FullDate < @EndDate
)

INSERT INTO gold.DimDate
(
    DateKey,
    FullDate,
    DayNumber,
    DayName,
    MonthNumber,
    MonthName,
    QuarterNumber,
    CalendarYear,
    IsWeekend
)
SELECT
    CONVERT(INT, CONVERT(CHAR(8), FullDate, 112)),
    FullDate,
    DAY(FullDate),
    DATENAME(WEEKDAY, FullDate),
    MONTH(FullDate),
    DATENAME(MONTH, FullDate),
    DATEPART(QUARTER, FullDate),
    YEAR(FullDate),

    CASE
        WHEN DATEDIFF(DAY, '19000101', FullDate) % 7 IN (5,6)
            THEN 1
        ELSE 0
    END

FROM DateSeries
OPTION (MAXRECURSION 0);
GO

--------------------------------------------------------
--- gold etl stored procedure

USE AdventureWorks_DW;
GO

CREATE OR ALTER PROCEDURE gold.usp_load_gold
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @StartDate DATE;
    DECLARE @EndDate DATE;

    BEGIN TRY

        BEGIN TRANSACTION;

        PRINT 'Starting Gold Full Load...';

        -- =================================
        -- STEP 1: CLEAR EXISTING GOLD DATA
        -- =================================

        DELETE FROM gold.FactSales;
        DELETE FROM gold.DimProduct;
        DELETE FROM gold.DimDate;


        -- =================================
        -- STEP 2: LOAD DIM PRODUCT
        -- =================================

        PRINT 'Loading DimProduct...';

        INSERT INTO gold.DimProduct
        (
            ProductID,
            ProductName,
            ProductNumber,
            Color,
            StandardCost,
            ListPrice,
            FinishedGoodsFlag,
            ProductSubcategoryID,
            SubcategoryName,
            ProductCategoryID,
            CategoryName
        )
        SELECT
            p.ProductID,
            p.Name,
            p.ProductNumber,
            p.Color,
            p.StandardCost,
            p.ListPrice,
            p.FinishedGoodsFlag,
            p.ProductSubcategoryID,
            ps.Name,
            pc.ProductCategoryID,
            pc.Name

        FROM silver.Product p

        LEFT JOIN silver.ProductSubcategory ps
            ON p.ProductSubcategoryID = ps.ProductSubcategoryID

        LEFT JOIN silver.ProductCategory pc
            ON ps.ProductCategoryID = pc.ProductCategoryID;


        -- =================================
        -- STEP 3: LOAD DIM DATE
        -- =================================

        PRINT 'Loading DimDate...';

        SELECT
            @StartDate = MIN(CAST(OrderDate AS DATE)),
            @EndDate = MAX(CAST(OrderDate AS DATE))
        FROM silver.SalesOrderHeader;

        IF @StartDate IS NULL OR @EndDate IS NULL
            THROW 50001, 'No valid order dates found.', 1;

        ;WITH DateSeries AS
        (
            SELECT @StartDate AS FullDate

            UNION ALL

            SELECT DATEADD(DAY, 1, FullDate)
            FROM DateSeries
            WHERE FullDate < @EndDate
        )

        INSERT INTO gold.DimDate
        (
            DateKey,
            FullDate,
            DayNumber,
            DayName,
            MonthNumber,
            MonthName,
            QuarterNumber,
            CalendarYear,
            IsWeekend
        )
        SELECT
            CONVERT(INT, CONVERT(CHAR(8), FullDate, 112)),
            FullDate,
            DAY(FullDate),
            DATENAME(WEEKDAY, FullDate),
            MONTH(FullDate),
            DATENAME(MONTH, FullDate),
            DATEPART(QUARTER, FullDate),
            YEAR(FullDate),

            CASE
                WHEN DATEDIFF(DAY, '19000101', FullDate) % 7 IN (5,6)
                    THEN 1
                ELSE 0
            END

        FROM DateSeries
        OPTION (MAXRECURSION 0);


        -- =================================
        -- STEP 4: VALIDATE FACT REFERENCES
        -- =================================

        IF EXISTS
        (
            SELECT 1
            FROM silver.SalesOrderDetail d

            LEFT JOIN silver.SalesOrderHeader h
                ON d.SalesOrderID = h.SalesOrderID

            LEFT JOIN gold.DimProduct p
                ON d.ProductID = p.ProductID

            WHERE h.SalesOrderID IS NULL
               OR p.ProductKey IS NULL
               OR h.OrderDate IS NULL
        )
            THROW 50002, 'Invalid Sales Fact references found.', 1;


        -- =================================
        -- STEP 5: LOAD FACT SALES
        -- =================================

        PRINT 'Loading FactSales...';

        INSERT INTO gold.FactSales
        (
            SalesOrderID,
            SalesOrderDetailID,
            OrderDateKey,
            ProductKey,
            OrderQty,
            UnitPrice,
            UnitPriceDiscount,
            ExtendedAmount,
            DiscountAmount,
            SalesAmount
        )

        SELECT
            d.SalesOrderID,
            d.SalesOrderDetailID,

            dd.DateKey,
            p.ProductKey,

            d.OrderQty,
            d.UnitPrice,
            d.UnitPriceDiscount,

            CAST(
                CAST(d.OrderQty AS DECIMAL(19,4))
                * CAST(d.UnitPrice AS DECIMAL(19,4))
                AS DECIMAL(19,4)
            ),

            CAST(
                CAST(d.OrderQty AS DECIMAL(19,4))
                * CAST(d.UnitPrice AS DECIMAL(19,4))
                * CAST(d.UnitPriceDiscount AS DECIMAL(19,4))
                AS DECIMAL(19,4)
            ),

            CAST(d.LineTotal AS DECIMAL(19,4))

        FROM silver.SalesOrderDetail d

        INNER JOIN silver.SalesOrderHeader h
            ON d.SalesOrderID = h.SalesOrderID

        INNER JOIN gold.DimDate dd
            ON CAST(h.OrderDate AS DATE) = dd.FullDate

        INNER JOIN gold.DimProduct p
            ON d.ProductID = p.ProductID;


        -- =================================
        -- STEP 6: COMMIT
        -- =================================

        COMMIT TRANSACTION;

        PRINT '================================';
        PRINT 'Gold Full Load Completed!';
        PRINT '================================';

    END TRY

    BEGIN CATCH

        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;

        PRINT 'Gold Load Failed!';

        THROW;

    END CATCH
END;
GO
-------------------------------------

EXEC gold.usp_load_gold;
GO


------------------
-- check tables count 

SELECT 'DimProduct' AS TableName,
       COUNT(*) AS TotalRows
FROM gold.DimProduct

UNION ALL

SELECT 'DimDate',
       COUNT(*)
FROM gold.DimDate

UNION ALL

SELECT 'FactSales',
       COUNT(*)
FROM gold.FactSales;


--------------------



CREATE OR ALTER PROCEDURE dbo.usp_run_etl
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY

        PRINT 'ETL Pipeline Started';

        PRINT 'Step 1: Loading Bronze';
        EXEC bronze.usp_load_bronze;

        PRINT 'Step 2: Loading Silver';
        EXEC silver.usp_load_silver;

        PRINT 'Step 3: Loading Gold';
        EXEC gold.usp_load_gold;

        PRINT 'ETL Pipeline Completed Successfully';

    END TRY
    BEGIN CATCH

        PRINT 'ETL Pipeline Failed';

        PRINT ERROR_MESSAGE();

        THROW;

    END CATCH
END;
GO

---------------------

EXEC dbo.usp_run_etl;


