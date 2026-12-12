# =====================================================================
# Student : Kevin Bizimana | ID 29005 | Group tue
# PDB     : tue_29005_kevin_waterpoint_db
# File    : docs/design/gen_data_dictionary.py
# Purpose : Builds docs/design/data_dictionary.md from the LIVE database
#           (USER_TAB_COLUMNS, USER_CONSTRAINTS, row counts), so the
#           dictionary can never drift from the real schema. The "why"
#           for every column and table is written below by hand.
# Run     : $env:WP_ADMIN_PASSWORD="..."; python docs/design/gen_data_dictionary.py
# =====================================================================
import os
from collections import defaultdict
from pathlib import Path

import oracledb

OUT = Path(__file__).with_name("data_dictionary.md")
DSN = os.environ.get("WP_DB_DSN", "localhost:1521/tue_29005_kevin_waterpoint_db")

TABLES = [  # order = ERD reading order; (table, entity type, why the table exists)
    ("PROVINCE", "Lookup", "Top level of Rwanda's administrative tree. Kept apart so the Kinyarwanda and English names are stored once (the raw file repeated the province on all 6,114 rows)."),
    ("DISTRICT", "Lookup", "Rwanda has 30 districts (23 appear in the dataset); the district is the level where water services are planned and where technicians are based. Ticket routing, the workload limit and the dashboard all group by district."),
    ("SECTOR", "Lookup", "Sector is the lowest admin level in the data. Each water point belongs to exactly one sector; storing it here removes the district/province transitive dependency from WATER_POINT (3NF)."),
    ("WATER_SOURCE_TYPE", "Lookup", "Where the water comes from (protected spring, borehole, tap stand ...). Separate table so a name is fixed once and spelling variants cannot appear."),
    ("WATER_TECH", "Lookup", "Extraction technology (gravity tap, hand pump ...). Needed to match spare parts to the right kind of point."),
    ("ORGANIZATION", "Lookup", "NGOs, government bodies and utilities that reported or installed points. Two roles (reporter, installer) point here, so it is one table with two foreign keys."),
    ("WATER_POINT", "Core", "One row per physical water point: the thing that breaks. Its code (Plus Code from WPDX) is painted on the tap stand and typed by the community when reporting."),
    ("INSPECTION", "Transaction", "Every time somebody checked a point: the WPDX survey row from the file, plus simulated routine checks and post-repair flow tests. History is kept, not overwritten."),
    ("TECHNICIAN", "Core", "Repair staff of a district. Holds the workload limit (max_open_jobs) used when assigning tickets."),
    ("MAINT_TICKET", "Transaction", "The repair job. One open ticket per water point fault; it carries the priority, SLA deadline, status lifecycle and the measured downtime (the project's main KPI)."),
    ("FAULT_REPORT", "Transaction", "Every report from the community (USSD, SMS, app, field). Several reports can confirm one ticket, so reports and tickets are separate (1 ticket : many reports)."),
    ("REPAIR_ACTIVITY", "Transaction", "Each visit a technician made on a ticket, with labour and the flow test that proves the water runs again."),
    ("SPARE_PART", "Core", "Stock of parts per code. Stock and reorder level drive the low-stock view and the restock procedure."),
    ("PART_USAGE", "Junction", "Resolves the many-to-many between REPAIR_ACTIVITY and SPARE_PART (one repair uses many parts; one part is used in many repairs). Stores the price paid at that time."),
    ("ESCALATION", "Transaction", "Written when a ticket passes its SLA: level 1 district officer, 2 WASAC, 3 district executive. One row per ticket per level."),
    ("SYSTEM_PARAMETER", "Configuration", "Business settings (SLA days, weights, limits) read by fn_get_param, so the PL/SQL has no hard-coded numbers."),
    ("HOLIDAYS", "Phase VI", "Rwandan public holidays for the restriction rule (no DML on weekdays or holidays)."),
    ("AUDIT_LOG", "Phase VI", "Every allowed or denied change attempt with who, from where, when and why. Written by an autonomous transaction so a denied (rolled back) attempt is still recorded."),
]

