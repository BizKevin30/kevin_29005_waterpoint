-- =====================================================================
-- Student   : Kevin Bizimana
-- Student ID: 29005
-- Group     : tue
-- Project   : Rwanda Community Water Point Functionality and
--             Maintenance Tracking System
-- PDB       : tue_29005_kevin_waterpoint_db
-- File      : database/dml/05_staging_load.sql
-- Purpose   : Phase IV Task 7 - staging table STG_WPDX_RAW (every column
--             VARCHAR2 so no row is rejected) loaded with SQL*Loader.
-- =====================================================================
-- Run as    : kevin_admin @ tue_29005_kevin_waterpoint_db
-- How to load (from the repository root, after running this script):
--   sqlldr kevin_admin/<your_password>@localhost:1521/tue_29005_kevin_waterpoint_db ^
--          control=database/dml/wpdx_staging.ctl log=screenshots/phase4_sqlldr.log
-- The control file skips 2 lines: the header and the HXL hashtag row
-- (#geo+lat, ...). Expect 6,114 rows loaded, 0 rejected.
-- Column names are the raw CSV names, unchanged, so the mapping in
-- docs/design/normalization.md can be followed field by field.
-- =====================================================================
SET ECHO ON

BEGIN
  EXECUTE IMMEDIATE 'DROP TABLE stg_wpdx_raw PURGE';
EXCEPTION WHEN OTHERS THEN IF SQLCODE <> -942 THEN RAISE; END IF;  -- ORA-00942: table does not exist
END;
/

CREATE TABLE stg_wpdx_raw (
  stg_row_no  NUMBER,          -- line number in the raw file (RECNUM)
  lat_deg                  VARCHAR2(400),
  lon_deg                  VARCHAR2(400),
  status_id                VARCHAR2(400),
  report_date              VARCHAR2(400),
  source                   VARCHAR2(400),
  water_source_clean       VARCHAR2(400),
  water_tech_clean         VARCHAR2(400),
  clean_country_id         VARCHAR2(400),
  clean_country_name       VARCHAR2(400),
  clean_adm1               VARCHAR2(400),
  clean_adm2               VARCHAR2(400),
  clean_adm3               VARCHAR2(400),
  clean_adm4               VARCHAR2(400),
  activity_id              VARCHAR2(400),
  scheme_id                VARCHAR2(400),
  wpdx_id                  VARCHAR2(400),
  install_year             VARCHAR2(400),
  installer                VARCHAR2(400),
  rehab_year               VARCHAR2(400),
  rehabilitator            VARCHAR2(400),
  management_clean         VARCHAR2(400),
  pay_clean                VARCHAR2(400),
  status_clean             VARCHAR2(400),
  fecal_coliform_presence  VARCHAR2(400),
  fecal_coliform_value     VARCHAR2(400),
  subjective_quality       VARCHAR2(400),
  notes                    VARCHAR2(400),
  local_population         VARCHAR2(400),
  assigned_population      VARCHAR2(400),
  facility_type            VARCHAR2(400),
  water_source_category    VARCHAR2(400),
  water_tech_category      VARCHAR2(400),
  created_timestamp        VARCHAR2(400),
  dataset_title            VARCHAR2(400),
  rehab_priority           VARCHAR2(400),
  would_gain_access        VARCHAR2(400),
  usage_cap                VARCHAR2(400),
  criticality              VARCHAR2(400),
  pressure                 VARCHAR2(400),
  distance_to_primary      VARCHAR2(400),
  distance_to_secondary    VARCHAR2(400),
  distance_to_tertiary     VARCHAR2(400),
  distance_to_city         VARCHAR2(400),
  distance_to_town         VARCHAR2(400),
  is_urban                 VARCHAR2(400),
  days_since_report        VARCHAR2(400),
  staleness                VARCHAR2(400),
  prediction_yes_0y        VARCHAR2(400),
  prediction_yes_2y        VARCHAR2(400),
  prediction_no_0y         VARCHAR2(400),
  prediction_no_2y         VARCHAR2(400),
  predicted_status_0y      VARCHAR2(400),
  predicted_status_2y      VARCHAR2(400),
  predicted_category       VARCHAR2(400)
) TABLESPACE waterpoint_data;

-- After sqlldr has run:
--   SELECT COUNT(*) FROM stg_wpdx_raw;   -- 6114
