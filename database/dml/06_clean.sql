-- =====================================================================
-- Student   : Kevin Bizimana
-- Student ID: 29005
-- Group     : tue
-- Project   : Rwanda Community Water Point Functionality and
--             Maintenance Tracking System
-- PDB       : tue_29005_kevin_waterpoint_db
-- File      : database/dml/06_clean.sql
-- Purpose   : Phase IV Task 8 - clean the staged data: trim, convert
--             types, merge spelling variants, remove duplicates, fix
--             impossible values. Every step records how many rows it
--             changed in CLEANING_LOG.
-- Run as    : kevin_admin @ tue_29005_kevin_waterpoint_db
-- =====================================================================
-- The raw staging table STG_WPDX_RAW is never modified. We copy only the
-- mapped columns into STG_WPDX_CLEAN (still text) and clean that copy.
-- The checklist comes from docs/design/normalization.md section 6 and
-- the quality counts in data/dataset_card.md.
-- =====================================================================
SET ECHO ON
SET SERVEROUTPUT ON
WHENEVER SQLERROR EXIT SQL.SQLCODE

BEGIN
  FOR t IN (SELECT table_name FROM user_tables
            WHERE table_name IN ('STG_WPDX_CLEAN','CLEANING_LOG')) LOOP
    EXECUTE IMMEDIATE 'DROP TABLE ' || t.table_name || ' PURGE';
  END LOOP;
END;
/

CREATE TABLE cleaning_log (
  step_no        NUMBER(3)     CONSTRAINT pk_cleaning_log PRIMARY KEY,
  step_name      VARCHAR2(120) CONSTRAINT nn_cleaning_log_step_name NOT NULL,
  rows_affected  NUMBER        CONSTRAINT nn_cleaning_log_rows NOT NULL,
  logged_at      DATE          DEFAULT SYSDATE CONSTRAINT nn_cleaning_log_logged_at NOT NULL
) TABLESPACE waterpoint_data;

-- Step 0: copy only the fields we keep (dropped fields: see normalization.md section 6)
CREATE TABLE stg_wpdx_clean TABLESPACE waterpoint_data AS
SELECT stg_row_no,
       wpdx_id, lat_deg, lon_deg, report_date, status_id, status_clean,
       source             AS reporting_org,
       installer,
       water_source_clean, water_source_category,
       water_tech_clean,   water_tech_category,
       clean_adm1, clean_adm2, clean_adm3, clean_adm4,
       install_year, management_clean, pay_clean,
       assigned_population, is_urban, fecal_coliform_presence, notes,
       CAST(NULL AS VARCHAR2(40)) AS province_en,
       CAST(NULL AS VARCHAR2(15)) AS status_code,
       CAST(NULL AS CHAR(1))      AS water_available,
       CAST(NULL AS VARCHAR2(30)) AS quality_flag
FROM   stg_wpdx_raw;

DECLARE
  v_rows NUMBER;
  v_step NUMBER := 0;
  PROCEDURE log_step (p_name VARCHAR2, p_rows NUMBER) IS
  BEGIN
    v_step := v_step + 1;
    INSERT INTO cleaning_log (step_no, step_name, rows_affected) VALUES (v_step, p_name, p_rows);
    DBMS_OUTPUT.PUT_LINE(RPAD(v_step || '. ' || p_name, 90) || p_rows);
  END;
