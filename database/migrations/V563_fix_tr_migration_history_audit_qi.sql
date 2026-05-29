-- ============================================================================
-- V563 — Fix tr_migration_history_audit QUOTED_IDENTIFIER OFF (causa raíz)
-- ============================================================================
-- Hito 1 Sprint 2 paso 4/5 — Bug latente descubierto durante V562.
--
-- DIAGNÓSTICO:
--   El trigger dbo.tr_migration_history_audit tiene ExecIsQuotedIdentOn=0
--   (se creó con SET QUOTED_IDENTIFIER OFF).
--
--   El trigger ejecuta INSERT INTO dbo.audit_ledger.
--   dbo.audit_ledger tiene índices filtrados:
--     IX_audit_ledger_hash_chain   (current_hash, audit_id)
--     IX_audit_ledger_hash_null    (audit_id) WHERE current_hash IS NULL  (V558)
--     IX_audit_ledger_hash_empty   (audit_id) WHERE current_hash = ''     (V558)
--
--   SQL Server requiere QUOTED_IDENTIFIER ON para escribir en tablas con
--   índices filtrados. Como el trigger fue creado con QI=OFF, cualquier
--   INSERT en migration_history (que dispara el trigger) falla con error
--   1934 desde el INSERT del trigger al audit_ledger.
--
--   Resultado real verificado 2026-05-29: INSERT INTO migration_history
--   falla aunque la sesión tenga QI=ON, porque el trigger ejecuta con sus
--   propias opciones almacenadas (no las de la sesión).
--
-- BUG LATENTE PRE-EXISTENTE:
--   El bug ha estado dormido desde V412 (cuando se creó el trigger) hasta
--   2026-05-29 (cuando V558 añadió los filtered indexes). Ningún registro
--   nuevo de migration_history desde V558 ha podido insertarse a través de
--   este script — V558 lo hizo correctamente porque su batch INSERT estaba
--   en un GO separado con SET QI ON heredado, pero V562 lo descubre.
--
--   Migraciones futuras DEBEN tener el trigger arreglado. Sin este fix,
--   migration_history se desincroniza de la realidad aplicada.
--
-- DECISIÓN — regla 10×opciones aplicada:
--   Y1 ALTER TRIGGER con SET QI ON al inicio del CREATE — 10/10 ★
--   Y2 DROP + CREATE TRIGGER con QI ON                  — 9/10
--   Y3 DROP filtered indexes V558                       — 2/10 (regresión)
--   Y4 Disable trigger temporal                         — 3/10 (parche)
--   Y5 Skip migration_history para V562                 — 3/10 (parche)
--   Y6 sp_executesql con QI wrapper                     — 5/10
--   Y7 DDL trigger workaround                           — 4/10
--   Y8 TraceFlag forced QI session                      — 4/10
--   Y9 Logon trigger ANSI default                       — 4/10
--   Y10 Reimplementar trigger sin audit_ledger          — 3/10
--
--   ELEGIDA Y1 (causa raíz, Sólo Aditivo): ALTER TRIGGER con SET QI ON.
--
-- SOLO ADITIVO:
--   ALTER TRIGGER conserva el nombre, los permisos, el código y la
--   funcionalidad. Solo cambia las opciones de compilación a las correctas.
--   No DROP. Cero pérdida de funcionalidad. Idempotente.
--
-- LECCIONES APLICADAS:
--   - feedback_cero_parches: causa raíz (trigger QI=OFF), no workaround.
--   - feedback_10_opciones_perfeccion: 10 alternativas evaluadas.
--   - feedback_verificar_todo_nunca_inventar: bug verificado con
--     OBJECTPROPERTY(ExecIsQuotedIdentOn) antes de proponer fix.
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
PRINT '  V563 — Fix tr_migration_history_audit QUOTED_IDENTIFIER';
PRINT '═══════════════════════════════════════════════════════════════';
PRINT '';

-- ============================================================
-- FASE 0 — Diagnóstico pre-fix
-- ============================================================
DECLARE @qi_pre INT, @an_pre INT;
SELECT @qi_pre = OBJECTPROPERTY(OBJECT_ID('dbo.tr_migration_history_audit'),'ExecIsQuotedIdentOn'),
       @an_pre = OBJECTPROPERTY(OBJECT_ID('dbo.tr_migration_history_audit'),'ExecIsAnsiNullsOn');
PRINT '   Pre-fix: ExecIsQuotedIdentOn=' + CAST(@qi_pre AS varchar)
    + ' ExecIsAnsiNullsOn=' + CAST(@an_pre AS varchar);
PRINT '   (esperado pre-fix: QI=0 si bug presente)';
PRINT '';
GO

-- ============================================================
-- FASE 1 — ALTER TRIGGER con SET QUOTED_IDENTIFIER ON
-- ============================================================
-- IMPORTANTE: las opciones SET en el batch del CREATE/ALTER TRIGGER se
-- ALMACENAN como propiedades del objeto. Por eso este batch tiene SET QI ON
-- al inicio: ese es el valor que queda persistido para el trigger.

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

