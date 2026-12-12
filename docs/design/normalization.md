# Normalization: raw WPdx file → 3NF

**Project:** Rwanda Community Water Point Functionality and Maintenance Tracking System · Kevin Bizimana (29005), group tue

The raw file `data/raw/wpdx_enhanced.csv` is one wide table: 54 columns, one row per water point survey. Below it is normalised step by step using real rows from the file. The operational tables (tickets, reports, repairs, parts) come from the business process in Phase I, so their normalisation is shown at the end with the same method.

## 1. Entities found

| Raw data | Entity | Why it is separate |
|---|---|---|
| `clean_adm1` | **PROVINCE** | repeated on 6,114 rows, only 5 values |
| `clean_adm2` | **DISTRICT** | 23 values; each district belongs to exactly one province |
| `clean_adm3` | **SECTOR** | 146 (district, sector) pairs; the name alone is not unique |
| `water_source_clean` + `_category` | **WATER_SOURCE_TYPE** | 7 values; the category depends on the source |
| `water_tech_clean` + `_category` | **WATER_TECH** | 9 values; the category depends on the technology |
| `source`, `installer` | **ORGANIZATION** | 5 NGOs, repeated thousands of times, and the same NGO appears in two roles |
| `wpdx_id` + position, year, population... | **WATER_POINT** | the asset itself |
| `report_date`, `status_id`, `status_clean`, `fecal_coliform_presence`, `notes` | **INSPECTION** | an observation of the point on a date. A point is surveyed many times (each repair ends with a flow test), so this is a list → child table |
| Phase I process | **FAULT_REPORT**, **MAINT_TICKET**, **TECHNICIAN**, **REPAIR_ACTIVITY**, **SPARE_PART**, **PART_USAGE** (junction), **ESCALATION** | not in the file; come from the business process |
| Phase VI rule | **HOLIDAYS**, **AUDIT_LOG** | required by the restriction rule |
| design question 3, Phase V | **SYSTEM_PARAMETER** | SLA days and thresholds live in data, not in code |

**Many-to-many:** one repair can use many spare parts, and one spare part type is used in many repairs. **PART_USAGE** (repair_id, part_id, quantity, unit_cost_rwf) resolves it.

## 2. UNF: the raw record

One record from the file (line 102), shown as a nested object to make the groups visible:

```json
{ "wpdx_id": "6G9FRVQ6+MP7", "lat_deg": -2.160833333, "lon_deg": 29.8618,
  "location": { "adm1": "Amajyepfo", "adm2": "Ruhango", "adm3": "Mbuye", "adm4": "Mwendo" },
  "source": "Living Water International",
  "water_source": { "clean": "Borehole/Tubewell", "category": "Well" },
  "water_tech":   { "clean": "Hand Pump - India Mark", "category": "Hand Pump" },
  "install_year": 2014, "assigned_population": 497, "is_urban": "False",
  "surveys": [ { "report_date": "2014-09-23", "status_id": "Yes", "status_clean": "Non-Functional" } ],
  "...": "31 model/metadata columns" }
```

Real rows in UNF (selected columns). In the system the same point gets a second observation, the flow test after its repair, so `surveys` is a repeating group:

| wpdx_id | adm1 | adm2 | adm3 | adm4 | source | water_tech | tech_category | population | surveys (date, available, status) |
|---|---|---|---|---|---|---|---|---|---|
| 6G9FRVQ6+MP7 | Amajyepfo | Ruhango | Mbuye | Mwendo | Living Water International | Hand Pump - India Mark | Hand Pump | 497 | (2014-09-23, Yes, Non-Functional), (2026-02-27, Y, FUNCTIONAL flow test) |
| 6GCG237M+PG2 | Umujyi wa Kigali | Kicukiro | Gatenga | Karambo | Water For People | Hand Pump - Afridev | Hand Pump | 3096 | (2018-03-14, Yes, Functional) |
| 6GCF8VMP+G67 | Amajyaruguru | Rulindo | Bushoki | Nyirangarama | Water For People | Public Tapstand | Public Tapstand | – | (2019-03-13, Yes, Functional) |
| 6GCF8VQH+8C7 | Amajyaruguru | Rulindo | Bushoki | Nyirangarama | Water For People | Public Tapstand | Public Tapstand | – | (2020-03-19, Yes, Functional) |

## 3. 1NF: remove the repeating group

**Dependency removed: repeating group.** A point can have several surveys, so the list moves to its own rows: one row per (point, survey date), and every cell holds one value. Key: **(wpdx_id, report_date)**.