BEGIN
  SELECT COUNT(*) INTO v_rows FROM stg_wpdx_clean;
  log_step('Rows copied from STG_WPDX_RAW', v_rows);

  -- 1. trim spaces on every text field we use
  UPDATE stg_wpdx_clean SET
         wpdx_id = TRIM(wpdx_id), reporting_org = TRIM(reporting_org), installer = TRIM(installer),
         water_source_clean = TRIM(water_source_clean), water_tech_clean = TRIM(water_tech_clean),
         clean_adm1 = TRIM(clean_adm1), clean_adm2 = TRIM(clean_adm2),
         clean_adm3 = TRIM(clean_adm3), clean_adm4 = TRIM(clean_adm4), notes = TRIM(notes)
  WHERE  wpdx_id <> TRIM(wpdx_id) OR reporting_org <> TRIM(reporting_org) OR installer <> TRIM(installer)
      OR water_source_clean <> TRIM(water_source_clean) OR water_tech_clean <> TRIM(water_tech_clean)
      OR clean_adm1 <> TRIM(clean_adm1) OR clean_adm2 <> TRIM(clean_adm2)
      OR clean_adm3 <> TRIM(clean_adm3) OR clean_adm4 <> TRIM(clean_adm4) OR notes <> TRIM(notes);
  log_step('Trimmed leading/trailing spaces', SQL%ROWCOUNT);

  -- 2. duplicates: same wpdx_id more than once -> keep the latest report
  DELETE FROM stg_wpdx_clean c
  WHERE  ROWID NOT IN (SELECT MAX(ROWID) KEEP (DENSE_RANK LAST ORDER BY report_date)
                       FROM stg_wpdx_clean GROUP BY wpdx_id);
  log_step('Duplicate wpdx_id rows removed', SQL%ROWCOUNT);

  -- 3. rows whose text cannot convert to the target type (dates, numbers)
  SELECT COUNT(*) INTO v_rows FROM stg_wpdx_clean
  WHERE  VALIDATE_CONVERSION(report_date AS DATE, 'YYYY-MM-DD') = 0
     OR  VALIDATE_CONVERSION(lat_deg AS NUMBER) = 0
     OR  VALIDATE_CONVERSION(lon_deg AS NUMBER) = 0
     OR  VALIDATE_CONVERSION(install_year AS NUMBER) = 0
     OR  VALIDATE_CONVERSION(assigned_population AS NUMBER) = 0;
  log_step('Rows failing text->DATE/NUMBER conversion (to be fixed)', v_rows);

  -- 4. province: 5 Kinyarwanda names -> English (the rwpfunctionality file says "Northern Province")
  UPDATE stg_wpdx_clean SET province_en =
         CASE clean_adm1
           WHEN 'Amajyaruguru'     THEN 'Northern Province'
           WHEN 'Amajyepfo'        THEN 'Southern Province'
           WHEN 'Iburasirazuba'    THEN 'Eastern Province'
           WHEN 'Iburengerazuba'   THEN 'Western Province'
           WHEN 'Umujyi wa Kigali' THEN 'Kigali City'
         END;
  log_step('Province names mapped Kinyarwanda -> English', SQL%ROWCOUNT);

  -- 5. organisation spelling variants: 'WaterAid UK' is the same NGO as 'WaterAid'
  UPDATE stg_wpdx_clean SET reporting_org = 'WaterAid' WHERE reporting_org = 'WaterAid UK';
  log_step('Organisation variant WaterAid UK -> WaterAid', SQL%ROWCOUNT);
  UPDATE stg_wpdx_clean SET reporting_org = 'charity: water' WHERE LOWER(reporting_org) IN ('charity water','charitywater');
  log_step('Organisation variant charity water -> charity: water', SQL%ROWCOUNT);

  -- 6. impossible install years: before 1960 (no piped schemes then) or after the report date
  UPDATE stg_wpdx_clean SET install_year = NULL, quality_flag = 'INSTALL_YEAR_INVALID'
  WHERE  install_year IS NOT NULL
    AND (TO_NUMBER(install_year) < 1960
         OR TO_NUMBER(install_year) > TO_NUMBER(SUBSTR(report_date,1,4)));
  log_step('Install year < 1960 or after report date set to NULL', SQL%ROWCOUNT);

  -- 7. population 0 is "unknown", not "nobody" (CHECK > 0 in WATER_POINT)
  UPDATE stg_wpdx_clean SET assigned_population = NULL
  WHERE  TO_NUMBER(assigned_population) = 0;
  log_step('Population 0 set to NULL (unknown)', SQL%ROWCOUNT);

  -- 8. status text -> code used by CHECK constraints
  UPDATE stg_wpdx_clean SET status_code =
         CASE status_clean
           WHEN 'Functional'               THEN 'FUNCTIONAL'
           WHEN 'Functional, needs repair' THEN 'NEEDS_REPAIR'
           WHEN 'Non-Functional'           THEN 'NON_FUNCTIONAL'
         END;
  log_step('Status text mapped to FUNCTIONAL / NEEDS_REPAIR / NON_FUNCTIONAL', SQL%ROWCOUNT);

  -- 9. water availability Yes/No/Unknown -> Y/N/U
  UPDATE stg_wpdx_clean SET water_available =
         CASE status_id WHEN 'Yes' THEN 'Y' WHEN 'No' THEN 'N' ELSE 'U' END;
  log_step('Water availability mapped to Y/N/U', SQL%ROWCOUNT);

  -- 10. contradictions are flagged, not changed: water available but rated Non-Functional
  --     (WPdx rates a point non-functional when flow is insufficient). The rating wins.
  UPDATE stg_wpdx_clean SET quality_flag = NVL(quality_flag, 'AVAILABLE_BUT_NONFUNC')
  WHERE  status_id = 'Yes' AND status_clean = 'Non-Functional';
  log_step('Flagged: water available but rated Non-Functional (kept, rating wins)', SQL%ROWCOUNT);
  UPDATE stg_wpdx_clean SET quality_flag = NVL(quality_flag, 'NO_WATER_BUT_FUNC')
  WHERE  status_id = 'No' AND status_clean LIKE 'Functional%';
  log_step('Flagged: no water but rated Functional (kept, rating wins)', SQL%ROWCOUNT);

  -- 11. payment text: en dash -> plain hyphen so the value is ASCII
  UPDATE stg_wpdx_clean SET pay_clean = REPLACE(pay_clean, UNISTR('\2013'), '-')
  WHERE  INSTR(pay_clean, UNISTR('\2013')) > 0;
  log_step('Payment text: en dash replaced by hyphen', SQL%ROWCOUNT);

  -- 12. boolean text True/False -> Y/N
  UPDATE stg_wpdx_clean SET is_urban = CASE is_urban WHEN 'True' THEN 'Y' ELSE 'N' END;
  log_step('is_urban True/False mapped to Y/N', SQL%ROWCOUNT);

  -- 13. fecal coliform Present -> PRESENT
  UPDATE stg_wpdx_clean SET fecal_coliform_presence = UPPER(fecal_coliform_presence)
  WHERE  fecal_coliform_presence IS NOT NULL;
  log_step('Fecal coliform value upper-cased', SQL%ROWCOUNT);

  -- 14. counts of missing optional values (kept as NULL; reported for transparency)
  SELECT COUNT(*) INTO v_rows FROM stg_wpdx_clean WHERE water_source_clean IS NULL;
  log_step('Missing water source (kept NULL, FK optional)', v_rows);
  SELECT COUNT(*) INTO v_rows FROM stg_wpdx_clean WHERE water_tech_clean IS NULL;
  log_step('Missing water technology (kept NULL, FK optional)', v_rows);
  SELECT COUNT(*) INTO v_rows FROM stg_wpdx_clean WHERE assigned_population IS NULL;
  log_step('Missing population (kept NULL)', v_rows);

  SELECT COUNT(*) INTO v_rows FROM stg_wpdx_clean;
  log_step('Rows ready to load', v_rows);
  COMMIT;
END;
/

COLUMN step_name FORMAT A75
SELECT step_no, step_name, rows_affected FROM cleaning_log ORDER BY step_no;
