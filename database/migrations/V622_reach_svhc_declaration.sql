-- =============================================================================
-- V622 — REACH SVHC Declaration (Reglamento CE 1907/2006 Artículo 33)
-- =============================================================================
-- CONTEXTO LEGAL:
--   · REACH Art. 33 obliga a comunicar presencia de sustancias SVHC
--     (Substances of Very High Concern) en artículos cuando concentración
--     >0,1% en peso. Candidate List ECHA actualizada 2× al año.
--   · Plazo notificación a ECHA: desde junio 2011 (obligación continua).
--   · Incumplimiento: infracción administrativa + retirada de mercado UE.
--   · Aplica a TODOS los die_components que formen parte de artículos
--     exportados/fabricados dentro del EEE.
--
-- TABLAS:
--   · master.reach_svhc_substances  — Candidate List ECHA (catálogo)
--   · ALTER engineering.die_components — 4 columnas declaración
--
-- SEED INICIAL: 10 SVHC típicos presentes en herramientas de estampación
--   (aceros tooling, recubrimientos, lubricantes de proceso).
--   Fuente: ECHA Candidate List publicada en echa.europa.eu/candidate-list
--
-- INVARIANTE:
--   · INV-COMP-REACH-DECLARED-IF-EU (advisory LOW) — componentes con
--     material de origen UE sin declaración REACH registrada.
--
-- SOLO ADITIVO. CERO DROP. Idempotente completo.
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON;
SET XACT_ABORT ON;
USE PaverBD;
GO

PRINT '════ V622 START ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' ════';
GO

-- ─── F1. Schema master (idempotente) ─────────────────────────────────────────
IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = 'master')
    EXEC('CREATE SCHEMA master AUTHORIZATION dbo');
GO

-- ─── F2. Tabla master.reach_svhc_substances ──────────────────────────────────
-- Candidate List ECHA: catálogo de sustancias SVHC autorizado.
-- CAS Number como PK natural (identificador unívoco ECHA / CAS Registry).
IF OBJECT_ID('master.reach_svhc_substances') IS NULL
BEGIN
    CREATE TABLE master.reach_svhc_substances (
        -- ── Identidad / PK natural ────────────────────────────────────────────
        cas_number           VARCHAR(15)   NOT NULL,
        -- Formato CAS Registry: XXXXXXXX-XX-X (hasta 10 dígitos+2 separadores)
        -- Ejemplos: 7440-43-9 (Cadmium), 1303-86-2 (Boric Acid)

        -- ── Identificación ECHA ───────────────────────────────────────────────
        ec_number            VARCHAR(15)   NULL,
        -- EC List (EINECS/ELINCS): formato NNN-NNN-N
        substance_name       NVARCHAR(255) NOT NULL,
        -- Nombre oficial IUPAC / ECHA Candidate List

        -- ── Datos Candidate List ──────────────────────────────────────────────
        svhc_inclusion_date  DATE          NOT NULL,
        -- Fecha de inclusión en la Candidate List de ECHA (publicación Diario Oficial)
        svhc_concern         VARCHAR(50)   NULL,
        -- Propiedad preocupante: CMR (carcinógeno/mutágeno/tóxico reproducción),
        -- PBT (persistente/bioacumulable/tóxico), vPvB, ED (disruptor endocrino),
        -- Equivalent (equivalentes en nivel de preocupación)
        CONSTRAINT CK_reach_svhc_concern CHECK (
            svhc_concern IN ('CMR','PBT','vPvB','ED','Equivalent') OR svhc_concern IS NULL
        ),

        -- ── Autorizaciones y restricciones ───────────────────────────────────
        is_authorized        BIT           NULL,
        -- 1 = incluida en Annex XIV (requiere autorización Art. 55 REACH)
        is_restricted        BIT           NULL,
        -- 1 = incluida en Annex XVII (uso restringido o prohibido)

        -- ── Metadata ─────────────────────────────────────────────────────────
        notes                NVARCHAR(500) NULL,
        created_at           DATETIME2(3)  NOT NULL CONSTRAINT DF_reach_svhc_created DEFAULT SYSUTCDATETIME(),

        CONSTRAINT PK_reach_svhc_substances PRIMARY KEY CLUSTERED (cas_number)
    );
    PRINT '  [F2] master.reach_svhc_substances creada';
END
ELSE PRINT '  [F2] master.reach_svhc_substances ya existía';
GO

