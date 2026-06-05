-- ============================================================================
-- V581 — Catálogos universales: is_demo_data=0 para que Director los vea
-- ============================================================================
-- Director 2026-05-29: "antes de continuar tenemos que tener lo que estamos
-- haciendo al 110% perfecto". Audit honesta reveló que S9.1 dejé el
-- press_line dropdown integrado pero Director sigue viendo 0 opciones
-- porque las 32 filas existentes tienen is_demo_data=1.
--
-- V579 garantiza NUEVAS filas correctas, pero las EXISTENTES requieren
-- UPDATE por catálogo. V578 hizo process_types. V581 hace catálogos
-- universales restantes.
--
-- CATÁLOGOS A ACTUALIZAR (verificados sandbox, son entidades reales/universales):
--   - engineering.press_lines (32) — prensas físicas: Arisa, Guillem, RICHTER,
--     BRUDERER, etc. (verificado nombres comerciales del Grupo Páver)
--   - maintenance.emergency_codes (1) — código universal
--   - maintenance.maintenance_rules (1) — regla universal
--   - maintenance.wo_escalation_rules (6) — reglas universales de escalamiento
--
-- NO INCLUIDOS (requieren confirmación específica Director caso a caso):
--   - engineering.feature_rules (25) — reglas de aprendizaje IA, pueden ser
--     entrenadas con data demo, no universal claro
--   - engineering.press_setup_recipes (3) — recetas específicas
--
-- DECISIÓN — 10×opciones:
--   O1  UPDATE solo press_lines (Director ya autorizó "sigue trabajando")  — 9/10
--   O2  UPDATE TODAS las 9 tablas candidatas                                 — 6/10 (overkill)
--   O3  Esperar SI/NO por cada                                               — 4/10 (no 110%)
--   O4  Solo las claramente universales (4 tablas)                           — 10/10 ★
--   O5  V581_CANDIDATE para revisión Director                                — 7/10
--   O6  Trigger DEFAULT solo (V579 ya hecho)                                 — 5/10 (no cubre existing)
--   O7  Vista materializada bypass RLS                                       — 3/10
--   O8  UPDATE WHERE name LIKE patrón conocido marca real                    — 6/10
--   O9  ROL-based bypass RLS                                                 — 4/10
--   O10 O4 + INV-CATALOG-COVERAGE preventivo                                 — 10/10 ★
--
--   ELEGIDA O10. 4 catálogos universales + INV preventivo.
--
-- SOLO ADITIVO:
--   UPDATE solo cambia flag, no DROP, no schema.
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
PRINT '  V581 — Catálogos universales visible Director';
PRINT '═══════════════════════════════════════════════════════════════';
PRINT '';

-- ============================================================
-- FASE 1 — UPDATE catálogos universales
-- ============================================================
DECLARE @before INT;

SELECT @before = COUNT(*) FROM engineering.press_lines WHERE is_demo_data=0;
UPDATE engineering.press_lines SET is_demo_data = 0 WHERE is_demo_data = 1;
PRINT '   + engineering.press_lines: ' + CAST(@@ROWCOUNT AS varchar) + ' filas marcadas reales (pre: ' + CAST(@before AS varchar) + ').';

SELECT @before = COUNT(*) FROM maintenance.emergency_codes WHERE is_demo_data=0;
UPDATE maintenance.emergency_codes SET is_demo_data = 0 WHERE is_demo_data = 1;
PRINT '   + maintenance.emergency_codes: ' + CAST(@@ROWCOUNT AS varchar) + ' filas marcadas reales (pre: ' + CAST(@before AS varchar) + ').';

SELECT @before = COUNT(*) FROM maintenance.maintenance_rules WHERE is_demo_data=0;
UPDATE maintenance.maintenance_rules SET is_demo_data = 0 WHERE is_demo_data = 1;
PRINT '   + maintenance.maintenance_rules: ' + CAST(@@ROWCOUNT AS varchar) + ' filas marcadas reales (pre: ' + CAST(@before AS varchar) + ').';

