-- =============================================================================
-- V606 — Tabla maestra master.mdct_component_types (Manual MDCT v6.4)
-- =============================================================================
-- Director 2026-05-31: "los componentes tienen que ser lo mismo que aparecen
-- en el Manual, tienes que crear una nueva tabla maestra con los tipos de
-- componentes de troqueles, los que aparecen en el manual. Estos datos son
-- los que tienen que aparecer en el cuadro de diálogo donde rellenas las
-- características de los componentes de los troqueles."
--
-- TABLA: master.mdct_component_types (schema master = catálogo maestro)
-- DROPDOWN: alimenta ComponentNew "Tipo MDCT" (frontend)
-- VÍNCULO: cada tipo apunta a un rango engineering.mdct_position_ranges
-- SEED INICIAL: tipos derivados de V476 (manual_section + notes).
--               COMPLETAR cuando Director suba PDF/DOCX manual v6.4 oficial.
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

PRINT '════ V606 START ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' ════';
GO

-- ─── F1. Schema master (idempotente) ─────────────────────────────────────────
IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = 'master')
    EXEC('CREATE SCHEMA master AUTHORIZATION dbo');
GO

-- ─── F2. Tabla maestra ──────────────────────────────────────────────────────
IF OBJECT_ID('master.mdct_component_types') IS NULL
BEGIN
    CREATE TABLE master.mdct_component_types (
        id                   INT IDENTITY(1,1) NOT NULL,
        code                 VARCHAR(50)   NOT NULL,         -- snake_case_unique (placa_base_comun)
        name_es              NVARCHAR(120) NOT NULL,         -- nombre Director-facing
        name_en              NVARCHAR(120) NULL,             -- para PaverOS i18n
        manual_section       VARCHAR(15)   NOT NULL,         -- '4.3.5', '4.3.7', ...
        mdct_range_id        INT           NOT NULL,         -- FK a mdct_position_ranges
        default_material     VARCHAR(50)   NULL,             -- ST-52, 1.2379, DIN 912 8.8/12.9
        default_hardness     VARCHAR(30)   NULL,             -- '60-62 HRc' o NULL
        is_normalized        BIT           NOT NULL DEFAULT 0, -- tornillería/pasadores/casquillos
        typical_min_qty      INT           NULL,             -- cantidad típica por troquel (orientativo)
        notes                NVARCHAR(500) NULL,
        sort_order           INT           NOT NULL DEFAULT 0,
        is_active            BIT           NOT NULL DEFAULT 1,
        created_at           DATETIME2(3)  NOT NULL DEFAULT SYSUTCDATETIME(),
        modified_at          DATETIME2(3)  NOT NULL DEFAULT SYSUTCDATETIME(),
        CONSTRAINT PK_mdct_component_types PRIMARY KEY CLUSTERED (id),
        CONSTRAINT UQ_mdct_component_types_code UNIQUE (code),
        CONSTRAINT FK_mdct_component_types_range
            FOREIGN KEY (mdct_range_id) REFERENCES engineering.mdct_position_ranges(id)
    );
    PRINT '  [F2] master.mdct_component_types creada';
END
ELSE PRINT '  [F2] master.mdct_component_types ya existía';
GO