| wpdx_id | report_date | status_id | status_clean | adm1 | adm2 | adm3 | adm4 | source | water_tech | tech_category | population |
|---|---|---|---|---|---|---|---|---|---|---|---|
| 6G9FRVQ6+MP7 | 2014-09-23 | Yes | Non-Functional | Amajyepfo | Ruhango | Mbuye | Mwendo | Living Water International | Hand Pump - India Mark | Hand Pump | 497 |
| 6G9FRVQ6+MP7 | 2026-02-27 | Yes | Functional | Amajyepfo | Ruhango | Mbuye | Mwendo | Living Water International | Hand Pump - India Mark | Hand Pump | 497 |
| 6GCG237M+PG2 | 2018-03-14 | Yes | Functional | Umujyi wa Kigali | Kicukiro | Gatenga | Karambo | Water For People | Hand Pump - Afridev | Hand Pump | 3096 |
| 6GCF8VMP+G67 | 2019-03-13 | Yes | Functional | Amajyaruguru | Rulindo | Bushoki | Nyirangarama | Water For People | Public Tapstand | Public Tapstand | – |

Problem left: the location, organisation, technology and population of 6G9FRVQ6+MP7 are written twice.

## 4. 2NF: remove partial dependencies

**Dependency removed: partial dependency.** Location, coordinates, source, technology, organisation, install year and population depend only on `wpdx_id`, which is part of the key, not on the survey date. They move to **WATER_POINT** (key `wpdx_id`, surrogate `wp_id`). What depends on the whole key (date, availability, status, fecal coliform, notes) stays in **INSPECTION**.

WATER_POINT (2NF)

| wpdx_id | adm1 | adm2 | adm3 | adm4 | source | water_tech | tech_category | water_source | source_category | population |
|---|---|---|---|---|---|---|---|---|---|---|
| 6G9FRVQ6+MP7 | Amajyepfo | Ruhango | Mbuye | Mwendo | Living Water International | Hand Pump - India Mark | Hand Pump | Borehole/Tubewell | Well | 497 |
| 6GCG237M+PG2 | Umujyi wa Kigali | Kicukiro | Gatenga | Karambo | Water For People | Hand Pump - Afridev | Hand Pump | Protected Well | Well | 3096 |
| 6GCF8VMP+G67 | Amajyaruguru | Rulindo | Bushoki | Nyirangarama | Water For People | Public Tapstand | Public Tapstand | – | – | – |
| 6GCF8VQH+8C7 | Amajyaruguru | Rulindo | Bushoki | Nyirangarama | Water For People | Public Tapstand | Public Tapstand | – | – | – |

INSPECTION (2NF)

| wpdx_id | inspection_date | type | water_available | functionality_status |
|---|---|---|---|---|
| 6G9FRVQ6+MP7 | 2014-09-23 | SURVEY | Y | NON_FUNCTIONAL |
| 6G9FRVQ6+MP7 | 2026-02-27 | FLOW_TEST | Y | FUNCTIONAL |
| 6GCG237M+PG2 | 2018-03-14 | SURVEY | Y | FUNCTIONAL |
| 6GCF8VMP+G67 | 2019-03-13 | SURVEY | Y | FUNCTIONAL |

Problem left: in WATER_POINT, "Rulindo → Amajyaruguru" and "Public Tapstand → Public Tapstand (category)" repeat on thousands of rows.

## 5. 3NF: remove transitive dependencies

Each split removes a **transitive dependency** (a non-key column depending on another non-key column):

1. `adm2 → adm1`: a district always lies in the same province. → **DISTRICT**(district_id, district_name, province_id) and **PROVINCE**(province_id, province_name, province_name_en).
2. `(adm2, adm3) → adm2`: the sector determines its district (name unique only within a district). → **SECTOR**(sector_id, sector_name, district_id). WATER_POINT keeps only `sector_id`.
3. `water_tech → tech_category`: "Hand Pump - Afridev" is always a "Hand Pump". → **WATER_TECH**(tech_id, tech_name, tech_category).
4. `water_source → source_category`: "Borehole/Tubewell" is always a "Well". → **WATER_SOURCE_TYPE**(source_type_id, source_name, source_category).
5. `source name → organisation details` (type, and the same NGO is also an installer). → **ORGANIZATION**(org_id, org_name, org_type), referenced twice from WATER_POINT (`reporting_org_id`, `installer_org_id`).

`adm4` (cell) stays in WATER_POINT as `cell_name`. Cell names repeat across sectors, so the name alone determines nothing, and no other column depends on it. That makes it not a transitive dependency. A CELL table would add a join without removing any redundancy, because the project stores nothing else about cells.

