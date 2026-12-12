-- =====================================================================
-- Student   : Kevin Bizimana
-- Student ID: 29005
-- Group     : tue
-- Project   : Rwanda Community Water Point Functionality and
--             Maintenance Tracking System
-- PDB       : tue_29005_kevin_waterpoint_db
-- File      : plsql/packages/10_pkg_waterpoint_maint_spec.sql
-- Purpose   : Package SPEC - the public API of the fault-to-repair
--             process (Phase I): register -> assign -> repair -> close.
--             Only what callers (Flask app, USSD gateway, officers) need
--             is declared here; helpers stay private in the body.
-- Run as    : kevin_admin
-- =====================================================================
-- Ticket references use their own sequence (simulated tickets used
-- WP-2026-000001 .. 001069; live tickets start at 010000).
BEGIN
  EXECUTE IMMEDIATE 'CREATE SEQUENCE seq_ticket_ref START WITH 10000 INCREMENT BY 1 NOCACHE';
EXCEPTION WHEN OTHERS THEN IF SQLCODE <> -955 THEN RAISE; END IF;   -- ORA-00955 already exists
END;
/

CREATE OR REPLACE PACKAGE pkg_waterpoint_maint
AUTHID DEFINER
IS
  -- ---------- user-defined exceptions (one error number each) ----------
  e_invalid_code        EXCEPTION;  PRAGMA EXCEPTION_INIT(e_invalid_code,       -20001);
  e_duplicate_report    EXCEPTION;  PRAGMA EXCEPTION_INIT(e_duplicate_report,   -20002);
  e_invalid_input       EXCEPTION;  PRAGMA EXCEPTION_INIT(e_invalid_input,      -20003);
  e_ticket_state        EXCEPTION;  PRAGMA EXCEPTION_INIT(e_ticket_state,       -20004);
  e_no_technician       EXCEPTION;  PRAGMA EXCEPTION_INIT(e_no_technician,      -20005);
  e_insufficient_stock  EXCEPTION;  PRAGMA EXCEPTION_INIT(e_insufficient_stock, -20006);

  -- Fault report from USSD / SMS / app / field visit.
  -- Creates a report + ticket, or links the report to the point's open
  -- ticket (p_outcome = 'NEW_TICKET' | 'LINKED'). Does NOT commit.
  PROCEDURE register_fault (
    p_wp_code     IN  water_point.wpdx_code%TYPE,
    p_channel     IN  fault_report.channel%TYPE,
    p_category    IN  fault_report.fault_category%TYPE,
    p_phone       IN  VARCHAR2,
    p_description IN  fault_report.description%TYPE DEFAULT NULL,
    p_ticket_ref  OUT maint_ticket.ticket_ref%TYPE,
    p_outcome     OUT VARCHAR2
  );

  -- Assign the active technician of the point's district with the fewest
  -- open jobs (explicit cursor). Does NOT commit.
  PROCEDURE assign_technician (
    p_ticket_id   IN  maint_ticket.ticket_id%TYPE,
    p_staff_code  OUT technician.staff_code%TYPE,
    p_open_jobs   OUT PLS_INTEGER
  );

  -- Record a repair visit with the parts used, e.g. p_parts => 'TAP-BIB-15:2,FIT-COUP-25:1'.
  -- Stock is checked and reduced; if any part is short, the whole visit
  -- is undone (SAVEPOINT) and e_insufficient_stock is raised.
  -- PASS flow test -> ticket RESOLVED and point FUNCTIONAL. Does NOT commit.
  PROCEDURE record_repair (
    p_ticket_id   IN  maint_ticket.ticket_id%TYPE,
    p_work_done   IN  repair_activity.work_done%TYPE,
    p_hours       IN  repair_activity.labour_hours%TYPE,
    p_flow_test   IN  repair_activity.flow_test_result%TYPE,
    p_parts       IN  VARCHAR2 DEFAULT NULL,
    p_repair_id   OUT repair_activity.repair_id%TYPE,
    p_total_cost  OUT NUMBER
  );

  -- Community confirmation: 'Y' closes the ticket and returns downtime;
  -- 'N' reopens it for the technician. Does NOT commit.
  PROCEDURE close_ticket (
    p_ticket_id   IN  maint_ticket.ticket_id%TYPE,
    p_confirmed   IN  CHAR,
    p_downtime    OUT maint_ticket.downtime_days%TYPE
  );

  -- Small lookup for the app: ticket id from its reference.
  FUNCTION get_ticket_id (p_ticket_ref IN maint_ticket.ticket_ref%TYPE)
    RETURN maint_ticket.ticket_id%TYPE;
END pkg_waterpoint_maint;
/
SHOW ERRORS
