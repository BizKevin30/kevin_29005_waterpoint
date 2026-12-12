-- =====================================================================
-- Student   : Kevin Bizimana
-- Student ID: 29005
-- Group     : tue
-- Project   : Rwanda Community Water Point Functionality and
--             Maintenance Tracking System
-- PDB       : tue_29005_kevin_waterpoint_db
-- File      : plsql/functions/06_fn_is_valid_wp_code.sql
-- Purpose   : VALIDATION function. 'Y' when the code a reporter typed is
--             a well-formed WPdx code (8 chars + '+' + 2-3 chars, Plus
--             Code alphabet) AND exists in WATER_POINT, else 'N'.
--             Returns VARCHAR2, not BOOLEAN, so it also works in SQL and
--             from the Flask app before a report is submitted.
-- Called by : pkg_waterpoint_maint.register_fault, USSD menu, app form
-- =====================================================================
CREATE OR REPLACE FUNCTION fn_is_valid_wp_code (
  p_code IN water_point.wpdx_code%TYPE
) RETURN VARCHAR2
IS
  v_count PLS_INTEGER;
BEGIN
  -- format check first: rejects junk (and injection-style input) without touching the table
  IF p_code IS NULL
     OR NOT REGEXP_LIKE(UPPER(TRIM(p_code)), '^[23456789CFGHJMPQRVWX]{8}\+[23456789CFGHJMPQRVWX]{2,3}$') THEN
    RETURN 'N';
  END IF;
  SELECT COUNT(*) INTO v_count FROM water_point
  WHERE  UPPER(wpdx_code) = UPPER(TRIM(p_code));     -- uses idx_water_point_upper_code
  RETURN CASE WHEN v_count = 1 THEN 'Y' ELSE 'N' END;
EXCEPTION
  WHEN VALUE_ERROR THEN      -- input longer than wpdx_code%TYPE
    RETURN 'N';
END fn_is_valid_wp_code;
/
SHOW ERRORS
