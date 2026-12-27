USE dataco_logistics;

-- 1. Dimension: Customers (1 row per unique customer_id)
CREATE TABLE dim_customers AS
SELECT 
    customer_id,
    MAX(customer_fname) AS customer_fname,
    MAX(customer_lname) AS customer_lname,
    MAX(customer_segment) AS customer_segment,
    MAX(customer_city) AS customer_city,
    MAX(customer_state) AS customer_state,
    MAX(customer_country) AS customer_country
FROM raw_orders
GROUP BY customer_id;

ALTER TABLE dim_customers ADD PRIMARY KEY (customer_id);

-- 2. Dimension: Products (1 row per unique product_card_id)
CREATE TABLE dim_products AS
SELECT 
    product_card_id,
    MAX(product_name) AS product_name,
    MAX(category_id) AS category_id,
    MAX(category_name) AS category_name,
    MAX(department_id) AS department_id,
    MAX(department_name) AS department_name,
    MAX(product_price) AS product_price
FROM raw_orders
GROUP BY product_card_id;

ALTER TABLE dim_products ADD PRIMARY KEY (product_card_id);

-- 3. Dimension: Shipping Modes (lookup table for SLA targets)
CREATE TABLE dim_shipping AS
SELECT DISTINCT
    shipping_mode,
    days_scheduled AS standard_sla_days
FROM raw_orders;

-- 4. Fact Table: Orders (180,519 line items with clean DATETIME and Delay_Days)
CREATE TABLE fact_orders AS
SELECT
    order_item_id,
    order_id,
    STR_TO_DATE(order_date_str, '%m/%d/%Y %H:%i') AS order_date,
    STR_TO_DATE(shipping_date_str, '%m/%d/%Y %H:%i') AS shipping_date,
    customer_id,
    product_card_id,
    shipping_mode,
    delivery_status,
    order_status,
    payment_type,
    market,
    order_region,
    order_country,
    order_state,
    order_city,
    days_real,
    days_scheduled,
    (days_real - days_scheduled) AS delay_days,
    late_delivery_risk,
    order_item_quantity,
    sales,
    order_item_discount,
    order_item_total,
    order_profit_per_order
FROM raw_orders;

ALTER TABLE fact_orders ADD PRIMARY KEY (order_item_id);

SELECT 'fact_orders' AS table_name, COUNT(*) AS row_count FROM fact_orders
UNION ALL
SELECT 'dim_customers', COUNT(*) FROM dim_customers
UNION ALL
SELECT 'dim_products', COUNT(*) FROM dim_products
UNION ALL
SELECT 'dim_shipping', COUNT(*) FROM dim_shipping;

select * from fact_orders limit 100;
/*
Query 1 (Basic):
Using only the fact_orders table, write a SQL query to show for each shipping_mode:

total_orders (count of order_item_id)

late_orders (sum of late_delivery_risk)

avg_delay_days (average of delay_days, rounded to 2 decimal places)

*/

select shipping_mode,
	count(order_item_id) as total_orders , 
    sum(late_delivery_risk) as late_orders,
    round(avg(delay_days),2) as avg_delay_days
    from fact_orders group by shipping_mode ;
    
 select * from dim_products;
 select * from fact_orders limit 100;
 
 /*
Query 2 (Manager Mode): Top 10 Categories by Revenue at Risk
Your operations manager asks: "Which product categories have the highest dollar value of sales tied up in late deliveries?"

Join fact_orders (alias f) with dim_products (alias p) on product_card_id, and return:

p.category_name

total_sales — SUM(f.sales) rounded to 2 decimal places

revenue_at_risk — sum of f.sales only when f.late_delivery_risk = 1 (hint: SUM(CASE WHEN ... THEN ... ELSE 0 END))

late_delivery_pct — (SUM(f.late_delivery_risk) * 100.0 / COUNT(f.order_item_id)) rounded to 2 decimal places

Group by p.category_name, sort by revenue_at_risk from highest to lowest, and return the Top 10 (LIMIT 10).

*/
 
 select p.category_name , round(sum(f.sales),2) as Total_sales,
 round(sum(
			 case
				when f.late_delivery_risk=1 then f.sales else 0
			 end
			 ),2) as revenue_at_risk , 
 round(sum(f.late_delivery_risk)*100/count(f.order_item_id),2) as late_delivery_pct
 from dim_products p 
	join fact_orders f on p.product_card_id = f.product_card_id
    group by p.category_name order by revenue_at_risk desc limit 10;
