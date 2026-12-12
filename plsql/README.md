# Phase V: PL/SQL design answers

**Student:** Kevin Bizimana · **ID:** 29005 · **Group:** tue · **PDB:** `tue_29005_kevin_waterpoint_db`  
**Project:** Rwanda Community Water Point Functionality and Maintenance Tracking System

## Objects (run in this order)

| # | Script | Object | Kind |
|---|---|---|---|
| 01 | `functions/01_fn_get_param.sql` | `fn_get_param` | function |
| 02 | `functions/02_fn_priority_score.sql` | `fn_priority_score` | function |
| 03 | `functions/03_fn_downtime_days.sql` | `fn_downtime_days` | function |
| 04 | `functions/04_fn_functionality_rate.sql` | `fn_functionality_rate` | function |
| 05 | `functions/05_fn_sla_due_date.sql` | `fn_sla_due_date` | function |
| 06 | `functions/06_fn_is_valid_wp_code.sql` | `fn_is_valid_wp_code` | function |
| 07 | `procedures/07_prc_register_technician.sql` | `prc_register_technician` | procedure |
| 08 | `procedures/08_prc_restock_part.sql` | `prc_restock_part` | procedure |
| 09 | `procedures/09_prc_escalate_overdue_tickets.sql` | `prc_escalate_overdue_tickets` | procedure (BULK COLLECT / FORALL) |
| 10–11 | `packages/10_..._spec.sql`, `11_..._body.sql` | `pkg_waterpoint_maint` (+ `seq_ticket_ref`) | package: `register_fault`, `assign_technician` (explicit cursor), `record_repair` (savepoint), `close_ticket`, `get_ticket_id` |
| A1–A5 | `analytics/*.sql` | window-function queries | RANK/DENSE_RANK, LAG/LEAD, SUM OVER, ROW_NUMBER/NTILE |
| Phase VI | `triggers/*.sql` | restriction, audit, search, security | see `docs/phase6_report.pdf` |

---

### 1. Which business problem does each subprogram solve, and why in the database?

| Object | Business problem |
|---|---|
| `fn_get_param` | Reads a setting (SLA days, labour rate, duplicate window ...) from `SYSTEM_PARAMETER` so no rule is hard-coded. |
| `fn_priority_score` | Decides **which broken point to repair first**: people served × status weight (no water 1, needs repair 0.5) × how long it has waited × how many people reported it. |
| `fn_downtime_days` | Days a point was without water: the project's main KPI. |
| `fn_functionality_rate` | % of points working, nationally or for one district (dashboard headline). |
| `fn_sla_due_date` | Repair deadline: 7 days for no water, pipe burst, pump failure or bad water; 14 days for the rest. |
| `fn_is_valid_wp_code` | Checks a code typed on USSD is a real Plus Code **and** exists, before a ticket is opened. |
| `prc_register_technician` | Adds staff with a generated staff code and a hashed phone number. |
| `prc_restock_part` | Adds stock safely when two storekeepers work at once (row lock + optimistic check) and says whether stock is still below the reorder level. |
| `prc_escalate_overdue_tickets` | Nightly: escalates tickets past their SLA (level 1 officer → 2 WASAC → 3 district executive) and re-scores every open ticket. Run by the `DBMS_SCHEDULER` job. |
| `pkg_waterpoint_maint.register_fault` | Turns a community report into a ticket: validates, blocks the same phone reporting twice in 24 h, **links** a second report to the open ticket instead of opening a new one, sets priority and SLA, marks the point non-functional. |
| `assign_technician` | Picks the least-loaded active technician of the same district (skill breaks ties) within the workload limit. |
| `record_repair` | Records the visit, labour cost and parts used, takes parts out of stock, records a flow test; PASS → ticket RESOLVED. |
| `close_ticket` | The community confirms water flows → ticket CLOSED, downtime stored, point FUNCTIONAL; or it reopens. |

**Why in the database:** the same rules must hold for **every channel**: USSD, SMS, the web app, SQL*Plus and the nightly job. If the duplicate check or the stock check lived in the Flask code, a report arriving by SMS (a different code path) or a script run by an officer could skip it. In PL/SQL there is one copy of each rule, next to the data, inside one transaction, with row locks. The application accounts (`wp_app`) only have `EXECUTE` on the package, so there is no way around it.

