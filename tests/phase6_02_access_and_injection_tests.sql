-- =====================================================================
-- Student   : Kevin Bizimana
-- Student ID: 29005
-- Group     : tue
-- Project   : Rwanda Community Water Point Functionality and
--             Maintenance Tracking System
-- PDB       : tue_29005_kevin_waterpoint_db
-- File      : tests/phase6_02_access_and_injection_tests.sql
-- Purpose   : Phase VI tests - a user without privileges is blocked;
--             officers cannot touch tables directly or move the test
--             clock; denied attempts carry the REAL user name; an SQL
--             injection attempt works against a deliberately unsafe
--             function and FAILS against the real procedure.
-- Run as    : kevin_admin, after: SQL> DEFINE lab_pwd = <your_password>
-- =====================================================================
SET LINESIZE 200 PAGESIZE 100 FEEDBACK ON SERVEROUTPUT ON VERIFY OFF
WHENEVER SQLERROR CONTINUE
DEFINE pdb = localhost:1521/tue_29005_kevin_waterpoint_db

PROMPT ===================== A. ACCESS CONTROL =====================
PROMPT --- A1. wp_intruder (CREATE SESSION only) tries to read and to run the API
CONNECT wp_intruder/"&&lab_pwd"@&&pdb
SELECT SYS_CONTEXT('USERENV','CON_NAME') pdb, USER FROM dual;
SELECT COUNT(*) FROM kevin_admin.water_point;
SELECT COUNT(*) FROM kevin_admin.vw_open_tickets;
VARIABLE x NUMBER
VARIABLE y VARCHAR2(1)
EXEC kevin_admin.prc_restock_part('TAP-BIB-15', 1, :x, :y)
DELETE FROM kevin_admin.audit_log;

PROMPT --- A2. wp_viewer can read views but cannot change anything
CONNECT wp_viewer/"&&lab_pwd"@&&pdb
SELECT district, total_points, functionality_pct FROM kevin_admin.vw_district_functionality
WHERE district IN ('Rulindo','Gicumbi');
UPDATE kevin_admin.water_point SET current_status = 'FUNCTIONAL' WHERE wp_id = 1;
SELECT COUNT(*) FROM kevin_admin.audit_log;

PROMPT --- A3. wp_officer: no direct table DML, no test clock; API call on a weekday is denied and logged as WP_OFFICER
CONNECT wp_officer/"&&lab_pwd"@&&pdb
INSERT INTO kevin_admin.maint_ticket (ticket_ref, wp_id, fault_category, sla_due_at) VALUES ('X', 1, 'LEAK', SYSDATE + 7);
EXEC kevin_admin.pkg_restriction.set_test_date(DATE '2026-12-12')
DECLARE
  v_ref VARCHAR2(20); v_out VARCHAR2(20);
BEGIN
  kevin_admin.pkg_waterpoint_maint.register_fault('6GCF8VMP+G67', 'APP', 'LEAK', '0788555222', 'officer test', v_ref, v_out);
  DBMS_OUTPUT.PUT_LINE('Officer: ' || v_out || ' ' || v_ref || ' (today is a weekend, allowed)');
  ROLLBACK;
END;
/

PROMPT --- A4. wp_auditor sees the attempts with the user who made them
CONNECT wp_auditor/"&&lab_pwd"@&&pdb
COLUMN db_user FORMAT A12
COLUMN table_name FORMAT A14
COLUMN reason FORMAT A60
SELECT audit_id, db_user, TO_CHAR(action_time,'YYYY-MM-DD HH24:MI:SS') at, table_name, operation, result, reason
FROM   kevin_admin.vw_audit_log ORDER BY audit_id DESC FETCH FIRST 3 ROWS ONLY;

PROMPT ===================== B. SQL INJECTION =====================
CONNECT kevin_admin/kevin@&&pdb
PROMPT --- B1. A deliberately UNSAFE function (string concatenation) - created only for this test
CREATE OR REPLACE FUNCTION fn_count_points_unsafe (p_district IN VARCHAR2) RETURN NUMBER IS
  v_n NUMBER;
BEGIN
  EXECUTE IMMEDIATE 'SELECT COUNT(*) FROM vw_water_point_details WHERE district = ''' || p_district || ''''
  INTO v_n;
  RETURN v_n;
END;
/
COLUMN input FORMAT A40
SELECT 'Rulindo' input, fn_count_points_unsafe('Rulindo') points FROM dual;
PROMPT Injection: the input closes the quote and adds OR '1'='1 -> counts EVERY district (data leak)
SELECT q'[x' OR '1'='1]' input, fn_count_points_unsafe(q'[x' OR '1'='1]') points FROM dual;
DROP FUNCTION fn_count_points_unsafe;

PROMPT --- B2. The same attacks against the REAL code (bind variables + whitelist) FAIL
VARIABLE rc REFCURSOR
PROMPT Normal search: Rulindo, non-functional, code contains 6GCF7W, sorted by population
EXEC prc_search_water_points('Rulindo', 'NON_FUNCTIONAL', '6GCF7W', 'POPULATION', :rc)
SET PAGESIZE 8
PRINT rc
SET PAGESIZE 100
PROMPT Injection in a VALUE: treated as a district literally named "x' OR '1'='1" -> 0 rows
EXEC prc_search_water_points(q'[x' OR '1'='1]', NULL, NULL, 'CODE', :rc)
PRINT rc
PROMPT Injection in the SORT (cannot be a bind) -> refused by the whitelist (ORA-20003)
EXEC prc_search_water_points(NULL, NULL, NULL, 'wpdx_code; DROP TABLE audit_log', :rc)
PROMPT LIKE wildcard injection: "%" typed by the user is escaped -> 0 rows, not all rows
EXEC prc_search_water_points(NULL, NULL, '%', 'CODE', :rc)
PRINT rc
PROMPT Injection through the USSD code field: rejected by the format check (ORA-20001)
DECLARE
  v_ref VARCHAR2(20); v_out VARCHAR2(20);
BEGIN
  pkg_waterpoint_maint.register_fault(q'[6GCF8VMP+G67' OR 1=1 --]', 'USSD', 'LEAK', '0788555333', NULL, v_ref, v_out);
END;
/
SELECT COUNT(*) audit_rows_still_there FROM audit_log;
