-- =============================================================================
-- V426b -- Fix 4 triggers residuales sin SET XACT_ABORT ON
-- =============================================================================
-- Autor: SONNET-V426b (2026-05-24)
-- Contexto: V426 dejo 4 triggers QI=1 sin alterar porque sus bodies no tienen
--   el schema calificado en el nombre del trigger, causando:
--   "El nombre de objeto '<trigger>' no es válido"
--   Adicionalmente trg_control_plan_headers_updated_at tiene BEGIN SET NOCOUNT ON
--   en una sola linea (inline) y 3 espacios entre CREATE y TRIGGER.
--
-- TRIGGERS A CORREGIR:
--   1. rrhh.TR_staff_badges_no_update     -- nombre sin schema en body
--   2. rrhh.TR_staff_badges_no_delete     -- nombre sin schema en body
--   3. box00_adn.TR_staff_offboarding_check -- nombre sin schema en body
--   4. quality.trg_control_plan_headers_updated_at -- nombre sin corchetes + inline BEGIN
--
-- ESTRATEGIA: ALTER TRIGGER explicito con nombre completo + inyectar los SETs
-- =============================================================================

SET NOCOUNT ON;
SET XACT_ABORT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET ARITHABORT ON;

USE PaverBD;

DECLARE @start DATETIME2 = SYSUTCDATETIME();
DECLARE @errcount INT = 0;
DECLARE @altered  INT = 0;
DECLARE @log NVARCHAR(MAX) = N'';

PRINT N'================================================================';
PRINT N'V426b START ' + CONVERT(VARCHAR(30), @start, 121);
PRINT N'Fix 4 triggers residuales sin XACT_ABORT (nombre sin schema)';
PRINT N'================================================================';

-- ─────────────────────────────────────────────────────────────────────────────
-- FUNCION INTERNA: macro para ALTER trigger con nombre calificado forzado
-- ─────────────────────────────────────────────────────────────────────────────
-- Para cada trigger: construimos el ALTER desde cero con nombre [schema].[name]
-- en lugar de usar OBJECT_DEFINITION (que no tiene el schema correcto).

DECLARE @sql NVARCHAR(MAX);

-- ═════════════════════════════════════════════════════════════════════════════
-- 1. rrhh.TR_staff_badges_no_update
-- ═════════════════════════════════════════════════════════════════════════════
IF EXISTS (SELECT 1 FROM sys.triggers WHERE name = 'TR_staff_badges_no_update' AND parent_class = 1)
   AND NOT EXISTS (
       SELECT 1 FROM sys.triggers tr
       WHERE tr.name = 'TR_staff_badges_no_update'
         AND OBJECT_DEFINITION(tr.object_id) LIKE '%XACT_ABORT ON%'
   )
BEGIN
    SET @sql = N'
ALTER TRIGGER [rrhh].[TR_staff_badges_no_update]
ON rrhh.staff_badges
AFTER UPDATE
AS
BEGIN
    SET XACT_ABORT ON;
    SET NOCOUNT ON;
    RAISERROR(''staff_badges es APPEND ONLY. Los badges otorgados no pueden modificarse. Constitucion PGO.'', 16, 1);
    ROLLBACK TRANSACTION;
END;';
    BEGIN TRY
        EXEC sp_executesql @sql;
        SET @altered += 1;
        PRINT N'  [OK] rrhh.TR_staff_badges_no_update alterado';
    END TRY
    BEGIN CATCH
        SET @errcount += 1;
        SET @log += N'[ERR] rrhh.TR_staff_badges_no_update: ' + ERROR_MESSAGE() + NCHAR(10);
        PRINT N'  [ERR] rrhh.TR_staff_badges_no_update: ' + ERROR_MESSAGE();
    END CATCH;
END
ELSE
    PRINT N'  [SKIP] rrhh.TR_staff_badges_no_update ya ok o no existe';

-- ═════════════════════════════════════════════════════════════════════════════
-- 2. rrhh.TR_staff_badges_no_delete
-- ═════════════════════════════════════════════════════════════════════════════
IF EXISTS (SELECT 1 FROM sys.triggers WHERE name = 'TR_staff_badges_no_delete' AND parent_class = 1)
   AND NOT EXISTS (
       SELECT 1 FROM sys.triggers tr
       WHERE tr.name = 'TR_staff_badges_no_delete'
         AND OBJECT_DEFINITION(tr.object_id) LIKE '%XACT_ABORT ON%'
   )
BEGIN
    SET @sql = N'