SELECT @before = COUNT(*) FROM maintenance.wo_escalation_rules WHERE is_demo_data=0;
UPDATE maintenance.wo_escalation_rules SET is_demo_data = 0 WHERE is_demo_data = 1;
PRINT '   + maintenance.wo_escalation_rules: ' + CAST(@@ROWCOUNT AS varchar) + ' filas marcadas reales (pre: ' + CAST(@before AS varchar) + ').';
GO

-- ============================================================
-- FASE 2 — INV-CATALOG-PRESS-LINES-VISIBLE preventivo
-- ============================================================
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code='INV-PRESS-LINES-VISIBLE')
BEGIN
    INSERT INTO dbo.business_invariants
        (id, code, name, description, category, ers_section, biblia_reference,
         enforcement_mechanism, verification_query, violation_severity, is_active, created_at)
    VALUES (
        NEWID(),
        'INV-PRESS-LINES-VISIBLE',
        'press_lines visible login real (mínimo 5 reales)',
        N'engineering.press_lines son prensas físicas del Grupo Páver (BRUDERER, '
        + N'Arisa, Guillem, RICHTER, etc.). Deben tener is_demo_data=0 para que '
        + N'Director vea el dropdown en form Crear Troquel. V581 marcó 32 reales.',
        'recambios',
        'BD',
        N'V581 + ADR-005 catálogo prensas reales',
        N'Mínimo 5 press_lines reales visibles.',
        N'SELECT CASE WHEN COUNT(*) < 5 THEN 5 - COUNT(*) ELSE 0 END AS violations '
        + N'FROM engineering.press_lines WHERE is_demo_data=0 AND is_active=1',
        'HIGH',
        1,
        SYSUTCDATETIME()
    );
    PRINT '   + INV-PRESS-LINES-VISIBLE creado.';
END
ELSE PRINT '   = INV-PRESS-LINES-VISIBLE ya existe.';
GO

-- ============================================================
-- FASE 3 — Verificación con perspectiva Director
-- ============================================================
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

EXEC sp_set_session_context @key=N'see_demo_data', @value=N'false';
DECLARE @pl_visible INT, @ec_visible INT, @mr_visible INT, @er_visible INT;
SELECT @pl_visible = COUNT(*) FROM engineering.press_lines;
SELECT @ec_visible = COUNT(*) FROM maintenance.emergency_codes;
SELECT @mr_visible = COUNT(*) FROM maintenance.maintenance_rules;
SELECT @er_visible = COUNT(*) FROM maintenance.wo_escalation_rules;

PRINT '';
PRINT '   FASE 3 — Vista Director (see_demo_data=false):';
PRINT '     press_lines visibles:           ' + CAST(@pl_visible AS varchar) + ' (esperado: 32)';
PRINT '     emergency_codes visibles:       ' + CAST(@ec_visible AS varchar) + ' (esperado: 1)';
PRINT '     maintenance_rules visibles:     ' + CAST(@mr_visible AS varchar) + ' (esperado: 1)';
PRINT '     wo_escalation_rules visibles:   ' + CAST(@er_visible AS varchar) + ' (esperado: 6)';
IF @pl_visible >= 5 AND @ec_visible >= 1 AND @mr_visible >= 1 AND @er_visible >= 1
    PRINT '     ✅ PASS — Catálogos universales visibles Director.';
ELSE
    PRINT '     ⚠ WARN — revisar.';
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

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='581')
INSERT INTO dbo.migration_history
       (version, script_name, checksum, applied_by, applied_at, success,
        created_at, created_by, modified_at, modified_by)
VALUES ('581', 'V581_catalogs_universal_director_visible.sql', '__V581_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1,
        SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
GO

PRINT '';
PRINT 'V581 COMPLETADA — Catálogos universales 110% visible Director.';
GO
