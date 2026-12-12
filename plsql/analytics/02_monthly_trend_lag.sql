-- =====================================================================
-- Student   : Kevin Bizimana
-- Student ID: 29005
-- Group     : tue
-- Project   : Rwanda Community Water Point Functionality and
--             Maintenance Tracking System
-- PDB       : tue_29005_kevin_waterpoint_db
-- File      : plsql/analytics/02_monthly_trend_lag.sql
-- Purpose   : Window-function analysis. LAG / LEAD (comparison with previous and next month)
-- =====================================================================
SET LINESIZE 200 PAGESIZE 100 FEEDBACK ON
-- BUSINESS QUESTION: Is the number of new faults going up or down month
-- by month, and is the repair backlog shrinking?
-- DECISION: a rising trend before the rainy season (Mar-May, Sep-Dec)
-- tells the manager to pre-position spare parts.
SELECT TO_CHAR(month, 'YYYY-MM')                                    AS month,
       tickets_opened,
       LAG(tickets_opened)  OVER (ORDER BY month)                   AS prev_month,
       tickets_opened - LAG(tickets_opened) OVER (ORDER BY month)   AS change,
       ROUND(100 * (tickets_opened - LAG(tickets_opened) OVER (ORDER BY month))
             / NULLIF(LAG(tickets_opened) OVER (ORDER BY month), 0), 1) AS change_pct,
       LEAD(tickets_opened) OVER (ORDER BY month)                   AS next_month,
       avg_downtime_days
FROM   vw_monthly_ticket_summary
ORDER  BY month;
