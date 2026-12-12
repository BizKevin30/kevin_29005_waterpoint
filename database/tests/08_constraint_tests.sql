-- =====================================================================
-- Student   : Kevin Bizimana
-- Student ID: 29005
-- Group     : tue
-- Project   : Rwanda Community Water Point Functionality and
--             Maintenance Tracking System
-- PDB       : tue_29005_kevin_waterpoint_db
-- File      : database/tests/08_constraint_tests.sql
-- Purpose   : Phase IV Task 3 - prove every constraint type works: each
--             statement below MUST fail with the Oracle error shown in
--             its comment. Then list all constraints and their status.
-- Run as    : kevin_admin @ tue_29005_kevin_waterpoint_db
-- =====================================================================
-- Nothing is changed: the script rolls back at the end.
-- =====================================================================
SET ECHO ON FEEDBACK ON LINESIZE 200 PAGESIZE 200
WHENEVER SQLERROR CONTINUE
SELECT SYS_CONTEXT('USERENV','CON_NAME') pdb, USER, TO_CHAR(SYSDATE,'YYYY-MM-DD HH24:MI') run_at FROM dual;

PROMPT ===== T1 PRIMARY KEY: duplicate param_name -> ORA-00001 pk_system_parameter
INSERT INTO system_parameter (param_name, param_value) VALUES ('SLA_DAYS_NON_FUNCTIONAL', '3');

PROMPT ===== T2 NOT NULL: water point without coordinates -> ORA-01400 nn_water_point_latitude
INSERT INTO water_point (wpdx_code, sector_id, latitude, longitude, reporting_org_id, last_status_date)
VALUES ('TEST-NN-1', (SELECT MIN(sector_id) FROM sector), NULL, 30.1, (SELECT MIN(org_id) FROM organization), SYSDATE);

PROMPT ===== T3 UNIQUE: second water point with an existing code -> ORA-00001 uq_water_point_wpdx_code
INSERT INTO water_point (wpdx_code, sector_id, latitude, longitude, reporting_org_id, last_status_date)
SELECT wpdx_code, sector_id, latitude, longitude, reporting_org_id, SYSDATE
FROM   water_point WHERE ROWNUM = 1;

PROMPT ===== T4 UNIQUE (composite): same sector name twice in one district -> ORA-00001 uq_sector_district_name
INSERT INTO sector (sector_name, district_id) SELECT sector_name, district_id FROM sector WHERE ROWNUM = 1;

PROMPT ===== T5 CHECK: coordinates outside Rwanda -> ORA-02290 ck_water_point_latitude
UPDATE water_point SET latitude = 1.95 WHERE ROWNUM = 1;

PROMPT ===== T6 CHECK: unknown status value -> ORA-02290 ck_water_point_status
UPDATE water_point SET current_status = 'BROKEN' WHERE ROWNUM = 1;

PROMPT ===== T7 CHECK (cross-column): CLOSED ticket without closed_at -> ORA-02290 ck_maint_ticket_closed_status
UPDATE maint_ticket SET closed_at = NULL WHERE status = 'CLOSED' AND ROWNUM = 1;

PROMPT ===== T8 CHECK (dates): SLA deadline before the ticket was opened -> ORA-02290 ck_maint_ticket_sla_due
UPDATE maint_ticket SET sla_due_at = opened_at - 1 WHERE ROWNUM = 1;

PROMPT ===== T9 CHECK: raw phone number instead of a SHA-256 hash -> ORA-02290 ck_fault_report_reporter_hash
UPDATE fault_report SET reporter_hash = '250788123456' WHERE ROWNUM = 1;

PROMPT ===== T10 CHECK: negative stock -> ORA-02290 ck_spare_part_stock_qty
UPDATE spare_part SET stock_qty = -1 WHERE ROWNUM = 1;

PROMPT ===== T11 FOREIGN KEY: ticket for a water point that does not exist -> ORA-02291 fk_maint_ticket_water_point
INSERT INTO maint_ticket (ticket_ref, wp_id, fault_category, sla_due_at) VALUES ('WP-TEST-FK', -99, 'LEAK', SYSDATE + 7);

PROMPT ===== T12 FOREIGN KEY (NO ACTION): delete a district that still has children -> ORA-02292 (first FK checked: fk_technician_district or fk_sector_district)
DELETE FROM district WHERE district_name = 'Rulindo';

PROMPT ===== T13 CHECK OPTION view: move a part out of vw_low_stock_parts -> ORA-01402
UPDATE vw_low_stock_parts SET stock_qty = 999 WHERE ROWNUM = 1;

PROMPT ===== T14 READ ONLY view: change a ticket through vw_open_tickets -> ORA-42399
UPDATE vw_open_tickets SET status = 'CLOSED' WHERE ROWNUM = 1;

PROMPT ===== T15 DEFAULT works (this one SUCCEEDS): omitted columns get their defaults
INSERT INTO organization (org_name) VALUES ('Test Default Org');
SELECT org_name, org_type FROM organization WHERE org_name = 'Test Default Org';
INSERT INTO maint_ticket (ticket_ref, wp_id, fault_category, sla_due_at)
VALUES ('WP-TEST-DEF', (SELECT MIN(wp_id) FROM water_point), 'LEAK', SYSDATE + 7);
SELECT ticket_ref, status, report_count, priority_score, data_origin,
       TO_CHAR(opened_at,'YYYY-MM-DD HH24:MI') opened_at
FROM   maint_ticket WHERE ticket_ref = 'WP-TEST-DEF';

ROLLBACK;

PROMPT ===== Constraint status from the data dictionary
COLUMN constraint_name FORMAT A36
COLUMN table_name FORMAT A18
COLUMN type FORMAT A4
SELECT table_name, constraint_name, constraint_type type, status, validated
FROM   user_constraints
WHERE  table_name NOT LIKE 'STG%' AND table_name NOT LIKE 'BIN$%'
ORDER  BY table_name, constraint_type, constraint_name;

PROMPT ===== Summary: any constraint not ENABLED/VALIDATED, or system-named? (expect no rows)
SELECT table_name, constraint_name, status, validated FROM user_constraints
WHERE  (status <> 'ENABLED' OR validated <> 'VALIDATED' OR constraint_name LIKE 'SYS_C%')
  AND  table_name IN (SELECT table_name FROM user_tables);
PROMPT (View constraints - ro_vw_open_tickets, ck_vw_low_stock_parts - are declarative and
PROMPT  always NOT VALIDATED in Oracle, so they are excluded from this check.)

SELECT constraint_type, COUNT(*) total FROM user_constraints
WHERE  table_name NOT LIKE 'BIN$%' GROUP BY constraint_type ORDER BY 1;
