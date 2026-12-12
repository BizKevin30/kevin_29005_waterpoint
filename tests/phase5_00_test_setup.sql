-- =====================================================================
-- Student   : Kevin Bizimana
-- Student ID: 29005
-- Group     : tue
-- Project   : Rwanda Community Water Point Functionality and
--             Maintenance Tracking System
-- PDB       : tue_29005_kevin_waterpoint_db
-- File      : tests/phase5_00_test_setup.sql
-- Purpose   : Test harness. TEST_RESULT stores every test as
--             (expected, actual, verdict) so a reader can compare them
--             (testing question 4). prc_log_test is an AUTONOMOUS
--             TRANSACTION: results survive the ROLLBACK that undoes the
--             test data itself.
-- Run as    : kevin_admin
-- =====================================================================
BEGIN
  EXECUTE IMMEDIATE 'DROP TABLE test_result PURGE';
EXCEPTION WHEN OTHERS THEN IF SQLCODE <> -942 THEN RAISE; END IF;
END;
/
CREATE TABLE test_result (
  test_id      VARCHAR2(10)  CONSTRAINT pk_test_result PRIMARY KEY,
  object_name  VARCHAR2(40)  CONSTRAINT nn_test_result_object NOT NULL,
  case_type    VARCHAR2(8)   CONSTRAINT nn_test_result_case NOT NULL
                             CONSTRAINT ck_test_result_case_type CHECK (case_type IN ('NORMAL','EDGE','INVALID','TXN')),
  description  VARCHAR2(200) CONSTRAINT nn_test_result_desc NOT NULL,
  expected     VARCHAR2(200),
  actual       VARCHAR2(400),
  verdict      VARCHAR2(4)   CONSTRAINT ck_test_result_verdict CHECK (verdict IN ('PASS','FAIL')),
  run_at       DATE          DEFAULT SYSDATE CONSTRAINT nn_test_result_run_at NOT NULL
) TABLESPACE waterpoint_data;

CREATE OR REPLACE PROCEDURE prc_log_test (
  p_id IN VARCHAR2, p_object IN VARCHAR2, p_case IN VARCHAR2,
  p_desc IN VARCHAR2, p_expected IN VARCHAR2, p_actual IN VARCHAR2
) IS
  PRAGMA AUTONOMOUS_TRANSACTION;
  v_verdict VARCHAR2(4);
BEGIN
  -- PASS when the actual result starts with the expected text (error codes, values)
  v_verdict := CASE WHEN NVL(p_actual, '~') LIKE NVL(p_expected, '~') || '%' THEN 'PASS' ELSE 'FAIL' END;
  MERGE INTO test_result t USING (SELECT p_id id FROM dual) s ON (t.test_id = s.id)
  WHEN MATCHED THEN UPDATE SET object_name = p_object, case_type = p_case, description = p_desc,
                               expected = p_expected, actual = SUBSTR(p_actual, 1, 400),
                               verdict = v_verdict, run_at = SYSDATE
  WHEN NOT MATCHED THEN INSERT (test_id, object_name, case_type, description, expected, actual, verdict)
                        VALUES (p_id, p_object, p_case, p_desc, p_expected, SUBSTR(p_actual, 1, 400), v_verdict);
  COMMIT;
  DBMS_OUTPUT.PUT_LINE(RPAD(p_id, 8) || RPAD(v_verdict, 6) || p_object || ' | ' || p_desc);
END prc_log_test;
/
SHOW ERRORS
