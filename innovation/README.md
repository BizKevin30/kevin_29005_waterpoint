# Phase VII Innovation: offline-first, multi-channel fault reporting

**Student:** Kevin Bizimana · **ID:** 29005 · **Group:** tue · **PDB:** `tue_29005_kevin_waterpoint_db`

Innovation types chosen: **User interface** (a web app + USSD + SMS) and **Smart automation** (a nightly
Oracle scheduler job). Both sit on the Phase V PL/SQL package and the Phase VI security, so no
business rule lives in the app.

## The problem it solves

In rural Rwanda a broken tap is usually found by a villager, not by an officer, and that villager
often has a basic phone and a weak signal. With a paper-based or office-only system the report is
lost or arrives days late. That delay is exactly the downtime this project measures (median 30 days in
the calibration data). So the innovation lets anyone report from the channel they actually have:

| Channel | Who uses it | Route | What happens |
|---|---|---|---|
| USSD `*384*29005#` | anyone with a basic phone, no data | `POST /ussd` | menu: code → fault → ticket number by reply |
| SMS `WP <code> <fault>` | basic phone | `POST /sms` | one message, reply with ticket number |
| Web / app form | community health worker, technician with a smartphone | `/report` | works **offline**: the report is queued on the device and synced when the signal returns |
| Officer screen | district officer | `/officer` | assign technician → record repair (with parts) → community confirmation |
| Dashboard | district / WASAC managers | `/` | live functionality %, open tickets, SLA breaches, monthly trend |

Every channel calls the **same** procedure: `pkg_waterpoint_maint.register_fault`. Code validation,
the 24-hour duplicate check, linking a second report to the open ticket, priority score, SLA
deadline and phone hashing all happen in Oracle. The app only passes the inputs on and shows the
answer.

## How it uses the database

* **Connects as `wp_app`**, the least-privilege account from Phase VI. It holds `EXECUTE` on the package
  and `SELECT` on the views, and **no INSERT, UPDATE or DELETE on any table**. So the weekday/holiday
  triggers and the audit log apply to the app too: on a weekday the app shows `ORA-20100 ACTION DENIED`,
  and the attempt is written to `audit_log` with `db_user = WP_APP`
  (`screenshots/02_report_denied_weekday.png`).
* **Business errors are shown, not hidden.** The app displays the text our PL/SQL raised
  (ORA-20001 to 20199): invalid code, duplicate report, ticket in the wrong state, no technician free,
  not enough stock. Any other Oracle error gets a generic message.
* **Search** calls `prc_search_water_points`, which uses bind variables and a sort whitelist. Typing
  `' OR '1'='1` returns 0 rows, and an injected sort column is refused
  (`screenshots/05_search_injection_refused.png`, `05b_search_bad_sort_refused.png`).
* **Offline queue** (`static/offline.js`): if the device is offline the report is stored in
  `localStorage`. When the connection returns, the queue is sent to `/api/report`. If Oracle denies it
  because of the day rule (ORA-20100), it **stays queued** and is retried later, so a report made on
  a Wednesday is not lost. It is sent on the next allowed day.
* **Nightly automation** (`scheduler_job.sql`): the `DBMS_SCHEDULER` job `WP_NIGHTLY_ESCALATION` runs every
  day at 02:00 Africa/Kigali. It calls `prc_escalate_overdue_tickets`, which escalates tickets past
  their SLA (levels 1 to 3) and re-scores open tickets. Background jobs count as a system process for
  the restriction rule, so they are allowed every day but still audited (`reason = System job (DBMS_SCHEDULER)`).
  The first run escalated 31 tickets and finished with `SUCCEEDED`
  (`../screenshots/output_scheduler_job.txt`).

## Run it

```powershell
# 1. Database objects already exist (run_phase.ps1 phases 3-6), then once:
sqlplus kevin_admin/<pwd>@localhost:1521/tue_29005_kevin_waterpoint_db @innovation/scheduler_job.sql

# 2. Python 3.12
cd innovation
python -m pip install -r requirements.txt
$env:WP_DB_PASSWORD = "<wp_app password>"      # never stored in the repository
python app.py                                   # http://127.0.0.1:5000
```

`python-oracledb` runs in **thin mode**, so no Oracle Client install is needed. The DSN and user can be
changed with `WP_DB_DSN` and `WP_DB_USER` (see `.env.example`).

**Demo tip.** Monday to Friday, and on public holidays, every report is correctly **denied** by the
trigger. That is the Phase VI rule working through the app. To show a ticket being created
live, present on a non-holiday Saturday or Sunday. Alternatively, show the same flow in SQL*Plus as
`kevin_admin` with the audited test clock (`EXEC pkg_restriction.set_test_date(DATE '2026-12-12')`,
see `tests/phase6_01_rule_tests.sql`). The app account cannot set the test clock, and that is intended.

Connecting to the real Africa's Talking gateway only needs the two callback URLs (`/ussd`, `/sms`) to
be reachable from the internet. The request and response format is already the gateway's
(`CON` / `END` replies). Locally, `/simulator` posts the same fields.

## Evidence (all taken from the running app on the real PDB)

| File | Shows |
|---|---|
| `screenshots/01_dashboard.png` | KPIs from `fn_functionality_rate` and the views; district bars; monthly trend; top-priority open tickets |
| `screenshots/02_report_denied_weekday.png` | the app's report refused by the Oracle trigger on a Friday (ORA-20100) |
| `screenshots/03_officer.png` | officer workflow on live tickets |
| `screenshots/04_search_safe.png` | filtered search through the injection-safe procedure |
| `screenshots/05_search_injection_refused.png`, `05b_...` | injection input returns nothing; injected sort refused |
| `screenshots/06_ussd_sms_simulator.png` | USSD / SMS simulator |
| `screenshots/07_ussd_sms_transcript.txt` | a real USSD and SMS session (menus, invalid code, ticket status, weekday denial) |
| `../screenshots/output_scheduler_job.txt` | job created, run in the background, SUCCEEDED, audited |

## Files

```
innovation/
  app.py              Flask routes (dashboard, report, api, ussd, sms, search, officer)
  db.py               connection pool (thin mode, wp_app, env-var password), error mapping
  scheduler_job.sql   DBMS_SCHEDULER nightly escalation job
  static/offline.js   offline queue + sync
  static/style.css
  templates/*.html
  requirements.txt  .env.example
```
