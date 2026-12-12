-- =====================================================================
-- Student   : Kevin Bizimana
-- Student ID: 29005
-- Group     : tue
-- Project   : Rwanda Community Water Point Functionality and
--             Maintenance Tracking System
-- PDB       : tue_29005_kevin_waterpoint_db
-- File      : plsql/functions/01_fn_get_param.sql
-- Purpose   : LOOKUP function. Returns a business setting (SLA days,
--             thresholds, labour rate) from SYSTEM_PARAMETER so no value
--             is hard-coded in PL/SQL (design question 3).
-- Called by : every other subprogram; the Flask app (settings page)
-- =====================================================================
CREATE OR REPLACE FUNCTION fn_get_param (
  p_name IN system_parameter.param_name%TYPE
) RETURN system_parameter.param_value%TYPE
IS
  v_value system_parameter.param_value%TYPE;
BEGIN
  SELECT param_value INTO v_value
  FROM   system_parameter
  WHERE  param_name = UPPER(TRIM(p_name));
  RETURN v_value;
EXCEPTION
  WHEN NO_DATA_FOUND THEN
    RAISE_APPLICATION_ERROR(-20010,
      'Setting "' || p_name || '" is missing from SYSTEM_PARAMETER. Ask the administrator to add it.');
END fn_get_param;
/
SHOW ERRORS
