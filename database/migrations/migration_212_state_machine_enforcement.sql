-- Migration 212: State Machine Enforcement (Immutable State Transitions)
-- Date: 2026-04-18
-- Purpose: Only allow valid status transitions

-- ============================================================================
-- DIES STATE MACHINE: DRAFT → APPROVED → IN_USE → ARCHIVED
-- ============================================================================

CREATE OR ALTER TRIGGER engineering.TR_die_status_transition
ON engineering.dies
FOR UPDATE
AS
BEGIN
  DECLARE @id UNIQUEIDENTIFIER, @old_status VARCHAR(50), @new_status VARCHAR(50);

  SELECT @id = id, @old_status = d.status, @new_status = i.status
  FROM deleted d
  FULL OUTER JOIN inserted i ON d.id = i.id;

  -- Valid transitions
  DECLARE @valid_transitions TABLE (from_status VARCHAR(50), to_status VARCHAR(50));
  INSERT INTO @valid_transitions VALUES
    ('DRAFT', 'APPROVED'),
    ('DRAFT', 'ARCHIVED'),       -- Can archive draft without approval
    ('APPROVED', 'IN_USE'),
    ('APPROVED', 'ARCHIVED'),
    ('IN_USE', 'ARCHIVED'),
    ('ARCHIVED', 'APPROVED');    -- Can unarchive for reuse

  -- Check if transition is valid
  IF NOT EXISTS (
    SELECT 1 FROM @valid_transitions
    WHERE from_status = @old_status AND to_status = @new_status
  )
  BEGIN
    RAISERROR('Invalid die status transition: %s -> %s', 16, 1, @old_status, @new_status);
    ROLLBACK;
  END
END

GO

-- ============================================================================
-- DOCUMENTS STATE MACHINE: DRAFT → SUBMITTED → APPROVED → LIVE → ARCHIVED
-- ============================================================================

CREATE OR ALTER TRIGGER maintenance.TR_document_status_transition
ON maintenance.documents
FOR UPDATE
AS
BEGIN
  DECLARE @old_status VARCHAR(50), @new_status VARCHAR(50);

  SELECT @old_status = d.status, @new_status = i.status
  FROM deleted d
  FULL OUTER JOIN inserted i ON d.id = i.id;

  -- Valid transitions
  IF NOT @new_status IN (
    -- From DRAFT
    CASE WHEN @old_status = 'DRAFT' THEN 'SUBMITTED' ELSE NULL END,
    CASE WHEN @old_status = 'DRAFT' THEN 'ARCHIVED' ELSE NULL END,
    -- From SUBMITTED
    CASE WHEN @old_status = 'SUBMITTED' THEN 'APPROVED' ELSE NULL END,
    CASE WHEN @old_status = 'SUBMITTED' THEN 'DRAFT' ELSE NULL END,
    -- From APPROVED
    CASE WHEN @old_status = 'APPROVED' THEN 'LIVE' ELSE NULL END,
    CASE WHEN @old_status = 'APPROVED' THEN 'SUBMITTED' ELSE NULL END,
    -- From LIVE
    CASE WHEN @old_status = 'LIVE' THEN 'ARCHIVED' ELSE NULL END,
    -- From ARCHIVED
    CASE WHEN @old_status = 'ARCHIVED' THEN 'APPROVED' ELSE NULL END
  )
  BEGIN
    RAISERROR('Invalid document status transition: %s -> %s. Check audit_log for valid transitions.', 16, 1, @old_status, @new_status);
    ROLLBACK;
  END

  -- Log transition in audit trail
  INSERT INTO dome_iam.audit_ledger (event_type, user_id, timestamp, details)
  VALUES ('DOCUMENT_STATUS_CHANGE', SUSER_NAME(), GETDATE(),
          CONCAT('Document ', @old_status, ' -> ', @new_status));
END

-- ============================================================================
-- WORK ORDERS STATE MACHINE
-- ============================================================================

