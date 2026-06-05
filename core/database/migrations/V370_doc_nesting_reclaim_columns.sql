-- =============================================================================
-- V370: Documentacion MS_Description columnas engineering.nesting_reclaim
-- =============================================================================
-- V369 creó la tabla pero no documentó las 17 columnas (omisión, no defecto).
-- INV-DOC-100 detectó 17 columnas sin doc tras V369. V370 lo corrige.
-- =============================================================================

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = N'370')
BEGIN
    PRINT 'V370 ya aplicada. Saltando.';
    SET NOEXEC ON;
END
GO

DECLARE @docs TABLE (col SYSNAME, descr NVARCHAR(MAX));
INSERT INTO @docs VALUES
('id',                    N'PK uniqueidentifier autogenerado. NEWSEQUENTIALID para evitar fragmentación de índice clustered.'),
('strip_design_id',       N'FK a engineering.strip_designs(id) — diseño del nesting de origen.'),
('of_component_phase_id', N'FK a maintenance.of_component_phases(id) — fase F105 RECLAIM que generó este retal (opcional).'),
('reclaim_code',          N'Código único legible del retal dentro de la empresa. Único por (reclaim_code, company_id).'),
('material_grade',        N'Grado de material noble (ej: D2, 1.2379, AISI H13). Permite filtrar retal por compatibilidad química.'),
('dimensions_mm_json',    N'Dimensiones JSON del retal (largo, ancho, espesor, geometría). ISJSON=1.'),
('weight_kg',             N'Peso en kg del retal. Para cálculos de coste residual y huella material.'),
('estimated_value_eur',   N'Valor estimado en EUR del retal (peso * precio_material). Para JIT y rentabilidad.'),
('status',                N'Estado de inventario: AVAILABLE/RESERVED/CONSUMED/SCRAPPED/EXPIRED.'),
('location_bin',          N'Ubicación física en almacén (estanterías, bins).'),
('notes',                 N'Notas libres del operario o supervisor.'),
('is_active',             N'Soft delete. 0 elimina la fila sin perder histórico ni auditoría.'),
('created_at',            N'Timestamp de creación (UTC). SYSUTCDATETIME por defecto.'),
('created_by',            N'Login que creó la fila.'),
('modified_at',           N'Timestamp última modificación (UTC).'),
('modified_by',           N'Login que modificó por última vez.'),
('company_id',            N'FK box00_adn.companies. Multi-tenancy y RLS.');

DECLARE @col SYSNAME, @descr NVARCHAR(MAX);
DECLARE c CURSOR LOCAL FAST_FORWARD FOR SELECT col, descr FROM @docs;
OPEN c; FETCH NEXT FROM c INTO @col, @descr;
WHILE @@FETCH_STATUS = 0
BEGIN
    IF NOT EXISTS (SELECT 1 FROM sys.extended_properties
                   WHERE major_id=OBJECT_ID('engineering.nesting_reclaim')
                     AND minor_id=COLUMNPROPERTY(OBJECT_ID('engineering.nesting_reclaim'), @col, 'ColumnId')
                     AND name='MS_Description')
    BEGIN
        DECLARE @sv SQL_VARIANT = CAST(@descr AS NVARCHAR(3750));
        EXEC sys.sp_addextendedproperty
            @name=N'MS_Description', @value=@sv,
            @level0type=N'SCHEMA', @level0name=N'engineering',
            @level1type=N'TABLE',  @level1name=N'nesting_reclaim',
            @level2type=N'COLUMN', @level2name=@col;
    END
    FETCH NEXT FROM c INTO @col, @descr;
END
CLOSE c; DEALLOCATE c;
PRINT 'MS_Description añadida a 17 columnas de nesting_reclaim.';
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = N'370')
BEGIN
    INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, error_message, created_at, created_by, modified_at, modified_by)
    VALUES (N'370', N'V370_doc_nesting_reclaim_columns.sql', N'SHA256_V370_DOC_NR',
            SUSER_SNAME(), SYSUTCDATETIME(), 1, NULL,
            SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
    PRINT 'V370 OK: 17 columnas nesting_reclaim documentadas.';
END
GO

SET NOEXEC OFF;
GO
