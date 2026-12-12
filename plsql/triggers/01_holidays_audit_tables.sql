-- =====================================================================
-- Student   : Kevin Bizimana
-- Student ID: 29005
-- Group     : tue
-- Project   : Rwanda Community Water Point Functionality and
--             Maintenance Tracking System
-- PDB       : tue_29005_kevin_waterpoint_db
-- File      : plsql/triggers/01_holidays_audit_tables.sql
-- Purpose   : Phase VI Task 1 - HOLIDAYS table (Rwanda public holidays)
--             and AUDIT_LOG (user, date/time, table, operation, result).
-- Run as    : kevin_admin
-- =====================================================================
SET ECHO ON
WHENEVER SQLERROR EXIT SQL.SQLCODE

CREATE TABLE holidays (
  holiday_date  DATE          CONSTRAINT nn_holidays_holiday_date NOT NULL,
  holiday_name  VARCHAR2(80)  CONSTRAINT nn_holidays_holiday_name NOT NULL,
  is_estimated  CHAR(1)       DEFAULT 'N' CONSTRAINT nn_holidays_is_estimated NOT NULL,
  CONSTRAINT pk_holidays PRIMARY KEY (holiday_date) USING INDEX TABLESPACE waterpoint_idx,
  -- dates only: a time part would make "is today a holiday?" miss
  CONSTRAINT ck_holidays_date_only CHECK (holiday_date = TRUNC(holiday_date)),
  CONSTRAINT ck_holidays_is_estimated CHECK (is_estimated IN ('Y','N'))
) TABLESPACE waterpoint_data;

CREATE TABLE audit_log (
  audit_id      NUMBER(12)     GENERATED ALWAYS AS IDENTITY CONSTRAINT nn_audit_log_audit_id NOT NULL,
  db_user       VARCHAR2(128)  CONSTRAINT nn_audit_log_db_user NOT NULL,
  os_user       VARCHAR2(128),
  client_host   VARCHAR2(128),
  client_ip     VARCHAR2(45),
  module        VARCHAR2(64),
  action_time   TIMESTAMP      DEFAULT SYSTIMESTAMP CONSTRAINT nn_audit_log_action_time NOT NULL,
  rule_date     DATE           CONSTRAINT nn_audit_log_rule_date NOT NULL,
  table_name    VARCHAR2(128)  CONSTRAINT nn_audit_log_table_name NOT NULL,
  operation     VARCHAR2(6)    CONSTRAINT nn_audit_log_operation NOT NULL,
  result        VARCHAR2(7)    CONSTRAINT nn_audit_log_result NOT NULL,
  reason        VARCHAR2(200),
  row_count     NUMBER(10),
  CONSTRAINT pk_audit_log PRIMARY KEY (audit_id) USING INDEX TABLESPACE waterpoint_idx,
  CONSTRAINT ck_audit_log_operation CHECK (operation IN ('INSERT','UPDATE','DELETE')),
  CONSTRAINT ck_audit_log_result CHECK (result IN ('ALLOWED','DENIED'))
) TABLESPACE waterpoint_data;

-- audit queries filter by user/day and by result
CREATE INDEX idx_audit_log_user_time ON audit_log (db_user, action_time) TABLESPACE waterpoint_idx;
CREATE INDEX idx_audit_log_result    ON audit_log (result, action_time)  TABLESPACE waterpoint_idx;

-- Rwanda public holidays (Ministry of Public Service and Labour list).
-- Eid dates follow the moon and are announced late: marked estimated.
INSERT INTO holidays VALUES (DATE '2026-01-01', 'New Year''s Day', 'N');
INSERT INTO holidays VALUES (DATE '2026-01-02', 'Day after New Year''s Day', 'N');
INSERT INTO holidays VALUES (DATE '2026-02-01', 'National Heroes'' Day', 'N');
INSERT INTO holidays VALUES (DATE '2026-03-20', 'Eid al-Fitr', 'Y');
INSERT INTO holidays VALUES (DATE '2026-04-03', 'Good Friday', 'N');
INSERT INTO holidays VALUES (DATE '2026-04-06', 'Easter Monday', 'N');
INSERT INTO holidays VALUES (DATE '2026-04-07', 'Genocide against the Tutsi Memorial Day', 'N');
INSERT INTO holidays VALUES (DATE '2026-05-01', 'Labour Day', 'N');
INSERT INTO holidays VALUES (DATE '2026-05-27', 'Eid al-Adha', 'Y');
INSERT INTO holidays VALUES (DATE '2026-07-01', 'Independence Day', 'N');
INSERT INTO holidays VALUES (DATE '2026-07-04', 'Liberation Day', 'N');
INSERT INTO holidays VALUES (DATE '2026-08-07', 'Umuganura (Harvest) Day', 'N');
INSERT INTO holidays VALUES (DATE '2026-08-15', 'Assumption Day', 'N');
INSERT INTO holidays VALUES (DATE '2026-12-25', 'Christmas Day', 'N');
INSERT INTO holidays VALUES (DATE '2026-12-26', 'Boxing Day', 'N');
INSERT INTO holidays VALUES (DATE '2027-01-01', 'New Year''s Day', 'N');
INSERT INTO holidays VALUES (DATE '2027-01-02', 'Day after New Year''s Day', 'N');
INSERT INTO holidays VALUES (DATE '2027-02-01', 'National Heroes'' Day', 'N');
INSERT INTO holidays VALUES (DATE '2027-03-10', 'Eid al-Fitr', 'Y');
INSERT INTO holidays VALUES (DATE '2027-03-26', 'Good Friday', 'N');
INSERT INTO holidays VALUES (DATE '2027-03-29', 'Easter Monday', 'N');
INSERT INTO holidays VALUES (DATE '2027-04-07', 'Genocide against the Tutsi Memorial Day', 'N');
INSERT INTO holidays VALUES (DATE '2027-05-01', 'Labour Day', 'N');
INSERT INTO holidays VALUES (DATE '2027-05-17', 'Eid al-Adha', 'Y');
INSERT INTO holidays VALUES (DATE '2027-07-01', 'Independence Day', 'N');
INSERT INTO holidays VALUES (DATE '2027-07-04', 'Liberation Day', 'N');
INSERT INTO holidays VALUES (DATE '2027-08-06', 'Umuganura (Harvest) Day', 'N');
INSERT INTO holidays VALUES (DATE '2027-08-15', 'Assumption Day', 'N');
INSERT INTO holidays VALUES (DATE '2027-12-25', 'Christmas Day', 'N');
INSERT INTO holidays VALUES (DATE '2027-12-26', 'Boxing Day', 'N');
COMMIT;

SELECT COUNT(*) holidays_loaded FROM holidays;
