# Dataset card

**Project:** Rwanda Community Water Point Functionality and Maintenance Tracking System
**Student:** Kevin Bizimana (29005), group tue · **PDB:** `tue_29005_kevin_waterpoint_db`

## 1. Datasets used

| | Primary: WPdx Rwanda | Calibration: rwpfunctionality |
|---|---|---|
| File in `data/raw/` | `wpdx_enhanced.csv` | `rwpfunctionality.csv` + `rwpfunctionality_dictionary.csv` |
| Source | Water Point Data Exchange (WPdx+), Rwanda extract, downloaded from the Humanitarian Data Exchange (HDX); WPdx portal: https://data.waterpointdata.org | Götschmann et al. (2024), Zenodo, https://doi.org/10.5281/zenodo.10878634 |
| Licence | Creative Commons Attribution 4.0 (CC BY 4.0), as shown on the WPdx/HDX listing. Educational reuse allowed with attribution | CC BY 4.0 (`data/raw/LICENSE_CC-BY-4.0.md`) |
| Format | CSV, UTF-8, comma-separated, with **two header lines**: column names, then an HXL hashtag row (`#geo+lat,...`) | CSV, UTF-8 |
| Size | **6,114 records × 54 columns** (6,116 lines) | 1,793 records × 52 columns (116 Rwandan) |
| Period covered | report dates 2011-01-01 to 2022-09-03 | 2017–2020 (Rwanda: 2018–2019) |
| Date collected (downloaded) | November 2026 (committed unmodified to this repository) | November 2026 |
| One record = | **one water point** (tap stand, hand pump, kiosk...) with its most recent status survey | one water point survey |
| Personal data | None. Water points are identified by a WPdx code (Plus Code); no names, phones or IDs | None (survey instance IDs only) |

**Why the primary dataset changed from Phase 0.** The Phase 0 proposal named rwpfunctionality as primary. Phase II requires at least 500 records, and its Rwandan subset holds only 116. WPdx has 6,114 Rwandan water points with location, technology, operator and status, so it became the primary source. rwpfunctionality is kept as a **calibration source**: its median "days broken" (30) and its functionality split (74 functional, 12 partial, 30 not functional of 116) set the parameters of the simulated maintenance data (see section 4).

The raw files are never edited. All cleaning happens inside Oracle on a staging copy (`database/dml/06_clean.sql`).

## 2. Columns (WPdx, the ones the project uses)

| Raw column | Meaning |
|---|---|
| `wpdx_id` | Unique WPdx code of the water point (Open Location Code, e.g. `6G9FRVQ6+MP7`) |
| `lat_deg`, `lon_deg` | GPS position (decimal degrees, stored as text) |
| `report_date` | Date of the status survey (`YYYY-MM-DD` text) |
| `status_id` | Water available on the survey day: `Yes` / `No` / `Unknown` |
| `status_clean` | Functionality rating: `Functional` / `Functional, needs repair` / `Non-Functional` |
| `clean_adm1..4` | Province (Kinyarwanda), district, sector, cell |
| `source` | Organisation that reported the record (NGO) |
| `installer` | Organisation that built the point |
| `water_source_clean`, `water_source_category` | Water source (e.g. Protected Spring) and its category (Spring) |
| `water_tech_clean`, `water_tech_category` | Technology (e.g. Hand Pump - Afridev) and its category (Hand Pump) |
| `install_year` | Year built |
| `management_clean`, `pay_clean` | Management model, payment model |
| `assigned_population` | People served |
| `is_urban` | `True` / `False` |
| `fecal_coliform_presence` | `Present` when a test found fecal coliform |
| `notes` | Free text (often the local name of the point) |

