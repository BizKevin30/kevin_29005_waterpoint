-- =====================================================================
-- Student   : Kevin Bizimana
-- Student ID: 29005
-- Group     : tue
-- Project   : Rwanda Community Water Point Functionality and
--             Maintenance Tracking System
-- PDB       : tue_29005_kevin_waterpoint_db
-- File      : plsql/procedures/09_prc_escalate_overdue_tickets.sql
-- Purpose   : Nightly SLA job (run by DBMS_SCHEDULER, innovation). Finds
--             every open ticket past its deadline, works out the
--             escalation level it has reached (1 / 2 / 3), inserts the
--             missing escalations and re-scores ticket priority.
--             BULK COLLECT + FORALL: one round trip for hundreds of rows
--             instead of one INSERT per ticket.
-- Params    : IN     p_run_date   (default SYSDATE; tests pass a fixed date)
--             OUT    p_escalated  number of escalation rows created
--             IN OUT p_rescored   IN: running total from earlier batches,
--                                 OUT: + tickets re-scored in this run
-- Commit    : YES - this is a top-level batch job with no caller to
--             commit for it. On any error everything is rolled back.
-- =====================================================================
CREATE OR REPLACE PROCEDURE prc_escalate_overdue_tickets (
  p_run_date  IN     DATE DEFAULT SYSDATE,
  p_escalated OUT    PLS_INTEGER,
  p_rescored  IN OUT PLS_INTEGER
)
IS
  TYPE t_ticket_ids IS TABLE OF maint_ticket.ticket_id%TYPE;
  TYPE t_levels     IS TABLE OF escalation.escalation_level%TYPE;
  TYPE t_overdue    IS TABLE OF escalation.days_overdue%TYPE;
  TYPE t_reasons    IS TABLE OF escalation.reason%TYPE;

  v_ids     t_ticket_ids;
  v_levels  t_levels;
  v_overdue t_overdue;
  v_reasons t_reasons;
  v_l2      NUMBER := TO_NUMBER(fn_get_param('ESCALATION_L2_DAYS'));
  v_l3      NUMBER := TO_NUMBER(fn_get_param('ESCALATION_L3_DAYS'));
BEGIN
  p_rescored := NVL(p_rescored, 0);

  -- every (ticket, level) that is due but not yet recorded
  SELECT t.ticket_id, lv.lvl, TRUNC(p_run_date - t.sla_due_at),
         CASE lv.lvl WHEN 1 THEN 'SLA deadline missed: district WASH officer notified'
                     WHEN 2 THEN 'Overdue ' || v_l2 || '+ days: WASAC rural water manager'
                     ELSE        'Overdue ' || v_l3 || '+ days: district executive' END
  BULK COLLECT INTO v_ids, v_levels, v_overdue, v_reasons
  FROM   maint_ticket t
  CROSS JOIN (SELECT LEVEL lvl FROM dual CONNECT BY LEVEL <= 3) lv
  WHERE  t.status IN ('OPEN','ASSIGNED','IN_PROGRESS')
    AND  t.sla_due_at < p_run_date
    AND  TRUNC(p_run_date - t.sla_due_at) >= CASE lv.lvl WHEN 1 THEN 1 WHEN 2 THEN v_l2 ELSE v_l3 END
    AND  NOT EXISTS (SELECT 1 FROM escalation e
                     WHERE e.ticket_id = t.ticket_id AND e.escalation_level = lv.lvl);

  FORALL i IN 1 .. v_ids.COUNT
    INSERT INTO escalation (ticket_id, escalation_level, escalated_at, days_overdue, reason)
    VALUES (v_ids(i), v_levels(i), p_run_date, v_overdue(i), v_reasons(i));
  p_escalated := SQL%ROWCOUNT;

  -- keep older escalations' day counters current
  UPDATE escalation e SET days_overdue =
         (SELECT TRUNC(p_run_date - t.sla_due_at) FROM maint_ticket t WHERE t.ticket_id = e.ticket_id)
  WHERE  e.is_resolved = 'N';

  -- re-score all open tickets: priority grows with days open (bulk: one UPDATE)
  UPDATE maint_ticket t
  SET    priority_score = fn_priority_score(t.wp_id, GREATEST(p_run_date - t.opened_at, 0), t.report_count)
  WHERE  t.status IN ('OPEN','ASSIGNED','IN_PROGRESS');
  p_rescored := p_rescored + SQL%ROWCOUNT;

  COMMIT;
EXCEPTION
  WHEN OTHERS THEN
    ROLLBACK;
    RAISE_APPLICATION_ERROR(-20020, 'Nightly escalation failed and was rolled back: ' || SQLERRM);
END prc_escalate_overdue_tickets;
/
SHOW ERRORS