select * from fact_orders limit 10;
/*
Query 3 (Manager Mode): Top 3 Worst-Performing Regions Per Year
Business Question: "For each year, which 3 order_regions had the highest late_delivery_pct?"

You can't do this with a simple LIMIT 3 because you want the Top 3 for every single year (2015, 2016, 2017, 2018). Break it into two small steps using CTEs:

CTE 1 (regional_sla): From fact_orders, group by YEAR(order_date) (call it order_year) and order_region, and calculate:

total_orders (COUNT(order_item_id))

late_delivery_pct (ROUND(SUM(late_delivery_risk) * 100.0 / COUNT(order_item_id), 2))

CTE 2 (ranked_regions): Select everything from regional_sla and add a rank column:

DENSE_RANK() OVER (PARTITION BY order_year ORDER BY late_delivery_pct DESC) AS rnk

Final SELECT: Pull all columns from ranked_regions WHERE rnk <= 3 and sort by order_year, rnk.

*/

with region_sla as (
	select year(order_date) order_year , order_region,
    count(order_item_id) as total_orders,
    round(sum(late_delivery_risk)*100/count(order_item_id),2) as late_delivery_pct
		from fact_orders group by order_year , order_region),
ranked_region as (
	select * , dense_rank() over(partition by order_year order by late_delivery_pct desc) as rnk from region_sla
)        
select * from ranked_region where rnk <=3;

select * from fact_orders limit 10;

/*
Query 4 (Manager Mode): Month-over-Month (MoM) Late Delivery Trend
Business Question: "How is our late_delivery_pct trending month-over-month? Did delays get better or worse compared to the previous month?"

Break it into two steps using a CTE:

CTE (monthly_sla): From fact_orders, group by DATE_FORMAT(order_date, '%Y-%m') (call it order_month) and calculate:

total_orders (COUNT(order_item_id))

late_delivery_pct (ROUND(SUM(late_delivery_risk) * 100.0 / COUNT(order_item_id), 2))

Final SELECT: From monthly_sla, return:

order_month

total_orders

late_delivery_pct

prev_month_pct — using LAG(late_delivery_pct) OVER (ORDER BY order_month)

mom_change — ROUND(late_delivery_pct - LAG(late_delivery_pct) OVER (ORDER BY order_month), 2)

Order by order_month.

*/

with monthly_sla as (
	select date_format(order_date , "%Y-%m") as order_month, 
    count(order_item_id) as total_orders,
    round(
    sum(late_delivery_risk)*100/count(order_item_id) ,2
    ) as late_delivery_pct
    from fact_orders group by order_month
)
select * ,
	LAG(late_delivery_pct) over(order by order_month) as prev_month_pct ,
    round(late_delivery_pct - LAG(late_delivery_pct) over(order by order_month),2) as mom_change
    from monthly_sla order by order_month asc;

/*
Query 5 (Manager Mode): ABC / Pareto Analysis (80/20 Rule)
Business Question: "Which product categories drive 80% of our total Revenue at Risk?"

This uses a Running Total Window Function (SUM() OVER)—one of the highest-value supply chain SQL patterns:

CTE 1 (cat_risk): Join fact_orders (f) and dim_products (p) on product_card_id, group by p.category_name, and calculate:

revenue_at_risk — ROUND(SUM(CASE WHEN f.late_delivery_risk = 1 THEN f.sales ELSE 0 END), 2)

CTE 2 (running_risk): Select category_name, revenue_at_risk, and add:

cumulative_risk — SUM(revenue_at_risk) OVER (ORDER BY revenue_at_risk DESC)

total_risk — SUM(revenue_at_risk) OVER ()

Final SELECT: From running_risk, return:

category_name

revenue_at_risk

cumulative_pct — ROUND(cumulative_risk * 100.0 / total_risk, 2)

abc_class — CASE WHEN (cumulative_risk * 100.0 / total_risk) <= 80 THEN 'A' WHEN (cumulative_risk * 100.0 / total_risk) <= 95 THEN 'B' ELSE 'C' END

*/

with cat_risk as (
	select p.category_name, 
    round(sum(case 
		when f.late_delivery_risk =1 then f.sales else 0
    end),2) as revenue_at_risk
    from fact_orders f join dim_products p on f.product_card_id = p.product_card_id
	group by p.category_name
),
running_risk as(
select category_name , revenue_at_risk ,
 sum(revenue_at_risk) over(order by revenue_at_risk desc) as cumulative_risk,
 sum(revenue_at_risk) over() as total_risk from cat_risk 
)
select category_name,revenue_at_risk , 
	round(sum(cumulative_risk)*100/total_risk,2) as cumulative_pct,
    CASE 
    WHEN (cumulative_risk * 100.0 / total_risk) <= 80 THEN 'A'
    WHEN (cumulative_risk * 100.0 / total_risk) <= 95 THEN 'B'
    ELSE 'C'
END AS abc_class from running_risk group by category_name,revenue_at_risk;










    
    
    
    
    
    
    
    
    




    