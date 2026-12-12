-- =====================================================================
-- Student   : Kevin Bizimana
-- Student ID: 29005
-- Group     : tue
-- Project   : Rwanda Community Water Point Functionality and
--             Maintenance Tracking System
-- PDB       : tue_29005_kevin_waterpoint_db
-- File      : plsql/functions/02_fn_priority_score.sql
-- Purpose   : CALCULATION function. Priority of a repair:
--               people served / 100
--             x severity  (NON_FUNCTIONAL 1.0, NEEDS_REPAIR 0.5)
--             x (1 + days open / 7)        -> grows every week unrepaired
--             x (1 + 0.1 x extra reports)  -> more confirmations, more urgent
--             Unknown population uses DEFAULT_POPULATION.
-- Called by : pkg_waterpoint_maint.register_fault (new / linked report),
--             prc_escalate_overdue_tickets (nightly re-score), dashboard.
-- =====================================================================
CREATE OR REPLACE FUNCTION fn_priority_score (
  p_wp_id        IN water_point.wp_id%TYPE,
  p_days_open    IN NUMBER DEFAULT 0,
  p_report_count IN maint_ticket.report_count%TYPE DEFAULT 1
) RETURN maint_ticket.priority_score%TYPE
IS
  v_population water_point.population_served%TYPE;
  v_status     water_point.current_status%TYPE;
  v_weight     NUMBER;
BEGIN
  IF p_days_open < 0 OR p_report_count < 1 THEN
    RAISE_APPLICATION_ERROR(-20003, 'Priority needs days open >= 0 and at least one report.');
  END IF;

  SELECT NVL(population_served, TO_NUMBER(fn_get_param('DEFAULT_POPULATION'))), current_status
  INTO   v_population, v_status
  FROM   water_point WHERE wp_id = p_wp_id;

  v_weight := CASE v_status WHEN 'NON_FUNCTIONAL' THEN 1
                            WHEN 'NEEDS_REPAIR'   THEN 0.5
                            ELSE 0.25 END;   -- reported but last survey said functional
  RETURN ROUND(v_population / 100 * v_weight
               * (1 + NVL(p_days_open, 0) / 7)
               * (1 + 0.1 * (NVL(p_report_count, 1) - 1)), 2);
EXCEPTION
  WHEN NO_DATA_FOUND THEN
    RAISE_APPLICATION_ERROR(-20001, 'Water point id ' || p_wp_id || ' does not exist.');
END fn_priority_score;
/
SHOW ERRORS