### 2. How will the code survive a change of column type or size?

Every variable and parameter that holds a column value is declared with **`%TYPE`** (`p_wp_code IN water_point.wpdx_code%TYPE`), and whole rows with **`%ROWTYPE`** (`v_ticket maint_ticket%ROWTYPE`, `r_cand c_candidates%ROWTYPE`). If `wpdx_code` grows from 20 to 30 characters, the next compile takes the new size; there is nothing to edit. Bulk collections are `TABLE OF maint_ticket.ticket_id%TYPE`. `USER_OBJECTS` shows dependent objects as INVALID after such a change, and Oracle recompiles them automatically on next use.

### 3. Which values may change, and how are they kept out of the code?

SLA days, the labour rate, the duplicate-report window (24 h), the default population when unknown, the archive age: all are rows in `SYSTEM_PARAMETER`, read through `fn_get_param`. Changing a rule is an `UPDATE`, not a recompile, and a missing setting raises a clear `ORA-20010` instead of silently using a wrong number. Status values (`OPEN`, `CLOSED` ...) are fixed vocabulary protected by CHECK constraints, so they are written as literals.

### 4. Which errors can each subprogram raise, and how are they made understandable?

The package spec declares named exceptions with `PRAGMA EXCEPTION_INIT`, so callers can catch them by name:

| Code | Exception | Raised when (example message) |
|---|---|---|
| -20001 | `e_invalid_code` | "Water point code ABC is not valid or does not exist." |
| -20002 | `e_duplicate_report` | same phone reported the same point within 24 h |
| -20003 | `e_invalid_input` | missing / out-of-range input (hours 0, unknown category, bad sort column) |
| -20004 | `e_ticket_state` | illegal step, e.g. closing a ticket that is not RESOLVED |
| -20005 | `e_no_technician` | no active technician with free capacity in that district |
| -20006 | `e_insufficient_stock` | not enough of a part; nothing is taken out |
| -20010 | (functions) | setting missing from SYSTEM_PARAMETER |
| -20100 / -20101 / -20102 | Phase VI | day rule denied / test clock not allowed / workload limit |

Predefined exceptions are handled where they can happen: `NO_DATA_FOUND` (unknown ticket, district or part → -20001/-20003 with the value in the message), `DUP_VAL_ON_INDEX` (staff code clash → retry; flow-test inspection in the same second → update instead), `TOO_MANY_ROWS`, `VALUE_ERROR` (bad quantity in the parts string) and `ORA-00054 resource busy` from `FOR UPDATE NOWAIT` ("another user is updating this part, try again"). Each handler re-raises our own business errors unchanged (`IF SQLCODE BETWEEN -20199 AND -20000 THEN RAISE`) and wraps anything unexpected through `raise_unexpected(step, SQLERRM)`, which names the step that failed. The Flask app shows only the text after `ORA-20xxx:` to the user.

### 5. Where does COMMIT happen?

**In the caller, not inside the package.** `register_fault` → `assign_technician` → `record_repair` are steps of one business transaction; if the package committed after each step, a failure in step 3 would leave half a repair saved. The caller (Flask route, test script) decides: `conn.commit()` on success, rollback on error. `record_repair` also uses a `SAVEPOINT` so a stock failure on the 3rd part undoes parts 1 and 2 but keeps the caller's earlier work.  
Two deliberate exceptions: `prc_escalate_overdue_tickets` **commits itself** because it is a batch job run by the scheduler with no caller to commit; and the audit/test logging uses **autonomous transactions** so their rows are saved even when the main work is rolled back.

### 6. What does each window-function result tell the business?

(Ticket history is simulated with a fixed seed and calibrated to real Rwandan downtime, so the numbers show what the system *would* tell a manager; see `data/dataset_card.md`.)

