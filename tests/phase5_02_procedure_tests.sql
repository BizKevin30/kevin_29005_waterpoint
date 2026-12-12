-- =====================================================================
-- Student   : Kevin Bizimana
-- Student ID: 29005
-- Group     : tue
-- Project   : Rwanda Community Water Point Functionality and
--             Maintenance Tracking System
-- PDB       : tue_29005_kevin_waterpoint_db
-- File      : tests/phase5_02_procedure_tests.sql
-- Purpose   : Tests for the standalone procedures and the package
--             (normal, edge, invalid) plus the transaction test that a
--             repair failing part-way leaves the data unchanged.
--             All test data is ROLLED BACK at the end; only TEST_RESULT
--             (autonomous) and the nightly escalation run (it commits by
--             design) remain.
-- Run as    : kevin_admin (after phase5_00_test_setup.sql)
-- =====================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET FEEDBACK OFF

-- ===================== P3 nightly escalation (commits by design) =====
DECLARE
  v_esc   PLS_INTEGER;
  v_resc  PLS_INTEGER := 100;      -- IN OUT: pretend 100 were re-scored by an earlier batch
  v_open  PLS_INTEGER;
  v_esc2  PLS_INTEGER;
  v_resc2 PLS_INTEGER := 0;
BEGIN
  SELECT COUNT(*) INTO v_open FROM maint_ticket WHERE status IN ('OPEN','ASSIGNED','IN_PROGRESS');
  prc_escalate_overdue_tickets(SYSDATE, v_esc, v_resc);
  prc_log_test('P3.1','prc_escalate_overdue_tickets','NORMAL',
               'nightly run: '||v_esc||' escalations created; IN OUT total = 100 + open tickets',
               TO_CHAR(100 + v_open), TO_CHAR(v_resc));
  prc_escalate_overdue_tickets(SYSDATE, v_esc2, v_resc2);
  prc_log_test('P3.2','prc_escalate_overdue_tickets','EDGE','second run the same night creates no duplicates','0', TO_CHAR(v_esc2));
END;
/

-- ===================== everything below is rolled back ===============
DECLARE
  v_act      VARCHAR2(400);
  v_id       technician.technician_id%TYPE;
  v_code     technician.staff_code%TYPE;
  v_stock    spare_part.stock_qty%TYPE;
  v_flag     VARCHAR2(1);
  v_wp       water_point%ROWTYPE;
  v_ref      maint_ticket.ticket_ref%TYPE;
  v_ref2     maint_ticket.ticket_ref%TYPE;
  v_out      VARCHAR2(20);
  v_tid      maint_ticket.ticket_id%TYPE;
  v_staff    technician.staff_code%TYPE;
  v_jobs     PLS_INTEGER;
  v_rid      repair_activity.repair_id%TYPE;
  v_cost     NUMBER;
  v_down     maint_ticket.downtime_days%TYPE;
  v_before_r PLS_INTEGER; v_after_r PLS_INTEGER;
  v_before_s spare_part.stock_qty%TYPE; v_after_s spare_part.stock_qty%TYPE;
  v_status   maint_ticket.status%TYPE;
  v_count    PLS_INTEGER;