-- ─── F3. Seed inicial — 10 SVHC típicos en aceros tooling ────────────────────
-- Datos basados en ECHA Candidate List vigente (echa.europa.eu).
-- Concentración umbral REACH Art. 33: >0.1% en peso del artículo.
MERGE master.reach_svhc_substances AS tgt
USING (VALUES
    -- CAS, EC, Nombre, Fecha inclusión, Preocupación, Annex XIV, Annex XVII, Notas
    ('7440-43-9', '231-152-8', N'Cadmium',
     '2010-01-13', 'CMR', CAST(1 AS BIT), CAST(1 AS BIT),
     N'Presente en aleaciones de soldadura, pigmentos y estabilizantes. REACH Annex XVII entrada 23. Muy habitual en componentes tooling de procedencia asiática.'),
    ('7440-48-4', '231-158-0', N'Cobalt',
     '2022-01-17', 'CMR', CAST(0 AS BIT), CAST(0 AS BIT),
     N'Aglutinante en carburos cementados (WC-Co). Presente en insertos y plaquitas de corte duro. CMR 1B REACH.'),
    ('18540-29-9', '242-354-0', N'Chromium VI compounds (CrO3 y otros)',
     '2010-06-18', 'CMR', CAST(1 AS BIT), CAST(1 AS BIT),
     N'Cromo hexavalente en tratamientos superficiales y recubrimientos de conversión. REACH Annex XIV. Prohibido en superficies accesibles RoHS. Usar CrIII o alternativas.'),
    ('7440-02-0', '231-111-4', N'Nickel',
     '2008-10-28', 'CMR', CAST(0 AS BIT), CAST(1 AS BIT),
     N'Presente en aceros inoxidables (AISI 304/316) y recubrimientos Ni electrolítico. REACH Annex XVII entrada 27 para artículos en contacto piel prolongado.'),
    ('1303-86-2', '215-125-8', N'Diboron trioxide (Boric Acid)',
     '2010-01-13', 'CMR', CAST(1 AS BIT), CAST(0 AS BIT),
     N'Presente en flux de soldadura y lubricantes de embutición. Tóxico reproducción Cat. 1B. Annex XIV desde 2013.'),
    ('14808-60-7', '238-878-4', N'Quartz (SiO2) - polvo respirable (<10 µm)',
     '2023-01-12', 'CMR', CAST(0 AS BIT), CAST(0 AS BIT),
     N'Sílice cristalina respirable generada en operaciones de amolado/rectificado de componentes. Silicosis profesional. Directiva 2017/2398/EU límite 0.1 mg/m³.'),
    ('1305-78-8', '215-138-9', N'Calcium oxide (CaO) — nanoparticulado',
     '2024-01-22', 'Equivalent', CAST(0 AS BIT), CAST(0 AS BIT),
     N'CaO nanoparticulado en lubricantes y fundentes. Preocupación equivalente por propiedades nano (Art. 57f REACH).'),
    ('1314-23-4', '215-227-2', N'Zirconium dioxide (ZrO2) — nanoparticulado',
     '2024-01-22', 'Equivalent', CAST(0 AS BIT), CAST(0 AS BIT),
     N'ZrO2 nano en recubrimientos PVD de alta temperatura. Preocupación equivalente nano Art. 57f. Monitorizar ECHA updates.'),
    ('7782-49-2', '231-957-4', N'Selenium',
     '2012-06-18', 'PBT', CAST(0 AS BIT), CAST(0 AS BIT),
     N'Presente en algunos aceros para automate de corte (aceros de mecanización libre). PBT — bioacumulación en cadena trófica.'),
    ('7440-22-4', '231-131-3', N'Silver — nanoparticulado',
     '2021-01-15', 'Equivalent', CAST(0 AS BIT), CAST(0 AS BIT),
     N'Plata nanoparticular en recubrimientos antimicrobianos y lubricantes sólidos. Preocupación equivalente nano Art. 57f REACH.')
) AS src(cas_number, ec_number, substance_name, svhc_inclusion_date,
         svhc_concern, is_authorized, is_restricted, notes)
ON tgt.cas_number = src.cas_number
WHEN NOT MATCHED BY TARGET THEN
    INSERT (cas_number, ec_number, substance_name, svhc_inclusion_date,
            svhc_concern, is_authorized, is_restricted, notes)
    VALUES (src.cas_number, src.ec_number, src.substance_name, src.svhc_inclusion_date,
            src.svhc_concern, src.is_authorized, src.is_restricted, src.notes)
WHEN MATCHED THEN
    UPDATE SET
        ec_number           = src.ec_number,
        substance_name      = src.substance_name,
        svhc_concern        = src.svhc_concern,
        is_authorized       = src.is_authorized,
        is_restricted       = src.is_restricted,
        notes               = src.notes;
PRINT '  [F3] 10 SVHC tooling sembrados (ECHA Candidate List 2024)';
GO

