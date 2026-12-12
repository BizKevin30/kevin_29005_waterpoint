-- =====================================================================
-- Student   : Kevin Bizimana
-- Student ID: 29005
-- Group     : tue
-- Project   : Rwanda Community Water Point Functionality and
--             Maintenance Tracking System
-- PDB       : tue_29005_kevin_waterpoint_db
-- File      : database/setup/04_archive_log.sql
-- Purpose   : Phase III Task 4 - show the archive log mode, explain why it
--             is a CDB setting, and enable ARCHIVELOG on MY LOCAL install.
-- Run as    : SYS AS SYSDBA in CDB$ROOT (local Oracle Free only).
--             DO NOT run Part B on the shared lab server.
-- =====================================================================
-- WHY ARCHIVE LOGGING CANNOT BE ENABLED FOR ONE PDB:
--   All PDBs of a container share ONE set of online redo log files and
--   ONE control file, which belong to the CDB, not to any PDB. Archiving
--   means copying those shared redo logs before they are overwritten, so
--   it is either on for the whole CDB or off for all of it. Changing it
--   needs SYSDBA and a restart to MOUNT state of the entire CDB, which
--   would also stop every other PDB on that server.
-- =====================================================================
SET ECHO ON
ALTER SESSION SET CONTAINER = CDB$ROOT;

-- ---------- Part A: current mode (safe anywhere) ----------
SELECT name, log_mode, open_mode FROM v$database;
ARCHIVE LOG LIST

-- ---------- Part B: enable ARCHIVELOG (LOCAL install only) ----------
-- Where archived logs go (folder must exist; created beforehand with
-- mkdir C:\app\Kevin\product\26ai\archivelog)
ALTER SYSTEM SET log_archive_dest_1 = 'LOCATION=C:\app\Kevin\product\26ai\archivelog' SCOPE = SPFILE;
ALTER SYSTEM SET log_archive_format = 'wp_%t_%s_%r.arc' SCOPE = SPFILE;

SHUTDOWN IMMEDIATE
STARTUP MOUNT
ALTER DATABASE ARCHIVELOG;
ALTER DATABASE OPEN;

-- The PDB re-opens by itself because we ran SAVE STATE in script 01.
SELECT name, open_mode FROM v$pdbs;

-- ---------- Part C: proof ----------
SELECT name, log_mode FROM v$database;
ARCHIVE LOG LIST
-- force one log switch so an archived file actually appears
ALTER SYSTEM SWITCH LOGFILE;
SELECT sequence#, name, TO_CHAR(completion_time,'YYYY-MM-DD HH24:MI:SS') AS archived_at
FROM   v$archived_log
WHERE  completion_time > SYSDATE - 1/24
ORDER  BY sequence#;