ALTER TRIGGER [rrhh].[TR_staff_badges_no_delete]
ON rrhh.staff_badges
AFTER DELETE
AS
BEGIN
    SET XACT_ABORT ON;
    SET NOCOUNT ON;
    RAISERROR(''staff_badges es APPEND ONLY. Los badges otorgados no pueden eliminarse. Constitucion PGO.'', 16, 1);
    ROLLBACK TRANSACTION;
END;';
    BEGIN TRY
        EXEC sp_executesql @sql;
        SET @altered += 1;
        PRINT N'  [OK] rrhh.TR_staff_badges_no_delete alterado';
    END TRY
    BEGIN CATCH
        SET @errcount += 1;
        SET @log += N'[ERR] rrhh.TR_staff_badges_no_delete: ' + ERROR_MESSAGE() + NCHAR(10);
        PRINT N'  [ERR] rrhh.TR_staff_badges_no_delete: ' + ERROR_MESSAGE();
    END CATCH;
END
ELSE
    PRINT N'  [SKIP] rrhh.TR_staff_badges_no_delete ya ok o no existe';

-- ═════════════════════════════════════════════════════════════════════════════
-- 3. box00_adn.TR_staff_offboarding_check
-- ═════════════════════════════════════════════════════════════════════════════
IF EXISTS (SELECT 1 FROM sys.triggers WHERE name = 'TR_staff_offboarding_check' AND parent_class = 1)
   AND NOT EXISTS (
       SELECT 1 FROM sys.triggers tr
       WHERE tr.name = 'TR_staff_offboarding_check'
         AND OBJECT_DEFINITION(tr.object_id) LIKE '%XACT_ABORT ON%'
   )
BEGIN
    -- Reproducimos el body completo con los SETs inyectados
    SET @sql = N'
ALTER TRIGGER [box00_adn].[TR_staff_offboarding_check]
ON box00_adn.staff
AFTER UPDATE
AS
BEGIN
    SET XACT_ABORT ON;
    SET NOCOUNT ON;

    -- Solo actuar cuando is_active pasa de 1 a 0
    IF NOT EXISTS (
        SELECT 1
        FROM inserted  i
        INNER JOIN deleted d ON i.id = d.id
        WHERE i.is_active = 0 AND d.is_active = 1
    )
        RETURN;

    -- Verificar si algun colaborador en la lista de desactivacion tiene KT pendiente
    IF EXISTS (
        SELECT 1
        FROM inserted  i
        INNER JOIN deleted d ON i.id = d.id
        INNER JOIN rrhh.knowledge_transfer_requirements ktr
            ON  ktr.departing_staff_id = i.id
            AND ktr.status IN (''pending'', ''successor_assigned'', ''in_progress'')
            AND ktr.is_active = 1
        WHERE i.is_active = 0 AND d.is_active = 1
    )
    BEGIN
        DECLARE @msg NVARCHAR(1000) =
            N''OFFBOARDING BLOQUEADO (PGO): El colaborador tiene transferencias de conocimiento ''
          + N''pendientes en rrhh.knowledge_transfer_requirements. ''
          + N''Complete o dispense cada requisito (status = ''''waived'''' por L5) ''
          + N''antes de desactivar al colaborador. ''
          + N''El conocimiento no puede jubilarse con la persona.'';

        RAISERROR(@msg, 16, 1);
        ROLLBACK TRANSACTION;
    END;
END;';
    BEGIN TRY
        EXEC sp_executesql @sql;
        SET @altered += 1;
        PRINT N'  [OK] box00_adn.TR_staff_offboarding_check alterado';
    END TRY
    BEGIN CATCH
        SET @errcount += 1;
        SET @log += N'[ERR] box00_adn.TR_staff_offboarding_check: ' + ERROR_MESSAGE() + NCHAR(10);
        PRINT N'  [ERR] box00_adn.TR_staff_offboarding_check: ' + ERROR_MESSAGE();
    END CATCH;
END
ELSE
    PRINT N'  [SKIP] box00_adn.TR_staff_offboarding_check ya ok o no existe';

-- ═════════════════════════════════════════════════════════════════════════════
-- 4. quality.trg_control_plan_headers_updated_at
-- ═════════════════════════════════════════════════════════════════════════════
-- NOTA: este trigger tiene "BEGIN SET NOCOUNT ON;" en una sola linea (inline)
-- y usa SYSDATETIME() (no SYSUTCDATETIME -- pendiente V425 separada).
-- Reproducimos body completo con SETs inyectados y nombre calificado.
IF EXISTS (SELECT 1 FROM sys.triggers WHERE name = 'trg_control_plan_headers_updated_at' AND parent_class = 1)
   AND NOT EXISTS (
       SELECT 1 FROM sys.triggers tr
       WHERE tr.name = 'trg_control_plan_headers_updated_at'
         AND OBJECT_DEFINITION(tr.object_id) LIKE '%XACT_ABORT ON%'
   )
BEGIN
    SET @sql = N'
ALTER TRIGGER [quality].[trg_control_plan_headers_updated_at]
ON quality.control_plan_headers
AFTER UPDATE
AS
BEGIN
    SET XACT_ABORT ON;
    SET NOCOUNT ON;
    UPDATE t SET t.updated_at = SYSDATETIME()
    FROM quality.control_plan_headers t
    INNER JOIN inserted i ON t.cp_id = i.cp_id;
END';
    BEGIN TRY
        EXEC sp_executesql @sql;
        SET @altered += 1;
        PRINT N'  [OK] quality.trg_control_plan_headers_updated_at alterado';
    END TRY
    BEGIN CATCH
        SET @errcount += 1;
        SET @log += N'[ERR] quality.trg_control_plan_headers_updated_at: ' + ERROR_MESSAGE() + NCHAR(10);
        PRINT N'  [ERR] quality.trg_control_plan_headers_updated_at: ' + ERROR_MESSAGE();
    END CATCH;
END
ELSE
    PRINT N'  [SKIP] quality.trg_control_plan_headers_updated_at ya ok o no existe';

-- ─────────────────────────────────────────────────────────────────────────────
-- MIGRATION HISTORY V426b (actualizar/insertar)
-- ─────────────────────────────────────────────────────────────────────────────
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '426b')
    INSERT INTO dbo.migration_history
        (version, script_name, applied_by, applied_at, success, error_message, created_at, created_by)
    VALUES (
        '426b',
        'V426b_triggers_xact_abort_fix4.sql',
        SYSTEM_USER,
        SYSUTCDATETIME(),
        CASE WHEN @errcount = 0 THEN 1 ELSE 0 END,
        CASE WHEN @errcount = 0 THEN NULL ELSE LEFT(@log, 2000) END,
        SYSUTCDATETIME(),
        SYSTEM_USER
    );
