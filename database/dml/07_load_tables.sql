-- =====================================================================
-- Student   : Kevin Bizimana
-- Student ID: 29005
-- Group     : tue
-- Project   : Rwanda Community Water Point Functionality and
--             Maintenance Tracking System
-- PDB       : tue_29005_kevin_waterpoint_db
-- File      : database/dml/07_load_tables.sql
-- Purpose   : Phase IV Task 9 - move cleaned staging data into the 3NF
--             tables (parents first, then children), then generate the
--             operational data the dataset does not contain.
-- Run as    : kevin_admin @ tue_29005_kevin_waterpoint_db
-- =====================================================================
-- PART A (REAL DATA, data_origin = 'WPDX'): province, district, sector,
--   water_source_type, water_tech, organization, water_point, inspection.
-- PART B (SIMULATED, data_origin = 'SIMULATED'): technicians, spare
--   parts, fault reports, tickets, repairs, part usage, escalations for
--   calendar year 2026 (system "go-live" 2026-01-05). No real people:
--   technicians have codes only, reporter phones are random and stored
--   only as SHA-256 hashes. DBMS_RANDOM.SEED(29005) makes every run
--   produce exactly the same rows. Repair times are calibrated on the
--   rwpfunctionality survey (median 30 days broken without a system;
--   the simulated system targets 7-14 day SLAs).
-- =====================================================================
SET ECHO ON
SET SERVEROUTPUT ON
WHENEVER SQLERROR EXIT SQL.SQLCODE

-- ---------------------------------------------------------------- A0
INSERT INTO system_parameter (param_name, param_value, description) VALUES
  ('SLA_DAYS_NON_FUNCTIONAL', '7',  'Repair deadline (days) when the point gives no water');
INSERT INTO system_parameter (param_name, param_value, description) VALUES
  ('SLA_DAYS_NEEDS_REPAIR',   '14', 'Repair deadline (days) when the point works but needs repair');
INSERT INTO system_parameter (param_name, param_value, description) VALUES
  ('DUPLICATE_WINDOW_HOURS',  '24', 'A second report for the same point within this window is linked, not a new ticket');
INSERT INTO system_parameter (param_name, param_value, description) VALUES
  ('DEFAULT_POPULATION',      '150','People assumed served when the survey did not record it');
INSERT INTO system_parameter (param_name, param_value, description) VALUES
  ('ESCALATION_L2_DAYS',      '7',  'Days overdue before escalation level 2 (WASAC manager)');
INSERT INTO system_parameter (param_name, param_value, description) VALUES
  ('ESCALATION_L3_DAYS',      '21', 'Days overdue before escalation level 3 (district executive)');
INSERT INTO system_parameter (param_name, param_value, description) VALUES
  ('LABOUR_RATE_RWF',         '3000','Technician labour cost per hour (RWF)');
INSERT INTO system_parameter (param_name, param_value, description) VALUES
  ('ARCHIVE_AFTER_MONTHS',    '12', 'Closed tickets older than this are archived by the nightly job');

-- ---------------------------------------------------------------- A1 parents
INSERT INTO province (province_name, province_name_en)
SELECT DISTINCT clean_adm1, province_en FROM stg_wpdx_clean;

INSERT INTO district (district_name, province_id)
SELECT DISTINCT c.clean_adm2, p.province_id
FROM   stg_wpdx_clean c JOIN province p ON p.province_name = c.clean_adm1;

INSERT INTO sector (sector_name, district_id)
SELECT DISTINCT c.clean_adm3, d.district_id
FROM   stg_wpdx_clean c JOIN district d ON d.district_name = c.clean_adm2;

INSERT INTO water_source_type (source_name, source_category)
SELECT DISTINCT water_source_clean, NVL(water_source_category, 'Other')
FROM   stg_wpdx_clean WHERE water_source_clean IS NOT NULL;

INSERT INTO water_tech (tech_name, tech_category)
SELECT DISTINCT water_tech_clean, NVL(water_tech_category, 'Other')
FROM   stg_wpdx_clean WHERE water_tech_clean IS NOT NULL;

