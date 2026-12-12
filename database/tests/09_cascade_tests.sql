-- =====================================================================
-- Student   : Kevin Bizimana
-- Student ID: 29005
-- Group     : tue
-- Project   : Rwanda Community Water Point Functionality and
--             Maintenance Tracking System
-- PDB       : tue_29005_kevin_waterpoint_db
-- File      : database/tests/09_cascade_tests.sql
-- Purpose   : Phase IV Task 4 - demonstrate each delete rule: delete a
--             parent and show what happened to the children (deleted,
--             set to NULL, or delete rejected). Rolled back at the end.
-- Run as    : kevin_admin @ tue_29005_kevin_waterpoint_db
-- =====================================================================
SET ECHO ON FEEDBACK ON LINESIZE 200 PAGESIZE 100 SERVEROUTPUT ON
WHENEVER SQLERROR CONTINUE
SELECT SYS_CONTEXT('USERENV','CON_NAME') pdb, USER, TO_CHAR(SYSDATE,'YYYY-MM-DD HH24:MI') run_at FROM dual;

-- pick the test rows once
VARIABLE v_ticket NUMBER
VARIABLE v_wp_free NUMBER
VARIABLE v_wp_busy NUMBER
VARIABLE v_tech NUMBER
BEGIN
  -- a closed ticket that has repairs, parts, escalations and reports
  SELECT MIN(t.ticket_id) INTO :v_ticket FROM maint_ticket t
  WHERE  EXISTS (SELECT 1 FROM escalation e WHERE e.ticket_id = t.ticket_id)
    AND  EXISTS (SELECT 1 FROM repair_activity r JOIN part_usage pu ON pu.repair_id = r.repair_id WHERE r.ticket_id = t.ticket_id)
    AND  t.report_count > 1;
  -- a water point with inspections but no tickets/reports
  SELECT MIN(wp_id) INTO :v_wp_free FROM water_point wp
  WHERE  NOT EXISTS (SELECT 1 FROM maint_ticket t WHERE t.wp_id = wp.wp_id)
    AND  NOT EXISTS (SELECT 1 FROM fault_report f WHERE f.wp_id = wp.wp_id);
  -- a water point that has tickets
  SELECT MIN(wp_id) INTO :v_wp_busy FROM maint_ticket;
  -- a technician with assigned tickets
  SELECT technician_id INTO :v_tech FROM (
    SELECT technician_id FROM maint_ticket WHERE technician_id IS NOT NULL
    AND status IN ('ASSIGNED','IN_PROGRESS') GROUP BY technician_id ORDER BY COUNT(*) DESC) WHERE ROWNUM = 1;
END;
/
PRINT v_ticket
PRINT v_wp_free
PRINT v_wp_busy

PROMPT ===================== 1. ON DELETE CASCADE ==========================
PROMPT Children of the ticket BEFORE delete
SELECT (SELECT COUNT(*) FROM repair_activity WHERE ticket_id = :v_ticket) repairs,
       (SELECT COUNT(*) FROM part_usage pu JOIN repair_activity r ON r.repair_id = pu.repair_id WHERE r.ticket_id = :v_ticket) part_usages,
       (SELECT COUNT(*) FROM escalation WHERE ticket_id = :v_ticket) escalations,
       (SELECT COUNT(*) FROM fault_report WHERE ticket_id = :v_ticket) linked_reports
FROM dual;
SAVEPOINT sp_cascade;
DELETE FROM maint_ticket WHERE ticket_id = :v_ticket;
PROMPT AFTER delete: repairs, part usage, escalations are gone (CASCADE, two levels deep);
PROMPT fault reports remain but lose their ticket link (SET NULL)
SELECT (SELECT COUNT(*) FROM repair_activity WHERE ticket_id = :v_ticket) repairs,
       (SELECT COUNT(*) FROM escalation WHERE ticket_id = :v_ticket) escalations,
       (SELECT COUNT(*) FROM fault_report WHERE ticket_id = :v_ticket) linked_reports
FROM dual;
ROLLBACK TO sp_cascade;

