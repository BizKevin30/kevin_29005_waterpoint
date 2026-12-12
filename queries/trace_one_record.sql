-- =====================================================================
-- Student   : Kevin Bizimana
-- Student ID: 29005
-- Group     : tue
-- Project   : Rwanda Community Water Point Functionality and
--             Maintenance Tracking System
-- PDB       : tue_29005_kevin_waterpoint_db
-- File      : queries/trace_one_record.sql
-- Purpose   : Phase II in-class demo: follow raw record 6G9FRVQ6+MP7 (data/raw/wpdx_enhanced.csv line 102) into every 3NF table.
-- Run as    : kevin_admin
-- =====================================================================
SET LINESIZE 200 PAGESIZE 100 FEEDBACK ON
DEFINE code = '6G9FRVQ6+MP7'
COLUMN wpdx_id FORMAT A14
PROMPT ===== RAW (staging, untouched) =====
SELECT stg_row_no, wpdx_id, lat_deg, lon_deg, report_date, status_id, status_clean, source,
       water_source_clean, water_tech_clean, clean_adm1, clean_adm2, clean_adm3, clean_adm4,
       install_year, assigned_population, is_urban
FROM   stg_wpdx_raw WHERE wpdx_id = '&&code';

PROMPT ===== WATER_POINT and its lookups =====
SELECT wp.wp_id, wp.wpdx_code, wp.latitude, wp.longitude, wp.cell_name, wp.install_year,
       wp.population_served, wp.is_urban, wp.current_status,
       wp.sector_id, wp.source_type_id, wp.tech_id, wp.reporting_org_id
FROM   water_point wp WHERE wp.wpdx_code = '&&code';
SELECT s.sector_id, s.sector_name, d.district_id, d.district_name, p.province_id, p.province_name, p.province_name_en
FROM   water_point wp JOIN sector s ON s.sector_id = wp.sector_id
JOIN   district d ON d.district_id = s.district_id JOIN province p ON p.province_id = d.province_id
WHERE  wp.wpdx_code = '&&code';
SELECT st.source_type_id, st.source_name, st.source_category, t.tech_id, t.tech_name, t.tech_category, o.org_id, o.org_name
FROM   water_point wp
LEFT JOIN water_source_type st ON st.source_type_id = wp.source_type_id
LEFT JOIN water_tech t ON t.tech_id = wp.tech_id
JOIN   organization o ON o.org_id = wp.reporting_org_id
WHERE  wp.wpdx_code = '&&code';

PROMPT ===== INSPECTION rows (survey from the file + simulated flow test) =====
SELECT i.inspection_id, i.inspection_date, i.inspection_type, i.water_available, i.functionality_status, i.data_origin
FROM   inspection i JOIN water_point wp ON wp.wp_id = i.wp_id WHERE wp.wpdx_code = '&&code' ORDER BY 2;

PROMPT ===== Simulated maintenance history =====
SELECT t.ticket_ref, t.status, t.fault_category, t.opened_at, t.closed_at, t.downtime_days
FROM   maint_ticket t JOIN water_point wp ON wp.wp_id = t.wp_id WHERE wp.wpdx_code = '&&code';
