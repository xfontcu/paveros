-- =============================================================================
-- V636 — Grupos de intercambiabilidad N:N (engineering)
-- =============================================================================
-- Sprint H3 Concilio — Director 2026-05-31
--
-- PROBLEMA RAÍZ:
--   engineering.component_interchangeable solo modela pares (A↔B).
--   No existe estructura para agrupar N componentes intercambiables
--   entre sí (familia de punzones 12 mm, etc.), imposibilitando:
--   - Búsqueda "dame todos los sustitutos válidos de este componente"
--   - Puntuación de compatibilidad por grupo (min_compatibility_score)
--   - Trazabilidad IATF §7.1.4 de qué operario validó el intercambio
--
-- CONTENIDO:
--   G1. engineering.interchangeability_groups   (cabecera de grupo)
--   G2. engineering.die_component_group_memberships (pivot grupo↔componente)
--   G3. IX_group_memberships_component (cobertura de consulta inversa)
--   G4. INV-INTERCHANGE-GROUP-MIN-2-MEMBERS
--   G5. Registro dbo.migration_history
--
-- NORMA: IATF 16949:2016 §7.1.4 (Recursos de medición y seguimiento) +
--        ADR-008 BD Perfecta · PGO (Generosidad Operativa)
-- ESTILO: idempotente · solo aditivo · SYSUTCDATETIME() · XACT_ABORT ON
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

PRINT '════ V636 START ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' ════';
GO

-- ─── G1. engineering.interchangeability_groups ───────────────────────────────
-- Cabecera de un grupo de intercambiabilidad.
-- Un grupo agrupa N componentes de troquel que pueden sustituirse entre sí
-- en planta sin modificar el proceso ni requerir re-homologación (salvo flags).
--
-- group_code: clave legible (ej. "GRP-PUNZON-CORTE-12mm").
-- min_compatibility_score: umbral mínimo (0-100) que debe cumplir cada miembro
--   para pertenecer al grupo. Permite grupos "estrictos" (95+) vs. "holgados".
-- requires_*: flags de validación adicional antes de admitir un sustituto.
-- approved_by → box00_adn.staff: quién del departamento de Ingeniería firmó
--   la aceptación definitiva del grupo.
-- =============================================================================
IF OBJECT_ID('engineering.interchangeability_groups') IS NULL
BEGIN
    CREATE TABLE engineering.interchangeability_groups (
        -- ── Identificación ──────────────────────────────────────────────────
        id                          UNIQUEIDENTIFIER NOT NULL
                                        CONSTRAINT PK_interchangeability_groups PRIMARY KEY CLUSTERED
                                        DEFAULT NEWSEQUENTIALID(),
        group_code                  VARCHAR(50)      NOT NULL,
            CONSTRAINT UQ_interchangeability_groups_code UNIQUE (group_code),

        -- ── Descripción ─────────────────────────────────────────────────────
        name_es                     NVARCHAR(200)    NOT NULL,       -- "Punzones de corte 12 mm DIN X153CrMo12"
        description                 NVARCHAR(500)    NULL,
        category                    VARCHAR(50)      NULL,           -- "punzon_corte_estandar", "casquillo_guia", etc.

        -- ── Política de compatibilidad ───────────────────────────────────────
        min_compatibility_score     TINYINT          NOT NULL
                                        CONSTRAINT DF_interch_grp_min_score DEFAULT 80
                                        CONSTRAINT CK_interch_grp_min_score CHECK (min_compatibility_score BETWEEN 0 AND 100),
        requires_dimensional_test   BIT              NOT NULL
                                        CONSTRAINT DF_interch_grp_dim_test DEFAULT 0,
        requires_metallurgical_test BIT              NOT NULL
                                        CONSTRAINT DF_interch_grp_met_test DEFAULT 0,
        requires_customer_approval  BIT              NOT NULL
                                        CONSTRAINT DF_interch_grp_cust_app DEFAULT 0,

        -- ── Aprobación formal ────────────────────────────────────────────────
        -- FK a box00_adn.staff (tabla canónica de personal de planta)
        approved_by                 UNIQUEIDENTIFIER NULL
                                        CONSTRAINT FK_interch_grp_approved_by
                                        REFERENCES box00_adn.staff (id),
        approved_at                 DATETIME2(3)     NULL,

        -- ── Estado y auditoría ───────────────────────────────────────────────
        is_active                   BIT              NOT NULL
                                        CONSTRAINT DF_interch_grp_active DEFAULT 1,
        created_at                  DATETIME2(3)     NOT NULL
                                        CONSTRAINT DF_interch_grp_created_at DEFAULT SYSUTCDATETIME(),
        company_id                  UNIQUEIDENTIFIER NULL
                                        CONSTRAINT FK_interch_grp_company
                                        REFERENCES box00_adn.companies (id),
        created_by                  UNIQUEIDENTIFIER NULL
                                        CONSTRAINT FK_interch_grp_created_by
                                        REFERENCES box00_adn.staff (id),
        modified_at                 DATETIME2(3)     NULL,
        modified_by                 UNIQUEIDENTIFIER NULL
                                        CONSTRAINT FK_interch_grp_modified_by
                                        REFERENCES box00_adn.staff (id),
        is_demo_data                BIT              NOT NULL
                                        CONSTRAINT DF_interch_grp_demo DEFAULT 0
    );
    PRINT '  [G1] engineering.interchangeability_groups CREADA';
