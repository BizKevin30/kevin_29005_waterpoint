-- =====================================================================
-- Student   : Kevin Bizimana
-- Student ID: 29005
-- Group     : tue
-- Project   : Rwanda Community Water Point Functionality and
--             Maintenance Tracking System
-- PDB       : tue_29005_kevin_waterpoint_db
-- File      : plsql/procedures/08_prc_restock_part.sql
-- Purpose   : Receive spare parts into the district store.
-- Params    : IN     p_part_code, p_quantity
--             IN OUT p_stock  - IN : the stock the clerk SEES on screen
--                               OUT: the stock after the delivery
--             The IN value is an optimistic-lock check: if someone else
--             changed the stock meanwhile, the update is refused instead
--             of silently overwriting their change.
--             OUT    p_below_reorder - 'Y' if still at/below reorder level
-- Commit    : NO - caller commits.
-- =====================================================================
CREATE OR REPLACE PROCEDURE prc_restock_part (
  p_part_code      IN     spare_part.part_code%TYPE,
  p_quantity       IN     spare_part.stock_qty%TYPE,
  p_stock          IN OUT spare_part.stock_qty%TYPE,
  p_below_reorder  OUT    VARCHAR2
)
IS
  v_part   spare_part%ROWTYPE;     -- whole row: survives new columns
  e_stale  EXCEPTION;
BEGIN
  IF p_quantity IS NULL OR p_quantity <= 0 THEN
    RAISE_APPLICATION_ERROR(-20003, 'Quantity received must be a positive number.');
  END IF;

  SELECT * INTO v_part FROM spare_part
  WHERE  part_code = UPPER(TRIM(p_part_code))
  FOR UPDATE NOWAIT;                               -- lock the row while we work

  IF p_stock IS NOT NULL AND p_stock <> v_part.stock_qty THEN
    RAISE e_stale;
  END IF;

  UPDATE spare_part SET stock_qty = stock_qty + p_quantity
  WHERE  part_id = v_part.part_id
  RETURNING stock_qty INTO p_stock;

  p_below_reorder := CASE WHEN p_stock <= v_part.reorder_level THEN 'Y' ELSE 'N' END;
EXCEPTION
  WHEN NO_DATA_FOUND THEN
    RAISE_APPLICATION_ERROR(-20003, 'Spare part "' || p_part_code || '" does not exist.');
  WHEN e_stale THEN
    RAISE_APPLICATION_ERROR(-20008, 'Stock of ' || p_part_code || ' changed to ' || v_part.stock_qty
                            || ' while you were editing. Refresh and try again.');
  WHEN OTHERS THEN
    IF SQLCODE = -54 THEN          -- ORA-00054 resource busy (NOWAIT)
      RAISE_APPLICATION_ERROR(-20009, 'Another user is updating ' || p_part_code || '. Try again in a moment.');
    END IF;
    RAISE;
END prc_restock_part;
/
SHOW ERRORS