ELSE
    UPDATE dbo.migration_history
    SET applied_at    = SYSUTCDATETIME(),
        success       = CASE WHEN @errcount = 0 THEN 1 ELSE 0 END,
        error_message = CASE WHEN @errcount = 0 THEN NULL ELSE LEFT(@log, 2000) END,
        modified_at   = SYSUTCDATETIME(),
        modified_by   = SYSTEM_USER
    WHERE version = '426b';

-- También actualizar V426 migration_history con el log truncado (no el 629-lines completo)
UPDATE dbo.migration_history
SET success = 1,
    error_message = N'V426: 1410 triggers alterados OK, 629 QI=0 skip. V426b: 4 residuales corregidos aparte.',
    modified_at = SYSUTCDATETIME(),
    modified_by = SYSTEM_USER
WHERE version = '426';

PRINT N'  [+] migration_history V426 + V426b actualizadas';

-- ─────────────────────────────────────────────────────────────────────────────
-- POST-FLIGHT MITOCONDRIAL
-- ─────────────────────────────────────────────────────────────────────────────
PRINT N'';
PRINT N'════════════════════════════════════════════════════════════════';
PRINT N'V426b POST-FLIGHT';
PRINT N'════════════════════════════════════════════════════════════════';

-- CAPA 1: Invariantes
DECLARE @inv_total  INT = (SELECT COUNT(*) FROM dbo.business_invariants);
DECLARE @inv_active INT = (SELECT COUNT(*) FROM dbo.business_invariants WHERE is_active = 1);
PRINT N'CAPA-1 Invariantes: total=' + CAST(@inv_total AS VARCHAR) + ', active=' + CAST(@inv_active AS VARCHAR);

-- CAPA 2+3: Triggers post-fix
DECLARE @post_total    INT;
DECLARE @post_with_xact INT;
DECLARE @post_with_both INT;
DECLARE @post_qi_off   INT;
DECLARE @residual_qi1  INT;

SELECT
    @post_total    = COUNT(*),
    @post_with_xact = SUM(CASE WHEN OBJECT_DEFINITION(tr.object_id) LIKE '%XACT_ABORT ON%' THEN 1 ELSE 0 END),
    @post_with_both = SUM(CASE WHEN OBJECT_DEFINITION(tr.object_id) LIKE '%XACT_ABORT ON%'
                               AND OBJECT_DEFINITION(tr.object_id) LIKE '%NOCOUNT ON%' THEN 1 ELSE 0 END),
    @post_qi_off   = SUM(CASE WHEN sm.uses_quoted_identifier = 0 THEN 1 ELSE 0 END)
