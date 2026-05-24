-- MIGRATION 216: Clone Die Atomic Procedure
-- PROMPT 5: Clonación Atómica - ACID-compliant clone_die_version procedure
-- Created: 2026-04-19

USE PaverBD;

CREATE PROCEDURE engineering.sp_clone_die_version
  @source_die_id UNIQUEIDENTIFIER,
  @new_die_name NVARCHAR(255),
  @created_by UNIQUEIDENTIFIER,
  @new_die_id UNIQUEIDENTIFIER OUTPUT
AS
BEGIN
  SET NOCOUNT ON;

  BEGIN TRY
    BEGIN TRANSACTION;

    -- Validate source die exists
    IF NOT EXISTS (SELECT 1 FROM engineering.dies WHERE id = @source_die_id)
    BEGIN
      RAISERROR('Source die not found', 16, 1);
    END

    -- Generate new die ID
    SET @new_die_id = NEWID();

    -- Clone main die record
    INSERT INTO engineering.dies (id, name, code, status, homologation_status, created_by, created_at, company_id, is_active)
    SELECT
      @new_die_id,
      @new_die_name,
      CONCAT(code, '-V', CAST(DATEDIFF(SECOND, '2000-01-01', GETUTCDATE()) AS NVARCHAR)),
      status,
      homologation_status,
      @created_by,
      GETUTCDATE(),
      company_id,
      1
    FROM engineering.dies
    WHERE id = @source_die_id;

    -- Clone die components
    INSERT INTO engineering.die_components (id, die_id, component_def_id, position, category, created_by)
    SELECT
      NEWID(),
      @new_die_id,
      component_def_id,
      position,
      category,
      @created_by
    FROM engineering.die_components
    WHERE die_id = @source_die_id;

    -- Clone die specifications
    INSERT INTO engineering.die_specs (id, die_id, specification_type, spec_value, tolerance, created_by)
    SELECT
      NEWID(),
      @new_die_id,
      specification_type,
      spec_value,
      tolerance,
      @created_by
    FROM engineering.die_specs
    WHERE die_id = @source_die_id;

    -- Log cloning to audit
    INSERT INTO audit.audit_ledger (entity_type, entity_id, action, changed_by, timestamp, details, company_id)
    SELECT
      'DIE_CLONE',
      @new_die_id,
      'ATOMIC_CLONE',
      @created_by,
      GETUTCDATE(),
      CONCAT('Cloned from die: ', @source_die_id),
      (SELECT company_id FROM engineering.dies WHERE id = @source_die_id)
    ;

    COMMIT TRANSACTION;

    PRINT CONCAT('Die cloned successfully. New ID: ', CAST(@new_die_id AS NVARCHAR(36)));

  END TRY
  BEGIN CATCH
    ROLLBACK TRANSACTION;
    RAISERROR('Clone operation failed. All changes rolled back.', 16, 1);
  END CATCH
END;

PRINT 'MIGRATION 216 COMPLETED: sp_clone_die_version procedure created (ACID-compliant)';
