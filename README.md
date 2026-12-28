# E-commerce Customer Behavior Analysis using MySQL

An end-to-end SQL portfolio project that explores e-commerce customer
behaviour through **5,000 synthetic records**. The project demonstrates
relational database design, data querying, intermediate-to-advanced SQL,
and business-oriented analysis.

## Project Overview

An e-commerce business wants to understand how customers discover
products, make purchases, return to the store, and respond to marketing
experiments.

This project uses MySQL to investigate six areas:

1.  **Cohort Analysis** -- compare purchasing activity across customer
    signup-month cohorts.
2.  **Customer Segmentation** -- group customers by demographics and
    purchasing behaviour.
3.  **Funnel Analysis** -- examine customer activity across Visit, View,
    Cart, and Purchase events.
4.  **RFM Analysis** -- assess customers using Recency, Frequency, and
    Monetary value.
5.  **Retention & Churn Analysis** -- identify repeat purchasers and
    customers with extended purchase inactivity.
6.  **A/B Testing** -- compare conversion rates between Control and Test
    groups.

## Dataset

The project contains exactly **5,000 synthetic rows** across four CSV
files. The data is generated for SQL learning and portfolio
demonstration; it is not real customer or company data.

  --------------------------------------------------------------------------------
  File                                                  Rows Description
  ----------------------------- ---------------------------- ---------------------
  `customers.csv`                                      1,000 Customer profile,
                                                             age, gender, city,
                                                             and signup date

  `orders.csv`                                         2,500 Orders, products,
                                                             quantities, prices,
                                                             and payment status

  `customer_events.csv`                                1,000 Customer activity
                                                             events: Visit, View,
                                                             Cart, Purchase

  `marketing_experiments.csv`                            500 Control/Test
                                                             assignment and
                                                             conversion outcome

  **Total**                                        **5,000** 
  --------------------------------------------------------------------------------

**Date coverage:** 2024-01-01 to 2025-12-31.

### Data model

`customer_id` connects the customer table to the three
activity/transaction tables.

``` text
                  customers
                customer_id (PK)
                       |
          +------------+-------------+
          |            |             |
        orders    customer_events  marketing_experiments
      customer_id  customer_id       customer_id
         (FK)         (FK)              (FK)
```

## Technology Stack

-   **Database:** MySQL 8.0+
-   **Query language:** SQL
-   **Database client:** MySQL Workbench
-   **Dataset format:** CSV

## Repository Structure

``` text
ecommerce-customer-behavior-sql/
│
├── customers.csv
├── orders.csv
├── customer_events.csv
├── marketing_experiments.csv
├── ecommerce_analysis_mysql.sql
└── README.md
```

## Getting Started

### 1. Requirements

-   MySQL Server 8.0 or later
-   MySQL Workbench (recommended)
-   The project CSV files and SQL script

### 2. Create the database and tables

1.  Open MySQL Workbench and connect to your MySQL server.
2.  Open `ecommerce_analysis_mysql.sql`.
3.  Execute the database and table creation statements at the beginning
    of the script.
4.  The script creates the database `ecommerce_customer_analysis` and
    the four related tables.

The tables use primary keys and foreign keys to maintain relationships.
The orders, events, and experiment tables reference
`customers.customer_id`.

### 3. Import the CSV files

Use **Table Data Import Wizard** in MySQL Workbench:

1.  In the Schemas panel, expand `ecommerce_customer_analysis`.
2.  Right-click the matching table and choose **Table Data Import
    Wizard**.
3.  Select the corresponding CSV file.
4.  Check that the CSV columns map to the correct table columns and date
    values are interpreted as `YYYY-MM-DD`.
5.  Complete the import.
6.  Repeat for all four tables.

Import in this order:

1.  `customers.csv`
2.  `orders.csv`
3.  `customer_events.csv`
4.  `marketing_experiments.csv`

Importing customers first ensures that referenced customer IDs exist
before importing related records.

### 4. Verify the imported data

Run:

``` sql
USE ecommerce_customer_analysis;

SELECT COUNT(*) AS total_customers FROM customers;
SELECT COUNT(*) AS total_orders FROM orders;
SELECT COUNT(*) AS total_events FROM customer_events;
SELECT COUNT(*) AS total_experiments FROM marketing_experiments;
```

Expected row counts: **1,000 customers, 2,500 orders, 1,000 events, and
500 experiments**.

## Analysis Questions

### 1. Cohort Analysis

