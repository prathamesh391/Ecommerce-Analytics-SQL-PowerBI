/*=====================================================================
  ECOMMERCE ANALYTICS - SQL ANALYSIS COLLECTION
  Database: EcommerceAnalytics
  Platform: Microsoft SQL Server (SSMS)

=====================================================================*/

USE EcommerceAnalytics_Test;
GO
/*=====================================================================
  01. SALES CHANNEL PERFORMANCE
  Questions:
  - Which channel generates the highest delivered revenue?
  - Is performance driven more by order volume or AOV?
  - How many revenue lines / orders have missing revenue?
=====================================================================*/
;WITH delivered_order_level AS
(
    SELECT
        o.sales_channel,
        o.order_id,
        SUM(oi.line_revenue) AS available_order_revenue,
        SUM(CASE WHEN oi.line_revenue IS NULL THEN 1 ELSE 0 END)
            AS missing_revenue_lines
    FROM dbo.orders AS o
    INNER JOIN dbo.order_items AS oi
        ON o.order_id = oi.order_id
    WHERE o.order_status = 'Delivered'
    GROUP BY
        o.sales_channel,
        o.order_id
)
SELECT
    sales_channel,
    COUNT(*) AS total_delivered_orders,
    SUM(available_order_revenue) AS delivered_revenue_available,
    CAST(
        1.0 * SUM(available_order_revenue) / NULLIF(COUNT(*), 0)
        AS DECIMAL(18,2)
    ) AS available_revenue_per_order,
    SUM(missing_revenue_lines) AS missing_revenue_lines,
    SUM(CASE WHEN missing_revenue_lines > 0 THEN 1 ELSE 0 END)
        AS orders_with_missing_revenue,
    COUNT(CASE WHEN missing_revenue_lines = 0 THEN 1 END)
        AS complete_revenue_orders,
    CAST(
        AVG(CASE WHEN missing_revenue_lines = 0
                 THEN available_order_revenue END)
        AS DECIMAL(18,2)
    ) AS complete_order_aov
FROM delivered_order_level
GROUP BY sales_channel
ORDER BY delivered_revenue_available DESC;
GO

/*=====================================================================
  02. CUSTOMER RETENTION BY CHANNEL
  Metrics: distinct customers, one-time customers, repeat customers,
           repeat-customer rate.
=====================================================================*/
;WITH customer_orders AS
(
    SELECT
        sales_channel,
        customer_id,
        COUNT(DISTINCT order_id) AS total_orders
    FROM dbo.orders
    WHERE order_status = 'Delivered'
      AND customer_id IS NOT NULL
    GROUP BY
        sales_channel,
        customer_id
)
SELECT
    sales_channel,
    COUNT(*) AS total_customers,
    SUM(CASE WHEN total_orders = 1 THEN 1 ELSE 0 END)
        AS one_time_customers,
    SUM(CASE WHEN total_orders > 1 THEN 1 ELSE 0 END)
        AS repeat_customers,
    ROUND(
        100.0 * SUM(CASE WHEN total_orders > 1 THEN 1 ELSE 0 END)
        / NULLIF(COUNT(*), 0),
        2
    ) AS repeat_customer_rate
FROM customer_orders
GROUP BY sales_channel
ORDER BY repeat_customer_rate DESC;
GO

/*=====================================================================
  03. MARKETPLACE ONE-TIME CUSTOMERS
  One row per Marketplace customer with exactly one delivered order.
=====================================================================*/
DECLARE @observation_date_marketplace_one_time DATE;

SELECT
    @observation_date_marketplace_one_time = MAX(order_date)
FROM dbo.orders
WHERE order_status = 'Delivered';

;WITH marketplace_customers AS
(
    SELECT
        customer_id,
        COUNT(DISTINCT order_id) AS delivered_orders,
        MAX(order_date) AS last_delivered_date
    FROM dbo.orders
    WHERE sales_channel = 'Marketplace'
      AND order_status = 'Delivered'
      AND customer_id IS NOT NULL
    GROUP BY customer_id
    HAVING COUNT(DISTINCT order_id) = 1
)
SELECT
    customer_id,
    delivered_orders,
    last_delivered_date,
    DATEDIFF(
        DAY,
        last_delivered_date,
        @observation_date_marketplace_one_time
    ) AS days_since_last_purchase,
    COUNT(*) OVER () AS total_one_time_customers
FROM marketplace_customers
ORDER BY days_since_last_purchase DESC;
GO

/*=====================================================================
  04. MARKETPLACE CUSTOMER RECENCY SEGMENTATION
  Active: 0-90 days; At Risk: 91-180 days; Dormant: >180 days.
=====================================================================*/
DECLARE @observation_date_recency DATE;

SELECT
    @observation_date_recency = MAX(order_date)
FROM dbo.orders
WHERE order_status = 'Delivered';

;WITH last_delivered AS
(
    SELECT
        customer_id,
        MAX(order_date) AS last_purchase_date
    FROM dbo.orders
    WHERE order_status = 'Delivered'
      AND sales_channel = 'Marketplace'
      AND customer_id IS NOT NULL
    GROUP BY customer_id
),
customer_recency AS
(
    SELECT
        customer_id,
        last_purchase_date,
        DATEDIFF(DAY, last_purchase_date, @observation_date_recency)
            AS days_since_last_purchase
    FROM last_delivered
),
customer_segments AS
(
    SELECT
        customer_id,
        CASE
            WHEN days_since_last_purchase BETWEEN 0 AND 90
                THEN 'Active'
            WHEN days_since_last_purchase BETWEEN 91 AND 180
                THEN 'At Risk'
            ELSE 'Dormant'
        END AS customer_segment
    FROM customer_recency
)
SELECT
    customer_segment,
    COUNT(*) AS total_customers
FROM customer_segments
GROUP BY customer_segment
ORDER BY
    CASE customer_segment
        WHEN 'Active' THEN 1
        WHEN 'At Risk' THEN 2
        WHEN 'Dormant' THEN 3
    END;
GO

/*=====================================================================
  05A. DORMANT MARKETPLACE CUSTOMER-LEVEL METRICS
  One row per dormant Marketplace customer.
=====================================================================*/
DECLARE @observation_date_dormant_detail DATE;

SELECT
    @observation_date_dormant_detail = MAX(order_date)
FROM dbo.orders
WHERE order_status = 'Delivered';

;WITH dormant_customer_metrics AS
(
    SELECT
        o.customer_id,
        COUNT(DISTINCT o.order_id) AS purchase_frequency,
        SUM(oi.line_revenue) AS total_available_revenue,
        SUM(CASE WHEN oi.line_revenue IS NULL THEN 1 ELSE 0 END)
            AS missing_revenue_lines,
        MAX(o.order_date) AS last_delivered_purchase_date
    FROM dbo.orders AS o
    INNER JOIN dbo.order_items AS oi
        ON o.order_id = oi.order_id
    WHERE o.sales_channel = 'Marketplace'
      AND o.order_status = 'Delivered'
      AND o.customer_id IS NOT NULL
    GROUP BY o.customer_id
    HAVING MAX(o.order_date) <
           DATEADD(DAY, -180, @observation_date_dormant_detail)
)
SELECT
    customer_id,
    purchase_frequency,
    total_available_revenue,
    missing_revenue_lines,
    last_delivered_purchase_date,
    DATEDIFF(
        DAY,
        last_delivered_purchase_date,
        @observation_date_dormant_detail
    ) AS days_since_last_purchase
