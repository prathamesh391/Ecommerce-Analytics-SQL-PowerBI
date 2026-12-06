
USE EcommerceAnalytics;
GO

CREATE OR ALTER VIEW dbo.vw_CustomerRetentionByChannel
AS

WITH customer_orders AS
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

    SUM(
        CASE
            WHEN total_orders = 1 THEN 1
            ELSE 0
        END
    ) AS one_time_customers,

    SUM(
        CASE
            WHEN total_orders > 1 THEN 1
            ELSE 0
        END
    ) AS repeat_customers,

    ROUND(
        100.0 *
        SUM(
            CASE
                WHEN total_orders > 1 THEN 1
                ELSE 0
            END
        )
        / NULLIF(COUNT(*), 0),
        2
    ) AS repeat_customer_rate

FROM customer_orders

GROUP BY sales_channel;
GO

SELECT *
FROM dbo.vw_CustomerRetentionByChannel
ORDER BY repeat_customer_rate DESC;


USE EcommerceAnalytics;
GO

CREATE OR ALTER VIEW dbo.vw_MarketplaceOneTimeCustomers
AS

WITH observation_date AS
(
    SELECT
        MAX(order_date) AS observation_date
    FROM dbo.orders
    WHERE order_status = 'Delivered'
),

marketplace_customers AS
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
    mc.customer_id,
    mc.delivered_orders,
    mc.last_delivered_date,

    DATEDIFF(
        DAY,
        mc.last_delivered_date,
        od.observation_date
    ) AS days_since_last_purchase,

    COUNT(*) OVER () AS total_one_time_customers

FROM marketplace_customers AS mc

CROSS JOIN observation_date AS od;
GO

SELECT *
FROM dbo.vw_MarketplaceOneTimeCustomers
ORDER BY days_since_last_purchase DESC;


USE EcommerceAnalytics;
GO

CREATE OR ALTER VIEW dbo.vw_MarketplaceCustomerRecency
AS

WITH observation_date AS
(
    SELECT
        MAX(order_date) AS observation_date
    FROM dbo.orders
    WHERE order_status = 'Delivered'
),

last_delivered AS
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
        ld.customer_id,
        ld.last_purchase_date,
        od.observation_date,

        DATEDIFF(
            DAY,
            ld.last_purchase_date,
            od.observation_date
        ) AS days_since_last_purchase

    FROM last_delivered AS ld
    CROSS JOIN observation_date AS od
)

SELECT
    customer_id,
    last_purchase_date,
    observation_date,
    days_since_last_purchase,

    CASE
        WHEN days_since_last_purchase BETWEEN 0 AND 90
            THEN 'Active'

        WHEN days_since_last_purchase BETWEEN 91 AND 180
            THEN 'At Risk'

        ELSE 'Dormant'
    END AS customer_segment

FROM customer_recency;
GO

SELECT
    customer_segment,
    COUNT(*) AS total_customers,

    ROUND(
        100.0 * COUNT(*)
        / NULLIF(SUM(COUNT(*)) OVER (), 0),
        2
    ) AS segment_percentage

FROM dbo.vw_MarketplaceCustomerRecency

GROUP BY customer_segment

ORDER BY
    CASE customer_segment
        WHEN 'Active' THEN 1
        WHEN 'At Risk' THEN 2
        WHEN 'Dormant' THEN 3
    END;



USE EcommerceAnalytics;
GO

CREATE OR ALTER VIEW dbo.vw_DormantMarketplaceCustomerSegmentation
AS

WITH observation_date AS
(
    SELECT
        MAX(order_date) AS observation_date
    FROM dbo.orders
    WHERE order_status = 'Delivered'
),