WHY = {
 "PROVINCE": {
  "PROVINCE_ID": "Surrogate key: short, stable, cheap to join.",
  "PROVINCE_NAME": "Official Kinyarwanda name as in the source file (Iburasirazuba ...). Unique.",
  "PROVINCE_NAME_EN": "English name (Eastern ...) for reports and the dashboard. Unique.",
 },
 "DISTRICT": {
  "DISTRICT_ID": "Surrogate key.",
  "DISTRICT_NAME": "District name; unique across Rwanda, so it also has a function-based index on UPPER() for case-insensitive search.",
  "PROVINCE_ID": "Parent province. NO ACTION: a province cannot disappear while districts exist.",
 },
 "SECTOR": {
  "SECTOR_ID": "Surrogate key.",
  "SECTOR_NAME": "Sector name; only unique inside a district (two districts can have a sector with the same name), hence the composite unique key.",
  "DISTRICT_ID": "Parent district. NO ACTION protects the admin tree.",
 },
 "WATER_SOURCE_TYPE": {
  "SOURCE_TYPE_ID": "Surrogate key.",
  "SOURCE_NAME": "Cleaned source name from the file's water_source_clean. Unique.",
  "SOURCE_CATEGORY": "Broader group (Spring, Well, Piped ...) from water_source_category, used for grouping in reports.",
 },
 "WATER_TECH": {
  "TECH_ID": "Surrogate key.",
  "TECH_NAME": "Cleaned technology name from water_tech_clean. Unique.",
  "TECH_CATEGORY": "Broader group (Tapstand, Hand Pump ...) from water_tech_category; matched to SPARE_PART.TECH_CATEGORY.",
 },
 "ORGANIZATION": {
  "ORG_ID": "Surrogate key.",
  "ORG_NAME": "Organisation name, cleaned (WaterAid UK merged into WaterAid). Unique.",
  "ORG_TYPE": "NGO / GOVERNMENT / PRIVATE / UTILITY, so reports can compare who installed what.",
 },
 "WATER_POINT": {
  "WP_ID": "Surrogate key. The WPDX code is long text; a number makes the large child tables smaller and joins faster.",
  "WPDX_CODE": "Natural key from the source file (Plus Code). Unique; what the community types on USSD. Validated by fn_is_valid_wp_code.",
  "SECTOR_ID": "Location. Only the sector is stored; district and province are reached through SECTOR (3NF).",
  "CELL_NAME": "Cell (below sector) from clean_adm4. Free text because the file does not give a full cell list to build a lookup.",
  "LATITUDE": "GPS latitude. Check keeps it inside Rwanda's box (-2.90 to -1.00).",
  "LONGITUDE": "GPS longitude. Check keeps it inside Rwanda's box (28.80 to 31.00).",
  "SOURCE_TYPE_ID": "Kind of source. Nullable because 2,376 rows had no source in the file. SET NULL if a type is removed.",
  "TECH_ID": "Technology. Nullable (2,656 rows missing). SET NULL if a technology is removed.",
  "REPORTING_ORG_ID": "Who supplied the record to WPDX. Required: every row has a source. NO ACTION.",
  "INSTALLER_ORG_ID": "Who built the point, when known. SET NULL if that organisation is removed, the point stays.",
  "INSTALL_YEAR": "Year built; age is a strong driver of breakdowns. 78 impossible years set to NULL during cleaning.",
  "MANAGEMENT_TYPE": "Who runs the point (community, private operator ...), copied from the file.",
  "PAY_TYPE": "How users pay; affects whether money for repairs exists.",
  "POPULATION_SERVED": "People who depend on the point: the main weight in the priority score. NULL when unknown (2,848 rows), never 0.",
  "IS_URBAN": "Y/N from the file's is_urban. Used for analysis only.",
  "CURRENT_STATUS": "FUNCTIONAL / NEEDS_REPAIR / NON_FUNCTIONAL. Changed only by the package (report, repair, confirmation).",
  "LAST_STATUS_DATE": "When CURRENT_STATUS last changed; downtime is measured from it.",
  "DATA_ORIGIN": "WPDX (real) / SIMULATED / APP, so real and generated data can always be told apart.",
  "CREATED_AT": "When the row was inserted into this database (not the survey date).",
 },
 "INSPECTION": {
  "INSPECTION_ID": "Surrogate key.",
  "WP_ID": "Inspected point. CASCADE: inspections have no meaning without their point.",
  "INSPECTION_DATE": "Date of the check (the file's report_date for surveys).",
  "INSPECTION_TYPE": "SURVEY (from WPDX), ROUTINE, or FLOW_TEST (after a repair).",
  "WATER_AVAILABLE": "Y / N / U(nknown): was water flowing at the visit.",
  "FUNCTIONALITY_STATUS": "Status seen at that visit; the latest one feeds WATER_POINT.CURRENT_STATUS.",
  "FECAL_COLIFORM": "PRESENT / ABSENT water-quality result when tested (2,452 rows in the file).",
  "MINUTES_FILL_20L": "Time to fill a 20 L jerrycan: a simple flow measure used by flow tests.",
  "NOTES": "Free comment from the inspector.",
  "DATA_ORIGIN": "WPDX / SIMULATED / APP.",
 },
 "TECHNICIAN": {
  "TECHNICIAN_ID": "Surrogate key.",
  "STAFF_CODE": "Human-readable staff code (TEC-RULDO-03). Unique.",
  "DISPLAY_NAME": "Name shown to officers. Simulated staff use a generic name; no real person is stored.",
  "DISTRICT_ID": "Home district: tickets are assigned only to technicians of the same district. NO ACTION.",
  "SKILL_LEVEL": "JUNIOR / SENIOR / LEAD. Assignment picks the least-loaded technician first; skill (LEAD, SENIOR, JUNIOR) breaks ties.",
  "PHONE_HASH": "SHA-256 of the phone number, never the number itself (privacy).",
  "MAX_OPEN_JOBS": "Workload limit (1 to 20). The compound trigger refuses an assignment above it.",
  "IS_ACTIVE": "Y/N. Inactive staff are kept for history but get no new tickets.",
  "HIRE_DATE": "Start date of the technician (staff history).",
 },
 "MAINT_TICKET": {
  "TICKET_ID": "Surrogate key.",
  "TICKET_REF": "Reference given to the reporter by SMS/USSD (WP-2026-000123). Unique.",
  "WP_ID": "Broken point. NO ACTION: a point with tickets cannot be deleted, the history matters.",
  "TECHNICIAN_ID": "Assigned technician, NULL until assigned. SET NULL if the technician is removed, so the ticket goes back to the queue.",
  "FAULT_CATEGORY": "What is broken; decides the SLA days (fn_sla_due_date).",
  "PRIORITY_SCORE": "Computed by fn_priority_score from population, status, days broken and number of reports. Higher = repair first.",
  "STATUS": "Lifecycle OPEN, ASSIGNED, IN_PROGRESS, RESOLVED, CLOSED (or REJECTED). The package refuses illegal jumps.",
  "REPORT_COUNT": "How many community reports confirmed this fault (>= 1). Raises the priority.",
  "OPENED_AT": "When the first report arrived; start of downtime.",
  "SLA_DUE_AT": "Deadline (7 or 14 days by category). Must be after OPENED_AT. Escalation starts after it.",
  "ASSIGNED_AT": "When a technician was assigned (response time).",
  "RESOLVED_AT": "When the repair passed its flow test.",
  "CLOSED_AT": "When the community confirmed water flows. Must not be before OPENED_AT.",
  "DOWNTIME_DAYS": "CLOSED_AT minus OPENED_AT, stored at closing so reports do not recompute it. The main KPI.",
  "DATA_ORIGIN": "SIMULATED (history) or APP (created live).",
 },
 "FAULT_REPORT": {
  "REPORT_ID": "Surrogate key.",
  "WP_ID": "The point reported. NO ACTION.",
  "TICKET_ID": "Ticket this report created or was linked to. SET NULL if the ticket is deleted, the report stays as evidence.",
  "CHANNEL": "USSD / SMS / APP / FIELD: shows which channels people really use.",
  "FAULT_CATEGORY": "What the reporter said is wrong.",
  "REPORTER_HASH": "SHA-256 of the reporter phone (64 hex chars). Lets the system block duplicates from the same phone without storing the number.",
  "DESCRIPTION": "Optional free text.",
  "REPORT_STATUS": "NEW (opened a ticket), LINKED (added to an open ticket) or REJECTED.",
  "REPORTED_AT": "When the report arrived; used by the 24-hour duplicate rule.",
  "DATA_ORIGIN": "SIMULATED or APP.",
 },
 "REPAIR_ACTIVITY": {
  "REPAIR_ID": "Surrogate key.",
  "TICKET_ID": "Ticket worked on. CASCADE: a repair visit means nothing without its ticket.",
  "TECHNICIAN_ID": "Who did the work. NO ACTION: staff with repair history cannot be deleted silently.",
  "REPAIR_DATE": "Date of the visit.",
  "WORK_DONE": "What was done, in words.",
  "LABOUR_HOURS": "Hours worked (0 to 72); the labour cost is calculated from it.",
  "LABOUR_COST_RWF": "Hours × LABOUR_RATE_RWF from SYSTEM_PARAMETER, in Rwandan francs.",
  "FLOW_TEST_RESULT": "PASS / FAIL. Only a PASS moves the ticket to RESOLVED.",
  "MINUTES_FILL_20L": "Measured flow after the repair.",
 },
 "SPARE_PART": {
  "PART_ID": "Surrogate key.",
  "PART_CODE": "Short code typed by technicians (TAP-BIB-15). Unique.",
  "PART_NAME": "Description.",
  "TECH_CATEGORY": "Which technology the part fits (NULL = any).",
  "UNIT_COST_RWF": "Current price; copied into PART_USAGE at use time.",
  "STOCK_QTY": "Units in store; can never go below 0 (check + package error -20006).",
  "REORDER_LEVEL": "When stock is at or below this, the part appears in vw_low_stock_parts.",
 },
 "PART_USAGE": {
  "REPAIR_ID": "Part of the composite key. CASCADE with the repair.",
  "PART_ID": "Part of the composite key. NO ACTION: a part that was used cannot be deleted.",
  "QUANTITY": "Units used (> 0).",
  "UNIT_COST_RWF": "Price at the time of use, so old repair costs do not change when prices change.",
 },
 "ESCALATION": {
  "ESCALATION_ID": "Surrogate key.",
  "TICKET_ID": "Overdue ticket. CASCADE with the ticket.",
  "ESCALATION_LEVEL": "1 officer, 2 WASAC, 3 district executive. Unique per ticket, so each level is raised once.",
  "ESCALATED_AT": "When the nightly job escalated it.",
  "DAYS_OVERDUE": "Days past the SLA at that moment (>= 0).",
  "REASON": "Text explaining the escalation.",
  "IS_RESOLVED": "Y once the ticket closes.",
 },
 "SYSTEM_PARAMETER": {
  "PARAM_NAME": "Setting name, the key (SLA_DAYS_NON_FUNCTIONAL, LABOUR_RATE_RWF ...).",
  "PARAM_VALUE": "Value as text; fn_get_param converts it.",
  "DESCRIPTION": "What the setting means.",
  "UPDATED_AT": "When it was last changed.",
 },
 "HOLIDAYS": {
  "HOLIDAY_DATE": "The date (time part must be 00:00, enforced by a check). Primary key: one holiday per date.",
  "HOLIDAY_NAME": "Name of the holiday.",
  "IS_ESTIMATED": "Y for Eid dates, which depend on the moon and are announced late.",
 },
 "AUDIT_LOG": {
  "AUDIT_ID": "Identity key.",
  "DB_USER": "SESSION_USER: the account that really logged in (not the schema owner).",
  "OS_USER": "Operating-system user of the client.",
  "CLIENT_HOST": "Client machine name.",
  "CLIENT_IP": "Client IP address (45 chars fits IPv6).",
  "MODULE": "Program name (sqlplus.exe, waterpoint-flask ...).",
  "ACTION_TIME": "Exact time of the attempt (timestamp).",
  "RULE_DATE": "Date the rule was checked against (the test clock if one was set).",
  "TABLE_NAME": "Table the change targeted.",
  "OPERATION": "INSERT / UPDATE / DELETE.",
  "RESULT": "ALLOWED / DENIED.",
  "REASON": "Why (WEEKDAY (Friday), PUBLIC HOLIDAY: ..., System job ...).",
  "ROW_COUNT": "Rows changed by an allowed statement.",
 },
}

