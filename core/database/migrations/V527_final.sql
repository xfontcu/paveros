-- ============================================================================
-- V527 — SENTINEL (marcador fin sprint 2026-05-27, NO contiene DDL)
-- ============================================================================
-- Forense 2026-05-28: este archivo se reconstruye PGO como placeholder
-- explicativo. La fila V527 en dbo.migration_history fue insertada
-- manualmente el 2026-05-27 20:53:27.530 por DOMINIO\xfontcuberta con
-- checksum='final' (no SHA-256 como las demás del sprint) y NO produjo
-- ningún cambio en sys.objects ni nexus.change_log.
--
-- Evidencia:
--   - migration_history.checksum = 'final' (literal, no hash). Las demás del
--     sprint V515-V526 tienen 'checksum=__PLACEHOLDER__'.
--   - sys.objects.create_date entre 2026-05-27 20:50 y 21:00 → 0 objetos.
--   - nexus.change_log para 2026-05-27 → 0 filas.
--
-- Conclusión: V527 es un MARCADOR SENTINEL para indicar "fin oficial de
-- sprint", no una migración con DDL. La BD permanece reproducible:
-- aplicar V515 → ... → V526 produce el mismo estado que aplicar V515 → V527.
--
-- Solo Aditivo: ningún cambio retroactivo en migration_history. Este archivo
-- se añade en disco para que la secuencia de migrations/ sea contigua y el
-- siguiente compañero entienda la naturaleza de la fila V527.
--
-- Compromiso 50 años: si alguien recrea PaverBD aplicando migrations/*.sql
-- en orden numérico, V527 ejecuta el PRINT debajo (idempotente, sin efectos)
-- y la migración 528 sigue normalmente.
-- ============================================================================

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET NOCOUNT ON;
GO

PRINT '────────────────────────────────────────────────────────────';
PRINT 'V527 SENTINEL — marcador fin sprint 2026-05-27';
PRINT 'Sin DDL. Documentado en forense mitocondrial 2026-05-28.';
PRINT 'Ver F:/PaverOS/audits/2026-05-28-mitocondrial.md';
PRINT '────────────────────────────────────────────────────────────';
GO
