-- =====================================================================
-- Student   : Kevin Bizimana
-- Student ID: 29005
-- Group     : tue
-- Project   : Rwanda Community Water Point Functionality and
--             Maintenance Tracking System
-- PDB       : tue_29005_kevin_waterpoint_db
-- File      : plsql/triggers/07_security_roles_users.sql
-- Purpose   : Phase VI Task 6 - access control (least privilege).
--   wp_officer_role : district officer - runs the PL/SQL process, reads views.
--   wp_app_role     : the Flask app account - same as officer, nothing more.
--   wp_viewer_role  : managers/dashboard - read-only views.
--   wp_auditor_role : reads the audit log.
--   Nobody except the owner gets INSERT/UPDATE/DELETE on any table:
--   every change goes through procedures, so the weekday/holiday triggers
--   and the audit log can never be bypassed.
-- Run as    : kevin_admin (has DBA)
-- Passwords : NOT stored here. Define one before running, e.g.
--               SQL> DEFINE lab_pwd = <your_password>
--               SQL> @plsql/triggers/07_security_roles_users.sql
-- =====================================================================
SET ECHO ON
SET VERIFY OFF

-- clean re-run
BEGIN
  FOR u IN (SELECT username FROM dba_users
            WHERE username IN ('WP_OFFICER','WP_APP','WP_VIEWER','WP_AUDITOR','WP_INTRUDER')) LOOP
    EXECUTE IMMEDIATE 'DROP USER ' || u.username || ' CASCADE';
  END LOOP;
  FOR r IN (SELECT role FROM dba_roles
            WHERE role IN ('WP_OFFICER_ROLE','WP_APP_ROLE','WP_VIEWER_ROLE','WP_AUDITOR_ROLE')) LOOP
    EXECUTE IMMEDIATE 'DROP ROLE ' || r.role;
  END LOOP;
END;
/

-- an audit view without client IPs for the auditor role
CREATE OR REPLACE VIEW vw_audit_log AS
SELECT audit_id, db_user, action_time, rule_date, table_name, operation, result, reason, row_count
FROM   audit_log
WITH READ ONLY CONSTRAINT ro_vw_audit_log;

CREATE ROLE wp_viewer_role;
GRANT SELECT ON vw_water_point_details    TO wp_viewer_role;
GRANT SELECT ON vw_district_functionality TO wp_viewer_role;
GRANT SELECT ON vw_monthly_ticket_summary TO wp_viewer_role;
GRANT SELECT ON vw_open_tickets           TO wp_viewer_role;
GRANT EXECUTE ON fn_functionality_rate    TO wp_viewer_role;

CREATE ROLE wp_officer_role;
GRANT wp_viewer_role                       TO wp_officer_role;
GRANT SELECT ON vw_low_stock_parts         TO wp_officer_role;
GRANT EXECUTE ON pkg_waterpoint_maint      TO wp_officer_role;
GRANT EXECUTE ON prc_restock_part          TO wp_officer_role;
GRANT EXECUTE ON prc_search_water_points   TO wp_officer_role;
GRANT EXECUTE ON fn_is_valid_wp_code       TO wp_officer_role;
GRANT EXECUTE ON fn_downtime_days          TO wp_officer_role;

CREATE ROLE wp_app_role;
GRANT wp_officer_role                      TO wp_app_role;

CREATE ROLE wp_auditor_role;
GRANT SELECT ON vw_audit_log               TO wp_auditor_role;

CREATE USER wp_officer  IDENTIFIED BY "&&lab_pwd" DEFAULT TABLESPACE waterpoint_data QUOTA 0 ON waterpoint_data;
CREATE USER wp_app      IDENTIFIED BY "&&lab_pwd" DEFAULT TABLESPACE waterpoint_data QUOTA 0 ON waterpoint_data;
CREATE USER wp_viewer   IDENTIFIED BY "&&lab_pwd" DEFAULT TABLESPACE waterpoint_data QUOTA 0 ON waterpoint_data;
CREATE USER wp_auditor  IDENTIFIED BY "&&lab_pwd" DEFAULT TABLESPACE waterpoint_data QUOTA 0 ON waterpoint_data;
-- a user who can log in and nothing else: used to prove access is blocked
CREATE USER wp_intruder IDENTIFIED BY "&&lab_pwd" DEFAULT TABLESPACE waterpoint_data QUOTA 0 ON waterpoint_data;

GRANT CREATE SESSION TO wp_officer, wp_app, wp_viewer, wp_auditor, wp_intruder;
GRANT wp_officer_role TO wp_officer;
GRANT wp_app_role     TO wp_app;
GRANT wp_viewer_role  TO wp_viewer;
GRANT wp_auditor_role TO wp_auditor;

-- Proof: who can do what
COLUMN grantee FORMAT A16
COLUMN privilege FORMAT A10
COLUMN table_name FORMAT A30
SELECT grantee, privilege, table_name FROM dba_tab_privs
WHERE  owner = 'KEVIN_ADMIN' AND grantee LIKE 'WP%' ORDER BY grantee, table_name;
SELECT grantee, granted_role FROM dba_role_privs WHERE grantee LIKE 'WP%' ORDER BY 1;
-- nobody but the owner holds table DML (expect no rows)
SELECT grantee, privilege, table_name FROM dba_tab_privs
WHERE  owner = 'KEVIN_ADMIN' AND privilege IN ('INSERT','UPDATE','DELETE');