PROMPT Inspections of a water point BEFORE / AFTER deleting the point (CASCADE)
SELECT COUNT(*) inspections_before FROM inspection WHERE wp_id = :v_wp_free;
DELETE FROM water_point WHERE wp_id = :v_wp_free;
SELECT COUNT(*) inspections_after FROM inspection WHERE wp_id = :v_wp_free;
ROLLBACK TO sp_cascade;

PROMPT ===================== 2. ON DELETE SET NULL =========================
PROMPT Water points using technology 'Hand Pump - Afridev' BEFORE
SELECT COUNT(*) points_with_afridev FROM water_point wp JOIN water_tech t ON t.tech_id = wp.tech_id
WHERE  t.tech_name = 'Hand Pump - Afridev';
VARIABLE v_tid NUMBER
EXEC SELECT tech_id INTO :v_tid FROM water_tech WHERE tech_name = 'Hand Pump - Afridev';
SELECT COUNT(*) points_with_null_tech_before FROM water_point WHERE tech_id IS NULL;
DELETE FROM water_tech WHERE tech_id = :v_tid;
PROMPT AFTER: the points still exist, their tech_id became NULL
SELECT COUNT(*) points_still_pointing FROM water_point WHERE tech_id = :v_tid;
SELECT COUNT(*) points_with_null_tech_after FROM water_point WHERE tech_id IS NULL;
ROLLBACK TO sp_cascade;

PROMPT Technician leaves: open tickets stay, technician_id set to NULL (back to the officer queue)
SELECT COUNT(*) tickets_of_tech FROM maint_ticket WHERE technician_id = :v_tech AND status IN ('ASSIGNED','IN_PROGRESS');
-- repair history references the technician with NO ACTION, so first try shows the history rule:
DELETE FROM technician WHERE technician_id = :v_tech;
PROMPT (ORA-02292 above = fk_repair_activity_technician protects repair history: a technician
PROMPT  who already repaired something can only be deactivated, is_active = 'N')
-- a technician with open assignments but no repairs yet:
VARIABLE v_tech2 NUMBER
BEGIN
  SELECT MIN(t.technician_id) INTO :v_tech2 FROM maint_ticket t
  WHERE t.technician_id IS NOT NULL AND t.status IN ('ASSIGNED','IN_PROGRESS')
    AND NOT EXISTS (SELECT 1 FROM repair_activity r WHERE r.technician_id = t.technician_id);
  IF :v_tech2 IS NULL THEN  -- make one: move one open ticket to a brand new technician
    DECLARE
      v_district technician.district_id%TYPE;
    BEGIN
      SELECT district_id INTO v_district FROM technician WHERE technician_id = :v_tech;
      INSERT INTO technician (staff_code, display_name, district_id, hire_date)
      VALUES ('TEC-TEST-99', 'Technician TEST-99', v_district, SYSDATE)
      RETURNING technician_id INTO :v_tech2;
    END;
    UPDATE maint_ticket SET technician_id = :v_tech2
    WHERE  ticket_id = (SELECT MIN(ticket_id) FROM maint_ticket WHERE status IN ('ASSIGNED','IN_PROGRESS'));
  END IF;
END;
/
SELECT COUNT(*) open_tickets_before FROM maint_ticket WHERE technician_id = :v_tech2;
DELETE FROM technician WHERE technician_id = :v_tech2;
SELECT COUNT(*) open_tickets_still_linked FROM maint_ticket WHERE technician_id = :v_tech2;
SELECT COUNT(*) open_unassigned_now FROM maint_ticket WHERE technician_id IS NULL AND status IN ('ASSIGNED','IN_PROGRESS');
ROLLBACK TO sp_cascade;

PROMPT ===================== 3. NO ACTION (default) =========================
PROMPT Delete a water point that has tickets and reports -> ORA-02292 (fk_fault_report_water_point / fk_maint_ticket_water_point)
DELETE FROM water_point WHERE wp_id = :v_wp_busy;
PROMPT Delete a province that has districts -> ORA-02292 fk_district_province
DELETE FROM province WHERE province_name_en = 'Northern Province';
PROMPT Delete a spare part used in repairs -> ORA-02292 fk_part_usage_spare_part
DELETE FROM spare_part WHERE part_id = (SELECT MIN(part_id) FROM part_usage);

ROLLBACK;
PROMPT All test changes rolled back.