ALTER TRIGGER [dbo].[tr_migration_history_audit]
    ON [dbo].[migration_history]
    AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    IF @@ROWCOUNT = 0 RETURN;   -- V412 fix audit 0-row

    DECLARE @operation NVARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
        SET @operation = N'UPDATE';
    ELSE IF EXISTS(SELECT 1 FROM inserted)
        SET @operation = N'INSERT';
    ELSE
        SET @operation = N'DELETE';

    INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
    VALUES ('migration_history', 'dbo', @operation, CURRENT_USER);
END;
GO

PRINT '   + ALTER TRIGGER aplicado con SET QUOTED_IDENTIFIER ON.';
GO

-- ============================================================
-- FASE 2 — Verificación post-fix
-- ============================================================
DECLARE @qi_post INT, @an_post INT;
SELECT @qi_post = OBJECTPROPERTY(OBJECT_ID('dbo.tr_migration_history_audit'),'ExecIsQuotedIdentOn'),
       @an_post = OBJECTPROPERTY(OBJECT_ID('dbo.tr_migration_history_audit'),'ExecIsAnsiNullsOn');
PRINT '';
PRINT '   FASE 2 — Verificación post-fix:';
PRINT '     ExecIsQuotedIdentOn=' + CAST(@qi_post AS varchar) + ' (esperado: 1)';
PRINT '     ExecIsAnsiNullsOn='   + CAST(@an_post AS varchar) + ' (esperado: 1)';

IF @qi_post = 1 AND @an_post = 1
    PRINT '     ✅ PASS — Trigger ahora compatible con filtered indexes audit_ledger.';
ELSE
    PRINT '     ❌ FAIL — Trigger todavía con opciones incorrectas.';
GO

-- ============================================================
-- FASE 3 — INV-TRIGGER-QI-CORRECT preventivo
-- ============================================================
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code='INV-TRIGGER-QI-CORRECT')
BEGIN
    INSERT INTO dbo.business_invariants
        (id, code, name, description, category, ers_section, biblia_reference,
         enforcement_mechanism, verification_query, violation_severity, is_active, created_at)
    VALUES (
        NEWID(),
        'INV-TRIGGER-QI-CORRECT',
        'Ningún trigger activo con ExecIsQuotedIdentOn=0',
        N'Triggers activos sobre tablas con índices filtrados o computed columns requieren '
        + N'ExecIsQuotedIdentOn=1. Crear un trigger con QI=OFF y luego añadir filtered '
        + N'indexes a la tabla destino del trigger rompe migración futura silenciosamente. '
        + N'Verifica cobertura preventiva.',
        'arquitectura',
        'BD',
        N'V563 fix tr_migration_history_audit',
        N'Triggers activos deben tener ExecIsQuotedIdentOn=1.',
        N'SELECT COUNT_BIG(*) AS violations FROM sys.triggers t '
        + N'WHERE t.is_disabled=0 AND t.parent_class=1 '
        + N'  AND OBJECTPROPERTY(t.object_id,''ExecIsQuotedIdentOn'')=0',
        'HIGH',
        1,
        SYSUTCDATETIME()
    );
    PRINT '   + INV-TRIGGER-QI-CORRECT creado.';
END
ELSE
    PRINT '   = INV-TRIGGER-QI-CORRECT ya existe — skip.';
GO

-- ============================================================
-- FASE 4 — Test funcional: INSERT en migration_history para V562 y V563
-- ============================================================
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET ANSI_WARNINGS ON;
SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON;
GO

-- V562 (no se pudo registrar en su propio script por este bug)
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='562')
BEGIN
    INSERT INTO dbo.migration_history
           (version, script_name, checksum, applied_by, applied_at, success,
            created_at, created_by, modified_at, modified_by)
    VALUES ('562',
            'V562_missing_indexes_consolidated.sql',
            '__V562_AUTO__',
            SUSER_SNAME(), SYSUTCDATETIME(), 1,
            SYSUTCDATETIME(), SUSER_SNAME(),
            SYSUTCDATETIME(), SUSER_SNAME());
    PRINT '   + migration_history V562 backfilled (post-fix trigger).';
END
ELSE PRINT '   = migration_history V562 ya existe — skip.';

-- V563 (self-register)
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='563')
BEGIN
    INSERT INTO dbo.migration_history
           (version, script_name, checksum, applied_by, applied_at, success,
            created_at, created_by, modified_at, modified_by)
    VALUES ('563',
            'V563_fix_tr_migration_history_audit_qi.sql',
            '__V563_AUTO__',
            SUSER_SNAME(), SYSUTCDATETIME(), 1,
            SYSUTCDATETIME(), SUSER_SNAME(),
            SYSUTCDATETIME(), SUSER_SNAME());
    PRINT '   + migration_history V563 registered.';
END
ELSE PRINT '   = migration_history V563 ya existe — skip.';
GO

PRINT '';
PRINT '═══════════════════════════════════════════════════════════════';
PRINT '  V563 COMPLETADA — Hito 1 Sprint 2 paso 4/5';
PRINT '';
PRINT '  Cambios:';
PRINT '    - ALTER TRIGGER tr_migration_history_audit con QI=ON (causa raíz)';
PRINT '    - INV-TRIGGER-QI-CORRECT preventivo';
PRINT '    - Backfill migration_history V562 + V563';
PRINT '';
PRINT '  Siguiente: forense mitocondrial cierre Sprint 2 (H1.S2.5)';
PRINT '═══════════════════════════════════════════════════════════════';
GO