-   How many customers belong to each signup-month cohort?
-   How many cohort members made a completed purchase in later months?
-   What is the monthly retention percentage for each cohort?

**SQL concepts:** CTEs, date formatting, `TIMESTAMPDIFF()`, joins, and
distinct counts.

### 2. Customer Segmentation

-   How are customers distributed across cities and age groups?
-   Which city and gender combinations generate the most completed-order
    revenue?
-   Which customers belong to high-value or at-risk RFM segments?

**SQL concepts:** `CASE`, `GROUP BY`, `HAVING`, joins, and window
functions.

### 3. Funnel Analysis

-   How many distinct customers performed each event?
-   What percentage of visitors viewed products, added items to cart,
    and recorded a purchase event?
-   How do event counts vary by month?

**SQL concepts:** conditional aggregation, `COUNT(DISTINCT)`, CTEs, and
`NULLIF()`.

### 4. RFM Analysis

-   When did each customer last make a completed purchase?
-   How frequently did each customer purchase?
-   How much completed-order revenue did each customer generate?
-   Which customers are Champions, Loyal Customers, At Risk, or need
    attention?

**SQL concepts:** aggregation, `DATEDIFF()`, `NTILE()`, CTEs, and
`CASE`.

### 5. Retention & Churn Analysis

-   How many customers have made at least one completed purchase?
-   Which customers have had no completed purchase for more than 90
    days?
-   What percentage of monthly active purchasers are returning
    customers?

**SQL concepts:** `LEFT JOIN`, `MAX()`, date calculations, `LAG()`, and
conditional aggregation.

### 6. A/B Testing

-   How many customers were assigned to each experiment variant?
-   What was the conversion rate for Control and Test?
-   What was the absolute percentage-point lift and relative lift?

**SQL concepts:** `AVG()`, conditional aggregation, CTEs, and percentage
calculations.

## Important Metric Definitions & Assumptions

-   **Completed-order revenue:** `quantity * price`, filtered to
    `payment_status = 'Completed'`. Cancelled and refunded orders are
    excluded from the revenue analyses.
-   **Cohort:** customers grouped by the month of their signup date.
    Monthly activity is based on distinct customers with at least one
    completed order.
-   **Funnel:** counts distinct customers with each event type. The
    generated events are not session-sequenced, so the funnel is a
    directional event-stage comparison, not a validated sequential
    session funnel.
-   **RFM analysis date:** the SQL script uses `2026-01-01` as a fixed
    reference date so results are reproducible.
-   **Churn proxy:** more than 90 days since the last completed purchase
    is treated as an inactivity-risk indicator. This is not proof of
    permanent churn.
-   **A/B test:** the experiment assignments and conversion outcomes are
    synthetic. A difference in conversion rates alone does not establish
    statistical significance or prove that the treatment caused the
    difference.

## Example SQL

Revenue by product category:

``` sql
SELECT
    category,
    SUM(quantity * price) AS total_revenue
FROM orders
WHERE payment_status = 'Completed'
GROUP BY category
ORDER BY total_revenue DESC;
```

Customers with more than three completed orders:

``` sql
SELECT
    customer_id,
    COUNT(*) AS completed_orders
FROM orders
WHERE payment_status = 'Completed'
GROUP BY customer_id
HAVING COUNT(*) > 3
ORDER BY completed_orders DESC;
```

## Business Value

The analyses can help an e-commerce team:

-   Understand how purchasing activity differs by customer cohort.
-   Identify customer groups and high-value customers.
-   Find customer journey stages that may need improvement.
-   Design retention and reactivation campaigns.
-   Compare marketing experiment outcomes using conversion metrics.
-   Support customer-focused decisions with reproducible SQL queries.

These are potential uses of the analysis. Any final business
recommendation should be based on the actual query results and
appropriate validation.

## How to Run the SQL Analysis

Open `ecommerce_analysis_mysql.sql` in MySQL Workbench. After creating
the tables and importing all four CSV files, execute the analysis
sections individually. The SQL file includes table creation, row-count
checks, all six analysis areas, and additional business insight queries.

## Author

**Priya Darshini P**

-   GitHub: [Priyaponraj](https://github.com/Priyaponraj)
-   Portfolio: [Personal
    Portfolio](https://priyaponraj.github.io/Priya.github.io/)

------------------------------------------------------------------------

*This project was created for learning, SQL practice, and data analyst
portfolio demonstration. All included data is synthetic.*
