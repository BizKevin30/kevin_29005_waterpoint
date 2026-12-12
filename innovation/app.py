# =====================================================================
# Student : Kevin Bizimana | ID 29005 | Group tue
# Project : Rwanda Community Water Point Functionality and Maintenance Tracking System
# PDB     : tue_29005_kevin_waterpoint_db
# File    : innovation/app.py
# Purpose : Phase VII innovation - offline-first, multi-channel fault reporting
#           (User interface + Smart automation).
#             /            live dashboard (KPIs, district functionality, trend, open tickets)
#             /report      web/app form; queues reports offline and syncs later
#             /api/report  JSON endpoint used by the offline queue
#             /ussd        USSD callback (Africa's Talking request format)
#             /sms         inbound SMS callback  ("WP <code> <fault>")
#             /simulator   local USSD/SMS phone simulator for the live demo
#             /search      water point search (injection-safe PL/SQL procedure)
#             /officer     district officer: assign / repair / confirm tickets
#           Every change calls pkg_waterpoint_maint in Oracle. The app holds NO
#           business rules: validation, duplicates, priority, SLA, the weekday /
#           holiday restriction and auditing all happen in PL/SQL and triggers.
# Run     : see innovation/README.md
# =====================================================================
from datetime import datetime

import oracledb
from flask import Flask, jsonify, redirect, render_template, request, url_for, flash

import db

app = Flask(__name__)
app.secret_key = __import__("os").environ.get("WP_FLASK_SECRET", "dev-only-change-me")

FAULTS = [
    ("NO_WATER", "No water"), ("LEAK", "Leak"), ("BROKEN_TAP", "Broken tap"),
    ("PUMP_FAILURE", "Pump failure"), ("PIPE_BURST", "Pipe burst"),
    ("WATER_QUALITY", "Dirty / bad water"), ("LOW_FLOW", "Low flow"), ("OTHER", "Other"),
]
FAULT_LABEL = dict(FAULTS)


# --------------------------------------------------------------------- PL/SQL calls
def register_fault(code, channel, category, phone, description=None):
    """Calls pkg_waterpoint_maint.register_fault and commits (the caller owns the transaction)."""
    with db.pool().acquire() as conn, conn.cursor() as cur:
        ref = cur.var(str)
        outcome = cur.var(str)
        cur.callproc("pkg_waterpoint_maint.register_fault",
                     [code, channel, category, phone, description, ref, outcome])
        conn.commit()
        return ref.getvalue(), outcome.getvalue()


def call_and_commit(proc, args):
    with db.pool().acquire() as conn, conn.cursor() as cur:
        cur.callproc(proc, args)
        conn.commit()
        return [a.getvalue() if hasattr(a, "getvalue") else a for a in args]


# --------------------------------------------------------------------- dashboard
@app.route("/")
def dashboard():
    with db.pool().acquire() as conn, conn.cursor() as cur:
        national = cur.callfunc("fn_functionality_rate", float, [None])
    districts = db.query("""SELECT district, total_points, functional, needs_repair, non_functional,
                                   functionality_pct, people_affected
                            FROM vw_district_functionality ORDER BY functionality_pct DESC""")
    months = db.query("""SELECT TO_CHAR(month,'YYYY-MM') month, tickets_opened, tickets_closed,
                                sla_breaches, avg_downtime_days
                         FROM vw_monthly_ticket_summary ORDER BY month""")
    tickets = db.query("""SELECT ticket_ref, status, fault_category, priority_score, days_open,
                                 is_overdue, wpdx_code, district, sector, technician, population_served
                          FROM vw_open_tickets ORDER BY priority_score DESC FETCH FIRST 15 ROWS ONLY""")
    kpi = db.query("""SELECT COUNT(*) open_tickets,
                             SUM(CASE WHEN is_overdue = 'Y' THEN 1 ELSE 0 END) overdue
                      FROM vw_open_tickets""")[0]
    people = sum(d["people_affected"] or 0 for d in districts)
    return render_template("dashboard.html", national=national, districts=districts, months=months,
                           tickets=tickets, kpi=kpi, people=people, fault_label=FAULT_LABEL,
                           now=datetime.now())


