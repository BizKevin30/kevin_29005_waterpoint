-- =====================================================================
-- Student   : Kevin Bizimana
-- Student ID: 29005
-- Group     : tue
-- Project   : Rwanda Community Water Point Functionality and
--             Maintenance Tracking System
-- PDB       : tue_29005_kevin_waterpoint_db
-- File      : plsql/analytics/01_rank_districts_by_downtime.sql
-- Purpose   : Window-function analysis. RANK / DENSE_RANK
-- =====================================================================
SET LINESIZE 200 PAGESIZE 100 FEEDBACK ON
-- BUSINESS QUESTION: Which districts leave people without water the
-- longest, and how do they compare with the national average?
-- DECISION: WASAC sends extra technicians / spare-part stock to the
-- districts ranked at the top.
COLUMN district FORMAT A12
SELECT district,
       closed_tickets,
       avg_downtime_days,
       ROUND(AVG(avg_downtime_days) OVER (), 1)                 AS national_avg,
       RANK()       OVER (ORDER BY avg_downtime_days DESC)      AS downtime_rank,
       DENSE_RANK() OVER (ORDER BY sla_breach_pct DESC)         AS breach_rank,
       sla_breach_pct
FROM (
  SELECT d.district_name AS district,
         COUNT(*)                                   AS closed_tickets,
         ROUND(AVG(t.downtime_days), 1)             AS avg_downtime_days,
         ROUND(100 * AVG(CASE WHEN t.closed_at > t.sla_due_at THEN 1 ELSE 0 END), 1) AS sla_breach_pct
  FROM   maint_ticket t
  JOIN   water_point wp ON wp.wp_id = t.wp_id
  JOIN   sector s       ON s.sector_id = wp.sector_id
  JOIN   district d     ON d.district_id = s.district_id
  WHERE  t.status = 'CLOSED'
  GROUP  BY d.district_name
  HAVING COUNT(*) >= 5                 -- ignore districts with too few tickets to rank fairly
)
ORDER  BY downtime_rank;
