-- =====================================================================
-- Student   : Kevin Bizimana
-- Student ID: 29005
-- Group     : tue
-- Project   : Rwanda Community Water Point Functionality and
--             Maintenance Tracking System
-- PDB       : tue_29005_kevin_waterpoint_db
-- File      : database/setup/05_verify.sql
-- Purpose   : Phase III Task 6 - verification queries. Output is spooled
--             to screenshots/phase3_verify_output.txt as evidence.
-- Run as    : kevin_admin (has DBA) connected to the PDB
--             sqlplus kevin_admin/kevin@localhost:1521/tue_29005_kevin_waterpoint_db @database/setup/05_verify.sql
-- =====================================================================
SET LINESIZE 200 PAGESIZE 100 FEEDBACK ON TRIMSPOOL ON TRIMOUT ON
SPOOL screenshots/phase3_verify_output.txt

PROMPT ===== 0. Who / where / when =====
COLUMN con_name FORMAT A32
COLUMN who FORMAT A15
SELECT SYS_CONTEXT('USERENV','CON_NAME') con_name, USER who,
       TO_CHAR(SYSTIMESTAMP,'YYYY-MM-DD HH24:MI:SS TZH:TZM') run_at
FROM dual;

PROMPT ===== 1. The PDB exists and is open =====
COLUMN name FORMAT A32
SELECT con_id, name, open_mode, restricted, TO_CHAR(open_time,'YYYY-MM-DD HH24:MI') opened
FROM   v$pdbs;

PROMPT ===== 2. Admin user default and temporary tablespaces =====
COLUMN username FORMAT A15
COLUMN default_tablespace FORMAT A18
COLUMN temporary_tablespace FORMAT A18
SELECT username, account_status, default_tablespace, temporary_tablespace
FROM   dba_users WHERE username = 'KEVIN_ADMIN';

COLUMN tablespace_name FORMAT A18
COLUMN quota FORMAT A12
SELECT tablespace_name,
       CASE max_bytes WHEN -1 THEN 'UNLIMITED' ELSE TO_CHAR(max_bytes) END quota
FROM   dba_ts_quotas WHERE username = 'KEVIN_ADMIN';

SELECT granted_role FROM dba_role_privs WHERE grantee = 'KEVIN_ADMIN';

PROMPT ===== 3. Tablespaces: size, autoextend, max size =====
COLUMN file_name FORMAT A90
SELECT tablespace_name, ROUND(bytes/1024/1024) size_mb, autoextensible,
       ROUND(increment_by*8192/1024/1024) next_mb, ROUND(maxbytes/1024/1024) max_mb
FROM   dba_data_files WHERE tablespace_name LIKE 'WATERPOINT%'
UNION ALL
SELECT tablespace_name, ROUND(bytes/1024/1024), autoextensible,
       ROUND(increment_by*8192/1024/1024), ROUND(maxbytes/1024/1024)
FROM   dba_temp_files WHERE tablespace_name LIKE 'WATERPOINT%'
ORDER  BY 1;

PROMPT ===== 4. Archive log mode of the database (CDB-wide) =====
SELECT name cdb_name, log_mode FROM v$database;

SPOOL OFF
