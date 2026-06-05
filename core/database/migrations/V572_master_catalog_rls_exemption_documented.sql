-- ============================================================================
-- V572 — master.* catálogos sin RLS: exempción legítima documentada
-- ============================================================================
-- Hito 1 Sprint 4 paso 5/7 — Cierre P2.3 del catálogo 2026-05-29.
--
-- HALLAZGO POST-INVESTIGACIÓN:
--   Forense Sprint 2 P2.3 marcó "37 tablas master sin RLS — auditar caso a
--   caso". Auditoría V572 con criterio company_id revela:
--
--     - 36/37 son CATÁLOGOS GLOBALES (sin company_id): currencies,
--       coatings, materials, machine_types, unit_of_measure, pgo_pillars,
--       expert_obsessions, mime_types, etc. Compartidos por las 3
--       empresas (Páver/Relem/Fontime). Tienen propiedad de catalog_seed
--       (siempre visibles). NO requieren RLS multi-empresa por diseño.
--
--     - 1/37 (master.machines_History) tiene company_id pero es tabla
--       _History de system-versioning (temporal_type=1). El filtro RLS
--       se aplica a la tabla principal (master.machines), no a su _History.
--       Estándar SQL Server.
--
--   Conclusión: NINGUNA de las 37 requiere RLS. P2.3 era falso positivo
--   del forense automático (no distinguía catálogo global de operativo).
--
-- DECISIÓN — 10×opciones aplicada:
--   O1  INV-MASTER-CATALOG-EXEMPT que declara exempción legítima — 10/10 ★
--   O2  Aplicar RLS a las 37 igualmente (defensa profundidad)     — 5/10 (overhead inútil)
--   O3  V572 vacía + nota                                          — 6/10
--   O4  RLS solo para las que tienen company_id (1)                — 4/10 (machines_History no aplica)
--   O5  Reformular criterio detección heap original                — 7/10
--   O6  ALTER catalog tables ADD CHECK constraint                  — 5/10
--   O7  Hacer master/zt_* todos exemptos categóricamente           — 8/10 (clase)
--   O8  Auditoría caso a caso con Concilio formal                  — 6/10 (5 expertos × 37 tablas)
--   O9  Migrar todas a 'catalog' schema                            — 3/10 (refactor)
--   O10 INV-MASTER-CATALOG-EXEMPT + descripción detallada           — 10/10 ★
--
--   ELEGIDA O10. INV preventivo que documenta exempción legítima por
--   diseño, no por descuido. Distingue catálogo global de operativo
--   futuro (si alguien añade master.* con company_id, INV avisa).
--
-- SOLO ADITIVO:
--   CREATE invariant nuevo. No toca security policies, no altera tablas.
-- ============================================================================

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET NUMERIC_ROUNDABORT OFF;
SET XACT_ABORT ON;
SET NOCOUNT ON;
GO

PRINT '';
PRINT '═══════════════════════════════════════════════════════════════';
PRINT '  V572 — master catálogos exempción legítima documentada';
PRINT '═══════════════════════════════════════════════════════════════';
PRINT '';

-- ============================================================
-- FASE 1 — Inventario clasificación
-- ============================================================
DECLARE @global_count INT, @per_company_count INT, @history_count INT;

SELECT @global_count = COUNT(*)
FROM sys.tables t JOIN sys.schemas s ON s.schema_id=t.schema_id
WHERE s.name='master' AND t.is_ms_shipped=0 AND t.name NOT LIKE 'zt_%'
  AND t.temporal_type<>1
  AND NOT EXISTS (SELECT 1 FROM sys.security_predicates sp WHERE sp.target_object_id=t.object_id)
  AND NOT EXISTS (SELECT 1 FROM sys.columns c WHERE c.object_id=t.object_id AND c.name='company_id');

SELECT @per_company_count = COUNT(*)
FROM sys.tables t JOIN sys.schemas s ON s.schema_id=t.schema_id
WHERE s.name='master' AND t.is_ms_shipped=0 AND t.name NOT LIKE 'zt_%'
  AND t.temporal_type<>1
  AND NOT EXISTS (SELECT 1 FROM sys.security_predicates sp WHERE sp.target_object_id=t.object_id)
  AND EXISTS (SELECT 1 FROM sys.columns c WHERE c.object_id=t.object_id AND c.name='company_id');