FROM dormant_customer_metrics
ORDER BY days_since_last_purchase DESC;
GO

/*=====================================================================
  05B. DORMANT MARKETPLACE CUSTOMER SPENDING / FREQUENCY SEGMENTATION
  Spending median is calculated only among customers with complete
  revenue data. Customers with missing revenue are labelled separately.
=====================================================================*/
DECLARE @observation_date_dormant_segments DATE;

SELECT
    @observation_date_dormant_segments = MAX(order_date)
FROM dbo.orders
WHERE order_status = 'Delivered';

;WITH customer_metrics AS
(
    SELECT
        o.customer_id,
        COUNT(DISTINCT o.order_id) AS purchase_frequency,
        SUM(oi.line_revenue) AS total_available_revenue,
        SUM(CASE WHEN oi.line_revenue IS NULL THEN 1 ELSE 0 END)
            AS missing_revenue_lines,
        MAX(o.order_date) AS last_delivered_purchase_date
    FROM dbo.orders AS o
    INNER JOIN dbo.order_items AS oi
        ON o.order_id = oi.order_id
    WHERE o.sales_channel = 'Marketplace'
      AND o.order_status = 'Delivered'
      AND o.customer_id IS NOT NULL
    GROUP BY o.customer_id
    HAVING MAX(o.order_date) <
           DATEADD(DAY, -180, @observation_date_dormant_segments)
),
complete_revenue_customers AS
(
    SELECT
        customer_id,
        purchase_frequency,
        total_available_revenue,
        missing_revenue_lines,
        PERCENTILE_CONT(0.5) WITHIN GROUP
            (ORDER BY total_available_revenue) OVER () AS median_spending
    FROM customer_metrics
    WHERE missing_revenue_lines = 0
),
customer_segmentation AS
(
    SELECT
        cm.customer_id,
        cm.purchase_frequency,
        cm.total_available_revenue,
        cm.missing_revenue_lines,
        crc.median_spending,
        CASE
            WHEN cm.missing_revenue_lines > 0 THEN 'Incomplete Data'
            WHEN cm.total_available_revenue > crc.median_spending
                THEN 'High Spender'
            ELSE 'Low Spender'
        END AS spending_segment,
        CASE
            WHEN cm.purchase_frequency = 1 THEN 'One-time Buyer'
            WHEN cm.purchase_frequency >= 2 THEN 'Repeat Buyer'
        END AS frequency_segment,
        CASE
            WHEN cm.missing_revenue_lines > 0 THEN 'Incomplete Data'
            WHEN cm.total_available_revenue > crc.median_spending
                 AND cm.purchase_frequency >= 2
                THEN 'High-Spending Repeat Buyer'
            WHEN cm.total_available_revenue <= crc.median_spending
                 AND cm.purchase_frequency >= 2
                THEN 'Low-Spending Repeat Buyer'
            WHEN cm.total_available_revenue > crc.median_spending
                 AND cm.purchase_frequency = 1
                THEN 'High-Spending One-time Buyer'
            WHEN cm.total_available_revenue <= crc.median_spending
                 AND cm.purchase_frequency = 1
                THEN 'Low-Spending One-time Buyer'
            ELSE 'Review Required'
        END AS combined_segment
    FROM customer_metrics AS cm
    LEFT JOIN complete_revenue_customers AS crc
        ON cm.customer_id = crc.customer_id
)
SELECT
    combined_segment,
    COUNT(*) AS customer_count,
    ROUND(
        100.0 * COUNT(*) / NULLIF(SUM(COUNT(*)) OVER (), 0),
        2
    ) AS segment_percentage
FROM customer_segmentation
GROUP BY combined_segment
ORDER BY customer_count DESC;
GO

/*=====================================================================
  06. REVENUE CONTRIBUTION BY DORMANT CUSTOMER SEGMENT
  Revenue is available revenue; complete-revenue customer counts and
  averages are reported separately to make data completeness visible.
=====================================================================*/
DECLARE @observation_date_segment_revenue DATE;

SELECT
    @observation_date_segment_revenue = MAX(order_date)
FROM dbo.orders
WHERE order_status = 'Delivered';

;WITH customer_metrics AS
(
    SELECT
        o.customer_id,
        COUNT(DISTINCT o.order_id) AS purchase_frequency,
        SUM(oi.line_revenue) AS total_available_revenue,
        SUM(CASE WHEN oi.line_revenue IS NULL THEN 1 ELSE 0 END)
            AS missing_revenue_lines,
        MAX(o.order_date) AS last_delivered_purchase_date
    FROM dbo.orders AS o
    INNER JOIN dbo.order_items AS oi
        ON o.order_id = oi.order_id
    WHERE o.sales_channel = 'Marketplace'
      AND o.order_status = 'Delivered'
      AND o.customer_id IS NOT NULL
    GROUP BY o.customer_id
    HAVING MAX(o.order_date) <
           DATEADD(DAY, -180, @observation_date_segment_revenue)
),
complete_revenue_customers AS
(
    SELECT
        customer_id,
        total_available_revenue,
        PERCENTILE_CONT(0.5) WITHIN GROUP
            (ORDER BY total_available_revenue) OVER () AS median_spending
    FROM customer_metrics
    WHERE missing_revenue_lines = 0
),
customer_segmentation AS
(
    SELECT
        cm.customer_id,
        cm.purchase_frequency,
        cm.total_available_revenue,
        cm.missing_revenue_lines,
        crc.median_spending,
        CASE
            WHEN cm.missing_revenue_lines > 0 THEN 'Incomplete Data'
            WHEN cm.total_available_revenue > crc.median_spending
                THEN 'High Spender'
            ELSE 'Low Spender'
        END AS spending_segment,
        CASE
            WHEN cm.purchase_frequency = 1 THEN 'One-time Buyer'
            WHEN cm.purchase_frequency >= 2 THEN 'Repeat Buyer'
        END AS frequency_segment,
        CASE
            WHEN cm.missing_revenue_lines > 0 THEN 'Incomplete Data'
            WHEN cm.total_available_revenue > crc.median_spending
                 AND cm.purchase_frequency >= 2
                THEN 'High-Spending Repeat Buyer'
            WHEN cm.total_available_revenue <= crc.median_spending
                 AND cm.purchase_frequency >= 2
                THEN 'Low-Spending Repeat Buyer'
            WHEN cm.total_available_revenue > crc.median_spending
                 AND cm.purchase_frequency = 1
                THEN 'High-Spending One-time Buyer'
            WHEN cm.total_available_revenue <= crc.median_spending
                 AND cm.purchase_frequency = 1
                THEN 'Low-Spending One-time Buyer'
            ELSE 'Review Required'
        END AS combined_segment
    FROM customer_metrics AS cm
    LEFT JOIN complete_revenue_customers AS crc
        ON cm.customer_id = crc.customer_id
)
SELECT
    combined_segment,
    COUNT(*) AS total_customers,
    COUNT(CASE WHEN missing_revenue_lines = 0 THEN 1 END)
        AS customers_with_complete_revenue,
    SUM(CASE WHEN missing_revenue_lines = 0
             THEN total_available_revenue END)
        AS total_complete_revenue,
    SUM(total_available_revenue) AS total_available_revenue,
    ROUND(
        AVG(CASE WHEN missing_revenue_lines = 0
                 THEN total_available_revenue END),
        2
    ) AS average_revenue_per_complete_customer,
    SUM(purchase_frequency) AS total_purchase_frequency
