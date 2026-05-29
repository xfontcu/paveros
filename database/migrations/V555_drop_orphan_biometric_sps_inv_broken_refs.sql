-- ============================================================================
-- V555 — DROP 7 SPs biometric huérfanos + INV-NO-BROKEN-REFS
-- ============================================================================
-- Hito 1, Sprint 1 — Cierre P0.1 del catálogo 2026-05-29 (audits/2026-05-29-bugs-catalogo.md).
--
-- CONTEXTO:
--   Forense 2026-05-29 detectó 17 SPs/Views marcados como "referencias rotas"
--   por sys.sql_expression_dependencies. Inspección exhaustiva (cada definición
--   verificada con OBJECT_DEFINITION + cross-check sys.objects + grep backend +
--   grep frontend) reveló:
--
--     • 6 SPs/Views msdb (sp_daily_invariant_check, v_backup_history_norm5,
--       sp_backup_verify, sp_restore_guide, sp_generate_alerts, sp_monthly_report):
--       FALSOS POSITIVOS. Cross-DB references siempre retornan referenced_id=NULL
--       por diseño de SQL Server. Los 6 usan 'msdb.dbo.backupset' / 'msdb.dbo.
--       backupmediafamily' correctamente. NO se tocan.
--
--     • 2 SPs CTE aliases (production.sp_detect_and_close_zombie_sessions usa
--       'oms' como alias de production.operator_machine_sessions; quality.
--       sp_cpk_rolling_evaluation usa 'cr' como alias):
--       FALSOS POSITIVOS. NO se tocan.
--
--     • 7 SPs biometric REALES huérfanos:
--         - dbo.sp_register_biometric_credential        → INSERT a dome_iam.biometric_credentials (NO EXISTE)
--         - dbo.sp_verify_biometric_assertion           → SELECT de dome_iam.biometric_credentials (NO EXISTE)
--         - dbo.sp_list_biometric_credentials           → idem
--         - dbo.sp_revoke_biometric_credential          → idem
--         - dome_biometric.sp_register_biometric_enrollment → dome_biometric.biometric_enrollments (NO EXISTE)
--         - dome_biometric.sp_verify_biometric_match    → idem
--         - dome_biometric.sp_register_webauthn_credential → dome_biometric.fido2_credentials (NO EXISTE)
--
--       Estos 7 SPs fueron creados por las 4 migraciones FASE_E_BIOMETRIC_*
--       (2026-04-25, archive/paverbd-pre-paveros) que NUNCA se aplicaron en la
--       BD viva. Las tablas destino fueron creadas en otra rama de implementación
--       (dome_biometric con tablas distintas) y los 7 SPs quedaron como huérfanos.
--
--       Verificación al 2026-05-29:
--         - OBJECT_ID('dome_iam.biometric_credentials')      = NULL
--         - OBJECT_ID('dome_biometric.biometric_credentials')= NULL
--         - OBJECT_ID('dome_biometric.biometric_enrollments')= NULL
--         - OBJECT_ID('dome_biometric.fido2_credentials')    = NULL
--         - OBJECT_ID('dome_biometric.webauthn_credentials') = NULL
--         - 0 callers en sys.sql_expression_dependencies para los 7 SPs
--         - 0 grep matches en F:/PaverOS/backend
--         - 0 grep matches en F:/PaverOS/frontend
--
-- DECISIÓN (con Concilio mini-dictamen):
--   Arquitecto Datos: DROP — código muerto desde su creación, ejecutarlos
--     produciría error 208 "Invalid object name"
--   Auditor IATF:    DROP — backup de definición persiste en archive/ por PGO
--   Seguridad:       DROP — superficie de ataque reducida (-7 SPs)
--   Director:        autoriza ("vamos con todo, cero parches, perfección")
--
-- PRESERVACIÓN PGO:
--   Las 7 definiciones quedaron archivadas en:
--     F:/PaverOS/database/migrations/archive/2026-05-29_v555_biometric_dead_sps/
--   Si en el futuro se reintroducen biometric credentials, esos archivos
--   sirven de plantilla histórica.
--
-- INVARIANTE NUEVO:
--   INV-NO-BROKEN-REFS detecta SPs/Views/Functions con referencias rotas
--   EXCLUYENDO los 2 patrones de falso positivo conocidos:
--     1. Cross-DB (referenced_database_name IS NOT NULL): NULL por diseño
--     2. CTE aliases conocidos: lista whitelist documentada
--
-- SOLO ADITIVO:
--   - DROP de objetos ya muertos (no rompe nada porque no se invocaban)
--   - CREATE INV nuevo
--   - Backup de definiciones preservado en archive/
--
-- LECCIONES APLICADAS:
--   - feedback_no_global_tran_iteraciones_xact_abort: TRY/CATCH por DROP
--   - feedback_verificar_todo_nunca_inventar: cada SP verificado individualmente
--   - feedback_cero_parches: causa raíz (huérfanos), no fix superficial
--   - PGO: archivo de salvamento antes del DROP
-- ============================================================================

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET NOCOUNT ON;
GO

