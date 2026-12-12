-- =====================================================================
-- Student   : Kevin Bizimana
-- Student ID: 29005
-- Group     : tue
-- Project   : Rwanda Community Water Point Functionality and
--             Maintenance Tracking System
-- PDB       : tue_29005_kevin_waterpoint_db
-- File      : database/ddl/04_views.sql
-- Purpose   : Phase IV Task 6 - reporting, summary and protected views.
-- Run as    : kevin_admin @ tue_29005_kevin_waterpoint_db
-- =====================================================================
SET ECHO ON
WHENEVER SQLERROR EXIT SQL.SQLCODE

-- 1. REPORTING VIEW: one readable row per water point (7 tables joined).
--    Used by the dashboard and by officers who should not write joins.
CREATE OR REPLACE VIEW vw_water_point_details AS
SELECT wp.wp_id,
       wp.wpdx_code,
       p.province_name_en           AS province,
       d.district_name              AS district,
       s.sector_name                AS sector,
       wp.cell_name                 AS cell,
       wp.latitude, wp.longitude,
       st.source_name               AS water_source,
       t.tech_name                  AS technology,
       t.tech_category,
       o.org_name                   AS reporting_org,
       wp.install_year,
       wp.population_served,
       wp.is_urban,
       wp.current_status,
       wp.last_status_date
FROM   water_point wp
JOIN   sector   s  ON s.sector_id   = wp.sector_id
JOIN   district d  ON d.district_id = s.district_id
JOIN   province p  ON p.province_id = d.province_id
JOIN   organization o ON o.org_id   = wp.reporting_org_id
LEFT JOIN water_source_type st ON st.source_type_id = wp.source_type_id
LEFT JOIN water_tech        t  ON t.tech_id         = wp.tech_id;

-- 2. SUMMARY VIEW (GROUP BY): functionality rate and people affected per
--    district - the KPI district officers and WASAC plan with.
CREATE OR REPLACE VIEW vw_district_functionality AS
SELECT p.province_name_en AS province,
       d.district_id,
       d.district_name    AS district,
       COUNT(*)                                                     AS total_points,
       SUM(CASE WHEN wp.current_status = 'FUNCTIONAL'     THEN 1 ELSE 0 END) AS functional,
       SUM(CASE WHEN wp.current_status = 'NEEDS_REPAIR'   THEN 1 ELSE 0 END) AS needs_repair,
       SUM(CASE WHEN wp.current_status = 'NON_FUNCTIONAL' THEN 1 ELSE 0 END) AS non_functional,
       ROUND(100 * SUM(CASE WHEN wp.current_status = 'FUNCTIONAL' THEN 1 ELSE 0 END) / COUNT(*), 1) AS functionality_pct,
       SUM(CASE WHEN wp.current_status <> 'FUNCTIONAL' THEN NVL(wp.population_served,0) ELSE 0 END) AS people_affected
FROM   water_point wp
JOIN   sector   s ON s.sector_id   = wp.sector_id
JOIN   district d ON d.district_id = s.district_id
JOIN   province p ON p.province_id = d.province_id
GROUP  BY p.province_name_en, d.district_id, d.district_name;

-- 3. SUMMARY VIEW (GROUP BY month): tickets opened/closed and SLA breaches per month.
CREATE OR REPLACE VIEW vw_monthly_ticket_summary AS
SELECT TRUNC(opened_at,'MM')                                    AS month,
       COUNT(*)                                                 AS tickets_opened,
       SUM(CASE WHEN status = 'CLOSED' THEN 1 ELSE 0 END)       AS tickets_closed,
       SUM(CASE WHEN NVL(closed_at, SYSDATE) > sla_due_at AND status <> 'REJECTED' THEN 1 ELSE 0 END) AS sla_breaches,
       ROUND(AVG(downtime_days),1)                              AS avg_downtime_days
FROM   maint_ticket
GROUP  BY TRUNC(opened_at,'MM');

-- 4. PROTECTED VIEW - WITH READ ONLY.
--    Open tickets (incl. RESOLVED, awaiting the community's confirmation)
--    for the dashboard and the Flask app. READ ONLY because
--    nobody may change a ticket through a view: every change must go
--    through the PL/SQL procedures, where rules, triggers and the audit
--    log apply. (WITH CHECK OPTION would still allow updates.)
CREATE OR REPLACE VIEW vw_open_tickets AS
SELECT mt.ticket_id, mt.ticket_ref, mt.status, mt.fault_category, mt.priority_score,
       mt.opened_at, mt.sla_due_at,
       ROUND(SYSDATE - mt.opened_at, 1)                    AS days_open,
       CASE WHEN SYSDATE > mt.sla_due_at THEN 'Y' ELSE 'N' END AS is_overdue,
       wp.wpdx_code, d.district_name AS district, s.sector_name AS sector,
       wp.population_served,
       te.staff_code AS technician
FROM   maint_ticket mt
JOIN   water_point wp ON wp.wp_id = mt.wp_id
JOIN   sector   s     ON s.sector_id = wp.sector_id
JOIN   district d     ON d.district_id = s.district_id
LEFT JOIN technician te ON te.technician_id = mt.technician_id
WHERE  mt.status IN ('OPEN','ASSIGNED','IN_PROGRESS','RESOLVED')   -- RESOLVED = waiting for community confirmation
WITH READ ONLY CONSTRAINT ro_vw_open_tickets;

-- 5. PROTECTED VIEW - WITH CHECK OPTION.
--    Stock clerks maintain spare parts that are below reorder level; the
--    CHECK OPTION stops an update that would push a row out of the view
--    (e.g. setting reorder_level to a negative or stock above the level
--    through this "low stock" screen is rejected with ORA-01402).
CREATE OR REPLACE VIEW vw_low_stock_parts AS
SELECT part_id, part_code, part_name, stock_qty, reorder_level
FROM   spare_part
WHERE  stock_qty <= reorder_level
WITH CHECK OPTION CONSTRAINT ck_vw_low_stock_parts;

COLUMN view_name FORMAT A28
SELECT view_name, read_only FROM user_views ORDER BY view_name;