# --------------------------------------------------------------------- web / app report
@app.route("/report", methods=["GET", "POST"])
def report():
    result = None
    if request.method == "POST":
        f = request.form
        try:
            ref, outcome = register_fault(f.get("code", ""), "APP", f.get("category", ""),
                                          f.get("phone", ""), f.get("description") or None)
            result = {"ok": True, "ref": ref, "outcome": outcome}
        except oracledb.DatabaseError as e:
            code, msg = db.friendly_error(e)
            result = {"ok": False, "code": code, "message": msg}
    return render_template("report.html", faults=FAULTS, result=result)


@app.route("/api/report", methods=["POST"])
def api_report():
    """Used by static/offline.js to sync reports that were queued while offline."""
    data = request.get_json(force=True, silent=True) or {}
    try:
        ref, outcome = register_fault(data.get("code", ""), "APP", data.get("category", ""),
                                      data.get("phone", ""), data.get("description") or None)
        return jsonify(ok=True, ref=ref, outcome=outcome)
    except oracledb.DatabaseError as e:
        code, msg = db.friendly_error(e)
        # 20100 = restriction rule: keep it queued and retry later; other errors are final
        return jsonify(ok=False, code=code, message=msg, retry=(code == 20100)), 422


# --------------------------------------------------------------------- USSD (Africa's Talking format)
@app.route("/ussd", methods=["POST"])
def ussd():
    """Africa's Talking posts sessionId, serviceCode, phoneNumber, text ("1*CODE*2").
    The reply starts with CON (menu continues) or END (session ends)."""
    phone = request.values.get("phoneNumber", "")
    steps = [s for s in request.values.get("text", "").split("*")] if request.values.get("text") else []

    def reply(s):
        return app.response_class(s, mimetype="text/plain")

    if not steps:
        return reply("CON Water point service\n1. Report a broken water point\n2. Check my ticket")
    if steps[0] == "1":
        if len(steps) == 1:
            return reply("CON Enter the water point code painted on the tap stand:")
        code = steps[1].strip()
        with db.pool().acquire() as conn, conn.cursor() as cur:
            valid = cur.callfunc("fn_is_valid_wp_code", str, [code])
        if valid != "Y":
            return reply("END Code " + code[:15] + " was not found. Check the code and dial again.")
        if len(steps) == 2:
            menu = "\n".join(f"{i}. {label}" for i, (_, label) in enumerate(FAULTS, 1))
            return reply("CON What is wrong?\n" + menu)
        try:
            category = FAULTS[int(steps[2]) - 1][0]
        except (ValueError, IndexError):
            return reply("END Invalid choice. Please dial again.")
        try:
            ref, outcome = register_fault(code, "USSD", category, phone)
            if outcome == "LINKED":
                return reply(f"END Thank you. This fault is already reported (ticket {ref}). Your report was added.")
            return reply(f"END Thank you. Ticket {ref} created. A technician will be assigned.")
        except oracledb.DatabaseError as e:
            return reply("END " + db.friendly_error(e)[1][:150])
    if steps[0] == "2":
        if len(steps) == 1:
            return reply("CON Enter your ticket number (e.g. WP-2026-010001):")
        rows = db.query("SELECT status, technician, days_open FROM vw_open_tickets WHERE ticket_ref = :r",
                        {"r": steps[1].strip().upper()})
        if rows:
            r = rows[0]
            tech = f", technician {r['technician']}" if r["technician"] else ""
            return reply(f"END Ticket {steps[1].upper()}: {r['status']}{tech}, open {r['days_open']} days.")
        return reply("END Ticket not open: it is closed or the number is wrong.")
    return reply("END Invalid choice.")