FROM customer_segmentation
GROUP BY combined_segment
ORDER BY total_available_revenue DESC;
GO

/*=====================================================================
  07. PRODUCT CATEGORY PROFITABILITY
  Estimated COGS / gross profit use product master unit_cost.
  Comparable revenue and comparable COGS use the same complete lines.
=====================================================================*/
SELECT
    p.category,
    COUNT(*) AS total_order_item_lines,
    SUM(oi.line_revenue) AS total_delivered_revenue,

    -- COGS where quantity and unit cost are available
    SUM(
        CASE
            WHEN oi.quantity IS NOT NULL AND p.unit_cost IS NOT NULL
            THEN oi.quantity * p.unit_cost
        END
    ) AS estimated_cogs,

    -- Financially comparable revenue
    SUM(
        CASE
            WHEN oi.line_revenue IS NOT NULL
             AND oi.quantity IS NOT NULL
             AND p.unit_cost IS NOT NULL
            THEN oi.line_revenue
        END
    ) AS comparable_revenue,

    -- COGS from the same complete financial records
    SUM(
        CASE
            WHEN oi.line_revenue IS NOT NULL
             AND oi.quantity IS NOT NULL
             AND p.unit_cost IS NOT NULL
            THEN oi.quantity * p.unit_cost
        END
    ) AS comparable_cogs,

    -- Estimated gross profit
    SUM(
        CASE
            WHEN oi.line_revenue IS NOT NULL
             AND oi.quantity IS NOT NULL
             AND p.unit_cost IS NOT NULL
            THEN oi.line_revenue - (oi.quantity * p.unit_cost)
        END
    ) AS estimated_gross_profit,

    -- Estimated gross profit margin
    ROUND(
        100.0 * SUM(
            CASE
                WHEN oi.line_revenue IS NOT NULL
                 AND oi.quantity IS NOT NULL
                 AND p.unit_cost IS NOT NULL
                THEN oi.line_revenue - (oi.quantity * p.unit_cost)
            END
        )
        / NULLIF(
            SUM(
                CASE
                    WHEN oi.line_revenue IS NOT NULL
                     AND oi.quantity IS NOT NULL
                     AND p.unit_cost IS NOT NULL
                    THEN oi.line_revenue
                END
            ),
            0
        ),
        2
    ) AS estimated_gross_profit_pct,

    -- Data quality
    SUM(CASE WHEN oi.line_revenue IS NULL THEN 1 ELSE 0 END)
        AS missing_line_revenue,
    SUM(CASE WHEN oi.quantity IS NULL THEN 1 ELSE 0 END)
        AS missing_quantity

FROM dbo.orders AS o
INNER JOIN dbo.order_items AS oi
    ON o.order_id = oi.order_id
INNER JOIN dbo.products AS p
    ON oi.product_id = p.product_id
WHERE o.order_status = 'Delivered'
  AND p.category IS NOT NULL
GROUP BY p.category
ORDER BY total_delivered_revenue DESC;
GO

/*=====================================================================
  08. PRODUCT CATEGORY MONTHLY SALES TRENDS
  Note: LAG compares with the previous available category-month row.
  For strict calendar MoM, first build a complete category-month grid.
=====================================================================*/
;WITH monthly_category_sales AS
(
    SELECT
        DATEFROMPARTS(YEAR(o.order_date), MONTH(o.order_date), 1)
            AS sales_month,
        p.category,
        SUM(oi.quantity) AS total_units_sold,
        SUM(oi.line_revenue) AS total_delivered_revenue
    FROM dbo.orders AS o
    INNER JOIN dbo.order_items AS oi
        ON o.order_id = oi.order_id
    INNER JOIN dbo.products AS p
        ON oi.product_id = p.product_id
    WHERE o.order_status = 'Delivered'
      AND p.category IS NOT NULL
    GROUP BY
        DATEFROMPARTS(YEAR(o.order_date), MONTH(o.order_date), 1),
        p.category
),
previous_months AS
(
    SELECT
        category,
        sales_month,
        total_units_sold,
        total_delivered_revenue,
        LAG(total_units_sold) OVER (
            PARTITION BY category ORDER BY sales_month
        ) AS previous_month_units,
        LAG(total_delivered_revenue) OVER (
            PARTITION BY category ORDER BY sales_month
        ) AS previous_month_revenue
    FROM monthly_category_sales
),
monthly_growth AS
(
    SELECT
        category,
        sales_month,
        total_units_sold,
        total_delivered_revenue,
        previous_month_units,
        previous_month_revenue,
        ROUND(
            100.0 * (total_units_sold - previous_month_units)
            / NULLIF(previous_month_units, 0),
            2
        ) AS unit_growth_pct,
        ROUND(
            100.0 * (total_delivered_revenue - previous_month_revenue)
            / NULLIF(previous_month_revenue, 0),
            2
        ) AS mom_revenue_growth
    FROM previous_months
),
category_trends AS
(
    SELECT
        category,
        SUM(CASE WHEN unit_growth_pct < 0 THEN 1 ELSE 0 END)
            AS declining_months,
        SUM(CASE WHEN unit_growth_pct > 0 THEN 1 ELSE 0 END)
            AS growing_months,
        SUM(CASE WHEN unit_growth_pct = 0 THEN 1 ELSE 0 END)
            AS zero_growth_months,
        AVG(unit_growth_pct) AS avg_unit_growth
    FROM monthly_growth
    GROUP BY category
)
SELECT *
FROM category_trends
ORDER BY declining_months DESC;
GO

/*=====================================================================
  09. RECENT SIX-MONTH CATEGORY PERFORMANCE
  Compares the latest six complete calendar months with the prior six.
=====================================================================*/
DECLARE @Latest_month_recent DATE;

SELECT
    @Latest_month_recent = DATEFROMPARTS(
        YEAR(MAX(order_date)), MONTH(MAX(order_date)), 1
    )
FROM dbo.orders
WHERE order_status = 'Delivered';

