# Rwanda Community Water Point Functionality and Maintenance Tracking System

| | |
|---|---|
| **Student** | Kevin Bizimana |
| **Student ID** | 29005 |
| **Group** | tue |
| **PDB** | `tue_29005_kevin_waterpoint_db` (admin user `kevin_admin`) |
| **Course** | INSY 8311 Database Development with PL/SQL · Instructor: Eric Maniraguha · AUCA, 2026–2027 Semester I |
| **Area** | Environment and Climate (water supply) |

---

## 1. Problem and objectives

**Problem.** Rural water points in Rwanda often break down and stay broken for weeks. JICA (2025) found that just under 60% of rural piped water facilities are operational and that fault reporting between private operators and WASAC is weak. In the rwpfunctionality survey, 30 of 116 Rwandan water points (Rulindo and Gicumbi) were not functional and 12 only partly functional; the median point had been broken for **30 days**. Faults are reported informally, downtime is not measured, and nobody can see which breakdowns leave the most people without water.

**Main objective.** Build an Oracle database with PL/SQL that tracks the functionality of community water points and manages every breakdown from the community's report to the confirmed repair.

**Specific objectives**
1. Store water points, inspections, fault reports, tickets, repairs and spare parts in a normalised (3NF) schema loaded from real open data.
2. Let communities report faults by USSD, SMS or an offline-first app, with PL/SQL validating codes and blocking duplicates.
3. Prioritise and assign repairs automatically (people served × days down × reports; technician workload).
4. Escalate tickets that miss their deadline, restrict changes to permitted days, and audit every attempt.
5. Report functionality rate and downtime by district for planning.

## 2. Data source

| | |
|---|---|
| **Primary dataset** | Water Point Data Exchange (WPdx+), Rwanda extract: https://data.waterpointdata.org (via HDX) |
| **Licence** | CC BY 4.0 |
| **Size** | **6,114 records × 54 columns**, file `data/raw/wpdx_enhanced.csv` (unchanged) |
| **Calibration dataset** | rwpfunctionality (Götschmann et al., 2024), https://doi.org/10.5281/zenodo.10878634, CC BY 4.0, 1,793 × 52 (116 Rwandan) |
| **Dataset card** | [`data/dataset_card.md`](data/dataset_card.md): quality issues counted, cleaning, what is simulated |

**Change from Phase 0.** The proposal named rwpfunctionality as primary, but its Rwandan part has only 116 rows (Phase II requires ≥ 500). WPdx Rwanda became the primary source; rwpfunctionality is used only to calibrate the simulated maintenance history (median 30 days broken). Operational records (tickets, reports, repairs, parts) do not exist in any open dataset, so they are **simulated in PL/SQL** with a fixed seed (`DBMS_RANDOM.SEED(29005)`) and every such row carries `data_origin = 'SIMULATED'`.

## 3. Business process (Phase I)

Water point fault reporting and repair, in five swimlanes (community reporter, reporting platform, District WASH Officer, Field Technician, WASAC Rural Water Services Manager), with C/R/U/D marks on every data-touching step.

- **Modeling tool:** diagrams.net (draw.io)
- **Published diagram link:** [paste your draw.io published link here]
- Diagram: [`docs/business_process/business_process_diagram.pdf`](docs/business_process/business_process_diagram.pdf) · explanation: [`docs/business_process/business_process_explanation.pdf`](docs/business_process/business_process_explanation.pdf)

## 4. Database design (Phase II)

![ERD](docs/design/erd.png)

