-- =====================================================================
-- Student   : Kevin Bizimana
-- Student ID: 29005
-- Group     : tue
-- Project   : Rwanda Community Water Point Functionality and
--             Maintenance Tracking System
-- PDB       : tue_29005_kevin_waterpoint_db
-- File      : plsql/triggers/06_prc_search_water_points.sql
-- Purpose   : Phase VI Task 6 - the one place that needs DYNAMIC SQL
--             (optional filters + user-chosen sort order for the Flask
--             search page), written so SQL injection is impossible:
--             * every user VALUE goes in as a BIND variable (:d, :s, :c);
--               it is data, never parsed as SQL;
--             * the sort column cannot be a bind, so it is chosen from a
--               WHITELIST (CASE) and checked with DBMS_ASSERT;
--             * the text search uses bind + LIKE with ESCAPE.
-- =====================================================================
CREATE OR REPLACE PROCEDURE prc_search_water_points (
  p_district IN  VARCHAR2 DEFAULT NULL,   -- district name, any case
  p_status   IN  VARCHAR2 DEFAULT NULL,   -- FUNCTIONAL / NEEDS_REPAIR / NON_FUNCTIONAL
  p_code     IN  VARCHAR2 DEFAULT NULL,   -- part of a WPdx code
  p_sort     IN  VARCHAR2 DEFAULT 'CODE', -- CODE / DISTRICT / POPULATION / STATUS_DATE
  p_rows     OUT SYS_REFCURSOR
)
AUTHID DEFINER
IS
  v_sql     VARCHAR2(2000);
  v_order   VARCHAR2(60);
  v_code    VARCHAR2(40);
BEGIN
  -- whitelist: anything else (e.g. "1; DROP TABLE x") is refused
  v_order := CASE UPPER(TRIM(NVL(p_sort, 'CODE')))
               WHEN 'CODE'        THEN 'wpdx_code'
               WHEN 'DISTRICT'    THEN 'district'
               WHEN 'POPULATION'  THEN 'population_served'
               WHEN 'STATUS_DATE' THEN 'last_status_date'
             END;
  IF v_order IS NULL THEN
    RAISE_APPLICATION_ERROR(-20003, 'Sort must be CODE, DISTRICT, POPULATION or STATUS_DATE.');
  END IF;
  v_order := DBMS_ASSERT.SIMPLE_SQL_NAME(v_order);   -- defence in depth

  IF p_status IS NOT NULL AND UPPER(p_status) NOT IN ('FUNCTIONAL','NEEDS_REPAIR','NON_FUNCTIONAL') THEN
    RAISE_APPLICATION_ERROR(-20003, 'Unknown status filter.');
  END IF;

  -- escape LIKE wildcards typed by the user, then bind
  v_code := '%' || REPLACE(REPLACE(REPLACE(UPPER(SUBSTR(p_code, 1, 20)), '\', '\\'), '%', '\%'), '_', '\_') || '%';

  v_sql := 'SELECT wpdx_code, district, sector, technology, population_served, current_status, last_status_date '
        || 'FROM vw_water_point_details '
        || 'WHERE (:d IS NULL OR UPPER(district) = UPPER(:d)) '
        || 'AND (:s IS NULL OR current_status = UPPER(:s)) '
        || 'AND (:c IS NULL OR UPPER(wpdx_code) LIKE :cl ESCAPE ''\'') '
        || 'ORDER BY ' || v_order || ' FETCH FIRST 200 ROWS ONLY';

  OPEN p_rows FOR v_sql USING p_district, p_district, p_status, p_status, p_code, v_code;
END prc_search_water_points;
/
SHOW ERRORS