The other 31 columns (WPdx model outputs such as `criticality`, `pressure`, distances, `prediction_*`, upload metadata) are dropped; the reason for each is in [`docs/design/normalization.md`](../docs/design/normalization.md#6-field-mapping-raw--target).

## 3. Quality check (counted before any cleaning)

Counts come from profiling the raw file (PowerShell `Import-Csv`, then confirmed in Oracle on `STG_WPDX_RAW`).

| # | Check | Count | What we will do in Phase IV |
|---|---|---|---|
| 1 | Records | 6,114 | all loaded to staging (0 rejected by SQL*Loader) |
| 2 | Duplicate `wpdx_id` | **0** | dedup step kept anyway (0 rows removed) |
| 3 | Exact duplicate rows (all columns except id) | **0** | – |
| 4 | Two points with identical coordinates | **0** | – |
| 5 | Extra header line (HXL hashtags) | **1** | SQL*Loader `SKIP=2` |
| 6 | Columns 100% empty (`scheme_id`, 7 `prediction_*`) | **8 columns** | dropped |
| 7 | Missing water source | **2,376** | kept NULL (optional FK) |
| 8 | Missing water technology | **2,656** | kept NULL (optional FK) |
| 9 | Missing install year | **2,592** | kept NULL |
| 10 | Install year before 1960 (oldest 1924) | **44** | set NULL (implausible for these schemes) |
| 11 | Install year **after** the report date | **34** | set NULL (impossible) |
| 12 | Missing population | **2,847** | kept NULL; default 150 used only for priority |
| 13 | Population = 0 | **1** | set NULL (unknown, not "nobody") |
| 14 | Missing management type | **5,895** | kept NULL |
| 15 | Water availability `Unknown` | **313** | mapped to `U` |
| 16 | Contradiction: water available (`Yes`) but rated `Non-Functional` | **968** | flagged, rating kept (WPdx rates low flow as non-functional) |
| 17 | Contradiction: no water (`No`) but rated `Functional, needs repair` | **1** | flagged, rating kept |
| 18 | Province spelling: 5 Kinyarwanda names vs English in rwpfunctionality ("Northern Province") | **5 variants** | mapped to English, both kept |
| 19 | Organisation spelling variants: `WaterAid` / `WaterAid UK` | **2 spellings, 13 rows** | merged to `WaterAid` |
| 20 | Sector names used in two districts (Kageyo, Kigoma, Mukarange) | **3 names** | sector unique per district, not globally |
| 21 | Non-ASCII en dash inside `pay_clean` ("Fees collected – metered") | **79** | replaced by `-` |
| 22 | Numbers stored as text (`lat_deg`, `lon_deg`, `install_year`, `assigned_population`) | **all 6,114 rows** | converted with `TO_NUMBER` |
| 23 | Dates stored as text (`report_date`, ISO format) | **6,114** (0 in another format) | `TO_DATE(...,'YYYY-MM-DD')` |
| 24 | Booleans as text (`is_urban` True/False, `status_id` Yes/No/Unknown) | **6,114** | mapped to `Y`/`N`, `Y`/`N`/`U` |
| 25 | Leading/trailing spaces in text fields | **0** | trim step kept (0 rows changed) |
| 26 | Coordinates outside Rwanda | **0** | CHECK constraint guards future rows |

### Status distribution (raw)

| `status_clean` | Count | % |
|---|---|---|
| Functional | 3,737 | 61.1 |
| Non-Functional | 2,136 | 34.9 |
| Functional, needs repair | 241 | 3.9 |

61% functional matches JICA (2025)'s "just under 60%" for rural piped water in Rwanda.

### Geographic coverage

5 provinces, 23 of 30 districts, 146 sectors, 371 cells. Rulindo (2,378) and Gicumbi (2,266) dominate, then Kicukiro (858) and Ruhango (308).

## 4. Simulated operational data

Neither dataset records fault reports, tickets, technicians or repairs, which the system needs. `database/dml/07_load_tables.sql` generates them and tags every row `data_origin = 'SIMULATED'`.

- **Seeded:** `DBMS_RANDOM.SEED(29005)`, so every run gives the same rows.
- **Period:** system go-live 2026-01-05 to 2026-12-10.
- **Which points:** 45% of the 2,377 points that were Non-Functional or Needed Repair get a ticket (1,069 tickets). The rest remain an unreported backlog, which is the problem the project describes.
- **Repair time:** exponential distribution with a 12-day mean, capped at 120 days. That is faster than the 30-day median in rwpfunctionality, because the system routes every fault, but it still misses the 7/14-day SLA often enough to create escalations.
- **Technicians:** about one per 300 water points in each district, at least one per district (40 in total). They have codes only, no names.
- **Reporters:** random phone numbers, stored only as SHA-256 hashes.
- **Spare parts:** 18 common tap-stand and hand-pump parts with 2026 RWF price estimates.

## 5. Sample records (raw, key fields)

| wpdx_id | report_date | status_id | status_clean | adm1 | adm2 | adm3 | adm4 | source | water_tech_clean | population |
|---|---|---|---|---|---|---|---|---|---|---|
| 6GCF8VMP+G67 | 2019-03-13 | Yes | Functional | Amajyaruguru | Rulindo | Bushoki | Nyirangarama | Water For People | Public Tapstand | – |
| 6G9FRVQ6+MP7 | 2014-09-23 | Yes | Non-Functional | Amajyepfo | Ruhango | Mbuye | Mwendo | Living Water International | Hand Pump - India Mark | 497 |
| 6GCG237M+PG2 | 2018-03-14 | Yes | Functional | Umujyi wa Kigali | Kicukiro | Gatenga | Karambo | Water For People | Hand Pump - Afridev | 3,096 |
