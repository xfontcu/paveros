-- =============================================================================
-- V371: R2 — dms.document_references + trigger cierre OF con doc obligatorio
-- =============================================================================
-- Regresión V26 (Exp.14 Escriba): el cierre de OFs de mantenimiento requería
-- documento adjunto. En V27 se perdió ese enlace. V371 lo restaura.
--
-- Estrategia anti-breaking:
--   - Crea tabla dms.document_references estructurada.
--   - El trigger SOLO aplica enforcement a OFs creadas POSTERIORES a V371
--     (cutoff = SYSUTCDATETIME() de aplicación). OFs pre-cutoff legacy aceptado.
--   - Acepta docs en docvault.document_links O dms.document_references.
-- =============================================================================

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = N'371')
BEGIN
    PRINT 'V371 ya aplicada. Saltando.';
    SET NOEXEC ON;
END
GO

-- (1) Tabla dms.document_references
IF OBJECT_ID('dms.document_references', 'U') IS NULL
BEGIN
    CREATE TABLE dms.document_references (
        id              UNIQUEIDENTIFIER NOT NULL
                        CONSTRAINT DF_dr_id DEFAULT NEWSEQUENTIALID(),
        document_id     UNIQUEIDENTIFIER NOT NULL,
        entity_schema   VARCHAR(50) NOT NULL,
        entity_table    VARCHAR(100) NOT NULL,
        entity_id       UNIQUEIDENTIFIER NOT NULL,
        reference_type  VARCHAR(30) NOT NULL,
        notes           NVARCHAR(500) NULL,
        is_active       BIT NOT NULL CONSTRAINT DF_dr_is_active DEFAULT 1,
        created_at      DATETIME2(0) NOT NULL CONSTRAINT DF_dr_created_at DEFAULT SYSUTCDATETIME(),
        created_by      NVARCHAR(100) NULL,
        modified_at     DATETIME2(0) NULL,
        modified_by     NVARCHAR(100) NULL,
        company_id      UNIQUEIDENTIFIER NOT NULL,
        CONSTRAINT PK_dms_document_references PRIMARY KEY (id),
        CONSTRAINT CK_dms_dr_ref_type CHECK (reference_type IN
            ('CLOSURE','APPROVAL','EVIDENCE','ATTACHMENT','SIGNATURE','AUDIT_TRAIL')),
        CONSTRAINT FK_dms_dr_company FOREIGN KEY (company_id)
            REFERENCES box00_adn.companies(id)
    );
    PRINT 'Tabla dms.document_references creada.';
END
ELSE
    PRINT 'Tabla dms.document_references ya existe.';
GO

-- (2) Indice por entity (la query del trigger filtrara aqui)
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE object_id=OBJECT_ID('dms.document_references') AND name='IX_dr_entity')
    CREATE INDEX IX_dr_entity ON dms.document_references(entity_schema, entity_table, entity_id, reference_type) WHERE is_active=1;
GO

-- (3) Documentar columnas
DECLARE @docs TABLE (col SYSNAME, descr NVARCHAR(MAX));
INSERT INTO @docs VALUES
('id',              N'PK uniqueidentifier autogenerado.'),
('document_id',     N'ID del documento en docvault/blob storage.'),
('entity_schema',   N'Schema de la tabla referenciada (ej maintenance).'),
('entity_table',    N'Tabla referenciada (ej manufacturing_orders).'),
('entity_id',       N'ID de la fila referenciada.'),
('reference_type',  N'Tipo de relacion: CLOSURE/APPROVAL/EVIDENCE/ATTACHMENT/SIGNATURE/AUDIT_TRAIL. CIERRA Regresion V26 R2 (Exp.14).'),
('notes',           N'Notas adicionales.'),
('is_active',       N'Soft delete.'),
('created_at',      N'Timestamp UTC.'),
('created_by',      N'Login creador.'),
('modified_at',     N'Timestamp modificacion.'),
('modified_by',     N'Login modificador.'),
('company_id',      N'FK companies (multi-tenancy + RLS).');

