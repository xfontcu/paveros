-- =============================================================================
-- V643 — Fix INV verification_query drift (3 invariantes con objetos BD inexistentes)
-- Autor  : Director Xavier Fontcuberta / Claude Sonnet 4.6
-- Fecha  : 2026-05-31
-- Ticket : INV-SUPPLIER-LT-REAL-CALCULATED | INV-CERT-NOT-EXPIRED-30D | INV-DIE-STAMPED-MATERIAL
-- Idempotente: SÍ (UPDATE por code, no inserta)
-- Pre-flight verificado: las 3 queries nuevas ejecutan sin error y devuelven COUNT(*) correcto
-- =============================================================================

-- ─────────────────────────────────────────────────────────────────────────────
-- DIAGNÓSTICO PREVIO
-- ─────────────────────────────────────────────────────────────────────────────
-- INV-SUPPLIER-LT-REAL-CALCULATED
--   Bug: referenciaba columna `is_preferred` que NO existe en
--        engineering.component_supplier_alternatives.
--   Fix: la columna correcta es `is_primary` (columna bit NOT NULL en la tabla).
--
-- INV-CERT-NOT-EXPIRED-30D
--   Bug: subquery referenciaba tabla `knowledge.action_items` que NO existe.
--        La INV comprobaba claves criptográficas a punto de expirar (<=30 días)
--        y buscaba si existía un action_item de renovación.
--   Fix: eliminar subquery de knowledge.action_items. La INV queda simplificada:
--        detecta claves activas con expiry_date en los próximos 30 días
--        (0 filas = ninguna en riesgo = PASS). La acción correctiva queda en
--        manos del responsable de seguridad, no en una tabla que no existe.
--        Nota: la tabla knowledge.action_items podría crearse en sprint futuro
--              (ADR pendiente). Cuando exista, revisar esta query.
--
-- INV-DIE-STAMPED-MATERIAL
--   Bug: referenciaba tabla `dbo.system_state` que NO existe.
--        La tabla real es dome_core.system_state con columna `state_mode`
--        (no `mode`) y filtro adicional `is_active = 1`.
--   Fix: corregir schema (dbo → dome_core), nombre columna (mode → state_mode)
--        y añadir filtro is_active = 1 para leer solo el estado activo actual.
-- ─────────────────────────────────────────────────────────────────────────────

-- 1/3 ─ INV-SUPPLIER-LT-REAL-CALCULATED
--        is_preferred → is_primary (columna real)
-- ─────────────────────────────────────────────────────────────────────────────
UPDATE dbo.business_invariants
SET
    verification_query = N'SELECT COUNT(*) AS violations
FROM engineering.component_supplier_alternatives
WHERE is_primary = 1
  AND is_active = 1
  AND last_calculated_at IS NOT NULL
  AND lead_time_days_real_avg IS NULL',
    is_active          = 1
WHERE code = N'INV-SUPPLIER-LT-REAL-CALCULATED';
GO

-- 2/3 ─ INV-CERT-NOT-EXPIRED-30D
--        Eliminada subquery a knowledge.action_items (tabla inexistente).
--        La invariante detecta claves criptográficas activas a <=30 días de
--        expirar. Violación = 0 → PASS (ninguna clave en riesgo inmediato).
-- ─────────────────────────────────────────────────────────────────────────────
UPDATE dbo.business_invariants
SET
    verification_query = N'SELECT COUNT(*) AS violations
FROM security.cryptographic_keys
WHERE is_active = 1
  AND expiry_date IS NOT NULL
  AND DATEDIFF(DAY, GETDATE(), expiry_date) <= 30',
    is_active          = 1
WHERE code = N'INV-CERT-NOT-EXPIRED-30D';
GO

-- 3/3 ─ INV-DIE-STAMPED-MATERIAL
--        dbo.system_state (inexistente) → dome_core.system_state (real)
--        columna mode → state_mode; añadido filtro is_active = 1
-- ─────────────────────────────────────────────────────────────────────────────
UPDATE dbo.business_invariants
SET
    verification_query = N'SELECT COUNT(*) AS violations
FROM engineering.dies
WHERE is_active = 1
  AND is_demo_data = 0
  AND stamping_material_id IS NULL
  AND EXISTS (
      SELECT 1
      FROM dome_core.system_state
      WHERE state_mode = ''NORMAL''
        AND is_active  = 1
  )',
    is_active          = 1
WHERE code = N'INV-DIE-STAMPED-MATERIAL';
GO

-- ─────────────────────────────────────────────────────────────────────────────
-- VERIFICACIÓN POST-APPLY (ejecutar manualmente para confirmar)
-- ─────────────────────────────────────────────────────────────────────────────
-- SELECT code, is_active,
--        LEFT(verification_query, 120) AS query_preview
-- FROM dbo.business_invariants
-- WHERE code IN (
--     'INV-SUPPLIER-LT-REAL-CALCULATED',
--     'INV-CERT-NOT-EXPIRED-30D',
--     'INV-DIE-STAMPED-MATERIAL'
-- );
--
-- Ejecutar cada query para confirmar que no lanza error:
-- EXEC sp_executesql @stmt = (SELECT verification_query FROM dbo.business_invariants WHERE code = 'INV-SUPPLIER-LT-REAL-CALCULATED');
-- EXEC sp_executesql @stmt = (SELECT verification_query FROM dbo.business_invariants WHERE code = 'INV-CERT-NOT-EXPIRED-30D');
-- EXEC sp_executesql @stmt = (SELECT verification_query FROM dbo.business_invariants WHERE code = 'INV-DIE-STAMPED-MATERIAL');
-- =============================================================================
