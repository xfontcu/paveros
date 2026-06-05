-- =============================================================================
--  V659 — production.readiness_action_approvals
--  2026-06-01 — Cierre endpoint POST /production/approve-action/{order_id}
--
--  Objetivo: persistir aprobaciones humanas de acciones propuestas por el
--  ProductionReadinessCheck (frontend) cuando una OT no está lista para producir.
--  Trazabilidad IATF 16949 §8.5.1 (preservación output) + §8.5.6 (control de cambios).
--
--  Esquema: production (ya existente)
--  Objetos creados:
--    1. production.readiness_action_approvals     (tabla)
--    2. IX_rraa_order_approved + IX_rraa_check    (índices)
--    3. RLS BLOCK predicate company_id            (filtro multi-empresa)
--    4. INV-READINESS-APPROVAL-INTEGRITY          (invariante BD)
--    5. dbo.migration_history entry V659
--
--  Para aplicar:
--    sqlcmd -S PAVER-TEC-6 -d PaverBD -E -i V659_production_readiness_action_approvals.sql
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

PRINT '-- V659 production.readiness_action_approvals -----------------------------';
PRINT '   Inicio: ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 126);
GO

-- =============================================================================
-- 1. Tabla production.readiness_action_approvals
-- =============================================================================
IF NOT EXISTS (
    SELECT 1
    FROM sys.tables t
    JOIN sys.schemas s ON s.schema_id = t.schema_id
    WHERE s.name = 'production' AND t.name = 'readiness_action_approvals'
)
BEGIN
    CREATE TABLE production.readiness_action_approvals (
        id              UNIQUEIDENTIFIER NOT NULL
            CONSTRAINT DF_rraa_id DEFAULT (NEWSEQUENTIALID())
            CONSTRAINT PK_readiness_action_approvals PRIMARY KEY CLUSTERED,
        order_id        UNIQUEIDENTIFIER NOT NULL
            CONSTRAINT FK_rraa_order REFERENCES production.production_orders(id),
        check_id        NVARCHAR(80)     NOT NULL,
        check_category  VARCHAR(40)      NULL,         -- machine|die|operator|material|quality_plan|tooling|otro
        proposed_action NVARCHAR(200)    NOT NULL,
        notes           NVARCHAR(MAX)    NULL,
        approved_by     UNIQUEIDENTIFIER NOT NULL,     -- box00_adn.staff.id
        approved_at     DATETIME2        NOT NULL
            CONSTRAINT DF_rraa_approved_at DEFAULT (SYSUTCDATETIME()),
        company_id      UNIQUEIDENTIFIER NOT NULL,     -- RLS multi-empresa (box00_adn.companies.id)
        is_active       BIT              NOT NULL
            CONSTRAINT DF_rraa_is_active DEFAULT (1),
        is_demo_data    BIT              NOT NULL
            CONSTRAINT DF_rraa_is_demo DEFAULT (0),
        created_at      DATETIME2        NOT NULL
            CONSTRAINT DF_rraa_created_at DEFAULT (SYSUTCDATETIME()),
        CONSTRAINT CK_rraa_approved_at_not_future
            CHECK (approved_at <= DATEADD(MINUTE, 5, SYSUTCDATETIME()))  -- +5min tolerancia clock skew
    );

    -- Unicidad activa: una aprobación activa por (order, check_id)
    CREATE UNIQUE INDEX UX_rraa_active_order_check
        ON production.readiness_action_approvals (order_id, check_id)
        WHERE is_active = 1
        WITH (DATA_COMPRESSION = PAGE);

    CREATE INDEX IX_rraa_order_approved
        ON production.readiness_action_approvals (order_id, approved_at DESC)
        WITH (DATA_COMPRESSION = PAGE);

    CREATE INDEX IX_rraa_check
        ON production.readiness_action_approvals (check_id)
        WITH (DATA_COMPRESSION = PAGE);

    PRINT '   [OK] Tabla production.readiness_action_approvals creada.';
END
ELSE
    PRINT '   [SKIP] Tabla ya existe.';
GO

-- =============================================================================
-- 2. RLS BLOCK predicate company_id (patrón fn_rls_company_and_demo)
--    Sólo se aplica si la función RLS existe ya en la BD.
-- =============================================================================
IF OBJECT_ID('dbo.fn_rls_company_and_demo', 'IF') IS NOT NULL
   AND NOT EXISTS (
       SELECT 1 FROM sys.security_predicates sp
       JOIN sys.security_policies pol ON pol.object_id = sp.object_id
       WHERE sp.target_object_id = OBJECT_ID('production.readiness_action_approvals')
   )
BEGIN
    DECLARE @policy_name SYSNAME = N'rls_production_readiness_action_approvals';
    DECLARE @sql NVARCHAR(MAX) = N'
        CREATE SECURITY POLICY ' + QUOTENAME(@policy_name) + '
        ADD FILTER PREDICATE dbo.fn_rls_company_and_demo(company_id, is_demo_data)
            ON production.readiness_action_approvals,
        ADD BLOCK PREDICATE dbo.fn_rls_company_and_demo(company_id, is_demo_data)
            ON production.readiness_action_approvals AFTER INSERT,
        ADD BLOCK PREDICATE dbo.fn_rls_company_and_demo(company_id, is_demo_data)
            ON production.readiness_action_approvals AFTER UPDATE
        WITH (STATE = ON);
    ';
    EXEC sp_executesql @sql;
    PRINT '   [OK] RLS policy rls_production_readiness_action_approvals creada.';
END
ELSE
    PRINT '   [SKIP] RLS no aplicado (fn_rls_company_and_demo ausente o policy ya existe).';
GO

-- =============================================================================
-- 3. Invariante INV-READINESS-APPROVAL-INTEGRITY
-- =============================================================================
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-READINESS-APPROVAL-INTEGRITY')
BEGIN
    EXEC dbo.sp_upsert_invariant
        @code = 'INV-READINESS-APPROVAL-INTEGRITY',
        @name = N'Integridad aprobaciones readiness producción',
        @description = N'Toda fila activa en production.readiness_action_approvals debe tener approved_by NOT NULL y approved_at <= now+5min.',
        @category = 'operations',
        @ers_section = N'IATF 16949 §8.5.1 + §8.5.6',
        @biblia_reference = N'BIBLIA_MECANIZADOS V27 §gobierno OT',
        @enforcement_mechanism = N'check_query',
        @verification_query = N'
            SELECT COUNT(*) AS violations FROM production.readiness_action_approvals
            WHERE is_active = 1
              AND (approved_by IS NULL OR approved_at > DATEADD(MINUTE, 5, SYSUTCDATETIME()))
        ',
        @violation_severity = 'high';
    PRINT '   [OK] INV-READINESS-APPROVAL-INTEGRITY registrada.';
END
ELSE
    PRINT '   [SKIP] INV-READINESS-APPROVAL-INTEGRITY ya existe.';
GO

-- =============================================================================
-- 4. dbo.migration_history
-- =============================================================================
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '659')
BEGIN
    INSERT INTO dbo.migration_history
        (version, script_name, checksum, applied_by, applied_at, success,
         created_at, created_by, modified_at, modified_by)
    VALUES
        ('659', 'V659_production_readiness_action_approvals.sql', '__V659_AUTO__',
         SUSER_SNAME(), SYSUTCDATETIME(), 1,
         SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
    PRINT '   [OK] migration_history V659 insertada.';
END
ELSE
    PRINT '   [SKIP] migration_history V659 ya existe.';
GO

PRINT '-- V659 DONE — production.readiness_action_approvals + RLS + INV';
GO
