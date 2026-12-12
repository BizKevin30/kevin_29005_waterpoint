# =====================================================================
# Student : Kevin Bizimana | ID 29005 | Group tue
# PDB     : tue_29005_kevin_waterpoint_db
# File    : docs/presentation/build_presentation.py
# Purpose : Builds the 10-slide final deck
#           docs/presentation/tue_29005_Kevin_WaterPoint_presentation.pptx
#           from the project's own diagrams, screenshots and live results.
# Run     : python docs/presentation/build_presentation.py
# =====================================================================
from pathlib import Path

from PIL import Image
from pptx import Presentation
from pptx.dml.color import RGBColor
from pptx.enum.shapes import MSO_SHAPE
from pptx.enum.text import PP_ALIGN, MSO_ANCHOR
from pptx.util import Inches, Pt

ROOT = Path(__file__).resolve().parents[2]
OUT = Path(__file__).with_name("tue_29005_Kevin_WaterPoint_presentation.pptx")

DEEP = RGBColor(0x0E, 0x3B, 0x43)     # deep water (dominant)
AQUA = RGBColor(0x1A, 0x93, 0x8F)     # clean water
MIST = RGBColor(0xE6, 0xF3, 0xF2)     # light tint for cards
AMBER = RGBColor(0xE0, 0x8E, 0x0B)    # broken / alert accent
INK = RGBColor(0x1E, 0x29, 0x2B)
GREY = RGBColor(0x5F, 0x6B, 0x6D)
WHITE = RGBColor(0xFF, 0xFF, 0xFF)
HEAD, BODY = "Cambria", "Calibri"

prs = Presentation()
prs.slide_width, prs.slide_height = Inches(13.333), Inches(7.5)
BLANK = prs.slide_layouts[6]


def bg(slide, colour):
    f = slide.background.fill
    f.solid()
    f.fore_color.rgb = colour


def text(slide, x, y, w, h, runs, size=16, colour=INK, font=BODY, bold=False, align=PP_ALIGN.LEFT,
         anchor=MSO_ANCHOR.TOP, name=None):
    """runs: str, or list of paragraphs; a paragraph is str or list of (text, {opts})."""
    tb = slide.shapes.add_textbox(Inches(x), Inches(y), Inches(w), Inches(h))
    if name:
        tb.name = name
    tf = tb.text_frame
    tf.word_wrap = True
    tf.vertical_anchor = anchor
    tf.margin_left = tf.margin_right = Inches(0.05)
    paras = runs if isinstance(runs, list) else [runs]
    for i, p in enumerate(paras):
        para = tf.paragraphs[0] if i == 0 else tf.add_paragraph()
        para.alignment = align
        para.space_after = Pt(6)
        for t, o in (p if isinstance(p, list) else [(p, {})]):
            r = para.add_run()
            r.text = t
            r.font.size = Pt(o.get("size", size))
            r.font.bold = o.get("bold", bold)
            r.font.italic = o.get("italic", False)
            r.font.name = o.get("font", font)
            r.font.color.rgb = o.get("colour", colour)
    return tb


def bullets(slide, x, y, w, h, items, size=16, colour=INK):
    tb = slide.shapes.add_textbox(Inches(x), Inches(y), Inches(w), Inches(h))
    tf = tb.text_frame
    tf.word_wrap = True
    for i, it in enumerate(items):
        p = tf.paragraphs[0] if i == 0 else tf.add_paragraph()
        p.space_after = Pt(8)
        pPr = p._p.get_or_add_pPr()
        pPr.set("marL", str(Inches(0.25)))
        pPr.set("indent", str(-Inches(0.22)))
        bu = pPr.makeelement("{http://schemas.openxmlformats.org/drawingml/2006/main}buChar", {"char": "•"})
        pPr.append(bu)
        for t, o in (it if isinstance(it, list) else [(it, {})]):
            r = p.add_run()
            r.text = t
            r.font.size = Pt(size)
            r.font.name = BODY
            r.font.bold = o.get("bold", False)
            r.font.color.rgb = o.get("colour", colour)
    return tb


def card(slide, x, y, w, h, fill=MIST, name=None):
    s = slide.shapes.add_shape(MSO_SHAPE.ROUNDED_RECTANGLE, Inches(x), Inches(y), Inches(w), Inches(h))
    s.adjustments[0] = 0.06
    s.fill.solid()
    s.fill.fore_color.rgb = fill
    s.line.fill.background()
    s.shadow.inherit = False
    if name:
        s.name = name
    return s


