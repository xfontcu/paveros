-- ============================================================================
-- V578 — engineering.process_types como catálogo legítimo (is_demo_data=0)
-- ============================================================================
-- Sprint 7 paso 1 — Bug reportado Director 2026-05-29:
--   "Al crear troquel, en datos de troquel, no puedo seleccionar tipo de
--    proceso, no hay nada."
--
-- DIAGNÓSTICO CAUSA RAÍZ:
--   - Tabla: engineering.process_types (5 filas)
--   - Endpoint: GET /masters/process-types (frontend DieDetail.tsx:374)
--   - Las 5 filas tienen is_demo_data=1 (V532 fase 2 las marcó DEFAULT 1)
--   - RLS demo filter V554 oculta a Director (see_demo_data='false')
--   - Resultado: dropdown vacío para login real
--
--   Las 5 filas son tipos UNIVERSALES de troquelado:
--     · Corte
--     · Embutición
--     · Estampación Simple
--     · Progresivo
--     · Transfer
--
--   No son data demo — son catálogo permanente aplicable a cualquier
--   troquel del Grupo Páver. El marcado is_demo_data=1 fue lateral
--   collateral de V532 que extendió DEFAULT 1 a 14 schemas operativos.
--
-- DECISIÓN — 10×opciones aplicada:
--   O1  UPDATE las 5 a is_demo_data=0 (causa raíz)            — 10/10 ★
--   O2  Excluir tabla del RLS filter (como event_bus)         — 6/10
--   O3  Nueva tabla master.process_types global                — 4/10 (over-eng)
--   O4  Reescribir fn_demo_filter para excluir catálogos      — 5/10
--   O5  Trigger UPDATE auto para tablas catálogo               — 4/10
--   O6  Backend filter override Director                       — 3/10 (parche)
--   O7  ADR-005 fase 4 clasificación seed/catalog/operational  — 7/10 (futuro)
--   O8  ENUM hardcoded                                          — 2/10 (rompe extensibilidad)
--   O9  ROL específico can_see_all_master                      — 3/10
--   O10 O1 + INV-PROCESS-TYPES-VISIBLE preventivo               — 10/10 ★
--
--   ELEGIDA O10. Causa raíz + INV preventivo para detectar
--   regresión futura (si alguien añade fila con is_demo_data=1).
--
-- SOLO ADITIVO:
--   UPDATE solo cambia flag de filas existentes. No DROP, no schema.
--
-- ROADMAP:
--   Patrón se repite en otras tablas catálogo (engineering.cam_templates,
--   etc.). V579+ resolverá caso a caso conforme Director reporte bugs
--   similares — "lo vamos a ir solucionando hasta niveles mitocondriales".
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
PRINT '  V578 — engineering.process_types catálogo legítimo';
PRINT '═══════════════════════════════════════════════════════════════';
PRINT '';

-- ============================================================
-- FASE 1 — UPDATE catálogo legítimo
-- ============================================================
DECLARE @before INT, @after INT;
SELECT @before = COUNT(*) FROM engineering.process_types WHERE is_demo_data=0;
PRINT '   Pre-flight: ' + CAST(@before AS varchar) + ' filas marcadas como real (is_demo_data=0).';

UPDATE engineering.process_types
SET is_demo_data = 0
WHERE is_demo_data = 1;
DECLARE @rows_affected INT = @@ROWCOUNT;

SELECT @after = COUNT(*) FROM engineering.process_types WHERE is_demo_data=0;
PRINT '   + UPDATE: ' + CAST(@rows_affected AS varchar) + ' filas marcadas como catálogo real.';
PRINT '   Post-flight: ' + CAST(@after AS varchar) + ' filas reales en engineering.process_types.';
GO

-- ============================================================
-- FASE 2 — INV-PROCESS-TYPES-VISIBLE preventivo
-- ============================================================
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code='INV-PROCESS-TYPES-VISIBLE')
BEGIN
    INSERT INTO dbo.business_invariants
        (id, code, name, description, category, ers_section, biblia_reference,
         enforcement_mechanism, verification_query, violation_severity, is_active, created_at)
    VALUES (
        NEWID(),
        'INV-PROCESS-TYPES-VISIBLE',
        'engineering.process_types debe tener ≥5 catálogo visible login real',
        N'Tipos de proceso universal de troquelado (Corte, Embutición, Estampación '
        + N'Simple, Progresivo, Transfer) son catálogo permanente. Deben estar '
        + N'marcados is_demo_data=0 para que el dropdown del frontend DieDetail '
        + N'línea 374 los muestre al Director en login real. Si baja de 5, '
        + N'investigar regresión (V578 originó cobertura).',
        'recambios',
        'BD',
        N'V578 fix bug dropdown dies + ADR-005 catálogo legítimo',
        N'Mínimo 5 process_types reales visibles.',
        N'SELECT CASE WHEN COUNT(*) < 5 THEN 5 - COUNT(*) ELSE 0 END AS violations '
        + N'FROM engineering.process_types WHERE is_demo_data=0 AND is_active=1',
        'HIGH',
        1,
        SYSUTCDATETIME()
    );
    PRINT '   + INV-PROCESS-TYPES-VISIBLE creado.';
END
ELSE PRINT '   = INV-PROCESS-TYPES-VISIBLE ya existe — skip.';
GO

-- ============================================================
-- FASE 3 — Verificación: simular Director login real
-- ============================================================
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

EXEC sp_set_session_context @key=N'see_demo_data', @value=N'false';

DECLARE @visible INT;
SELECT @visible = COUNT(*) FROM engineering.process_types;
PRINT '';
PRINT '   FASE 3 — Verificación login real (see_demo_data=false):';
PRINT '     process_types visibles: ' + CAST(@visible AS varchar) + ' (esperado: 5)';
IF @visible = 5
    PRINT '     ✅ PASS — Dropdown DieDetail mostrará 5 opciones al Director.';
ELSE
    PRINT '     ⚠ WARN — esperaba 5, hay ' + CAST(@visible AS varchar);

-- Listar para confirmación visual
SELECT name FROM engineering.process_types ORDER BY name;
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

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='578')
INSERT INTO dbo.migration_history
       (version, script_name, checksum, applied_by, applied_at, success,
        created_at, created_by, modified_at, modified_by)
VALUES ('578', 'V578_process_types_catalog_legitimate.sql', '__V578_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1,
        SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
GO

PRINT '';
PRINT 'V578 COMPLETADA — bug dropdown Crear Troquel cerrado raíz.';
GO
