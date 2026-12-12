-- =====================================================================
-- Student   : Kevin Bizimana
-- Student ID: 29005
-- Group     : tue
-- Project   : Rwanda Community Water Point Functionality and
--             Maintenance Tracking System
-- PDB       : tue_29005_kevin_waterpoint_db
-- File      : database/ddl/03_indexes.sql
-- Purpose   : Phase IV Task 5 - index every foreign key column plus the
--             columns used most in WHERE / JOIN / ORDER BY. All indexes
--             live in the index tablespace waterpoint_idx.
-- Run as    : kevin_admin @ tue_29005_kevin_waterpoint_db
-- =====================================================================
-- Foreign keys already covered by the leading column of a PK/UNIQUE index
-- need no extra index:
--   sector.district_id      -> uq_sector_district_name (district_id, sector_name)
--   inspection.wp_id        -> uq_inspection_wp_date_type (wp_id, ...)
--   part_usage.repair_id    -> pk_part_usage (repair_id, part_id)
--   escalation.ticket_id    -> uq_escalation_ticket_level (ticket_id, level)
-- The execution plan before/after is shown in database/tests/10_validation.sql.
-- =====================================================================
SET ECHO ON
WHENEVER SQLERROR EXIT SQL.SQLCODE

-- ---------- foreign key indexes (one line = one justification) -------
-- joins district -> province in every location report
CREATE INDEX idx_district_province_id      ON district (province_id)          TABLESPACE waterpoint_idx;
-- the biggest join in the system: water points by sector (6,000+ rows)
CREATE INDEX idx_water_point_sector_id     ON water_point (sector_id)         TABLESPACE waterpoint_idx;
-- SET NULL delete on water_source_type must find children without a full scan
CREATE INDEX idx_water_point_source_type_id ON water_point (source_type_id)   TABLESPACE waterpoint_idx;
-- SET NULL delete on water_tech, and reports by technology
CREATE INDEX idx_water_point_tech_id       ON water_point (tech_id)           TABLESPACE waterpoint_idx;
-- reports by reporting organisation; protects parent delete check
CREATE INDEX idx_water_point_reporting_org_id ON water_point (reporting_org_id) TABLESPACE waterpoint_idx;
-- SET NULL delete on organization (installer)
CREATE INDEX idx_water_point_installer_org_id ON water_point (installer_org_id) TABLESPACE waterpoint_idx;
-- assign_technician looks up technicians by district
CREATE INDEX idx_technician_district_id    ON technician (district_id)        TABLESPACE waterpoint_idx;
-- a water point's ticket history; duplicate-ticket check in register_fault
CREATE INDEX idx_maint_ticket_wp_id        ON maint_ticket (wp_id)            TABLESPACE waterpoint_idx;
-- technician workload count (open jobs per technician)
CREATE INDEX idx_maint_ticket_technician_id ON maint_ticket (technician_id)   TABLESPACE waterpoint_idx;
-- reports linked to a ticket; SET NULL delete on maint_ticket
CREATE INDEX idx_fault_report_ticket_id    ON fault_report (ticket_id)        TABLESPACE waterpoint_idx;
-- CASCADE delete from maint_ticket must not lock/scan the whole table
CREATE INDEX idx_repair_activity_ticket_id ON repair_activity (ticket_id)     TABLESPACE waterpoint_idx;
-- repairs per technician (performance analytics)
CREATE INDEX idx_repair_activity_technician_id ON repair_activity (technician_id) TABLESPACE waterpoint_idx;
-- part usage per part (stock analytics); parent delete check on spare_part
CREATE INDEX idx_part_usage_part_id        ON part_usage (part_id)            TABLESPACE waterpoint_idx;

-- ---------- composite indexes ---------------------------------------
-- the nightly SLA job: WHERE status IN (open states) AND sla_due_at < SYSDATE
CREATE INDEX idx_maint_ticket_status_sla   ON maint_ticket (status, sla_due_at) TABLESPACE waterpoint_idx;
-- duplicate-report check: reports for one water point in the last 24 h
CREATE INDEX idx_fault_report_wp_reported  ON fault_report (wp_id, reported_at) TABLESPACE waterpoint_idx;
-- dashboard filters: status per water point
CREATE INDEX idx_water_point_status        ON water_point (current_status, sector_id) TABLESPACE waterpoint_idx;

-- ---------- function-based index ------------------------------------
-- case-insensitive search by district name from the app (UPPER(name) = UPPER(:p))
CREATE INDEX idx_district_upper_name       ON district (UPPER(district_name)) TABLESPACE waterpoint_idx;
-- case-insensitive lookup of the code a reporter types on USSD
CREATE UNIQUE INDEX idx_water_point_upper_code ON water_point (UPPER(wpdx_code)) TABLESPACE waterpoint_idx;

-- Proof
COLUMN index_name FORMAT A34
COLUMN table_name FORMAT A18
SELECT index_name, table_name, index_type, uniqueness, tablespace_name
FROM   user_indexes ORDER BY table_name, index_name;
