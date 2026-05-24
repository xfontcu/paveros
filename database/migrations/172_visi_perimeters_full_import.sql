-- ============================================================================
-- Migración 172: Columnas de perímetro y metadata VISI para full-import
-- PaverBD v27 — Automatización VISI → BD
-- ============================================================================

-- ── 1. Nuevas columnas en part_analysis ─────────────────────────────────────
IF NOT EXISTS (
    SELECT 1 FROM sys.columns 
    WHERE object_id = OBJECT_ID('engineering.part_analysis') 
      AND name = 'cutting_perimeter_mm'
)
BEGIN
    ALTER TABLE engineering.part_analysis ADD
        cutting_perimeter_mm FLOAT NULL,
        exterior_perimeter_mm FLOAT NULL,
        visi_color_id INT NULL,
        visi_body_name NVARCHAR(200) NULL,
        num_faces INT NULL;
    PRINT '✅ part_analysis: columnas de perímetro y metadata VISI añadidas.';
END
ELSE
    PRINT '⏭ part_analysis: columnas de perímetro ya existen.';
GO

-- ── 2. Nuevas columnas en die_components ────────────────────────────────────
IF NOT EXISTS (
    SELECT 1 FROM sys.columns 
    WHERE object_id = OBJECT_ID('engineering.die_components') 
      AND name = 'visi_image_path'
)
BEGIN
    ALTER TABLE engineering.die_components ADD
        visi_image_path NVARCHAR(500) NULL,
        visi_last_sync_at DATETIME2 NULL,
        visi_body_name NVARCHAR(200) NULL;
    PRINT '✅ die_components: columnas de imagen y sync VISI añadidas.';
END
ELSE
    PRINT '⏭ die_components: columnas VISI ya existen.';
GO

-- ── 3. Tabla de log de importación completa ─────────────────────────────────
IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE name = 'visi_full_import_log' AND schema_id = SCHEMA_ID('engineering'))
BEGIN
    CREATE TABLE engineering.visi_full_import_log (
        id UNIQUEIDENTIFIER DEFAULT NEWID() PRIMARY KEY,
        die_id UNIQUEIDENTIFIER NOT NULL,
        die_number NVARCHAR(50) NOT NULL,
        source_wkf_path NVARCHAR(500) NULL,
        components_detected INT NOT NULL DEFAULT 0,
        components_imported INT NOT NULL DEFAULT 0,
        images_captured INT NOT NULL DEFAULT 0,
        perimeters_calculated INT NOT NULL DEFAULT 0,
        import_method NVARCHAR(30) NOT NULL DEFAULT 'vba_com',  -- vba_com, xml_fallback, manual
        duration_seconds FLOAT NULL,
        error_message NVARCHAR(MAX) NULL,
        imported_by UNIQUEIDENTIFIER NULL,
        imported_at DATETIME2 DEFAULT SYSDATETIME(),
        is_active BIT DEFAULT 1,

        CONSTRAINT FK_visi_full_import_die FOREIGN KEY (die_id) 
            REFERENCES engineering.dies(id)
    );

    CREATE NONCLUSTERED INDEX IX_visi_full_import_die 
        ON engineering.visi_full_import_log(die_id, imported_at DESC);

    PRINT '✅ Tabla engineering.visi_full_import_log creada.';
END
ELSE
    PRINT '⏭ Tabla engineering.visi_full_import_log ya existe.';
GO

-- ── 4. Registro de migración ────────────────────────────────────────────────
IF NOT EXISTS (SELECT 1 FROM dbo.migration_log WHERE migration_id = 172)
BEGIN
    INSERT INTO dbo.migration_log (migration_id, description, applied_at)
    VALUES (172, 'VISI perimeters + full import: cutting_perimeter_mm, exterior_perimeter_mm, visi_image_path, visi_full_import_log', SYSDATETIME());
    PRINT '✅ Migración 172 registrada.';
END
GO

PRINT '════════════════════════════════════════════════════════';
PRINT '  Migración 172 completada — VISI perímetros + full import';
PRINT '════════════════════════════════════════════════════════';