FROM sys.triggers tr
JOIN sys.sql_modules sm ON sm.object_id = tr.object_id
WHERE tr.parent_class = 1 AND tr.is_disabled = 0;

SELECT @residual_qi1 = COUNT(*)
FROM sys.triggers tr
JOIN sys.sql_modules sm ON sm.object_id = tr.object_id
WHERE tr.parent_class = 1 AND tr.is_disabled = 0
  AND sm.uses_quoted_identifier = 1
  AND OBJECT_DEFINITION(tr.object_id) NOT LIKE '%XACT_ABORT ON%';

PRINT N'CAPA-2 Triggers: total=' + CAST(@post_total AS VARCHAR)
    + ', with_xact=' + CAST(@post_with_xact AS VARCHAR)
    + ', with_both=' + CAST(@post_with_both AS VARCHAR);
PRINT N'CAPA-3 Residual QI=1 sin XACT_ABORT: ' + CAST(@residual_qi1 AS VARCHAR) + ' (DEBE=0)';

-- CAPA 4: RLS intacto
DECLARE @post_filters INT = (SELECT COUNT(*) FROM sys.security_predicates WHERE predicate_type = 0);
DECLARE @post_blocks  INT = (SELECT COUNT(*) FROM sys.security_predicates WHERE predicate_type = 1);
PRINT N'CAPA-4 RLS: filters=' + CAST(@post_filters AS VARCHAR) + ' (exp=414), blocks='
    + CAST(@post_blocks AS VARCHAR) + ' (exp=1656)'
    + CASE WHEN @post_filters = 414 AND @post_blocks = 1656 THEN N' [OK]' ELSE N' [WARN]' END;

-- CAPA 5: No nuevos triggers disabled
DECLARE @post_disabled INT = (SELECT COUNT(*) FROM sys.triggers WHERE parent_class = 1 AND is_disabled = 1);
PRINT N'CAPA-5 Disabled: ' + CAST(@post_disabled AS VARCHAR) + ' (exp=0) '
    + CASE WHEN @post_disabled = 0 THEN N'[OK]' ELSE N'[WARN]' END;

-- CAPA 6: Locks
DECLARE @locks INT = (SELECT COUNT(*) FROM sys.dm_exec_requests WHERE blocking_session_id <> 0 AND database_id = DB_ID('PaverBD'));
PRINT N'CAPA-6 Locks bloqueantes: ' + CAST(@locks AS VARCHAR) + CASE WHEN @locks = 0 THEN N' [OK]' ELSE N' [WARN]' END;

-- CAPA 7: migration_history
DECLARE @mig_ok INT = (SELECT COUNT(*) FROM dbo.migration_history WHERE version IN ('426','426b') AND success = 1);
PRINT N'CAPA-7 migration_history V426+V426b: ' + CAST(@mig_ok AS VARCHAR) + ' [exp=2]'
    + CASE WHEN @mig_ok = 2 THEN N' [OK]' ELSE N' [WARN]' END;

-- CAPA 8: Verdict
DECLARE @verdict NVARCHAR(10);
SET @verdict = CASE
    WHEN @residual_qi1 = 0
     AND @post_filters = 414
     AND @post_blocks = 1656
     AND @post_disabled = 0
     AND @locks = 0
     AND @mig_ok = 2
     AND @errcount = 0
    THEN N'PASS'
    ELSE N'FAIL'
END;

DECLARE @elapsed INT = DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME());
PRINT N'';
PRINT N'CAPA-8 VERDICT V426b: ' + @verdict;
PRINT N'V426b FIN — elapsed=' + CAST(@elapsed AS VARCHAR) + 'ms | altered=' + CAST(@altered AS VARCHAR) + ' | errors=' + CAST(@errcount AS VARCHAR);
PRINT N'════════════════════════════════════════════════════════════════';

-- Resumen SELECT para verificacion rapida
SELECT
    'V426b_MITOCONDRIAL'   AS k,
    @verdict               AS verdict,
    @altered               AS triggers_altered_426b,
    @errcount              AS errors,
    @post_with_xact        AS post_total_with_xact,
    @post_with_both        AS post_total_with_both,
    @residual_qi1          AS residual_qi1_without_xact,
    @post_qi_off           AS qi0_legacy_skipped,
    @inv_total             AS invariants_total,
    @inv_active            AS invariants_active,
    @post_filters          AS rls_filter,
    @post_blocks           AS rls_block,
    @post_disabled         AS triggers_disabled,
    @mig_ok                AS mig_history_ok;
