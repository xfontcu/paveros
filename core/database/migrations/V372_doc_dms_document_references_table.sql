-- =============================================================================
-- V372: MS_Description en la TABLA dms.document_references (no solo columnas)
-- =============================================================================
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = N'372')
BEGIN
    PRINT 'V372 ya aplicada. Saltando.';
    SET NOEXEC ON;
END
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.extended_properties
    WHERE major_id = OBJECT_ID('dms.document_references') AND minor_id = 0 AND name = 'MS_Description'
)
BEGIN
    EXEC sys.sp_addextendedproperty
        @name=N'MS_Description',
        @value=N'Tabla maestra de referencias entre documentos del DMS y entidades de negocio (manufacturing_orders, work_orders, etc.). Soporta tipos: CLOSURE/APPROVAL/EVIDENCE/ATTACHMENT/SIGNATURE/AUDIT_TRAIL. Cierra Regresion V26 R2 (Exp.14 Escriba). El trigger maintenance.trg_mfg_order_closure_doc_required exige al menos un documento CLOSURE al cerrar una OF posterior al cutoff V371.',
        @level0type=N'SCHEMA', @level0name=N'dms',
        @level1type=N'TABLE',  @level1name=N'document_references';
    PRINT 'MS_Description añadida a tabla dms.document_references.';
END
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = N'372')
BEGIN
    INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, error_message, created_at, created_by, modified_at, modified_by)
    VALUES (N'372', N'V372_doc_dms_document_references_table.sql', N'SHA256_V372_DOC_DR',
            SUSER_SNAME(), SYSUTCDATETIME(), 1, NULL,
            SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
    PRINT 'V372 OK.';
END
GO

SET NOEXEC OFF;
GO
