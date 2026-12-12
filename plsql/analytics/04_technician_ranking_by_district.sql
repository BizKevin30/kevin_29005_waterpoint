-- =====================================================================
-- Student   : Kevin Bizimana
-- Student ID: 29005
-- Group     : tue
-- Project   : Rwanda Community Water Point Functionality and
--             Maintenance Tracking System
-- PDB       : tue_29005_kevin_waterpoint_db
-- File      : plsql/analytics/04_technician_ranking_by_district.sql
-- Purpose   : Window-function analysis. ROW_NUMBER / NTILE with PARTITION BY
-- =====================================================================
SET LINESIZE 200 PAGESIZE 100 FEEDBACK ON
-- BUSINESS QUESTION: Inside each district, which technician closes jobs
-- fastest and within the SLA, and who is in the slowest quarter overall?
-- DECISION: the best technician per district mentors the others; the
-- slowest quartile is offered training (Phase I: officer assigns work).
COLUMN district FORMAT A12
COLUMN staff_code FORMAT A14
SELECT district, staff_code, jobs_closed, avg_days, within_sla_pct,
       ROW_NUMBER() OVER (PARTITION BY district ORDER BY within_sla_pct DESC, avg_days) AS rank_in_district,
       NTILE(4)     OVER (ORDER BY avg_days)                                          AS speed_quartile
FROM (
  SELECT d.district_name AS district, te.staff_code,
         COUNT(*)                                                     AS jobs_closed,
         ROUND(AVG(t.downtime_days), 1)                               AS avg_days,
         ROUND(100 * AVG(CASE WHEN t.closed_at <= t.sla_due_at THEN 1 ELSE 0 END), 1) AS within_sla_pct
  FROM   maint_ticket t
  JOIN   technician te ON te.technician_id = t.technician_id
  JOIN   district d    ON d.district_id = te.district_id
  WHERE  t.status = 'CLOSED'
  GROUP  BY d.district_name, te.staff_code
)
ORDER  BY district, rank_in_district;