INSERT INTO organization (org_name, org_type)
SELECT org, 'NGO' FROM (
  SELECT reporting_org AS org FROM stg_wpdx_clean
  UNION
  SELECT installer FROM stg_wpdx_clean WHERE installer IS NOT NULL);

-- ---------------------------------------------------------------- A2 water points
INSERT INTO water_point (wpdx_code, sector_id, cell_name, latitude, longitude,
                         source_type_id, tech_id, reporting_org_id, installer_org_id,
                         install_year, management_type, pay_type, population_served,
                         is_urban, current_status, last_status_date, data_origin)
SELECT c.wpdx_id, s.sector_id, c.clean_adm4,
       ROUND(TO_NUMBER(c.lat_deg), 6), ROUND(TO_NUMBER(c.lon_deg), 6),
       st.source_type_id, t.tech_id, o.org_id, oi.org_id,
       TO_NUMBER(c.install_year), c.management_clean, c.pay_clean,
       TO_NUMBER(c.assigned_population),
       c.is_urban, c.status_code, TO_DATE(c.report_date, 'YYYY-MM-DD'), 'WPDX'
FROM   stg_wpdx_clean c
JOIN   district d ON d.district_name = c.clean_adm2
JOIN   sector   s ON s.sector_name   = c.clean_adm3 AND s.district_id = d.district_id
JOIN   organization o ON o.org_name  = c.reporting_org
LEFT JOIN organization oi ON oi.org_name = c.installer
LEFT JOIN water_source_type st ON st.source_name = c.water_source_clean
LEFT JOIN water_tech        t  ON t.tech_name    = c.water_tech_clean;

-- ---------------------------------------------------------------- A3 inspections (one survey row per raw record)
INSERT INTO inspection (wp_id, inspection_date, inspection_type, water_available,
                        functionality_status, fecal_coliform, notes, data_origin)
SELECT wp.wp_id, TO_DATE(c.report_date, 'YYYY-MM-DD'), 'SURVEY', c.water_available,
       c.status_code, c.fecal_coliform_presence, SUBSTR(c.notes, 1, 200), 'WPDX'
FROM   stg_wpdx_clean c
JOIN   water_point wp ON wp.wpdx_code = c.wpdx_id;

COMMIT;

-- ---------------------------------------------------------------- B1 technicians
DECLARE
  v_n NUMBER;
BEGIN
  DBMS_RANDOM.SEED(29005);
  FOR d IN (SELECT d.district_id, d.district_name, COUNT(wp.wp_id) AS points
            FROM district d
            JOIN sector s ON s.district_id = d.district_id
            JOIN water_point wp ON wp.sector_id = s.sector_id
            GROUP BY d.district_id, d.district_name ORDER BY d.district_name) LOOP
    v_n := GREATEST(1, LEAST(8, CEIL(d.points / 300)));       -- ~1 technician per 300 points
    FOR i IN 1 .. v_n LOOP
      INSERT INTO technician (staff_code, display_name, district_id, skill_level,
                              phone_hash, max_open_jobs, is_active, hire_date)
      VALUES ('TEC-' || UPPER(SUBSTR(d.district_name, 1, 3) || SUBSTR(d.district_name, -2)) || '-' || LPAD(i, 2, '0'),
              'Technician ' || UPPER(SUBSTR(d.district_name, 1, 3) || SUBSTR(d.district_name, -2)) || '-' || LPAD(i, 2, '0'),
              d.district_id,
              CASE WHEN i = 1 THEN 'LEAD' WHEN MOD(i, 3) = 0 THEN 'SENIOR' ELSE 'JUNIOR' END,
              RAWTOHEX(DBMS_CRYPTO.HASH(UTL_I18N.STRING_TO_RAW(
                  '2507' || LPAD(TRUNC(DBMS_RANDOM.VALUE(0, 99999999)), 8, '0'), 'AL32UTF8'),
                  DBMS_CRYPTO.HASH_SH256)),
              CASE WHEN i = 1 THEN 8 ELSE 6 END, 'Y',
              DATE '2022-01-01' + TRUNC(DBMS_RANDOM.VALUE(0, 1400)));
    END LOOP;
  END LOOP;
  COMMIT;