END
ELSE
    PRINT '  [G1] engineering.interchangeability_groups ya existía — omitido';
GO

-- ─── G2. engineering.die_component_group_memberships ─────────────────────────
-- Tabla pivot que enlaza cada componente de troquel con su(s) grupo(s)
-- de intercambiabilidad. Un componente puede pertenecer a múltiples grupos
-- (ej.: un punzón puede ser intercambiable en el grupo "12mm estándar" Y en el
-- grupo "material DC01").
--
-- compatibility_score: valor 0-100 para ESTE componente en ESTE grupo.
--   Puede diferir del mínimo del grupo (se admite siempre que score >=
--   grupo.min_compatibility_score en la lógica de negocio).
-- UQ_member filtrado: impide duplicados solo mientras is_active=1.
--   Permite re-membresía histórica (is_active=0) sin violar unicidad.
-- =============================================================================
IF OBJECT_ID('engineering.die_component_group_memberships') IS NULL
BEGIN
    CREATE TABLE engineering.die_component_group_memberships (
        -- ── Identificación ──────────────────────────────────────────────────
        id                  UNIQUEIDENTIFIER NOT NULL
                                CONSTRAINT PK_die_component_group_memberships PRIMARY KEY CLUSTERED
                                DEFAULT NEWSEQUENTIALID(),

        -- ── Relaciones ──────────────────────────────────────────────────────
        group_id            UNIQUEIDENTIFIER NOT NULL
                                CONSTRAINT FK_dcgm_group
                                REFERENCES engineering.interchangeability_groups (id),
        die_component_id    UNIQUEIDENTIFIER NOT NULL
                                CONSTRAINT FK_dcgm_die_component
                                REFERENCES engineering.die_components (id),

        -- ── Puntuación de compatibilidad ────────────────────────────────────
        compatibility_score TINYINT          NOT NULL
                                CONSTRAINT CK_dcgm_score CHECK (compatibility_score BETWEEN 0 AND 100),

        -- ── Verificación ────────────────────────────────────────────────────
        verified_by         UNIQUEIDENTIFIER NULL
                                CONSTRAINT FK_dcgm_verified_by
                                REFERENCES box00_adn.staff (id),
        verified_at         DATETIME2(3)     NULL,
        notes               NVARCHAR(500)    NULL,

        -- ── Estado y auditoría ───────────────────────────────────────────────
        is_active           BIT              NOT NULL
                                CONSTRAINT DF_dcgm_active DEFAULT 1,
        created_at          DATETIME2(3)     NOT NULL
                                CONSTRAINT DF_dcgm_created_at DEFAULT SYSUTCDATETIME()
    );
    PRINT '  [G2] engineering.die_component_group_memberships CREADA';