;WITH category_period_sales AS
(
    SELECT
        p.category,

        SUM(CASE
            WHEN o.order_date >= DATEADD(MONTH, -11, @Latest_month_recent)
             AND o.order_date < DATEADD(MONTH, -5, @Latest_month_recent)
            THEN oi.quantity
        END) AS previous_6m_units,

        SUM(CASE
            WHEN o.order_date >= DATEADD(MONTH, -5, @Latest_month_recent)
             AND o.order_date < DATEADD(MONTH, 1, @Latest_month_recent)
            THEN oi.quantity
        END) AS latest_6m_units,

        SUM(CASE
            WHEN o.order_date >= DATEADD(MONTH, -11, @Latest_month_recent)
             AND o.order_date < DATEADD(MONTH, -5, @Latest_month_recent)
            THEN oi.line_revenue
        END) AS previous_6m_revenue,

        SUM(CASE
            WHEN o.order_date >= DATEADD(MONTH, -5, @Latest_month_recent)
             AND o.order_date < DATEADD(MONTH, 1, @Latest_month_recent)
            THEN oi.line_revenue
        END) AS latest_6m_revenue,

        SUM(CASE
            WHEN o.order_date >= DATEADD(MONTH, -11, @Latest_month_recent)
             AND o.order_date < DATEADD(MONTH, -5, @Latest_month_recent)
             AND oi.quantity IS NULL
            THEN 1 ELSE 0
        END) AS previous_6m_missing_quantity,

        SUM(CASE
            WHEN o.order_date >= DATEADD(MONTH, -5, @Latest_month_recent)
             AND o.order_date < DATEADD(MONTH, 1, @Latest_month_recent)
             AND oi.quantity IS NULL
            THEN 1 ELSE 0
        END) AS latest_6m_missing_quantity,

        SUM(CASE
            WHEN o.order_date >= DATEADD(MONTH, -11, @Latest_month_recent)
             AND o.order_date < DATEADD(MONTH, -5, @Latest_month_recent)
             AND oi.line_revenue IS NULL
            THEN 1 ELSE 0
        END) AS previous_6m_missing_revenue,

        SUM(CASE
            WHEN o.order_date >= DATEADD(MONTH, -5, @Latest_month_recent)
             AND o.order_date < DATEADD(MONTH, 1, @Latest_month_recent)
             AND oi.line_revenue IS NULL
            THEN 1 ELSE 0
        END) AS latest_6m_missing_revenue,

        SUM(CASE
            WHEN o.order_date >= DATEADD(MONTH, -11, @Latest_month_recent)
             AND o.order_date < DATEADD(MONTH, -5, @Latest_month_recent)
             AND p.unit_cost IS NULL
            THEN 1 ELSE 0
        END) AS previous_6m_missing_unit_cost,

        SUM(CASE
            WHEN o.order_date >= DATEADD(MONTH, -5, @Latest_month_recent)
             AND o.order_date < DATEADD(MONTH, 1, @Latest_month_recent)
             AND p.unit_cost IS NULL
            THEN 1 ELSE 0
        END) AS latest_6m_missing_unit_cost,

        -- Previous six-month ASP; same complete revenue/quantity lines
        ROUND(
            1.0 * SUM(CASE
                WHEN o.order_date >= DATEADD(MONTH, -11, @Latest_month_recent)
                 AND o.order_date < DATEADD(MONTH, -5, @Latest_month_recent)
                 AND oi.line_revenue IS NOT NULL
                 AND oi.quantity IS NOT NULL
                THEN oi.line_revenue
            END)
            / NULLIF(SUM(CASE
                WHEN o.order_date >= DATEADD(MONTH, -11, @Latest_month_recent)
                 AND o.order_date < DATEADD(MONTH, -5, @Latest_month_recent)
                 AND oi.line_revenue IS NOT NULL
                 AND oi.quantity IS NOT NULL
                THEN oi.quantity
            END), 0),
            2
        ) AS previous_6m_avg_selling_price,

        -- Latest six-month ASP
        ROUND(
            1.0 * SUM(CASE
                WHEN o.order_date >= DATEADD(MONTH, -5, @Latest_month_recent)
                 AND o.order_date < DATEADD(MONTH, 1, @Latest_month_recent)
                 AND oi.line_revenue IS NOT NULL
                 AND oi.quantity IS NOT NULL
                THEN oi.line_revenue
            END)
            / NULLIF(SUM(CASE
                WHEN o.order_date >= DATEADD(MONTH, -5, @Latest_month_recent)
                 AND o.order_date < DATEADD(MONTH, 1, @Latest_month_recent)
                 AND oi.line_revenue IS NOT NULL
                 AND oi.quantity IS NOT NULL
                THEN oi.quantity
            END), 0),
            2
        ) AS latest_6m_avg_selling_price

    FROM dbo.orders AS o
    INNER JOIN dbo.order_items AS oi
        ON o.order_id = oi.order_id
    INNER JOIN dbo.products AS p
        ON oi.product_id = p.product_id
    WHERE o.order_status = 'Delivered'
      AND p.category IS NOT NULL
      AND o.order_date >= DATEADD(MONTH, -11, @Latest_month_recent)
      AND o.order_date < DATEADD(MONTH, 1, @Latest_month_recent)
    GROUP BY p.category
)
SELECT
    category,
    previous_6m_units,
    latest_6m_units,
    previous_6m_revenue,
    latest_6m_revenue,
    previous_6m_missing_quantity,
    latest_6m_missing_quantity,
    previous_6m_missing_revenue,
    latest_6m_missing_revenue,
    previous_6m_missing_unit_cost,
    latest_6m_missing_unit_cost,
    ROUND(
        100.0 * (latest_6m_units - previous_6m_units)
        / NULLIF(previous_6m_units, 0),
        2
    ) AS unit_growth_pct,
    ROUND(
        100.0 * (latest_6m_revenue - previous_6m_revenue)
        / NULLIF(previous_6m_revenue, 0),
        2
    ) AS revenue_growth_pct,
    ROUND(
        100.0 * (latest_6m_avg_selling_price - previous_6m_avg_selling_price)
        / NULLIF(previous_6m_avg_selling_price, 0),
        2
    ) AS asp_growth_pct,
    previous_6m_avg_selling_price,
    latest_6m_avg_selling_price
FROM category_period_sales
ORDER BY unit_growth_pct DESC;
GO

/*=====================================================================
  10. FINAL PRODUCT PERFORMANCE ANALYSIS
  Historical delivered profitability + latest-vs-previous six months.
=====================================================================*/
DECLARE @Latest_month_product DATE;

SELECT
    @Latest_month_product = DATEFROMPARTS(
        YEAR(MAX(order_date)), MONTH(MAX(order_date)), 1
    )
FROM dbo.orders
WHERE order_status = 'Delivered';

