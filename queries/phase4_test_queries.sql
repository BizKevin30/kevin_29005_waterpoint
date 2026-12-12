-- =====================================================================
-- Student   : Kevin Bizimana
-- Student ID: 29005
-- Group     : tue
-- Project   : Rwanda Community Water Point Functionality and
--             Maintenance Tracking System
-- PDB       : tue_29005_kevin_waterpoint_db
-- File      : queries/phase4_test_queries.sql
-- Purpose   : Phase IV test queries: joins, GROUP BY, subqueries and views (copied from database/tests/10_validation.sql section 4-5 so they can be run on their own).
-- Run as    : kevin_admin
-- =====================================================================
SET LINESIZE 200 PAGESIZE 100 FEEDBACK ON
PROMPT ===== 4. Test queries =====
PROMPT -- 4a JOIN (5 tables): the 10 highest-priority open tickets with location
COLUMN district FORMAT A12
COLUMN sector FORMAT A14
COLUMN technician FORMAT A14
SELECT t.ticket_ref, t.status, t.fault_category, t.priority_score,
       d.district_name district, s.sector_name sector, te.staff_code technician,
       TO_CHAR(t.sla_due_at,'YYYY-MM-DD') sla_due
FROM   maint_ticket t
JOIN   water_point wp ON wp.wp_id = t.wp_id
JOIN   sector s       ON s.sector_id = wp.sector_id
JOIN   district d     ON d.district_id = s.district_id
LEFT JOIN technician te ON te.technician_id = t.technician_id
WHERE  t.status IN ('OPEN','ASSIGNED','IN_PROGRESS')
ORDER  BY t.priority_score DESC
FETCH FIRST 10 ROWS ONLY;

PROMPT -- 4b GROUP BY: tickets, average downtime and repair cost per fault category
SELECT t.fault_category, COUNT(DISTINCT t.ticket_id) tickets,
       ROUND(AVG(t.downtime_days),1) avg_downtime_days,
       ROUND(SUM(r.labour_cost_rwf)) labour_rwf
FROM   maint_ticket t LEFT JOIN repair_activity r ON r.ticket_id = t.ticket_id
GROUP  BY t.fault_category ORDER BY tickets DESC;

PROMPT -- 4c GROUP BY + HAVING: reporting channels used more than 100 times
SELECT channel, COUNT(*) reports FROM fault_report GROUP BY channel HAVING COUNT(*) > 100 ORDER BY 2 DESC;

PROMPT -- 4d SUBQUERY: water points with more than one survey/flow-test whose last status is still not functional
SELECT COUNT(*) repeat_problem_points FROM water_point wp
WHERE  wp.current_status <> 'FUNCTIONAL'
  AND  (SELECT COUNT(*) FROM inspection i WHERE i.wp_id = wp.wp_id) > 1;

PROMPT -- 4e SUBQUERY (correlated): technicians whose average repair time beats their district average
COLUMN staff_code FORMAT A14
SELECT te.staff_code, d.district_name district,
       ROUND(AVG(t.downtime_days),1) my_avg
FROM   technician te JOIN district d ON d.district_id = te.district_id
JOIN   maint_ticket t ON t.technician_id = te.technician_id AND t.status = 'CLOSED'
GROUP  BY te.staff_code, d.district_name, te.district_id
HAVING AVG(t.downtime_days) < (SELECT AVG(t2.downtime_days) FROM maint_ticket t2
                               JOIN technician te2 ON te2.technician_id = t2.technician_id
                               WHERE te2.district_id = te.district_id AND t2.status = 'CLOSED')
ORDER  BY my_avg FETCH FIRST 10 ROWS ONLY;

PROMPT -- 4f SUBQUERY (IN): spare parts never used yet
SELECT part_code, part_name FROM spare_part
WHERE  part_id NOT IN (SELECT part_id FROM part_usage);

PROMPT ===== 5. Views =====
COLUMN province FORMAT A18
SELECT * FROM vw_district_functionality ORDER BY total_points DESC FETCH FIRST 8 ROWS ONLY;
SELECT TO_CHAR(month,'YYYY-MM') month, tickets_opened, tickets_closed, sla_breaches, avg_downtime_days
FROM   vw_monthly_ticket_summary ORDER BY month;
COLUMN wpdx_code FORMAT A14
SELECT ticket_ref, status, priority_score, days_open, is_overdue, wpdx_code, district, technician
FROM   vw_open_tickets ORDER BY priority_score DESC FETCH FIRST 8 ROWS ONLY;
COLUMN reporting_org FORMAT A18
COLUMN technology FORMAT A18
SELECT wpdx_code, province, district, sector, technology, reporting_org, current_status
FROM   vw_water_point_details FETCH FIRST 5 ROWS ONLY;
SELECT * FROM vw_low_stock_parts;

