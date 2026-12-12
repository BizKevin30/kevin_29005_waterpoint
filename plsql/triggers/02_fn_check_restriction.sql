-- =====================================================================
-- Student   : Kevin Bizimana
-- Student ID: 29005
-- Group     : tue
-- Project   : Rwanda Community Water Point Functionality and
--             Maintenance Tracking System
-- PDB       : tue_29005_kevin_waterpoint_db
-- File      : plsql/triggers/02_fn_check_restriction.sql
-- Purpose   : Phase VI Task 2 - is the given day a weekday, or a public
--             holiday of the upcoming month?
--             Returns NULL when DML is allowed, otherwise the reason
--             ('WEEKDAY (Friday)' / 'PUBLIC HOLIDAY: Christmas Day').
-- =====================================================================
-- "Upcoming month" = from the reference day up to the same day next
-- month: [TRUNC(p_today), ADD_MONTHS(TRUNC(p_today), 1)). ADD_MONTHS
-- handles month ends (31 Jan -> 28/29 Feb) and the year end
-- (15 Dec -> 15 Jan), so Christmas and New Year are both "upcoming" in
-- mid-December. p_date must fall inside that window AND be in HOLIDAYS.
-- The weekday test uses TO_CHAR(...,'DY','NLS_DATE_LANGUAGE=ENGLISH') so
-- it does not depend on the session's language or territory
-- (TO_CHAR(d,'D') changes with NLS_TERRITORY).
-- =====================================================================
CREATE OR REPLACE FUNCTION fn_check_restriction (
  p_date  IN DATE,
  p_today IN DATE DEFAULT NULL       -- reference "today" for the window (defaults to p_date)
) RETURN VARCHAR2
IS
  v_day      VARCHAR2(3);
  v_holiday  holidays.holiday_name%TYPE;
  v_ref      DATE := TRUNC(NVL(p_today, p_date));
BEGIN
  IF p_date IS NULL THEN
    RAISE_APPLICATION_ERROR(-20003, 'A date is required to check the restriction rule.');
  END IF;

  -- 1. public holiday of the upcoming month (checked first: a holiday on a Saturday is still denied)
  BEGIN
    SELECT holiday_name INTO v_holiday
    FROM   holidays
    WHERE  holiday_date = TRUNC(p_date)
      AND  holiday_date >= v_ref
      AND  holiday_date <  ADD_MONTHS(v_ref, 1);
    RETURN 'PUBLIC HOLIDAY: ' || v_holiday;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN NULL;
  END;

  -- 2. weekday Monday-Friday
  v_day := TO_CHAR(p_date, 'DY', 'NLS_DATE_LANGUAGE=ENGLISH');
  IF v_day NOT IN ('SAT','SUN') THEN
    RETURN 'WEEKDAY (' || TRIM(TO_CHAR(p_date, 'Day', 'NLS_DATE_LANGUAGE=ENGLISH')) || ')';
  END IF;

  RETURN NULL;                                     -- weekend, not a holiday: allowed
END fn_check_restriction;
/
SHOW ERRORS
