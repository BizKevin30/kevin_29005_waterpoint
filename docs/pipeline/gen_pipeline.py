# Kevin Bizimana | 29005 | group tue | tue_29005_kevin_waterpoint_db
# docs/pipeline/gen_pipeline.py - writes data_pipeline.drawio (open and edit in draw.io), then:
#   draw.io -x -f png -s 1.5 -o docs/pipeline/data_pipeline.png docs/pipeline/data_pipeline.drawio
from xml.sax.saxutils import escape as e
from pathlib import Path

S = lambda n, t: f'<font color="#1757ac"><b>{n} · {t}</b></font><br>'
nodes = [  # id, x, y, w, h, fill, label
 ("src", 40, 110, 220, 120, "#f5f5f5", S(1, "Data source") + "<b>WPDX Rwanda</b> (CC BY 4.0)<br>data/raw/wpdx_enhanced.csv<br>6,114 rows × 54 columns<br>+ rwpfunctionality for calibration"),
 ("qc", 40, 300, 220, 150, "#fff2cc", S(2, "Quality check & design") + "dataset_card.md: 968 'water but<br>non-functional', 78 bad years,<br>2,848 no population …<br>UNF → 1NF → 2NF → 3NF<br>ERD (16 tables) · data_dictionary.md"),
 ("db", 330, 300, 230, 150, "#dae8fc", S(3, "Database") + "PDB tue_29005_kevin_waterpoint_db<br>admin kevin_admin<br>waterpoint_data / _idx / _temp<br>ARCHIVELOG on"),
 ("ldr", 330, 110, 230, 120, "#dae8fc", S(4, "Cleaning & loading") + "SQL*Loader → STG_WPDX_RAW (text)<br>06_clean.sql → STG_WPDX_CLEAN<br>+ CLEANING_LOG (row counts)<br>07_load: lookups → water_point"),
 ("sim", 630, 110, 220, 120, "#e1d5e7", "<b>Simulated operations</b><br>DBMS_RANDOM.SEED(29005)<br>tickets, reports, repairs, parts<br>calibrated: median 30 days broken<br>data_origin = 'SIMULATED'"),
 ("tbl", 630, 300, 220, 150, "#d5e8d4", "<b>3NF tables</b><br>6,114 water points · 7,090 inspections<br>1,069 tickets · 1,943 reports<br>1,060 repairs · 1,537 part lines<br>184 named constraints"),
 ("pl", 920, 300, 230, 150, "#d5e8d4", S(5, "Business logic") + "pkg_waterpoint_maint (cursor,<br>savepoint, 6 exceptions)<br>6 functions · 3 procedures<br>BULK COLLECT / FORALL<br>5 window-function analyses"),
 ("sec", 920, 500, 230, 140, "#f8cecc", S(6, "Rules, security, audit") + "weekday / holiday triggers<br>(8 simple + 1 compound)<br>AUDIT_LOG (autonomous)<br>roles · binds vs injection"),
 ("job", 630, 520, 220, 100, "#e1d5e7", "<b>DBMS_SCHEDULER</b><br>WP_NIGHTLY_ESCALATION<br>02:00 Africa/Kigali"),
 ("app", 1220, 300, 230, 150, "#fff2cc", S(7, "Innovation") + "Flask (python-oracledb thin)<br>as wp_app: EXECUTE + SELECT only<br>USSD · SMS · offline web form<br>officer screen · search"),
 ("ch", 1220, 110, 230, 120, "#f5f5f5", "<b>Community</b><br>dials *384*29005#<br>or sends WP &lt;code&gt; &lt;fault&gt;"),
 ("out", 1520, 300, 230, 150, "#f5f5f5", S(8, "Final results") + "dashboard: 77.1% functional,<br>open / overdue tickets, trend<br>priority list per district<br>631,607 people restored<br>escalations · audit reports"),
]
# (source, target, label, exit/entry points) - fixed points keep lines off the boxes
edges = [("src", "qc", "profile", ""), ("src", "ldr", "load", ""), ("qc", "db", "design", ""), ("db", "ldr", "", ""),
         ("ldr", "tbl", "", "exitX=1;exitY=0.85;entryX=0;entryY=0.2;"),
         ("sim", "tbl", "", "exitX=0.5;exitY=1;entryX=0.5;entryY=0;"), ("tbl", "pl", "", "exitX=1;exitY=0.5;entryX=0;entryY=0.4;"),
         ("pl", "sec", "every DML", "exitX=0.5;exitY=1;entryX=0.5;entryY=0;"),
         ("job", "pl", "nightly", "exitX=1;exitY=0.3;entryX=0;entryY=0.85;"),
         ("ch", "app", "report", ""), ("app", "pl", "EXECUTE", "exitX=0;exitY=0.5;entryX=1;entryY=0.5;"),
         ("app", "out", "SELECT views", "exitX=1;exitY=0.5;entryX=0;entryY=0.5;")]
c = ['<mxCell id="0"/><mxCell id="1" parent="0"/>',
     '<mxCell id="t" value="&lt;b&gt;Data pipeline: raw data to decisions&lt;/b&gt; · Kevin Bizimana · 29005 · group tue · tue_29005_kevin_waterpoint_db" '
     'style="text;html=1;fontSize=17;align=left" vertex="1" parent="1"><mxGeometry x="40" y="40" width="1200" height="30" as="geometry"/></mxCell>']
for i, x, y, w, h, f, l in nodes:
    c.append(f'<mxCell id="{i}" value="{e(l, {chr(34): '&quot;'})}" style="rounded=1;whiteSpace=wrap;html=1;fillColor={f};strokeColor=#666666;fontSize=12;arcSize=6;" '
             f'vertex="1" parent="1"><mxGeometry x="{x}" y="{y}" width="{w}" height="{h}" as="geometry"/></mxCell>')
for k, (a, b, l, pts) in enumerate(edges):
    c.append(f'<mxCell id="e{k}" value="{e(l, {chr(34): '&quot;'})}" style="edgeStyle=orthogonalEdgeStyle;rounded=1;html=1;endArrow=block;endFill=1;strokeColor=#555555;'
             f'strokeWidth=1.5;fontSize=10;labelBackgroundColor=#ffffff;{pts}" edge="1" parent="1" source="{a}" target="{b}"><mxGeometry relative="1" as="geometry"/></mxCell>')
Path(__file__).with_name("data_pipeline.drawio").write_text(
    '<mxfile><diagram name="Pipeline" id="p"><mxGraphModel page="0" grid="1"><root>' + "".join(c) + '</root></mxGraphModel></diagram></mxfile>', encoding="utf-8")