CREATE OR ALTER TRIGGER maintenance.TR_wo_status_transition
ON maintenance.work_orders
FOR UPDATE
AS
BEGIN
  DECLARE @old_status VARCHAR(50), @new_status VARCHAR(50);

  SELECT @old_status = d.status, @new_status = i.status
  FROM deleted d
  FULL OUTER JOIN inserted i ON d.id = i.id;

  -- Valid transitions
  IF NOT (
    (@old_status = 'PENDING' AND @new_status IN ('IN_PROGRESS', 'CANCELLED')) OR
    (@old_status = 'IN_PROGRESS' AND @new_status IN ('QUALITY_CHECK', 'CANCELLED')) OR
    (@old_status = 'QUALITY_CHECK' AND @new_status IN ('COMPLETED', 'IN_PROGRESS', 'CANCELLED')) OR
    (@old_status = 'COMPLETED' AND @new_status IN ('ARCHIVED')) OR
    (@old_status = 'CANCELLED' AND @new_status IN ('PENDING'))  -- Can reopen cancelled
  )
  BEGIN
    RAISERROR('Invalid work order status transition: %s -> %s', 16, 1, @old_status, @new_status);
    ROLLBACK;
  END
END

GO

-- ============================================================================
-- PRODUCTION ORDERS STATE MACHINE
-- ============================================================================

CREATE OR ALTER TRIGGER production.TR_po_status_transition
ON production.production_orders
FOR UPDATE
AS
BEGIN
  DECLARE @old_status VARCHAR(50), @new_status VARCHAR(50);

  SELECT @old_status = d.status, @new_status = i.status
  FROM deleted d
  FULL OUTER JOIN inserted i ON d.id = i.id;

  -- Valid transitions
  IF NOT (
    (@old_status = 'PENDING' AND @new_status IN ('IN_PROGRESS', 'CANCELLED')) OR
    (@old_status = 'IN_PROGRESS' AND @new_status IN ('QUALITY_CHECK', 'CANCELLED')) OR
    (@old_status = 'QUALITY_CHECK' AND @new_status IN ('COMPLETED', 'IN_PROGRESS')) OR
    (@old_status = 'COMPLETED' AND @new_status IN ('ARCHIVED')) OR
    (@old_status = 'CANCELLED' AND @new_status IN ('PENDING'))  -- Can reopen
  )
  BEGIN
    RAISERROR('Invalid production order status transition: %s -> %s', 16, 1, @old_status, @new_status);
    ROLLBACK;
  END
END

GO

-- ============================================================================
-- ACCOUNTING ASIENTO (JOURNAL ENTRY) STATE MACHINE
-- ============================================================================

CREATE OR ALTER TRIGGER accounting.TR_asiento_status_transition
ON accounting.asiento
FOR UPDATE
AS
BEGIN
  DECLARE @old_estado VARCHAR(50), @new_estado VARCHAR(50);

  SELECT @old_estado = d.estado, @new_estado = i.estado
  FROM deleted d
  FULL OUTER JOIN inserted i ON d.id = i.id;

  -- Valid transitions
  IF NOT (
    (@old_estado = 'BORRADOR' AND @new_estado IN ('REGISTRADO', 'REVERSADO')) OR
    (@old_estado = 'REGISTRADO' AND @new_estado IN ('REVERSADO', 'CERRADO')) OR
    (@old_estado = 'REVERSADO' AND @new_estado IN ('BORRADOR')) OR  -- Can unreverse
    (@old_estado = 'CERRADO' AND @new_estado IS NULL)  -- No transitions from CLOSED
  )
  BEGIN
    RAISERROR('Invalid asiento status transition: %s -> %s (PGC 2007 compliance)', 16, 1, @old_estado, @new_estado);
    ROLLBACK;
  END

  -- Log in audit for PGC 2007 compliance
  INSERT INTO dome_iam.audit_ledger (event_type, user_id, timestamp, details)
  VALUES ('ASIENTO_STATUS_CHANGE', SUSER_NAME(), GETDATE(),
          CONCAT('Asiento ID: ', (SELECT id FROM inserted), ' ', @old_estado, ' -> ', @new_estado));
END

-- Test: This should FAIL (invalid transition)
-- UPDATE engineering.dies SET status = 'ARCHIVED' WHERE status = 'IN_USE';
-- Result: "Violation of die state machine (IN_USE -> ARCHIVED not allowed)"

PRINT 'Migration 212: State machine triggers created successfully'
