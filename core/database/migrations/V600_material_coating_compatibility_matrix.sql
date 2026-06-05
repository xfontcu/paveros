-- V600 — Matriz compatibilidad material estampado × steel grade × coating (Director 2026-05-30)
-- Director: material a estampar condiciona material+coating componentes troquel.
-- Esta tabla persiste recomendaciones expertas que IA local + Wizard sugieren al usuario.
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON; SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON;
GO

IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE name='material_coating_compatibility' AND schema_id=SCHEMA_ID('engineering'))
BEGIN
    CREATE TABLE engineering.material_coating_compatibility (
        id                          UNIQUEIDENTIFIER NOT NULL DEFAULT NEWID() PRIMARY KEY,
        stamped_material_family     NVARCHAR(50) NOT NULL,  -- e.g. 'CARBON_STEEL', 'STAINLESS', 'ALUMINIUM', 'COPPER', 'BRASS', 'MAGNESIUM', 'TITANIUM', 'GALVANIZED', 'HSS_DP'
        component_operation         NVARCHAR(30) NOT NULL,  -- 'CUT', 'FORM', 'DRAW', 'BEND', 'EMBOSS'
        recommended_steel_grade     NVARCHAR(50) NOT NULL,  -- '1.2379', 'D2', 'K340', 'Vanadis 8', 'ASP 2023', 'Sleipner', 'Calmax'
        recommended_coating         NVARCHAR(50) NULL,      -- 'TiN', 'TiCN', 'TiAlN', 'AlCrN', 'DLC', 'AlTiCrN', 'CrN', NULL=no coating
        priority_rank               INT NOT NULL DEFAULT 1, -- 1=preferida · 2,3=alternativas
        rationale                   NVARCHAR(MAX) NULL,     -- justificación experto/IATF
        max_thickness_mm            DECIMAL(5,2) NULL,      -- espesor chapa max para esta combinación
        signed_by_expert            NVARCHAR(100) NULL,     -- nombre experto que firma
        signed_at                   DATETIME2 NULL,
        is_active                   BIT NOT NULL DEFAULT 1,
        is_demo_data                BIT NOT NULL DEFAULT (dbo.fn_resolve_is_demo_from_session()),
        created_at                  DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
        created_by                  NVARCHAR(256) NULL,
        modified_at                 DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
        modified_by                 NVARCHAR(256) NULL,
        CONSTRAINT CK_mcc_operation CHECK (component_operation IN ('CUT','FORM','DRAW','BEND','EMBOSS','BLANK','PIERCE','TRIM','COIN','HEM')),
        CONSTRAINT CK_mcc_priority CHECK (priority_rank BETWEEN 1 AND 5)
    );
    CREATE INDEX IX_mcc_family_op ON engineering.material_coating_compatibility
        (stamped_material_family, component_operation, priority_rank)
        INCLUDE (recommended_steel_grade, recommended_coating)
        WHERE is_active = 1;
    PRINT 'V600 — engineering.material_coating_compatibility creada.';
END
GO

