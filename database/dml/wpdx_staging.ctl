-- =====================================================================
-- Student   : Kevin Bizimana | ID 29005 | Group tue
-- Project   : Rwanda Community Water Point Functionality and Maintenance Tracking System
-- PDB       : tue_29005_kevin_waterpoint_db
-- File      : database/dml/wpdx_staging.ctl
-- Purpose   : SQL*Loader control file: data/raw/wpdx_enhanced.csv -> STG_WPDX_RAW
-- =====================================================================
OPTIONS (SKIP=2, ERRORS=0, DIRECT=FALSE)
LOAD DATA
CHARACTERSET AL32UTF8
INFILE 'data/raw/wpdx_enhanced.csv'
BADFILE 'screenshots/phase4_sqlldr.bad'
TRUNCATE
INTO TABLE stg_wpdx_raw
FIELDS CSV WITH EMBEDDED
TRAILING NULLCOLS
(
  stg_row_no RECNUM,
  lat_deg                 CHAR(400),
  lon_deg                 CHAR(400),
  status_id               CHAR(400),
  report_date             CHAR(400),
  source                  CHAR(400),
  water_source_clean      CHAR(400),
  water_tech_clean        CHAR(400),
  clean_country_id        CHAR(400),
  clean_country_name      CHAR(400),
  clean_adm1              CHAR(400),
  clean_adm2              CHAR(400),
  clean_adm3              CHAR(400),
  clean_adm4              CHAR(400),
  activity_id             CHAR(400),
  scheme_id               CHAR(400),
  wpdx_id                 CHAR(400),
  install_year            CHAR(400),
  installer               CHAR(400),
  rehab_year              CHAR(400),
  rehabilitator           CHAR(400),
  management_clean        CHAR(400),
  pay_clean               CHAR(400),
  status_clean            CHAR(400),
  fecal_coliform_presence CHAR(400),
  fecal_coliform_value    CHAR(400),
  subjective_quality      CHAR(400),
  notes                   CHAR(400),
  local_population        CHAR(400),
  assigned_population     CHAR(400),
  facility_type           CHAR(400),
  water_source_category   CHAR(400),
  water_tech_category     CHAR(400),
  created_timestamp       CHAR(400),
  dataset_title           CHAR(400),
  rehab_priority          CHAR(400),
  would_gain_access       CHAR(400),
  usage_cap               CHAR(400),
  criticality             CHAR(400),
  pressure                CHAR(400),
  distance_to_primary     CHAR(400),
  distance_to_secondary   CHAR(400),
  distance_to_tertiary    CHAR(400),
  distance_to_city        CHAR(400),
  distance_to_town        CHAR(400),
  is_urban                CHAR(400),
  days_since_report       CHAR(400),
  staleness               CHAR(400),
  prediction_yes_0y       CHAR(400),
  prediction_yes_2y       CHAR(400),
  prediction_no_0y        CHAR(400),
  prediction_no_2y        CHAR(400),
  predicted_status_0y     CHAR(400),
  predicted_status_2y     CHAR(400),
  predicted_category      CHAR(400)
)
