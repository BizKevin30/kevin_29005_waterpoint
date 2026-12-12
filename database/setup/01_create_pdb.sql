-- =====================================================================
-- Student   : Kevin Bizimana
-- Student ID: 29005
-- Group     : tue
-- Project   : Rwanda Community Water Point Functionality and
--             Maintenance Tracking System
-- PDB       : tue_29005_kevin_waterpoint_db
-- File      : database/setup/01_create_pdb.sql
-- Purpose   : Phase III Task 1 - create the pluggable database, open it
--             and save its state so it opens after a CDB restart.
-- Run as    : SYS AS SYSDBA, connected to the CDB root (CDB$ROOT)
--             sqlplus / as sysdba @database/setup/01_create_pdb.sql
-- =====================================================================
-- Naming rule: group_studentID_firstname_project_db, lowercase, starts
-- with a letter, 29 characters (limit is 30).
-- The ADMIN USER clause is mandatory when creating from PDB$SEED; we use
-- it to create kevin_admin directly (DBA role is granted in script 02).
-- CREATE_FILE_DEST makes Oracle-managed files: Oracle creates the PDB's
-- own sub-folder and names the data files itself.
-- =====================================================================
SET ECHO ON
SET SERVEROUTPUT ON
WHENEVER SQLERROR EXIT SQL.SQLCODE

ALTER SESSION SET CONTAINER = CDB$ROOT;

CREATE PLUGGABLE DATABASE tue_29005_kevin_waterpoint_db
  ADMIN USER kevin_admin IDENTIFIED BY kevin
  CREATE_FILE_DEST = 'C:\app\Kevin\product\26ai\oradata\FREE';

ALTER PLUGGABLE DATABASE tue_29005_kevin_waterpoint_db OPEN;

-- Remember the OPEN state: after a CDB restart the PDB opens by itself.
ALTER PLUGGABLE DATABASE tue_29005_kevin_waterpoint_db SAVE STATE;

-- Phase III Task 5: EM Express HTTPS port 55xx, xx = last two digits of
-- student ID 29005 -> 5505. EM Express is desupported from Oracle 23ai,
-- so on this 26ai install the port opens the XDB HTTPS listener only;
-- the evidence screenshots come from SQL Developer's DBA panel instead.
ALTER SESSION SET CONTAINER = tue_29005_kevin_waterpoint_db;
EXEC DBMS_XDB_CONFIG.SETHTTPSPORT(5505);
SELECT DBMS_XDB_CONFIG.GETHTTPSPORT AS https_port FROM dual;
ALTER SESSION SET CONTAINER = CDB$ROOT;

-- Proof
COLUMN name FORMAT A32
SELECT con_id, name, open_mode, restricted FROM v$pdbs ORDER BY con_id;
SELECT con_name, instance_name, state FROM dba_pdb_saved_states;
