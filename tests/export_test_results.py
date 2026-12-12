# Kevin Bizimana | 29005 | group tue | tue_29005_kevin_waterpoint_db
# tests/export_test_results.py - writes tests/phase5_test_results.md from the TEST_RESULT table
# (filled by tests/phase5_01_function_tests.sql and phase5_02_procedure_tests.sql).
# Run: $env:WP_ADMIN_PASSWORD="..."; python tests/export_test_results.py
import os
from pathlib import Path
import oracledb

conn = oracledb.connect(user="kevin_admin", password=os.environ["WP_ADMIN_PASSWORD"],
                        dsn=os.environ.get("WP_DB_DSN", "localhost:1521/tue_29005_kevin_waterpoint_db"))
cur = conn.cursor()
cur.execute("""SELECT test_id, object_name, case_type, description, expected, actual, verdict,
                      TO_CHAR(run_at, 'YYYY-MM-DD HH24:MI:SS') FROM test_result ORDER BY test_id""")
rows = cur.fetchall()
cell = lambda v: (str(v) if v is not None else "").replace("|", "\\|").replace("\n", " ")
passed = sum(1 for r in rows if r[6] == "PASS")
L = ["# Phase V test results", "",
     "**Student:** Kevin Bizimana · **ID:** 29005 · **Group:** tue · **PDB:** `tue_29005_kevin_waterpoint_db`", "",
     f"Exported from the `TEST_RESULT` table by `tests/export_test_results.py`. Run at {rows[0][7]} to {rows[-1][7]}.", "",
     f"**Result: {passed} / {len(rows)} PASS.** Cases per object cover NORMAL input, EDGE values, INVALID input "
     "(the expected Oracle error is the expected result) and TXN (transaction behaviour: savepoint, rollback, commit).", "",
     "A test PASSES when the actual result starts with the expected text. Each result is written by `prc_log_test`, "
     "an autonomous transaction, so it survives the ROLLBACK at the end of a test script.", "",
     "| # | Object | Type | What is tested | Expected | Actual | Verdict |", "|---|---|---|---|---|---|---|"]
for r in rows:
    L.append("| " + " | ".join(cell(v) for v in r[:6]) + f" | {'✅' if r[6] == 'PASS' else '❌'} {r[6]} |")
L += ["", "## Summary by object", "", "| Object | Cases | Pass |", "|---|---:|---:|"]
by = {}
for r in rows:
    by.setdefault(r[1], [0, 0]); by[r[1]][0] += 1; by[r[1]][1] += r[6] == "PASS"
for k, (n, p) in by.items():
    L.append(f"| `{k}` | {n} | {p} |")
Path(__file__).with_name("phase5_test_results.md").write_text("\n".join(L) + "\n", encoding="utf-8")
print(passed, len(rows))
