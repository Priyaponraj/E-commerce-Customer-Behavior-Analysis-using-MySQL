-- E-commerce Customer Behavior Analysis | MySQL 8.0+
-- Import the four CSV files after creating this schema.
CREATE DATABASE IF NOT EXISTS ecommerce_customer_analysis;
USE ecommerce_customer_analysis;

DROP TABLE IF EXISTS marketing_experiments;
DROP TABLE IF EXISTS customer_events;
DROP TABLE IF EXISTS orders;
DROP TABLE IF EXISTS customers;

CREATE TABLE customers (
  customer_id INT PRIMARY KEY,
  customer_name VARCHAR(60) NOT NULL,
  gender VARCHAR(20),
  age TINYINT,
  city VARCHAR(60),
  signup_date DATE,
  CHECK (age BETWEEN 18 AND 100)
);

CREATE TABLE orders (
  order_id INT PRIMARY KEY,
  customer_id INT NOT NULL,
  order_date DATE NOT NULL,
  product_id VARCHAR(10) NOT NULL,
  product_name VARCHAR(100) NOT NULL,
  category VARCHAR(60) NOT NULL,
  quantity INT NOT NULL,
  price DECIMAL(10,2) NOT NULL,
  payment_status ENUM('Completed','Cancelled','Refunded') NOT NULL,
  CONSTRAINT fk_orders_customer FOREIGN KEY (customer_id) REFERENCES customers(customer_id),
  CHECK (quantity > 0),
  CHECK (price >= 0),
  INDEX idx_orders_customer_date (customer_id, order_date),
  INDEX idx_orders_date_status (order_date, payment_status)
);

CREATE TABLE customer_events (
  event_id INT PRIMARY KEY,
  customer_id INT NOT NULL,
  event_date DATE NOT NULL,
  event_type ENUM('Visit','View','Cart','Purchase') NOT NULL,
  CONSTRAINT fk_events_customer FOREIGN KEY (customer_id) REFERENCES customers(customer_id),
  INDEX idx_events_type_date (event_type, event_date),
  INDEX idx_events_customer_date (customer_id, event_date)
);

CREATE TABLE marketing_experiments (
  experiment_id INT PRIMARY KEY,
  customer_id INT NOT NULL,
  variant ENUM('Control','Test') NOT NULL,
  conversion TINYINT NOT NULL,
  experiment_date DATE NOT NULL,
  CONSTRAINT fk_experiment_customer FOREIGN KEY (customer_id) REFERENCES customers(customer_id),
  CHECK (conversion IN (0,1)),
  INDEX idx_experiment_variant (variant)
);

-- Import CSVs using MySQL Workbench Table Data Import Wizard:
-- customers.csv -> customers
-- orders.csv -> orders
-- customer_events.csv -> customer_events
-- marketing_experiments.csv -> marketing_experiments
-- Ensure date columns are imported as YYYY-MM-DD.

-- Sanity checks
SELECT 'customers' AS table_name, COUNT(*) AS row_count FROM customers
UNION ALL 
SELECT 'orders', COUNT(*) FROM orders
UNION ALL 
SELECT 'customer_events', COUNT(*) FROM customer_events
UNION ALL 
SELECT 'marketing_experiments', COUNT(*) FROM marketing_experiments;

-- 1. COHORT ANALYSIS: signup cohort and month number after signup.
WITH customer_cohorts AS (
  SELECT customer_id, DATE_FORMAT(signup_date, '%Y-%m-01') AS cohort_month
  FROM customers
),
monthly_activity AS (
  SELECT DISTINCT customer_id, DATE_FORMAT(order_date, '%Y-%m-01') AS activity_month
  FROM orders
  WHERE payment_status = 'Completed'
),
cohort_activity AS (
  SELECT c.cohort_month,
         TIMESTAMPDIFF(MONTH, STR_TO_DATE(c.cohort_month, '%Y-%m-%d'),
                            STR_TO_DATE(a.activity_month, '%Y-%m-%d')) AS month_number,
         COUNT(DISTINCT a.customer_id) AS active_customers
  FROM customer_cohorts c
  JOIN monthly_activity a ON a.customer_id = c.customer_id
  WHERE a.activity_month >= c.cohort_month
  GROUP BY c.cohort_month, month_number
),
cohort_sizes AS (
  SELECT cohort_month, COUNT(*) AS cohort_size
  FROM customer_cohorts GROUP BY cohort_month
)
SELECT ca.cohort_month, ca.month_number, cs.cohort_size, ca.active_customers,
       ROUND(100.0 * ca.active_customers / cs.cohort_size, 2) AS retention_pct
