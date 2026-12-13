# =====================================================================
# Student : Kevin Bizimana | ID 29005 | Group tue
# Project : Rwanda Community Water Point Functionality and Maintenance Tracking System
# PDB     : tue_29005_kevin_waterpoint_db
# File    : docs/build_phase4_evidence.py
# Purpose : Runs read-only queries on the live PDB and renders each result as
#           an evidence image screenshots/phase4_*.png (database build, tables,
#           constraints, indexes and views, cleaning, sample data, validation).
#           Each image shows the PDB name, the user, the time and the query.
# Run     : $env:WP_ADMIN_PASSWORD="..."; python docs/build_phase4_evidence.py
# =====================================================================
import datetime as dt
import html
import os
import subprocess
from pathlib import Path

import oracledb

ROOT = Path(__file__).resolve().parents[1]
SHOTS = ROOT / "screenshots"
EDGE = r"C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe"
DSN = os.environ.get("WP_DB_DSN", "localhost:1521/tue_29005_kevin_waterpoint_db")

EVIDENCE = [
    ("phase4_01_pdb_tablespaces", "PDB, admin user, tablespaces and ARCHIVELOG", [
        "SELECT SYS_CONTEXT('USERENV','CON_NAME') AS pdb, USER AS admin_user, log_mode FROM v$database",
        "SELECT tablespace_name, contents, status, ROUND(SUM(bytes)/1048576) AS size_mb FROM ("
        " SELECT t.tablespace_name, t.contents, t.status, d.bytes FROM dba_tablespaces t JOIN dba_data_files d ON d.tablespace_name = t.tablespace_name"
        " UNION ALL SELECT t.tablespace_name, t.contents, t.status, f.bytes FROM dba_tablespaces t JOIN dba_temp_files f ON f.tablespace_name = t.tablespace_name)"
        " WHERE tablespace_name LIKE 'WATERPOINT%' GROUP BY tablespace_name, contents, status ORDER BY 1",
        "SELECT username, default_tablespace, temporary_tablespace, account_status FROM dba_users WHERE username = 'KEVIN_ADMIN'",
    ]),
    ("phase4_02_tables_row_counts", "Tables, their tablespace and row counts", [
        "SELECT table_name, tablespace_name, TO_NUMBER(EXTRACTVALUE(XMLTYPE(DBMS_XMLGEN.GETXML("
        "'SELECT COUNT(*) c FROM \"' || table_name || '\"')), '/ROWSET/ROW/C')) AS row_count"
        " FROM user_tables WHERE table_name NOT LIKE 'STG%' ORDER BY row_count DESC, table_name",
    ]),
    ("phase4_03_constraints", "Named table constraints all ENABLED and VALIDATED (view constraints are never validated: views hold no rows); delete rule of every foreign key", [
        "SELECT CASE constraint_type WHEN 'P' THEN 'PRIMARY KEY' WHEN 'U' THEN 'UNIQUE' WHEN 'R' THEN 'FOREIGN KEY'"
        " WHEN 'C' THEN 'CHECK / NOT NULL' WHEN 'V' THEN 'VIEW CHECK OPTION' WHEN 'O' THEN 'VIEW READ ONLY' END"
        " AS constraint_type, status, validated, COUNT(*) AS how_many"
        " FROM user_constraints WHERE table_name NOT LIKE 'STG%' AND table_name NOT LIKE 'BIN$%' AND constraint_name NOT LIKE 'SYS%'"
        " GROUP BY constraint_type, status, validated ORDER BY 1",
        "SELECT c.table_name AS child_table, c.constraint_name, p.table_name AS parent_table, c.delete_rule"
        " FROM user_constraints c JOIN user_constraints p ON p.constraint_name = c.r_constraint_name"
        " WHERE c.constraint_type = 'R' ORDER BY c.delete_rule, c.table_name",
    ]),
    ("phase4_04_indexes_views", "Indexes (tablespace WATERPOINT_IDX) and views", [
        "SELECT tablespace_name, uniqueness, COUNT(*) AS indexes FROM user_indexes WHERE table_name NOT LIKE 'STG%'"
        " AND index_type <> 'LOB' GROUP BY tablespace_name, uniqueness ORDER BY 1, 2",
        "SELECT index_name, table_name, tablespace_name FROM user_indexes WHERE uniqueness = 'NONUNIQUE'"
        " AND table_name NOT LIKE 'STG%' ORDER BY table_name, index_name",
        "SELECT view_name FROM user_views ORDER BY view_name",
    ]),
    ("phase4_05_cleaning_log", "Data cleaning: every step logged with the number of rows it changed", [
        "SELECT step_no, step_name, rows_affected FROM cleaning_log ORDER BY step_no",
    ]),
    ("phase4_06_sample_data", "Sample data: cleaned, loaded water points (view VW_WATER_POINT_DETAILS)", [
        "SELECT wpdx_code, district, sector, technology, population_served, current_status, last_status_date"
        " FROM vw_water_point_details ORDER BY wpdx_code FETCH FIRST 15 ROWS ONLY",
        "SELECT province, district, total_points, functional, needs_repair, non_functional, functionality_pct FROM vw_district_functionality"
        " ORDER BY functionality_pct FETCH FIRST 8 ROWS ONLY",
    ]),
    ("phase4_07_validation", "Validation: raw rows = staged rows = loaded points; real vs simulated rows", [
        "SELECT (SELECT COUNT(*) FROM stg_wpdx_raw) AS raw_rows_loaded, (SELECT COUNT(*) FROM stg_wpdx_clean) AS clean_rows,"
        " (SELECT COUNT(*) FROM water_point) AS water_points FROM dual",
        "SELECT 'WATER_POINT' AS table_name, data_origin, COUNT(*) AS rows_ FROM water_point GROUP BY data_origin"
        " UNION ALL SELECT 'INSPECTION', data_origin, COUNT(*) FROM inspection GROUP BY data_origin"
        " UNION ALL SELECT 'MAINT_TICKET', data_origin, COUNT(*) FROM maint_ticket GROUP BY data_origin"
        " UNION ALL SELECT 'FAULT_REPORT', data_origin, COUNT(*) FROM fault_report GROUP BY data_origin ORDER BY 1, 2",
        "SELECT COUNT(*) AS orphan_water_points FROM water_point w WHERE NOT EXISTS (SELECT 1 FROM sector s WHERE s.sector_id = w.sector_id)",
    ]),
]