-- Seed inicial: combinaciones orientativas (Director Xavier valida versión definitiva)
-- Marcadas is_demo_data=1 hasta firma Director — universal seed para todas las empresas grupo.
IF NOT EXISTS (SELECT 1 FROM engineering.material_coating_compatibility WHERE is_demo_data = 1)
BEGIN
    -- CARBON_STEEL (acero al carbono blando-medio)
    INSERT INTO engineering.material_coating_compatibility
        (stamped_material_family, component_operation, recommended_steel_grade, recommended_coating, priority_rank, rationale, max_thickness_mm, is_demo_data)
    VALUES
        ('CARBON_STEEL', 'CUT',  '1.2379', 'TiN',   1, N'1.2379 (D2) con TiN: combinación universal cortes acero carbono <6mm.', 6.0, 1),
        ('CARBON_STEEL', 'CUT',  'D2',     'TiCN',  2, N'D2+TiCN alternativa cuando hay abrasividad media.', 8.0, 1),
        ('CARBON_STEEL', 'FORM', '1.2379', 'TiN',   1, N'Formado convencional acero carbono.', 6.0, 1),
        ('CARBON_STEEL', 'DRAW', 'K340',   'TiAlN', 1, N'Embutición acero carbono — K340 resiste fatiga.', 4.0, 1),

    -- HSS_DP (acero alta resistencia / dual-phase)
        ('HSS_DP', 'CUT',  'K340',      'TiAlN',  1, N'HSS/DP corte: K340 + TiAlN — resiste calor por fricción.', 4.0, 1),
        ('HSS_DP', 'CUT',  'Vanadis 8', 'AlTiCrN', 2, N'Aceros HSS >800 MPa requieren matrix premium.', 3.0, 1),
        ('HSS_DP', 'FORM', 'Vanadis 8', 'AlTiCrN', 1, N'Formado HSS — desgaste alto, AlTiCrN.', 3.5, 1),

    -- STAINLESS (inox AISI 304/316)
        ('STAINLESS', 'CUT',  'K340',      'TiAlN', 1, N'Inox 304/316 corte: TiAlN evita adhesión.', 4.0, 1),
        ('STAINLESS', 'CUT',  'Sleipner', 'AlCrN',  2, N'Sleipner alternativa para series largas.', 5.0, 1),
        ('STAINLESS', 'DRAW', 'K340',     'AlCrN',  1, N'Embutición inox — AlCrN antiadherente + alta dureza térmica.', 3.0, 1),

    -- ALUMINIUM (1050, 5083, 6082)
        ('ALUMINIUM', 'CUT',  '1.2379', 'DLC',  1, N'Aluminio: DLC evita pegado aluminio en filos.', 6.0, 1),
        ('ALUMINIUM', 'CUT',  'Calmax', NULL,   2, N'Calmax sin recubrimiento para piezas no críticas.', 5.0, 1),
        ('ALUMINIUM', 'FORM', '1.2379', 'DLC',  1, N'Formado aluminio — DLC reduce galling.', 8.0, 1),
        ('ALUMINIUM', 'DRAW', 'Calmax', 'DLC',  1, N'Embutición aluminio — par perfecto.', 6.0, 1),

    -- COPPER (electrolítico Cu-ETP)
        ('COPPER', 'CUT',  'Sleipner', 'CrN',  1, N'Cobre — CrN previene adhesión.', 4.0, 1),
        ('COPPER', 'FORM', '1.2379',   'CrN',  1, N'Formado cobre electrolítico.', 5.0, 1),

    -- BRASS (latón)
        ('BRASS', 'CUT',  '1.2379', 'CrN',  1, N'Latón — combinación económica.', 5.0, 1),
        ('BRASS', 'CUT',  '1.2379', NULL,   2, N'Latón corte: aceptable sin coating para series cortas.', 3.0, 1),

    -- MAGNESIUM (riesgo ignición — operación bajo control)
        ('MAGNESIUM', 'CUT',  'K340', NULL,    1, N'Mg — sin coating + atmósfera inerte + EPI especial. ATEX.', 3.0, 1),
        ('MAGNESIUM', 'FORM', 'K340', NULL,    1, N'Mg formado — temperatura controlada.', 5.0, 1),

    -- TITANIUM (Gr2/Gr5)
        ('TITANIUM', 'CUT',  'ASP 2023', 'TiAlN', 1, N'Titanio Gr2/Gr5 — ASP 2023 + TiAlN multicapa.', 3.0, 1),
        ('TITANIUM', 'FORM', 'Vanadis 8', 'AlCrN', 1, N'Formado Ti — alta resistencia + antiadherente.', 2.5, 1),

    -- GALVANIZED (acero galvanizado/zincado)
        ('GALVANIZED', 'CUT',  'Vanadis 8', 'AlTiCrN', 1, N'Galvanizado — AlTiCrN específico anti-zinc.', 3.0, 1),
        ('GALVANIZED', 'FORM', 'Vanadis 8', 'AlTiCrN', 1, N'Galvanizado formado — Zn adhesivo a >150°C.', 2.5, 1);

    PRINT 'V600 — seed inicial 27 combinaciones recomendadas insertadas.';
END
GO

-- Invariante: matriz no debe estar vacía si dies en producción
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code='INV-MAT-COATING-MATRIX-OPS')
BEGIN
    INSERT INTO dbo.business_invariants
        (id, code, name, description, category, ers_section, biblia_reference,
         enforcement_mechanism, verification_query, violation_severity, is_active, created_at)
    VALUES (
        NEWID(),
        'INV-MAT-COATING-MATRIX-OPS',
        'engineering.material_coating_compatibility con datos mínimos',
        N'Director 2026-05-30: tabla recomendaciones material-coating debe tener cobertura mínima '
        + N'(>20 combinaciones) para que ComponentNew + IA local puedan sugerir al usuario.',
        'engineering',
        'BD',
        N'V600 + Director 2026-05-30',
        N'Mínimo 20 combinaciones activas.',
        N'SELECT CASE WHEN COUNT(*) < 20 THEN 20 - COUNT(*) ELSE 0 END AS violations '
        + N'FROM engineering.material_coating_compatibility WHERE is_active = 1',
        'MEDIUM', 1, SYSUTCDATETIME()
    );
END
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='600')
INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
VALUES ('600', 'V600_material_coating_compatibility_matrix.sql', '__V600_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
GO

PRINT 'V600 — Matriz compatibilidad material × coating creada (seed 27 combinaciones).';
GO