END;
/

-- ---------------------------------------------------------------- B2 spare parts (RWF prices, 2026 local market estimates)
INSERT INTO spare_part (part_code, part_name, tech_category, unit_cost_rwf, stock_qty, reorder_level) VALUES ('TAP-BIB-15',  'Bib tap 15 mm brass',                  'Public Tapstand', 6500,  40, 15);
INSERT INTO spare_part (part_code, part_name, tech_category, unit_cost_rwf, stock_qty, reorder_level) VALUES ('TAP-PUSH-15', 'Self-closing push tap 15 mm',          'Public Tapstand', 14000, 12, 10);
INSERT INTO spare_part (part_code, part_name, tech_category, unit_cost_rwf, stock_qty, reorder_level) VALUES ('VLV-GATE-25', 'Gate valve 25 mm',                     'Public Tapstand', 18500, 20, 8);
INSERT INTO spare_part (part_code, part_name, tech_category, unit_cost_rwf, stock_qty, reorder_level) VALUES ('VLV-FLOAT-25','Float valve 25 mm (reservoir)',        'Public Tapstand', 32000, 4,  5);
INSERT INTO spare_part (part_code, part_name, tech_category, unit_cost_rwf, stock_qty, reorder_level) VALUES ('PIPE-HDPE-25','HDPE pipe 25 mm (per 6 m length)',     'Public Tapstand', 9800,  60, 20);
INSERT INTO spare_part (part_code, part_name, tech_category, unit_cost_rwf, stock_qty, reorder_level) VALUES ('PIPE-GI-20',  'Galvanised riser pipe 20 mm (3 m)',    'Public Tapstand', 21000, 15, 6);
INSERT INTO spare_part (part_code, part_name, tech_category, unit_cost_rwf, stock_qty, reorder_level) VALUES ('FIT-COUP-25', 'Compression coupling 25 mm',           NULL,              3500,  80, 25);
INSERT INTO spare_part (part_code, part_name, tech_category, unit_cost_rwf, stock_qty, reorder_level) VALUES ('FIT-ELB-25',  'Elbow 25 mm',                          NULL,              2500,  70, 25);
INSERT INTO spare_part (part_code, part_name, tech_category, unit_cost_rwf, stock_qty, reorder_level) VALUES ('MTR-WAT-15',  'Water meter 15 mm',                    'Public Tapstand', 45000, 3,  4);
INSERT INTO spare_part (part_code, part_name, tech_category, unit_cost_rwf, stock_qty, reorder_level) VALUES ('HP-AFR-SEAL', 'Afridev cup seal and O-ring kit',      'Hand Pump',       8000,  25, 10);
INSERT INTO spare_part (part_code, part_name, tech_category, unit_cost_rwf, stock_qty, reorder_level) VALUES ('HP-AFR-ROD',  'Afridev pump rod (3 m)',               'Hand Pump',       27000, 9,  6);
INSERT INTO spare_part (part_code, part_name, tech_category, unit_cost_rwf, stock_qty, reorder_level) VALUES ('HP-AFR-BEAR', 'Afridev fulcrum and hanger bearings',  'Hand Pump',       11000, 14, 6);
INSERT INTO spare_part (part_code, part_name, tech_category, unit_cost_rwf, stock_qty, reorder_level) VALUES ('HP-IM-CHAIN', 'India Mark II chain assembly',         'Hand Pump',       16500, 5,  5);
INSERT INTO spare_part (part_code, part_name, tech_category, unit_cost_rwf, stock_qty, reorder_level) VALUES ('HP-IM-CYL',   'India Mark II cylinder assembly',      'Hand Pump',       95000, 2,  3);
INSERT INTO spare_part (part_code, part_name, tech_category, unit_cost_rwf, stock_qty, reorder_level) VALUES ('HP-FOOTVLV',  'Foot valve / check valve',             'Hand Pump',       19000, 10, 5);
INSERT INTO spare_part (part_code, part_name, tech_category, unit_cost_rwf, stock_qty, reorder_level) VALUES ('MP-CAP-40',   'Pump start capacitor 40 uF',           'Motorized Pump',  12000, 6,  3);
INSERT INTO spare_part (part_code, part_name, tech_category, unit_cost_rwf, stock_qty, reorder_level) VALUES ('MP-PRESSW',   'Pressure switch',                      'Motorized Pump',  38000, 2,  2);
INSERT INTO spare_part (part_code, part_name, tech_category, unit_cost_rwf, stock_qty, reorder_level) VALUES ('CHL-TAB',     'Chlorine tablets (box of 100)',        NULL,              15000, 30, 10);
COMMIT;