def badge(slide, x, y, label, fill=AQUA, d=0.55):
    c = slide.shapes.add_shape(MSO_SHAPE.OVAL, Inches(x), Inches(y), Inches(d), Inches(d))
    c.fill.solid()
    c.fill.fore_color.rgb = fill
    c.line.fill.background()
    tf = c.text_frame
    tf.margin_left = tf.margin_right = 0
    p = tf.paragraphs[0]
    p.alignment = PP_ALIGN.CENTER
    r = p.add_run()
    r.text = label
    r.font.size = Pt(16)
    r.font.bold = True
    r.font.name = BODY
    r.font.color.rgb = WHITE
    tf.vertical_anchor = MSO_ANCHOR.MIDDLE


def picture(slide, path, x, y, max_w, max_h, alt):
    w, h = Image.open(path).size
    scale = min(max_w / w, max_h / h)
    pw, ph = w * scale, h * scale
    pic = slide.shapes.add_picture(str(path), Inches(x + (max_w - pw) / 2), Inches(y + (max_h - ph) / 2), Inches(pw), Inches(ph))
    pic.line.color.rgb = RGBColor(0xC8, 0xD3, 0xD4)
    pic.line.width = Pt(0.75)
    pic._element.nvPicPr.cNvPr.set("descr", alt)
    return pic


def title(slide, t, sub=None):
    text(slide, 0.6, 0.4, 12.1, 0.8, t, size=36, font=HEAD, bold=True, colour=DEEP, name="Title")
    if sub:
        text(slide, 0.6, 1.15, 12.1, 0.45, sub, size=16, colour=GREY, name="Subtitle")


def footer(slide, n, dark=False):
    c = WHITE if dark else GREY
    text(slide, 0.6, 7.0, 9, 0.3, "Kevin Bizimana · 29005 · group tue · tue_29005_kevin_waterpoint_db", size=10, colour=c)
    text(slide, 11.9, 7.0, 0.8, 0.3, str(n), size=10, colour=c, align=PP_ALIGN.RIGHT)


def new(dark=False):
    s = prs.slides.add_slide(BLANK)
    bg(s, DEEP if dark else WHITE)
    return s


# crop the top of the dashboard (KPIs + charts) for slide 8
dash_src = ROOT / "innovation/screenshots/01_dashboard.png"
dash = ROOT / "docs/presentation/_dashboard_top.png"
Image.open(dash_src).crop((90, 80, 1310, 830)).save(dash)
audit = ROOT / "docs/presentation/_audit_top.png"   # first rows of the audit log, big enough to read
Image.open(ROOT / "screenshots/phase6_06_audit_log.png").crop((0, 30, 700, 450)).save(audit)

# ---------------------------------------------------------------- 1 Title
s = new(dark=True)
text(s, 0.8, 1.5, 11.5, 0.5, "INSY 8311 · Database Development with PL/SQL · Final capstone", size=16, colour=RGBColor(0x9F, 0xD8, 0xD3))
text(s, 0.8, 2.05, 11.5, 1.9, "Rwanda Community Water Point Functionality and Maintenance Tracking System",
     size=40, font=HEAD, bold=True, colour=WHITE)
text(s, 0.8, 4.25, 11.5, 1.6, [
    [("Kevin Bizimana", {"bold": True, "size": 22}), ("   ·   Student ID 29005   ·   Group tue", {"size": 20})],
    "Instructor: Eric Maniraguha   ·   AUCA, 2026–2027 Semester I",
    [("PDB ", {}), ("tue_29005_kevin_waterpoint_db", {"bold": True})],
    "github.com/BizKevin30/kevin_29005_waterpoint"], size=18, colour=WHITE)
s.notes_slide.notes_text_frame.text = (
    "Introduce myself and the project. One sentence: when a village water point breaks, this system turns a phone call "
    "into a tracked, prioritised repair and measures how long people were without water.")

# ---------------------------------------------------------------- 2 Problem
s = new()
title(s, "Broken water points stay broken for weeks", "Who it affects: rural families who walk further for unsafe water; district officers who cannot see the backlog")
stats = [("< 60%", "of rural piped water facilities operational", "JICA, 2025"),
         ("30 days", "median time a surveyed point had been broken", "rwpfunctionality, 2024"),
         ("30 of 116", "Rwandan points in the survey not functional, 12 more only partly", "Götschmann et al., 2024")]