-- ─── F3. Seed inicial (idempotente MERGE) ───────────────────────────────────
-- Tipos canónicos derivados de V476.notes + manual_section.
-- COMPLETAR cuando Director suba PDF/DOCX manual v6.4 oficial.
;WITH range_lookup AS (
    SELECT id, layer, sub_category FROM engineering.mdct_position_ranges WHERE is_active = 1
)
MERGE master.mdct_component_types AS tgt
USING (VALUES
    -- INFERIOR (1001-1999)
    ('placa_base_comun',        N'Placa Base Común',           N'Common Base Plate',          '4.3.5',  'INFERIOR',   'Placa',           'ST-52',                  NULL,        0,  1,  N'Placa base estructural del troquel (capa inferior). Manual §4.3.5'),
    ('placa_matriz',            N'Placa Matriz',               N'Die Plate',                  '4.3.7',  'INFERIOR',   'Postizo Corte',   '1.2379',                 '60-62 HRc', 0,  NULL, N'Postizo de corte inferior (placa matriz). Manual §4.3.7'),
    ('postizo_doblado_inf',     N'Postizo Doblado Inferior',   N'Bending Insert (Lower)',     '4.3.24', 'INFERIOR',   'Postizo Doblado', '1.2379',                 '60-62 HRc', 0,  NULL, N'Postizo de doblado capa inferior. Manual §4.3.24'),
    ('tornillo_inf',            N'Tornillo DIN 912 (Inf.)',    N'Screw DIN 912 (Lower)',      '4.3.28', 'INFERIOR',   'Normalizado',     'DIN 912 8.8/12.9',       NULL,        1,  4,    N'Tornillo cabeza Allen DIN 912 capa inferior. Manual §4.3.28'),
    ('pasador_inf',             N'Pasador DIN 6325 (Inf.)',    N'Dowel Pin DIN 6325 (Lower)', '4.3.28', 'INFERIOR',   'Normalizado',     'DIN 6325',               NULL,        1,  2,    N'Pasador de posicionado capa inferior. Manual §4.3.28'),
    ('casquillo_guiado_inf',    N'Casquillo Guiado (Inf.)',    N'Guide Bushing (Lower)',      '4.3.28', 'INFERIOR',   'Normalizado',     'DIN 9831',               NULL,        1,  4,    N'Casquillo de guiado capa inferior. Manual §4.3.28'),
    ('casquillo_corte',         N'Casquillo de Corte',         N'Cutting Bushing',            '4.3.28', 'INFERIOR',   'Normalizado',     '1.2379',                 '60-62 HRc', 1,  NULL, N'Casquillo de corte (alojamiento punzones de corte). Manual §4.3.28'),
    ('casquillo_doblado',       N'Casquillo de Doblado',       N'Bending Bushing',            '4.3.28', 'INFERIOR',   'Normalizado',     '1.2379',                 '60-62 HRc', 1,  NULL, N'Casquillo de doblado (alojamiento punzones de doblado). Manual §4.3.28'),

    -- INTERMEDIA (2000-2999)
    ('placa_intermedia',        N'Placa Intermedia',           N'Intermediate Plate',         '4.3.19', 'INTERMEDIA', 'Placa',           'ST-52',                  NULL,        0,  1,    N'Placa intermedia estructural. Manual §4.3.19'),
    ('postizo_doblado_int',     N'Postizo Doblado Intermedio', N'Bending Insert (Inter.)',    '4.3.24', 'INTERMEDIA', 'Postizo Doblado', '1.2379',                 '60-62 HRc', 0,  NULL, N'Postizo de doblado capa intermedia. Manual §4.3.24'),
    ('tornillo_int',            N'Tornillo DIN 912 (Int.)',    N'Screw DIN 912 (Inter.)',     '4.3.28', 'INTERMEDIA', 'Normalizado',     'DIN 912 8.8/12.9',       NULL,        1,  4,    N'Tornillo cabeza Allen DIN 912 capa intermedia. Manual §4.3.28'),
    ('pasador_int',             N'Pasador DIN 6325 (Int.)',    N'Dowel Pin DIN 6325 (Inter.)','4.3.28', 'INTERMEDIA', 'Normalizado',     'DIN 6325',               NULL,        1,  2,    N'Pasador de posicionado capa intermedia. Manual §4.3.28'),
    ('casquillo_guiado_int',    N'Casquillo Guiado (Int.)',    N'Guide Bushing (Inter.)',     '4.3.28', 'INTERMEDIA', 'Normalizado',     'DIN 9831',               NULL,        1,  4,    N'Casquillo de guiado capa intermedia. Manual §4.3.28'),

    -- SUPERIOR (3000-3999)
    ('placa_superior',          N'Placa Superior / Tapa',      N'Upper Plate / Cap',          '4.3.20', 'SUPERIOR',   'Placa',           'ST-52',                  NULL,        0,  1,    N'Placa superior / tapa troquel. Manual §4.3.20 y §4.3.25'),
    ('punzon_corte',            N'Punzón de Corte',            N'Cutting Punch',              '4.3.9',  'SUPERIOR',   'Punzón',          '1.2379',                 '60-62 HRc', 0,  NULL, N'Punzón de corte capa superior. Manual §4.3.9'),
    ('punzon_doblado',          N'Punzón de Doblado',          N'Bending Punch',              '4.3.24', 'SUPERIOR',   'Punzón',          '1.2379',                 '60-62 HRc', 0,  NULL, N'Punzón de doblado capa superior. Manual §4.3.24'),
    ('tornillo_sup',            N'Tornillo DIN 912 (Sup.)',    N'Screw DIN 912 (Upper)',      '4.3.28', 'SUPERIOR',   'Normalizado',     'DIN 912 8.8/12.9',       NULL,        1,  4,    N'Tornillo cabeza Allen DIN 912 capa superior. Manual §4.3.28'),
    ('pasador_sup',             N'Pasador DIN 6325 (Sup.)',    N'Dowel Pin DIN 6325 (Upper)', '4.3.28', 'SUPERIOR',   'Normalizado',     'DIN 6325',               NULL,        1,  2,    N'Pasador de posicionado capa superior. Manual §4.3.28'),
    ('columna_guiado',          N'Columna de Guiado',          N'Guide Column',               '4.3.28', 'SUPERIOR',   'Normalizado',     'DIN 9825',               NULL,        1,  4,    N'Columna de guiado entre capas. Manual §4.3.28'),
    ('punzon_normalizado',      N'Punzón Normalizado',         N'Standardized Punch',         '4.3.28', 'SUPERIOR',   'Normalizado',     '1.2379',                 '60-62 HRc', 1,  NULL, N'Punzón normalizado catálogo (Fibro/Meusburger). Manual §4.3.28')
) AS src(code, name_es, name_en, manual_section, layer, sub_category, default_material, default_hardness, is_normalized, typical_min_qty, notes)
ON tgt.code = src.code
WHEN NOT MATCHED BY TARGET THEN
    INSERT (code, name_es, name_en, manual_section, mdct_range_id, default_material, default_hardness, is_normalized, typical_min_qty, notes, sort_order)
    SELECT src.code, src.name_es, src.name_en, src.manual_section,
           (SELECT id FROM range_lookup WHERE layer = src.layer AND sub_category = src.sub_category),
           src.default_material, src.default_hardness, src.is_normalized, src.typical_min_qty, src.notes,
           CASE src.layer WHEN 'INFERIOR' THEN 100 WHEN 'INTERMEDIA' THEN 200 WHEN 'SUPERIOR' THEN 300 END
