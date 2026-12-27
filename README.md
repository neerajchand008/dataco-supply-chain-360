# DataCo Supply Chain 360 — Logistics & SLA Analytics Dashboard

### 🔗 Live Interactive Dashboard
**[View Live Power BI Report](https://app.powerbi.com/view?r=eyJrIjoiZjY2Y2U2MzctNWYxYS00NDUzLTk0NGQtNGNhODYyMmYxNWQxIiwidCI6ImM2ZTU0OWIzLTVmNDUtNDAzMi1hYWU5LWQ0MjQ0ZGM1YjJjNCJ9)**

An end-to-end Supply Chain & Logistics analytics project analyzing **180,519 orders (2015–2018)** to uncover shipping bottlenecks, quantify **Revenue at Risk**, and prioritize high-impact product categories using **Pareto (80/20) & ABC Risk Classification**.

## Dashboard Preview

### Page 1: Executive Overview
![Executive Overview](images/executive_overview.png)
*Tracks overall SLA health, Revenue at Risk, shipping mode performance, and top high-risk product categories.*

### Page 2: SLA & Pareto 80/20 Deep-Dive
![SLA and Pareto Deep-Dive](images/sla_pareto_deep_dive.png)
*Dynamic DAX Pareto curve (`Cumulative Risk %`), color-coded ABC Risk tiers, and regional market comparison.*

---

## Business Problem
Late deliveries directly threaten revenue, customer retention, and 3PL/carrier SLA compliance. Instead of reviewing 50+ product categories and multiple shipping modes manually, this dashboard gives operations leaders a fast way to answer:
1. **Where are SLAs failing the most?**
2. **How much revenue is exposed to late delivery risk?**
3. **Which few product categories drive ~80% of the financial risk?**

---

## Key Metrics & Insights
* **Late Delivery Risk %:** **54.83%** (98,977 late orders out of 180,519 total)
* **Revenue at Risk (RAR):** **$20.13M** out of $36.78M total sales (~54.7% risk share)
* **Average Delay:** **0.57 days** across all shipments
* **Shipping Mode Bottleneck:** **First Class** and **Second Class** carry the highest SLA failure rates compared to **Standard Class**, highlighting unrealistic scheduled lead times for expedited tiers.
* **Pareto 80/20 Finding:** A small set of **Class A** categories (led by **Fishing**, **Cleats**, **Camping & Hiking**, and **Cardio Equipment**) drives roughly **80%** of total Revenue at Risk—making them the top priority for carrier audits and buffer-stock planning.

---

## Tech Stack & Data Model
* **Excel:** Initial data auditing, profiling, and null/outlier checks
* **SQL (MySQL):** Data cleaning, star-schema modeling (`fact_orders`, `dim_products`, `dim_customers`, `dim_shipping`, `dim_date`), and exploratory KPI queries
* **Power BI & DAX:** Interactive two-page report, dynamic context-aware KPI cards, conditional formatting, synced slicers, and custom Pareto/ABC DAX measures

### DAX Measures (`ALL_measures`)
All KPI, SLA, and Pareto calculations are centralized in a dedicated `ALL_measures` table.

<details>
<summary><b>Click to expand all DAX formulas</b></summary>

#### Core Sales & Order Metrics
```dax
Total_orders = COUNTROWS(fact_orders)

Total_sales = SUM(fact_orders[sales])

Total_profit = SUM(fact_orders[order_profit_per_order])


SLA & Delivery Performance Metrics :-

Late Deliveries =
CALCULATE(
    [Total_orders],
    fact_orders[late_delivery_risk] = 1
)

Late delivery% =
DIVIDE([Late Deliveries], [Total_orders], 0)

On-Time Delivery % =
1 - [Late delivery%]

Avg Delay Days =
AVERAGE(fact_orders[days_real])

Revenue at Risk =
CALCULATE(
    [Total_sales],
    fact_orders[late_delivery_risk] = 1
)


Pareto (80/20) & ABC Risk Classification:-

Cumulative Risk % =
VAR _CurrRisk = [Revenue at Risk]
VAR _AllRisk  = CALCULATE([Revenue at Risk], ALLSELECTED(dim_products[category_name]))
VAR _RunRisk  =
    SUMX(
        FILTER(
            ALLSELECTED(dim_products[category_name]),
            [Revenue at Risk] >= _CurrRisk
        ),
        [Revenue at Risk]
    )
RETURN
    DIVIDE(_RunRisk, _AllRisk, 0)

ABC Risk Class =
VAR _Cum = [Cumulative Risk %]
RETURN
    SWITCH(
        TRUE(),
        ISBLANK(_Cum), BLANK(),
        _Cum <= 0.80, "Class A (Top 80%)",
        _Cum <= 0.95, "Class B (Next 15%)",
        "Class C (Bottom 5%)"
    )

Dynamic KPI Card Sub-Labels:-
KPI_Sub_LDR =
"On-Time: " & FORMAT([On-Time Delivery %], "0.00%") &
"  |  Late Orders: " & FORMAT([Late Deliveries], "#,##0")

KPI_Sub_RAR =
"Total Sales: " & FORMAT([Total_sales], "$#,##0,,.00M") &
"  |  Risk Share: " & FORMAT(DIVIDE([Revenue at Risk], [Total_sales], 0), "0.0%")

KPI_Sub_Delay =
"Total Orders: " & FORMAT([Total_orders], "#,##0") &
"  |  Total Profit: " & FORMAT([Total_profit], "$#,##0,,.00M")
```
### Page 1: Executive Overview
![Executive Overview](Images/Screenshot%202026-12-28%20004912.png)
*Tracks overall SLA health, Revenue at Risk, shipping mode performance, and top high-risk product categories.*

### Page 2: SLA & Pareto 80/20 Deep-Dive
![SLA and Pareto Deep-Dive](Images/Screenshot%202026-12-28%20005023.png)
*Dynamic DAX Pareto curve (`Cumulative Risk %`), color-coded ABC Risk tiers, and regional market comparison.*


Actionable Recommendations
1.Recalibrate Expedited SLAs: Review carrier contracts and realistic transit windows for First Class and Second Class tiers to cut chronic SLA breaches.

2.Focus on Class A Categories: Prioritize safety-stock buffering and carrier allocation for the top ~80% Revenue-at-Risk categories (Fishing, Cleats, Camping & Hiking) before spending effort on low-impact Class C items.

3.Monitor High-Risk Markets: Track regional SLA shifts quarterly to catch localized fulfillment bottlenecks early.

Author
Neeraj Kumar

Supply Chain & Data Analyst | Excel • SQL (MySQL) • Power BI • Python

Ambala Cantt, Haryana, India
