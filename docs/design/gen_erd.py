# =====================================================================
# Student : Kevin Bizimana | ID 29005 | Group tue
# PDB     : tue_29005_kevin_waterpoint_db
# File    : docs/design/gen_erd.py
# Purpose : Writes docs/design/erd.drawio (editable in draw.io) from the
#           LIVE schema: every column, PK/FK/UQ markers, crow's-foot
#           cardinality (optional vs mandatory from NULL-ability) and the
#           ON DELETE rule on every relationship line.
#           Export: draw.io -x -f png -s 2 -o docs/design/erd.png docs/design/erd.drawio
# Run     : $env:WP_ADMIN_PASSWORD="..."; python docs/design/gen_erd.py
# =====================================================================
import os
from collections import defaultdict
from pathlib import Path
from xml.sax.saxutils import escape

import oracledb

OUT = Path(__file__).with_name("erd.drawio")
W, ROW, HEAD = 250, 19, 28

# (x, y, header colour) - grouped by role: lookups top, core middle, transactions bottom
POS = {
    "PROVINCE": (40, 40, "#dae8fc"), "DISTRICT": (360, 40, "#dae8fc"), "SECTOR": (680, 40, "#dae8fc"),
    "ORGANIZATION": (1000, 40, "#dae8fc"), "WATER_SOURCE_TYPE": (1320, 40, "#dae8fc"), "WATER_TECH": (1640, 40, "#dae8fc"),
    "SPARE_PART": (40, 330, "#d5e8d4"), "TECHNICIAN": (360, 330, "#d5e8d4"), "WATER_POINT": (1150, 300, "#d5e8d4"),
    "INSPECTION": (1640, 420, "#fff2cc"),
    "PART_USAGE": (40, 800, "#e1d5e7"), "REPAIR_ACTIVITY": (360, 800, "#fff2cc"), "MAINT_TICKET": (800, 800, "#fff2cc"),
    "FAULT_REPORT": (1240, 800, "#fff2cc"), "ESCALATION": (800, 1190, "#fff2cc"),
    "SYSTEM_PARAMETER": (1990, 40, "#f5f5f5"), "HOLIDAYS": (1990, 210, "#f5f5f5"), "AUDIT_LOG": (1990, 360, "#f5f5f5"),
}

# fixed exit (child side) / entry (parent side) points so no line crosses a table
ROUTE = {
    "FK_DISTRICT_PROVINCE": (0, .5, 1, .5), "FK_SECTOR_DISTRICT": (0, .5, 1, .5),
    "FK_WATER_POINT_SECTOR": (0, .12, .5, 1),
    "FK_WATER_POINT_ORG_REPORTER": (.1, 0, .35, 1), "FK_WATER_POINT_ORG_INSTALLER": (.3, 0, .7, 1),
    "FK_WATER_POINT_SOURCE_TYPE": (.6, 0, .5, 1), "FK_WATER_POINT_WATER_TECH": (.85, 0, .5, 1),
    "FK_INSPECTION_WATER_POINT": (0, .25, 1, .4),
    "FK_TECHNICIAN_DISTRICT": (.5, 0, .5, 1),
    "FK_MAINT_TICKET_TECHNICIAN": (.15, 0, 1, .75), "FK_MAINT_TICKET_WATER_POINT": (.75, 0, .2, 1),
    "FK_FAULT_REPORT_WATER_POINT": (.35, 0, .6, 1), "FK_FAULT_REPORT_MAINT_TICKET": (0, .3, 1, .3),
    "FK_REPAIR_ACTIVITY_MAINT_TICKET": (1, .3, 0, .3), "FK_REPAIR_ACTIVITY_TECHNICIAN": (.5, 0, .5, 1),
    "FK_PART_USAGE_REPAIR_ACTIVITY": (1, .3, 0, .15), "FK_PART_USAGE_SPARE_PART": (.5, 0, .5, 1),
    "FK_ESCALATION_MAINT_TICKET": (.5, 0, .5, 1),
}


