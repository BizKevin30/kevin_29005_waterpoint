# Rwanda Community Water Point Functionality and Maintenance Tracking System

**Student:** Kevin Bizimana · **ID:** 29005 · **Group:** [your group] · **PDB:** [your PDB name]
**Course:** INSY 8311 Database Development with PL/SQL · **Instructor:** Eric Maniraguha · AUCA, 2026–2027 Semester I
**Area:** Environment and Climate

---

## Problem statement

Rural water points in Rwanda often break down and stay broken for weeks. JICA (2025) found that just under 60% of rural piped water facilities are operational and that fault reporting between private operators and WASAC is weak. In the rwpfunctionality dataset, 30 of 116 surveyed Rwandan water points (Rulindo and Gicumbi) were not functional and 12 were only partially functional. These 116 points serve about 46,000 people. Faults are reported informally, downtime is not measured, and no one can see which breakdowns affect the most people.

## Objectives

**Main objective:** build an Oracle database with PL/SQL that tracks the functionality of community water points and manages each breakdown from report to confirmed repair.

**Specific objectives**
1. Store water points, inspections, fault reports, maintenance tickets, repairs and spare parts in a normalized (3NF) schema.
2. Let communities report faults by USSD, SMS or an offline-first app, with PL/SQL validating codes and blocking duplicate reports.
3. Prioritise and assign repairs automatically (people served × days down, technician workload).
4. Escalate any ticket that misses its repair deadline and keep a full audit trail.
5. Report functionality rate and downtime by district for planning.

## Data source

Primary: **rwpfunctionality** (Götschmann et al., 2024), 1,793 records × 52 variables, CC BY 4.0, including 116 Rwandan water points. Supplementary: WPdx Rwanda (about 8,590 points). See [`data/README.md`](data/README.md).

## Innovation

**Offline-first, multi-channel reporting (User interface + Smart automation).** A Python (Flask) service receives USSD/SMS callbacks (tested with the Africa's Talking sandbox) and app reports that are queued offline and synced later. Each report calls `register_fault` in Oracle. A `DBMS_SCHEDULER` nightly job escalates overdue tickets, and a dashboard shows functionality by district. All business rules stay in PL/SQL.

## Planned tables

`DISTRICT`, `SECTOR`, `WATER_POINT`, `INSPECTION`, `FAULT_REPORT`, `MAINT_TICKET`, `TECHNICIAN`, `REPAIR_ACTIVITY`, `SPARE_PART`, `PART_USAGE`, `ESCALATION`, `PUBLIC_HOLIDAY`, `AUDIT_LOG`

## Planned PL/SQL features

| Feature | Where it is used |
|---------|------------------|
| Procedure `register_fault` | Called by the USSD/SMS/app endpoint; validates the code and creates the report and ticket |
| Procedure `assign_technician` | Uses a cursor to pick the technician with the fewest open jobs in the district |
| Procedure `close_ticket` | Records the repair, sets the water point back to FUNCTIONAL and computes downtime |
| Functions `fn_priority_score`, `fn_downtime_days`, `fn_functionality_rate` | Ticket priority, KPIs for the dashboard |
| Package `pkg_waterpoint_maint` | Groups the above with custom exceptions `e_invalid_code` and `e_duplicate_report` |
| Trigger (duplicate block) | Blocks a second open fault report for the same water point within 24 hours |
| Compound trigger (audit) | Writes every insert, update and delete to `AUDIT_LOG` |
| Restriction trigger | Blocks DML on weekdays and public holidays (Phase VI rule) |
| Window functions | `RANK`/`LAG` to rank districts by downtime and find repeat failures |
| `DBMS_SCHEDULER` job | Nightly SLA escalation and archiving of old closed tickets |

## Repository structure

```
README.md
data/                     raw + processed dataset, data README
docs/research/            research_log.md
docs/proposal/            Phase0_Project_Proposal (.docx, .pdf)
docs/presentation/        Phase0_Presentation.pptx
docs/business_process/    BPMN diagram (.drawio, .pdf, .png) + explanation (.docx, .pdf)
```

---

## Phase I - Business Process Modeling

**Selected process:** water point fault reporting and repair, from the moment a water point stops working to confirmed restoration of service. Five swimlanes (community reporter, reporting platform, District WASH Officer, Field Technician, WASAC Rural Water Services Manager) show how a USSD/SMS report becomes a validated ticket, is assigned, repaired, flow-tested and confirmed by the community. A nightly job escalates overdue tickets and archives old ones. Each data-touching activity is marked C / R / U / D.

- **Modeling tool:** diagrams.net (draw.io)
- **Published diagram link:** [paste your draw.io published link here]
- **Diagram (PDF):** [`docs/business_process/business_process_diagram.pdf`](docs/business_process/business_process_diagram.pdf)
- **Supporting explanation:** [`docs/business_process/business_process_explanation.pdf`](docs/business_process/business_process_explanation.pdf)

---

## References

- Feighery, J., Smith, R., Grassick, C., & Feighery, A. (2015). mWater: A free and open-access platform for water data sharing and collaboration. *Open Water Journal, 3*(1), Article 7.
- Foster, T. (2013). Predictors of sustainability for community-managed handpumps in sub-Saharan Africa. *Environmental Science & Technology, 47*(21), 12037–12046. https://doi.org/10.1021/es402086n
- Götschmann, M., et al. (2024). *rwpfunctionality* (Version 0.0.1) [Data set]. Zenodo. https://doi.org/10.5281/zenodo.10878634
- Japan International Cooperation Agency. (2025). *Project for Rural Water Supply Services and Infrastructure Management Development in Rwanda: Brief note, end of Phase 2.*
- Klug, T., Shields, K., & Bartram, J. (2018). A categorization of water system breakdowns. *Science of the Total Environment, 619–620*, 1126–1132.
- Murray, A. L., et al. (2024). Rural water point functionality estimates and associations. *Water Resources Research, 60*(2), e2023WR034679. https://doi.org/10.1029/2023WR034679
- Oracle. (2025). *Oracle Database PL/SQL language reference, 19c.*

Full log: [`docs/research/research_log.md`](docs/research/research_log.md)