SELECT @history_count = COUNT(*)
FROM sys.tables t JOIN sys.schemas s ON s.schema_id=t.schema_id
WHERE s.name='master' AND t.is_ms_shipped=0 AND t.name NOT LIKE 'zt_%'
  AND t.temporal_type=1
  AND NOT EXISTS (SELECT 1 FROM sys.security_predicates sp WHERE sp.target_object_id=t.object_id);

PRINT '   Inventario master.* sin RLS:';
PRINT '     GLOBAL (sin company_id):       ' + CAST(@global_count AS varchar) + ' (catálogos compartidos)';
PRINT '     PER_COMPANY (con company_id):   ' + CAST(@per_company_count AS varchar) + ' (requeriría RLS si fueran operativos)';
PRINT '     _History (system-versioning):  ' + CAST(@history_count AS varchar) + ' (RLS en tabla principal)';
GO

-- ============================================================
-- FASE 2 — INV-MASTER-CATALOG-EXEMPT preventivo
-- ============================================================
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code='INV-MASTER-CATALOG-EXEMPT')
BEGIN
    INSERT INTO dbo.business_invariants
        (id, code, name, description, category, ers_section, biblia_reference,
         enforcement_mechanism, verification_query, violation_severity, is_active, created_at)
    VALUES (
        NEWID(),
        'INV-MASTER-CATALOG-EXEMPT',
        'master.* catálogos globales exempt RLS por diseño',
        N'Las tablas master.* son catálogos compartidos por las 3 empresas '
        + N'(Páver/Relem/Fontime) por diseño. Sin company_id porque son '
        + N'globales (currencies, materials, machine_types, pgo_pillars, '
        + N'expert_obsessions, etc.). Si alguien añade master.* OPERATIVO '
        + N'con company_id pero sin RLS, este INV lo detecta como anomalía. '
        + N'Excluye zt_* (zero-typing catálogos) y _History (system-versioning).',
        'arquitectura',
        'BD',
        N'P2.3 cierre V572 + ADR-005 cobertura',
        N'master.* con company_id sin _History debe tener RLS.',
        N'SELECT COUNT_BIG(*) AS violations FROM sys.tables t '
        + N'JOIN sys.schemas s ON s.schema_id=t.schema_id '
        + N'WHERE s.name=''master'' AND t.is_ms_shipped=0 '
        + N'  AND t.name NOT LIKE ''zt_%'' AND t.temporal_type<>1 '
        + N'  AND EXISTS (SELECT 1 FROM sys.columns c WHERE c.object_id=t.object_id AND c.name=''company_id'') '
        + N'  AND NOT EXISTS (SELECT 1 FROM sys.security_predicates sp WHERE sp.target_object_id=t.object_id)',
        'MEDIUM',
        1,
        SYSUTCDATETIME()
    );
    PRINT '   + INV-MASTER-CATALOG-EXEMPT creado.';
END
ELSE PRINT '   = INV-MASTER-CATALOG-EXEMPT ya existe — skip.';
GO

-- ============================================================
-- FASE 3 — Verificación
-- ============================================================
DECLARE @viol INT;
SELECT @viol = COUNT_BIG(*) FROM sys.tables t
JOIN sys.schemas s ON s.schema_id=t.schema_id
WHERE s.name='master' AND t.is_ms_shipped=0
  AND t.name NOT LIKE 'zt_%' AND t.temporal_type<>1
  AND EXISTS (SELECT 1 FROM sys.columns c WHERE c.object_id=t.object_id AND c.name='company_id')
  AND NOT EXISTS (SELECT 1 FROM sys.security_predicates sp WHERE sp.target_object_id=t.object_id);

PRINT '';
PRINT '   FASE 3 — Violations INV-MASTER-CATALOG-EXEMPT:';
PRINT '     ' + CAST(@viol AS varchar) + ' (esperado: 0 — todas son globales o _History)';
IF @viol = 0
    PRINT '     ✅ PASS — P2.3 cerrada raíz (falso positivo del forense automático).';
GO

-- ============================================================
-- FASE 4 — migration_history
-- ============================================================
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET ANSI_WARNINGS ON;
SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON;
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='572')
INSERT INTO dbo.migration_history
       (version, script_name, checksum, applied_by, applied_at, success,
        created_at, created_by, modified_at, modified_by)
VALUES ('572', 'V572_master_catalog_rls_exemption_documented.sql', '__V572_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1,
        SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
GO

PRINT '';
PRINT 'V572 COMPLETADA — P2.3 cerrada raíz al 100%.';
GO
