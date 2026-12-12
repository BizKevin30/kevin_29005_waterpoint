-- =====================================================================
-- Student   : Kevin Bizimana
-- Student ID: 29005
-- Group     : tue
-- Project   : Rwanda Community Water Point Functionality and
--             Maintenance Tracking System
-- PDB       : tue_29005_kevin_waterpoint_db
-- File      : tests/phase6_01_rule_tests.sql
-- Purpose   : Phase VI tests - weekday DML denied, weekend allowed,
--             holiday denied, every attempt in AUDIT_LOG, clear message.
--             The rule depends on the date, so the audited test clock
--             (pkg_restriction.set_test_date) fixes "today" for each case.
-- Run as    : kevin_admin
-- =====================================================================
SET LINESIZE 200 PAGESIZE 100 FEEDBACK ON SERVEROUTPUT ON
WHENEVER SQLERROR CONTINUE
COLUMN pdb FORMAT A30
SELECT SYS_CONTEXT('USERENV','CON_NAME') pdb, USER,
       TO_CHAR(SYSDATE,'Dy YYYY-MM-DD HH24:MI','NLS_DATE_LANGUAGE=ENGLISH') real_clock FROM dual;

VARIABLE v_first_audit NUMBER
EXEC SELECT NVL(MAX(audit_id),0) INTO :v_first_audit FROM audit_log;

PROMPT ===== 0. Unit tests of fn_check_restriction (NULL = allowed) =====
COLUMN case_name FORMAT A48
COLUMN result FORMAT A45
SELECT 'Wed 09-Dec-2026'                          case_name, fn_check_restriction(DATE '2026-12-09') result FROM dual UNION ALL
SELECT 'Sat 12-Dec-2026 (weekend)',                          fn_check_restriction(DATE '2026-12-12') FROM dual UNION ALL
SELECT 'Sun 13-Dec-2026 (weekend)',                          fn_check_restriction(DATE '2026-12-13') FROM dual UNION ALL
SELECT 'Fri 25-Dec-2026 Christmas (weekday + holiday)',      fn_check_restriction(DATE '2026-12-25') FROM dual UNION ALL
SELECT 'Sat 26-Dec-2026 Boxing Day (holiday on weekend)',    fn_check_restriction(DATE '2026-12-26') FROM dual UNION ALL
SELECT 'Sat 02-Jan-2027, today=15-Dec (year boundary)',      fn_check_restriction(DATE '2027-01-02', DATE '2026-12-15') FROM dual UNION ALL
SELECT 'Sat 02-Jan-2027, today=01-Dec (outside window)',     fn_check_restriction(DATE '2027-01-02', DATE '2026-12-01') FROM dual UNION ALL
SELECT 'Mon 01-Feb-2027, today=31-Jan (month end)',          fn_check_restriction(DATE '2027-02-01', DATE '2027-01-31') FROM dual UNION ALL
SELECT 'Sat 04-Jul-2026 Liberation Day',                     fn_check_restriction(DATE '2026-07-04') FROM dual;

PROMPT
PROMPT ===== 1. Real clock today =====
PROMPT (on a Monday-Friday this INSERT is DENIED; on a weekend it is ALLOWED and rolled back)
INSERT INTO spare_part (part_code, part_name, unit_cost_rwf) VALUES ('TEST-REAL', 'Real clock test', 100);
ROLLBACK;

PROMPT
PROMPT ===== 2. WEEKDAY (test clock Wednesday 09-Dec-2026): INSERT, UPDATE, DELETE all DENIED =====
EXEC pkg_restriction.set_test_date(DATE '2026-12-09');
INSERT INTO spare_part (part_code, part_name, unit_cost_rwf) VALUES ('TEST-WED', 'Weekday test', 100);
UPDATE water_point SET population_served = population_served WHERE wp_id = 1;
DELETE FROM maint_ticket WHERE ticket_ref = 'WP-2026-000001';
PROMPT -- also through the PL/SQL API (an officer registering a fault on a weekday):
DECLARE
  v_ref maint_ticket.ticket_ref%TYPE; v_out VARCHAR2(20);
BEGIN
  pkg_waterpoint_maint.register_fault('6GCF8VMP+G67', 'USSD', 'LEAK', '0788555111', 'weekday test', v_ref, v_out);
END;
/

PROMPT
PROMPT ===== 3. WEEKEND (test clock Saturday 12-Dec-2026): INSERT ALLOWED =====
EXEC pkg_restriction.set_test_date(DATE '2026-12-12');
INSERT INTO spare_part (part_code, part_name, unit_cost_rwf) VALUES ('TEST-SAT', 'Weekend test', 100);
SELECT part_code, part_name FROM spare_part WHERE part_code = 'TEST-SAT';
UPDATE spare_part SET unit_cost_rwf = 150 WHERE part_code = 'TEST-SAT';
DELETE FROM spare_part WHERE part_code = 'TEST-SAT';
PROMPT -- the full process works on a weekend (then rolled back):
DECLARE
  v_ref maint_ticket.ticket_ref%TYPE; v_out VARCHAR2(20); v_staff technician.staff_code%TYPE; v_jobs PLS_INTEGER;
BEGIN
  pkg_waterpoint_maint.register_fault('6GCF8VMP+G67', 'USSD', 'LEAK', '0788555111', 'weekend test', v_ref, v_out);
  pkg_waterpoint_maint.assign_technician(pkg_waterpoint_maint.get_ticket_id(v_ref), v_staff, v_jobs);
  DBMS_OUTPUT.PUT_LINE('Weekend: ' || v_out || ' ' || v_ref || ' assigned to ' || v_staff);
END;
/
ROLLBACK;

PROMPT
PROMPT ===== 4. PUBLIC HOLIDAY on a weekend (test clock Saturday 26-Dec-2026, Boxing Day): DENIED =====
EXEC pkg_restriction.set_test_date(DATE '2026-12-26');
INSERT INTO spare_part (part_code, part_name, unit_cost_rwf) VALUES ('TEST-HOL', 'Holiday test', 100);

PROMPT
PROMPT ===== 5. Compound trigger: technician workload limit (weekend clock) =====
EXEC pkg_restriction.set_test_date(DATE '2026-12-12');
PROMPT Give one technician 30 open tickets in ONE statement -> rejected in AFTER STATEMENT (ORA-20102)
UPDATE maint_ticket SET technician_id = (SELECT MIN(technician_id) FROM technician), status = 'ASSIGNED'
WHERE  ticket_id IN (SELECT ticket_id FROM maint_ticket WHERE status = 'CLOSED' FETCH FIRST 30 ROWS ONLY);
ROLLBACK;
EXEC pkg_restriction.clear_test_date;

PROMPT
PROMPT ===== 6. Audit log: every attempt above, ALLOWED or DENIED, with the user =====
COLUMN db_user FORMAT A12
COLUMN table_name FORMAT A14
COLUMN reason FORMAT A62
COLUMN at FORMAT A19
SELECT audit_id, db_user, TO_CHAR(action_time,'YYYY-MM-DD HH24:MI:SS') at,
       TO_CHAR(rule_date,'Dy DD-Mon','NLS_DATE_LANGUAGE=ENGLISH') rule_day,
       table_name, operation, result, row_count, reason
FROM   audit_log WHERE audit_id > :v_first_audit ORDER BY audit_id;

PROMPT Denied attempts are still in the log although their changes were rolled back:
SELECT result, COUNT(*) attempts FROM audit_log WHERE audit_id > :v_first_audit GROUP BY result;