;WITH category_profitability AS
(
    SELECT
        p.category,
        SUM(oi.line_revenue) AS total_delivered_revenue,
        SUM(CASE
            WHEN oi.line_revenue IS NOT NULL
             AND oi.quantity IS NOT NULL
             AND p.unit_cost IS NOT NULL
            THEN oi.line_revenue
        END) AS comparable_revenue,
        SUM(CASE
            WHEN oi.line_revenue IS NOT NULL
             AND oi.quantity IS NOT NULL
             AND p.unit_cost IS NOT NULL
            THEN oi.quantity * p.unit_cost
        END) AS comparable_cogs,
        SUM(CASE
            WHEN oi.line_revenue IS NOT NULL
             AND oi.quantity IS NOT NULL
             AND p.unit_cost IS NOT NULL
            THEN oi.line_revenue - (oi.quantity * p.unit_cost)
        END) AS estimated_gross_profit,
        ROUND(
            100.0 * SUM(CASE
                WHEN oi.line_revenue IS NOT NULL
                 AND oi.quantity IS NOT NULL
                 AND p.unit_cost IS NOT NULL
                THEN oi.line_revenue - (oi.quantity * p.unit_cost)
            END)
            / NULLIF(SUM(CASE
                WHEN oi.line_revenue IS NOT NULL
                 AND oi.quantity IS NOT NULL
                 AND p.unit_cost IS NOT NULL
                THEN oi.line_revenue
            END), 0),
            2
        ) AS estimated_gross_profit_margin_pct
    FROM dbo.orders AS o
    INNER JOIN dbo.order_items AS oi
        ON o.order_id = oi.order_id
    INNER JOIN dbo.products AS p
        ON oi.product_id = p.product_id
    WHERE o.order_status = 'Delivered'
      AND p.category IS NOT NULL
    GROUP BY p.category
),
category_period_sales AS
(
    SELECT
        p.category,
        SUM(CASE
            WHEN o.order_date >= DATEADD(MONTH, -11, @Latest_month_product)
             AND o.order_date < DATEADD(MONTH, -5, @Latest_month_product)
            THEN oi.quantity
        END) AS previous_6m_units,
        SUM(CASE
            WHEN o.order_date >= DATEADD(MONTH, -5, @Latest_month_product)
             AND o.order_date < DATEADD(MONTH, 1, @Latest_month_product)
            THEN oi.quantity
        END) AS latest_6m_units,
        SUM(CASE
            WHEN o.order_date >= DATEADD(MONTH, -11, @Latest_month_product)
             AND o.order_date < DATEADD(MONTH, -5, @Latest_month_product)
            THEN oi.line_revenue
        END) AS previous_6m_revenue,
        SUM(CASE
            WHEN o.order_date >= DATEADD(MONTH, -5, @Latest_month_product)
             AND o.order_date < DATEADD(MONTH, 1, @Latest_month_product)
            THEN oi.line_revenue
        END) AS latest_6m_revenue,
        SUM(CASE
            WHEN o.order_date >= DATEADD(MONTH, -11, @Latest_month_product)
             AND o.order_date < DATEADD(MONTH, -5, @Latest_month_product)
             AND oi.quantity IS NULL
            THEN 1 ELSE 0
        END) AS previous_6m_missing_quantity,
        SUM(CASE
            WHEN o.order_date >= DATEADD(MONTH, -5, @Latest_month_product)
             AND o.order_date < DATEADD(MONTH, 1, @Latest_month_product)
             AND oi.quantity IS NULL
            THEN 1 ELSE 0
        END) AS latest_6m_missing_quantity,
        SUM(CASE
            WHEN o.order_date >= DATEADD(MONTH, -11, @Latest_month_product)
             AND o.order_date < DATEADD(MONTH, -5, @Latest_month_product)
             AND oi.line_revenue IS NULL
            THEN 1 ELSE 0
        END) AS previous_6m_missing_revenue,
        SUM(CASE
            WHEN o.order_date >= DATEADD(MONTH, -5, @Latest_month_product)
             AND o.order_date < DATEADD(MONTH, 1, @Latest_month_product)
             AND oi.line_revenue IS NULL
            THEN 1 ELSE 0
        END) AS latest_6m_missing_revenue,
        SUM(CASE
            WHEN o.order_date >= DATEADD(MONTH, -11, @Latest_month_product)
             AND o.order_date < DATEADD(MONTH, -5, @Latest_month_product)
             AND p.unit_cost IS NULL
            THEN 1 ELSE 0
        END) AS previous_6m_missing_unit_cost,
        SUM(CASE
            WHEN o.order_date >= DATEADD(MONTH, -5, @Latest_month_product)
             AND o.order_date < DATEADD(MONTH, 1, @Latest_month_product)
             AND p.unit_cost IS NULL
            THEN 1 ELSE 0
        END) AS latest_6m_missing_unit_cost,
        ROUND(
            1.0 * SUM(CASE
                WHEN o.order_date >= DATEADD(MONTH, -11, @Latest_month_product)
                 AND o.order_date < DATEADD(MONTH, -5, @Latest_month_product)
                 AND oi.line_revenue IS NOT NULL
                 AND oi.quantity IS NOT NULL
                THEN oi.line_revenue
            END)
            / NULLIF(SUM(CASE
                WHEN o.order_date >= DATEADD(MONTH, -11, @Latest_month_product)
                 AND o.order_date < DATEADD(MONTH, -5, @Latest_month_product)
                 AND oi.line_revenue IS NOT NULL
                 AND oi.quantity IS NOT NULL
                THEN oi.quantity
            END), 0),
            2
        ) AS previous_6m_ASP,
        ROUND(
            1.0 * SUM(CASE
                WHEN o.order_date >= DATEADD(MONTH, -5, @Latest_month_product)
                 AND o.order_date < DATEADD(MONTH, 1, @Latest_month_product)
                 AND oi.line_revenue IS NOT NULL
                 AND oi.quantity IS NOT NULL
                THEN oi.line_revenue
            END)
            / NULLIF(SUM(CASE
                WHEN o.order_date >= DATEADD(MONTH, -5, @Latest_month_product)
                 AND o.order_date < DATEADD(MONTH, 1, @Latest_month_product)
                 AND oi.line_revenue IS NOT NULL
                 AND oi.quantity IS NOT NULL
                THEN oi.quantity
            END), 0),
            2
        ) AS latest_6m_ASP
    FROM dbo.orders AS o
    INNER JOIN dbo.order_items AS oi
        ON o.order_id = oi.order_id
    INNER JOIN dbo.products AS p
        ON oi.product_id = p.product_id
    WHERE o.order_status = 'Delivered'
      AND p.category IS NOT NULL
      AND o.order_date >= DATEADD(MONTH, -11, @Latest_month_product)
      AND o.order_date < DATEADD(MONTH, 1, @Latest_month_product)
    GROUP BY p.category
)
SELECT
    cp.category,
    cp.total_delivered_revenue,
    cp.comparable_revenue,
    cp.comparable_cogs,
    cp.estimated_gross_profit,
    cp.estimated_gross_profit_margin_pct,
    cps.previous_6m_units,
    cps.latest_6m_units,
    cps.previous_6m_revenue,
    cps.latest_6m_revenue,
    ROUND(
        100.0 * (cps.latest_6m_units - cps.previous_6m_units)
        / NULLIF(cps.previous_6m_units, 0), 2
    ) AS unit_growth_pct,
    ROUND(
        100.0 * (cps.latest_6m_revenue - cps.previous_6m_revenue)
        / NULLIF(cps.previous_6m_revenue, 0), 2
    ) AS revenue_growth_pct,
    cps.previous_6m_ASP,
    cps.latest_6m_ASP,
    ROUND(
        100.0 * (cps.latest_6m_ASP - cps.previous_6m_ASP)
        / NULLIF(cps.previous_6m_ASP, 0), 2
    ) AS ASP_growth_pct,
    cps.previous_6m_missing_quantity,
    cps.latest_6m_missing_quantity,
    cps.previous_6m_missing_revenue,
    cps.latest_6m_missing_revenue,
    cps.previous_6m_missing_unit_cost,
    cps.latest_6m_missing_unit_cost
