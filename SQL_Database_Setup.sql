

/*
=========================================================
 E-COMMERCE ANALYTICS - DATABASE SETUP
 Database: EcommerceAnalytics
 Platform: Microsoft SQL Server (SSMS)

 Purpose:
 1. Create database if it does not exist.
 2. Create six project tables if they do not exist.
 3. Preserve existing tables and data.

 IMPORTANT:
 This script does not import CSV files.
=========================================================
*/

-- 1. Create database if missing
IF DB_ID(N'EcommerceAnalytics') IS NULL
BEGIN
    EXEC(N'CREATE DATABASE EcommerceAnalytics');
END;
GO

USE EcommerceAnalytics;
GO

-- 2. Customers
IF OBJECT_ID(N'dbo.customers', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.customers (
        customer_id NVARCHAR(20) NOT NULL,
        customer_name NVARCHAR(100) NULL,
        gender NVARCHAR(20) NULL,
        age INT NULL,
        city NVARCHAR(100) NULL,
        signup_date DATE NULL,
        customer_segment NVARCHAR(50) NULL,
        state NVARCHAR(100) NULL,
        CONSTRAINT PK_customers PRIMARY KEY (customer_id)
    );
END;
GO

-- 3. Products
IF OBJECT_ID(N'dbo.products', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.products (
        product_id NVARCHAR(20) NOT NULL,
        product_name NVARCHAR(100) NULL,
        category NVARCHAR(50) NULL,
        list_price DECIMAL(18,2) NULL,
        unit_cost DECIMAL(18,2) NULL,
        product_status NVARCHAR(30) NULL,
        CONSTRAINT PK_products PRIMARY KEY (product_id)
    );
END;
GO

-- 4. Orders
IF OBJECT_ID(N'dbo.orders', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.orders (
        order_id NVARCHAR(20) NOT NULL,
        customer_id NVARCHAR(20) NULL,
        order_date DATE NULL,
        order_status NVARCHAR(30) NULL,
        sales_channel NVARCHAR(50) NULL,
        shipping_type NVARCHAR(50) NULL,
        CONSTRAINT PK_orders PRIMARY KEY (order_id)
    );
END;
GO

-- 5. Order Items
IF OBJECT_ID(N'dbo.order_items', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.order_items (
        order_item_id NVARCHAR(20) NOT NULL,
        order_id NVARCHAR(20) NULL,
        product_id NVARCHAR(20) NULL,
        quantity INT NULL,
        unit_price DECIMAL(18,2) NULL,
        discount_pct DECIMAL(5,2) NULL,
        line_revenue DECIMAL(18,2) NULL,
        CONSTRAINT PK_order_items PRIMARY KEY (order_item_id)
    );
END;
GO

-- 6. Payments
IF OBJECT_ID(N'dbo.payments', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.payments (
        payment_id NVARCHAR(20) NOT NULL,
        order_id NVARCHAR(20) NULL,
        payment_date DATE NULL,
        payment_method NVARCHAR(50) NULL,
        payment_status NVARCHAR(30) NULL,
        payment_amount DECIMAL(18,2) NULL,
        CONSTRAINT PK_payments PRIMARY KEY (payment_id)
    );
END;
GO

-- 7. Returns
IF OBJECT_ID(N'dbo.returns', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.returns (
        return_id NVARCHAR(20) NOT NULL,
        order_id NVARCHAR(20) NULL,
        return_date DATE NULL,
        return_reason NVARCHAR(100) NULL,
        refund_status NVARCHAR(30) NULL,
        CONSTRAINT PK_returns PRIMARY KEY (return_id)
    );
END;
GO

-- 8. Verify table creation
SELECT
    TABLE_SCHEMA,
    TABLE_NAME
FROM INFORMATION_SCHEMA.TABLES
WHERE TABLE_TYPE = 'BASE TABLE'
  AND TABLE_SCHEMA = 'dbo'
ORDER BY TABLE_NAME;
GO
