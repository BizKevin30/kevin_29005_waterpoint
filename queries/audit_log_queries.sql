-- =====================================================================
-- Student   : Kevin Bizimana
-- Student ID: 29005
-- Group     : tue
-- Project   : Rwanda Community Water Point Functionality and
--             Maintenance Tracking System
-- PDB       : tue_29005_kevin_waterpoint_db
-- File      : queries/audit_log_queries.sql
-- Purpose   : Phase VI audit log queries (who tried what, when, result).
-- Run as    : kevin_admin
-- =====================================================================
SET LINESIZE 200 PAGESIZE 100 FEEDBACK ON
COLUMN db_user FORMAT A12
COLUMN table_name FORMAT A14
COLUMN reason FORMAT A55

PROMPT ===== 1. The 20 most recent attempts =====
SELECT audit_id, db_user, TO_CHAR(action_time,'YYYY-MM-DD HH24:MI:SS') at,
       table_name, operation, result, row_count, reason
FROM   audit_log ORDER BY audit_id DESC FETCH FIRST 20 ROWS ONLY;

PROMPT ===== 2. Denied attempts per user per day (security monitoring) =====
SELECT db_user, TRUNC(action_time) day, COUNT(*) denied
FROM   audit_log WHERE result = 'DENIED'
GROUP  BY db_user, TRUNC(action_time) ORDER BY day DESC, denied DESC;

PROMPT ===== 3. Allowed vs denied per table and operation =====
SELECT table_name, operation,
       SUM(CASE WHEN result = 'ALLOWED' THEN 1 ELSE 0 END) allowed,
       SUM(CASE WHEN result = 'DENIED'  THEN 1 ELSE 0 END) denied
FROM   audit_log GROUP BY table_name, operation ORDER BY table_name, operation;

PROMPT ===== 4. Why actions were denied =====
SELECT REGEXP_REPLACE(reason, ' \[test clock.*\]$') reason, COUNT(*) attempts
FROM   audit_log WHERE result = 'DENIED'
GROUP  BY REGEXP_REPLACE(reason, ' \[test clock.*\]$') ORDER BY attempts DESC;

PROMPT ===== 5. Use of the test clock (must only ever be KEVIN_ADMIN) =====
SELECT db_user, COUNT(*) attempts_under_test_clock
FROM   audit_log WHERE reason LIKE '%[test clock%' GROUP BY db_user;

PROMPT ===== 6. Upcoming holidays (the "upcoming month" window used by the rule) =====
SELECT holiday_date, TO_CHAR(holiday_date,'Dy','NLS_DATE_LANGUAGE=ENGLISH') day, holiday_name, is_estimated
FROM   holidays
WHERE  holiday_date >= TRUNC(SYSDATE) AND holiday_date < ADD_MONTHS(TRUNC(SYSDATE), 1)
ORDER  BY holiday_date;