FK_WHY = {
 "FK_DISTRICT_PROVINCE": "Admin tree is reference data; deleting a province with districts is a mistake to block.",
 "FK_SECTOR_DISTRICT": "Same: protect the admin tree.",
 "FK_WATER_POINT_SECTOR": "A point must always have a location.",
 "FK_WATER_POINT_SOURCE_TYPE": "The point still exists if a lookup value is retired; only the description is lost.",
 "FK_WATER_POINT_WATER_TECH": "Same as source type.",
 "FK_WATER_POINT_ORG_REPORTER": "Every record must keep its source for traceability.",
 "FK_WATER_POINT_ORG_INSTALLER": "Installer is optional history; the point stays if the organisation is removed.",
 "FK_INSPECTION_WATER_POINT": "Inspections are details of the point; remove them with it.",
 "FK_TECHNICIAN_DISTRICT": "Staff belong to a district; cannot delete a district that has staff.",
 "FK_MAINT_TICKET_WATER_POINT": "Repair history is evidence; a point with tickets must not be deleted.",
 "FK_MAINT_TICKET_TECHNICIAN": "If a technician leaves and is removed, open tickets return to the queue instead of being lost.",
 "FK_FAULT_REPORT_WATER_POINT": "Reports are evidence about a point.",
 "FK_FAULT_REPORT_MAINT_TICKET": "A report stays as evidence even if its ticket is removed.",
 "FK_REPAIR_ACTIVITY_MAINT_TICKET": "Repair visits are details of the ticket.",
 "FK_REPAIR_ACTIVITY_TECHNICIAN": "Who did a repair is history that must not vanish.",
 "FK_PART_USAGE_REPAIR_ACTIVITY": "Part lines are details of the repair.",
 "FK_PART_USAGE_SPARE_PART": "A part that has been used cannot be deleted (cost history).",
 "FK_ESCALATION_MAINT_TICKET": "Escalations are details of the ticket.",
}