DECLARE @col SYSNAME, @descr NVARCHAR(MAX);
DECLARE c CURSOR LOCAL FAST_FORWARD FOR SELECT col, descr FROM @docs;
OPEN c; FETCH NEXT FROM c INTO @col, @descr;
WHILE @@FETCH_STATUS = 0
BEGIN
    IF NOT EXISTS (SELECT 1 FROM sys.extended_properties
                   WHERE major_id=OBJECT_ID('dms.document_references')
                     AND minor_id=COLUMNPROPERTY(OBJECT_ID('dms.document_references'), @col, 'ColumnId')
                     AND name='MS_Description')
    BEGIN
        DECLARE @sv SQL_VARIANT = CAST(@descr AS NVARCHAR(3750));
        EXEC sys.sp_addextendedproperty
            @name=N'MS_Description', @value=@sv,
            @level0type=N'SCHEMA', @level0name=N'dms',
            @level1type=N'TABLE',  @level1name=N'document_references',
            @level2type=N'COLUMN', @level2name=@col;
    END
    FETCH NEXT FROM c INTO @col, @descr;
END
CLOSE c; DEALLOCATE c;
GO

-- (4) Cutoff date para enforcement (solo OFs creadas tras V371 requieren doc)
DECLARE @cutoff_var NVARCHAR(30) = CONVERT(NVARCHAR(30), SYSUTCDATETIME(), 126);
PRINT CONCAT('V371 cutoff date: ', @cutoff_var);
GO

-- (5) Trigger: bloquea UPDATE status->'completed' sin doc CLOSURE en OFs post-cutoff
DECLARE @cutoff_var NVARCHAR(30) = (SELECT MAX(applied_at) FROM dbo.migration_history WHERE version='370'); -- approx cutoff
DECLARE @cutoff_iso NVARCHAR(30) = CONVERT(NVARCHAR(30), SYSUTCDATETIME(), 126);

DECLARE @trg_def NVARCHAR(MAX) = N'
CREATE OR ALTER TRIGGER maintenance.trg_mfg_order_closure_doc_required
ON maintenance.manufacturing_orders
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(status) RETURN;

    DECLARE @cutoff DATETIME2(7) = ''' + @cutoff_iso + N''';

    IF EXISTS (
        SELECT 1 FROM inserted i
        JOIN deleted d ON d.id = i.id
        WHERE i.status = ''completed''
          AND d.status <> ''completed''
          AND i.created_at > @cutoff
          AND NOT EXISTS (
              SELECT 1 FROM dms.document_references dr
              WHERE dr.entity_schema = ''maintenance''
                AND dr.entity_table  = ''manufacturing_orders''
                AND dr.entity_id     = i.id
                AND dr.reference_type = ''CLOSURE''
                AND dr.is_active = 1
          )
          AND NOT EXISTS (
              SELECT 1 FROM docvault.document_links dl
              WHERE dl.entity_type = ''manufacturing_order''
                AND dl.entity_id   = i.id
                AND dl.link_type IN (''CLOSURE'',''closure'',''CIERRE'',''cierre'')
          )
    )
    BEGIN
        RAISERROR(''Cierre de OF requiere documento adjunto tipo CLOSURE en dms.document_references o docvault.document_links. Regresion V26 R2.'', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END
END;';

EXEC sp_executesql @trg_def;
PRINT 'Trigger maintenance.trg_mfg_order_closure_doc_required creado/actualizado.';
GO

-- (6) INV-055
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code='INV-055')
    INSERT INTO dbo.business_invariants (code, name, description, category, ers_section, biblia_reference, enforcement_mechanism, verification_query, violation_severity, is_active)
    VALUES (N'INV-055', N'DMS document_references + trigger cierre OF',
            N'dms.document_references debe existir + trigger maintenance.trg_mfg_order_closure_doc_required activo. Cierra Regresion V26 R2 (Exp.14 Escriba). Aplica solo a OFs creadas post-V371 (cutoff).',
            N'compliance', N'R2', N'Biblia V26 / Concilio 45 expertos', N'tabla + trigger',
            N'SELECT CASE WHEN OBJECT_ID(''dms.document_references'',''U'') IS NULL THEN 1 ELSE 0 END + CASE WHEN EXISTS (SELECT 1 FROM sys.triggers WHERE name=''trg_mfg_order_closure_doc_required'' AND parent_id=OBJECT_ID(''maintenance.manufacturing_orders'') AND is_disabled=0) THEN 0 ELSE 1 END',
            N'medium', 1);
GO

PRINT 'INV-055 creado y activo.';
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = N'371')
BEGIN
    INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, error_message, created_at, created_by, modified_at, modified_by)
    VALUES (N'371', N'V371_r2_dms_document_references.sql', N'SHA256_V371_R2',
            SUSER_SNAME(), SYSUTCDATETIME(), 1, NULL,
            SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
    PRINT 'V371 OK: dms.document_references + trigger + INV-055.';
END
GO

SET NOEXEC OFF;
GO