BEGIN
  -- ---------------- P1 prc_register_technician ----------------
  prc_register_technician('Rulindo', 'SENIOR', '0788123456', v_id, v_code);
  prc_log_test('P1.1','prc_register_technician','NORMAL','new Rulindo technician gets next code','TEC-RULDO-09', v_code);
  prc_register_technician('  rulindo ', 'junior', '+250 722 000 111', v_id, v_code);
  prc_log_test('P1.2','prc_register_technician','EDGE','lower-case district, +250 phone with spaces','TEC-RULDO-10', v_code);
  BEGIN prc_register_technician('Rulindo', 'JUNIOR', '12345', v_id, v_code); EXCEPTION WHEN OTHERS THEN v_act := SQLERRM; END;
  prc_log_test('P1.3','prc_register_technician','INVALID','bad phone number','ORA-20003: Phone', v_act);
  BEGIN prc_register_technician('Atlantis', 'JUNIOR', '0788123456', v_id, v_code); EXCEPTION WHEN OTHERS THEN v_act := SQLERRM; END;
  prc_log_test('P1.4','prc_register_technician','INVALID','unknown district','ORA-20003: District', v_act);

  -- ---------------- P2 prc_restock_part (IN OUT) ----------------
  SELECT stock_qty INTO v_stock FROM spare_part WHERE part_code = 'HP-IM-CYL';
  v_before_s := v_stock;
  prc_restock_part('HP-IM-CYL', 5, v_stock, v_flag);
  prc_log_test('P2.1','prc_restock_part','NORMAL','IN OUT stock goes from seen value to seen + 5',
               TO_CHAR(v_before_s + 5) || '/N', v_stock || '/' || v_flag);
  v_stock := NULL;                                 -- NULL = do not check the seen value
  prc_restock_part('vlv-float-25', 1, v_stock, v_flag);   -- 4 + 1 = 5 = reorder level
  prc_log_test('P2.2','prc_restock_part','EDGE','lower-case code, stock reaches exactly the reorder level -> flag Y','Y', v_flag);
  v_stock := 999;                                  -- stale screen value
  BEGIN prc_restock_part('HP-IM-CYL', 1, v_stock, v_flag); EXCEPTION WHEN OTHERS THEN v_act := SQLERRM; END;
  prc_log_test('P2.3','prc_restock_part','INVALID','stale IN value refused (optimistic lock)','ORA-20008', v_act);
  BEGIN prc_restock_part('HP-IM-CYL', 0, v_stock, v_flag); EXCEPTION WHEN OTHERS THEN v_act := SQLERRM; END;
  prc_log_test('P2.4','prc_restock_part','INVALID','quantity 0 refused','ORA-20003', v_act);

  -- ---------------- K1 register_fault ----------------
  SELECT wp.* INTO v_wp FROM water_point wp
  WHERE  wp.current_status = 'FUNCTIONAL' AND wp.data_origin = 'WPDX'
    AND  NOT EXISTS (SELECT 1 FROM maint_ticket t WHERE t.wp_id = wp.wp_id)
    AND  wp.tech_id IS NOT NULL AND ROWNUM = 1;
  pkg_waterpoint_maint.register_fault(v_wp.wpdx_code, 'USSD', 'NO_WATER', '0788000001', 'Tap dry since morning', v_ref, v_out);
  prc_log_test('K1.1','register_fault','NORMAL','first report creates a ticket','NEW_TICKET', v_out || ' ' || v_ref);
  SELECT current_status INTO v_act FROM water_point WHERE wp_id = v_wp.wp_id;
  prc_log_test('K1.2','register_fault','NORMAL','point status follows the fault','NON_FUNCTIONAL', v_act);
  pkg_waterpoint_maint.register_fault(LOWER(v_wp.wpdx_code), 'sms', 'no_water', '0788000002', NULL, v_ref2, v_out);
  prc_log_test('K1.3','register_fault','EDGE','second person, lower-case input: linked to same ticket',
               'LINKED ' || v_ref, v_out || ' ' || v_ref2);
  SELECT report_count INTO v_count FROM maint_ticket WHERE ticket_ref = v_ref;
  prc_log_test('K1.4','register_fault','EDGE','report_count increased to 2','2', TO_CHAR(v_count));
  BEGIN pkg_waterpoint_maint.register_fault(v_wp.wpdx_code, 'APP', 'NO_WATER', '0788000001', NULL, v_ref2, v_out);
  EXCEPTION WHEN pkg_waterpoint_maint.e_duplicate_report THEN v_act := SQLERRM; END;
  prc_log_test('K1.5','register_fault','INVALID','same reporter again within 24 h (e_duplicate_report)','ORA-20002', v_act);
  BEGIN pkg_waterpoint_maint.register_fault('6GCF2222+222', 'USSD', 'LEAK', '0788000003', NULL, v_ref2, v_out);
  EXCEPTION WHEN pkg_waterpoint_maint.e_invalid_code THEN v_act := SQLERRM; END;
  prc_log_test('K1.6','register_fault','INVALID','unknown water point code (e_invalid_code)','ORA-20001', v_act);
  BEGIN pkg_waterpoint_maint.register_fault(v_wp.wpdx_code, 'EMAIL', 'LEAK', '0788000003', NULL, v_ref2, v_out);
  EXCEPTION WHEN OTHERS THEN v_act := SQLERRM; END;
  prc_log_test('K1.7','register_fault','INVALID','unsupported channel','ORA-20003: Channel', v_act);

  -- ---------------- K2 assign_technician (explicit cursor) ----------------
  v_tid := pkg_waterpoint_maint.get_ticket_id(v_ref);
  pkg_waterpoint_maint.assign_technician(v_tid, v_staff, v_jobs);
  SELECT status INTO v_status FROM maint_ticket WHERE ticket_id = v_tid;
  prc_log_test('K2.1','assign_technician','NORMAL','ticket assigned to least-busy technician '||v_staff||' ('||v_jobs||' jobs)',
               'ASSIGNED', v_status);
  BEGIN
    SELECT ticket_id INTO v_count FROM maint_ticket WHERE status = 'CLOSED' AND ROWNUM = 1;
    pkg_waterpoint_maint.assign_technician(v_count, v_staff, v_jobs);
  EXCEPTION WHEN pkg_waterpoint_maint.e_ticket_state THEN v_act := SQLERRM; END;
  prc_log_test('K2.2','assign_technician','INVALID','cannot assign a CLOSED ticket (e_ticket_state)','ORA-20004', v_act);
  BEGIN pkg_waterpoint_maint.assign_technician(-1, v_staff, v_jobs); EXCEPTION WHEN OTHERS THEN v_act := SQLERRM; END;
  prc_log_test('K2.3','assign_technician','INVALID','unknown ticket','ORA-20004', v_act);

  -- ---------------- T1 TRANSACTION: failure part-way leaves data unchanged ----------------
  SELECT COUNT(*) INTO v_before_r FROM repair_activity WHERE ticket_id = v_tid;
  SELECT stock_qty INTO v_before_s FROM spare_part WHERE part_code = 'FIT-COUP-25';
  BEGIN
    -- first part is in stock (would be deducted), second part is short -> whole visit undone
    pkg_waterpoint_maint.record_repair(v_tid, 'Replaced coupling and cylinder', 3, 'PASS',
                                       'FIT-COUP-25:2,HP-IM-CYL:500', v_rid, v_cost);
  EXCEPTION WHEN pkg_waterpoint_maint.e_insufficient_stock THEN v_act := SQLERRM; END;
  SELECT COUNT(*) INTO v_after_r FROM repair_activity WHERE ticket_id = v_tid;
  SELECT stock_qty INTO v_after_s FROM spare_part WHERE part_code = 'FIT-COUP-25';
  SELECT status INTO v_status FROM maint_ticket WHERE ticket_id = v_tid;
  prc_log_test('T1.1','record_repair','TXN','short stock raises e_insufficient_stock','ORA-20006', v_act);
  prc_log_test('T1.2','record_repair','TXN','repairs/coupling stock/status unchanged after rollback to savepoint',
               v_before_r || '/' || v_before_s || '/ASSIGNED', v_after_r || '/' || v_after_s || '/' || v_status);

  -- ---------------- K3 record_repair ----------------
  pkg_waterpoint_maint.record_repair(v_tid, 'Temporary fix, low flow', 1.5, 'FAIL', NULL, v_rid, v_cost);
  SELECT status INTO v_status FROM maint_ticket WHERE ticket_id = v_tid;
  prc_log_test('K3.1','record_repair','EDGE','failed flow test keeps ticket IN_PROGRESS (labour 1.5 h x 3000 = 4500)',
               'IN_PROGRESS/4500', v_status || '/' || v_cost);
  pkg_waterpoint_maint.record_repair(v_tid, 'Replaced tap and coupling', 2, 'PASS',
                                     'TAP-BIB-15:1, FIT-COUP-25:2, FIT-COUP-25:1', v_rid, v_cost);
  SELECT status INTO v_status FROM maint_ticket WHERE ticket_id = v_tid;
  prc_log_test('K3.2','record_repair','NORMAL','PASS -> RESOLVED; cost 2x3000 + 6500 + 3x3500 = 23000 (duplicate part merged)',
               'RESOLVED/23000', v_status || '/' || v_cost);
  BEGIN pkg_waterpoint_maint.record_repair(v_tid, 'x', 100, 'PASS', NULL, v_rid, v_cost); EXCEPTION WHEN OTHERS THEN v_act := SQLERRM; END;
  prc_log_test('K3.3','record_repair','INVALID','100 labour hours rejected','ORA-20003', v_act);

  -- ---------------- K4 close_ticket ----------------
  pkg_waterpoint_maint.close_ticket(v_tid, 'N', v_down);
  SELECT status INTO v_status FROM maint_ticket WHERE ticket_id = v_tid;
  prc_log_test('K4.1','close_ticket','EDGE','community says "still no water" -> back to ASSIGNED','ASSIGNED', v_status);
  pkg_waterpoint_maint.record_repair(v_tid, 'Second visit: valve replaced', 1, 'PASS', 'VLV-GATE-25:1', v_rid, v_cost);
  pkg_waterpoint_maint.close_ticket(v_tid, 'y', v_down);
  SELECT status INTO v_status FROM maint_ticket WHERE ticket_id = v_tid;
  prc_log_test('K4.2','close_ticket','NORMAL','confirmed -> CLOSED with downtime >= 0','CLOSED', v_status || ' downtime=' || v_down);
  BEGIN pkg_waterpoint_maint.close_ticket(v_tid, 'Y', v_down); EXCEPTION WHEN OTHERS THEN v_act := SQLERRM; END;
  prc_log_test('K4.3','close_ticket','INVALID','closing twice is refused','ORA-20004', v_act);
  BEGIN pkg_waterpoint_maint.close_ticket(v_tid, 'X', v_down); EXCEPTION WHEN OTHERS THEN v_act := SQLERRM; END;
  prc_log_test('K4.4','close_ticket','INVALID','confirmation must be Y or N','ORA-20003', v_act);

  -- ---------------- private helpers are hidden ----------------
  SELECT COUNT(*) INTO v_count FROM user_arguments
  WHERE  package_name = 'PKG_WATERPOINT_MAINT' AND object_name = 'HASH_PHONE';
  prc_log_test('K5.1','pkg_waterpoint_maint','EDGE','hash_phone is private: not listed in the package spec','0',
               TO_CHAR(v_count));
  ROLLBACK;
END;
/

PROMPT ===== T2: rolled back - the test ticket does not exist any more
SELECT COUNT(*) test_tickets_left FROM maint_ticket WHERE data_origin = 'APP';
SELECT COUNT(*) test_technicians_left FROM technician WHERE staff_code IN ('TEC-RULDO-09','TEC-RULDO-10');
SET FEEDBACK ON