# --------------------------------------------------------------------- SMS
@app.route("/sms", methods=["POST"])
def sms():
    """Inbound SMS: 'WP <code> <fault>' e.g. 'WP 6GCF8VMP+G67 LEAK'. Returns the reply text."""
    phone = request.values.get("from", "")
    parts = request.values.get("text", "").split()
    if len(parts) < 3 or parts[0].upper() != "WP":
        return app.response_class("Send: WP <water point code> <NO_WATER|LEAK|BROKEN_TAP|...>", mimetype="text/plain")
    try:
        ref, outcome = register_fault(parts[1], "SMS", parts[2].upper(), phone, " ".join(parts[3:]) or None)
        msg = f"Ticket {ref} ({'added to existing report' if outcome == 'LINKED' else 'new'}). Thank you."
    except oracledb.DatabaseError as e:
        msg = db.friendly_error(e)[1]
    return app.response_class(msg, mimetype="text/plain")


@app.route("/simulator")
def simulator():
    sample = db.query("SELECT wpdx_code FROM vw_water_point_details WHERE current_status = 'FUNCTIONAL' "
                      "AND district = 'Rulindo' FETCH FIRST 3 ROWS ONLY")
    return render_template("simulator.html", sample=[s["wpdx_code"] for s in sample])


# --------------------------------------------------------------------- search (safe dynamic SQL in PL/SQL)
@app.route("/search")
def search():
    args = request.args
    rows, error = [], None
    if args:
        try:
            with db.pool().acquire() as conn, conn.cursor() as cur:
                rc = cur.var(oracledb.DB_TYPE_CURSOR)
                cur.callproc("prc_search_water_points",
                             [args.get("district") or None, args.get("status") or None,
                              args.get("code") or None, args.get("sort") or "CODE", rc])
                out = rc.getvalue()
                cols = [d[0].lower() for d in out.description]
                rows = [dict(zip(cols, r)) for r in out.fetchall()]
        except oracledb.DatabaseError as e:
            error = db.friendly_error(e)[1]
    districts = [d["district"] for d in db.query("SELECT district FROM vw_district_functionality ORDER BY district")]
    return render_template("search.html", rows=rows, error=error, args=args, districts=districts)


# --------------------------------------------------------------------- officer actions
@app.route("/officer")
def officer():
    tickets = db.query("""SELECT ticket_id, ticket_ref, status, fault_category, priority_score, days_open,
                                 is_overdue, wpdx_code, district, technician
                          FROM vw_open_tickets ORDER BY priority_score DESC FETCH FIRST 25 ROWS ONLY""")
    return render_template("officer.html", tickets=tickets, fault_label=FAULT_LABEL)


@app.route("/officer/<int:ticket_id>/<action>", methods=["POST"])
def officer_action(ticket_id, action):
    try:
        with db.pool().acquire() as conn, conn.cursor() as cur:
            if action == "assign":
                staff, jobs = cur.var(str), cur.var(int)
                cur.callproc("pkg_waterpoint_maint.assign_technician", [ticket_id, staff, jobs])
                msg = f"Assigned to {staff.getvalue()} (now {jobs.getvalue()} open jobs)."
            elif action == "repair":
                rid, cost = cur.var(int), cur.var(float)
                cur.callproc("pkg_waterpoint_maint.record_repair",
                             [ticket_id, request.form.get("work") or "Repair done", float(request.form.get("hours") or 2),
                              request.form.get("flow") or "PASS", request.form.get("parts") or None, rid, cost])
                msg = f"Repair {rid.getvalue()} recorded, cost {cost.getvalue():,.0f} RWF."
            elif action == "confirm":
                down = cur.var(float)
                cur.callproc("pkg_waterpoint_maint.close_ticket", [ticket_id, request.form.get("ok", "Y"), down])
                msg = f"Community confirmation saved. Downtime {down.getvalue()} days."
            else:
                return redirect(url_for("officer"))
            conn.commit()
            flash(msg, "ok")
    except oracledb.DatabaseError as e:
        flash(db.friendly_error(e)[1], "error")
    return redirect(url_for("officer"))


@app.template_filter("chip")
def chip(status):
    return {"OPEN": "serious", "ASSIGNED": "warning", "IN_PROGRESS": "warning",
            "RESOLVED": "good", "CLOSED": "good", "FUNCTIONAL": "good",
            "NEEDS_REPAIR": "warning", "NON_FUNCTIONAL": "critical"}.get(status, "neutral")


if __name__ == "__main__":
    app.run(host="127.0.0.1", port=5000, debug=False)