for i, (big, lab, src) in enumerate(stats):
    x = 0.6 + i * 4.1
    card(s, x, 1.95, 3.8, 2.6)
    text(s, x + 0.3, 2.15, 3.3, 1.1, big, size=48, font=HEAD, bold=True, colour=AMBER)
    text(s, x + 0.3, 3.25, 3.3, 0.85, lab, size=16)
    text(s, x + 0.3, 4.05, 3.3, 0.35, src, size=11, colour=GREY)
text(s, 0.6, 4.95, 5.6, 0.45, "Why it happens", size=20, font=HEAD, bold=True, colour=DEEP)
bullets(s, 0.6, 5.45, 5.8, 1.5, ["Faults reported informally, by word of mouth", "Downtime never measured, so never managed"])
text(s, 6.9, 4.95, 5.8, 0.45, "Why it matters", size=20, font=HEAD, bold=True, colour=DEEP)
bullets(s, 6.9, 5.45, 5.8, 1.5, ["Nobody knows which breakdown leaves the most people without water",
                                 "Repairs are done first-come, not by impact"])
footer(s, 2)
s.notes_slide.notes_text_frame.text = "Use the three numbers. Emphasise: the problem is not only broken pumps but the missing information."

# ---------------------------------------------------------------- 3 Solution
s = new()
title(s, "From a phone report to a confirmed repair", "An Oracle database where PL/SQL owns every rule; any channel can feed it")
objs = [("1", "Normalised store", "6,114 real water points, inspections, tickets, repairs and parts in 3NF"),
        ("2", "Report from any phone", "USSD, SMS or an offline-first app; codes validated, duplicates blocked"),
        ("3", "Fix what matters first", "priority = people served × days down × reports; fair technician assignment"),
        ("4", "Never forgotten", "nightly escalation past the deadline; day rule and full audit trail"),
        ("5", "See the backlog", "functionality %, downtime and overdue tickets by district")]
for i, (n, h, d) in enumerate(objs):
    col, row = i % 3, i // 3
    x = 0.6 + col * 4.1 + (2.05 if row == 1 else 0)
    y = 1.95 + row * 2.45
    card(s, x, y, 3.8, 2.15)
    badge(s, x + 0.3, y + 0.3, n)
    text(s, x + 1.0, y + 0.3, 2.65, 0.6, h, size=18, bold=True, colour=DEEP, anchor=MSO_ANCHOR.MIDDLE)
    text(s, x + 0.3, y + 1.0, 3.3, 1.05, d, size=15)
footer(s, 3)
s.notes_slide.notes_text_frame.text = "Main objective + the five specific objectives. Say clearly: the app has no rules, Oracle has them."

# ---------------------------------------------------------------- 4 Data and design
s = new()
title(s, "Real open data in a 3NF design", "WPdx Rwanda: 6,114 water points × 54 columns, CC BY 4.0, loaded unchanged and cleaned in Oracle")
picture(s, ROOT / "docs/design/erd.png", 4.6, 1.75, 8.15, 5.15, "ERD of 18 tables in crow's foot notation")
items = [[("Source: ", {"bold": True}), ("WPdx+ Rwanda; rwpfunctionality only to calibrate", {})],
         [("Quality: ", {"bold": True}), ("968 contradictions flagged, 78 bad years nulled, every step counted", {})],
         [("16 tables: ", {"bold": True}), ("lookups, water_point, inspection, maint_ticket, fault_report, repair_activity, part_usage (M:N)", {})],
         [("184 named constraints, ", {"bold": True}), ("CASCADE / SET NULL / NO ACTION chosen per relationship", {})],
         [("Simulated ", {"bold": True}), ("tickets and repairs, seed 29005, tagged SIMULATED", {})]]
bullets(s, 0.6, 1.85, 3.8, 5.0, items, size=15)
footer(s, 4)
s.notes_slide.notes_text_frame.text = ("Point to water_point in the centre, tickets below. Explain one delete rule: inspection CASCADE, "
                                      "ticket→technician SET NULL (ticket returns to the queue). Data dictionary is generated from the live schema.")

# ---------------------------------------------------------------- 5 Business process
s = new()
title(s, "Business process: fault to restored water", "Five swimlanes, BPMN in draw.io; every data step marked C / R / U / D")
picture(s, ROOT / "docs/business_process/business_process_diagram.png", 0.6, 1.75, 12.1, 4.0, "BPMN swimlane diagram of the fault reporting and repair process")
steps = [("Report", "community, USSD / SMS / app"), ("Validate", "platform: code, duplicate, priority"),
         ("Assign", "district WASH officer"), ("Repair + flow test", "field technician"), ("Confirm / escalate", "community · WASAC manager")]
