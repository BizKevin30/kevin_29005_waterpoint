-- =====================================================================
-- Student   : Kevin Bizimana
-- Student ID: 29005
-- Group     : tue
-- Project   : Rwanda Community Water Point Functionality and
--             Maintenance Tracking System
-- PDB       : tue_29005_kevin_waterpoint_db
-- File      : database/setup/03_tablespaces.sql
-- Purpose   : Phase III Task 3 - data, index and temporary tablespaces;
--             make them kevin_admin's defaults with unlimited quota.
-- Run as    : SYS AS SYSDBA (or kevin_admin, who holds DBA)
-- =====================================================================
-- The PDB was created with CREATE_FILE_DEST (Oracle-managed files), so
-- DATAFILE / TEMPFILE need no file name: Oracle places them in the
-- PDB's own folder.
--   waterpoint_data : tables           100M, +10M, max 1G
--   waterpoint_idx  : indexes           50M, +10M, max 500M
--   waterpoint_temp : sorts / hashes    50M, +10M, max 500M
-- =====================================================================
SET ECHO ON

ALTER SESSION SET CONTAINER = tue_29005_kevin_waterpoint_db;

CREATE TABLESPACE waterpoint_data
  DATAFILE SIZE 100M AUTOEXTEND ON NEXT 10M MAXSIZE 1G
  EXTENT MANAGEMENT LOCAL SEGMENT SPACE MANAGEMENT AUTO;

CREATE TABLESPACE waterpoint_idx
  DATAFILE SIZE 50M AUTOEXTEND ON NEXT 10M MAXSIZE 500M
  EXTENT MANAGEMENT LOCAL SEGMENT SPACE MANAGEMENT AUTO;

CREATE TEMPORARY TABLESPACE waterpoint_temp
  TEMPFILE SIZE 50M AUTOEXTEND ON NEXT 10M MAXSIZE 500M;

ALTER USER kevin_admin
  DEFAULT TABLESPACE   waterpoint_data
  TEMPORARY TABLESPACE waterpoint_temp
  QUOTA UNLIMITED ON waterpoint_data
  QUOTA UNLIMITED ON waterpoint_idx;

-- Proof
COLUMN tablespace_name FORMAT A18
SELECT tablespace_name, contents, status FROM dba_tablespaces
WHERE  tablespace_name LIKE 'WATERPOINT%';
