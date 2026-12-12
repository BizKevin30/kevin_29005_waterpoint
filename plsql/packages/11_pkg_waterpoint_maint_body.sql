-- =====================================================================
-- Student   : Kevin Bizimana
-- Student ID: 29005
-- Group     : tue
-- Project   : Rwanda Community Water Point Functionality and
--             Maintenance Tracking System
-- PDB       : tue_29005_kevin_waterpoint_db
-- File      : plsql/packages/11_pkg_waterpoint_maint_body.sql
-- Purpose   : Package BODY. Private helpers (not callable from outside):
--             normalise_phone, hash_phone, lock_ticket, raise_unexpected.
-- Run as    : kevin_admin
-- =====================================================================
-- Error policy: our own errors (-20001..-20099) and the Phase VI
-- restriction errors (-20100..-20199) already carry a user message, so
-- they are re-raised unchanged; any other Oracle error is wrapped into a
-- readable -20099 message that names the step that failed.
-- =====================================================================
CREATE OR REPLACE PACKAGE BODY pkg_waterpoint_maint
IS
  -- ===================== private helpers =============================
  FUNCTION normalise_phone (p_phone IN VARCHAR2) RETURN VARCHAR2 IS
    v_digits VARCHAR2(30) := REGEXP_REPLACE(p_phone, '[^0-9]', '');
  BEGIN
    IF v_digits LIKE '07%' THEN v_digits := '25' || v_digits; END IF;
    IF v_digits IS NULL OR NOT REGEXP_LIKE(v_digits, '^2507[2389][0-9]{7}$') THEN
      RAISE_APPLICATION_ERROR(-20003, 'Phone must be a Rwandan mobile number like 0788123456.');
    END IF;
    RETURN v_digits;
  END normalise_phone;

  -- SHA-256 of the phone: we can recognise the same reporter again without storing the number
  FUNCTION hash_phone (p_phone IN VARCHAR2) RETURN fault_report.reporter_hash%TYPE IS
  BEGIN
    RETURN RAWTOHEX(DBMS_CRYPTO.HASH(UTL_I18N.STRING_TO_RAW(normalise_phone(p_phone), 'AL32UTF8'),
                                     DBMS_CRYPTO.HASH_SH256));
  END hash_phone;

  -- read and lock one ticket; nobody else can change it until we commit/rollback
  FUNCTION lock_ticket (p_ticket_id IN maint_ticket.ticket_id%TYPE) RETURN maint_ticket%ROWTYPE IS
    v_t maint_ticket%ROWTYPE;
  BEGIN
    SELECT * INTO v_t FROM maint_ticket WHERE ticket_id = p_ticket_id FOR UPDATE;
    RETURN v_t;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20004, 'Ticket id ' || p_ticket_id || ' does not exist.');
  END lock_ticket;

  -- called from WHEN OTHERS after business errors (-20000..-20199) were re-raised
  PROCEDURE raise_unexpected (p_step IN VARCHAR2, p_sqlerrm IN VARCHAR2) IS
  BEGIN
    RAISE_APPLICATION_ERROR(-20099, p_step || ' failed: ' || p_sqlerrm);
  END raise_unexpected;

  -- ===================== register_fault ===============================
  PROCEDURE register_fault (
    p_wp_code     IN  water_point.wpdx_code%TYPE,
    p_channel     IN  fault_report.channel%TYPE,
    p_category    IN  fault_report.fault_category%TYPE,
    p_phone       IN  VARCHAR2,
    p_description IN  fault_report.description%TYPE DEFAULT NULL,
    p_ticket_ref  OUT maint_ticket.ticket_ref%TYPE,
    p_outcome     OUT VARCHAR2
  ) IS
    v_wp        water_point%ROWTYPE;
    v_hash      fault_report.reporter_hash%TYPE;
    v_window_h  NUMBER := TO_NUMBER(fn_get_param('DUPLICATE_WINDOW_HOURS'));
    v_dupes     PLS_INTEGER;
    v_ticket    maint_ticket%ROWTYPE;
    v_channel   fault_report.channel%TYPE  := UPPER(TRIM(p_channel));
    v_category  fault_report.fault_category%TYPE := UPPER(TRIM(p_category));
    v_now       DATE := SYSDATE;
  BEGIN
    -- 1. validate input (clear messages before any CHECK constraint fires)
    IF v_channel NOT IN ('USSD','SMS','APP','FIELD') OR v_channel IS NULL THEN
      RAISE_APPLICATION_ERROR(-20003, 'Channel must be USSD, SMS, APP or FIELD.');
    END IF;
    IF v_category IS NULL OR v_category NOT IN
       ('NO_WATER','LEAK','BROKEN_TAP','PUMP_FAILURE','PIPE_BURST','WATER_QUALITY','LOW_FLOW','OTHER') THEN
      RAISE_APPLICATION_ERROR(-20003, 'Unknown fault type "' || p_category || '".');
    END IF;
    IF fn_is_valid_wp_code(p_wp_code) = 'N' THEN
      RAISE_APPLICATION_ERROR(-20001, 'Water point code "' || SUBSTR(p_wp_code, 1, 30)
                              || '" was not found. Check the code painted on the tap stand.');
    END IF;
    v_hash := hash_phone(p_phone);

    SELECT * INTO v_wp FROM water_point WHERE UPPER(wpdx_code) = UPPER(TRIM(p_wp_code));

    -- 2. same person, same point, inside the window -> duplicate (uses idx_fault_report_wp_reported)
    SELECT COUNT(*) INTO v_dupes FROM fault_report
    WHERE  wp_id = v_wp.wp_id AND reporter_hash = v_hash
      AND  reported_at > v_now - v_window_h / 24;
    IF v_dupes > 0 THEN
      RAISE_APPLICATION_ERROR(-20002, 'You already reported this water point in the last '
                              || v_window_h || ' hours. Your earlier report is being handled.');
    END IF;

    -- 3. open ticket already? link this report to it as a confirmation
    BEGIN
      SELECT * INTO v_ticket FROM maint_ticket
      WHERE  wp_id = v_wp.wp_id AND status IN ('OPEN','ASSIGNED','IN_PROGRESS','RESOLVED')
      FOR UPDATE;
      INSERT INTO fault_report (wp_id, ticket_id, channel, fault_category, reporter_hash,
                                description, report_status, reported_at)
      VALUES (v_wp.wp_id, v_ticket.ticket_id, v_channel, v_category, v_hash,
              p_description, 'LINKED', v_now);
      UPDATE maint_ticket
      SET    report_count   = report_count + 1,
             priority_score = fn_priority_score(wp_id, v_now - opened_at, report_count + 1)
      WHERE  ticket_id = v_ticket.ticket_id;
      p_ticket_ref := v_ticket.ticket_ref;
      p_outcome    := 'LINKED';
      RETURN;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN NULL;           -- no open ticket: create one below
      WHEN TOO_MANY_ROWS THEN
        RAISE_APPLICATION_ERROR(-20004, 'Data problem: more than one open ticket for point '
                                || v_wp.wpdx_code || '. Ask the officer to merge them.');
    END;

    -- 4. new ticket: the point's status follows the fault reported
    UPDATE water_point
    SET    current_status   = CASE WHEN v_category IN ('NO_WATER','PIPE_BURST','PUMP_FAILURE','WATER_QUALITY')
                                   THEN 'NON_FUNCTIONAL' ELSE 'NEEDS_REPAIR' END,
           last_status_date = v_now
    WHERE  wp_id = v_wp.wp_id;

    p_ticket_ref := 'WP-' || TO_CHAR(v_now, 'YYYY') || '-' || LPAD(seq_ticket_ref.NEXTVAL, 6, '0');
    INSERT INTO maint_ticket (ticket_ref, wp_id, fault_category, priority_score, status,
                              opened_at, sla_due_at, data_origin)
    VALUES (p_ticket_ref, v_wp.wp_id, v_category, fn_priority_score(v_wp.wp_id, 0, 1), 'OPEN',
            v_now, fn_sla_due_date(v_now, v_category), 'APP')
    RETURNING ticket_id INTO v_ticket.ticket_id;

    INSERT INTO fault_report (wp_id, ticket_id, channel, fault_category, reporter_hash,
                              description, report_status, reported_at)
    VALUES (v_wp.wp_id, v_ticket.ticket_id, v_channel, v_category, v_hash,
            p_description, 'LINKED', v_now);
    p_outcome := 'NEW_TICKET';
  EXCEPTION
    WHEN OTHERS THEN
      IF SQLCODE BETWEEN -20199 AND -20000 THEN RAISE; END IF;   -- already a clear message
      raise_unexpected('Registering the fault', SQLERRM);
  END register_fault;

  -- ===================== assign_technician ============================
  PROCEDURE assign_technician (
    p_ticket_id   IN  maint_ticket.ticket_id%TYPE,
    p_staff_code  OUT technician.staff_code%TYPE,
    p_open_jobs   OUT PLS_INTEGER
  ) IS
    -- EXPLICIT CURSOR: candidates of one district, least busy first
    CURSOR c_candidates (cp_district_id district.district_id%TYPE) IS
      SELECT te.technician_id, te.staff_code, te.max_open_jobs,
             (SELECT COUNT(*) FROM maint_ticket t
              WHERE  t.technician_id = te.technician_id
                AND  t.status IN ('ASSIGNED','IN_PROGRESS')) AS open_jobs
      FROM   technician te
      WHERE  te.district_id = cp_district_id AND te.is_active = 'Y'
      ORDER  BY open_jobs, DECODE(te.skill_level, 'LEAD', 1, 'SENIOR', 2, 3), te.staff_code;
    r_cand      c_candidates%ROWTYPE;
    v_ticket    maint_ticket%ROWTYPE;
    v_district  district.district_id%TYPE;
    v_found     BOOLEAN := FALSE;
  BEGIN
    v_ticket := lock_ticket(p_ticket_id);
    IF v_ticket.status NOT IN ('OPEN','ASSIGNED') THEN
      RAISE_APPLICATION_ERROR(-20004, 'Ticket ' || v_ticket.ticket_ref || ' is ' || v_ticket.status
                              || '; only OPEN or ASSIGNED tickets can be (re)assigned.');
    END IF;

    SELECT s.district_id INTO v_district
    FROM   water_point wp JOIN sector s ON s.sector_id = wp.sector_id
    WHERE  wp.wp_id = v_ticket.wp_id;

    OPEN c_candidates(v_district);
    LOOP
      FETCH c_candidates INTO r_cand;
      EXIT WHEN c_candidates%NOTFOUND;
      -- skip the technician already on the ticket when reassigning
      IF r_cand.open_jobs < r_cand.max_open_jobs
         AND (v_ticket.technician_id IS NULL OR r_cand.technician_id <> v_ticket.technician_id) THEN
        v_found := TRUE;
        EXIT;
      END IF;
    END LOOP;
    CLOSE c_candidates;

    IF NOT v_found THEN
      RAISE_APPLICATION_ERROR(-20005, 'No technician in this district has capacity. '
                              || 'Escalate ticket ' || v_ticket.ticket_ref || ' to WASAC.');
    END IF;

    UPDATE maint_ticket
    SET    technician_id = r_cand.technician_id, status = 'ASSIGNED', assigned_at = SYSDATE
    WHERE  ticket_id = p_ticket_id;

    p_staff_code := r_cand.staff_code;
    p_open_jobs  := r_cand.open_jobs + 1;
  EXCEPTION
    WHEN OTHERS THEN
      IF c_candidates%ISOPEN THEN CLOSE c_candidates; END IF;
      IF SQLCODE BETWEEN -20199 AND -20000 THEN RAISE; END IF;
      raise_unexpected('Assigning a technician', SQLERRM);
  END assign_technician;

  -- ===================== record_repair ================================
  PROCEDURE record_repair (
    p_ticket_id   IN  maint_ticket.ticket_id%TYPE,
    p_work_done   IN  repair_activity.work_done%TYPE,
    p_hours       IN  repair_activity.labour_hours%TYPE,
    p_flow_test   IN  repair_activity.flow_test_result%TYPE,
    p_parts       IN  VARCHAR2 DEFAULT NULL,
    p_repair_id   OUT repair_activity.repair_id%TYPE,
    p_total_cost  OUT NUMBER
  ) IS
    v_ticket    maint_ticket%ROWTYPE;
    v_rate      NUMBER := TO_NUMBER(fn_get_param('LABOUR_RATE_RWF'));
    v_item      VARCHAR2(60);
    v_code      spare_part.part_code%TYPE;
    v_qty       part_usage.quantity%TYPE;
    v_part      spare_part%ROWTYPE;
    v_flow      repair_activity.flow_test_result%TYPE := UPPER(TRIM(p_flow_test));
    v_idx       PLS_INTEGER := 1;
  BEGIN
    IF p_hours IS NULL OR p_hours <= 0 OR p_hours > 72 THEN
      RAISE_APPLICATION_ERROR(-20003, 'Labour hours must be between 0 and 72.');
    END IF;
    IF v_flow IS NULL OR v_flow NOT IN ('PASS','FAIL') THEN
      RAISE_APPLICATION_ERROR(-20003, 'Flow test result must be PASS or FAIL.');
    END IF;
    IF TRIM(p_work_done) IS NULL THEN
      RAISE_APPLICATION_ERROR(-20003, 'Describe the work done.');
    END IF;

    v_ticket := lock_ticket(p_ticket_id);
    IF v_ticket.status NOT IN ('ASSIGNED','IN_PROGRESS') THEN
      RAISE_APPLICATION_ERROR(-20004, 'Ticket ' || v_ticket.ticket_ref || ' is ' || v_ticket.status
                              || '; assign a technician before recording a repair.');
    END IF;

    SAVEPOINT sp_before_repair;              -- everything below succeeds or fails together

    INSERT INTO repair_activity (ticket_id, technician_id, repair_date, work_done,
                                 labour_hours, labour_cost_rwf, flow_test_result)
    VALUES (p_ticket_id, v_ticket.technician_id, SYSDATE, p_work_done,
            p_hours, p_hours * v_rate, v_flow)
    RETURNING repair_id, labour_cost_rwf INTO p_repair_id, p_total_cost;

    -- parts list "CODE:QTY,CODE:QTY"
    LOOP
      v_item := TRIM(REGEXP_SUBSTR(p_parts, '[^,]+', 1, v_idx));
      EXIT WHEN v_item IS NULL;
      v_code := UPPER(TRIM(REGEXP_SUBSTR(v_item, '^[^:]+')));
      BEGIN
        v_qty := TO_NUMBER(NVL(REGEXP_SUBSTR(v_item, '[^:]+$', 1, 1), '1'));
        IF INSTR(v_item, ':') = 0 THEN v_qty := 1; END IF;
      EXCEPTION
        WHEN VALUE_ERROR THEN
          ROLLBACK TO sp_before_repair;
          RAISE_APPLICATION_ERROR(-20003, 'Quantity for part "' || v_code || '" is not a number.');
      END;

      BEGIN
        SELECT * INTO v_part FROM spare_part WHERE part_code = v_code FOR UPDATE;
      EXCEPTION
        WHEN NO_DATA_FOUND THEN
          ROLLBACK TO sp_before_repair;
          RAISE_APPLICATION_ERROR(-20003, 'Spare part "' || v_code || '" does not exist.');
      END;

      IF v_part.stock_qty < v_qty THEN
        ROLLBACK TO sp_before_repair;        -- undo the repair row AND earlier parts
        RAISE_APPLICATION_ERROR(-20006, 'Only ' || v_part.stock_qty || ' x ' || v_code
                                || ' in stock (' || v_qty || ' needed). Nothing was saved.');
      END IF;

      UPDATE spare_part SET stock_qty = stock_qty - v_qty WHERE part_id = v_part.part_id;
      BEGIN
        INSERT INTO part_usage (repair_id, part_id, quantity, unit_cost_rwf)
        VALUES (p_repair_id, v_part.part_id, v_qty, v_part.unit_cost_rwf);
      EXCEPTION
        WHEN DUP_VAL_ON_INDEX THEN           -- same part listed twice: add up the quantity
          UPDATE part_usage SET quantity = quantity + v_qty
          WHERE  repair_id = p_repair_id AND part_id = v_part.part_id;
      END;
      p_total_cost := p_total_cost + v_qty * v_part.unit_cost_rwf;
      v_idx := v_idx + 1;
    END LOOP;

    IF v_flow = 'PASS' THEN
      UPDATE maint_ticket SET status = 'RESOLVED', resolved_at = SYSDATE WHERE ticket_id = p_ticket_id;
      BEGIN
        INSERT INTO inspection (wp_id, inspection_date, inspection_type, water_available,
                                functionality_status, notes, data_origin)
        VALUES (v_ticket.wp_id, SYSDATE, 'FLOW_TEST', 'Y', 'FUNCTIONAL',
                'Flow test after repair ' || v_ticket.ticket_ref, 'APP');
      EXCEPTION
        WHEN DUP_VAL_ON_INDEX THEN
          -- found by test K4.2: two flow tests on one point in the same second.
          -- One inspection per (point, second, type) is the rule, so update it.
          UPDATE inspection
          SET    water_available = 'Y', functionality_status = 'FUNCTIONAL',
                 notes = 'Flow test after repair ' || v_ticket.ticket_ref || ' (repeated)'
          WHERE  wp_id = v_ticket.wp_id AND inspection_date = SYSDATE AND inspection_type = 'FLOW_TEST';
      END;
      UPDATE water_point SET current_status = 'FUNCTIONAL', last_status_date = SYSDATE
      WHERE  wp_id = v_ticket.wp_id;
    ELSE
      UPDATE maint_ticket SET status = 'IN_PROGRESS' WHERE ticket_id = p_ticket_id;
    END IF;
  EXCEPTION
    WHEN OTHERS THEN
      IF SQLCODE BETWEEN -20199 AND -20000 THEN RAISE; END IF;   -- already a clear message
      raise_unexpected('Recording the repair', SQLERRM);
  END record_repair;

  -- ===================== close_ticket =================================
  PROCEDURE close_ticket (
    p_ticket_id   IN  maint_ticket.ticket_id%TYPE,
    p_confirmed   IN  CHAR,
    p_downtime    OUT maint_ticket.downtime_days%TYPE
  ) IS
    v_ticket maint_ticket%ROWTYPE;
  BEGIN
    IF UPPER(p_confirmed) NOT IN ('Y','N') OR p_confirmed IS NULL THEN
      RAISE_APPLICATION_ERROR(-20003, 'Confirmation must be Y (water flows) or N (still broken).');
    END IF;
    v_ticket := lock_ticket(p_ticket_id);
    IF v_ticket.status <> 'RESOLVED' THEN
      RAISE_APPLICATION_ERROR(-20004, 'Ticket ' || v_ticket.ticket_ref || ' is ' || v_ticket.status
                              || '; only a RESOLVED ticket (flow test passed) can be confirmed.');
    END IF;

    IF UPPER(p_confirmed) = 'Y' THEN
      UPDATE maint_ticket SET status = 'CLOSED', closed_at = SYSDATE WHERE ticket_id = p_ticket_id;
      p_downtime := fn_downtime_days(p_ticket_id);
      UPDATE maint_ticket SET downtime_days = p_downtime WHERE ticket_id = p_ticket_id;
      UPDATE escalation SET is_resolved = 'Y' WHERE ticket_id = p_ticket_id AND is_resolved = 'N';
    ELSE
      -- community says there is still no water: back to the technician
      UPDATE maint_ticket SET status = 'ASSIGNED', resolved_at = NULL WHERE ticket_id = p_ticket_id;
      UPDATE water_point SET current_status = 'NON_FUNCTIONAL', last_status_date = SYSDATE
      WHERE  wp_id = v_ticket.wp_id;
      p_downtime := fn_downtime_days(p_ticket_id);
    END IF;
  EXCEPTION
    WHEN OTHERS THEN
      IF SQLCODE BETWEEN -20199 AND -20000 THEN RAISE; END IF;   -- already a clear message
      raise_unexpected('Closing the ticket', SQLERRM);
  END close_ticket;

  -- ===================== get_ticket_id ================================
  FUNCTION get_ticket_id (p_ticket_ref IN maint_ticket.ticket_ref%TYPE)
    RETURN maint_ticket.ticket_id%TYPE IS
    v_id maint_ticket.ticket_id%TYPE;
  BEGIN
    SELECT ticket_id INTO v_id FROM maint_ticket WHERE ticket_ref = UPPER(TRIM(p_ticket_ref));
    RETURN v_id;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20004, 'Ticket "' || p_ticket_ref || '" does not exist.');
  END get_ticket_id;
END pkg_waterpoint_maint;
/
SHOW ERRORS