FROM cohort_activity ca
JOIN cohort_sizes cs USING (cohort_month)
ORDER BY ca.cohort_month, ca.month_number;

-- 2. SEGMENTATION: RFM scores (5 = best); completed orders only.
WITH rfm AS (
  SELECT c.customer_id,
         DATEDIFF('2026-01-01', MAX(o.order_date)) AS recency_days,
         COUNT(o.order_id) AS frequency,
         COALESCE(SUM(o.quantity * o.price), 0) AS monetary_value
  FROM customers c
  LEFT JOIN orders o
    ON o.customer_id = c.customer_id AND o.payment_status = 'Completed'
  GROUP BY c.customer_id
),
scored AS (
  SELECT *,
    NTILE(5) OVER (ORDER BY recency_days DESC) AS r_score,
    NTILE(5) OVER (ORDER BY frequency ASC) AS f_score,
    NTILE(5) OVER (ORDER BY monetary_value ASC) AS m_score
  FROM rfm
)
SELECT customer_id, recency_days, frequency, ROUND(monetary_value,2) AS monetary_value,
       r_score, f_score, m_score,
       CASE
         WHEN r_score >= 4 AND f_score >= 4 AND m_score >= 4 THEN 'Champions'
         WHEN r_score >= 3 AND f_score >= 3 THEN 'Loyal customers'
         WHEN r_score >= 4 AND f_score <= 2 THEN 'Recent customers'
         WHEN r_score <= 2 AND f_score >= 3 THEN 'At risk'
         WHEN frequency = 0 THEN 'No completed purchase'
         ELSE 'Needs attention'
       END AS customer_segment
FROM scored
ORDER BY r_score DESC, f_score DESC, m_score DESC;

-- Additional demographic segmentation: age bands by city.
SELECT city,
       CASE WHEN age < 25 THEN '18-24'
            WHEN age < 35 THEN '25-34'
            WHEN age < 45 THEN '35-44'
            WHEN age < 55 THEN '45-54' ELSE '55+' END AS age_band,
       COUNT(*) AS customers
FROM customers
GROUP BY city, age_band
ORDER BY city, age_band;

-- 3. FUNNEL ANALYSIS: distinct customers with each event type.
WITH funnel AS (
  SELECT
    COUNT(DISTINCT CASE WHEN event_type='Visit' THEN customer_id END) AS visitors,
    COUNT(DISTINCT CASE WHEN event_type='View' THEN customer_id END) AS viewers,
    COUNT(DISTINCT CASE WHEN event_type='Cart' THEN customer_id END) AS cart_users,
    COUNT(DISTINCT CASE WHEN event_type='Purchase' THEN customer_id END) AS purchasers
  FROM customer_events
)
SELECT visitors, viewers, cart_users, purchasers,
       ROUND(100.0 * viewers / NULLIF(visitors,0),2) AS visit_to_view_pct,
       ROUND(100.0 * cart_users / NULLIF(viewers,0),2) AS view_to_cart_pct,
       ROUND(100.0 * purchasers / NULLIF(cart_users,0),2) AS cart_to_purchase_pct,
       ROUND(100.0 * purchasers / NULLIF(visitors,0),2) AS overall_conversion_pct
FROM funnel;

-- Funnel by month (event-based; customers may appear in more than one stage).
SELECT DATE_FORMAT(event_date,'%Y-%m') AS activity_month,
       COUNT(DISTINCT CASE WHEN event_type='Visit' THEN customer_id END) AS visitors,
       COUNT(DISTINCT CASE WHEN event_type='View' THEN customer_id END) AS viewers,
       COUNT(DISTINCT CASE WHEN event_type='Cart' THEN customer_id END) AS cart_users,
       COUNT(DISTINCT CASE WHEN event_type='Purchase' THEN customer_id END) AS purchasers
FROM customer_events
GROUP BY activity_month
ORDER BY activity_month;

