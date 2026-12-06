# Ecommerce-Analytics-SQL-PowerBI
# E-commerce Analytics Project | Python, SQL Server & Power BI

## Project Overview

This project focuses on analyzing e-commerce business data to identify sales trends, product performance, customer purchasing behaviour and customer retention opportunities.

The project follows an end-to-end data analytics workflow, starting with data cleaning and exploratory data analysis in Python, followed by data validation and querying in Microsoft SQL Server (SSMS), and finally building interactive dashboards in Power BI.

## Business Objectives

- Analyze overall sales performance and revenue trends.
- Identify seasonal patterns in sales.
- Evaluate product and category performance.
- Understand customer purchasing behaviour and segmentation.
- Measure customer retention across sales channels.
- Identify dormant Marketplace customers and potential reactivation opportunities.
- Generate actionable business recommendations.

## Tools & Technologies

- **Python:** Pandas, NumPy, Matplotlib, Seaborn
- **SQL:** Microsoft SQL Server (SSMS)
- **Power BI:** DAX, Data Visualization, Dashboard Development
- **Excel:** Data inspection and validation

## Project Workflow

### 1. Data Cleaning & Preparation – Python

- Inspected datasets for missing values and duplicate records.
- Handled missing values using appropriate data-cleaning techniques.
- Standardized data types and formats.
- Validated cleaned datasets before exporting them for SQL analysis.

### 2. Exploratory Data Analysis – Python

- Analyzed sales and revenue trends.
- Evaluated customer purchasing patterns.
- Investigated product and category performance.
- Analyzed customer retention across sales channels.
- Performed customer segmentation using RFM analysis.

### 3. SQL Analysis – Microsoft SQL Server

- Imported cleaned datasets into SQL Server.
- Validated table structures, record counts and data consistency.
- Created SQL queries and analytical views.
- Analyzed sales performance, customer retention and Marketplace customer behaviour.
- Identified dormant customers and segmented them based on spending and purchase frequency.

### 4. Power BI Dashboard Development

Developed four interactive dashboard pages:

1. **Sales Performance Dashboard** – Analyzes revenue, orders and overall sales performance.
2. **Sales Seasonality Analysis** – Examines sales trends and seasonal patterns.
3. **Product Performance Dashboard** – Evaluates product and category performance.
4. **Customer Segmentation & Loyalty** – Analyzes customer segments, retention and dormant Marketplace customers.

## Key Business Findings

### Sales Performance
- Delivered revenue increased by 6.24% in January–October 2026 compared with the same period in 2025.
- Full-year revenue decreased by approximately 5.98% from 2024 to 2025.

### Customer Retention
- Website repeat customer rate: 53.03%.
- Mobile App repeat customer rate: 50.47%.
- Marketplace repeat customer rate: 30.34%.

Marketplace had the lowest repeat customer rate among the three channels.

### Marketplace Customer Analysis
- Total Marketplace customers: 567.
- Dormant customers: 451 (79.54%).
- Dormant one-time buyers: 329 (72.95% of dormant customers).
- Dormant repeat buyers: 121 (26.83% of dormant customers).

### Dormant Customer Revenue Contribution
- High-Spending Repeat Buyers: approximately ₹62.21 lakh.
- High-Spending One-Time Buyers: approximately ₹54.22 lakh.

These customer groups represent potential opportunities for targeted reactivation and retention strategies.

## Business Recommendations

- Prioritize high-spending dormant customers for targeted win-back campaigns.
- Encourage high-spending one-time buyers to make a second purchase through relevant product recommendations.
- Investigate Marketplace customer purchasing behaviour to understand potential retention issues.
- Monitor reactivation rate, incremental revenue and 90-day retention to evaluate campaign effectiveness.

## Important Analytical Definitions & Limitations

- Delivered sales revenue is calculated using delivered order items and excludes non-delivered orders.
- Dormant customers are defined as customers with more than 180 days since their last delivered purchase, measured relative to the dataset observation date.
- Customer segmentation thresholds are rule-based and descriptive, not predictive churn classifications.
- Estimated gross profit uses current product unit costs and should not be interpreted as audited historical profit.
- Customers may purchase through multiple sales channels; channel-level customer counts are not necessarily mutually exclusive.
- Revenue contribution is based on complete recorded revenue. Missing revenue is not treated as zero.

## Project Structure

```text
Ecommerce-Analytics-SQL-PowerBI/
│
├── Python/
│   ├── Data_Cleaning/
│   └── Exploratory_Data_Analysis/
│
├── SQL/
│   ├── EcommerceAnalytics_All_Queries_Corrected.sql
│   └── SQL_Views/
│
├── PowerBI/
│   ├── Ecommerce_Analytics_Dashboard.pbix
│   └── Dashboard_Screenshots/
│
├── Dataset/
│
└── README.md
```

*Note: The folder structure above is the planned organization. Update filenames and folders to match the actual uploaded files.*

## Conclusion

This project demonstrates an end-to-end data analytics workflow using Python, Microsoft SQL Server and Power BI. It converts raw e-commerce data into meaningful business insights, helping identify sales