def main():
    conn = oracledb.connect(user="kevin_admin", password=os.environ["WP_ADMIN_PASSWORD"],
                            dsn=os.environ.get("WP_DB_DSN", "localhost:1521/tue_29005_kevin_waterpoint_db"))
    cur = conn.cursor()
    names = list(POS)
    b = ",".join(f":{i+1}" for i in range(len(names)))
    cur.execute(f"""SELECT table_name, column_name, data_type, data_length, data_precision, data_scale, nullable
                    FROM user_tab_columns WHERE table_name IN ({b}) ORDER BY table_name, column_id""", names)
    cols = defaultdict(list)
    for t, c, dt, ln, pr, sc, nl in cur:
        typ = (f"NUMBER({pr}{','+str(sc) if sc else ''})" if dt == "NUMBER" and pr else
               f"{dt}({ln})" if dt in ("VARCHAR2", "CHAR") else dt.split("(")[0])
        cols[t].append((c, typ, nl))
    cur.execute(f"""SELECT c.table_name, c.constraint_name, c.constraint_type, c.delete_rule, r.table_name, cc.column_name
                    FROM user_constraints c JOIN user_cons_columns cc ON cc.constraint_name = c.constraint_name
                    LEFT JOIN user_constraints r ON r.constraint_name = c.r_constraint_name
                    WHERE c.table_name IN ({b}) AND c.constraint_type IN ('P','U','R')""", names)
    tags, fks = defaultdict(set), []
    for t, n, ct, rule, rtab, col in cur:
        tags[(t, col)].add({"P": "PK", "U": "UQ", "R": "FK"}[ct])
        if ct == "R":
            fks.append((n, t, col, rtab, rule))

    cells = []
    add = cells.append
    add('<mxCell id="0"/><mxCell id="1" parent="0"/>')
    add(f'<mxCell id="title" value="&lt;b&gt;ERD - Rwanda Community Water Point Functionality &amp;amp; Maintenance Tracking&lt;/b&gt;'
        f'&lt;br&gt;Kevin Bizimana · 29005 · group tue · PDB tue_29005_kevin_waterpoint_db · crow\'s-foot notation · generated from the live schema" '
        f'style="text;html=1;align=left;verticalAlign=top;fontSize=15;" vertex="1" parent="1">'
        f'<mxGeometry x="40" y="-60" width="1300" height="50" as="geometry"/></mxCell>')
    for t, (x, y, colour) in POS.items():
        h = HEAD + ROW * len(cols[t])
        add(f'<mxCell id="{t}" value="{t.lower()}" style="swimlane;fontStyle=1;childLayout=stackLayout;horizontal=1;'
            f'startSize={HEAD};fillColor={colour};strokeColor=#666666;horizontalStack=0;resizeParent=1;collapsible=0;'
            f'marginBottom=0;html=1;fontSize=13;rounded=1;arcSize=4;" vertex="1" parent="1">'
            f'<mxGeometry x="{x}" y="{y}" width="{W}" height="{h}" as="geometry"/></mxCell>')
        for i, (c, typ, nl) in enumerate(cols[t]):
            k = tags.get((t, c), set())
            mark = " ".join(m for m in ("PK", "FK", "UQ") if m in k)
            label = (f"&lt;b&gt;{c.lower()}&lt;/b&gt;" if "PK" in k else c.lower())
            if nl == "N" and "PK" not in k:
                label += " *"
            value = (f'&lt;table style=&quot;width:100%;font-size:11px&quot;&gt;&lt;tr&gt;'
                     f'&lt;td style=&quot;width:30px;color:#7a5200&quot;&gt;{mark}&lt;/td&gt;&lt;td&gt;{label}&lt;/td&gt;'
                     f'&lt;td style=&quot;text-align:right;color:#777&quot;&gt;{escape(typ.lower())}&lt;/td&gt;&lt;/tr&gt;&lt;/table&gt;')
            add(f'<mxCell id="{t}.{c}" value="{value}" style="text;html=1;strokeColor=none;fillColor=none;align=left;'
                f'verticalAlign=middle;spacingLeft=2;spacingRight=4;overflow=hidden;" vertex="1" parent="{t}">'
                f'<mxGeometry y="{HEAD + i*ROW}" width="{W}" height="{ROW}" as="geometry"/></mxCell>')

    rule_colour = {"CASCADE": "#b85450", "SET NULL": "#d79b00", "NO ACTION": "#555555"}
    for n, child, col, parent, rule in fks:
        nullable = next(nl for c, _, nl in cols[child] if c == col) == "Y"
        start = "ERzeroToMany"                      # child side: a parent has zero or many children
        end = "ERzeroToOne" if nullable else "ERmandOne"
        ex, ey, nx, ny = ROUTE[n]
        add(f'<mxCell id="{n}" value="{rule}" style="edgeStyle=orthogonalEdgeStyle;rounded=1;html=1;startArrow={start};'
            f'endArrow={end};startFill=0;endFill=0;strokeColor={rule_colour[rule]};fontColor={rule_colour[rule]};'
            f'fontSize=10;labelBackgroundColor=#ffffff;strokeWidth=1.4;exitX={ex};exitY={ey};entryX={nx};entryY={ny};exitDx=0;exitDy=0;entryDx=0;entryDy=0;" edge="1" parent="1" source="{child}" target="{parent}">'
            f'<mxGeometry relative="1" as="geometry"/></mxCell>')

    legend = ("&lt;b&gt;Legend&lt;/b&gt;&lt;br&gt;PK primary key · FK foreign key · UQ unique · * NOT NULL&lt;br&gt;"
              "Crow's foot: ○&lt; zero-or-many (child) · || exactly one (FK NOT NULL) · ○| zero-or-one (FK nullable)&lt;br&gt;"
              "Line label = ON DELETE rule: &lt;font color=&quot;#b85450&quot;&gt;CASCADE&lt;/font&gt; · "
              "&lt;font color=&quot;#d79b00&quot;&gt;SET NULL&lt;/font&gt; · NO ACTION&lt;br&gt;"
              "Blue lookups · green core · yellow transactions · purple junction (M:N) · grey config/Phase VI (no FKs)")
    add(f'<mxCell id="legend" value="{legend}" style="rounded=1;whiteSpace=wrap;html=1;align=left;verticalAlign=top;'
        f'spacing=10;fillColor=#ffffff;strokeColor=#999999;fontSize=12;" vertex="1" parent="1">'
        f'<mxGeometry x="1240" y="1190" width="600" height="120" as="geometry"/></mxCell>')

    xml = ('<mxfile host="gen_erd.py"><diagram name="ERD" id="erd"><mxGraphModel dx="1600" dy="1000" grid="1" gridSize="10" '
           'guides="1" page="0" math="0" shadow="0"><root>' + "".join(cells) + '</root></mxGraphModel></diagram></mxfile>')
    OUT.write_text(xml, encoding="utf-8")
    print(f"wrote {OUT}: {len(POS)} tables, {len(fks)} relationships")


if __name__ == "__main__":
    main()
