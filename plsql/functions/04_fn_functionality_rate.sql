-- =====================================================================
-- Student   : Kevin Bizimana
-- Student ID: 29005
-- Group     : tue
-- Project   : Rwanda Community Water Point Functionality and
--             Maintenance Tracking System
-- PDB       : tue_29005_kevin_waterpoint_db
-- File      : plsql/functions/04_fn_functionality_rate.sql
-- Purpose   : CALCULATION function. % of water points FUNCTIONAL in one
--             district (by id), or nationally when p_district_id is NULL.
-- Called by : dashboard KPI tiles, monthly report, tests
-- =====================================================================
CREATE OR REPLACE FUNCTION fn_functionality_rate (
  p_district_id IN district.district_id%TYPE DEFAULT NULL
) RETURN NUMBER
IS
  v_total      PLS_INTEGER;
  v_functional PLS_INTEGER;
  v_exists     PLS_INTEGER;
BEGIN
  IF p_district_id IS NOT NULL THEN
    SELECT COUNT(*) INTO v_exists FROM district WHERE district_id = p_district_id;
    IF v_exists = 0 THEN
      RAISE_APPLICATION_ERROR(-20003, 'District id ' || p_district_id || ' does not exist.');
    END IF;
  END IF;

  SELECT COUNT(*), SUM(CASE WHEN wp.current_status = 'FUNCTIONAL' THEN 1 ELSE 0 END)
  INTO   v_total, v_functional
  FROM   water_point wp
  JOIN   sector s ON s.sector_id = wp.sector_id
  WHERE  p_district_id IS NULL OR s.district_id = p_district_id;

  IF v_total = 0 THEN
    RETURN NULL;                          -- no points: rate is undefined, not 0 %
  END IF;
  RETURN ROUND(100 * v_functional / v_total, 1);
END fn_functionality_rate;
/
SHOW ERRORS