-- 4. RFM ANALYSIS: detailed table with customer value.
WITH rfm AS (
  SELECT c.customer_id,
         MAX(o.order_date) AS last_order_date,
         DATEDIFF('2026-01-01', MAX(o.order_date)) AS recency_days,
         COUNT(o.order_id) AS frequency,
         SUM(o.quantity * o.price) AS monetary_value
  FROM customers c
  JOIN orders o ON o.customer_id=c.customer_id AND o.payment_status='Completed'
  GROUP BY c.customer_id
)
SELECT customer_id, last_order_date, recency_days, frequency,
       ROUND(monetary_value,2) AS monetary_value,
       CASE WHEN recency_days <= 30 THEN 'Recent'
            WHEN recency_days <= 90 THEN 'Warm'
            ELSE 'Lapsed' END AS recency_group,
       CASE WHEN frequency >= 5 THEN 'Frequent'
            WHEN frequency >= 2 THEN 'Repeat'
            ELSE 'One-time' END AS frequency_group,
       CASE WHEN monetary_value >= 15000 THEN 'High value'
            WHEN monetary_value >= 5000 THEN 'Medium value'
            ELSE 'Low value' END AS value_group
FROM rfm
ORDER BY monetary_value DESC;

-- 5. RETENTION & CHURN: monthly repeat activity and a simple 90-day inactivity flag.
WITH last_purchase AS (
  SELECT c.customer_id, MAX(o.order_date) AS last_order_date
  FROM customers c
  LEFT JOIN orders o ON o.customer_id=c.customer_id AND o.payment_status='Completed'
  GROUP BY c.customer_id
)
SELECT COUNT(*) AS customers_with_no_completed_orders_or_history,
       SUM(last_order_date IS NOT NULL) AS customers_ever_purchased,
       SUM(last_order_date < '2025-10-03') AS inactive_90_plus_days,
       ROUND(100.0 * SUM(last_order_date < '2025-10-03') /
             NULLIF(SUM(last_order_date IS NOT NULL),0),2) AS churn_proxy_pct
FROM last_purchase;

-- Month-over-month returning customer rate.
WITH monthly AS (
  SELECT DISTINCT customer_id, DATE_FORMAT(order_date,'%Y-%m-01') AS order_month
  FROM orders WHERE payment_status='Completed'
),
with_previous AS (
  SELECT m.customer_id, m.order_month,
         LAG(m.order_month) OVER (PARTITION BY m.customer_id ORDER BY m.order_month) AS previous_order_month
  FROM monthly m
)
SELECT order_month,
       COUNT(*) AS active_customers,
       SUM(previous_order_month IS NOT NULL) AS returning_customers,
       ROUND(100.0 * SUM(previous_order_month IS NOT NULL)/COUNT(*),2) AS returning_customer_pct
FROM with_previous
GROUP BY order_month
ORDER BY order_month;

-- 6. A/B TESTING: conversion rate and absolute lift by variant.
WITH variant_summary AS (
  SELECT variant, COUNT(*) AS assigned_customers,
         SUM(conversion) AS converted_customers,
         AVG(conversion) AS conversion_rate
  FROM marketing_experiments
  GROUP BY variant
)
SELECT variant, assigned_customers, converted_customers,
       ROUND(100*conversion_rate,2) AS conversion_rate_pct
FROM variant_summary;

-- Absolute percentage-point lift (Test minus Control).
WITH rates AS (
  SELECT
    AVG(CASE WHEN variant='Control' THEN conversion END) AS control_rate,
    AVG(CASE WHEN variant='Test' THEN conversion END) AS test_rate
  FROM marketing_experiments
)
SELECT ROUND(100*control_rate,2) AS control_conversion_pct,
       ROUND(100*test_rate,2) AS test_conversion_pct,
       ROUND(100*(test_rate-control_rate),2) AS absolute_lift_percentage_points,
       ROUND(100*(test_rate-control_rate)/NULLIF(control_rate,0),2) AS relative_lift_pct
FROM rates;

-- BUSINESS INSIGHT QUERIES
-- Revenue by category and city.
SELECT c.city, o.category, SUM(o.quantity*o.price) AS revenue
FROM orders o JOIN customers c USING(customer_id)
WHERE o.payment_status='Completed'
GROUP BY c.city, o.category
ORDER BY revenue DESC;

-- Top 10 customers by lifetime completed revenue.
SELECT c.customer_id, c.customer_name,
       COUNT(o.order_id) AS completed_orders,
       ROUND(SUM(o.quantity*o.price),2) AS lifetime_revenue
FROM customers c JOIN orders o USING(customer_id)
WHERE o.payment_status='Completed'
GROUP BY c.customer_id, c.customer_name
ORDER BY lifetime_revenue DESC
LIMIT 10;