**3NF result (real rows)**

PROVINCE

| province_id | province_name | province_name_en |
|---|---|---|
| 1 | Amajyaruguru | Northern Province |
| 2 | Amajyepfo | Southern Province |
| 5 | Umujyi wa Kigali | Kigali City |

DISTRICT

| district_id | district_name | province_id |
|---|---|---|
| … | Rulindo | 1 |
| … | Ruhango | 2 |
| … | Kicukiro | 5 |

SECTOR

| sector_id | sector_name | district_id |
|---|---|---|
| … | Bushoki | (Rulindo) |
| … | Mbuye | (Ruhango) |
| … | Gatenga | (Kicukiro) |

WATER_TECH

| tech_id | tech_name | tech_category |
|---|---|---|
| … | Public Tapstand | Public Tapstand |
| … | Hand Pump - Afridev | Hand Pump |
| … | Hand Pump - India Mark | Hand Pump |

WATER_POINT (3NF, foreign keys only)

| wp_id | wpdx_code | sector_id | cell_name | latitude | longitude | source_type_id | tech_id | reporting_org_id | install_year | population_served | current_status |
|---|---|---|---|---|---|---|---|---|---|---|---|
| 129 | 6G9FRVQ6+MP7 | (Mbuye) | Mwendo | -2.160833 | 29.8618 | (Borehole/Tubewell) | (India Mark) | (LWI) | 2014 | 497 | FUNCTIONAL |
| … | 6GCG237M+PG2 | (Gatenga) | Karambo | -1.985737 | 30.08372 | (Protected Well) | (Afridev) | (WFP) | – | 3096 | FUNCTIONAL |
| … | 6GCF8VMP+G67 | (Bushoki) | Nyirangarama | -1.666211 | 29.88554 | – | (Public Tapstand) | (WFP) | – | – | FUNCTIONAL |

Exact ids depend on load order. `queries/trace_one_record.sql` prints the real ids for the in-class demo.

**`current_status` and `last_status_date` in WATER_POINT.** Both depend on the key, the point's state now. They are kept so that dashboards and the USSD lookup do not need a "latest inspection" sub-query. Procedures (`close_ticket`, `register_fault`) keep them in step with INSPECTION. This is a documented, controlled redundancy; every other non-key column depends on the key, the whole key and nothing but the key.

### Operational tables (from the Phase I process)

| Table | Key | 3NF note |
|---|---|---|
| FAULT_REPORT | report_id | channel, category, hash and time describe one report; `ticket_id` links it to the ticket it confirmed. District is not stored: it is reached through `wp_id → sector → district` (no transitive copy) |
| MAINT_TICKET | ticket_id | one ticket per fault episode; reports are the repeating group (1NF split into FAULT_REPORT) |
| REPAIR_ACTIVITY | repair_id | a ticket can need several visits (failed flow test → rework): a repeating group, so a child table |
| PART_USAGE | (repair_id, part_id) | junction table; `quantity` depends on the whole key. `unit_cost_rwf` is the price **at the time of use**, so it is a fact of the usage, not a copy of SPARE_PART.unit_cost_rwf, which changes later |
| SPARE_PART | part_id | name, cost and stock depend only on the part |
| TECHNICIAN | technician_id | district stored as `district_id` only |
| ESCALATION | escalation_id | (ticket_id, level) is unique; reason and days_overdue depend on that escalation |

## 6. Field mapping raw → target

Conversions listed here are the Phase IV cleaning checklist (`database/dml/06_clean.sql`).