- Editable ERD: [`docs/design/erd.drawio`](docs/design/erd.drawio) (crow's foot, delete rule on every relationship)
- Data dictionary (generated from the live schema, with a reason for every column): [`docs/design/data_dictionary.md`](docs/design/data_dictionary.md)
- Normalisation UNF → 3NF with real rows and the trace of one record: [`docs/design/normalization.md`](docs/design/normalization.md)

16 business tables: lookups `province`, `district`, `sector`, `water_source_type`, `water_tech`, `organization`; core `water_point` (6,114), `technician`, `spare_part`; transactions `inspection` (7,090), `maint_ticket` (1,069), `fault_report` (1,943), `repair_activity` (1,060), `escalation`; junction `part_usage` (1,537); config `system_parameter`. Phase VI adds `holidays` and `audit_log`. 184 named constraints (pk_, uq_, fk_, ck_, nn_), all ENABLED VALIDATED.

## 5. How to run (in order)

Requirements: Oracle Database 23ai/26ai Free (or 19c+), SQL*Plus and SQL*Loader on the PATH, PowerShell, Python 3.12 for the innovation.  
Lab convention from the Phase III brief: the admin password is the first name (`kevin`). Never do this on a real system. Wherever you see `<your_password>`, type it at run time; it is not stored.

```powershell
git clone https://github.com/BizKevin30/kevin_29005_waterpoint.git
cd kevin_29005_waterpoint

# Phase III: database (as SYSDBA, in the CDB root)
sqlplus / as sysdba @database/setup/01_create_pdb.sql      # PDB, admin user, SAVE STATE, HTTPS port 5505
sqlplus / as sysdba @database/setup/02_create_user.sql     # DBA + direct grants for kevin_admin
sqlplus / as sysdba @database/setup/03_tablespaces.sql     # waterpoint_data / waterpoint_idx / waterpoint_temp
sqlplus / as sysdba @database/setup/04_archive_log.sql     # ARCHIVELOG (restarts the instance)
sqlplus kevin_admin/<your_password>@localhost:1521/tue_29005_kevin_waterpoint_db @database/setup/05_verify.sql

# Phases IV-VII: run_phase.ps1 runs each script with SQL*Plus and saves the output in screenshots/
powershell -ExecutionPolicy Bypass -File run_phase.ps1 -Password <your_password> -Phase 4   # tables, constraints, indexes, views, SQL*Loader, clean, load, tests
powershell -ExecutionPolicy Bypass -File run_phase.ps1 -Password <your_password> -Phase 5   # functions, procedures, package, 56 tests, analytics
powershell -ExecutionPolicy Bypass -File run_phase.ps1 -Password <your_password> -Phase 6 -LabPassword <demo_users_password>   # triggers, audit, roles, tests, trace
powershell -ExecutionPolicy Bypass -File run_phase.ps1 -Password <your_password> -Phase 7   # nightly scheduler job

# TKPROF on the two trace files named in trace/tracefile_T1.txt and trace/tracefile_T2.txt
tkprof <trace_dir>\<file>_T1_BULK.trc     trace/tkprof_T1_bulk.txt     sys=no sort=prsela,exeela,fchela
tkprof <trace_dir>\<file>_T2_ROWBYROW.trc trace/tkprof_T2_rowbyrow.txt sys=no sort=prsela,exeela,fchela

# Innovation
cd innovation; python -m pip install -r requirements.txt
$env:WP_DB_PASSWORD = "<demo_users_password>"; python app.py     # http://127.0.0.1:5000
```

Each runner line prints `(0 error lines)` per script when everything works. `database/ddl/00_drop_all.sql` resets the schema. Phase IV's order inside the runner: `01_create_tables` → `02_constraints` → `03_indexes` → `04_views` → `05_staging_load` → SQL*Loader (`wpdx_staging.ctl`) → `06_clean` → `07_load_tables` → `08_constraint_tests` → `09_cascade_tests` → `10_validation`.

## 6. PL/SQL, triggers and security

| Layer | Objects | What they do |
|---|---|---|
| Functions | `fn_get_param`, `fn_priority_score`, `fn_downtime_days`, `fn_functionality_rate`, `fn_sla_due_date`, `fn_is_valid_wp_code` | settings without hard-coding, repair priority, KPI calculations, deadline, USSD code validation |
| Procedures | `prc_register_technician` (IN/OUT), `prc_restock_part` (IN OUT, row lock), `prc_escalate_overdue_tickets` (BULK COLLECT + FORALL) | staff, stock, nightly escalation |
| Package | `pkg_waterpoint_maint`: `register_fault`, `assign_technician` (explicit cursor), `record_repair` (SAVEPOINT), `close_ticket` | the whole report → assign → repair → confirm process; 6 named exceptions ORA-20001…20006; phone numbers stored only as SHA-256 |
| Analytics | 5 window-function queries (RANK, DENSE_RANK, LAG, LEAD, SUM OVER, ROW_NUMBER, NTILE) | worst districts, seasonal trend, people restored, technician ranking, what to fix today |
| Triggers | 8 simple statement triggers + 1 compound trigger on `maint_ticket` | **no INSERT/UPDATE/DELETE on weekdays or public holidays of the upcoming month**; compound trigger also enforces the technician workload limit |
| Audit | `audit_log` written by an **autonomous transaction** | every attempt, ALLOWED or DENIED, with user, OS user, host, time, table, operation, reason, row count; denied attempts survive the rollback |
| Security | roles `wp_viewer_role`, `wp_officer_role`, `wp_app_role`, `wp_auditor_role` | least privilege: nobody has table DML grants, all changes go through the package; injection prevented with bind variables, a sort whitelist, `DBMS_ASSERT` and escaped LIKE |

Design answers: [`plsql/README.md`](plsql/README.md) · test results 56/56 PASS: [`tests/phase5_test_results.md`](tests/phase5_test_results.md) · Phase VI report: [`docs/phase6_report.pdf`](docs/phase6_report.pdf) · audit queries: [`queries/audit_log_queries.sql`](queries/audit_log_queries.sql) · TKPROF: [`trace/`](trace/).

## 7. Innovation

**Offline-first, multi-channel fault reporting (User interface + Smart automation)** in [`innovation/`](innovation/README.md).

- **Tool:** Python 3.12 · Flask 3.1 · python-oracledb 26.2 (thin mode) · Oracle `DBMS_SCHEDULER`.
- A web app, a USSD menu (`*384*29005#`) and an SMS keyword channel in the Africa's Talking callback format; all three call `pkg_waterpoint_maint.register_fault`. Reports made offline are queued on the phone and synced later.
- Live dashboard (functionality %, open and overdue tickets, monthly trend, priority list), officer screen (assign / repair / confirm) and an injection-safe search.
- Connects as **`wp_app`**, which has only EXECUTE on the package and SELECT on views. On a weekday the app's report is **denied by the Phase VI trigger** and logged with `db_user = WP_APP`: the app cannot bypass the rules.
- Nightly job `WP_NIGHTLY_ESCALATION` (02:00 Africa/Kigali) escalates overdue tickets and re-scores open ones.

The Phase 0 proposal mentioned testing with the Africa's Talking sandbox. The app uses that exact request/response format (`CON`/`END`), but it is demonstrated with the built-in local simulator (`/simulator`), because the gateway needs a public URL that is not available on the exam network.

## 8. Data pipeline

![Data pipeline](docs/pipeline/data_pipeline.png)

1. **Source**: WPdx Rwanda CSV (6,114 × 54, CC BY 4.0) in `data/raw/`.
2. **Quality check and design**: issues counted in the dataset card (968 "water available but non-functional", 78 impossible install years, 2,848 without population …); UNF → 3NF; ERD and data dictionary.
3. **Database**: PDB `tue_29005_kevin_waterpoint_db`, admin `kevin_admin`, tablespaces `waterpoint_data` / `waterpoint_idx` / `waterpoint_temp`, ARCHIVELOG.
4. **Cleaning and loading**: SQL*Loader into an all-text staging table, `06_clean.sql` (each step logged with its row count in `CLEANING_LOG`), `07_load_tables.sql` into the 3NF tables, then the simulated operations.
5. **Business logic**: functions, procedures, the package and the analytics.
6. **Rules, security and auditing**: restriction triggers, audit log, roles.
7. **Innovation**: Flask / USSD / SMS as `wp_app`, nightly scheduler.
8. **Results**: 77.1% of points functional; priority list per district; 631,607 people with water restored (simulated history); escalation and audit reports.

## 9. Challenges and how they were solved

| Challenge | Solution |
|---|---|
| The chosen dataset (rwpfunctionality) had only 116 Rwandan rows | switched to WPdx (6,114) and kept rwpfunctionality to calibrate the simulation |
| The CSV has a second header line (HXL tags) and commas inside quoted values | SQL*Loader `SKIP=2` and `FIELDS CSV WITH EMBEDDED`; staging table all text so no row is rejected |
| Contradictory raw values (968 points "water available" but "non-functional", impossible years, population 0) | flagged or set to NULL in Oracle, every step counted in `CLEANING_LOG`; raw file never edited |
| No open data exists for repairs and tickets | seeded, calibrated PL/SQL simulation, clearly tagged `SIMULATED` |
| Generated staff codes collided (ORA-00001) | code built from first 3 + last 2 letters of the district |
| PLS-00231: private package functions cannot be called inside SQL | assign the result to a local variable first |
| Testing a weekday/holiday rule on any day | admin-only, session-only, audited test clock (`pkg_restriction.set_test_date`) |
| Mutating-table risk when checking technician workload in a row trigger | compound trigger: collect ids per row, check once after the statement |
| A trace block used `:v_days` (SQL*Plus bind) inside PL/SQL, so the traced UPDATE silently did not run | used the PL/SQL variable directly and checked row counts before trusting the trace |
| Windows tools added a UTF-8 BOM that broke SQL*Plus (SP2-0734) | files written without BOM; the runner counts ORA/PLS/SP2 lines in every output |

## 10. Future work

- Connect to the real Africa's Talking gateway (public HTTPS endpoint) and pilot with one sector, so villagers can report from any phone.
- Replace the simulated history with real ticket data from WASAC and district WASH officers, then re-check the priority weights.
- Predict breakdowns from age, technology and repair history (Oracle Machine Learning) to plan preventive maintenance.
- Send SMS alerts to the district officer on escalation, and to the reporter when the repair is confirmed.
- Load the official holiday list automatically each year; extend auditing with Oracle Unified Auditing for DDL.
- Add a map view of broken points (latitude/longitude are already stored and validated).

## 11. Repository structure

```
README.md  run_phase.ps1
data/                raw/ (unchanged CSVs + licence) · processed/ · dataset_card.md · README.md
docs/research/       research_log.md
docs/proposal/       Phase 0 proposal
docs/business_process/  BPMN (.drawio, .pdf, .png) + explanation
docs/design/         normalization.md · erd.drawio/.png · data_dictionary.md (+ generators)
docs/pipeline/       data_pipeline.drawio/.png
docs/presentation/   tue_29005_Kevin_WaterPoint_presentation.pptx (+ Phase 0 deck)
docs/phase6_report.pdf
database/setup/      01_create_pdb.sql … 05_verify.sql
database/ddl/ dml/ tests/   Phase IV scripts
plsql/               functions/ procedures/ packages/ analytics/ triggers/ · README.md
queries/             audit_log_queries.sql · phase4_test_queries.sql · trace_one_record.sql
tests/               Phase V and VI test scripts · phase5_test_results.md
trace/               trace_transactions.sql · tkprof_T1_bulk.txt · tkprof_T2_rowbyrow.txt
innovation/          Flask app · scheduler_job.sql · README.md · screenshots/
screenshots/         script outputs and evidence (PDB name shown)
```

## 12. References

- Feighery, J., Smith, R., Grassick, C., & Feighery, A. (2015). mWater: A free and open-access platform for water data sharing and collaboration. *Open Water Journal, 3*(1), Article 7.
- Foster, T. (2013). Predictors of sustainability for community-managed handpumps in sub-Saharan Africa. *Environmental Science & Technology, 47*(21), 12037–12046. https://doi.org/10.1021/es402086n
- Götschmann, M., et al. (2024). *rwpfunctionality* (Version 0.0.1) [Data set]. Zenodo. https://doi.org/10.5281/zenodo.10878634
- Japan International Cooperation Agency. (2025). *Project for Rural Water Supply Services and Infrastructure Management Development in Rwanda: Brief note, end of Phase 2.*
- Klug, T., Shields, K., & Bartram, J. (2018). A categorization of water system breakdowns. *Science of the Total Environment, 619–620*, 1126–1132.
- Murray, A. L., et al. (2024). Rural water point functionality estimates and associations. *Water Resources Research, 60*(2), e2023WR034679. https://doi.org/10.1029/2023WR034679
- Oracle. (2025). *Oracle Database PL/SQL language reference* (23ai). Oracle Corporation.
- Pallets Projects. (2025). *Flask documentation* (Version 3.1). https://flask.palletsprojects.com
- Water Point Data Exchange. (2022). *WPdx+ Rwanda water point data* [Data set]. https://data.waterpointdata.org (CC BY 4.0)

Full research log: [`docs/research/research_log.md`](docs/research/research_log.md)
