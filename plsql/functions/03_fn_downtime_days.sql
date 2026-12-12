-- =====================================================================
-- Student   : Kevin Bizimana
-- Student ID: 29005
-- Group     : tue
-- Project   : Rwanda Community Water Point Functionality and
--             Maintenance Tracking System
-- PDB       : tue_29005_kevin_waterpoint_db
-- File      : plsql/functions/03_fn_downtime_days.sql
-- Purpose   : CALCULATION function. Days a water point was (or still is)
--             without service for one ticket: closed - opened, or
--             now - opened while the ticket is open. REJECTED -> 0.
-- Called by : pkg_waterpoint_maint.close_ticket, analytics, dashboard
-- =====================================================================
CREATE OR REPLACE FUNCTION fn_downtime_days (
  p_ticket_id IN maint_ticket.ticket_id%TYPE,
  p_as_of     IN DATE DEFAULT SYSDATE
) RETURN maint_ticket.downtime_days%TYPE
IS
  v_opened maint_ticket.opened_at%TYPE;
  v_closed maint_ticket.closed_at%TYPE;
  v_status maint_ticket.status%TYPE;
BEGIN
  SELECT opened_at, closed_at, status INTO v_opened, v_closed, v_status
  FROM   maint_ticket WHERE ticket_id = p_ticket_id;

  IF v_status = 'REJECTED' THEN
    RETURN 0;
  END IF;
  RETURN ROUND(GREATEST(NVL(v_closed, p_as_of) - v_opened, 0), 1);
EXCEPTION
  WHEN NO_DATA_FOUND THEN
    RAISE_APPLICATION_ERROR(-20004, 'Ticket id ' || p_ticket_id || ' does not exist.');
END fn_downtime_days;
/
SHOW ERRORS
