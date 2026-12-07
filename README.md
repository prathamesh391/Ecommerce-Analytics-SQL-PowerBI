# E-commerce Analytics | SQL Server, Python & Power BI

## Project Overview

This project presents an end-to-end e-commerce analytics workflow using Python, Microsoft SQL Server, and Power BI.

The objective is to analyze sales performance, customer purchasing behavior, retention, product performance, and customer segmentation to identify business trends and actionable insights.

The project covers data quality assessment, data cleaning, exploratory data analysis (EDA), SQL-based analysis, and interactive dashboard development.

## Business Objectives

- Analyze sales performance and year-over-year trends.
- Identify sales patterns and seasonality.
- Evaluate product and category performance.
- Measure customer retention and repeat purchasing behavior.
- Segment customers using RFM analysis.
- Identify dormant and at-risk customer groups.
- Develop data-driven recommendations to improve customer retention and business performance.

## Tools & Technologies

- **Python:** Pandas, NumPy, Matplotlib, Seaborn
- **SQL:** Microsoft SQL Server, SQL Server Management Studio (SSMS)
- **Power BI:** DAX, Power Query, Data Visualization
- **Jupyter Notebook:** Data quality assessment, validation, cleaning, and EDA

## Project Workflow

### 1. Data Quality Assessment & Cleaning — Python

- Assessed data quality across six datasets.
- Identified missing values, duplicate records, inconsistent data types, and data quality issues.
- Applied appropriate cleaning and validation techniques.
- Prepared cleaned datasets for further analysis.

### 2. Exploratory Data Analysis — Python

- Analyzed sales trends and customer purchasing behavior.
- Evaluated customer retention across sales channels.
- Investigated product and category performance.
- Performed customer segmentation using RFM analysis.
- Identified dormant customers and purchasing patterns.

### 3. SQL Analysis — Microsoft SQL Server

- Imported six cleaned datasets into SQL Server.
- Performed analytical queries to investigate sales, customer, product, and return performance.
- Created SQL views for customer analytics.
- Used SQL aggregations and analytical logic to generate business insights.
- Analyzed monthly sales performance, seasonality, customer retention, and product profitability.

### 4. Power BI Dashboard Development

Developed an interactive Power BI report consisting of four analytical pages:

- **Sales Performance Dashboard:** Analyzes overall sales performance and key business metrics.
- **Sales Seasonality Analysis:** Examines sales trends and year-over-year performance across time periods.
- **Product Performance Dashboard:** Evaluates product and category-level sales and profitability.
- **Customer Segmentation & Loyalty:** Analyzes customer segments, purchasing behavior, and retention patterns.

## Power BI Dashboard Preview


### 1. Sales Performance Dashboard

![Sales Performance Dashboard](power_bi/sales_performance%20%282%29.png)

### 2. Sales Seasonality Analysis

![Sales Seasonality Analysis](power_bi/Sales_Seasonality2.png)

### 3. Product Performance Dashboard

![Product Performance Dashboard](power_bi/Product_performance2.png)

### 4. Customer Segmentation & Loyalty

![Customer Segmentation & Loyalty](power_bi/Customer_Segment_%26_Loyalty2.png)

**Interactive Power BI Report:** [Download Sales Trend Dashboard.pbix](power_bi/sales_trend_dashboard/Sales%20Trend%20Dashboard.pbix)

## Key Business Findings

### Sales Performance

- Delivered revenue increased by **6.24%** from January–October 2025 to January–October 2026.
- Full-year delivered revenue declined by approximately **5.98%** in 2025 compared with 2024.

### Customer Retention

Repeat customer rates varied across sales channels:

| Sales Channel | Repeat Customer Rate |
|---|---:|
| Website | 53.03% |
| Mobile App | 50.47% |
| Marketplace | 30.34% |

Marketplace had the lowest observed repeat customer rate, indicating a potential customer retention challenge.

### Marketplace Customer Analysis

Among 567 Marketplace customers:

- 61 were classified as Active (10.76%).
- 55 were classified as At Risk (9.70%).
- 451 were classified as Dormant (79.54%).

Dormant customer analysis identified:

- 329 one-time buyers (72.95%).
- 121 repeat buyers (26.83%).
- One customer with incomplete revenue data.

Among dormant Marketplace customers:

- High-spending repeat buyers contributed approximately **₹62.21 lakh** in observed revenue.
- High-spending one-time buyers contributed approximately **₹54.22 lakh** in observed revenue.

### Product Performance

- T-Shirt generated the highest estimated gross profit at approximately **₹33.13 lakh**.
- Fashion contributed **25.15%** of delivered revenue.
- Sports recorded an estimated gross margin of **42.76%**.

## Business Recommendations

