-- =====================================================================
-- Student   : Kevin Bizimana
-- Student ID: 29005
-- Group     : tue
-- Project   : Rwanda Community Water Point Functionality and
--             Maintenance Tracking System
-- PDB       : tue_29005_kevin_waterpoint_db
-- File      : database/ddl/00_drop_all.sql
-- Purpose   : OPTIONAL reset - drops every project object in the
--             kevin_admin schema so the scripts can be re-run from 01.
--             Never run this during the demo.
-- Run as    : kevin_admin @ tue_29005_kevin_waterpoint_db
-- =====================================================================
SET SERVEROUTPUT ON
BEGIN
  FOR j IN (SELECT job_name FROM user_scheduler_jobs) LOOP
    DBMS_SCHEDULER.DROP_JOB(j.job_name, force => TRUE);
  END LOOP;
  FOR o IN (SELECT object_name, object_type FROM user_objects
            WHERE object_type IN ('VIEW','PACKAGE','PROCEDURE','FUNCTION','TRIGGER','SEQUENCE')
              AND object_name NOT LIKE 'SYS%' AND object_name NOT LIKE 'ISEQ$$%') LOOP
    BEGIN
      EXECUTE IMMEDIATE 'DROP ' || o.object_type || ' ' || o.object_name;
    EXCEPTION WHEN OTHERS THEN NULL;
    END;
  END LOOP;
  FOR t IN (SELECT table_name FROM user_tables) LOOP
    EXECUTE IMMEDIATE 'DROP TABLE ' || t.table_name || ' CASCADE CONSTRAINTS PURGE';
  END LOOP;
  DBMS_OUTPUT.PUT_LINE('Schema emptied.');
END;
/
