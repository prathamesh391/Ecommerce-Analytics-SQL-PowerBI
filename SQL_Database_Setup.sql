
/*
    E-COMMERCE ANALYTICS - DATABASE SETUP
    Database: EcommerceAnalytics
    Platform: Microsoft SQL Server (SSMS)

    Purpose:
    Create the database and six tables
    for the e-commerce analytics project.
*/

-- 1. Create database if it does not exist
IF DB_ID('EcommerceAnalytics') IS NULL
BEGIN
    EXEC('CREATE DATABASE EcommerceAnalytics');
END;
GO

USE EcommerceAnalytics;
GO

-- 2. Customers table
CREATE TABLE dbo.customers (
    customer_id NVARCHAR(20) NOT NULL PRIMARY KEY,
    customer_name NVARCHAR(100) NULL,
    gender NVARCHAR(20) NULL,
    age INT NULL,
    city NVARCHAR(100) NULL,
    signup_date DATE NULL,
    customer_segment NVARCHAR(50) NULL,
    state NVARCHAR(100) NULL
);
GO

-- 3. Products table
CREATE TABLE dbo.products (
    product_id NVARCHAR(20) NOT NULL PRIMARY KEY,
    product_name NVARCHAR(100) NULL,
    category NVARCHAR(50) NULL,
    list_price DECIMAL(18,2) NULL,
    unit_cost DECIMAL(18,2) NULL,
    product_status NVARCHAR(30) NULL
);
GO

-- 4. Orders table
CREATE TABLE dbo.orders (
    order_id NVARCHAR(20) NOT NULL PRIMARY KEY,
    customer_id NVARCHAR(20) NULL,
    order_date DATE NULL,
    order_status NVARCHAR(30) NULL,
    sales_channel NVARCHAR(50) NULL,
    shipping_type NVARCHAR(50) NULL
);
GO

-- 5. Order Items table
CREATE TABLE dbo.order_items (
    order_item_id NVARCHAR(20) NOT NULL PRIMARY KEY,
    order_id NVARCHAR(20) NULL,
    product_id NVARCHAR(20) NULL,
    quantity INT NULL,
    unit_price DECIMAL(18,2) NULL,
    discount_pct DECIMAL(5,2) NULL,
    line_revenue DECIMAL(18,2) NULL
);
GO

-- 6. Payments table
CREATE TABLE dbo.payments (
    payment_id NVARCHAR(20) NOT NULL PRIMARY KEY,
    order_id NVARCHAR(20) NULL,
    payment_date DATE NULL,
    payment_method NVARCHAR(50) NULL,
    payment_status NVARCHAR(30) NULL,
    payment_amount DECIMAL(18,2) NULL
);
GO

-- 7. Returns table
CREATE TABLE dbo.returns (
    return_id NVARCHAR(20) NOT NULL PRIMARY KEY,
    order_id NVARCHAR(20) NULL,
    return_date DATE NULL,
    return_reason NVARCHAR(100) NULL,
    refund_status NVARCHAR(30) NULL
);
GO