for i, (h, d) in enumerate(steps):
    x = 0.6 + i * 2.45
    badge(s, x, 6.0, str(i + 1), d=0.45)
    text(s, x + 0.5, 5.92, 1.9, 0.35, h, size=14, bold=True, colour=DEEP)
    text(s, x + 0.5, 6.25, 1.9, 0.6, d, size=12, colour=GREY)
footer(s, 5)
s.notes_slide.notes_text_frame.text = "Walk the happy path left to right, then the escalation loop. Published link is in the README."

# ---------------------------------------------------------------- 6 PL/SQL approach
s = new()
title(s, "PL/SQL owns every rule", "One package for the process, small functions for the calculations, 56 / 56 tests passed")
rows = [("pkg_waterpoint_maint.register_fault", "report → ticket: validate code, block duplicates in 24 h, link confirmations, priority + SLA"),
        ("assign_technician  (explicit cursor)", "least-loaded technician of the district within the workload limit"),
        ("record_repair  (SAVEPOINT)", "labour, parts out of stock, flow test; a short part undoes the whole step"),
        ("close_ticket", "community confirms → downtime stored, point back to FUNCTIONAL"),
        ("fn_priority_score · fn_sla_due_date", "what to fix first · 7 or 14-day deadline"),
        ("prc_escalate_overdue_tickets  (BULK COLLECT / FORALL)", "nightly escalation level 1 → 3, re-score open tickets"),
        ("5 window-function analyses", "worst districts (RANK), seasonal trend (LAG), people restored (SUM OVER)")]
tbl = s.shapes.add_table(len(rows) + 1, 2, Inches(0.6), Inches(1.85), Inches(12.1), Inches(4.9)).table
tbl.columns[0].width = Inches(5.0)
tbl.columns[1].width = Inches(7.1)
for c, h in enumerate(("Object", "Task it solves")):
    cell = tbl.cell(0, c)
    cell.text = h
    cell.fill.solid()
    cell.fill.fore_color.rgb = DEEP
for r, (a, b) in enumerate(rows, 1):
    for c, v in enumerate((a, b)):
        cell = tbl.cell(r, c)
        cell.text = v
        cell.fill.solid()
        cell.fill.fore_color.rgb = MIST if r % 2 else WHITE
for r in range(len(rows) + 1):
    for c in range(2):
        for p in tbl.cell(r, c).text_frame.paragraphs:
            for run in p.runs:
                run.font.size = Pt(14)
                run.font.name = BODY
                run.font.bold = (r == 0) or (c == 0)
                run.font.color.rgb = WHITE if r == 0 else (DEEP if c == 0 else INK)
footer(s, 6)
s.notes_slide.notes_text_frame.text = ("Every variable uses %TYPE; settings come from SYSTEM_PARAMETER; named exceptions ORA-20001..20006. "
                                      "COMMIT is in the caller, not the package. Live: run register_fault and fn_priority_score.")

# ---------------------------------------------------------------- 7 Security
s = new()
title(s, "Triggers, security and auditing", "Rule: no INSERT / UPDATE / DELETE on weekdays or public holidays of the upcoming month")
picture(s, audit, 6.95, 1.8, 5.75, 4.0, "Audit log rows: denied weekday attempts and allowed weekend attempts with user and time")
text(s, 6.95, 5.6, 5.75, 0.9, "AUDIT_LOG on the PDB: denied attempts are kept although their change was rolled back "
     "(6 DENIED, 8 ALLOWED in the test run).", size=13, colour=GREY)
quads = [("Rule enforced", "8 simple triggers + 1 compound trigger; clear ORA-20100 message; holiday beats weekend"),
         ("Every attempt audited", "autonomous transaction: a denied row survives the rollback, with the real session user"),
         ("Least privilege", "roles only; nobody has table DML; the app account can only EXECUTE the package"),
         ("SQL injection blocked", "bind variables, sort whitelist, DBMS_ASSERT, escaped LIKE: ' OR '1'='1 → 0 rows")]
for i, (h, d) in enumerate(quads):
    y = 1.8 + i * 1.28
    card(s, 0.6, y, 6.05, 1.13)
    text(s, 0.85, y + 0.1, 5.6, 0.4, h, size=17, bold=True, colour=DEEP)
    text(s, 0.85, y + 0.48, 5.6, 0.62, d, size=14)
