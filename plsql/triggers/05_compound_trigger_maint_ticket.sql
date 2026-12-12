-- =====================================================================
-- Student   : Kevin Bizimana
-- Student ID: 29005
-- Group     : tue
-- Project   : Rwanda Community Water Point Functionality and
--             Maintenance Tracking System
-- PDB       : tue_29005_kevin_waterpoint_db
-- File      : plsql/triggers/05_compound_trigger_maint_ticket.sql
-- Purpose   : Phase VI Task 3 - COMPOUND trigger on MAINT_TICKET.
--   BEFORE STATEMENT : weekday / holiday rule, checked once, audited.
--   AFTER EACH ROW   : remember which technicians received a ticket and
--                      count the rows touched (no query on MAINT_TICKET
--                      here: that would raise ORA-04091 mutating table).
--   AFTER STATEMENT  : the table is stable again, so we can query it:
--                      reject the statement if any technician now has
--                      more open jobs than max_open_jobs, and write the
--                      row count into the audit row.
-- Why compound: these three steps must share state (the list of
-- technicians, the counter). Separate simple triggers cannot share local
-- variables, and a row-level trigger cannot read MAINT_TICKET itself.
-- =====================================================================
CREATE OR REPLACE TRIGGER trg_maint_ticket_compound
FOR INSERT OR UPDATE OR DELETE ON maint_ticket
COMPOUND TRIGGER

  TYPE t_tech_ids IS TABLE OF BOOLEAN INDEX BY PLS_INTEGER;   -- set of technician ids
  g_techs     t_tech_ids;
  g_rows      PLS_INTEGER := 0;
  g_operation VARCHAR2(6);

  BEFORE STATEMENT IS
  BEGIN
    g_operation := CASE WHEN INSERTING THEN 'INSERT' WHEN UPDATING THEN 'UPDATE' ELSE 'DELETE' END;
    g_techs.DELETE;
    g_rows := 0;
    pkg_restriction.check_dml('MAINT_TICKET', g_operation);   -- raises -20100 when denied
  END BEFORE STATEMENT;

  AFTER EACH ROW IS
  BEGIN
    g_rows := g_rows + 1;
    IF NOT DELETING AND :NEW.technician_id IS NOT NULL
       AND :NEW.status IN ('ASSIGNED','IN_PROGRESS')
       AND (INSERTING OR NVL(:OLD.technician_id, -1) <> :NEW.technician_id
            OR :OLD.status NOT IN ('ASSIGNED','IN_PROGRESS')) THEN
      g_techs(:NEW.technician_id) := TRUE;
    END IF;
  END AFTER EACH ROW;

  AFTER STATEMENT IS
    v_id    PLS_INTEGER;
    v_open  PLS_INTEGER;
    v_max   technician.max_open_jobs%TYPE;
    v_code  technician.staff_code%TYPE;
  BEGIN
    v_id := g_techs.FIRST;
    WHILE v_id IS NOT NULL LOOP
      SELECT COUNT(*) INTO v_open FROM maint_ticket
      WHERE  technician_id = v_id AND status IN ('ASSIGNED','IN_PROGRESS');
      SELECT max_open_jobs, staff_code INTO v_max, v_code FROM technician WHERE technician_id = v_id;
      IF v_open > v_max THEN
        RAISE_APPLICATION_ERROR(-20102, 'Technician ' || v_code || ' would have ' || v_open
                                || ' open jobs (limit ' || v_max || '). Assign someone else.');
      END IF;
      v_id := g_techs.NEXT(v_id);
    END LOOP;
    pkg_restriction.log_row_count('MAINT_TICKET', g_operation, g_rows);
  END AFTER STATEMENT;

END trg_maint_ticket_compound;
/
SHOW ERRORS