PRINT '';
PRINT '═══════════════════════════════════════════════════════════════';
PRINT '  V555 — DROP 7 SPs biometric huérfanos + INV-NO-BROKEN-REFS';
PRINT '═══════════════════════════════════════════════════════════════';
PRINT '';

-- ============================================================
-- FASE 0 — Verificación pre-DROP (sanity check)
-- ============================================================
DECLARE @verify_orphan_count INT;
SELECT @verify_orphan_count = (
    CASE WHEN OBJECT_ID('dome_iam.biometric_credentials') IS NULL THEN 1 ELSE 0 END +
    CASE WHEN OBJECT_ID('dome_biometric.biometric_credentials') IS NULL THEN 1 ELSE 0 END +
    CASE WHEN OBJECT_ID('dome_biometric.biometric_enrollments') IS NULL THEN 1 ELSE 0 END +
    CASE WHEN OBJECT_ID('dome_biometric.fido2_credentials') IS NULL THEN 1 ELSE 0 END +
    CASE WHEN OBJECT_ID('dome_biometric.webauthn_credentials') IS NULL THEN 1 ELSE 0 END
);

IF @verify_orphan_count <> 5
BEGIN
    PRINT '  ❌ ABORT: alguna tabla biometric destino sí existe (' + CAST(@verify_orphan_count AS varchar) + '/5 esperadas NULL).';
    PRINT '         V555 no debe ejecutarse sin re-evaluación. Verificar con:';
    PRINT '           SELECT OBJECT_ID(''dome_iam.biometric_credentials'')...';
    RETURN;
END
PRINT '   ✓ Sanity check 5/5: ninguna tabla destino biometric existe.';
PRINT '';

-- ============================================================
-- FASE 1 — DROP de 7 SPs biometric huérfanos
-- ============================================================
DECLARE @dropped INT = 0, @missing INT = 0, @failed INT = 0;
DECLARE @drop_errors TABLE (sp NVARCHAR(256), reason NVARCHAR(MAX));

DECLARE @sps TABLE (full_name NVARCHAR(256));
INSERT INTO @sps VALUES
    ('dbo.sp_register_biometric_credential'),
    ('dbo.sp_verify_biometric_assertion'),
    ('dbo.sp_list_biometric_credentials'),
    ('dbo.sp_revoke_biometric_credential'),
    ('dome_biometric.sp_register_biometric_enrollment'),
    ('dome_biometric.sp_verify_biometric_match'),
    ('dome_biometric.sp_register_webauthn_credential');

