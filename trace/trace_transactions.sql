-- =====================================================================
-- Student   : Kevin Bizimana
-- Student ID: 29005
-- Group     : tue
-- Project   : Rwanda Community Water Point Functionality and
--             Maintenance Tracking System
-- PDB       : tue_29005_kevin_waterpoint_db
-- File      : trace/trace_transactions.sql
-- Purpose   : Phase VI Task 5 - trace two transactions that do the SAME
--             business work (re-score the priority of 300 tickets) in
--             two different ways, then format both with TKPROF:
--   T1_BULK    : one UPDATE with a bind variable over all rows
--                (how prc_escalate_overdue_tickets does it)
--   T2_ROWBYROW: a loop of 300 single-row UPDATEs built as literal
--                strings with EXECUTE IMMEDIATE (the naive way)
--             Both run under a weekend test clock so the restriction
--             trigger ALLOWS them, and both are rolled back afterwards.
-- Run as    : kevin_admin. Then format (from the repository root):
--   tkprof <trace dir>\<file>_T1_BULK.trc     trace/tkprof_T1_bulk.txt     sys=no sort=prsela,exeela,fchela
--   tkprof <trace dir>\<file>_T2_ROWBYROW.trc trace/tkprof_T2_rowbyrow.txt sys=no sort=prsela,exeela,fchela
-- =====================================================================
SET SERVEROUTPUT ON FEEDBACK ON LINESIZE 200
VARIABLE v_start NUMBER
EXEC SELECT NVL(MAX(audit_id),0) INTO :v_start FROM audit_log;
EXEC pkg_restriction.set_test_date(DATE '2026-12-12');

-- ---------------------------------------------------------------- T1
ALTER SESSION SET TRACEFILE_IDENTIFIER = 'T1_BULK';
ALTER SESSION SET STATISTICS_LEVEL = ALL;
EXEC DBMS_MONITOR.SESSION_TRACE_ENABLE(waits => TRUE, binds => TRUE);
DECLARE
  v_days NUMBER := 3;
BEGIN
  UPDATE maint_ticket
  SET    priority_score = ROUND(priority_score * (1 + v_days / 100), 2)   -- PL/SQL variable = bind
  WHERE  ticket_id IN (SELECT ticket_id FROM maint_ticket WHERE status = 'CLOSED'
                       ORDER BY ticket_id FETCH FIRST 300 ROWS ONLY);
  DBMS_OUTPUT.PUT_LINE('T1 rows updated: ' || SQL%ROWCOUNT);
END;
/
EXEC DBMS_MONITOR.SESSION_TRACE_DISABLE;
ROLLBACK;
SPOOL trace/tracefile_T1.txt
SELECT value FROM v$diag_info WHERE name = 'Default Trace File';
SPOOL OFF

-- ---------------------------------------------------------------- T2
ALTER SESSION SET TRACEFILE_IDENTIFIER = 'T2_ROWBYROW';
EXEC DBMS_MONITOR.SESSION_TRACE_ENABLE(waits => TRUE, binds => TRUE);
DECLARE
  v_n PLS_INTEGER := 0;
BEGIN
  FOR r IN (SELECT ticket_id FROM maint_ticket WHERE status = 'CLOSED'
            ORDER BY ticket_id FETCH FIRST 300 ROWS ONLY) LOOP
    -- literal SQL: a different statement text every time -> a hard parse every time
    EXECUTE IMMEDIATE 'UPDATE maint_ticket SET priority_score = ROUND(priority_score * 1.03, 2) '
                   || 'WHERE ticket_id = ' || r.ticket_id;
    v_n := v_n + 1;
  END LOOP;
  DBMS_OUTPUT.PUT_LINE('T2 rows updated: ' || v_n);
END;
/
EXEC DBMS_MONITOR.SESSION_TRACE_DISABLE;
ROLLBACK;
SPOOL trace/tracefile_T2.txt
SELECT value FROM v$diag_info WHERE name = 'Default Trace File';
SPOOL OFF

EXEC pkg_restriction.clear_test_date;
PROMPT Audit rows written by the two transactions (statement-level trigger):
SELECT reason, table_name, operation, COUNT(*) audit_rows, SUM(row_count) rows_changed
FROM   audit_log WHERE audit_id > :v_start AND table_name = 'MAINT_TICKET'
GROUP  BY reason, table_name, operation;
