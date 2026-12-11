# Data

## Primary dataset: rwpfunctionality

- **Citation:** Götschmann, M., Murray, A. L., Stone, G., Yang, A. R., Lawrence, N. F., Matthews, H., Kayser, G. L., & Schöbitz, L. (2024). *rwpfunctionality* (Version 0.0.1) [Data set]. Zenodo. https://doi.org/10.5281/zenodo.10878634
- **Source repository:** https://github.com/openwashdata/rwpfunctionality
- **Licence:** CC BY 4.0, which allows educational reuse with attribution (see `raw/LICENSE_CC-BY-4.0.md`)
- **Size:** 1,793 records × 52 variables. Nine countries, collected 2017–2020.
- **Personal data:** none. Records use survey instance IDs and community codes, not names or phone numbers.

| File | Content |
|------|---------|
| `raw/rwpfunctionality.csv` | Full original dataset (unchanged) |
| `raw/rwpfunctionality_dictionary.csv` | Variable names, types and descriptions |
| `processed/rwanda_water_points.csv` | Rwanda subset: 116 records (Rulindo 79, Gicumbi 37), 2018–2019 |

### Rwanda subset at a glance

| Status | Count |
|--------|-------|
| Functional | 74 |
| Partially functional | 12 |
| Abandoned or not functional | 30 |

Most of these points are public tap stands (110 of 116). Together they serve about 46,306 people. Among points that recorded a breakdown, the median time broken was 30 days.

### Sample records

| instance_wp | district | sector | type | managed by | people served | status | date |
|---|---|---|---|---|---|---|---|
| 648761247 | Gicumbi | Bukure | Public tap / standpipe | Water committee | 250 | Functional | 2019-05-29 |
| A6324335652372480 | Rulindo | Masoro | Public tap / standpipe | Water committee | 400 | Functional | 2018-05-30 |
| A6257848283561980 | Rulindo | Shyorongi | Public tap / standpipe | Vendor | 90 | Partially functional | 2018-05-30 |

## Supplementary data

- **WPdx Rwanda** (about 8,590 water points): https://data.waterpointdata.org. Download a CSV filtered to `clean_country_name = Rwanda` to extend coverage in Phase II.
- **Simulated operational data:** technicians, tickets, repairs and spare parts will be generated in Phase II from the observed breakdown rates and labelled `SIMULATED`.