FROM category_profitability AS cp
LEFT JOIN category_period_sales AS cps
    ON cp.category = cps.category
ORDER BY unit_growth_pct DESC;
GO

/*=====================================================================
  11. MONTHLY SALES PERFORMANCE + MOM / YOY GROWTH
  One row per calendar month.
=====================================================================*/

;WITH order_level AS
(
    SELECT
        DATEFROMPARTS(YEAR(o.order_date), MONTH(o.order_date), 1)
            AS sales_month,
        o.order_id,
        SUM(oi.line_revenue) AS available_order_revenue,
        SUM(oi.quantity) AS total_units_sold,
        COUNT(CASE WHEN oi.line_revenue IS NULL THEN 1 END)
            AS missing_revenue_lines,
        COUNT(CASE WHEN oi.quantity IS NULL THEN 1 END)
            AS missing_quantity_lines
    FROM dbo.orders AS o
    INNER JOIN dbo.order_items AS oi
        ON o.order_id = oi.order_id
    WHERE o.order_status = 'Delivered'
    GROUP BY
        DATEFROMPARTS(YEAR(o.order_date), MONTH(o.order_date), 1),
        o.order_id
),
monthly_sales AS
(
    SELECT
        sales_month,

        SUM(available_order_revenue) AS total_delivered_revenue,

        COUNT(*) AS total_delivered_orders,

        SUM(total_units_sold) AS total_units_sold,

        1.0 * SUM(available_order_revenue)
            / NULLIF(COUNT(*), 0)
            AS available_revenue_per_order,

        COUNT(CASE
            WHEN missing_revenue_lines = 0 THEN 1
        END) AS complete_revenue_orders,

        SUM(CASE
            WHEN missing_revenue_lines = 0
            THEN available_order_revenue
        END) AS complete_order_revenue,

        1.0 * SUM(CASE
            WHEN missing_revenue_lines = 0
            THEN available_order_revenue
        END)
            / NULLIF(
                COUNT(CASE
                    WHEN missing_revenue_lines = 0 THEN 1
                END), 0
            ) AS complete_order_aov,

        SUM(missing_revenue_lines) AS missing_revenue_lines,

        SUM(missing_quantity_lines) AS missing_quantity_lines

    FROM order_level
    GROUP BY sales_month
),
monthly_lagged AS
(
    SELECT
        sales_month,
        total_delivered_revenue,
        total_delivered_orders,
        total_units_sold,
        available_revenue_per_order,
        complete_revenue_orders,
        complete_order_revenue,
        complete_order_aov,
        missing_revenue_lines,
        missing_quantity_lines,

        LAG(total_delivered_revenue, 1)
            OVER (ORDER BY sales_month) AS previous_month_revenue,

        LAG(total_delivered_orders, 1)
            OVER (ORDER BY sales_month) AS previous_month_orders,

        LAG(total_units_sold, 1)
            OVER (ORDER BY sales_month) AS previous_month_units,

        LAG(available_revenue_per_order, 1)
            OVER (ORDER BY sales_month) AS previous_month_available_aov,

        LAG(complete_order_aov, 1)
            OVER (ORDER BY sales_month) AS previous_month_complete_aov,

        LAG(total_delivered_revenue, 12)
            OVER (ORDER BY sales_month) AS previous_year_revenue,

        LAG(total_delivered_orders, 12)
            OVER (ORDER BY sales_month) AS previous_year_orders,

        LAG(available_revenue_per_order, 12)
            OVER (ORDER BY sales_month) AS previous_year_available_aov,

        LAG(complete_order_aov, 12)
            OVER (ORDER BY sales_month) AS previous_year_complete_aov

    FROM monthly_sales
),
monthly_growth AS
(
    SELECT
        *,

        ROUND(
            100.0 * (total_delivered_revenue - previous_month_revenue)
            / NULLIF(previous_month_revenue, 0), 2
        ) AS mom_revenue_growth,

        ROUND(
            100.0 * (total_delivered_orders - previous_month_orders)
            / NULLIF(previous_month_orders, 0), 2
        ) AS mom_order_growth,

        ROUND(
            100.0 * (available_revenue_per_order - previous_month_available_aov)
            / NULLIF(previous_month_available_aov, 0), 2
        ) AS mom_available_aov_growth,

        ROUND(
            100.0 * (complete_order_aov - previous_month_complete_aov)
            / NULLIF(previous_month_complete_aov, 0), 2
        ) AS mom_complete_aov_growth,

        ROUND(
            100.0 * (total_delivered_revenue - previous_year_revenue)
            / NULLIF(previous_year_revenue, 0), 2
        ) AS yoy_revenue_growth,

        ROUND(
            100.0 * (total_delivered_orders - previous_year_orders)
            / NULLIF(previous_year_orders, 0), 2
        ) AS yoy_order_growth,

        ROUND(
            100.0 * (available_revenue_per_order - previous_year_available_aov)
            / NULLIF(previous_year_available_aov, 0), 2
        ) AS yoy_available_aov_growth,

        ROUND(
            100.0 * (complete_order_aov - previous_year_complete_aov)
            / NULLIF(previous_year_complete_aov, 0), 2
        ) AS yoy_complete_aov_growth

    FROM monthly_lagged
)
SELECT
    sales_month,
    total_delivered_revenue,
    total_delivered_orders,
    total_units_sold,

    ROUND(available_revenue_per_order, 2)
        AS available_revenue_per_order,

    complete_revenue_orders,
    complete_order_revenue,
    ROUND(complete_order_aov, 2) AS complete_order_aov,

    previous_month_revenue,
    previous_month_orders,
    previous_month_units,
    previous_month_available_aov,
    previous_month_complete_aov,

    previous_year_revenue,
    previous_year_orders,
    previous_year_available_aov,
    previous_year_complete_aov,

    mom_revenue_growth,
    mom_order_growth,
    mom_available_aov_growth,
    mom_complete_aov_growth,

    yoy_revenue_growth,
    yoy_order_growth,
    yoy_available_aov_growth,
    yoy_complete_aov_growth,

    missing_revenue_lines,
    missing_quantity_lines