-- ---------------------------------------------------------------- B3 tickets, reports, repairs, escalations
DECLARE
  c_golive   CONSTANT DATE := DATE '2026-01-05';
  c_sim_end  CONSTANT DATE := DATE '2026-12-10';
  v_sla_nf   NUMBER;  v_sla_nr NUMBER;  v_pop_def NUMBER;  v_rate NUMBER;
  v_l2 NUMBER; v_l3 NUMBER;
  v_ticket_id  maint_ticket.ticket_id%TYPE;
  v_repair_id  repair_activity.repair_id%TYPE;
  v_tech_id    technician.technician_id%TYPE;
  v_opened DATE; v_sla DATE; v_closed DATE; v_assigned DATE;
  v_cat    maint_ticket.fault_category%TYPE;
  v_status maint_ticket.status%TYPE;
  v_reports PLS_INTEGER; v_days NUMBER; v_u NUMBER; v_seq PLS_INTEGER := 0;
  v_hours NUMBER; v_overdue NUMBER; v_nparts PLS_INTEGER; v_weight NUMBER;
  v_end DATE;
  v_chan fault_report.channel%TYPE;
  v_hash fault_report.reporter_hash%TYPE;
  v_rep_at DATE;
  TYPE t_ids IS TABLE OF NUMBER;
  v_parts t_ids;

  FUNCTION pick_channel RETURN VARCHAR2 IS
    u NUMBER := DBMS_RANDOM.VALUE;
  BEGIN
    RETURN CASE WHEN u < 0.45 THEN 'USSD' WHEN u < 0.75 THEN 'SMS' WHEN u < 0.90 THEN 'APP' ELSE 'FIELD' END;
  END;
  FUNCTION pick_category (p_tech_cat VARCHAR2, p_status VARCHAR2) RETURN VARCHAR2 IS
    u NUMBER := DBMS_RANDOM.VALUE;
  BEGIN
    IF p_tech_cat IN ('Hand Pump','Motorized Pump') THEN
      RETURN CASE WHEN u < 0.55 THEN 'PUMP_FAILURE' WHEN u < 0.75 THEN 'NO_WATER'
                  WHEN u < 0.85 THEN 'LOW_FLOW' WHEN u < 0.93 THEN 'WATER_QUALITY' ELSE 'OTHER' END;
    ELSIF p_status = 'NEEDS_REPAIR' THEN
      RETURN CASE WHEN u < 0.40 THEN 'LEAK' WHEN u < 0.70 THEN 'BROKEN_TAP'
                  WHEN u < 0.90 THEN 'LOW_FLOW' ELSE 'OTHER' END;
    ELSE
      RETURN CASE WHEN u < 0.35 THEN 'NO_WATER' WHEN u < 0.60 THEN 'BROKEN_TAP'
                  WHEN u < 0.80 THEN 'PIPE_BURST' WHEN u < 0.92 THEN 'LEAK' ELSE 'OTHER' END;
    END IF;
  END;
  FUNCTION fake_phone_hash RETURN VARCHAR2 IS
  BEGIN
    RETURN RAWTOHEX(DBMS_CRYPTO.HASH(UTL_I18N.STRING_TO_RAW(
             '2507' || LPAD(TRUNC(DBMS_RANDOM.VALUE(0, 99999999)), 8, '0'), 'AL32UTF8'),
             DBMS_CRYPTO.HASH_SH256));
  END;
