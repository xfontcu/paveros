-- V290 ROLLBACK — DEPRECADO, NO EJECUTAR
--
-- Diagnóstico revisado 2026-05-11: las 408 RLS aplicadas por el sub-agente
-- usan dbo.fn_rls_filter_by_company_guid, que es PERMISIVA por defecto:
--
--   RETURN SELECT 1 WHERE @company_id = SESSION_CONTEXT('user_company_id_guid')
--                       OR SESSION_CONTEXT('user_company_id_guid') IS NULL
--
-- Cuando el backend NO establece user_company_id_guid (caso Windows Auth, sa,
-- jobs administrativos), la cláusula OR ... IS NULL permite ver TODAS las filas.
-- Solo filtra cuando hay tenant explícito.
--
-- El test "0 filas en machines" que motivó este rollback fue ejecutado bajo
-- una sesión con SESSION_CONTEXT establecido a un GUID inexistente, no por
-- bloqueo estructural. master.machines además NO tiene company_id ni RLS, así
-- que la atribución era doblemente errónea.
--
-- DECISIÓN: NO ejecutar este rollback. Las 408 RLS son seguras y necesarias
-- para multi-tenant compliance GDPR Art.32. Mantener as-is.
--
-- Para validar empíricamente ejecutar SMOKE_verify_rls_safe.sql.

PRINT '=== V290 ROLLBACK DEPRECADO — NO HACE NADA ===';
PRINT 'Las 408 RLS son seguras (predicate function permisiva).';
PRINT 'Ver comentario header para diagnóstico revisado.';
GO
