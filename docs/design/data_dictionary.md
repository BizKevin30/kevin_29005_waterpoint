# Data Dictionary

**Student:** Kevin Bizimana · **ID:** 29005 · **Group:** tue · **PDB:** `tue_29005_kevin_waterpoint_db`  
**Generated from the live database** by `docs/design/gen_data_dictionary.py` (USER_TAB_COLUMNS, USER_CONSTRAINTS, COUNT(*)). Types, nullability, defaults, keys, checks and row counts below are what Oracle actually holds; the *Why* column is the design reason.

## 1. Tables at a glance

| # | Table | Type | Rows | Why the table exists |
|---|---|---|---:|---|
| 1 | `PROVINCE` | Lookup | 5 | Top level of Rwanda's administrative tree. Kept apart so the Kinyarwanda and English names are stored once (the raw file repeated the province on all 6,114 rows). |
| 2 | `DISTRICT` | Lookup | 23 | Rwanda has 30 districts (23 appear in the dataset); the district is the level where water services are planned and where technicians are based. Ticket routing, the workload limit and the dashboard all group by district. |
| 3 | `SECTOR` | Lookup | 146 | Sector is the lowest admin level in the data. Each water point belongs to exactly one sector; storing it here removes the district/province transitive dependency from WATER_POINT (3NF). |
| 4 | `WATER_SOURCE_TYPE` | Lookup | 7 | Where the water comes from (protected spring, borehole, tap stand ...). Separate table so a name is fixed once and spelling variants cannot appear. |
| 5 | `WATER_TECH` | Lookup | 9 | Extraction technology (gravity tap, hand pump ...). Needed to match spare parts to the right kind of point. |
| 6 | `ORGANIZATION` | Lookup | 5 | NGOs, government bodies and utilities that reported or installed points. Two roles (reporter, installer) point here, so it is one table with two foreign keys. |
| 7 | `WATER_POINT` | Core | 6,114 | One row per physical water point: the thing that breaks. Its code (Plus Code from WPDX) is painted on the tap stand and typed by the community when reporting. |
| 8 | `INSPECTION` | Transaction | 7,090 | Every time somebody checked a point: the WPDX survey row from the file, plus simulated routine checks and post-repair flow tests. History is kept, not overwritten. |
| 9 | `TECHNICIAN` | Core | 40 | Repair staff of a district. Holds the workload limit (max_open_jobs) used when assigning tickets. |
| 10 | `MAINT_TICKET` | Transaction | 1,069 | The repair job. One open ticket per water point fault; it carries the priority, SLA deadline, status lifecycle and the measured downtime (the project's main KPI). |
| 11 | `FAULT_REPORT` | Transaction | 1,943 | Every report from the community (USSD, SMS, app, field). Several reports can confirm one ticket, so reports and tickets are separate (1 ticket : many reports). |
| 12 | `REPAIR_ACTIVITY` | Transaction | 1,060 | Each visit a technician made on a ticket, with labour and the flow test that proves the water runs again. |
| 13 | `SPARE_PART` | Core | 18 | Stock of parts per code. Stock and reorder level drive the low-stock view and the restock procedure. |
| 14 | `PART_USAGE` | Junction | 1,537 | Resolves the many-to-many between REPAIR_ACTIVITY and SPARE_PART (one repair uses many parts; one part is used in many repairs). Stores the price paid at that time. |
| 15 | `ESCALATION` | Transaction | 905 | Written when a ticket passes its SLA: level 1 district officer, 2 WASAC, 3 district executive. One row per ticket per level. |
| 16 | `SYSTEM_PARAMETER` | Configuration | 8 | Business settings (SLA days, weights, limits) read by fn_get_param, so the PL/SQL has no hard-coded numbers. |
| 17 | `HOLIDAYS` | Phase VI | 30 | Rwandan public holidays for the restriction rule (no DML on weekdays or holidays). |
| 18 | `AUDIT_LOG` | Phase VI | 639 | Every allowed or denied change attempt with who, from where, when and why. Written by an autonomous transaction so a denied (rolled back) attempt is still recorded. |

Staging and support tables not shown: `STG_WPDX_RAW` (all 54 source columns as text), `STG_WPDX_CLEAN`, `CLEANING_LOG` (each cleaning step with row counts) and `TEST_RESULT` (Phase V test evidence).

## 2. Naming convention

| Object | Pattern | Example |
|---|---|---|
| Table | singular noun, snake_case | `water_point`, `maint_ticket` |
| Primary key | `pk_<table>` | `pk_water_point` |
| Unique key | `uq_<table>_<column(s)>` | `uq_water_point_wpdx_code` |
| Foreign key | `fk_<child>_<parent>` | `fk_maint_ticket_technician` |
| Check | `ck_<table>_<rule>` | `ck_maint_ticket_sla_due` |
| NOT NULL | `nn_<table>_<column>` | `nn_water_point_latitude` |
| Index | `idx_<table>_<column(s)>` | `idx_maint_ticket_status_sla` |
| View | `vw_<subject>` | `vw_open_tickets` |
| Function / procedure / package / trigger | `fn_` / `prc_` / `pkg_` / `trg_` | `fn_priority_score` |

Every constraint has a name, so an error message such as `ORA-02291: integrity constraint (KEVIN_ADMIN.FK_MAINT_TICKET_TECHNICIAN) violated` already says which rule failed. `database/tests/08_constraint_tests.sql` proves no table constraint has a system name (SYS_C...).

## 3. Columns

### PROVINCE  (Lookup, 5 rows)

Top level of Rwanda's administrative tree. Kept apart so the Kinyarwanda and English names are stored once (the raw file repeated the province on all 6,114 rows).

| Column | Type | Null? | Default | Key | Check | Why |
|---|---|---|---|---|---|---|
| `PROVINCE_ID` | NUMBER(3) | NOT NULL | identity | PK |  | Surrogate key: short, stable, cheap to join. |
| `PROVINCE_NAME` | VARCHAR2(40) | NOT NULL |  | UQ |  | Official Kinyarwanda name as in the source file (Iburasirazuba ...). Unique. |
| `PROVINCE_NAME_EN` | VARCHAR2(40) | NOT NULL |  | UQ |  | English name (Eastern ...) for reports and the dashboard. Unique. |

### DISTRICT  (Lookup, 23 rows)

Rwanda has 30 districts (23 appear in the dataset); the district is the level where water services are planned and where technicians are based. Ticket routing, the workload limit and the dashboard all group by district.

| Column | Type | Null? | Default | Key | Check | Why |
|---|---|---|---|---|---|---|
| `DISTRICT_ID` | NUMBER(4) | NOT NULL | identity | PK |  | Surrogate key. |
| `DISTRICT_NAME` | VARCHAR2(40) | NOT NULL |  | UQ |  | District name; unique across Rwanda, so it also has a function-based index on UPPER() for case-insensitive search. |
| `PROVINCE_ID` | NUMBER(3) | NOT NULL |  | FK → PROVINCE |  | Parent province. NO ACTION: a province cannot disappear while districts exist. |

### SECTOR  (Lookup, 146 rows)

Sector is the lowest admin level in the data. Each water point belongs to exactly one sector; storing it here removes the district/province transitive dependency from WATER_POINT (3NF).

| Column | Type | Null? | Default | Key | Check | Why |
|---|---|---|---|---|---|---|
| `SECTOR_ID` | NUMBER(6) | NOT NULL | identity | PK |  | Surrogate key. |
| `SECTOR_NAME` | VARCHAR2(60) | NOT NULL |  | UQ |  | Sector name; only unique inside a district (two districts can have a sector with the same name), hence the composite unique key. |
| `DISTRICT_ID` | NUMBER(4) | NOT NULL |  | FK → DISTRICT, UQ |  | Parent district. NO ACTION protects the admin tree. |

### WATER_SOURCE_TYPE  (Lookup, 7 rows)

Where the water comes from (protected spring, borehole, tap stand ...). Separate table so a name is fixed once and spelling variants cannot appear.

| Column | Type | Null? | Default | Key | Check | Why |
|---|---|---|---|---|---|---|
| `SOURCE_TYPE_ID` | NUMBER(4) | NOT NULL | identity | PK |  | Surrogate key. |
| `SOURCE_NAME` | VARCHAR2(50) | NOT NULL |  | UQ |  | Cleaned source name from the file's water_source_clean. Unique. |
| `SOURCE_CATEGORY` | VARCHAR2(40) | NOT NULL |  |  |  | Broader group (Spring, Well, Piped ...) from water_source_category, used for grouping in reports. |

### WATER_TECH  (Lookup, 9 rows)

Extraction technology (gravity tap, hand pump ...). Needed to match spare parts to the right kind of point.

| Column | Type | Null? | Default | Key | Check | Why |
|---|---|---|---|---|---|---|
| `TECH_ID` | NUMBER(4) | NOT NULL | identity | PK |  | Surrogate key. |
| `TECH_NAME` | VARCHAR2(50) | NOT NULL |  | UQ |  | Cleaned technology name from water_tech_clean. Unique. |
| `TECH_CATEGORY` | VARCHAR2(40) | NOT NULL |  |  |  | Broader group (Tapstand, Hand Pump ...) from water_tech_category; matched to SPARE_PART.TECH_CATEGORY. |

### ORGANIZATION  (Lookup, 5 rows)

NGOs, government bodies and utilities that reported or installed points. Two roles (reporter, installer) point here, so it is one table with two foreign keys.

| Column | Type | Null? | Default | Key | Check | Why |
|---|---|---|---|---|---|---|
| `ORG_ID` | NUMBER(5) | NOT NULL | identity | PK |  | Surrogate key. |
| `ORG_NAME` | VARCHAR2(80) | NOT NULL |  | UQ |  | Organisation name, cleaned (WaterAid UK merged into WaterAid). Unique. |
| `ORG_TYPE` | VARCHAR2(12) | NOT NULL | 'NGO' |  | `org_type IN ('NGO','GOVERNMENT','PRIVATE','UTILITY')` | NGO / GOVERNMENT / PRIVATE / UTILITY, so reports can compare who installed what. |

### WATER_POINT  (Core, 6,114 rows)

One row per physical water point: the thing that breaks. Its code (Plus Code from WPDX) is painted on the tap stand and typed by the community when reporting.

| Column | Type | Null? | Default | Key | Check | Why |
|---|---|---|---|---|---|---|
| `WP_ID` | NUMBER(10) | NOT NULL | identity | PK |  | Surrogate key. The WPDX code is long text; a number makes the large child tables smaller and joins faster. |
| `WPDX_CODE` | VARCHAR2(20) | NOT NULL |  | UQ |  | Natural key from the source file (Plus Code). Unique; what the community types on USSD. Validated by fn_is_valid_wp_code. |
| `SECTOR_ID` | NUMBER(6) | NOT NULL |  | FK → SECTOR |  | Location. Only the sector is stored; district and province are reached through SECTOR (3NF). |
| `CELL_NAME` | VARCHAR2(60) | null |  |  |  | Cell (below sector) from clean_adm4. Free text because the file does not give a full cell list to build a lookup. |
| `LATITUDE` | NUMBER(9,6) | NOT NULL |  |  | `latitude  BETWEEN -2.90 AND -1.00` | GPS latitude. Check keeps it inside Rwanda's box (-2.90 to -1.00). |
| `LONGITUDE` | NUMBER(9,6) | NOT NULL |  |  | `longitude BETWEEN 28.80 AND 31.00` | GPS longitude. Check keeps it inside Rwanda's box (28.80 to 31.00). |
| `SOURCE_TYPE_ID` | NUMBER(4) | null |  | FK → WATER_SOURCE_TYPE |  | Kind of source. Nullable because 2,376 rows had no source in the file. SET NULL if a type is removed. |
| `TECH_ID` | NUMBER(4) | null |  | FK → WATER_TECH |  | Technology. Nullable (2,656 rows missing). SET NULL if a technology is removed. |
| `REPORTING_ORG_ID` | NUMBER(5) | NOT NULL |  | FK → ORGANIZATION |  | Who supplied the record to WPDX. Required: every row has a source. NO ACTION. |
| `INSTALLER_ORG_ID` | NUMBER(5) | null |  | FK → ORGANIZATION |  | Who built the point, when known. SET NULL if that organisation is removed, the point stays. |
| `INSTALL_YEAR` | NUMBER(4) | null |  |  | `install_year IS NULL OR install_year BETWEEN 1960 AND 2100` | Year built; age is a strong driver of breakdowns. 78 impossible years set to NULL during cleaning. |
| `MANAGEMENT_TYPE` | VARCHAR2(45) | null |  |  |  | Who runs the point (community, private operator ...), copied from the file. |
| `PAY_TYPE` | VARCHAR2(30) | null |  |  |  | How users pay; affects whether money for repairs exists. |
| `POPULATION_SERVED` | NUMBER(7) | null |  |  | `population_served IS NULL OR population_served > 0` | People who depend on the point: the main weight in the priority score. NULL when unknown (2,848 rows), never 0. |
| `IS_URBAN` | CHAR(1) | NOT NULL | 'N' |  | `is_urban IN ('Y','N')` | Y/N from the file's is_urban. Used for analysis only. |
| `CURRENT_STATUS` | VARCHAR2(15) | NOT NULL | 'FUNCTIONAL' |  | `current_status IN ('FUNCTIONAL','NEEDS_REPAIR','NON_FUNCTIONAL')` | FUNCTIONAL / NEEDS_REPAIR / NON_FUNCTIONAL. Changed only by the package (report, repair, confirmation). |
| `LAST_STATUS_DATE` | DATE | NOT NULL |  |  |  | When CURRENT_STATUS last changed; downtime is measured from it. |
| `DATA_ORIGIN` | VARCHAR2(10) | NOT NULL | 'WPDX' |  | `data_origin IN ('WPDX','SIMULATED','APP')` | WPDX (real) / SIMULATED / APP, so real and generated data can always be told apart. |
| `CREATED_AT` | DATE | NOT NULL | SYSDATE |  |  | When the row was inserted into this database (not the survey date). |

### INSPECTION  (Transaction, 7,090 rows)

Every time somebody checked a point: the WPDX survey row from the file, plus simulated routine checks and post-repair flow tests. History is kept, not overwritten.

| Column | Type | Null? | Default | Key | Check | Why |
|---|---|---|---|---|---|---|
| `INSPECTION_ID` | NUMBER(10) | NOT NULL | identity | PK |  | Surrogate key. |
| `WP_ID` | NUMBER(10) | NOT NULL |  | FK → WATER_POINT, UQ |  | Inspected point. CASCADE: inspections have no meaning without their point. |
| `INSPECTION_DATE` | DATE | NOT NULL |  | UQ |  | Date of the check (the file's report_date for surveys). |
| `INSPECTION_TYPE` | VARCHAR2(10) | NOT NULL | 'SURVEY' | UQ | `inspection_type IN ('SURVEY','FLOW_TEST','ROUTINE')` | SURVEY (from WPDX), ROUTINE, or FLOW_TEST (after a repair). |
| `WATER_AVAILABLE` | CHAR(1) | NOT NULL |  |  | `water_available IN ('Y','N','U')` | Y / N / U(nknown): was water flowing at the visit. |
| `FUNCTIONALITY_STATUS` | VARCHAR2(15) | NOT NULL |  |  | `functionality_status IN ('FUNCTIONAL','NEEDS_REPAIR','NON_FUNCTIONAL')` | Status seen at that visit; the latest one feeds WATER_POINT.CURRENT_STATUS. |
| `FECAL_COLIFORM` | VARCHAR2(8) | null |  |  | `fecal_coliform IS NULL OR fecal_coliform IN ('PRESENT','ABSENT')` | PRESENT / ABSENT water-quality result when tested (2,452 rows in the file). |
| `MINUTES_FILL_20L` | NUMBER(5,2) | null |  |  | `minutes_fill_20l IS NULL OR minutes_fill_20l > 0` | Time to fill a 20 L jerrycan: a simple flow measure used by flow tests. |
| `NOTES` | VARCHAR2(200) | null |  |  |  | Free comment from the inspector. |
| `DATA_ORIGIN` | VARCHAR2(10) | NOT NULL | 'WPDX' |  | `data_origin IN ('WPDX','SIMULATED','APP')` | WPDX / SIMULATED / APP. |

### TECHNICIAN  (Core, 40 rows)

Repair staff of a district. Holds the workload limit (max_open_jobs) used when assigning tickets.

| Column | Type | Null? | Default | Key | Check | Why |
|---|---|---|---|---|---|---|
| `TECHNICIAN_ID` | NUMBER(6) | NOT NULL | identity | PK |  | Surrogate key. |
| `STAFF_CODE` | VARCHAR2(12) | NOT NULL |  | UQ |  | Human-readable staff code (TEC-RULDO-03). Unique. |
| `DISPLAY_NAME` | VARCHAR2(60) | NOT NULL |  |  |  | Name shown to officers. Simulated staff use a generic name; no real person is stored. |
| `DISTRICT_ID` | NUMBER(4) | NOT NULL |  | FK → DISTRICT |  | Home district: tickets are assigned only to technicians of the same district. NO ACTION. |
| `SKILL_LEVEL` | VARCHAR2(6) | NOT NULL | 'JUNIOR' |  | `skill_level IN ('JUNIOR','SENIOR','LEAD')` | JUNIOR / SENIOR / LEAD. Assignment picks the least-loaded technician first; skill (LEAD, SENIOR, JUNIOR) breaks ties. |
| `PHONE_HASH` | VARCHAR2(64) | null |  |  |  | SHA-256 of the phone number, never the number itself (privacy). |
| `MAX_OPEN_JOBS` | NUMBER(2) | NOT NULL | 5 |  | `max_open_jobs BETWEEN 1 AND 20` | Workload limit (1 to 20). The compound trigger refuses an assignment above it. |
| `IS_ACTIVE` | CHAR(1) | NOT NULL | 'Y' |  | `is_active IN ('Y','N')` | Y/N. Inactive staff are kept for history but get no new tickets. |
| `HIRE_DATE` | DATE | NOT NULL |  |  |  | Start date of the technician (staff history). |

### MAINT_TICKET  (Transaction, 1,069 rows)

The repair job. One open ticket per water point fault; it carries the priority, SLA deadline, status lifecycle and the measured downtime (the project's main KPI).

| Column | Type | Null? | Default | Key | Check | Why |
|---|---|---|---|---|---|---|
| `TICKET_ID` | NUMBER(10) | NOT NULL | identity | PK |  | Surrogate key. |
| `TICKET_REF` | VARCHAR2(20) | NOT NULL |  | UQ |  | Reference given to the reporter by SMS/USSD (WP-2026-000123). Unique. |
| `WP_ID` | NUMBER(10) | NOT NULL |  | FK → WATER_POINT |  | Broken point. NO ACTION: a point with tickets cannot be deleted, the history matters. |
| `TECHNICIAN_ID` | NUMBER(6) | null |  | FK → TECHNICIAN |  | Assigned technician, NULL until assigned. SET NULL if the technician is removed, so the ticket goes back to the queue. |
| `FAULT_CATEGORY` | VARCHAR2(15) | NOT NULL |  |  | `fault_category IN ('NO_WATER','LEAK','BROKEN_TAP','PUMP_FAILURE','PIPE_BURST','WATER_QUALITY','LOW_FLOW','OTHER')` | What is broken; decides the SLA days (fn_sla_due_date). |
| `PRIORITY_SCORE` | NUMBER(8,2) | NOT NULL | 0 |  | `priority_score >= 0` | Computed by fn_priority_score from population, status, days broken and number of reports. Higher = repair first. |
| `STATUS` | VARCHAR2(11) | NOT NULL | 'OPEN' |  | `status IN ('OPEN','ASSIGNED','IN_PROGRESS','RESOLVED','CLOSED','REJECTED')` | Lifecycle OPEN, ASSIGNED, IN_PROGRESS, RESOLVED, CLOSED (or REJECTED). The package refuses illegal jumps. |
| `REPORT_COUNT` | NUMBER(4) | NOT NULL | 1 |  | `report_count >= 1` | How many community reports confirmed this fault (>= 1). Raises the priority. |
| `OPENED_AT` | DATE | NOT NULL | SYSDATE |  |  | When the first report arrived; start of downtime. |
| `SLA_DUE_AT` | DATE | NOT NULL |  |  |  | Deadline (7 or 14 days by category). Must be after OPENED_AT. Escalation starts after it. |
| `ASSIGNED_AT` | DATE | null |  |  |  | When a technician was assigned (response time). |
| `RESOLVED_AT` | DATE | null |  |  |  | When the repair passed its flow test. |
| `CLOSED_AT` | DATE | null |  |  |  | When the community confirmed water flows. Must not be before OPENED_AT. |
| `DOWNTIME_DAYS` | NUMBER(6,1) | null |  |  | `downtime_days IS NULL OR downtime_days >= 0` | CLOSED_AT minus OPENED_AT, stored at closing so reports do not recompute it. The main KPI. |
| `DATA_ORIGIN` | VARCHAR2(10) | NOT NULL | 'APP' |  | `data_origin IN ('WPDX','SIMULATED','APP')` | SIMULATED (history) or APP (created live). |

Multi-column check `ck_maint_ticket_sla_due`: `sla_due_at > opened_at`

Multi-column check `ck_maint_ticket_closed_at`: `closed_at IS NULL OR closed_at >= opened_at`

Multi-column check `ck_maint_ticket_closed_status`: `status <> 'CLOSED' OR closed_at IS NOT NULL`

### FAULT_REPORT  (Transaction, 1,943 rows)

Every report from the community (USSD, SMS, app, field). Several reports can confirm one ticket, so reports and tickets are separate (1 ticket : many reports).

| Column | Type | Null? | Default | Key | Check | Why |
|---|---|---|---|---|---|---|
| `REPORT_ID` | NUMBER(10) | NOT NULL | identity | PK |  | Surrogate key. |
| `WP_ID` | NUMBER(10) | NOT NULL |  | FK → WATER_POINT |  | The point reported. NO ACTION. |
| `TICKET_ID` | NUMBER(10) | null |  | FK → MAINT_TICKET |  | Ticket this report created or was linked to. SET NULL if the ticket is deleted, the report stays as evidence. |
| `CHANNEL` | VARCHAR2(5) | NOT NULL |  |  | `channel IN ('USSD','SMS','APP','FIELD')` | USSD / SMS / APP / FIELD: shows which channels people really use. |
| `FAULT_CATEGORY` | VARCHAR2(15) | NOT NULL |  |  | `fault_category IN ('NO_WATER','LEAK','BROKEN_TAP','PUMP_FAILURE','PIPE_BURST','WATER_QUALITY','LOW_FLOW','OTHER')` | What the reporter said is wrong. |
| `REPORTER_HASH` | VARCHAR2(64) | NOT NULL |  |  | `LENGTH(reporter_hash) = 64` | SHA-256 of the reporter phone (64 hex chars). Lets the system block duplicates from the same phone without storing the number. |
| `DESCRIPTION` | VARCHAR2(300) | null |  |  |  | Optional free text. |
| `REPORT_STATUS` | VARCHAR2(8) | NOT NULL | 'NEW' |  | `report_status IN ('NEW','LINKED','REJECTED')` | NEW (opened a ticket), LINKED (added to an open ticket) or REJECTED. |
| `REPORTED_AT` | DATE | NOT NULL | SYSDATE |  |  | When the report arrived; used by the 24-hour duplicate rule. |
| `DATA_ORIGIN` | VARCHAR2(10) | NOT NULL | 'APP' |  | `data_origin IN ('WPDX','SIMULATED','APP')` | SIMULATED or APP. |

### REPAIR_ACTIVITY  (Transaction, 1,060 rows)

Each visit a technician made on a ticket, with labour and the flow test that proves the water runs again.

| Column | Type | Null? | Default | Key | Check | Why |
|---|---|---|---|---|---|---|
| `REPAIR_ID` | NUMBER(10) | NOT NULL | identity | PK |  | Surrogate key. |
| `TICKET_ID` | NUMBER(10) | NOT NULL |  | FK → MAINT_TICKET |  | Ticket worked on. CASCADE: a repair visit means nothing without its ticket. |
| `TECHNICIAN_ID` | NUMBER(6) | NOT NULL |  | FK → TECHNICIAN |  | Who did the work. NO ACTION: staff with repair history cannot be deleted silently. |
| `REPAIR_DATE` | DATE | NOT NULL |  |  |  | Date of the visit. |
| `WORK_DONE` | VARCHAR2(300) | NOT NULL |  |  |  | What was done, in words. |
| `LABOUR_HOURS` | NUMBER(5,2) | NOT NULL |  |  | `labour_hours > 0 AND labour_hours <= 72` | Hours worked (0 to 72); the labour cost is calculated from it. |
| `LABOUR_COST_RWF` | NUMBER(10,2) | NOT NULL | 0 |  | `labour_cost_rwf >= 0` | Hours × LABOUR_RATE_RWF from SYSTEM_PARAMETER, in Rwandan francs. |
| `FLOW_TEST_RESULT` | VARCHAR2(4) | NOT NULL |  |  | `flow_test_result IN ('PASS','FAIL')` | PASS / FAIL. Only a PASS moves the ticket to RESOLVED. |
| `MINUTES_FILL_20L` | NUMBER(5,2) | null |  |  | `minutes_fill_20l IS NULL OR minutes_fill_20l > 0` | Measured flow after the repair. |

### SPARE_PART  (Core, 18 rows)

Stock of parts per code. Stock and reorder level drive the low-stock view and the restock procedure.

| Column | Type | Null? | Default | Key | Check | Why |
|---|---|---|---|---|---|---|
| `PART_ID` | NUMBER(6) | NOT NULL | identity | PK |  | Surrogate key. |
| `PART_CODE` | VARCHAR2(15) | NOT NULL |  | UQ |  | Short code typed by technicians (TAP-BIB-15). Unique. |
| `PART_NAME` | VARCHAR2(80) | NOT NULL |  |  |  | Description. |
| `TECH_CATEGORY` | VARCHAR2(40) | null |  |  |  | Which technology the part fits (NULL = any). |
| `UNIT_COST_RWF` | NUMBER(10,2) | NOT NULL |  |  | `unit_cost_rwf > 0` | Current price; copied into PART_USAGE at use time. |
| `STOCK_QTY` | NUMBER(6) | NOT NULL | 0 |  | `stock_qty >= 0` | Units in store; can never go below 0 (check + package error -20006). |
| `REORDER_LEVEL` | NUMBER(5) | NOT NULL | 5 |  | `reorder_level >= 0` | When stock is at or below this, the part appears in vw_low_stock_parts. |

### PART_USAGE  (Junction, 1,537 rows)

Resolves the many-to-many between REPAIR_ACTIVITY and SPARE_PART (one repair uses many parts; one part is used in many repairs). Stores the price paid at that time.

| Column | Type | Null? | Default | Key | Check | Why |
|---|---|---|---|---|---|---|
| `REPAIR_ID` | NUMBER(10) | NOT NULL |  | FK → REPAIR_ACTIVITY, PK |  | Part of the composite key. CASCADE with the repair. |
| `PART_ID` | NUMBER(6) | NOT NULL |  | FK → SPARE_PART, PK |  | Part of the composite key. NO ACTION: a part that was used cannot be deleted. |
| `QUANTITY` | NUMBER(4) | NOT NULL | 1 |  | `quantity > 0` | Units used (> 0). |
| `UNIT_COST_RWF` | NUMBER(10,2) | NOT NULL |  |  | `unit_cost_rwf > 0` | Price at the time of use, so old repair costs do not change when prices change. |

### ESCALATION  (Transaction, 905 rows)

Written when a ticket passes its SLA: level 1 district officer, 2 WASAC, 3 district executive. One row per ticket per level.

| Column | Type | Null? | Default | Key | Check | Why |
|---|---|---|---|---|---|---|
| `ESCALATION_ID` | NUMBER(10) | NOT NULL | identity | PK |  | Surrogate key. |
| `TICKET_ID` | NUMBER(10) | NOT NULL |  | FK → MAINT_TICKET, UQ |  | Overdue ticket. CASCADE with the ticket. |
| `ESCALATION_LEVEL` | NUMBER(1) | NOT NULL | 1 | UQ | `escalation_level BETWEEN 1 AND 3` | 1 officer, 2 WASAC, 3 district executive. Unique per ticket, so each level is raised once. |
| `ESCALATED_AT` | DATE | NOT NULL | SYSDATE |  |  | When the nightly job escalated it. |
| `DAYS_OVERDUE` | NUMBER(5) | NOT NULL |  |  | `days_overdue >= 0` | Days past the SLA at that moment (>= 0). |
| `REASON` | VARCHAR2(200) | NOT NULL |  |  |  | Text explaining the escalation. |
| `IS_RESOLVED` | CHAR(1) | NOT NULL | 'N' |  | `is_resolved IN ('Y','N')` | Y once the ticket closes. |

### SYSTEM_PARAMETER  (Configuration, 8 rows)

Business settings (SLA days, weights, limits) read by fn_get_param, so the PL/SQL has no hard-coded numbers.

| Column | Type | Null? | Default | Key | Check | Why |
|---|---|---|---|---|---|---|
| `PARAM_NAME` | VARCHAR2(40) | NOT NULL |  | PK |  | Setting name, the key (SLA_DAYS_NON_FUNCTIONAL, LABOUR_RATE_RWF ...). |
| `PARAM_VALUE` | VARCHAR2(100) | NOT NULL |  |  |  | Value as text; fn_get_param converts it. |
| `DESCRIPTION` | VARCHAR2(200) | null |  |  |  | What the setting means. |
| `UPDATED_AT` | DATE | NOT NULL | SYSDATE |  |  | When it was last changed. |

### HOLIDAYS  (Phase VI, 30 rows)

Rwandan public holidays for the restriction rule (no DML on weekdays or holidays).

| Column | Type | Null? | Default | Key | Check | Why |
|---|---|---|---|---|---|---|
| `HOLIDAY_DATE` | DATE | NOT NULL |  | PK | `holiday_date = TRUNC(holiday_date)` | The date (time part must be 00:00, enforced by a check). Primary key: one holiday per date. |
| `HOLIDAY_NAME` | VARCHAR2(80) | NOT NULL |  |  |  | Name of the holiday. |
| `IS_ESTIMATED` | CHAR(1) | NOT NULL | 'N' |  | `is_estimated IN ('Y','N')` | Y for Eid dates, which depend on the moon and are announced late. |

### AUDIT_LOG  (Phase VI, 639 rows)

Every allowed or denied change attempt with who, from where, when and why. Written by an autonomous transaction so a denied (rolled back) attempt is still recorded.

| Column | Type | Null? | Default | Key | Check | Why |
|---|---|---|---|---|---|---|
| `AUDIT_ID` | NUMBER(12) | NOT NULL | identity | PK |  | Identity key. |
| `DB_USER` | VARCHAR2(128) | NOT NULL |  |  |  | SESSION_USER: the account that really logged in (not the schema owner). |
| `OS_USER` | VARCHAR2(128) | null |  |  |  | Operating-system user of the client. |
| `CLIENT_HOST` | VARCHAR2(128) | null |  |  |  | Client machine name. |
| `CLIENT_IP` | VARCHAR2(45) | null |  |  |  | Client IP address (45 chars fits IPv6). |
| `MODULE` | VARCHAR2(64) | null |  |  |  | Program name (sqlplus.exe, waterpoint-flask ...). |
| `ACTION_TIME` | TIMESTAMP(6) | NOT NULL | SYSTIMESTAMP |  |  | Exact time of the attempt (timestamp). |
| `RULE_DATE` | DATE | NOT NULL |  |  |  | Date the rule was checked against (the test clock if one was set). |
| `TABLE_NAME` | VARCHAR2(128) | NOT NULL |  |  |  | Table the change targeted. |
| `OPERATION` | VARCHAR2(6) | NOT NULL |  |  | `operation IN ('INSERT','UPDATE','DELETE')` | INSERT / UPDATE / DELETE. |
| `RESULT` | VARCHAR2(7) | NOT NULL |  |  | `result IN ('ALLOWED','DENIED')` | ALLOWED / DENIED. |
| `REASON` | VARCHAR2(200) | null |  |  |  | Why (WEEKDAY (Friday), PUBLIC HOLIDAY: ..., System job ...). |
| `ROW_COUNT` | NUMBER(10) | null |  |  |  | Rows changed by an allowed statement. |

## 4. Foreign keys and delete rules

| Constraint | Child (column) | Parent | ON DELETE | Why this rule |
|---|---|---|---|---|
| `fk_escalation_maint_ticket` | ESCALATION (TICKET_ID) | MAINT_TICKET | **CASCADE** | Escalations are details of the ticket. |
| `fk_inspection_water_point` | INSPECTION (WP_ID) | WATER_POINT | **CASCADE** | Inspections are details of the point; remove them with it. |
| `fk_part_usage_repair_activity` | PART_USAGE (REPAIR_ID) | REPAIR_ACTIVITY | **CASCADE** | Part lines are details of the repair. |
| `fk_repair_activity_maint_ticket` | REPAIR_ACTIVITY (TICKET_ID) | MAINT_TICKET | **CASCADE** | Repair visits are details of the ticket. |
| `fk_district_province` | DISTRICT (PROVINCE_ID) | PROVINCE | **NO ACTION** | Admin tree is reference data; deleting a province with districts is a mistake to block. |
| `fk_fault_report_water_point` | FAULT_REPORT (WP_ID) | WATER_POINT | **NO ACTION** | Reports are evidence about a point. |
| `fk_maint_ticket_water_point` | MAINT_TICKET (WP_ID) | WATER_POINT | **NO ACTION** | Repair history is evidence; a point with tickets must not be deleted. |
| `fk_part_usage_spare_part` | PART_USAGE (PART_ID) | SPARE_PART | **NO ACTION** | A part that has been used cannot be deleted (cost history). |
| `fk_repair_activity_technician` | REPAIR_ACTIVITY (TECHNICIAN_ID) | TECHNICIAN | **NO ACTION** | Who did a repair is history that must not vanish. |
| `fk_sector_district` | SECTOR (DISTRICT_ID) | DISTRICT | **NO ACTION** | Same: protect the admin tree. |
| `fk_technician_district` | TECHNICIAN (DISTRICT_ID) | DISTRICT | **NO ACTION** | Staff belong to a district; cannot delete a district that has staff. |
| `fk_water_point_sector` | WATER_POINT (SECTOR_ID) | SECTOR | **NO ACTION** | A point must always have a location. |
| `fk_water_point_org_reporter` | WATER_POINT (REPORTING_ORG_ID) | ORGANIZATION | **NO ACTION** | Every record must keep its source for traceability. |
| `fk_fault_report_maint_ticket` | FAULT_REPORT (TICKET_ID) | MAINT_TICKET | **SET NULL** | A report stays as evidence even if its ticket is removed. |
| `fk_maint_ticket_technician` | MAINT_TICKET (TECHNICIAN_ID) | TECHNICIAN | **SET NULL** | If a technician leaves and is removed, open tickets return to the queue instead of being lost. |
| `fk_water_point_source_type` | WATER_POINT (SOURCE_TYPE_ID) | WATER_SOURCE_TYPE | **SET NULL** | The point still exists if a lookup value is retired; only the description is lost. |
| `fk_water_point_water_tech` | WATER_POINT (TECH_ID) | WATER_TECH | **SET NULL** | Same as source type. |
| `fk_water_point_org_installer` | WATER_POINT (INSTALLER_ORG_ID) | ORGANIZATION | **SET NULL** | Installer is optional history; the point stays if the organisation is removed. |

### How each rule was chosen

| Rule | Use it when | Used here for |
|---|---|---|
| `ON DELETE CASCADE` | the child is only a detail of the parent and has no meaning alone | inspections of a point; repairs, part lines and escalations of a ticket |
| `ON DELETE SET NULL` | the child must survive but the link is optional | optional lookups on a water point; technician on a ticket (back to the queue); ticket on a report |
| `NO ACTION` (default) | deleting the parent would destroy history or reference data | admin tree, tickets of a point, reporter organisation, used spare parts, a technician's repairs |

Tested in `database/tests/09_cascade_tests.sql` (each rule shown with before/after row counts).

### Why there is no ON UPDATE CASCADE

Oracle has no `ON UPDATE CASCADE`, and this design does not need it. Every foreign key points to a **surrogate key** (an identity number such as `wp_id`) that never changes once created. Values that people *can* change (a WPDX code, a district name) are stored once, in a unique column of the parent, so correcting them is one UPDATE in one row and every child sees the new value through the join. If a real key ever had to change, it would be done in a PL/SQL procedure inside one transaction (insert new parent, move children, delete old), not by a cascading trigger, so the change is explicit and audited.