| # | Raw field | Target table.column | Conversion / reason |
|---|---|---|---|
| 1 | lat_deg | WATER_POINT.latitude | text → NUMBER(9,6) |
| 2 | lon_deg | WATER_POINT.longitude | text → NUMBER(9,6) |
| 3 | status_id | INSPECTION.water_available | Yes/No/Unknown → Y/N/U |
| 4 | report_date | INSPECTION.inspection_date; WATER_POINT.last_status_date | text → DATE |
| 5 | source | ORGANIZATION.org_name (via reporting_org_id) | merge "WaterAid UK" → "WaterAid" |
| 6 | water_source_clean | WATER_SOURCE_TYPE.source_name | blank → NULL FK |
| 7 | water_tech_clean | WATER_TECH.tech_name | blank → NULL FK |
| 8 | clean_country_id | dropped | always "RWA": single-country system |
| 9 | clean_country_name | dropped | always "Rwanda" |
| 10 | clean_adm1 | PROVINCE.province_name (+ province_name_en) | add English name |
| 11 | clean_adm2 | DISTRICT.district_name | – |
| 12 | clean_adm3 | SECTOR.sector_name | unique per district |
| 13 | clean_adm4 | WATER_POINT.cell_name | – |
| 14 | activity_id | dropped | NGO internal project code, 2,667 blank, not used by the process |
| 15 | scheme_id | dropped | 100% empty |
| 16 | wpdx_id | WATER_POINT.wpdx_code | unique; this is the code reporters type on USSD |
| 17 | install_year | WATER_POINT.install_year | text → NUMBER(4); <1960 or > report year → NULL |
| 18 | installer | ORGANIZATION (via installer_org_id) | blank → NULL FK |
| 19 | rehab_year | dropped | 7 of 6,114 filled; rehabilitations will be REPAIR_ACTIVITY rows |
| 20 | rehabilitator | dropped | 24 filled; same reason |
| 21 | management_clean | WATER_POINT.management_type | – |
| 22 | pay_clean | WATER_POINT.pay_type | en dash → hyphen |
| 23 | status_clean | INSPECTION.functionality_status; WATER_POINT.current_status | text → FUNCTIONAL / NEEDS_REPAIR / NON_FUNCTIONAL |
| 24 | fecal_coliform_presence | INSPECTION.fecal_coliform | Present → PRESENT |
| 25 | fecal_coliform_value | dropped | 7 values only |
| 26 | subjective_quality | dropped | 15 values only |
| 27 | notes | INSPECTION.notes | trimmed to 200 characters |
| 28 | local_population | dropped | population living within 1 km (e.g. 3,354 on line 102), not people served by the point (497) |
| 29 | assigned_population | WATER_POINT.population_served | text → NUMBER; 0 → NULL |
| 30 | facility_type | dropped | "Improved" on 6,112 of 6,114 rows: no information |
| 31 | water_source_category | WATER_SOURCE_TYPE.source_category | – |
| 32 | water_tech_category | WATER_TECH.tech_category | – |
| 33 | created_timestamp | dropped | upload time to WPdx, not a business date |
| 34 | dataset_title | dropped | derived from source + year (transitive) |
| 35–39 | rehab_priority, would_gain_access, usage_cap, criticality, pressure | dropped | WPdx model outputs, recomputed by our own priority function |
| 40–44 | distance_to_primary … distance_to_town | dropped | road distances; future work for technician routing |
| 45 | is_urban | WATER_POINT.is_urban | True/False → Y/N |
| 46–47 | days_since_report, staleness | dropped | derived from report_date and today: storing them would go stale |
| 48–54 | prediction_* , predicted_* | dropped | 100% empty |

## 7. In-class trace of one record (5 minutes)

Raw line 102: `-2.160833333, 29.8618, Yes, 2014-09-23, Living Water International, Borehole/Tubewell, Hand Pump - India Mark, …, Amajyepfo, Ruhango, Mbuye, Mwendo, …, 6G9FRVQ6+MP7, 2014, …, Non-Functional, …, 497, …, False`

| Raw value | Ends up in |
|---|---|
| `6G9FRVQ6+MP7` | WATER_POINT.wpdx_code (wp_id 129) |
| `-2.160833333`, `29.8618` | WATER_POINT.latitude -2.160833, longitude 29.8618 |
| `Amajyepfo` | PROVINCE.province_name (province_name_en = Southern Province) |
| `Ruhango` | DISTRICT.district_name |
| `Mbuye` | SECTOR.sector_name → WATER_POINT.sector_id |
| `Mwendo` | WATER_POINT.cell_name |
| `Living Water International` | ORGANIZATION.org_name → WATER_POINT.reporting_org_id |
| `Borehole/Tubewell` / `Well` | WATER_SOURCE_TYPE → WATER_POINT.source_type_id |
| `Hand Pump - India Mark` / `Hand Pump` | WATER_TECH → WATER_POINT.tech_id |
| `2014` | WATER_POINT.install_year |
| `497` | WATER_POINT.population_served |
| `False` | WATER_POINT.is_urban = 'N' |
| `2014-09-23`, `Yes`, `Non-Functional` | INSPECTION (inspection_id 279): SURVEY, water_available Y, NON_FUNCTIONAL |
| (simulated) | MAINT_TICKET WP-2026-000016 opened 18-Feb-2026, closed 28-Feb-2026 → FLOW_TEST inspection, current_status FUNCTIONAL |

Run `queries/trace_one_record.sql` to show this live.
