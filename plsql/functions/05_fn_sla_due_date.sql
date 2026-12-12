-- =====================================================================
-- Student   : Kevin Bizimana
-- Student ID: 29005
-- Group     : tue
-- Project   : Rwanda Community Water Point Functionality and
--             Maintenance Tracking System
-- PDB       : tue_29005_kevin_waterpoint_db
-- File      : plsql/functions/05_fn_sla_due_date.sql
-- Purpose   : CALCULATION function. Repair deadline of a new ticket:
--             opened + SLA_DAYS_NON_FUNCTIONAL (no water) or
--             opened + SLA_DAYS_NEEDS_REPAIR (still gives water).
--             Fault categories that stop water count as NON_FUNCTIONAL.
-- Called by : pkg_waterpoint_maint.register_fault
-- =====================================================================
CREATE OR REPLACE FUNCTION fn_sla_due_date (
  p_opened_at      IN maint_ticket.opened_at%TYPE,
  p_fault_category IN maint_ticket.fault_category%TYPE
) RETURN DATE
IS
  v_days NUMBER;
BEGIN
  IF p_opened_at IS NULL THEN
    RAISE_APPLICATION_ERROR(-20003, 'Opening date is required to compute the SLA deadline.');
  END IF;
  IF p_fault_category IN ('NO_WATER','PIPE_BURST','PUMP_FAILURE','WATER_QUALITY') THEN
    v_days := TO_NUMBER(fn_get_param('SLA_DAYS_NON_FUNCTIONAL'));
  ELSIF p_fault_category IN ('LEAK','BROKEN_TAP','LOW_FLOW','OTHER') THEN
    v_days := TO_NUMBER(fn_get_param('SLA_DAYS_NEEDS_REPAIR'));
  ELSE
    RAISE_APPLICATION_ERROR(-20003, 'Unknown fault category "' || p_fault_category || '".');
  END IF;
  RETURN p_opened_at + v_days;
EXCEPTION
  WHEN VALUE_ERROR THEN   -- a parameter holds text that is not a number
    RAISE_APPLICATION_ERROR(-20010, 'SLA setting in SYSTEM_PARAMETER is not a number.');
END fn_sla_due_date;
/
SHOW ERRORS
