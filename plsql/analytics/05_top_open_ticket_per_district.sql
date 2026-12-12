-- =====================================================================
-- Student   : Kevin Bizimana
-- Student ID: 29005
-- Group     : tue
-- Project   : Rwanda Community Water Point Functionality and
--             Maintenance Tracking System
-- PDB       : tue_29005_kevin_waterpoint_db
-- File      : plsql/analytics/05_top_open_ticket_per_district.sql
-- Purpose   : Window-function analysis. ROW_NUMBER (top-N per group) + share of total with SUM() OVER (PARTITION BY)
-- =====================================================================
SET LINESIZE 200 PAGESIZE 100 FEEDBACK ON
-- BUSINESS QUESTION: What is the single most urgent open repair in each
-- district right now, and what share of all people waiting does each
-- district hold?
-- DECISION: the morning dispatch list for district officers; districts
-- with a large share of people waiting get escalation priority.
COLUMN district FORMAT A12
COLUMN wpdx_code FORMAT A14
SELECT district, ticket_ref, wpdx_code, priority_score, days_open, people_waiting,
       ROUND(100 * district_share, 1) AS district_share_pct
FROM (
  SELECT o.district, o.ticket_ref, o.wpdx_code, o.priority_score, o.days_open,
         NVL(o.population_served, 150) AS people_waiting,
         ROW_NUMBER() OVER (PARTITION BY o.district ORDER BY o.priority_score DESC) AS rn,
         SUM(NVL(o.population_served, 150)) OVER (PARTITION BY o.district)
           / SUM(NVL(o.population_served, 150)) OVER ()         AS district_share
  FROM   vw_open_tickets o
)
WHERE  rn = 1
ORDER  BY priority_score DESC;
