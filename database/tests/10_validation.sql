-- =====================================================================
-- Student   : Kevin Bizimana
-- Student ID: 29005
-- Group     : tue
-- Project   : Rwanda Community Water Point Functionality and
--             Maintenance Tracking System
-- PDB       : tue_29005_kevin_waterpoint_db
-- File      : database/tests/10_validation.sql
-- Purpose   : Phase IV Tasks 5 and 10 - row counts staging vs tables,
--             orphan checks, constraint status, test queries (joins,
--             GROUP BY, subqueries, views) and an execution plan before
--             and after an index.
-- Run as    : kevin_admin @ tue_29005_kevin_waterpoint_db
-- =====================================================================
SET ECHO OFF FEEDBACK ON LINESIZE 200 PAGESIZE 200
SELECT SYS_CONTEXT('USERENV','CON_NAME') pdb, USER, TO_CHAR(SYSDATE,'YYYY-MM-DD HH24:MI') run_at FROM dual;

PROMPT ===== 1. Row counts: staging vs target (real data) =====
SELECT 'stg_wpdx_raw (raw file)'  source, COUNT(*) n FROM stg_wpdx_raw UNION ALL
SELECT 'stg_wpdx_clean (cleaned)',         COUNT(*)   FROM stg_wpdx_clean UNION ALL
SELECT 'water_point (WPDX)',               COUNT(*)   FROM water_point WHERE data_origin = 'WPDX' UNION ALL
SELECT 'inspection SURVEY (WPDX)',         COUNT(*)   FROM inspection WHERE data_origin = 'WPDX';
PROMPT Expected: all four equal (6114). Each raw record = one water point + its survey inspection.

PROMPT ===== 1b. Distinct values in staging vs lookup tables =====
SELECT 'province' t, (SELECT COUNT(DISTINCT clean_adm1) FROM stg_wpdx_clean) staging, (SELECT COUNT(*) FROM province) loaded FROM dual UNION ALL
SELECT 'district',   (SELECT COUNT(DISTINCT clean_adm2) FROM stg_wpdx_clean), (SELECT COUNT(*) FROM district) FROM dual UNION ALL
SELECT 'sector (district+name)', (SELECT COUNT(DISTINCT clean_adm2||'|'||clean_adm3) FROM stg_wpdx_clean), (SELECT COUNT(*) FROM sector) FROM dual UNION ALL
SELECT 'water_source_type', (SELECT COUNT(DISTINCT water_source_clean) FROM stg_wpdx_clean), (SELECT COUNT(*) FROM water_source_type) FROM dual UNION ALL
SELECT 'water_tech', (SELECT COUNT(DISTINCT water_tech_clean) FROM stg_wpdx_clean), (SELECT COUNT(*) FROM water_tech) FROM dual UNION ALL
SELECT 'organization (reporter+installer)', (SELECT COUNT(*) FROM (SELECT reporting_org FROM stg_wpdx_clean UNION SELECT installer FROM stg_wpdx_clean WHERE installer IS NOT NULL)), (SELECT COUNT(*) FROM organization) FROM dual;
PROMPT Raw file had 6 organisation spellings; 'WaterAid UK' was merged into 'WaterAid' -> 5.

PROMPT ===== 2. Orphan checks (every count must be 0) =====
SELECT 'water_point without sector' chk, COUNT(*) n FROM water_point wp WHERE NOT EXISTS (SELECT 1 FROM sector s WHERE s.sector_id = wp.sector_id) UNION ALL
SELECT 'sector without district', COUNT(*) FROM sector s WHERE NOT EXISTS (SELECT 1 FROM district d WHERE d.district_id = s.district_id) UNION ALL
SELECT 'inspection without water_point', COUNT(*) FROM inspection i WHERE NOT EXISTS (SELECT 1 FROM water_point wp WHERE wp.wp_id = i.wp_id) UNION ALL
SELECT 'ticket without water_point', COUNT(*) FROM maint_ticket t WHERE NOT EXISTS (SELECT 1 FROM water_point wp WHERE wp.wp_id = t.wp_id) UNION ALL
SELECT 'report with unknown ticket', COUNT(*) FROM fault_report f WHERE f.ticket_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM maint_ticket t WHERE t.ticket_id = f.ticket_id) UNION ALL
SELECT 'repair without ticket', COUNT(*) FROM repair_activity r WHERE NOT EXISTS (SELECT 1 FROM maint_ticket t WHERE t.ticket_id = r.ticket_id) UNION ALL
SELECT 'part_usage without part', COUNT(*) FROM part_usage pu WHERE NOT EXISTS (SELECT 1 FROM spare_part p WHERE p.part_id = pu.part_id) UNION ALL
SELECT 'escalation without ticket', COUNT(*) FROM escalation e WHERE NOT EXISTS (SELECT 1 FROM maint_ticket t WHERE t.ticket_id = e.ticket_id);

PROMPT ===== 3. Constraints still ENABLED and VALIDATED =====
SELECT status, validated, COUNT(*) constraints FROM user_constraints
WHERE table_name NOT LIKE 'BIN$%' GROUP BY status, validated;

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

PROMPT ===== 6. Execution plan BEFORE and AFTER composite index idx_fault_report_wp_reported =====
PROMPT Query run by register_fault on every new report: "is there already a report for this
PROMPT water point in the last 24 hours?"  (wp_id = :x AND reported_at > SYSDATE - 1)
SET FEEDBACK OFF
VARIABLE b_wp NUMBER
EXEC SELECT MIN(wp_id) INTO :b_wp FROM fault_report;
DROP INDEX idx_fault_report_wp_reported;
EXEC DBMS_STATS.GATHER_TABLE_STATS(USER, 'FAULT_REPORT', cascade => TRUE);
EXPLAIN PLAN SET STATEMENT_ID = 'BEFORE' FOR
  SELECT COUNT(*) FROM fault_report WHERE wp_id = :b_wp AND reported_at > SYSDATE - 1;
PROMPT ----- BEFORE (no index on wp_id: full table scan of FAULT_REPORT)
SELECT plan_table_output FROM TABLE(DBMS_XPLAN.DISPLAY('PLAN_TABLE','BEFORE','BASIC +ROWS +COST'));

CREATE INDEX idx_fault_report_wp_reported ON fault_report (wp_id, reported_at) TABLESPACE waterpoint_idx;
EXEC DBMS_STATS.GATHER_TABLE_STATS(USER, 'FAULT_REPORT', cascade => TRUE);
EXPLAIN PLAN SET STATEMENT_ID = 'AFTER' FOR
  SELECT COUNT(*) FROM fault_report WHERE wp_id = :b_wp AND reported_at > SYSDATE - 1;
PROMPT ----- AFTER (composite index: range scan, table not touched at all)
SELECT plan_table_output FROM TABLE(DBMS_XPLAN.DISPLAY('PLAN_TABLE','AFTER','BASIC +ROWS +COST'));
DELETE FROM plan_table WHERE statement_id IN ('BEFORE','AFTER');
COMMIT;
SET FEEDBACK ON