END
ELSE
    PRINT '  [G2] engineering.die_component_group_memberships ya existía — omitido';
GO

-- Constraint UNIQUE filtrado: un componente activo solo puede aparecer UNA VEZ
-- en cada grupo activo (previene duplicados operativos sin bloquear histórico).
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE object_id = OBJECT_ID('engineering.die_component_group_memberships')
      AND name = 'UQ_dcgm_member_active'
)
BEGIN
    CREATE UNIQUE INDEX UQ_dcgm_member_active
        ON engineering.die_component_group_memberships (group_id, die_component_id)
        WHERE is_active = 1;
    PRINT '  [G2] UQ_dcgm_member_active CREADO';
END
ELSE
    PRINT '  [G2] UQ_dcgm_member_active ya existía — omitido';
GO

-- ─── G3. IX_group_memberships_component ──────────────────────────────────────
-- Índice de cobertura para la consulta más frecuente:
--   "Dame todos los grupos activos a los que pertenece el componente X"
-- Incluye compatibility_score para evitar key lookup.
-- =============================================================================
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE object_id = OBJECT_ID('engineering.die_component_group_memberships')
      AND name = 'IX_group_memberships_component'
)
BEGIN
    CREATE INDEX IX_group_memberships_component
        ON engineering.die_component_group_memberships (die_component_id, is_active)
        INCLUDE (group_id, compatibility_score);
    PRINT '  [G3] IX_group_memberships_component CREADO';
END
ELSE
    PRINT '  [G3] IX_group_memberships_component ya existía — omitido';
GO

-- ─── G4. INV-INTERCHANGE-GROUP-MIN-2-MEMBERS ─────────────────────────────────
-- Invariante de negocio: un grupo de intercambiabilidad activo tiene sentido
-- solo si contiene al menos 2 miembros activos.
-- Un grupo con un único miembro es un defecto de datos (probablemente se borró
-- o desactivó el segundo componente sin cerrar el grupo).
-- =============================================================================
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-INTERCHANGE-GROUP-MIN-2-MEMBERS')
BEGIN
    INSERT INTO dbo.business_invariants
        (code, name, description, category, enforcement_mechanism, verification_query, violation_severity, is_active, created_at)
    VALUES (
        'INV-INTERCHANGE-GROUP-MIN-2-MEMBERS',
        'Grupo intercambiabilidad con mínimo 2 miembros activos',
        'Todo engineering.interchangeability_groups activo debe tener al menos 2 '
            + 'miembros activos en die_component_group_memberships. '
            + 'Un grupo con <=1 miembro es un error de datos (IATF §7.1.4).',
        'engineering',
        'nightly_check',
        -- Consulta de verificación: devuelve 0 filas si todo está correcto
        'SELECT g.group_code, g.name_es, COUNT(m.id) AS n_members '
            + 'FROM engineering.interchangeability_groups g '
            + 'LEFT JOIN engineering.die_component_group_memberships m '
            + '    ON m.group_id = g.id AND m.is_active = 1 '
            + 'WHERE g.is_active = 1 '
            + 'GROUP BY g.id, g.group_code, g.name_es '
            + 'HAVING COUNT(m.id) < 2',
        'HIGH',
        1,
        SYSUTCDATETIME()
    );
    PRINT '  [G4] INV-INTERCHANGE-GROUP-MIN-2-MEMBERS REGISTRADO';
END
ELSE
    PRINT '  [G4] INV-INTERCHANGE-GROUP-MIN-2-MEMBERS ya existía — omitido';
GO

-- ─── G5. Registro dbo.migration_history ──────────────────────────────────────
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '636')
BEGIN
    INSERT INTO dbo.migration_history
        (version, script_name, applied_by, applied_at, success)
    VALUES (
        '636',
        'V636_interchangeability_groups.sql',
        SUSER_SNAME(),
        SYSUTCDATETIME(),
        1
    );
    PRINT '  [G5] migration_history V636 REGISTRADO';
END
ELSE
    PRINT '  [G5] migration_history V636 ya existía — omitido';
GO

PRINT '════ V636 END ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' ════';
GO