WHEN MATCHED THEN
    UPDATE SET
        name_es          = src.name_es,
        name_en          = src.name_en,
        manual_section   = src.manual_section,
        default_material = src.default_material,
        default_hardness = src.default_hardness,
        is_normalized    = src.is_normalized,
        typical_min_qty  = src.typical_min_qty,
        notes            = src.notes,
        modified_at      = SYSUTCDATETIME();
PRINT '  [F3] 20 tipos canónicos MDCT v6.4 sembrados (SEED INICIAL — completar con manual oficial)';
GO

-- ─── F4. ALTER die_components añadir FK opcional ────────────────────────────
IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('engineering.die_components')
      AND name = 'mdct_component_type_id'
)
BEGIN
    ALTER TABLE engineering.die_components
        ADD mdct_component_type_id INT NULL
            CONSTRAINT FK_die_components_mdct_type
                REFERENCES master.mdct_component_types(id);
    PRINT '  [F4] engineering.die_components.mdct_component_type_id añadida (FK)';
END
ELSE PRINT '  [F4] engineering.die_components.mdct_component_type_id ya existía';
GO

-- ─── F5. Índice para lookup rápido por type_id ──────────────────────────────
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = 'IX_die_components_mdct_type'
      AND object_id = OBJECT_ID('engineering.die_components')
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_die_components_mdct_type
        ON engineering.die_components(mdct_component_type_id)
        WHERE mdct_component_type_id IS NOT NULL;
    PRINT '  [F5] IX_die_components_mdct_type creado';
END
GO

-- ─── F6. Invariante: todo tipo MDCT debe estar en un rango activo ───────────
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code='INV-MDCT-TYPE-RANGE-VALID')
BEGIN
    INSERT INTO dbo.business_invariants
        (id, code, name, description, category, ers_section, biblia_reference,
         enforcement_mechanism, verification_query, violation_severity, is_active, created_at)
    VALUES (
        NEWID(),
        'INV-MDCT-TYPE-RANGE-VALID',
        'master.mdct_component_types FK a mdct_position_ranges activos',
        N'Todo tipo de componente MDCT v6.4 debe apuntar a un rango de posición
          activo del manual §4.3.1. Sin tipo huérfano ni rango deshabilitado.',
        'integrity', 'BD', N'V606 Director 2026-05-31 Manual MDCT v6.4 maestro',
        N'No existe tipo MDCT activo apuntando a rango deshabilitado.',
        N'SELECT COUNT(*) AS violations FROM master.mdct_component_types t '
        + N'INNER JOIN engineering.mdct_position_ranges r ON r.id = t.mdct_range_id '
        + N'WHERE t.is_active = 1 AND r.is_active = 0',
        'HIGH', 1, SYSUTCDATETIME()
    );
    PRINT '  [F6] INV-MDCT-TYPE-RANGE-VALID registrado';
END
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='606')
INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
VALUES ('606', 'V606_master_mdct_component_types.sql', '__V606_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
GO

PRINT '════ V606 DONE — master.mdct_component_types + FK die_components + INV ════';
GO
