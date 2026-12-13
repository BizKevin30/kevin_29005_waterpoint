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
- **Published diagram link:** [open the BPMN diagram in the draw.io viewer](https://viewer.diagrams.net/?tags=%7B%7D&lightbox=1&highlight=0000ff&edit=_blank&layers=1&nav=1&title=Water%20Point%20Fault%20Reporting%20and%20Repair%20Process#R7V1bc6O4Ev41qZp52BQSBswjsXGSOrm4bGd25imlgGKzwcgFOJf99UcXwBiU28YBY9jazWKBuHR%2F3epudUtH6mD5fO%2F5%2BAgqCxLFR%2BrwCEK0Wh27HpqHaBkdBzimTfR8%2FLLC4ryLHz0Hs1bVPlIHyaX0Es8VF6wWKMJAdAvQMuk2Zq205Zz%2B9xf9b4TWfsxuTOifCV4hL8zuuXw%2BDdFqcUlc7NOz7rO4BdAVRdzWfREtZtowD9Ong03D1Ps3eThIL1t7Lo62LowJ8WNvtd3okCDATrzVhsKQPG1fdk%2F87aeu0ByXGqYO8sutf3tuvBCtsK8qmxNn2Jsv0kcDIzmzROnVSUO0QC55yjVxyoWExCkNB9j3c2wR%2FUavnM3eLMRB%2FJEOsRf7WHR6RP46%2BcAjqFOuqid39GDODv5GMaaMVcbEC%2BIc2ynHSRh7wZxRNnBzGFDGIXFwFNGjHychRg%2F0M4MNUKKYhJhdP8UhA%2BLP9JH0VbOnZq8RFlvuCX%2BNKH5JeKIfQfUZGsmpvyKOGQuA1XP%2BHMeET8JCF3qgGbqiW9uN4pGTJ%2FphiPYckOVyHXjxCz0u0WMdOLFHAuSL84IWl4iexQEKmKApsxA5D4JU05coxkzY2L%2FGQBycjC%2Bv6P%2FgMfsRPXlLHwWs3zKRn%2Fy1OTHMyCZoktIJbpEHxviZtS%2FipU8bAD2krzoP6LFDkUK%2FRT15xJSTFORWcmLpuS7rzimaCCF9eHpzdjl%2BfhV2IK8GMFniOGSESTqk8E8UgCZ%2BPeWEyTCTSxY5QdKSNpQI8Dy78Qbi9CBBuRzxK6opSoDPmDxZh8iXMHiblT%2F%2BtqaWYMWI%2Fh16URx6Tpw1ZFD5WWJExljKDBJ6%2F1LaIsYSRtgoRmFKaVXZZhdnQnIb%2Ftvz%2FUGGZXU4tFXbYvdI7j%2FKnQ8If57DnuUFjNnD7%2BGjrnyQkaa5A05egBIf8zIqdBPnIudKUZcUWTygXx2jBxz%2BZ571ep%2Fi2Yj%2F8wrP6HnbGvVGJ9%2FDOO0DjNMljMtGsi8xDpYFMDeQjH0U35NwWWbZj5vplF49ml5O6V9rteK8ZWr9mipXbgENT37uC%2F9G6kgZWZXwD6ofZWDG6i8xUC0xMKcDqXI8Yyy5v6cD%2B%2F5Ikz0ybLsSbvTMD3MD7oIbvRI3Rh72mQUyw84i8BwPBRJhGofeI9WBjFUrHCJqke2P6IxGut2vhFkGqFb3aSVmpcZEwfYo8iuxlCNujQTUxdgb0Rqd2CN7VAm3%2Bv1KuTUtmxip2bBKzIY75twwpiQOjrAAA%2BbmPIlLi0xaIO6EL5%2FnzD0%2Bvlstg2P8yOmRZwpZx77HeDmkrKPWaegyDrws7wi7Yo4pmRlzT6jsevTDONHp21MnGI83TUVe2v2RZpsynm%2BsfMB%2BPy28GE9XyGEtT%2FRNcy7CBbrD%2FphEHvN56Ok7EsdkKfEhYrLaDQwA7G3hAFAfrYgDVS%2BjIG37Cghm4BVzhcUOuCOsWoz%2FHpdeYaIweY4w9wK5saIQhpk1d9rI%2FT1nLH0rbsE8efQLMrRkwHKo31cCT0jWgYvdhGcyHhXFOsfSV8U6DskDzp1RFVWnB9RJDJ30Br0deQxQO94WaQCU47JQAzVrzfPTyFq%2FxNGy%2FfKL%2BsOuGA3ljFDQnKq2SBg4M3tyO74%2Bv5odHoPUfpFBUNeqZ9DtpCx0bxD7PW%2BZ%2FpYRtkBwoOnaQCkRPPGf89za0ejWM9UisTVDRmxNMsBpX6fzqcyF5mh%2FZPJwpI4%2BNnzNqcg8oRe4zYX500zEm%2FGz468j7xFvDWsJWd8Z0sIFWd6tozeGNMrKoW00bkjTyoJmyARNk8qZthM5Oy174tQX4HFaz3lgswYK8qmB47L3xs%2FUx4tajAnB%2BiIgMqTsABNGr35MzMoeyoUXPNCWMLV6eBCfw0FEbBKw8AA7cl0RlQFiBubeC5eIE%2FDghsq%2Bvg9DpXY7KCvxbx8qoW0MVVjhUGluBsZahkpK55sSnW%2B%2Bnc62rgGlSpPENOo1SWZ6Gc10BOKW%2Bci6uZjdTuzx9WS2mWWzqB1%2BOzsf%2FM%2BepXN8y9Wad1iFHgnFdEDkkBC3QQflDPjKdJDeEh1Ukg3VqFI2xkAyVb8DW4xSAPk%2B9r%2FXFNtFGEgpw92s3EAySlyY5kM9yHkIyJOP3TleYh5BSCI8mU0d4ntMP9k5QH0EFLgPRpHRjvgBAGq9o7VtvRIb5RG0BfHdqAD8HcTDmbDlFBN91tILqIaDn46Gj0b2CZ8UbJabCBQD1hcO70tY%2FujhpxyjB5Iw6sJjSV%2Bb7KgVirIIenSAihCU4jsaqF4R9luiCGEpkqoplUZSy1MKpzhYi3meZJaoC5x9n0YsT1tosHLD0JRoxn8wT4rZxFMjDghfTAUyBemuVz6lC3dY0xDbwWlDtRTZ1GvQhmY7YjigpxW1oV6pNrTL2nCWCoDjk4infv%2FwAj7L9PPwTcIKEiQ0bdsk1FVYYYaEUuK3FUXsE6nmy%2BWgKXcvPFMiyxUUpuATCR98gtwD1Huasg9WIFBaYgZqplGrGcgo3Y4hRgdqzZSWpWU5mBnGUPmH3KXahgXl%2BLRAHKJHXknDpy%2BpbsaZAmLlbwGJDjEep5cipoZefcIVAC1RQEZpisDQYJV%2BaDkZfMpeX3wFC7QoAcacxl1uz%2FdZY%2BVpOcNQqnZHy7FZa7UKyeNG73lRtGa%2FogJE7kOy3DbUopg4DweoHvtwH%2FxSqyVGg6nW65fOgCqbr2AVy9xE8AlLZ5rYY%2Bt8cmsNZue%2Fzmd%2FchFrIR1r7r8enCiY%2Fb2wFNR25BJAxTBqtRQYpVuhdaBi1myTlTMqRz7h82WYz4GtUBS1wiLzC5ZYKAidLUbg4%2Ft4R0wvT7%2FVYIEBiTXOg6DFydEoRvGajS2jmys67FxfWRdiRFqi8CE%2FfTCxp9cXv%2BzhAVYGgd4%2BZI6AXku0ItRqTvQEZbUoEqjCTQYJipIlU3jMJkknF5ckSw0dmBCoyl4IgdaOcA3sgZqFQGLrZiBPBwmPu%2BTUYhCi8IOC32cfwSoseB%2FlDysLZ0k3MGu6Ij9bIR41lI%2Bevsq0VofVvj%2FLA5Zn0wCs3Kj7Xea%2Bz%2BcOtuqgQuyQ0E3WBYgpI9ghejnATDfY24s6qN8tsdu0mgt0bCDxaUKxmiRFfbqy3yDvtaQ5H12ex5fZrxdSf2G%2FwjwPiVGISbFgmMdKAxJ79y9itQvpMlDNV3s63IfSq0lL1J6h1lt7NS2Xyl%2BxJ3BLnNrdqsVWsU0SD34MTy6nt9PBmT28ubAnP79pESBmVoT7sQRQBSm%2BUN3WfD2lygy3clnq1OEpbVv6L9paKCaNUiguRm6y5s%2BP6YX1sxUJvnVoQ6C3JM%2BknOFbrTo8lcjDhZWsh%2BYsuvySb8727e1BHSwwXi%2FVt6cD68JiMxl8DRksVkvj9Q7JeoctyLSrRQMa7Zg%2Fl2TaVasBZ2fl9KrQWYj80401kJU7LPn6E0q84FYD4NsBULIshMlAWpH7Xkdc6Ox2WF6t%2BNvlYaBTx7xfb0J2xXGhtxwk4RaxhVl8HOMuELQL%2FQdqDASBN4rAcUS%2FN1nyS%2BF%2FcnmkLooWd4T5sW3IJTXVGhLo2lLyXU4mNWG1CXSyel%2Fk%2ByQp5t2qfOOmL1rHbGHuCOeDA%2FeUEVEr8klrEQeztVmO1YrDtJxafcnsWzYiBO7hR0ArGPILI77Zq3DVF6jIFrhg%2B0ZgocMkG2Dlpr6ztUMLFcCHv755HUoPtqTeV63bBIDlyfCxz8f7VciVmQgHLLe2DxPCcbd25%2FgAJUDdh2Hf1l7jCxIlcF0ywi6WMDfrG5Cw8v5amGwJxpSadPRZkDkboexN68mrGpDy1mJbhTI6%2Bqz0kTexjW%2BSC14XKXEm3RkUHDO5ws9e%2FDu9NT3%2Bw554rCW%2Fhs%2FJC%2FAfL%2BmPgJLkd%2F5Hrhf7uenGf6X98hhSy8pbOemN%2BpZEH%2FPijBPkPMw5VWR6RFCYkfVtxFAukHXo4O1ddGIUMo2X21TlVWT9pRwnpRMhZrGEx%2B0Hfgk4oInA2YDlTw5GBw6cmQw46nvA0T8JHH4vyjP0kruAF%2BZEuUel20Smdp5ZmHtQlAIIxR03kMze9WMohZ16awpK1TJKT%2BtTb2U3nFcHdNjZR%2BycSjSc2JSlFuyUyxWviKg4oXf62bhhUvkYiMABguh9%2B6qSYVIHhXKNnrbbYVLrtF2DgAolQNVq03a6VNt1rkBjoKPvhY4zjML2z3DHroDRuQJNcQU0CUqN2hRcvwNOU4Cjl4Ezrs%2BHNJsfIvug7Z%2FDyp%2B8K9AU4IzBXmkcoHTB1SYjp78XFhVQCtFVTduxSQVAp%2BGaMjQaZZyKbafq0XBdYL4xyOlLgqtqfcjpIvNNCjiosqCqUh96em2KVm2PWcpBgMesDztaN2Y1ZcwyJdZOjWOW3iGnMckyimzE2o95QKBrb3p073cwzB3PHIIurN4caMvSJHr1acV%2BQy35VgYQ0i1xtvRijQEEs5mGfDu9QBl2QH32GGxR1nvDfcB0%2B6VPQqea7GWlYF3puw6wQ9BZV42xrmQJzPWlZUHYWVcNGiFlKS%2BgPtscqjLzSrX4w9hGwy2JmR4IkPYjfMGmpLfGy77%2BTvjCUN%2FssIMBttcNsI0ZYKVeRI0jrNZlPzQGOzK1OKgPOt2EQGOgM5CY9TUixzgIs74tM9gS8Iidb%2BoBT5fK3hi181syg11fKjvswu0N1zqT%2FXAB3yllfb%2FDzuvCVOWV7Xj4etPphjzd7MBeasnJ3mbfQ8N8E7jvd4DvJXcA44sdNOVt4QNQe7PDDoSvm%2BBozPpTstphoNe3QktXQtCc8IukMPO0Ruh0NQRNMmd1meKprzpTPYgagrZMrMrAc1YfdroagsYMWmeSCEx9i4qp3ZRBc8wdQzZi7UlVeB98zi8tdTD1XTuBXQ1Bc6Ddl0G7vqI8VbaFEooitkZ3l6K0pxgy%2F1NRcD05vUBR39GPPfOrPXTlnQ6a8WaHHahgs1PBTYnDyaqiYX0l9b1uC4HGaF4oK26F9U0r97rwf3OwI6ketWvLvvTxPNsPbQs9us92mrmjB3N2cCGuY5nr4gy9cXaSbyTssf1sHC90fLarEL8NhR%2Fi22yJjWvYxs9sB2IKoPQCsWNaduFA3IlfULgVf8v8jVK0QuWOPG9uiKIHcd710JLwTr%2Bzsy52vIhvBbp9xRE8ya6h%2FEO%2BjxmRopXvxcf04ARRLkcibz8lAEMM30U2RQa1q9RnaHB6pDtQbzWmxCqQdiAnadYmHpRR2kk2NR98%2BF2SjbA%2B8i6Tz70LW4ndw4%2BfeptkL8KPvM3N595mvXI%2FSZlkX%2BSPvMvwc%2B%2FiYrG18AiJXbiPsxuGrz7iEnEZoh%2BBOOBjL%2FYS1Ell7m9rZk9ux9fnVzPx0SPr5mJ2O7HH15Ok5dKiJ29n54P%2F2UnLzB6cXZ0Pzq0r8ZtebZ1Pbq3B7PzX%2BeyPaJyOrYl9S%2F8knezpwLqwZufXSSfrZng%2Bu724Pi2NMjF%2BLuxQhZJ9nnx8H0u2f1p6rusXN2SDr2wu9cY4Qy%2F0gvkFf8gOt7EseCRGeeewTb7B9sZhn9bN9GdISJx3PtjWX5eEYilrpDprHqJl7qJ7j5HP%2Fj8%3D) (the diagram is stored in the link itself, so it opens without an account; source file: [`business_process_diagram.drawio`](docs/business_process/business_process_diagram.drawio))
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
docs/presentation/   tue_29005_Kevin_WaterPoint_presentation.pptx + .pdf copy (+ Phase 0 deck)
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
