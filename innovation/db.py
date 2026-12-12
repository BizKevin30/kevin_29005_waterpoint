# =====================================================================
# Student : Kevin Bizimana | ID 29005 | Group tue
# Project : Rwanda Community Water Point Functionality and Maintenance Tracking System
# PDB     : tue_29005_kevin_waterpoint_db
# File    : innovation/db.py
# Purpose : Oracle connection pool for the Flask app (python-oracledb thin mode,
#           no Oracle Client needed). Connects as the least-privilege account
#           WP_APP, which may only EXECUTE the PL/SQL API and SELECT views: it
#           has no INSERT/UPDATE/DELETE on any table, so the weekday/holiday
#           triggers and the audit log can never be bypassed from the app.
#           Credentials come from environment variables, never from the code.
# =====================================================================
import os
import re

import oracledb

DSN = os.environ.get("WP_DB_DSN", "localhost:1521/tue_29005_kevin_waterpoint_db")
USER = os.environ.get("WP_DB_USER", "wp_app")
PASSWORD = os.environ.get("WP_DB_PASSWORD")          # required, see README / .env.example
SCHEMA = "KEVIN_ADMIN"                                 # owner of the tables and PL/SQL

_pool = None


def _init_session(conn, _requested_tag):
    """Runs once per new pooled session: resolve names in the owner's schema and tag the module."""
    with conn.cursor() as cur:
        cur.execute(f"ALTER SESSION SET CURRENT_SCHEMA = {SCHEMA}")
    conn.module = "waterpoint-flask"


def pool():
    global _pool
    if _pool is None:
        if not PASSWORD:
            raise RuntimeError("Set WP_DB_PASSWORD (password of the wp_app account) before starting the app.")
        _pool = oracledb.create_pool(user=USER, password=PASSWORD, dsn=DSN,
                                     min=1, max=4, increment=1, session_callback=_init_session)
    return _pool


def query(sql, params=None):
    """SELECT helper: always uses bind variables (params), never string formatting."""
    with pool().acquire() as conn, conn.cursor() as cur:
        cur.execute(sql, params or {})
        cols = [d[0].lower() for d in cur.description]
        return [dict(zip(cols, row)) for row in cur.fetchall()]


def friendly_error(exc):
    """Turn an Oracle error into the message our PL/SQL wrote for the user.

    Our procedures raise ORA-20001..20199 with a readable text; we show only that
    line (no stack). Anything else becomes a generic message (details stay in logs).
    """
    err = exc.args[0] if exc.args else None
    text = getattr(err, "message", str(exc))
    m = re.search(r"ORA-(20\d{3}): (.*?)(?:\nORA-|\Z)", text, re.S)
    if m:
        code = int(m.group(1))
        return code, m.group(2).strip()
    return None, "The database could not complete the request. Please try again or contact the district officer."