def coltype(dt, length, prec, scale):
    if dt == "NUMBER":
        if prec is None:
            return "NUMBER"
        return f"NUMBER({prec})" if not scale else f"NUMBER({prec},{scale})"
    if dt in ("VARCHAR2", "CHAR"):
        return f"{dt}({length})"
    return dt


def main():
    conn = oracledb.connect(user="kevin_admin", password=os.environ["WP_ADMIN_PASSWORD"], dsn=DSN)
    cur = conn.cursor()
    names = [t for t, _, _ in TABLES]
    binds = ",".join(f":{i+1}" for i in range(len(names)))
    cur.execute(f"""SELECT table_name, column_name, data_type, data_length, data_precision, data_scale,
                           nullable, data_default, identity_column
                    FROM user_tab_columns WHERE table_name IN ({binds}) ORDER BY table_name, column_id""", names)
    cols = defaultdict(list)
    for r in cur:
        cols[r[0]].append(r[1:])
    cur.execute(f"""SELECT c.table_name, c.constraint_name, c.constraint_type, c.search_condition_vc, c.delete_rule,
                           r.table_name,
                           (SELECT LISTAGG(column_name, ', ') WITHIN GROUP (ORDER BY position)
                            FROM user_cons_columns cc WHERE cc.constraint_name = c.constraint_name)
                    FROM user_constraints c LEFT JOIN user_constraints r ON r.constraint_name = c.r_constraint_name
                    WHERE c.table_name IN ({binds}) AND c.constraint_type IN ('P','U','R','C')""", names)
    cons = defaultdict(list)
    for r in cur:
        cons[r[0]].append(r[1:])
    counts = {}
    for t in names:
        cur.execute(f"SELECT COUNT(*) FROM {t}")     # t comes from the fixed list above, not from input
        counts[t] = cur.fetchone()[0]

    def keys_for(table, column):
        tags = []
        for name, ctype, cond, rule, rtab, ccols in cons[table]:
            colset = [c.strip() for c in (ccols or "").split(",")]
            if column not in colset:
                continue
            if ctype == "P":
                tags.append("PK")
            elif ctype == "U":
                tags.append("UQ")
            elif ctype == "R":
                tags.append(f"FK → {rtab}")
        return ", ".join(dict.fromkeys(tags))

    def checks_for(table, column):
        out = []
        for name, ctype, cond, rule, rtab, ccols in cons[table]:
            if ctype == "C" and ccols == column and cond and not cond.endswith("IS NOT NULL"):
                out.append(f"`{cond.strip()}`")
        return "; ".join(out)

    L = []
    w = L.append
    w("# Data Dictionary")
    w("")
    w("**Student:** Kevin Bizimana · **ID:** 29005 · **Group:** tue · **PDB:** `tue_29005_kevin_waterpoint_db`  ")
    w("**Generated from the live database** by `docs/design/gen_data_dictionary.py` (USER_TAB_COLUMNS, USER_CONSTRAINTS, COUNT(*)). "
      "Types, nullability, defaults, keys, checks and row counts below are what Oracle actually holds; the *Why* column is the design reason.")
    w("")
    w("## 1. Tables at a glance")
    w("")
    w("| # | Table | Type | Rows | Why the table exists |")
    w("|---|---|---|---:|---|")
    for i, (t, kind, why) in enumerate(TABLES, 1):
        w(f"| {i} | `{t}` | {kind} | {counts[t]:,} | {why} |")
    w("")
    w("Staging and support tables not shown: `STG_WPDX_RAW` (all 54 source columns as text), `STG_WPDX_CLEAN`, "
      "`CLEANING_LOG` (each cleaning step with row counts) and `TEST_RESULT` (Phase V test evidence).")
    w("")
    w("## 2. Naming convention")
    w("")
    w("| Object | Pattern | Example |")
    w("|---|---|---|")
    w("| Table | singular noun, snake_case | `water_point`, `maint_ticket` |")
    w("| Primary key | `pk_<table>` | `pk_water_point` |")
    w("| Unique key | `uq_<table>_<column(s)>` | `uq_water_point_wpdx_code` |")
    w("| Foreign key | `fk_<child>_<parent>` | `fk_maint_ticket_technician` |")
    w("| Check | `ck_<table>_<rule>` | `ck_maint_ticket_sla_due` |")
    w("| NOT NULL | `nn_<table>_<column>` | `nn_water_point_latitude` |")
    w("| Index | `idx_<table>_<column(s)>` | `idx_maint_ticket_status_sla` |")
    w("| View | `vw_<subject>` | `vw_open_tickets` |")
    w("| Function / procedure / package / trigger | `fn_` / `prc_` / `pkg_` / `trg_` | `fn_priority_score` |")
    w("")
    w("Every constraint has a name, so an error message such as `ORA-02291: integrity constraint (KEVIN_ADMIN.FK_MAINT_TICKET_TECHNICIAN) violated` "
      "already says which rule failed. `database/tests/08_constraint_tests.sql` proves no table constraint has a system name (SYS_C...).")
    w("")
    w("## 3. Columns")
    for t, kind, why in TABLES:
        w("")
        w(f"### {t}  ({kind}, {counts[t]:,} rows)")
        w("")
        w(why)
        w("")
        w("| Column | Type | Null? | Default | Key | Check | Why |")
        w("|---|---|---|---|---|---|---|")
        for (c, dt, ln, pr, sc, nullable, default, ident) in cols[t]:
            d = "identity" if ident == "YES" else (default or "").strip().replace("\n", " ")
            w(f"| `{c}` | {coltype(dt, ln, pr, sc)} | {'NOT NULL' if nullable == 'N' else 'null'} | {d} | {keys_for(t, c)} | "
              f"{checks_for(t, c)} | {WHY.get(t, {}).get(c, '')} |")
        multi = [(n, cond) for n, ct, cond, rule, rtab, ccols in cons[t] if ct == "C" and "," in (ccols or "")]
        for n, cond in multi:
            w(f"\nMulti-column check `{n.lower()}`: `{cond.strip()}`")
    w("")
    w("## 4. Foreign keys and delete rules")
    w("")
    w("| Constraint | Child (column) | Parent | ON DELETE | Why this rule |")
    w("|---|---|---|---|---|")
    fks = sorted([(n, t, ccols, rtab, rule) for t in names for n, ct, cond, rule, rtab, ccols in cons[t] if ct == "R"],
                 key=lambda x: (x[4], x[1]))
    for n, t, ccols, rtab, rule in fks:
        w(f"| `{n.lower()}` | {t} ({ccols}) | {rtab} | **{rule}** | {FK_WHY.get(n, '')} |")
    w("")
    w("### How each rule was chosen")
    w("")
    w("| Rule | Use it when | Used here for |")
    w("|---|---|---|")
    w("| `ON DELETE CASCADE` | the child is only a detail of the parent and has no meaning alone | inspections of a point; repairs, part lines and escalations of a ticket |")
    w("| `ON DELETE SET NULL` | the child must survive but the link is optional | optional lookups on a water point; technician on a ticket (back to the queue); ticket on a report |")
    w("| `NO ACTION` (default) | deleting the parent would destroy history or reference data | admin tree, tickets of a point, reporter organisation, used spare parts, a technician's repairs |")
    w("")
    w("Tested in `database/tests/09_cascade_tests.sql` (each rule shown with before/after row counts).")
    w("")
    w("### Why there is no ON UPDATE CASCADE")
    w("")
    w("Oracle has no `ON UPDATE CASCADE`, and this design does not need it. Every foreign key points to a **surrogate key** "
      "(an identity number such as `wp_id`) that never changes once created. Values that people *can* change (a WPDX code, a district name) "
      "are stored once, in a unique column of the parent, so correcting them is one UPDATE in one row and every child sees the new value through the join. "
      "If a real key ever had to change, it would be done in a PL/SQL procedure inside one transaction (insert new parent, move children, delete old), "
      "not by a cascading trigger, so the change is explicit and audited.")
    w("")
    OUT.write_text("\n".join(L) + "\n", encoding="utf-8")
    print(f"wrote {OUT} ({len(L)} lines)")


if __name__ == "__main__":
    main()