| Query | Function | Result (live run) | Decision it supports |
|---|---|---|---|
| `01_rank_districts_by_downtime` | `RANK`, `DENSE_RANK`, `AVG OVER ()` | Rwamagana ranks 1st for average downtime (18.7 days vs national 11.6); Ngoma ranks 1st for SLA breaches (83%) | send extra technicians or parts to the worst-ranked districts first |
| `02_monthly_trend_lag` | `LAG`, `LEAD` | tickets rose +33.8% Jan→Feb and +29.1% Aug→Sep (rainy-season starts) | stock parts and plan staff **before** the seasonal peaks |
| `03_running_total_people_restored` | `SUM OVER (ORDER BY)` | 631,607 people had water restored to date, through 976 closed repairs | impact figure for WASAC / donor reporting |
| `04_technician_ranking_by_district` | `ROW_NUMBER`, `NTILE(4)` | e.g. in Kicukiro TEC-KICRO-03 closes most jobs within SLA (42.9%); TEC-KICRO-02 sits in the slowest quartile | coaching, fair workload, training plan |
| `05_top_open_ticket_per_district` | `ROW_NUMBER` + `SUM OVER (PARTITION BY)` | top open ticket in Kicukiro: WP-2026-000336, 1,746 people waiting, 43 days, 19.6% of the district's waiting population | what the district officer should push today |

### 7. How do we prove everything compiled?

1. Every script ends with `SHOW ERRORS` and a query on `USER_ERRORS` for that object.  
2. `run_phase.ps1` scans each output for `ORA-`, `PLS-`, `SP2-` and "compilation errors" and prints the count per script (all 0; files in `screenshots/output_*.txt`).  
3. A final check: `SELECT object_type, COUNT(*), SUM(CASE WHEN status='VALID' THEN 1 END) FROM user_objects GROUP BY object_type`. Result: 7 functions, 5 procedures, 2 packages + 2 bodies, 9 triggers, 6 views: **all VALID**.  
4. The 56 tests call every object, which they could not do if it did not compile.

### 8. Naming convention

| Element | Convention | Example |
|---|---|---|
| Function / procedure / package / trigger | `fn_` / `prc_` / `pkg_` / `trg_` + verb or subject | `fn_priority_score`, `prc_restock_part`, `trg_water_point_restrict` |
| Package subprogram | verb_noun, no prefix (the package name is the prefix) | `pkg_waterpoint_maint.assign_technician` |
| Parameter | `p_` | `p_ticket_id` |
| Local variable | `v_` | `v_rate`, `v_ticket` |
| Cursor / cursor record | `c_` / `r_` | `c_candidates`, `r_cand` |
| Collection type / variable | `t_` / `l_` | `t_ticket_ids`, `l_ids` |
| Exception | `e_` | `e_duplicate_report` |
| Cursor parameter | `cp_` | `cp_district_id` |

A convention matters because the reader instantly knows where a name comes from: `p_wp_id` vs `v_wp_id` vs the column `wp_id`. That avoids the classic PL/SQL bug where a variable with the same name as a column makes `WHERE wp_id = wp_id` true for every row. It also makes errors in logs easy to trace to the object.

---

## Testing questions

Answered by the recorded results in **`tests/phase5_test_results.md`** (56/56 PASS):

1. **Normal inputs** (type NORMAL): e.g. 400 people, no water, new ticket → priority 4; a valid USSD report → `NEW` ticket with a WP-2026-… reference.
2. **Edge cases** (EDGE): SLA deadline crossing a month end and the year end (opened 28 Dec, pipe burst → 4 Jan); unknown population → `DEFAULT_POPULATION` used; a second person reporting the same fault in lower case → linked to the same ticket, `report_count` 2; stock reaching exactly the reorder level → flag Y; a failed flow test keeps the ticket IN_PROGRESS; running the escalation twice the same night creates no duplicates.
3. **Invalid inputs** (INVALID): unknown setting → ORA-20010; bad code → ORA-20001; same phone twice within 24 h → ORA-20002; 100 labour hours, quantity 0, unknown category → ORA-20003; assigning a CLOSED ticket or closing twice → ORA-20004; SQL-injection text as a code → simply "invalid" (N).
4. **Recording:** `tests/phase5_00_test_setup.sql` creates `TEST_RESULT` (id, object, case type, description, expected, actual, verdict, time). `prc_log_test` writes each case in an autonomous transaction; `tests/export_test_results.py` exports the table.
5. **Partial failure leaves data unchanged** (TXN cases T1.1–T1.2): a `record_repair` call whose parts list contains a part with too little stock raises `e_insufficient_stock` (ORA-20006). The test then re-reads the repair count, the stock of the other part and the ticket status and shows all three are exactly as before: the savepoint rolled back the whole step.
