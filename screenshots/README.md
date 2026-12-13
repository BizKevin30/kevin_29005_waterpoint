# Evidence index

**Student:** Kevin Bizimana · **ID:** 29005 · **Group:** tue · **PDB:** `tue_29005_kevin_waterpoint_db`

Every file below shows the PDB name. `output_*.txt` files are the captured SQL*Plus output of each script
(written by `run_phase.ps1`). `final_*.png` are SQL Developer screenshots. `phase4_*.png` and `phase6_*.png` are
rendered from live query output on the PDB (`docs/build_phase4_evidence.py`, `docs/build_phase6_report.py`); each
image names its source, the user and the time.

## By grading criterion

| Criterion | Evidence |
|---|---|
| **A. Problem, data and design** | README sections 1–4 · [`../data/dataset_card.md`](../data/dataset_card.md) · [`../docs/design/normalization.md`](../docs/design/normalization.md) · [`../docs/design/erd.png`](../docs/design/erd.png) · [`../docs/design/data_dictionary.md`](../docs/design/data_dictionary.md) |
| **B. Database build and data loading** | live-query images (`docs/build_phase4_evidence.py`): `phase4_01_pdb_tablespaces.png` (PDB, admin user, 3 tablespaces, ARCHIVELOG) · `phase4_02_tables_row_counts.png` · `phase4_03_constraints.png` (all table constraints ENABLED VALIDATED, delete rule of every FK) · `phase4_04_indexes_views.png` · `phase4_05_cleaning_log.png` (20 logged cleaning steps) · `phase4_06_sample_data.png` · `phase4_07_validation.png` (6,114 raw = clean = loaded, real vs simulated rows, 0 orphans) · script output: PDB, user, tablespaces, ARCHIVELOG: `phase3_0*_output.txt`, `phase3_verify_output.txt` · tables, constraints, indexes, views: `output_01_create_tables.txt` … `output_04_views.txt` · loading and cleaning: `phase4_sqlldr_log.txt` (0 rejected), `output_05_staging_load.txt`, `output_06_clean.txt`, `output_07_load_tables.txt` · tests: `output_08_constraint_tests.txt`, `output_09_cascade_tests.txt`, `output_10_validation.txt`, `output_phase4_test_queries.txt` |
| **C. PL/SQL programming** | compile output of every function, procedure and package: `output_01_fn_*` … `output_11_pkg_waterpoint_maint_body.txt` · tests (normal, edge, invalid, transaction): `output_phase5_0*_*.txt`, [`../tests/phase5_test_results.md`](../tests/phase5_test_results.md) (56/56 PASS) · window functions: `output_01_rank_districts_by_downtime.txt` … `output_05_top_open_ticket_per_district.txt` · live run: `final_01_demo_connected.png` (function), `final_03_demo_new_ticket.png` (procedure) |
| **D. Triggers, auditing and security** | `phase6_01` … `phase6_10` images · live run: `final_02_demo_weekday_denied.png` · audit queries: `output_audit_log_queries.txt` · TKPROF: [`../trace/`](../trace/) · report: [`../docs/phase6_report.pdf`](../docs/phase6_report.pdf) |
| **E. Documentation and pipeline** | [`../README.md`](../README.md) · [`../docs/pipeline/data_pipeline.png`](../docs/pipeline/data_pipeline.png) · [`../docs/presentation/`](../docs/presentation/) |
| **F. Innovation** | [`../innovation/README.md`](../innovation/README.md) · [`../innovation/screenshots/`](../innovation/screenshots/) |

## Live demo screenshots (SQL Developer, 12–13 Dec 2026)

| File | Shows |
|---|---|
| `final_01_demo_connected.png` | connected to `TUE_29005_KEVIN_WATERPOINT_DB` as `KEVIN_ADMIN`; `fn_functionality_rate` = 77.1 % |
| `final_02_demo_weekday_denied.png` | an UPDATE on a weekday refused by `trg_spare_part_restrict` with ORA-20100 |
| `final_03_demo_new_ticket.png` | `pkg_waterpoint_maint.register_fault` creates ticket WP-2026-… (OPEN, priority, SLA date) and the water point becomes NON_FUNCTIONAL; the demo then rolls back |
