-- =====================================================================
-- Student   : Kevin Bizimana
-- Student ID: 29005
-- Group     : tue
-- Project   : Rwanda Community Water Point Functionality and
--             Maintenance Tracking System
-- PDB       : tue_29005_kevin_waterpoint_db
-- File      : plsql/triggers/03_pkg_restriction.sql
-- Purpose   : Phase VI Tasks 3-4 - shared logic for every restriction
--             trigger: decide ALLOWED / DENIED, write the audit row in an
--             AUTONOMOUS TRANSACTION (so a denied attempt is saved even
--             though its own change is rolled back), raise a clear error.
--             Also a test clock so weekend/holiday behaviour can be
--             tested on a weekday (report question 7).
-- =====================================================================
CREATE OR REPLACE PACKAGE pkg_restriction
AUTHID DEFINER
IS
  e_restricted EXCEPTION;
  PRAGMA EXCEPTION_INIT(e_restricted, -20100);

  -- The rule date: SYSDATE, unless a test date was set in THIS session.
  FUNCTION clock_date RETURN DATE;

  -- Test clock. Only the schema owner (KEVIN_ADMIN, the DBA) may use it;
  -- employees and the app account get ORA-20101. Every change is audited.
  PROCEDURE set_test_date (p_date IN DATE);
  PROCEDURE clear_test_date;

  -- Called by the triggers. Logs the attempt; raises e_restricted if denied.
  PROCEDURE check_dml (p_table IN VARCHAR2, p_operation IN VARCHAR2);

  -- Called by the compound trigger's AFTER STATEMENT: adds the row count.
  PROCEDURE log_row_count (p_table IN VARCHAR2, p_operation IN VARCHAR2, p_rows IN NUMBER);
END pkg_restriction;
/
SHOW ERRORS

CREATE OR REPLACE PACKAGE BODY pkg_restriction
IS
  g_test_date   DATE;                -- package state lives for one session only
  g_last_audit  audit_log.audit_id%TYPE;

  FUNCTION get_session_user RETURN VARCHAR2 IS
  BEGIN
    -- SESSION_USER is the person who logged in. USER would return the
    -- package owner here, because definer-rights code runs as KEVIN_ADMIN.
    RETURN SYS_CONTEXT('USERENV', 'SESSION_USER');
  END get_session_user;

  PROCEDURE write_audit (p_table VARCHAR2, p_operation VARCHAR2, p_result VARCHAR2,
                         p_reason VARCHAR2, p_rows NUMBER DEFAULT NULL) IS
    PRAGMA AUTONOMOUS_TRANSACTION;   -- own transaction: survives the caller's rollback
    v_user audit_log.db_user%TYPE   := get_session_user;   -- private functions cannot be used inside SQL
    v_date audit_log.rule_date%TYPE := clock_date;
  BEGIN
    INSERT INTO audit_log (db_user, os_user, client_host, client_ip, module, rule_date,
                           table_name, operation, result, reason, row_count)
    VALUES (v_user,
            SYS_CONTEXT('USERENV', 'OS_USER'),
            SYS_CONTEXT('USERENV', 'HOST'),
            SYS_CONTEXT('USERENV', 'IP_ADDRESS'),
            SUBSTR(SYS_CONTEXT('USERENV', 'MODULE'), 1, 64),
            v_date, UPPER(p_table), UPPER(p_operation), p_result, SUBSTR(p_reason, 1, 200), p_rows)
    RETURNING audit_id INTO g_last_audit;
    COMMIT;
  END write_audit;

  FUNCTION clock_date RETURN DATE IS
  BEGIN
    RETURN NVL(g_test_date, SYSDATE);
  END clock_date;

  PROCEDURE set_test_date (p_date IN DATE) IS
  BEGIN
    IF get_session_user <> 'KEVIN_ADMIN' THEN
      RAISE_APPLICATION_ERROR(-20101, 'Only the database administrator may change the test clock.');
    END IF;
    g_test_date := p_date;
    DBMS_OUTPUT.PUT_LINE('Test clock set to ' || TO_CHAR(p_date, 'Dy DD-Mon-YYYY', 'NLS_DATE_LANGUAGE=ENGLISH'));
  END set_test_date;

  PROCEDURE clear_test_date IS
  BEGIN
    g_test_date := NULL;
  END clear_test_date;

  PROCEDURE check_dml (p_table IN VARCHAR2, p_operation IN VARCHAR2) IS
    v_reason VARCHAR2(200);
    v_note   VARCHAR2(60);
  BEGIN
    -- scheduler jobs (nightly SLA escalation) are system processes, not
    -- employees: allowed, but still logged so nothing is invisible
    IF SYS_CONTEXT('USERENV', 'BG_JOB_ID') IS NOT NULL THEN
      write_audit(p_table, p_operation, 'ALLOWED', 'System job (DBMS_SCHEDULER)');
      RETURN;
    END IF;

    v_reason := fn_check_restriction(clock_date, clock_date);
    v_note   := CASE WHEN g_test_date IS NOT NULL
                     THEN ' [test clock ' || TO_CHAR(g_test_date, 'YYYY-MM-DD') || ']' END;

    IF v_reason IS NULL THEN
      write_audit(p_table, p_operation, 'ALLOWED',
                  'Weekend, not a holiday' || v_note);
    ELSE
      write_audit(p_table, p_operation, 'DENIED', v_reason || v_note);
      RAISE_APPLICATION_ERROR(-20100,
        'ACTION DENIED: ' || INITCAP(p_operation) || ' on ' || UPPER(p_table)
        || ' is not allowed today - ' || v_reason
        || '. Changes are only allowed on weekends that are not public holidays.');
    END IF;
  END check_dml;

  PROCEDURE log_row_count (p_table IN VARCHAR2, p_operation IN VARCHAR2, p_rows IN NUMBER) IS
    PRAGMA AUTONOMOUS_TRANSACTION;
  BEGIN
    UPDATE audit_log SET row_count = p_rows
    WHERE  audit_id = g_last_audit AND table_name = UPPER(p_table) AND operation = UPPER(p_operation);
    COMMIT;
  END log_row_count;
END pkg_restriction;
/
SHOW ERRORS