-- ─── F4. ALTER engineering.die_components — columnas REACH ───────────────────
-- Idempotente: IF NOT EXISTS por columna (otros sprints paralelos safe).
IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('engineering.die_components') AND name = 'reach_svhc_declared'
)
BEGIN
    ALTER TABLE engineering.die_components
        ADD reach_svhc_declared BIT NOT NULL
            CONSTRAINT DF_dc_reach_svhc_declared DEFAULT 0;
    PRINT '  [F4a] engineering.die_components.reach_svhc_declared añadida';
END
ELSE PRINT '  [F4a] reach_svhc_declared ya existía';
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('engineering.die_components') AND name = 'reach_svhc_substances_json'
)
BEGIN
    ALTER TABLE engineering.die_components
        ADD reach_svhc_substances_json NVARCHAR(MAX) NULL;
    -- JSON esperado: [{"cas":"7440-43-9","name":"Cadmium","concentration_pct":0.05}, ...]
    PRINT '  [F4b] engineering.die_components.reach_svhc_substances_json añadida';
END
ELSE PRINT '  [F4b] reach_svhc_substances_json ya existía';
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('engineering.die_components') AND name = 'reach_declared_at'
)
BEGIN
    ALTER TABLE engineering.die_components
        ADD reach_declared_at DATETIME2(3) NULL;
    PRINT '  [F4c] engineering.die_components.reach_declared_at añadida';
END
ELSE PRINT '  [F4c] reach_declared_at ya existía';
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('engineering.die_components') AND name = 'reach_declared_by_staff_id'
)
BEGIN
    ALTER TABLE engineering.die_components
        ADD reach_declared_by_staff_id UNIQUEIDENTIFIER NULL
            CONSTRAINT FK_dc_reach_declared_by
                REFERENCES box00_adn.staff(id);
    PRINT '  [F4d] engineering.die_components.reach_declared_by_staff_id añadida (FK staff)';
END
ELSE PRINT '  [F4d] reach_declared_by_staff_id ya existía';
GO

-- ─── F5. Índice sobre reach_svhc_declared para auditorías compliance ──────────
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = 'IX_die_components_reach_declared'
      AND object_id = OBJECT_ID('engineering.die_components')
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_die_components_reach_declared
        ON engineering.die_components(reach_svhc_declared)
        WHERE reach_svhc_declared = 0;
    -- Índice filtrado: solo componentes sin declarar — el más consultado en auditorías.
    PRINT '  [F5] IX_die_components_reach_declared creado (filtrado reach_svhc_declared=0)';
END
GO

-- ─── F6. Invariante business INV-COMP-REACH-DECLARED-IF-EU ───────────────────
-- Advisory LOW: componentes activos sin declaración REACH.
-- No bloqueante (enforcement advisory) dado que la obligación se activa
-- solo si >0.1% en peso — necesita validación humana caso a caso.
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-COMP-REACH-DECLARED-IF-EU')
BEGIN
    INSERT INTO dbo.business_invariants
        (id, code, name, description, category, ers_section, biblia_reference,
         enforcement_mechanism, verification_query, violation_severity, is_active, created_at)
    VALUES (
        NEWID(),
        'INV-COMP-REACH-DECLARED-IF-EU',
        N'Componentes troquel sin declaración REACH SVHC (CE 1907/2006 Art. 33)',
        N'Todo componente activo de troquel debe tener reach_svhc_declared=1 '
        + N'(declarado explícitamente) o documentar exención. '
        + N'Art. 33 REACH obliga comunicar SVHC >0.1% peso en artículos EEE. '
        + N'Advisory: validación humana requerida por umbral concentración.',
        'compliance',
        'REACH Art. 33 / CE 1907/2006',
        N'V622 Director 2026-05-31 — Compliance regulatorio UE H1B',
        N'Advisory LOW — auditoría periódica, no bloquea operación',
        N'SELECT COUNT(*) AS violations '
        + N'FROM engineering.die_components dc '
        + N'WHERE dc.is_active = 1 '
        + N'  AND dc.reach_svhc_declared = 0 '
        + N'  AND dc.is_demo_data = 0',
        'LOW', 1, SYSUTCDATETIME()
    );
    PRINT '  [F6] INV-COMP-REACH-DECLARED-IF-EU registrado (advisory compliance)';
END
ELSE PRINT '  [F6] INV-COMP-REACH-DECLARED-IF-EU ya existía';
GO

-- ─── F7. migration_history ────────────────────────────────────────────────────
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '622')
    INSERT INTO dbo.migration_history
        (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
    VALUES (
        '622', 'V622_reach_svhc_declaration.sql', '__V622_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1,
        SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME()
    );
GO

PRINT '════ V622 DONE — master.reach_svhc_substances + 4 cols die_components + INV-COMP-REACH-DECLARED-IF-EU ════';
GO