1. **Improve Marketplace Retention:** Investigate the reasons behind low repeat purchasing and develop targeted retention campaigns.
2. **Prioritize High-Spending One-Time Buyers:** Encourage a second purchase through relevant product recommendations, personalized offers, and follow-up campaigns.
3. **Retain High-Spending Repeat Buyers:** Use loyalty initiatives and personalized engagement to protect valuable customer relationships.
4. **Improve Customer Experience:** Investigate Marketplace returns, delivery issues, and product-related complaints to identify potential barriers to repeat purchases.
5. **Monitor Product Profitability:** Evaluate products using both revenue and estimated gross profit rather than sales volume alone.

## Analytical Definitions & Limitations

- **Delivered Sales Revenue:** Calculated using `line_revenue` from delivered order items. Cancelled and other non-delivered orders are excluded. Shipping, taxes, refunds, and accounting adjustments are not included in this revenue measure.
- **Repeat Customer Rate:** The percentage of customers with more than one observed delivered order within the analyzed data. Customers may appear in more than one sales channel, so channel-level customer counts are not mutually exclusive.
- **Dormant Customers:** Customers whose last delivered purchase was more than 180 days before the dataset's observation date. This is a descriptive classification, not a predictive churn model.
- **RFM Segmentation:** A heuristic segmentation approach based on recency, frequency, and monetary value. Segment thresholds are analytical rules, not statistically trained predictions.
- **Estimated Gross Profit:** Calculated as line revenue minus estimated product cost using the available product unit cost. This is an estimate, not audited historical profit.
- **AOV (Average Order Value):** Available revenue per delivered order and complete-order AOV are reported separately. Orders with missing revenue lines are excluded from complete-order AOV calculations.
- **Data Limitations:** Missing or incomplete records may affect certain customer-level calculations. Missing revenue is not automatically treated as zero.

## Database Setup & Execution

The SQL scripts use Microsoft SQL Server and are intended to run against a database named `EcommerceAnalytics`.

### Step 1: Create the Database and Tables

Execute `SQL_Database_Setup.sql` in SSMS.

This script creates the database and the six required tables.

### Step 2: Import the Cleaned Datasets

Import the six CSV files from the `Cleanded_Datasets` folder into their corresponding SQL Server tables:

| CSV file | SQL Server table |
|---|---|
| customers.csv | customers |
| products.csv | products |
| orders.csv | orders |
| order_items.csv | order_items |
| payments.csv | payments |
| returns.csv | returns |

### Step 3: Verify the Imported Data

Verify that the imported row counts match the expected dataset dimensions:

| Table | Expected rows |
|---|---:|
| customers | 1,200 |
| products | 25 |
| orders | 5,200 |
| order_items | 8,584 |
| payments | 5,200 |
| returns | 470 |

### Step 4: Execute the SQL Analysis

Open and execute `EcommerceAnalytics_All_Queries_Corrected.sql`.

The script contains the consolidated analytical queries for the project.

The separate `vw.customerAnalytics.sql` file contains the customer analytics view definitions.

### Step 5: Open the Power BI Report

Open `Sales Trend Dashboard.pbix` and refresh the report after configuring the SQL Server connection to the `EcommerceAnalytics` database.

## Repository Structure

```text
Ecommerce-Analytics-SQL-PowerBI/
│
├── Ecommerce_Analytics_Raw_&_Cleaned_datasets/
│   ├── customers.csv
│   ├── order_items.csv
│   ├── orders.csv
│   ├── payments.csv
│   ├── products.csv
│   ├── returns.csv
│   └── Cleanded_Datasets/
│       ├── customers.csv
│       ├── order_items.csv
│       ├── orders.csv
│       ├── payments.csv
│       ├── products.csv
│       └── returns.csv
│
├── power_bi/
│   ├── sales_performance (2).png
│   ├── Sales_Seasonality2.png
│   ├── Product_performance2.png
│   ├── Customer_Segment_&_Loyalty2.png
│   └── sales_trend_dashboard/
│       └── Sales Trend Dashboard.pbix
│
├── Data Quality Assessment and Data Validation.ipynb
├── SQL_Database_Setup.sql
├── EcommerceAnalytics_All_Queries_Corrected.sql
├── vw.customerAnalytics.sql
└── README.md
```

## Conclusion

This project demonstrates an end-to-end data analytics workflow, combining Python-based data preparation and exploratory analysis, SQL Server querying and analytical views, and Power BI dashboard development.

The analysis highlights sales trends, product performance, and customer retention challenges, particularly within the Marketplace channel. These findings provide a foundation for targeted retention strategies and more informed business decisions.

The project also demonstrates practical experience in data cleaning, data validation, relational database analysis, SQL query development, business intelligence reporting, and communicating data-driven recommendations.
