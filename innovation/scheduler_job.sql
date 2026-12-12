-- =====================================================================
-- Student   : Kevin Bizimana
-- Student ID: 29005
-- Group     : tue
-- Project   : Rwanda Community Water Point Functionality and
--             Maintenance Tracking System
-- PDB       : tue_29005_kevin_waterpoint_db
-- File      : innovation/scheduler_job.sql
-- Purpose   : Phase VII innovation (smart automation). The database acts
--             on its own every night at 02:00 Kigali time: overdue tickets
--             are escalated (level 1 officer / 2 WASAC / 3 district
--             executive) and every open ticket is re-scored.
--             The job calls prc_escalate_overdue_tickets (Phase V).
--             It runs as a background job, which the restriction rule
--             treats as a system process (allowed, and still audited).
-- Run as    : kevin_admin
-- =====================================================================
SET SERVEROUTPUT ON LINESIZE 200 PAGESIZE 100

BEGIN
  DBMS_SCHEDULER.DROP_JOB('WP_NIGHTLY_ESCALATION', force => TRUE);
EXCEPTION WHEN OTHERS THEN IF SQLCODE <> -27475 THEN RAISE; END IF;   -- job does not exist
END;
/

BEGIN
  DBMS_SCHEDULER.CREATE_JOB(
    job_name        => 'WP_NIGHTLY_ESCALATION',
    job_type        => 'PLSQL_BLOCK',
    job_action      => q'[DECLARE
                            v_esc PLS_INTEGER; v_resc PLS_INTEGER := 0;
                          BEGIN
                            prc_escalate_overdue_tickets(SYSDATE, v_esc, v_resc);
                          END;]',
    start_date      => TO_TIMESTAMP_TZ(TO_CHAR(TRUNC(SYSDATE) + 1, 'YYYY-MM-DD') || ' 02:00 Africa/Kigali',
                                       'YYYY-MM-DD HH24:MI TZR'),
    repeat_interval => 'FREQ=DAILY; BYHOUR=2; BYMINUTE=0; BYSECOND=0',
    enabled         => TRUE,
    comments        => 'Nightly SLA escalation and priority re-scoring (Phase VII innovation)');
END;
/

-- Run it once now, in the background like the real schedule, to prove it works
VARIABLE v_before NUMBER
EXEC SELECT NVL(MAX(audit_id), 0) INTO :v_before FROM audit_log;
EXEC DBMS_SCHEDULER.RUN_JOB('WP_NIGHTLY_ESCALATION', use_current_session => FALSE);
EXEC DBMS_SESSION.SLEEP(5);

COLUMN job_name FORMAT A24
COLUMN next_run FORMAT A36
SELECT job_name, enabled, state, run_count, failure_count,
       TO_CHAR(next_run_date, 'YYYY-MM-DD HH24:MI TZR') next_run
FROM   user_scheduler_jobs WHERE job_name = 'WP_NIGHTLY_ESCALATION';

COLUMN status FORMAT A10
COLUMN additional_info FORMAT A60
SELECT TO_CHAR(actual_start_date, 'YYYY-MM-DD HH24:MI:SS') started, status, run_duration, additional_info
FROM   user_scheduler_job_run_details WHERE job_name = 'WP_NIGHTLY_ESCALATION'
ORDER  BY log_id DESC FETCH FIRST 3 ROWS ONLY;

PROMPT Audit rows written by the background job (system process, allowed even on a weekday):
COLUMN reason FORMAT A32
COLUMN db_user FORMAT A12
SELECT db_user, table_name, operation, result, row_count, reason
FROM   audit_log WHERE audit_id > :v_before ORDER BY audit_id;
