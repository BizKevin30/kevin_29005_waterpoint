-- =====================================================================
-- Student   : Kevin Bizimana
-- Student ID: 29005
-- Group     : tue
-- Project   : Rwanda Community Water Point Functionality and
--             Maintenance Tracking System
-- PDB       : tue_29005_kevin_waterpoint_db
-- File      : database/ddl/02_constraints.sql
-- Purpose   : Phase IV Tasks 3-4 - every PK, UNIQUE, CHECK and FOREIGN KEY
--             with a name from the convention (pk_, uq_, ck_, fk_) and a
--             delete rule for every foreign key. All are created ENABLE
--             VALIDATE (Oracle's default, written out for clarity).
-- Run as    : kevin_admin @ tue_29005_kevin_waterpoint_db
-- =====================================================================
-- PK and UNIQUE indexes are placed in the index tablespace.
-- Delete rules (see docs/design/data_dictionary.md, FK decision table):
--   CASCADE  : child is part of the parent (inspection, repair, usage, escalation)
--   SET NULL : child stays valid without the parent (lookups, assigned technician)
--   NO ACTION: history must never be lost (tickets, reports, location)
-- =====================================================================
SET ECHO ON
WHENEVER SQLERROR EXIT SQL.SQLCODE

-- ======================= PRIMARY KEYS ================================
ALTER TABLE system_parameter  ADD CONSTRAINT pk_system_parameter  PRIMARY KEY (param_name)     USING INDEX TABLESPACE waterpoint_idx;
ALTER TABLE province          ADD CONSTRAINT pk_province          PRIMARY KEY (province_id)    USING INDEX TABLESPACE waterpoint_idx;
ALTER TABLE district          ADD CONSTRAINT pk_district          PRIMARY KEY (district_id)    USING INDEX TABLESPACE waterpoint_idx;
ALTER TABLE sector            ADD CONSTRAINT pk_sector            PRIMARY KEY (sector_id)      USING INDEX TABLESPACE waterpoint_idx;
ALTER TABLE water_source_type ADD CONSTRAINT pk_water_source_type PRIMARY KEY (source_type_id) USING INDEX TABLESPACE waterpoint_idx;
ALTER TABLE water_tech        ADD CONSTRAINT pk_water_tech        PRIMARY KEY (tech_id)        USING INDEX TABLESPACE waterpoint_idx;
ALTER TABLE organization      ADD CONSTRAINT pk_organization      PRIMARY KEY (org_id)         USING INDEX TABLESPACE waterpoint_idx;
ALTER TABLE water_point       ADD CONSTRAINT pk_water_point       PRIMARY KEY (wp_id)          USING INDEX TABLESPACE waterpoint_idx;
ALTER TABLE inspection        ADD CONSTRAINT pk_inspection        PRIMARY KEY (inspection_id)  USING INDEX TABLESPACE waterpoint_idx;
ALTER TABLE technician        ADD CONSTRAINT pk_technician        PRIMARY KEY (technician_id)  USING INDEX TABLESPACE waterpoint_idx;
ALTER TABLE maint_ticket      ADD CONSTRAINT pk_maint_ticket      PRIMARY KEY (ticket_id)      USING INDEX TABLESPACE waterpoint_idx;
ALTER TABLE fault_report      ADD CONSTRAINT pk_fault_report      PRIMARY KEY (report_id)      USING INDEX TABLESPACE waterpoint_idx;
ALTER TABLE repair_activity   ADD CONSTRAINT pk_repair_activity   PRIMARY KEY (repair_id)      USING INDEX TABLESPACE waterpoint_idx;
ALTER TABLE spare_part        ADD CONSTRAINT pk_spare_part        PRIMARY KEY (part_id)        USING INDEX TABLESPACE waterpoint_idx;
ALTER TABLE part_usage        ADD CONSTRAINT pk_part_usage        PRIMARY KEY (repair_id, part_id) USING INDEX TABLESPACE waterpoint_idx;
ALTER TABLE escalation        ADD CONSTRAINT pk_escalation        PRIMARY KEY (escalation_id)  USING INDEX TABLESPACE waterpoint_idx;

-- ======================= UNIQUE ======================================
ALTER TABLE province          ADD CONSTRAINT uq_province_name          UNIQUE (province_name)            USING INDEX TABLESPACE waterpoint_idx;
ALTER TABLE province          ADD CONSTRAINT uq_province_name_en       UNIQUE (province_name_en)         USING INDEX TABLESPACE waterpoint_idx;
ALTER TABLE district          ADD CONSTRAINT uq_district_name          UNIQUE (district_name)            USING INDEX TABLESPACE waterpoint_idx;
-- sector names repeat across districts (Kageyo, Kigoma, Mukarange): unique per district only
ALTER TABLE sector            ADD CONSTRAINT uq_sector_district_name   UNIQUE (district_id, sector_name) USING INDEX TABLESPACE waterpoint_idx;
ALTER TABLE water_source_type ADD CONSTRAINT uq_water_source_type_name UNIQUE (source_name)              USING INDEX TABLESPACE waterpoint_idx;
ALTER TABLE water_tech        ADD CONSTRAINT uq_water_tech_name        UNIQUE (tech_name)                USING INDEX TABLESPACE waterpoint_idx;
ALTER TABLE organization      ADD CONSTRAINT uq_organization_name      UNIQUE (org_name)                 USING INDEX TABLESPACE waterpoint_idx;
ALTER TABLE water_point       ADD CONSTRAINT uq_water_point_wpdx_code  UNIQUE (wpdx_code)                USING INDEX TABLESPACE waterpoint_idx;
ALTER TABLE inspection        ADD CONSTRAINT uq_inspection_wp_date_type UNIQUE (wp_id, inspection_date, inspection_type) USING INDEX TABLESPACE waterpoint_idx;
ALTER TABLE technician        ADD CONSTRAINT uq_technician_staff_code  UNIQUE (staff_code)               USING INDEX TABLESPACE waterpoint_idx;
ALTER TABLE maint_ticket      ADD CONSTRAINT uq_maint_ticket_ref       UNIQUE (ticket_ref)               USING INDEX TABLESPACE waterpoint_idx;
ALTER TABLE spare_part        ADD CONSTRAINT uq_spare_part_code        UNIQUE (part_code)                USING INDEX TABLESPACE waterpoint_idx;
-- a ticket is escalated at most once per level
ALTER TABLE escalation        ADD CONSTRAINT uq_escalation_ticket_level UNIQUE (ticket_id, escalation_level) USING INDEX TABLESPACE waterpoint_idx;

-- ======================= CHECK =======================================
ALTER TABLE organization ADD CONSTRAINT ck_organization_org_type CHECK (org_type IN ('NGO','GOVERNMENT','PRIVATE','UTILITY'));

-- Rwanda's bounding box: catches swapped or mistyped coordinates
ALTER TABLE water_point ADD CONSTRAINT ck_water_point_latitude   CHECK (latitude  BETWEEN -2.90 AND -1.00);
ALTER TABLE water_point ADD CONSTRAINT ck_water_point_longitude  CHECK (longitude BETWEEN 28.80 AND 31.00);
ALTER TABLE water_point ADD CONSTRAINT ck_water_point_install_year CHECK (install_year IS NULL OR install_year BETWEEN 1960 AND 2100);
ALTER TABLE water_point ADD CONSTRAINT ck_water_point_population CHECK (population_served IS NULL OR population_served > 0);
ALTER TABLE water_point ADD CONSTRAINT ck_water_point_is_urban   CHECK (is_urban IN ('Y','N'));
ALTER TABLE water_point ADD CONSTRAINT ck_water_point_status     CHECK (current_status IN ('FUNCTIONAL','NEEDS_REPAIR','NON_FUNCTIONAL'));
ALTER TABLE water_point ADD CONSTRAINT ck_water_point_data_origin CHECK (data_origin IN ('WPDX','SIMULATED','APP'));

ALTER TABLE inspection ADD CONSTRAINT ck_inspection_type        CHECK (inspection_type IN ('SURVEY','FLOW_TEST','ROUTINE'));
ALTER TABLE inspection ADD CONSTRAINT ck_inspection_water_available CHECK (water_available IN ('Y','N','U'));
ALTER TABLE inspection ADD CONSTRAINT ck_inspection_status      CHECK (functionality_status IN ('FUNCTIONAL','NEEDS_REPAIR','NON_FUNCTIONAL'));
ALTER TABLE inspection ADD CONSTRAINT ck_inspection_fecal_coliform CHECK (fecal_coliform IS NULL OR fecal_coliform IN ('PRESENT','ABSENT'));
ALTER TABLE inspection ADD CONSTRAINT ck_inspection_minutes_fill CHECK (minutes_fill_20l IS NULL OR minutes_fill_20l > 0);
ALTER TABLE inspection ADD CONSTRAINT ck_inspection_data_origin CHECK (data_origin IN ('WPDX','SIMULATED','APP'));

ALTER TABLE technician ADD CONSTRAINT ck_technician_skill_level CHECK (skill_level IN ('JUNIOR','SENIOR','LEAD'));
ALTER TABLE technician ADD CONSTRAINT ck_technician_max_open_jobs CHECK (max_open_jobs BETWEEN 1 AND 20);
ALTER TABLE technician ADD CONSTRAINT ck_technician_is_active   CHECK (is_active IN ('Y','N'));

ALTER TABLE maint_ticket ADD CONSTRAINT ck_maint_ticket_status   CHECK (status IN ('OPEN','ASSIGNED','IN_PROGRESS','RESOLVED','CLOSED','REJECTED'));
ALTER TABLE maint_ticket ADD CONSTRAINT ck_maint_ticket_fault_category CHECK (fault_category IN ('NO_WATER','LEAK','BROKEN_TAP','PUMP_FAILURE','PIPE_BURST','WATER_QUALITY','LOW_FLOW','OTHER'));
ALTER TABLE maint_ticket ADD CONSTRAINT ck_maint_ticket_priority CHECK (priority_score >= 0);
ALTER TABLE maint_ticket ADD CONSTRAINT ck_maint_ticket_report_count CHECK (report_count >= 1);
ALTER TABLE maint_ticket ADD CONSTRAINT ck_maint_ticket_sla_due  CHECK (sla_due_at > opened_at);
ALTER TABLE maint_ticket ADD CONSTRAINT ck_maint_ticket_closed_at CHECK (closed_at IS NULL OR closed_at >= opened_at);
-- a CLOSED ticket must say when it was closed
ALTER TABLE maint_ticket ADD CONSTRAINT ck_maint_ticket_closed_status CHECK (status <> 'CLOSED' OR closed_at IS NOT NULL);
ALTER TABLE maint_ticket ADD CONSTRAINT ck_maint_ticket_downtime CHECK (downtime_days IS NULL OR downtime_days >= 0);
ALTER TABLE maint_ticket ADD CONSTRAINT ck_maint_ticket_data_origin CHECK (data_origin IN ('WPDX','SIMULATED','APP'));

ALTER TABLE fault_report ADD CONSTRAINT ck_fault_report_channel  CHECK (channel IN ('USSD','SMS','APP','FIELD'));
ALTER TABLE fault_report ADD CONSTRAINT ck_fault_report_fault_category CHECK (fault_category IN ('NO_WATER','LEAK','BROKEN_TAP','PUMP_FAILURE','PIPE_BURST','WATER_QUALITY','LOW_FLOW','OTHER'));
ALTER TABLE fault_report ADD CONSTRAINT ck_fault_report_status   CHECK (report_status IN ('NEW','LINKED','REJECTED'));
-- SHA-256 hex digest is exactly 64 characters: a raw phone number can never be stored here
ALTER TABLE fault_report ADD CONSTRAINT ck_fault_report_reporter_hash CHECK (LENGTH(reporter_hash) = 64);
ALTER TABLE fault_report ADD CONSTRAINT ck_fault_report_data_origin CHECK (data_origin IN ('WPDX','SIMULATED','APP'));

ALTER TABLE repair_activity ADD CONSTRAINT ck_repair_activity_labour_hours CHECK (labour_hours > 0 AND labour_hours <= 72);
ALTER TABLE repair_activity ADD CONSTRAINT ck_repair_activity_labour_cost  CHECK (labour_cost_rwf >= 0);
ALTER TABLE repair_activity ADD CONSTRAINT ck_repair_activity_flow_test    CHECK (flow_test_result IN ('PASS','FAIL'));
ALTER TABLE repair_activity ADD CONSTRAINT ck_repair_activity_minutes_fill CHECK (minutes_fill_20l IS NULL OR minutes_fill_20l > 0);

ALTER TABLE spare_part ADD CONSTRAINT ck_spare_part_unit_cost     CHECK (unit_cost_rwf > 0);
ALTER TABLE spare_part ADD CONSTRAINT ck_spare_part_stock_qty     CHECK (stock_qty >= 0);
ALTER TABLE spare_part ADD CONSTRAINT ck_spare_part_reorder_level CHECK (reorder_level >= 0);

ALTER TABLE part_usage ADD CONSTRAINT ck_part_usage_quantity      CHECK (quantity > 0);
ALTER TABLE part_usage ADD CONSTRAINT ck_part_usage_unit_cost     CHECK (unit_cost_rwf > 0);

ALTER TABLE escalation ADD CONSTRAINT ck_escalation_level         CHECK (escalation_level BETWEEN 1 AND 3);
ALTER TABLE escalation ADD CONSTRAINT ck_escalation_days_overdue  CHECK (days_overdue >= 0);
ALTER TABLE escalation ADD CONSTRAINT ck_escalation_is_resolved   CHECK (is_resolved IN ('Y','N'));

-- ======================= FOREIGN KEYS ================================
-- NO ACTION (Oracle default, no clause): parent delete is rejected while children exist
ALTER TABLE district    ADD CONSTRAINT fk_district_province    FOREIGN KEY (province_id) REFERENCES province (province_id);
ALTER TABLE sector      ADD CONSTRAINT fk_sector_district      FOREIGN KEY (district_id) REFERENCES district (district_id);
ALTER TABLE water_point ADD CONSTRAINT fk_water_point_sector   FOREIGN KEY (sector_id)   REFERENCES sector (sector_id);
ALTER TABLE water_point ADD CONSTRAINT fk_water_point_org_reporter FOREIGN KEY (reporting_org_id) REFERENCES organization (org_id);
ALTER TABLE technician  ADD CONSTRAINT fk_technician_district  FOREIGN KEY (district_id) REFERENCES district (district_id);
ALTER TABLE maint_ticket ADD CONSTRAINT fk_maint_ticket_water_point FOREIGN KEY (wp_id)  REFERENCES water_point (wp_id);
ALTER TABLE fault_report ADD CONSTRAINT fk_fault_report_water_point FOREIGN KEY (wp_id)  REFERENCES water_point (wp_id);
ALTER TABLE repair_activity ADD CONSTRAINT fk_repair_activity_technician FOREIGN KEY (technician_id) REFERENCES technician (technician_id);
ALTER TABLE part_usage  ADD CONSTRAINT fk_part_usage_spare_part FOREIGN KEY (part_id)   REFERENCES spare_part (part_id);

-- ON DELETE SET NULL: the child row stays, it just loses the optional link
ALTER TABLE water_point ADD CONSTRAINT fk_water_point_source_type FOREIGN KEY (source_type_id) REFERENCES water_source_type (source_type_id) ON DELETE SET NULL;
ALTER TABLE water_point ADD CONSTRAINT fk_water_point_water_tech  FOREIGN KEY (tech_id)        REFERENCES water_tech (tech_id)               ON DELETE SET NULL;
ALTER TABLE water_point ADD CONSTRAINT fk_water_point_org_installer FOREIGN KEY (installer_org_id) REFERENCES organization (org_id)          ON DELETE SET NULL;
ALTER TABLE maint_ticket ADD CONSTRAINT fk_maint_ticket_technician FOREIGN KEY (technician_id)  REFERENCES technician (technician_id)         ON DELETE SET NULL;
ALTER TABLE fault_report ADD CONSTRAINT fk_fault_report_maint_ticket FOREIGN KEY (ticket_id)    REFERENCES maint_ticket (ticket_id)          ON DELETE SET NULL;

-- ON DELETE CASCADE: the child cannot exist without its parent
ALTER TABLE inspection      ADD CONSTRAINT fk_inspection_water_point     FOREIGN KEY (wp_id)     REFERENCES water_point (wp_id)      ON DELETE CASCADE;
ALTER TABLE repair_activity ADD CONSTRAINT fk_repair_activity_maint_ticket FOREIGN KEY (ticket_id) REFERENCES maint_ticket (ticket_id) ON DELETE CASCADE;
ALTER TABLE part_usage      ADD CONSTRAINT fk_part_usage_repair_activity FOREIGN KEY (repair_id) REFERENCES repair_activity (repair_id) ON DELETE CASCADE;
ALTER TABLE escalation      ADD CONSTRAINT fk_escalation_maint_ticket    FOREIGN KEY (ticket_id) REFERENCES maint_ticket (ticket_id)  ON DELETE CASCADE;

-- Proof: no system-generated names except NOT NULL checks
COLUMN constraint_name FORMAT A34
COLUMN table_name FORMAT A18
SELECT constraint_type, COUNT(*) FROM user_constraints
WHERE  constraint_name NOT LIKE 'SYS%' GROUP BY constraint_type ORDER BY 1;
