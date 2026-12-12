-- =====================================================================
-- Student   : Kevin Bizimana
-- Student ID: 29005
-- Group     : tue
-- Project   : Rwanda Community Water Point Functionality and
--             Maintenance Tracking System
-- PDB       : tue_29005_kevin_waterpoint_db
-- File      : database/setup/02_create_user.sql
-- Purpose   : Phase III Task 2 - PDB admin user kevin_admin with the DBA
--             role inside the PDB, then connect as that user to prove it.
-- Run as    : SYS AS SYSDBA
-- =====================================================================
-- kevin_admin was created by the ADMIN USER clause of 01_create_pdb.sql.
-- If you ever build the PDB another way, the CREATE USER below (inside
-- the PL/SQL block) creates it; the block ignores ORA-01920 "user name
-- conflicts with another user" so the script can be re-run safely.
-- Password = first name: LAB-ONLY convention required by the brief.
-- =====================================================================
SET ECHO ON
SET SERVEROUTPUT ON

ALTER SESSION SET CONTAINER = tue_29005_kevin_waterpoint_db;

BEGIN
  EXECUTE IMMEDIATE 'CREATE USER kevin_admin IDENTIFIED BY kevin';
EXCEPTION
  WHEN OTHERS THEN
    IF SQLCODE = -1920 THEN
      DBMS_OUTPUT.PUT_LINE('kevin_admin already exists (created by ADMIN USER clause).');
    ELSE
      RAISE;
    END IF;
END;
/

ALTER USER kevin_admin IDENTIFIED BY kevin ACCOUNT UNLOCK;
GRANT DBA            TO kevin_admin;
GRANT CREATE SESSION TO kevin_admin;
-- Phase V/VI need these directly (roles are not active inside definer-rights PL/SQL)
GRANT CREATE TABLE, CREATE VIEW, CREATE PROCEDURE, CREATE TRIGGER,
      CREATE SEQUENCE, CREATE JOB, CREATE ANY DIRECTORY, ALTER SESSION
      TO kevin_admin;
GRANT SELECT ON sys.v_$session TO kevin_admin;
GRANT SELECT ON sys.v_$diag_info TO kevin_admin;
GRANT EXECUTE ON sys.dbms_monitor TO kevin_admin;
GRANT EXECUTE ON sys.dbms_crypto  TO kevin_admin;

-- Proof: role and privileges granted inside the PDB
COLUMN grantee FORMAT A15
COLUMN granted_role FORMAT A15
SELECT grantee, granted_role, admin_option FROM dba_role_privs WHERE grantee = 'KEVIN_ADMIN';

-- Connect as the new user and show where we are
CONNECT kevin_admin/kevin@localhost:1521/tue_29005_kevin_waterpoint_db
COLUMN con_name FORMAT A32
COLUMN who FORMAT A15
SELECT SYS_CONTEXT('USERENV','CON_NAME') AS con_name,
       USER                              AS who,
       TO_CHAR(SYSDATE,'YYYY-MM-DD HH24:MI:SS') AS connected_at
FROM   dual;
