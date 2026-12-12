-- =====================================================================
-- Student   : Kevin Bizimana
-- Student ID: 29005
-- Group     : tue
-- Project   : Rwanda Community Water Point Functionality and
--             Maintenance Tracking System
-- PDB       : tue_29005_kevin_waterpoint_db
-- File      : plsql/procedures/07_prc_register_technician.sql
-- Purpose   : Register a field technician of a private operator in a
--             district. Generates the next staff code (TEC-<DIST>-nn),
--             stores the phone only as a SHA-256 hash.
-- Params    : IN  p_district_name, p_skill_level, p_phone
--             OUT p_technician_id, p_staff_code
-- Commit    : NO - the caller decides (one unit with other admin work).
-- =====================================================================
CREATE OR REPLACE PROCEDURE prc_register_technician (
  p_district_name  IN  district.district_name%TYPE,
  p_skill_level    IN  technician.skill_level%TYPE DEFAULT 'JUNIOR',
  p_phone          IN  VARCHAR2,
  p_technician_id  OUT technician.technician_id%TYPE,
  p_staff_code     OUT technician.staff_code%TYPE
)
IS
  v_district_id district.district_id%TYPE;
  v_prefix      VARCHAR2(10);
  v_next        PLS_INTEGER;
  v_phone       VARCHAR2(20);
  e_bad_phone   EXCEPTION;
  e_bad_skill   EXCEPTION;
BEGIN
  -- validate inputs before touching any table
  v_phone := REGEXP_REPLACE(p_phone, '[^0-9]', '');
  IF v_phone LIKE '07%' THEN v_phone := '25' || v_phone; END IF;
  IF NOT REGEXP_LIKE(v_phone, '^2507[2389][0-9]{7}$') THEN
    RAISE e_bad_phone;
  END IF;
  IF UPPER(p_skill_level) NOT IN ('JUNIOR','SENIOR','LEAD') THEN
    RAISE e_bad_skill;
  END IF;

  SELECT district_id, UPPER(SUBSTR(district_name, 1, 3) || SUBSTR(district_name, -2))
  INTO   v_district_id, v_prefix
  FROM   district WHERE UPPER(district_name) = UPPER(TRIM(p_district_name));   -- idx_district_upper_name

  SELECT NVL(MAX(TO_NUMBER(SUBSTR(staff_code, -2))), 0) + 1 INTO v_next
  FROM   technician
  WHERE  staff_code LIKE 'TEC-' || v_prefix || '-__';

  p_staff_code := 'TEC-' || v_prefix || '-' || LPAD(v_next, 2, '0');

  INSERT INTO technician (staff_code, display_name, district_id, skill_level, phone_hash, hire_date)
  VALUES (p_staff_code, 'Technician ' || v_prefix || '-' || LPAD(v_next, 2, '0'),
          v_district_id, UPPER(p_skill_level),
          RAWTOHEX(DBMS_CRYPTO.HASH(UTL_I18N.STRING_TO_RAW(v_phone, 'AL32UTF8'), DBMS_CRYPTO.HASH_SH256)),
          TRUNC(SYSDATE))
  RETURNING technician_id INTO p_technician_id;
EXCEPTION
  WHEN NO_DATA_FOUND THEN
    RAISE_APPLICATION_ERROR(-20003, 'District "' || p_district_name || '" does not exist.');
  WHEN e_bad_phone THEN
    RAISE_APPLICATION_ERROR(-20003, 'Phone must be a Rwandan mobile number like 0788123456.');
  WHEN e_bad_skill THEN
    RAISE_APPLICATION_ERROR(-20003, 'Skill level must be JUNIOR, SENIOR or LEAD.');
  WHEN DUP_VAL_ON_INDEX THEN
    RAISE_APPLICATION_ERROR(-20007, 'Staff code ' || p_staff_code || ' already exists; try again.');
END prc_register_technician;
/
SHOW ERRORS