footer(s, 7)
s.notes_slide.notes_text_frame.text = ("Live: today is a weekday → run an INSERT, show ORA-20100, then SELECT from audit_log. "
                                      "Then connect as wp_intruder (ORA-00942) and run the search with ' OR '1'='1. TKPROF: binds 20x faster.")

# ---------------------------------------------------------------- 8 Innovation
s = new()
title(s, "Innovation: report from any phone, online or offline", "Flask 3.1 + python-oracledb (thin) as wp_app · USSD · SMS · offline queue · nightly DBMS_SCHEDULER job")
picture(s, dash, 0.6, 1.75, 7.6, 4.7, "Live dashboard from the Oracle views")
text(s, 8.55, 1.8, 4.2, 0.45, "Live demo", size=22, font=HEAD, bold=True, colour=AMBER)
demo = ["Dashboard reads the views live",
        "Dial *384*29005# in the simulator: code → fault → ticket",
        "On a weekday the report is denied by the Oracle trigger, and the DENIED row shows user WP_APP",
        "Officer: assign → record repair → community confirms",
        "Search with ' OR '1'='1 returns nothing"]
bullets(s, 8.55, 2.35, 4.2, 3.8, demo, size=15)
text(s, 8.55, 6.15, 4.2, 0.5, "http://127.0.0.1:5000", size=16, bold=True, colour=DEEP)
footer(s, 8)
s.notes_slide.notes_text_frame.text = ("Switch to the browser. Business rules stay in PL/SQL: the app cannot bypass the weekday rule. "
                                      "Password from an environment variable, never in GitHub.")

# ---------------------------------------------------------------- 9 Results and pipeline
s = new()
title(s, "Results and data pipeline", "From one CSV to decisions a district officer can act on")
picture(s, ROOT / "docs/pipeline/data_pipeline.png", 0.6, 1.7, 12.1, 3.55, "Data pipeline diagram, stages 1 to 8")
res = [("77.1%", "water points functional (live)"), ("631,607", "people with water restored (simulated history)"),
       ("56 / 56", "PL/SQL tests passed"), ("20×", "faster with binds vs literals (TKPROF)")]
for i, (big, lab) in enumerate(res):
    x = 0.6 + i * 3.08
    card(s, x, 5.45, 2.85, 1.4)
    text(s, x + 0.2, 5.5, 2.5, 0.7, big, size=30, font=HEAD, bold=True, colour=AQUA)
    text(s, x + 0.2, 6.15, 2.5, 0.65, lab, size=13)
footer(s, 9)
s.notes_slide.notes_text_frame.text = "Follow the numbered stages 1 to 8. End on the results row."

# ---------------------------------------------------------------- 10 Conclusion
s = new(dark=True)
text(s, 0.6, 0.4, 12.1, 0.8, "Conclusion and future work", size=36, font=HEAD, bold=True, colour=WHITE)
text(s, 0.6, 1.4, 5.8, 0.45, "Challenges → how I solved them", size=20, font=HEAD, bold=True, colour=RGBColor(0x9F, 0xD8, 0xD3))
bullets(s, 0.6, 1.95, 5.9, 4.6, [
    "Only 116 Rwandan rows → switched to WPdx (6,114), kept the survey to calibrate",
    "Messy CSV (HXL header, contradictions) → staging as text, logged cleaning",
    "No open repair data → seeded simulation, tagged SIMULATED",
    "Testing a weekday rule on any day → audited, admin-only test clock",
    "Mutating table in a row trigger → compound trigger"], size=15, colour=WHITE)
text(s, 6.95, 1.4, 5.8, 0.45, "Next", size=20, font=HEAD, bold=True, colour=RGBColor(0x9F, 0xD8, 0xD3))
bullets(s, 6.95, 1.95, 5.8, 4.6, [
    "Real Africa's Talking gateway and a one-sector pilot",
    "Real WASAC ticket data to re-tune priorities",
    "Breakdown prediction for preventive maintenance",
    "SMS alerts to officers and reporters",
    "Map of broken points from stored GPS"], size=15, colour=WHITE)
text(s, 0.6, 6.25, 12.1, 0.5, "Thank you. Questions?", size=22, font=HEAD, bold=True, colour=AMBER)
footer(s, 10, dark=True)
s.notes_slide.notes_text_frame.text = "Keep it short; invite questions on any part of the code."

prs.save(OUT)
dash.unlink()
audit.unlink()
print("wrote", OUT)
