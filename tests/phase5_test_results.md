# Phase V test results

**Student:** Kevin Bizimana · **ID:** 29005 · **Group:** tue · **PDB:** `tue_29005_kevin_waterpoint_db`

Exported from the `TEST_RESULT` table by `tests/export_test_results.py`. Run at 2026-12-11 16:58:06 to 2026-12-11 16:58:07.

**Result: 56 / 56 PASS.** Cases per object cover NORMAL input, EDGE values, INVALID input (the expected Oracle error is the expected result) and TXN (transaction behaviour: savepoint, rollback, commit).

A test PASSES when the actual result starts with the expected text. Each result is written by `prc_log_test`, an autonomous transaction, so it survives the ROLLBACK at the end of a test script.

| # | Object | Type | What is tested | Expected | Actual | Verdict |
|---|---|---|---|---|---|---|
| F1.1 | fn_get_param | NORMAL | SLA for no-water faults | 7 | 7 | ✅ PASS |
| F1.2 | fn_get_param | EDGE | lower case name with spaces is accepted | 14 | 14 | ✅ PASS |
| F1.3 | fn_get_param | INVALID | unknown setting raises a clear error | ORA-20010 | ORA-20010: Setting "NO_SUCH_SETTING" is missing from SYSTEM_PARAMETER. Ask the administrator to add it. | ✅ PASS |
| F2.1 | fn_priority_score | NORMAL | 400 people, no water, new ticket: 400/100 x 1 | 4 | 4 | ✅ PASS |
| F2.2 | fn_priority_score | EDGE | 7 days open and 2 reports: 4 x 2 x 1.1 | 8.8 | 8.8 | ✅ PASS |
| F2.3 | fn_priority_score | EDGE | unknown population uses DEFAULT_POPULATION: 150/100 x 1 | 1.5 | 1.5 | ✅ PASS |
| F2.4 | fn_priority_score | INVALID | negative days open rejected | ORA-20003 | ORA-20003: Priority needs days open >= 0 and at least one report. | ✅ PASS |
| F2.5 | fn_priority_score | INVALID | unknown water point rejected | ORA-20001 | ORA-20001: Water point id -1 does not exist. | ✅ PASS |
| F3.1 | fn_downtime_days | NORMAL | closed ticket = closed - opened | 36.6 | 36.6 | ✅ PASS |
| F3.2 | fn_downtime_days | EDGE | rejected (false) report has 0 downtime | 0 | 0 | ✅ PASS |
| F3.3 | fn_downtime_days | EDGE | open ticket counts up to the as-of date | 62.6 | 62.6 | ✅ PASS |
| F3.4 | fn_downtime_days | INVALID | unknown ticket rejected | ORA-20004 | ORA-20004: Ticket id -7 does not exist. | ✅ PASS |
| F4.1 | fn_functionality_rate | NORMAL | national rate equals independent count | 77.1 | 77.1 | ✅ PASS |
| F4.2 | fn_functionality_rate | NORMAL | Rulindo rate equals the summary view | 79.4 | 79.4 | ✅ PASS |
| F4.3 | fn_functionality_rate | EDGE | smallest district (2-3 points) still correct | 100 | 100 | ✅ PASS |
| F4.4 | fn_functionality_rate | INVALID | unknown district rejected | ORA-20003 | ORA-20003: District id -5 does not exist. | ✅ PASS |
| F5.1 | fn_sla_due_date | NORMAL | NO_WATER -> +7 days | 2026-12-08 | 2026-12-08 | ✅ PASS |
| F5.2 | fn_sla_due_date | EDGE | LEAK (still gives water) -> +14 days, crosses month end | 2026-12-15 | 2026-12-15 | ✅ PASS |
| F5.3 | fn_sla_due_date | EDGE | year boundary: opened 28 Dec, PIPE_BURST -> 4 Jan | 2027-01-04 | 2027-01-04 | ✅ PASS |
| F5.4 | fn_sla_due_date | INVALID | unknown category rejected | ORA-20003 | ORA-20003: Unknown fault category "FLOOD". | ✅ PASS |
| F5.5 | fn_sla_due_date | INVALID | missing opening date rejected | ORA-20003 | ORA-20003: Opening date is required to compute the SLA deadline. | ✅ PASS |
| F6.1 | fn_is_valid_wp_code | NORMAL | existing code 6G9F8J49+3CF | Y | Y | ✅ PASS |
| F6.2 | fn_is_valid_wp_code | EDGE | same code typed in lower case with spaces | Y | Y | ✅ PASS |
| F6.3 | fn_is_valid_wp_code | INVALID | well-formed but unknown code | N | N | ✅ PASS |
| F6.4 | fn_is_valid_wp_code | INVALID | SQL injection text is just "invalid" | N | N | ✅ PASS |
| F6.5 | fn_is_valid_wp_code | INVALID | NULL code | N | N | ✅ PASS |
| K1.1 | register_fault | NORMAL | first report creates a ticket | NEW_TICKET | NEW_TICKET WP-2026-010001 | ✅ PASS |
| K1.2 | register_fault | NORMAL | point status follows the fault | NON_FUNCTIONAL | NON_FUNCTIONAL | ✅ PASS |
| K1.3 | register_fault | EDGE | second person, lower-case input: linked to same ticket | LINKED WP-2026-010001 | LINKED WP-2026-010001 | ✅ PASS |
| K1.4 | register_fault | EDGE | report_count increased to 2 | 2 | 2 | ✅ PASS |
| K1.5 | register_fault | INVALID | same reporter again within 24 h (e_duplicate_report) | ORA-20002 | ORA-20002: You already reported this water point in the last 24 hours. Your earlier report is being handled. | ✅ PASS |
| K1.6 | register_fault | INVALID | unknown water point code (e_invalid_code) | ORA-20001 | ORA-20001: Water point code "6GCF2222+222" was not found. Check the code painted on the tap stand. | ✅ PASS |
| K1.7 | register_fault | INVALID | unsupported channel | ORA-20003: Channel | ORA-20003: Channel must be USSD, SMS, APP or FIELD. | ✅ PASS |
| K2.1 | assign_technician | NORMAL | ticket assigned to least-busy technician TEC-KICRO-03 (3 jobs) | ASSIGNED | ASSIGNED | ✅ PASS |
| K2.2 | assign_technician | INVALID | cannot assign a CLOSED ticket (e_ticket_state) | ORA-20004 | ORA-20004: Ticket WP-2026-000348 is CLOSED; only OPEN or ASSIGNED tickets can be (re)assigned. | ✅ PASS |
| K2.3 | assign_technician | INVALID | unknown ticket | ORA-20004 | ORA-20004: Ticket id -1 does not exist. | ✅ PASS |
| K3.1 | record_repair | EDGE | failed flow test keeps ticket IN_PROGRESS (labour 1.5 h x 3000 = 4500) | IN_PROGRESS/4500 | IN_PROGRESS/4500 | ✅ PASS |
| K3.2 | record_repair | NORMAL | PASS -> RESOLVED; cost 2x3000 + 6500 + 3x3500 = 23000 (duplicate part merged) | RESOLVED/23000 | RESOLVED/23000 | ✅ PASS |
| K3.3 | record_repair | INVALID | 100 labour hours rejected | ORA-20003 | ORA-20003: Labour hours must be between 0 and 72. | ✅ PASS |
| K4.1 | close_ticket | EDGE | community says "still no water" -> back to ASSIGNED | ASSIGNED | ASSIGNED | ✅ PASS |
| K4.2 | close_ticket | NORMAL | confirmed -> CLOSED with downtime >= 0 | CLOSED | CLOSED downtime=0 | ✅ PASS |
| K4.3 | close_ticket | INVALID | closing twice is refused | ORA-20004 | ORA-20004: Ticket WP-2026-010001 is CLOSED; only a RESOLVED ticket (flow test passed) can be confirmed. | ✅ PASS |
| K4.4 | close_ticket | INVALID | confirmation must be Y or N | ORA-20003 | ORA-20003: Confirmation must be Y (water flows) or N (still broken). | ✅ PASS |
| K5.1 | pkg_waterpoint_maint | EDGE | hash_phone is private: not listed in the package spec | 0 | 0 | ✅ PASS |
| P1.1 | prc_register_technician | NORMAL | new Rulindo technician gets next code | TEC-RULDO-09 | TEC-RULDO-09 | ✅ PASS |
| P1.2 | prc_register_technician | EDGE | lower-case district, +250 phone with spaces | TEC-RULDO-10 | TEC-RULDO-10 | ✅ PASS |
| P1.3 | prc_register_technician | INVALID | bad phone number | ORA-20003: Phone | ORA-20003: Phone must be a Rwandan mobile number like 0788123456. | ✅ PASS |
| P1.4 | prc_register_technician | INVALID | unknown district | ORA-20003: District | ORA-20003: District "Atlantis" does not exist. | ✅ PASS |
| P2.1 | prc_restock_part | NORMAL | IN OUT stock goes from seen value to seen + 5 | 7/N | 7/N | ✅ PASS |
| P2.2 | prc_restock_part | EDGE | lower-case code, stock reaches exactly the reorder level -> flag Y | Y | Y | ✅ PASS |
| P2.3 | prc_restock_part | INVALID | stale IN value refused (optimistic lock) | ORA-20008 | ORA-20008: Stock of HP-IM-CYL changed to 7 while you were editing. Refresh and try again. | ✅ PASS |
| P2.4 | prc_restock_part | INVALID | quantity 0 refused | ORA-20003 | ORA-20003: Quantity received must be a positive number. | ✅ PASS |
| P3.1 | prc_escalate_overdue_tickets | NORMAL | nightly run: 0 escalations created; IN OUT total = 100 + open tickets | 131 | 131 | ✅ PASS |
| P3.2 | prc_escalate_overdue_tickets | EDGE | second run the same night creates no duplicates | 0 | 0 | ✅ PASS |
| T1.1 | record_repair | TXN | short stock raises e_insufficient_stock | ORA-20006 | ORA-20006: Only 7 x HP-IM-CYL in stock (500 needed). Nothing was saved. | ✅ PASS |
| T1.2 | record_repair | TXN | repairs/coupling stock/status unchanged after rollback to savepoint | 0/80/ASSIGNED | 0/80/ASSIGNED | ✅ PASS |

## Summary by object

| Object | Cases | Pass |
|---|---:|---:|
| `fn_get_param` | 3 | 3 |
| `fn_priority_score` | 5 | 5 |
| `fn_downtime_days` | 4 | 4 |
| `fn_functionality_rate` | 4 | 4 |
| `fn_sla_due_date` | 5 | 5 |
| `fn_is_valid_wp_code` | 5 | 5 |
| `register_fault` | 7 | 7 |
| `assign_technician` | 3 | 3 |
| `record_repair` | 5 | 5 |
| `close_ticket` | 4 | 4 |
| `pkg_waterpoint_maint` | 1 | 1 |
| `prc_register_technician` | 4 | 4 |
| `prc_restock_part` | 4 | 4 |
| `prc_escalate_overdue_tickets` | 2 | 2 |