customer_metrics AS
(
    SELECT
        o.customer_id,

        COUNT(DISTINCT o.order_id) AS purchase_frequency,

        SUM(oi.line_revenue) AS total_available_revenue,

        SUM(
            CASE
                WHEN oi.line_revenue IS NULL THEN 1
                ELSE 0
            END
        ) AS missing_revenue_lines,

        MAX(o.order_date) AS last_delivered_purchase_date

    FROM dbo.orders AS o

    INNER JOIN dbo.order_items AS oi
        ON o.order_id = oi.order_id

    CROSS JOIN observation_date AS od

    WHERE o.sales_channel = 'Marketplace'
        AND o.order_status = 'Delivered'
        AND o.customer_id IS NOT NULL

    GROUP BY o.customer_id

    HAVING MAX(o.order_date) <
           DATEADD(DAY, -180, MAX(od.observation_date))
),

complete_revenue_customers AS
(
    SELECT
        customer_id,
        purchase_frequency,
        total_available_revenue,
        missing_revenue_lines,

        PERCENTILE_CONT(0.5)
            WITHIN GROUP (
                ORDER BY total_available_revenue
            )
            OVER () AS median_spending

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
        cm.last_delivered_purchase_date,

        od.observation_date,

        DATEDIFF(
            DAY,
            cm.last_delivered_purchase_date,
            od.observation_date
        ) AS days_since_last_purchase,

        crc.median_spending,

        CASE
            WHEN cm.missing_revenue_lines > 0
                THEN 'Incomplete Data'

            WHEN cm.total_available_revenue > crc.median_spending
                THEN 'High Spender'

            ELSE 'Low Spender'
        END AS spending_segment,

        CASE
            WHEN cm.purchase_frequency = 1
                THEN 'One-time Buyer'

            WHEN cm.purchase_frequency >= 2
                THEN 'Repeat Buyer'
        END AS frequency_segment,

        CASE
            WHEN cm.missing_revenue_lines > 0
                THEN 'Incomplete Data'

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

    CROSS JOIN observation_date AS od

    LEFT JOIN complete_revenue_customers AS crc
        ON cm.customer_id = crc.customer_id
)

SELECT
    customer_id,
    purchase_frequency,
    total_available_revenue,
    missing_revenue_lines,
    median_spending,
    last_delivered_purchase_date,
    observation_date,
    days_since_last_purchase,
    spending_segment,
    frequency_segment,
    combined_segment

FROM customer_segmentation;
GO

SELECT COUNT(*) AS total_dormant_customers
FROM dbo.vw_DormantMarketplaceCustomerSegmentation;


SELECT
    combined_segment,
    COUNT(*) AS customer_count,

    ROUND(
        100.0 * COUNT(*)
        / NULLIF(SUM(COUNT(*)) OVER (), 0),
        2
    ) AS segment_percentage

FROM dbo.vw_DormantMarketplaceCustomerSegmentation

GROUP BY combined_segment

ORDER BY customer_count DESC;

CREATE OR ALTER VIEW dbo.vw_DormantMarketplaceRevenueContribution
AS
SELECT
    combined_segment,
    COUNT(*) AS total_customers,

    COUNT(
        CASE
            WHEN missing_revenue_lines = 0 THEN 1
        END
    ) AS customers_with_complete_revenue,

    SUM(
        CASE
            WHEN missing_revenue_lines = 0
            THEN total_available_revenue
        END
    ) AS total_complete_revenue,

    SUM(total_available_revenue) AS total_available_revenue,

    ROUND(
        AVG(
            CASE
                WHEN missing_revenue_lines = 0
                THEN total_available_revenue
            END
        ),
        2
    ) AS average_revenue_per_complete_customer,

    SUM(purchase_frequency) AS total_purchase_frequency

FROM dbo.vw_DormantMarketplaceCustomerSegmentation
GROUP BY combined_segment;

SELECT *
FROM dbo.vw_DormantMarketplaceRevenueContribution
ORDER BY total_complete_revenue DESC;

SELECT
    combined_segment,
    total_customers,
    customers_with_complete_revenue,
    total_complete_revenue,
    total_available_revenue,
    average_revenue_per_complete_customer,
    total_purchase_frequency
FROM dbo.vw_DormantMarketplaceRevenueContribution
ORDER BY total_complete_revenue DESC;

SELECT
    combined_segment,
    COUNT(*) AS total_customers
FROM dbo.vw_DormantMarketplaceCustomerSegmentation
GROUP BY combined_segment
ORDER BY combined_segment;

