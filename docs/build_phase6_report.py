# =====================================================================
# Student : Kevin Bizimana | ID 29005 | Group tue
# PDB     : tue_29005_kevin_waterpoint_db
# File    : docs/build_phase6_report.py
# Purpose : 1) renders evidence images screenshots/phase6_*.png from the
#              captured SQL*Plus outputs (screenshots/output_*.txt) and the
#              TKPROF files, each labelled with its source file;
#           2) builds docs/phase6_report.html and prints it to
#              docs/phase6_report.pdf with Microsoft Edge (headless).
# Run     : python docs/build_phase6_report.py   (after the Phase VI tests and trace ran)
# =====================================================================
import html
import re
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SHOTS = ROOT / "screenshots"
EDGE = r"C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe"


def text(path):
    return (ROOT / path).read_text(encoding="utf-8-sig", errors="replace").replace("\t", "    ")


def between(src, start, end=None):
    s = src.index(start)
    e = src.index(end, s + len(start)) if end else len(src)
    lines = [ln.rstrip() for ln in src[s:e].splitlines() if ln.strip()]
    return "\n".join(ln[:150] for ln in lines)


def tk_block(path, header):
    c = text(path).splitlines()
    i = next(n for n, ln in enumerate(c) if ln.startswith(header))
    return "\n".join(c[i:i + 11])


def render(name, title, source, body):
    page = f"""<!DOCTYPE html><html><head><meta charset="utf-8"><style>
    body{{margin:0;background:#1e1e1e;font:13px/1.35 Consolas,monospace;color:#d4d4d4}}
    .bar{{background:#333;color:#ccc;padding:7px 12px;font:12px system-ui,sans-serif;display:flex;justify-content:space-between}}
    .bar b{{color:#fff}} pre{{margin:0;padding:12px 14px;white-space:pre}}
    .den{{color:#f48771}} .ok{{color:#89d185}} .hd{{color:#4fc1ff}}
    </style></head><body><div class="bar"><span><b>{html.escape(title)}</b></span>
    <span>kevin_admin @ tue_29005_kevin_waterpoint_db · source: {html.escape(source)}</span></div><pre>{body}</pre></body></html>"""
    body_lines = body.count("\n") + 1
    tmp = SHOTS / f"_{name}.html"
    tmp.write_text(page, encoding="utf-8")
    height = 44 + 18 * body_lines
    subprocess.run([EDGE, "--headless=new", "--disable-gpu", "--hide-scrollbars", f"--window-size=1180,{height}",
                    f"--screenshot={SHOTS / (name + '.png')}", tmp.as_uri()], capture_output=True, timeout=60)
    tmp.unlink()
    return f"screenshots/{name}.png"


def colour(s):
    s = html.escape(s)
    s = re.sub(r"(ORA-20\d{3}:[^\n]*|DENIED[^\n]*)", r'<span class="den">\1</span>', s)
    s = re.sub(r"(ALLOWED[^\n]*|\d+ rows? (created|updated|deleted)\.|NEW_TICKET[^\n]*)", r'<span class="ok">\1</span>', s)
    s = re.sub(r"(=====[^\n]*)", r'<span class="hd">\1</span>', s)
    return s


def main():
    rule = text("screenshots/output_phase6_01_rule_tests.txt")
    acc = text("screenshots/output_phase6_02_access_and_injection_tests.txt")
    job = text("screenshots/output_scheduler_job.txt")
    src1, src2 = "output_phase6_01_rule_tests.txt", "output_phase6_02_access_and_injection_tests.txt"
    ev = {}
    ev["unit"] = render("phase6_01_unit_tests", "fn_check_restriction unit cases (NULL = allowed)", src1,
                        colour(between(rule, "PDB", "===== 1.")))
    ev["weekday"] = render("phase6_02_weekday_denied", "Real clock (Friday) and test clock Wednesday: INSERT / UPDATE / DELETE denied",
                           src1, colour(between(rule, "===== 1.", "===== 3.")))
    ev["weekend"] = render("phase6_03_weekend_allowed", "Saturday: INSERT allowed (and the full process works)", src1,
                           colour(between(rule, "===== 3.", "===== 4.")))
    ev["holiday"] = render("phase6_04_holiday_denied", "Public holiday on a Saturday (Boxing Day): denied", src1,
                           colour(between(rule, "===== 4.", "===== 5.")))
    ev["compound"] = render("phase6_05_compound_trigger", "Compound trigger: workload limit checked once per statement", src1,
                            colour(between(rule, "===== 5.", "===== 6.")))
    ev["audit"] = render("phase6_06_audit_log", "Audit log: every attempt with user, time, table, operation, result", src1,
                         colour(between(rule, "===== 6.")))
    ev["access"] = render("phase6_07_access_control", "Access control: intruder, viewer, officer, auditor", src2,
                          colour(between(acc, "A. ACCESS CONTROL", "B. SQL INJECTION")))
    ev["inject"] = render("phase6_08_sql_injection", "SQL injection attempts", src2, colour(between(acc, "B. SQL INJECTION")))
    tk = ("T1_BULK  - one set-based UPDATE with a bind variable (300 rows)\n" +
          tk_block("trace/tkprof_T1_bulk.txt", "UPDATE MAINT_TICKET SET PRIORITY_SCORE") + "\n\n" +
          tk_block("trace/tkprof_T1_bulk.txt", "OVERALL TOTALS FOR ALL RECURSIVE") + "\n\n" +
          "T2_ROWBYROW - 300 UPDATEs built as strings with literals (EXECUTE IMMEDIATE)\n" +
          tk_block("trace/tkprof_T2_rowbyrow.txt", "OVERALL TOTALS FOR ALL RECURSIVE"))
    ev["tkprof"] = render("phase6_09_tkprof_comparison", "TKPROF: T1 bulk vs T2 row-by-row", "trace/tkprof_T1_bulk.txt, trace/tkprof_T2_rowbyrow.txt",
                          html.escape(tk))
    ev["job"] = render("phase6_10_scheduler_job_audited", "Background job: allowed on a weekday, still audited", "output_scheduler_job.txt",
                       colour(between(job, "JOB_NAME")))

    report = (ROOT / "docs" / "phase6_report_body.html").read_text(encoding="utf-8")
    for k, v in ev.items():
        report = report.replace("{{" + k + "}}", f'<img src="../{v}" alt="{k} evidence">')
    out_html = ROOT / "docs" / "phase6_report.html"
    out_html.write_text(report, encoding="utf-8")
    subprocess.run([EDGE, "--headless=new", "--disable-gpu", "--no-pdf-header-footer",
                    f"--print-to-pdf={ROOT / 'docs' / 'phase6_report.pdf'}", out_html.as_uri()], capture_output=True, timeout=120)
    print("evidence:", ", ".join(ev.values()))


if __name__ == "__main__":
    main()