FROM monthly_growth
ORDER BY sales_month;
GO


/*=====================================================================
  12. SEASONALITY ANALYSIS
  Calendar-month averages and weighted AOV across available years.
=====================================================================*/

;WITH order_level AS
(
    SELECT
        DATEFROMPARTS(YEAR(o.order_date), MONTH(o.order_date), 1)
            AS sales_month,
        o.order_id,
        SUM(oi.line_revenue) AS available_order_revenue,
        SUM(oi.quantity) AS total_units_sold,
        COUNT(CASE WHEN oi.line_revenue IS NULL THEN 1 END)
            AS missing_revenue_lines,
        COUNT(CASE WHEN oi.quantity IS NULL THEN 1 END)
            AS missing_quantity_lines
    FROM dbo.orders AS o
    INNER JOIN dbo.order_items AS oi
        ON o.order_id = oi.order_id
    WHERE o.order_status = 'Delivered'
    GROUP BY
        DATEFROMPARTS(YEAR(o.order_date), MONTH(o.order_date), 1),
        o.order_id
),
monthly_sales AS
(
    SELECT
        sales_month,
        SUM(available_order_revenue) AS total_delivered_revenue,
        COUNT(*) AS total_delivered_orders,
        SUM(total_units_sold) AS total_units_sold,

        COUNT(CASE
            WHEN missing_revenue_lines = 0 THEN 1
        END) AS complete_revenue_orders,

        SUM(CASE
            WHEN missing_revenue_lines = 0
            THEN available_order_revenue
        END) AS complete_order_revenue,

        SUM(missing_revenue_lines) AS missing_revenue_lines,
        SUM(missing_quantity_lines) AS missing_quantity_lines

    FROM order_level
    GROUP BY sales_month
),
monthly_seasonality AS
(
    SELECT
        MONTH(sales_month) AS month_number,
        COUNT(*) AS observation_count,

        AVG(total_delivered_revenue) AS avg_monthly_revenue,
        AVG(1.0 * total_delivered_orders) AS avg_monthly_orders,
        AVG(1.0 * total_units_sold) AS avg_monthly_units_sold,

        1.0 * SUM(total_delivered_revenue)
            / NULLIF(SUM(total_delivered_orders), 0)
            AS weighted_available_revenue_per_order,

        SUM(complete_revenue_orders) AS total_complete_revenue_orders,

        1.0 * SUM(complete_order_revenue)
            / NULLIF(SUM(complete_revenue_orders), 0)
            AS weighted_complete_order_aov,

        AVG(1.0 * missing_revenue_lines)
            AS avg_missing_revenue_lines,

        AVG(1.0 * missing_quantity_lines)
            AS avg_missing_quantity_lines

    FROM monthly_sales
    GROUP BY MONTH(sales_month)
),
ranked_months AS
(
    SELECT
        month_number,
        observation_count,
        avg_monthly_revenue,
        avg_monthly_orders,
        avg_monthly_units_sold,
        weighted_available_revenue_per_order,
        total_complete_revenue_orders,
        weighted_complete_order_aov,
        avg_missing_revenue_lines,
        avg_missing_quantity_lines,

        RANK() OVER (ORDER BY avg_monthly_revenue DESC)
            AS highest_revenue_rank,

        RANK() OVER (ORDER BY avg_monthly_revenue ASC)
            AS lowest_revenue_rank

    FROM monthly_seasonality
)
SELECT
    month_number,
    DATENAME(MONTH, DATEFROMPARTS(2000, month_number, 1))
        AS month_name,

    observation_count,

    ROUND(avg_monthly_revenue, 2) AS avg_monthly_revenue,
    ROUND(avg_monthly_orders, 2) AS avg_monthly_orders,
    ROUND(avg_monthly_units_sold, 2) AS avg_monthly_units_sold,

    ROUND(weighted_available_revenue_per_order, 2)
        AS weighted_available_revenue_per_order,

    total_complete_revenue_orders,

    ROUND(weighted_complete_order_aov, 2)
        AS weighted_complete_order_aov,

    highest_revenue_rank,
    lowest_revenue_rank,

    ROUND(avg_missing_revenue_lines, 2)
        AS avg_missing_revenue_lines,

    ROUND(avg_missing_quantity_lines, 2)
        AS avg_missing_quantity_lines

FROM ranked_months
ORDER BY highest_revenue_rank, month_number;
GO


/*=====================================================================
  13. FINAL CONSOLIDATED SALES TREND DATASET FOR POWER BI
  Grain: one row per observed calendar month.
  Adds seasonal calendar-month attributes to monthly MoM / YoY data.
=====================================================================*/