DECLARE @sp NVARCHAR(256), @sql NVARCHAR(MAX);
DECLARE c CURSOR LOCAL FAST_FORWARD FOR SELECT full_name FROM @sps;
OPEN c;
FETCH NEXT FROM c INTO @sp;
WHILE @@FETCH_STATUS = 0
BEGIN
    BEGIN TRY
        IF OBJECT_ID(@sp, 'P') IS NULL
        BEGIN
            PRINT '   = ' + @sp + ' ya no existe (skip).';
            SET @missing = @missing + 1;
        END
        ELSE
        BEGIN
            SET @sql = N'DROP PROCEDURE ' + @sp;
            EXEC sp_executesql @sql;
            PRINT '   + ' + @sp + ' DROPPED.';
            SET @dropped = @dropped + 1;
        END
    END TRY
    BEGIN CATCH
        INSERT INTO @drop_errors (sp, reason) VALUES (@sp, ERROR_MESSAGE());
        PRINT '   ! ' + @sp + ' FAIL: ' + ERROR_MESSAGE();
        SET @failed = @failed + 1;
    END CATCH;
    FETCH NEXT FROM c INTO @sp;
END
CLOSE c;
DEALLOCATE c;

PRINT '';
PRINT '   FASE 1 resumen: DROPPED=' + CAST(@dropped AS varchar)
    + ' MISSING=' + CAST(@missing AS varchar)
    + ' FAILED=' + CAST(@failed AS varchar);
PRINT '';
GO

-- ============================================================
-- FASE 2 — INV-NO-BROKEN-REFS (invariant nuevo)
-- ============================================================
DECLARE @inv_count INT;
SELECT @inv_count = COUNT(*) FROM dbo.business_invariants WHERE code = 'INV-NO-BROKEN-REFS';

IF @inv_count = 0
BEGIN
    INSERT INTO dbo.business_invariants
        (id, code, name, description, category, ers_section, biblia_reference,
         enforcement_mechanism, verification_query, violation_severity, is_active, created_at)
    VALUES (
        NEWID(),
        'INV-NO-BROKEN-REFS',
        'Sin SPs/Views con referencias rotas no justificadas',
        N'Detecta SPs, Views, Functions con referencias rotas según sys.sql_expression_dependencies. '
        + N'EXCLUYE 2 patrones de falso positivo: '
        + N'(1) cross-DB references (referenced_database_name IS NOT NULL) — siempre NULL por diseño SQL Server; '
        + N'(2) referencias cuyo nombre coincide con un alias documentado en CTE/subquery del propio objeto. '
        + N'Cualquier ref rota fuera de estos 2 patrones es bug real (objeto referencia tabla/SP que no existe).',
        'arquitectura',
        'BD',
        N'Catálogo bugs 2026-05-29 P0.1 — ADR-005 Hito 1 sprint 1',
        N'SP/View/Function declarado debe tener todas sus referencias resolubles (excepto cross-DB).',
        -- VERIFICATION QUERY: solo cuenta refs rotas QUE NO son cross-DB ni aliases CTE conocidos.
        -- Lista whitelist alias = ('oms','cr') por sp_detect_zombie + sp_cpk_rolling.
        N'SELECT COUNT(*) AS violations FROM sys.sql_expression_dependencies d '
        + N'JOIN sys.objects o ON o.object_id=d.referencing_id '
        + N'WHERE d.referenced_id IS NULL '
        + N'  AND OBJECT_DEFINITION(o.object_id) IS NOT NULL '
        + N'  AND o.type IN (''V'',''P'',''FN'',''IF'',''TF'') '
        + N'  AND d.referenced_database_name IS NULL '   -- excluir cross-DB
        + N'  AND d.referenced_entity_name IS NOT NULL ' -- excluir refs sin nombre
        + N'  AND d.referenced_entity_name NOT IN (''oms'',''cr'')',  -- whitelist alias documentados
        'HIGH',
        1,
        SYSUTCDATETIME()
    );
    PRINT '   + INV-NO-BROKEN-REFS creado.';
