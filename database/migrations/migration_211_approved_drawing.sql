-- MIGRATION 211: Add approved_drawing column + trigger block_work_order_without_approved_drawing
-- PROMPT 6: Engineering workflows validation
-- Purpose: Prevent work orders without engineer approval drawing
-- Created: 2026-04-19

USE PaverBD;

-- Step 1: Add approved_drawing column to work_orders
ALTER TABLE maintenance.work_orders
ADD approved_drawing BIT DEFAULT 0 NOT NULL;

-- Step 2: Add approved_drawing_date and approved_by columns for audit
ALTER TABLE maintenance.work_orders
ADD approved_drawing_date DATETIME2 NULL,
    approved_by UNIQUEIDENTIFIER NULL;

-- Step 3: Create trigger to block work orders without approved drawing
CREATE TRIGGER maintenance.trg_block_work_order_without_approved_drawing
ON maintenance.work_orders
AFTER INSERT, UPDATE
AS
BEGIN
  SET NOCOUNT ON;
  
  -- Check if any new/updated WO has approved_drawing=0 and status='READY_TO_START'
  IF EXISTS (
    SELECT 1
    FROM inserted i
    WHERE i.approved_drawing = 0 
    AND i.status IN ('READY_TO_START', 'IN_PROGRESS', 'COMPLETED')
  )
  BEGIN
    RAISERROR('Cannot insert/update work order without approved drawing. This violates PROMPT 6 - Engineering Workflows.', 16, 1);
    ROLLBACK TRANSACTION;
    RETURN;
  END
END;

-- Step 4: Create procedure to set approved_drawing
CREATE PROCEDURE maintenance.sp_approve_work_order_drawing
  @work_order_id UNIQUEIDENTIFIER,
  @approved_by UNIQUEIDENTIFIER,
  @drawing_date DATETIME2 = NULL
AS
BEGIN
  SET NOCOUNT ON;
  
  IF @drawing_date IS NULL
    SET @drawing_date = GETUTCDATE();
  
  UPDATE maintenance.work_orders
  SET approved_drawing = 1,
      approved_drawing_date = @drawing_date,
      approved_by = @approved_by
  WHERE id = @work_order_id;
  
  IF @@ROWCOUNT = 0
    RAISERROR('Work order not found', 16, 1);
END;

-- Step 5: Add audit log entry
INSERT INTO audit.audit_ledger (entity_type, entity_id, action, changed_by, timestamp, details)
VALUES ('MIGRATION', NEWID(), 'MIGRATION_211_EXECUTED', CAST(SUSER_NAME() AS UNIQUEIDENTIFIER), GETUTCDATE(), 
  'Added approved_drawing column + trigger to maintenance.work_orders for PROMPT 6 compliance');

PRINT 'MIGRATION 211 COMPLETED: approved_drawing column and trigger created';
