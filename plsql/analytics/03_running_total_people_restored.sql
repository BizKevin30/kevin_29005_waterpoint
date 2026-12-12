-- =====================================================================
-- Student   : Kevin Bizimana
-- Student ID: 29005
-- Group     : tue
-- Project   : Rwanda Community Water Point Functionality and
--             Maintenance Tracking System
-- PDB       : tue_29005_kevin_waterpoint_db
-- File      : plsql/analytics/03_running_total_people_restored.sql
-- Purpose   : Window-function analysis. SUM() OVER (running total)
-- =====================================================================
SET LINESIZE 200 PAGESIZE 100 FEEDBACK ON
-- BUSINESS QUESTION: How many people have had their water restored since
-- the system went live, month by month (cumulative)?
-- DECISION: this is the impact figure reported to WASAC and funders;
-- a flattening curve shows the team is falling behind.
SELECT TO_CHAR(TRUNC(t.closed_at, 'MM'), 'YYYY-MM')               AS month,
       COUNT(*)                                                     AS repairs_closed,
       SUM(NVL(wp.population_served, 150))                          AS people_restored,
       SUM(SUM(NVL(wp.population_served, 150)))
           OVER (ORDER BY TRUNC(t.closed_at, 'MM')
                 ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW)  AS people_restored_to_date,
       SUM(COUNT(*)) OVER (ORDER BY TRUNC(t.closed_at, 'MM'))       AS repairs_to_date
FROM   maint_ticket t
JOIN   water_point wp ON wp.wp_id = t.wp_id
WHERE  t.status = 'CLOSED'
GROUP  BY TRUNC(t.closed_at, 'MM')
ORDER  BY 1;