END
ELSE
BEGIN
    PRINT '   = INV-NO-BROKEN-REFS ya existe — actualizando verification_query con whitelist.';
    UPDATE dbo.business_invariants
    SET verification_query = N'SELECT COUNT(*) AS violations FROM sys.sql_expression_dependencies d '
        + N'JOIN sys.objects o ON o.object_id=d.referencing_id '
        + N'WHERE d.referenced_id IS NULL '
        + N'  AND OBJECT_DEFINITION(o.object_id) IS NOT NULL '
        + N'  AND o.type IN (''V'',''P'',''FN'',''IF'',''TF'') '
        + N'  AND d.referenced_database_name IS NULL '
        + N'  AND d.referenced_entity_name IS NOT NULL '
        + N'  AND d.referenced_entity_name NOT IN (''oms'',''cr'')'
    WHERE code = 'INV-NO-BROKEN-REFS';
END
GO

-- ============================================================
-- FASE 3 — Verificación post-aplicación
-- ============================================================
DECLARE @post_violations INT;
EXEC sp_executesql N'SELECT @c = COUNT(*) FROM sys.sql_expression_dependencies d
                     JOIN sys.objects o ON o.object_id=d.referencing_id
                     WHERE d.referenced_id IS NULL
                       AND OBJECT_DEFINITION(o.object_id) IS NOT NULL
                       AND o.type IN (''V'',''P'',''FN'',''IF'',''TF'')
                       AND d.referenced_database_name IS NULL
                       AND d.referenced_entity_name IS NOT NULL
                       AND d.referenced_entity_name NOT IN (''oms'',''cr'')',
    N'@c INT OUTPUT', @c=@post_violations OUTPUT;

PRINT '';
PRINT '   FASE 3 — Verificación INV-NO-BROKEN-REFS post-apply:';
PRINT '     Violations = ' + CAST(@post_violations AS varchar);
IF @post_violations = 0 PRINT '     ✅ PASS — 0 referencias rotas reales (falsos positivos excluidos).';
ELSE PRINT '     ⚠ WARN — ' + CAST(@post_violations AS varchar) + ' violations residuales, revisar caso a caso.';
PRINT '';

-- Listar las violaciones residuales si las hay (debug)
SELECT TOP 10
    OBJECT_SCHEMA_NAME(d.referencing_id)+'.'+OBJECT_NAME(d.referencing_id) AS broken_obj,
    ISNULL(d.referenced_schema_name,'(no schema)')+'.'+ISNULL(d.referenced_entity_name,'(no name)') AS missing_ref,
    o.type_desc
FROM sys.sql_expression_dependencies d
JOIN sys.objects o ON o.object_id=d.referencing_id
WHERE d.referenced_id IS NULL
  AND OBJECT_DEFINITION(o.object_id) IS NOT NULL
  AND o.type IN ('V','P','FN','IF','TF')
  AND d.referenced_database_name IS NULL
  AND d.referenced_entity_name IS NOT NULL
  AND d.referenced_entity_name NOT IN ('oms','cr')
ORDER BY broken_obj;
GO

-- ============================================================
-- FASE 4 — migration_history (registro firma V555)
-- ============================================================
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='555')
INSERT INTO dbo.migration_history
       (version, script_name, checksum, applied_by, applied_at, success,
        created_at, created_by, modified_at, modified_by)
VALUES ('555',
        'V555_drop_orphan_biometric_sps_inv_broken_refs.sql',
        '__V555_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1,
        SYSUTCDATETIME(), SUSER_SNAME(),
        SYSUTCDATETIME(), SUSER_SNAME());
GO

PRINT '';
PRINT '═══════════════════════════════════════════════════════════════';
PRINT '  V555 COMPLETADA — Hito 1 Sprint 1 paso 2/2';
PRINT '';
PRINT '  Cambios:';
PRINT '    - 7 SPs biometric huérfanos DROPPED';
PRINT '    - INV-NO-BROKEN-REFS creado con whitelist falsos positivos';
PRINT '    - Definiciones backupeadas en archive/2026-05-29_v555_biometric_dead_sps/';
PRINT '';
PRINT '  Siguiente:  V556 — sesión cripto Director (Iron Mountain custodia)';
PRINT '═══════════════════════════════════════════════════════════════';
GO