def table_text(cur, sql):
    cur.execute(sql)
    cols = [d[0] for d in cur.description]
    rows = [["" if v is None else (v.strftime("%Y-%m-%d") if isinstance(v, dt.datetime) else str(v)) for v in r]
            for r in cur.fetchall()]
    w = [max([len(c)] + [len(r[i]) for r in rows]) for i, c in enumerate(cols)]
    w = [min(x, 72) for x in w]
    fmt = lambda vals: "  ".join(v[:w[i]].ljust(w[i]) for i, v in enumerate(vals)).rstrip()
    out = [fmt(cols), "  ".join("-" * x for x in w)] + [fmt(r) for r in rows]
    out.append(f"\n{len(rows)} row{'s' if len(rows) != 1 else ''} selected.")
    return "\n".join(out)


def pretty_sql(sql):
    for kw in (" FROM ", " WHERE ", " GROUP BY ", " ORDER BY ", " UNION ALL ", " JOIN "):
        sql = sql.replace(kw, "\n " + kw.strip() + " ")
    return "SQL> " + sql.replace("\n", "\n     ") + ";"


def render(name, title, body, stamp):
    page = f"""<!DOCTYPE html><html><head><meta charset="utf-8"><style>
    body{{margin:0;background:#1e1e1e;font:13px/1.35 Consolas,monospace;color:#d4d4d4}}
    .bar{{background:#333;color:#ccc;padding:7px 12px;font:12px system-ui,sans-serif;display:flex;justify-content:space-between}}
    .bar b{{color:#fff}} pre{{margin:0;padding:12px 14px;white-space:pre}} .q{{color:#4fc1ff}}
    </style></head><body><div class="bar"><span><b>{html.escape(title)}</b></span>
    <span>kevin_admin @ tue_29005_kevin_waterpoint_db · live query · {stamp}</span></div><pre>{body}</pre></body></html>"""
    tmp = SHOTS / f"_{name}.html"
    tmp.write_text(page, encoding="utf-8")
    height = 44 + 18 * (body.count("\n") + 1)
    subprocess.run([EDGE, "--headless=new", "--disable-gpu", "--hide-scrollbars", f"--window-size=1240,{height}",
                    f"--screenshot={SHOTS / (name + '.png')}", tmp.as_uri()], capture_output=True, timeout=90)
    tmp.unlink()


def main():
    conn = oracledb.connect(user="kevin_admin", password=os.environ["WP_ADMIN_PASSWORD"], dsn=DSN)
    cur = conn.cursor()
    cur.execute("SELECT TO_CHAR(SYSDATE, 'Dy DD-Mon-YYYY HH24:MI') FROM dual")
    stamp = cur.fetchone()[0]
    for name, title, queries in EVIDENCE:
        parts = []
        for sql in queries:
            parts.append(f'<span class="q">{html.escape(pretty_sql(sql))}</span>\n\n{html.escape(table_text(cur, sql))}')
        render(name, title, "\n\n".join(parts), stamp)
        print("wrote", f"screenshots/{name}.png")
    conn.close()


if __name__ == "__main__":
    main()