BEGIN
  DBMS_RANDOM.SEED(29005);
  SELECT TO_NUMBER(param_value) INTO v_sla_nf  FROM system_parameter WHERE param_name = 'SLA_DAYS_NON_FUNCTIONAL';
  SELECT TO_NUMBER(param_value) INTO v_sla_nr  FROM system_parameter WHERE param_name = 'SLA_DAYS_NEEDS_REPAIR';
  SELECT TO_NUMBER(param_value) INTO v_pop_def FROM system_parameter WHERE param_name = 'DEFAULT_POPULATION';
  SELECT TO_NUMBER(param_value) INTO v_rate    FROM system_parameter WHERE param_name = 'LABOUR_RATE_RWF';
  SELECT TO_NUMBER(param_value) INTO v_l2      FROM system_parameter WHERE param_name = 'ESCALATION_L2_DAYS';
  SELECT TO_NUMBER(param_value) INTO v_l3      FROM system_parameter WHERE param_name = 'ESCALATION_L3_DAYS';

  FOR wp IN (SELECT wp.wp_id, wp.current_status, wp.population_served, s.district_id,
                    NVL(t.tech_category, 'Public Tapstand') AS tech_cat
             FROM   water_point wp
             JOIN   sector s ON s.sector_id = wp.sector_id
             LEFT JOIN water_tech t ON t.tech_id = wp.tech_id
             WHERE  wp.current_status IN ('NON_FUNCTIONAL','NEEDS_REPAIR')
             ORDER  BY wp.wp_id) LOOP
    -- only ~45% of broken points are ever reported: the rest stay as an unreported backlog
    CONTINUE WHEN DBMS_RANDOM.VALUE >= 0.45;

    v_seq    := v_seq + 1;
    v_opened := c_golive + TRUNC(DBMS_RANDOM.VALUE(0, c_sim_end - c_golive - 1))
                + DBMS_RANDOM.VALUE(6/24, 19/24);
    v_sla    := v_opened + CASE wp.current_status WHEN 'NON_FUNCTIONAL' THEN v_sla_nf ELSE v_sla_nr END;
    v_weight := CASE wp.current_status WHEN 'NON_FUNCTIONAL' THEN 1 ELSE 0.5 END;
    v_cat    := pick_category(wp.tech_cat, wp.current_status);

    SELECT technician_id INTO v_tech_id FROM (
      SELECT technician_id FROM technician WHERE district_id = wp.district_id
      ORDER BY DBMS_RANDOM.VALUE) WHERE ROWNUM = 1;

    v_assigned := v_opened + DBMS_RANDOM.VALUE(0.1, 2);
    v_u        := DBMS_RANDOM.VALUE;
    v_days     := LEAST(120, 0.5 - 12 * LN(GREATEST(v_u, 1e-6)));   -- exponential, mean ~12 days
    v_closed   := v_opened + v_days;

    IF DBMS_RANDOM.VALUE < 0.05 AND v_assigned < c_sim_end THEN
      v_status := 'REJECTED';  v_closed := v_assigned;  v_tech_id := NULL;
    ELSIF v_closed <= c_sim_end THEN
      v_status := 'CLOSED';
    ELSE
      v_closed := NULL;
      v_status := CASE WHEN v_assigned > c_sim_end THEN 'OPEN'
                       WHEN DBMS_RANDOM.VALUE < 0.5 THEN 'ASSIGNED' ELSE 'IN_PROGRESS' END;
      IF v_status = 'OPEN' THEN v_tech_id := NULL; v_assigned := NULL; END IF;
    END IF;

    v_reports := CASE WHEN DBMS_RANDOM.VALUE < 0.6 THEN 1 ELSE TRUNC(DBMS_RANDOM.VALUE(2, 5)) END;

    INSERT INTO maint_ticket (ticket_ref, wp_id, technician_id, fault_category, priority_score,
                              status, report_count, opened_at, sla_due_at, assigned_at,
                              resolved_at, closed_at, downtime_days, data_origin)
    VALUES ('WP-2026-' || LPAD(v_seq, 6, '0'), wp.wp_id, v_tech_id, v_cat,
            ROUND(NVL(wp.population_served, v_pop_def) / 100 * v_weight, 2),
            v_status, v_reports, v_opened, v_sla, v_assigned,
            CASE WHEN v_status = 'CLOSED' THEN v_closed - 0.2 END,
            v_closed,
            CASE WHEN v_status = 'CLOSED' THEN ROUND(v_closed - v_opened, 1) END,
            'SIMULATED')
    RETURNING ticket_id INTO v_ticket_id;

    FOR r IN 1 .. v_reports LOOP
      v_chan := pick_channel;
      v_hash := fake_phone_hash;
      v_rep_at := CASE WHEN r = 1 THEN v_opened - 1/1440
                       ELSE LEAST(v_opened + DBMS_RANDOM.VALUE(0.05, 1.5), NVL(v_closed, c_sim_end)) END;
      INSERT INTO fault_report (wp_id, ticket_id, channel, fault_category, reporter_hash,
                                description, report_status, reported_at, data_origin)
      VALUES (wp.wp_id, v_ticket_id, v_chan, v_cat, v_hash,
              CASE WHEN r = 1 THEN 'Reported via water point code' ELSE 'Confirmation of open fault' END,
              CASE WHEN v_status = 'REJECTED' THEN 'REJECTED' ELSE 'LINKED' END,
              v_rep_at,
              'SIMULATED');
    END LOOP;

    -- repairs: closed tickets get one passing repair; 10% failed a first attempt
    IF v_status = 'CLOSED' THEN
      IF DBMS_RANDOM.VALUE < 0.10 AND v_closed - v_assigned > 1 THEN
        INSERT INTO repair_activity (ticket_id, technician_id, repair_date, work_done, labour_hours,
                                     labour_cost_rwf, flow_test_result, minutes_fill_20l)
        VALUES (v_ticket_id, v_tech_id, v_assigned + (v_closed - v_assigned) / 2,
                'First attempt: temporary fix, flow test failed, returned for rework',
                2, 2 * v_rate, 'FAIL', ROUND(DBMS_RANDOM.VALUE(6, 15), 2));
      END IF;
      v_hours := ROUND(DBMS_RANDOM.VALUE(1, 8), 1);
      INSERT INTO repair_activity (ticket_id, technician_id, repair_date, work_done, labour_hours,
                                   labour_cost_rwf, flow_test_result, minutes_fill_20l)
      VALUES (v_ticket_id, v_tech_id, v_closed - 0.2,
              CASE v_cat WHEN 'PUMP_FAILURE' THEN 'Pump dismantled, worn parts replaced, reassembled'
                         WHEN 'BROKEN_TAP'   THEN 'Broken tap replaced and tested'
                         WHEN 'LEAK'         THEN 'Leaking joint cut out and recoupled'
                         WHEN 'PIPE_BURST'   THEN 'Burst section of pipeline replaced'
                         WHEN 'NO_WATER'     THEN 'Blockage cleared and valves reset at source'
                         WHEN 'LOW_FLOW'     THEN 'Air lock released, strainer cleaned'
                         WHEN 'WATER_QUALITY' THEN 'Point disinfected, water tested'
                         ELSE 'General repair' END,
              v_hours, v_hours * v_rate, 'PASS', ROUND(DBMS_RANDOM.VALUE(0.4, 2.5), 2))
      RETURNING repair_id INTO v_repair_id;

      v_nparts := TRUNC(DBMS_RANDOM.VALUE(0, 4));
      IF v_nparts > 0 THEN
        SELECT part_id BULK COLLECT INTO v_parts FROM (
          SELECT part_id FROM spare_part
          WHERE  tech_category = wp.tech_cat OR tech_category IS NULL
          ORDER  BY DBMS_RANDOM.VALUE) WHERE ROWNUM <= v_nparts;
        FOR i IN 1 .. v_parts.COUNT LOOP
          INSERT INTO part_usage (repair_id, part_id, quantity, unit_cost_rwf)
          SELECT v_repair_id, part_id, TRUNC(DBMS_RANDOM.VALUE(1, 4)), unit_cost_rwf
          FROM   spare_part WHERE part_id = v_parts(i);
        END LOOP;
      END IF;

      -- water restored: flow-test inspection and status back to FUNCTIONAL
      INSERT INTO inspection (wp_id, inspection_date, inspection_type, water_available,
                              functionality_status, minutes_fill_20l, notes, data_origin)
      VALUES (wp.wp_id, v_closed - 0.2, 'FLOW_TEST', 'Y', 'FUNCTIONAL',
              ROUND(DBMS_RANDOM.VALUE(0.4, 2.5), 2), 'Flow test after repair WP-2026-' || LPAD(v_seq, 6, '0'),
              'SIMULATED');
      UPDATE water_point SET current_status = 'FUNCTIONAL', last_status_date = v_closed
      WHERE  wp_id = wp.wp_id;
    END IF;

    -- escalations for SLA breaches (closed late, or still open after the deadline)
    IF v_status <> 'REJECTED' THEN
      v_end := NVL(v_closed, c_sim_end);
      v_overdue := TRUNC(v_end - v_sla);
      IF v_overdue >= 1 THEN
        INSERT INTO escalation (ticket_id, escalation_level, escalated_at, days_overdue, reason, is_resolved)
        VALUES (v_ticket_id, 1, v_sla + 1, v_overdue, 'SLA deadline missed: district WASH officer notified',
                CASE WHEN v_status = 'CLOSED' THEN 'Y' ELSE 'N' END);
      END IF;
      IF v_overdue >= v_l2 THEN
        INSERT INTO escalation (ticket_id, escalation_level, escalated_at, days_overdue, reason, is_resolved)
        VALUES (v_ticket_id, 2, v_sla + v_l2, v_overdue, 'Overdue ' || v_l2 || '+ days: WASAC rural water manager',
                CASE WHEN v_status = 'CLOSED' THEN 'Y' ELSE 'N' END);
      END IF;
      IF v_overdue >= v_l3 THEN
        INSERT INTO escalation (ticket_id, escalation_level, escalated_at, days_overdue, reason, is_resolved)
        VALUES (v_ticket_id, 3, v_sla + v_l3, v_overdue, 'Overdue ' || v_l3 || '+ days: district executive',
                CASE WHEN v_status = 'CLOSED' THEN 'Y' ELSE 'N' END);
      END IF;
    END IF;
  END LOOP;
  COMMIT;
  DBMS_OUTPUT.PUT_LINE('Simulated tickets created: ' || v_seq);
END;
/

-- ---------------------------------------------------------------- row counts
SELECT 'province' t, COUNT(*) n FROM province UNION ALL
SELECT 'district', COUNT(*) FROM district UNION ALL
SELECT 'sector', COUNT(*) FROM sector UNION ALL
SELECT 'water_source_type', COUNT(*) FROM water_source_type UNION ALL
SELECT 'water_tech', COUNT(*) FROM water_tech UNION ALL
SELECT 'organization', COUNT(*) FROM organization UNION ALL
SELECT 'water_point', COUNT(*) FROM water_point UNION ALL
SELECT 'inspection', COUNT(*) FROM inspection UNION ALL
SELECT 'technician', COUNT(*) FROM technician UNION ALL
SELECT 'spare_part', COUNT(*) FROM spare_part UNION ALL
SELECT 'maint_ticket', COUNT(*) FROM maint_ticket UNION ALL
SELECT 'fault_report', COUNT(*) FROM fault_report UNION ALL
SELECT 'repair_activity', COUNT(*) FROM repair_activity UNION ALL
SELECT 'part_usage', COUNT(*) FROM part_usage UNION ALL
SELECT 'escalation', COUNT(*) FROM escalation;