;WITH order_level AS
(
    SELECT
        DATEFROMPARTS(YEAR(o.order_date), MONTH(o.order_date), 1)
            AS sales_month,
        o.order_id,
        SUM(oi.line_revenue) AS available_order_revenue,
        SUM(oi.quantity) AS total_units_sold,
        COUNT(CASE WHEN oi.line_revenue IS NULL THEN 1 END)
            AS missing_revenue_lines,
        COUNT(CASE WHEN oi.quantity IS NULL THEN 1 END)
            AS missing_quantity_lines
    FROM dbo.orders AS o
    INNER JOIN dbo.order_items AS oi
        ON o.order_id = oi.order_id
    WHERE o.order_status = 'Delivered'
    GROUP BY
        DATEFROMPARTS(YEAR(o.order_date), MONTH(o.order_date), 1),
        o.order_id
),
monthly_sales AS
(
    SELECT
        sales_month,
        SUM(available_order_revenue) AS total_delivered_revenue,
        COUNT(*) AS total_delivered_orders,
        SUM(total_units_sold) AS total_units_sold,

        1.0 * SUM(available_order_revenue)
            / NULLIF(COUNT(*), 0) AS average_order_value,

        COUNT(CASE
            WHEN missing_revenue_lines = 0 THEN 1
        END) AS complete_revenue_orders,

        SUM(CASE
            WHEN missing_revenue_lines = 0
            THEN available_order_revenue
        END) AS complete_order_revenue,

        1.0 * SUM(CASE
            WHEN missing_revenue_lines = 0
            THEN available_order_revenue
        END)
            / NULLIF(
                COUNT(CASE
                    WHEN missing_revenue_lines = 0 THEN 1
                END), 0
            ) AS complete_order_aov,

        SUM(missing_revenue_lines) AS missing_revenue_lines,
        SUM(missing_quantity_lines) AS missing_quantity_lines

    FROM order_level
    GROUP BY sales_month
),
monthly_lagged AS
(
    SELECT
        *,
        LAG(total_delivered_revenue, 1)
            OVER (ORDER BY sales_month) AS previous_month_revenue,

        LAG(total_delivered_orders, 1)
            OVER (ORDER BY sales_month) AS previous_month_orders,

        LAG(total_units_sold, 1)
            OVER (ORDER BY sales_month) AS previous_month_units,

        LAG(average_order_value, 1)
            OVER (ORDER BY sales_month) AS previous_month_aov,

        LAG(complete_order_aov, 1)
            OVER (ORDER BY sales_month) AS previous_month_complete_aov,

        LAG(total_delivered_revenue, 12)
            OVER (ORDER BY sales_month) AS previous_year_revenue,

        LAG(total_delivered_orders, 12)
            OVER (ORDER BY sales_month) AS previous_year_orders,

        LAG(average_order_value, 12)
            OVER (ORDER BY sales_month) AS previous_year_aov,

        LAG(complete_order_aov, 12)
            OVER (ORDER BY sales_month) AS previous_year_complete_aov

    FROM monthly_sales
),
monthly_growth AS
(
    SELECT
        *,

        ROUND(
            100.0 * (total_delivered_revenue - previous_month_revenue)
            / NULLIF(previous_month_revenue, 0), 2
        ) AS mom_revenue_growth,

        ROUND(
            100.0 * (total_delivered_orders - previous_month_orders)
            / NULLIF(previous_month_orders, 0), 2
        ) AS mom_order_growth,

        ROUND(
            100.0 * (average_order_value - previous_month_aov)
            / NULLIF(previous_month_aov, 0), 2
        ) AS mom_aov_growth,

        ROUND(
            100.0 * (complete_order_aov - previous_month_complete_aov)
            / NULLIF(previous_month_complete_aov, 0), 2
        ) AS mom_complete_aov_growth,

        ROUND(
            100.0 * (total_delivered_revenue - previous_year_revenue)
            / NULLIF(previous_year_revenue, 0), 2
        ) AS yoy_revenue_growth,

        ROUND(
            100.0 * (total_delivered_orders - previous_year_orders)
            / NULLIF(previous_year_orders, 0), 2
        ) AS yoy_order_growth,

        ROUND(
            100.0 * (average_order_value - previous_year_aov)
            / NULLIF(previous_year_aov, 0), 2
        ) AS yoy_aov_growth,

        ROUND(
            100.0 * (complete_order_aov - previous_year_complete_aov)
            / NULLIF(previous_year_complete_aov, 0), 2
        ) AS yoy_complete_aov_growth

    FROM monthly_lagged
),
monthly_seasonality AS
(
    SELECT
        MONTH(sales_month) AS month_number,
        COUNT(*) AS observation_count,

        AVG(total_delivered_revenue) AS avg_monthly_revenue,
        AVG(1.0 * total_delivered_orders) AS avg_monthly_orders,
        AVG(1.0 * total_units_sold) AS avg_monthly_units_sold,

        1.0 * SUM(total_delivered_revenue)
            / NULLIF(SUM(total_delivered_orders), 0)
            AS weighted_avg_aov,

        SUM(complete_revenue_orders) AS total_complete_revenue_orders,

        1.0 * SUM(complete_order_revenue)
            / NULLIF(SUM(complete_revenue_orders), 0)
            AS weighted_complete_order_aov,

        AVG(1.0 * missing_revenue_lines)
            AS avg_missing_revenue_lines,

        AVG(1.0 * missing_quantity_lines)
            AS avg_missing_quantity_lines

    FROM monthly_sales
    GROUP BY MONTH(sales_month)
),
ranked_months AS
(
    SELECT
        *,
        RANK() OVER (ORDER BY avg_monthly_revenue DESC)
            AS highest_revenue_rank,

        RANK() OVER (ORDER BY avg_monthly_revenue ASC)
            AS lowest_revenue_rank

    FROM monthly_seasonality
)
SELECT
    mg.sales_month,
    DATENAME(MONTH, mg.sales_month) AS month_name,
    YEAR(mg.sales_month) AS sales_year,
    MONTH(mg.sales_month) AS month_number,

    -- Monthly performance
    mg.total_delivered_revenue,
    mg.total_delivered_orders,
    mg.total_units_sold,
    ROUND(mg.average_order_value, 2) AS average_order_value,
    mg.complete_revenue_orders,
    mg.complete_order_revenue,
    ROUND(mg.complete_order_aov, 2) AS complete_order_aov,

    -- Previous month values
    mg.previous_month_revenue,
    mg.previous_month_orders,
    mg.previous_month_units,
    mg.previous_month_aov,
    mg.previous_month_complete_aov,

    -- Previous year values
    mg.previous_year_revenue,
    mg.previous_year_orders,
    mg.previous_year_aov,
    mg.previous_year_complete_aov,

    -- MoM growth
    mg.mom_revenue_growth,
    mg.mom_order_growth,
    mg.mom_aov_growth,
    mg.mom_complete_aov_growth,

    -- YoY growth
    mg.yoy_revenue_growth,
    mg.yoy_order_growth,
    mg.yoy_aov_growth,
    mg.yoy_complete_aov_growth,

    -- Data quality
    mg.missing_revenue_lines,
    mg.missing_quantity_lines,

    -- Seasonal performance
    rm.observation_count,
    ROUND(rm.avg_monthly_revenue, 2) AS avg_monthly_revenue,
    ROUND(rm.avg_monthly_orders, 2) AS avg_monthly_orders,
    ROUND(rm.avg_monthly_units_sold, 2) AS avg_monthly_units_sold,
    ROUND(rm.weighted_avg_aov, 2) AS weighted_avg_aov,
    rm.total_complete_revenue_orders,
    ROUND(rm.weighted_complete_order_aov, 2)
        AS weighted_complete_order_aov,

    rm.highest_revenue_rank,
    rm.lowest_revenue_rank,

    ROUND(rm.avg_missing_revenue_lines, 2)
        AS avg_missing_revenue_lines,

    ROUND(rm.avg_missing_quantity_lines, 2)
        AS avg_missing_quantity_lines

FROM monthly_growth AS mg
LEFT JOIN ranked_months AS rm
    ON MONTH(mg.sales_month) = rm.month_number
ORDER BY mg.sales_month;
GO


/*=====================================================================
  END OF SCRIPT

  Important analytical notes:
  1. AOV in the monthly sales queries currently uses available line
     revenue divided by all distinct delivered orders. Missing revenue
     lines can understate AOV. Consider a complete-order AOV measure for
     stakeholder reporting.
  2. LAG(..., 12) is a same-month-prior-year comparison only when the
     monthly series contains one row for every consecutive calendar
     month. Verify month continuity when the source data changes.
  3. Product-category LAG compares with the previous available row for
     that category. If a category has a month with no delivered records,
     the prior row may not be the immediately preceding calendar month.
  4. Gross profit and gross margin are estimates based on product master
     unit_cost; they are not accounting profit measures.
  5. Seasonal November / December averages have fewer observations than
     January-October in the current data range.
  6. Several customer analyses use the dataset's latest delivered order
     date as the observation date. This is a dataset-relative date, not
     the current calendar date.
=====================================================================*/

