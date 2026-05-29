-- ============================================================================
-- V565 — Fix 2 dome_sentry triggers residuales QI=OFF (cierre 100% V564)
-- ============================================================================
-- Hito 1 Sprint 2 paso 5b/5 — Edge case de V564.
--
-- CONTEXTO:
--   V564 arregló 622 de 624 triggers QI=OFF. Los 2 restantes
--   (dome_sentry.trg_audit_*) fallaron porque su CREATE TRIGGER en el body
--   original NO incluyó el schema en el nombre del trigger:
--     CREATE TRIGGER [trg_audit_dome_sentry_object_registry] ON [dome_sentry].[tabla]
--
--   El cursor de V564 hizo STUFF CREATE→ALTER pero no añadió el schema al
--   nombre del trigger, así que SQL Server buscó el trigger en dbo (default)
--   en lugar de dome_sentry y devolvió "nombre no válido".
--
-- DECISIÓN — fix manual con schema explícito.
--
-- SOLO ADITIVO:
--   ALTER TRIGGER con nombre completamente cualificado [dome_sentry].[trg_...].
--   El body preserva comportamiento original. Solo cambia QI a ON.
-- ============================================================================

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET NUMERIC_ROUNDABORT OFF;
SET NOCOUNT ON;
GO

PRINT '';
PRINT '═══════════════════════════════════════════════════════════════';
PRINT '  V565 — Fix 2 dome_sentry triggers residuales QI=OFF';
PRINT '═══════════════════════════════════════════════════════════════';
PRINT '';
GO

-- ============================================================
-- FASE 1 — Trigger 1: trg_audit_dome_sentry_object_registry
-- ============================================================
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

ALTER TRIGGER [dome_sentry].[trg_audit_dome_sentry_object_registry]
ON [dome_sentry].[object_registry]
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    IF @@ROWCOUNT = 0 RETURN;
    SET NOCOUNT ON;

    DECLARE @Operation NVARCHAR(10);

    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
        SET @Operation = N'UPDATE';
    ELSE IF EXISTS(SELECT 1 FROM inserted)
        SET @Operation = N'INSERT';
    ELSE
        SET @Operation = N'DELETE';

    INSERT INTO dome_audit.audit_log
        (table_name, operation, operation_timestamp, affected_row_count, audit_user)
    SELECT
        'dome_sentry.object_registry',
        @Operation,
        GETUTCDATE(),
        @@ROWCOUNT,
        SYSTEM_USER;
END;
GO

PRINT '   + 1/2 [dome_sentry].[trg_audit_dome_sentry_object_registry] ALTER aplicado.';
GO

-- ============================================================
-- FASE 2 — Trigger 2: trg_audit_dome_sentry_verification_log
-- ============================================================
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

ALTER TRIGGER [dome_sentry].[trg_audit_dome_sentry_verification_log]
ON [dome_sentry].[verification_log]
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    IF @@ROWCOUNT = 0 RETURN;
    SET NOCOUNT ON;

    DECLARE @Operation NVARCHAR(10);

    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
        SET @Operation = N'UPDATE';
    ELSE IF EXISTS(SELECT 1 FROM inserted)
        SET @Operation = N'INSERT';
    ELSE
        SET @Operation = N'DELETE';

    INSERT INTO dome_audit.audit_log
        (table_name, operation, operation_timestamp, affected_row_count, audit_user)
    SELECT
        'dome_sentry.verification_log',
        @Operation,
        GETUTCDATE(),
        @@ROWCOUNT,
        SYSTEM_USER;
END;
GO

PRINT '   + 2/2 [dome_sentry].[trg_audit_dome_sentry_verification_log] ALTER aplicado.';
GO

-- ============================================================
-- FASE 3 — Verificación final
-- ============================================================
DECLARE @final_count INT;
SELECT @final_count = COUNT(*)
FROM sys.triggers
WHERE is_disabled=0 AND parent_class=1
  AND OBJECTPROPERTY(object_id,'ExecIsQuotedIdentOn')=0;
PRINT '';
PRINT '   FASE 3 — Verificación final:';
PRINT '     Triggers QI=OFF restantes: ' + CAST(@final_count AS varchar) + ' (esperado: 0)';
IF @final_count = 0
    PRINT '     ✅ PASS — INV-TRIGGER-QI-CORRECT ahora 0 violations.';
ELSE
    PRINT '     ⚠ WARN — todavía hay ' + CAST(@final_count AS varchar) + ' triggers residuales.';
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

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='565')
BEGIN
    INSERT INTO dbo.migration_history
           (version, script_name, checksum, applied_by, applied_at, success,
            created_at, created_by, modified_at, modified_by)
    VALUES ('565', 'V565_fix_dome_sentry_triggers_qi.sql', '__V565_AUTO__',
            SUSER_SNAME(), SYSUTCDATETIME(), 1,
            SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
    PRINT '   + migration_history V565 registered.';
END
ELSE PRINT '   = migration_history V565 ya existe — skip.';
GO

PRINT '';
PRINT '═══════════════════════════════════════════════════════════════';
PRINT '  V565 COMPLETADA — Hito 1 Sprint 2 paso 5b/5';
PRINT '═══════════════════════════════════════════════════════════════';
GO
