-- =====================================================================
-- Student   : Kevin Bizimana
-- Student ID: 29005
-- Group     : tue
-- Project   : Rwanda Community Water Point Functionality and
--             Maintenance Tracking System
-- PDB       : tue_29005_kevin_waterpoint_db
-- File      : tests/phase5_01_function_tests.sql
-- Purpose   : Normal, edge and invalid tests for the 6 functions.
--             Expected values are computed independently in SQL, then
--             compared with what the function returns.
-- Run as    : kevin_admin (after phase5_00_test_setup.sql)
-- =====================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET FEEDBACK OFF
DECLARE
  v_exp   VARCHAR2(200);
  v_act   VARCHAR2(400);
  v_wp    water_point%ROWTYPE;
  v_tid   maint_ticket.ticket_id%TYPE;
  v_did   district.district_id%TYPE;
  v_d     DATE := DATE '2026-12-01';
BEGIN
  -- ---------------- fn_get_param (lookup) ----------------
  prc_log_test('F1.1','fn_get_param','NORMAL','SLA for no-water faults','7', fn_get_param('SLA_DAYS_NON_FUNCTIONAL'));
  prc_log_test('F1.2','fn_get_param','EDGE','lower case name with spaces is accepted','14', fn_get_param('  sla_days_needs_repair '));
  BEGIN
    v_act := fn_get_param('NO_SUCH_SETTING');
  EXCEPTION WHEN OTHERS THEN v_act := SQLERRM; END;
  prc_log_test('F1.3','fn_get_param','INVALID','unknown setting raises a clear error','ORA-20010', v_act);

  -- ---------------- fn_priority_score (calculation) ----------------
  SELECT * INTO v_wp FROM water_point
  WHERE  current_status = 'NON_FUNCTIONAL' AND population_served = 400 AND ROWNUM = 1;
  prc_log_test('F2.1','fn_priority_score','NORMAL','400 people, no water, new ticket: 400/100 x 1','4',
               TO_CHAR(fn_priority_score(v_wp.wp_id)));
  prc_log_test('F2.2','fn_priority_score','EDGE','7 days open and 2 reports: 4 x 2 x 1.1','8.8',
               TO_CHAR(fn_priority_score(v_wp.wp_id, 7, 2)));
  SELECT * INTO v_wp FROM water_point WHERE population_served IS NULL AND current_status = 'NON_FUNCTIONAL' AND ROWNUM = 1;
  prc_log_test('F2.3','fn_priority_score','EDGE','unknown population uses DEFAULT_POPULATION: 150/100 x 1','1.5',
               TO_CHAR(fn_priority_score(v_wp.wp_id)));
  BEGIN v_act := fn_priority_score(v_wp.wp_id, -1); EXCEPTION WHEN OTHERS THEN v_act := SQLERRM; END;
  prc_log_test('F2.4','fn_priority_score','INVALID','negative days open rejected','ORA-20003', v_act);
  BEGIN v_act := fn_priority_score(-1); EXCEPTION WHEN OTHERS THEN v_act := SQLERRM; END;
  prc_log_test('F2.5','fn_priority_score','INVALID','unknown water point rejected','ORA-20001', v_act);

  -- ---------------- fn_downtime_days (calculation) ----------------
  SELECT ticket_id, TO_CHAR(ROUND(closed_at - opened_at, 1)) INTO v_tid, v_exp
  FROM   maint_ticket WHERE status = 'CLOSED' AND ROWNUM = 1;
  prc_log_test('F3.1','fn_downtime_days','NORMAL','closed ticket = closed - opened', v_exp, TO_CHAR(fn_downtime_days(v_tid)));
  SELECT ticket_id INTO v_tid FROM maint_ticket WHERE status = 'REJECTED' AND ROWNUM = 1;
  prc_log_test('F3.2','fn_downtime_days','EDGE','rejected (false) report has 0 downtime','0', TO_CHAR(fn_downtime_days(v_tid)));
  SELECT ticket_id, TO_CHAR(ROUND(DATE '2026-12-31' - opened_at, 1)) INTO v_tid, v_exp
  FROM   maint_ticket WHERE status IN ('ASSIGNED','IN_PROGRESS') AND ROWNUM = 1;
  prc_log_test('F3.3','fn_downtime_days','EDGE','open ticket counts up to the as-of date', v_exp,
               TO_CHAR(fn_downtime_days(v_tid, DATE '2026-12-31')));
  BEGIN v_act := fn_downtime_days(-7); EXCEPTION WHEN OTHERS THEN v_act := SQLERRM; END;
  prc_log_test('F3.4','fn_downtime_days','INVALID','unknown ticket rejected','ORA-20004', v_act);

  -- ---------------- fn_functionality_rate (calculation) ----------------
  SELECT TO_CHAR(ROUND(100 * SUM(CASE WHEN current_status = 'FUNCTIONAL' THEN 1 ELSE 0 END) / COUNT(*), 1))
  INTO   v_exp FROM water_point;
  prc_log_test('F4.1','fn_functionality_rate','NORMAL','national rate equals independent count', v_exp, TO_CHAR(fn_functionality_rate));
  SELECT district_id INTO v_did FROM district WHERE district_name = 'Rulindo';
  SELECT TO_CHAR(functionality_pct) INTO v_exp FROM vw_district_functionality WHERE district_id = v_did;
  prc_log_test('F4.2','fn_functionality_rate','NORMAL','Rulindo rate equals the summary view', v_exp, TO_CHAR(fn_functionality_rate(v_did)));
  SELECT district_id INTO v_did FROM vw_district_functionality WHERE total_points = (SELECT MIN(total_points) FROM vw_district_functionality) AND ROWNUM = 1;
  SELECT TO_CHAR(functionality_pct) INTO v_exp FROM vw_district_functionality WHERE district_id = v_did;
  prc_log_test('F4.3','fn_functionality_rate','EDGE','smallest district (2-3 points) still correct', v_exp, TO_CHAR(fn_functionality_rate(v_did)));
  BEGIN v_act := fn_functionality_rate(-5); EXCEPTION WHEN OTHERS THEN v_act := SQLERRM; END;
  prc_log_test('F4.4','fn_functionality_rate','INVALID','unknown district rejected','ORA-20003', v_act);

  -- ---------------- fn_sla_due_date (calculation) ----------------
  prc_log_test('F5.1','fn_sla_due_date','NORMAL','NO_WATER -> +7 days','2026-12-08',
               TO_CHAR(fn_sla_due_date(v_d, 'NO_WATER'), 'YYYY-MM-DD'));
  prc_log_test('F5.2','fn_sla_due_date','EDGE','LEAK (still gives water) -> +14 days, crosses month end','2026-12-15',
               TO_CHAR(fn_sla_due_date(v_d, 'LEAK'), 'YYYY-MM-DD'));
  prc_log_test('F5.3','fn_sla_due_date','EDGE','year boundary: opened 28 Dec, PIPE_BURST -> 4 Jan','2027-01-04',
               TO_CHAR(fn_sla_due_date(DATE '2026-12-28', 'PIPE_BURST'), 'YYYY-MM-DD'));
  BEGIN v_act := TO_CHAR(fn_sla_due_date(v_d, 'FLOOD')); EXCEPTION WHEN OTHERS THEN v_act := SQLERRM; END;
  prc_log_test('F5.4','fn_sla_due_date','INVALID','unknown category rejected','ORA-20003', v_act);
  BEGIN v_act := TO_CHAR(fn_sla_due_date(NULL, 'LEAK')); EXCEPTION WHEN OTHERS THEN v_act := SQLERRM; END;
  prc_log_test('F5.5','fn_sla_due_date','INVALID','missing opening date rejected','ORA-20003', v_act);

  -- ---------------- fn_is_valid_wp_code (validation) ----------------
  SELECT wpdx_code INTO v_exp FROM water_point WHERE ROWNUM = 1;
  prc_log_test('F6.1','fn_is_valid_wp_code','NORMAL','existing code '||v_exp,'Y', fn_is_valid_wp_code(v_exp));
  prc_log_test('F6.2','fn_is_valid_wp_code','EDGE','same code typed in lower case with spaces','Y',
               fn_is_valid_wp_code('  ' || LOWER(v_exp) || ' '));
  prc_log_test('F6.3','fn_is_valid_wp_code','INVALID','well-formed but unknown code','N', fn_is_valid_wp_code('6GCF2222+222'));
  prc_log_test('F6.4','fn_is_valid_wp_code','INVALID','SQL injection text is just "invalid"','N',
               fn_is_valid_wp_code(''' OR ''1''=''1'' --'));
  prc_log_test('F6.5','fn_is_valid_wp_code','INVALID','NULL code','N', fn_is_valid_wp_code(NULL));
END;
/
SET FEEDBACK ON
