-- =====================================================================
-- Student   : Kevin Bizimana
-- Student ID: 29005
-- Group     : tue
-- Project   : Rwanda Community Water Point Functionality and
--             Maintenance Tracking System
-- PDB       : tue_29005_kevin_waterpoint_db
-- File      : plsql/triggers/04_simple_restriction_triggers.sql
-- Purpose   : Phase VI Task 3 - SIMPLE triggers. One BEFORE INSERT OR
--             UPDATE OR DELETE statement-level trigger per protected
--             table. Statement level = the rule is checked (and logged)
--             once per statement, not once per row: a 500-row UPDATE
--             writes one audit row and is denied before any row changes.
--             MAINT_TICKET has the compound trigger (05) instead.
-- =====================================================================

CREATE OR REPLACE TRIGGER trg_water_point_restrict
BEFORE INSERT OR UPDATE OR DELETE ON water_point
BEGIN
  pkg_restriction.check_dml('WATER_POINT',
    CASE WHEN INSERTING THEN 'INSERT' WHEN UPDATING THEN 'UPDATE' ELSE 'DELETE' END);
END trg_water_point_restrict;
/
SHOW ERRORS

CREATE OR REPLACE TRIGGER trg_inspection_restrict
BEFORE INSERT OR UPDATE OR DELETE ON inspection
BEGIN
  pkg_restriction.check_dml('INSPECTION',
    CASE WHEN INSERTING THEN 'INSERT' WHEN UPDATING THEN 'UPDATE' ELSE 'DELETE' END);
END trg_inspection_restrict;
/
SHOW ERRORS

CREATE OR REPLACE TRIGGER trg_fault_report_restrict
BEFORE INSERT OR UPDATE OR DELETE ON fault_report
BEGIN
  pkg_restriction.check_dml('FAULT_REPORT',
    CASE WHEN INSERTING THEN 'INSERT' WHEN UPDATING THEN 'UPDATE' ELSE 'DELETE' END);
END trg_fault_report_restrict;
/
SHOW ERRORS

CREATE OR REPLACE TRIGGER trg_repair_activity_restrict
BEFORE INSERT OR UPDATE OR DELETE ON repair_activity
BEGIN
  pkg_restriction.check_dml('REPAIR_ACTIVITY',
    CASE WHEN INSERTING THEN 'INSERT' WHEN UPDATING THEN 'UPDATE' ELSE 'DELETE' END);
END trg_repair_activity_restrict;
/
SHOW ERRORS

CREATE OR REPLACE TRIGGER trg_part_usage_restrict
BEFORE INSERT OR UPDATE OR DELETE ON part_usage
BEGIN
  pkg_restriction.check_dml('PART_USAGE',
    CASE WHEN INSERTING THEN 'INSERT' WHEN UPDATING THEN 'UPDATE' ELSE 'DELETE' END);
END trg_part_usage_restrict;
/
SHOW ERRORS

CREATE OR REPLACE TRIGGER trg_spare_part_restrict
BEFORE INSERT OR UPDATE OR DELETE ON spare_part
BEGIN
  pkg_restriction.check_dml('SPARE_PART',
    CASE WHEN INSERTING THEN 'INSERT' WHEN UPDATING THEN 'UPDATE' ELSE 'DELETE' END);
END trg_spare_part_restrict;
/
SHOW ERRORS

CREATE OR REPLACE TRIGGER trg_technician_restrict
BEFORE INSERT OR UPDATE OR DELETE ON technician
BEGIN
  pkg_restriction.check_dml('TECHNICIAN',
    CASE WHEN INSERTING THEN 'INSERT' WHEN UPDATING THEN 'UPDATE' ELSE 'DELETE' END);
END trg_technician_restrict;
/
SHOW ERRORS

CREATE OR REPLACE TRIGGER trg_escalation_restrict
BEFORE INSERT OR UPDATE OR DELETE ON escalation
BEGIN
  pkg_restriction.check_dml('ESCALATION',
    CASE WHEN INSERTING THEN 'INSERT' WHEN UPDATING THEN 'UPDATE' ELSE 'DELETE' END);
END trg_escalation_restrict;
/
SHOW ERRORS

COLUMN trigger_name FORMAT A32
COLUMN table_name FORMAT A18
SELECT trigger_name, table_name, trigger_type, triggering_event, status
FROM   user_triggers ORDER BY table_name;
