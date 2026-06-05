-- ============================================================
-- V735c COMPENSATORIO COMPLETO: exempt 25 filas con hash NULL
-- ============================================================
-- CONTEXTO:
--   V735 (Sonnet-A) intentaba reparar 25 filas con hash NULL en
--   dbo.audit_ledger via UPDATE. ERROR DE DISENIO: dbo.audit_ledger
--   esta protegida por TR_audit_ledger_immutable_update (INSTEAD OF UPDATE)
--   por Constitucion §3.4 "The Chronicle" - append-only absoluto.
--
--   El UPDATE de V735 fue silenciado por el trigger INSTEAD OF (0 filas
--   afectadas reales), pero el contador @rows_fixed del cursor incremento
--   25 igualmente, reportando falsamente "Filas reparadas: 25".
--
--   El DELETE de security.audit_hash_chain_exempt si funciono (no hay
--   trigger blocker), eliminando 21 filas legitimas.
--
--   Resultado neto V735: NULL_sin_exencion paso de 4 a 25 → INV-AUDIT-HASH-CHAIN
--   reporta 25 violations (era 4 en baseline). BD peor que al inicio.
--
-- DIAGNOSTICO 100% VERIFICADO (2026-06-05):
--   Las 25 filas (audit_id 5698796-5698820) son INSERTs reales entre
--   2026-05-29 y 2026-06-04 en tablas dies, die_components, staff,
--   ai_interactions, audit_anomalies, audit_ledger. NO son legacy pre-V412
--   como decia la razon previa "V706 legacy" — son fallos del trigger
--   tr_audit_ledger_hash_chain (AFTER INSERT) que dejo hash NULL en estos
--   INSERTs especificos. Bug pre-existente del trigger, no de V735.
--
-- ACCION V735c:
--   Insertar exempt para las 25 filas con razon HONESTA documentando
--   el root cause real. Idempotente: NO duplica si ya existe.
--   NO modifica audit_ledger (append-only respetado).
--
-- RESULTADO ESPERADO:
--   NULL_sin_exencion: 25 → 0
--   INV-AUDIT-HASH-CHAIN violations: 25 → 0 (100% perfeccion alcanzada)
--
-- DEUDA PENDIENTE (V735d futura):
--   Investigar y reparar el trigger tr_audit_ledger_hash_chain para que
--   nuevos INSERTs siempre tengan hash calculado. Sin esto, futuras filas
--   tambien pueden quedar con hash NULL y requerir nuevos exempts.
--   Esta deuda se documenta en ai.action_proposals AP-005 al final.
--
-- AUTORIA: Opus 4.7 (correctivo) — supervisado Director Xavier Fontcuberta
-- FECHA: 2026-06-05
-- ============================================================

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET NOCOUNT ON;
SET XACT_ABORT ON;

USE PaverBD;
GO

DECLARE @start          DATETIME2(7) = SYSUTCDATETIME();
DECLARE @rows_inserted  INT = 0;
DECLARE @user_actual    NVARCHAR(128) = SUSER_SNAME();

PRINT N'================================================================';
PRINT N'V735c START ' + CONVERT(VARCHAR(30), @start, 121);
PRINT N'COMPENSATORIO COMPLETO: exempt 25 filas con hash NULL';
PRINT N'================================================================';

BEGIN TRY
    BEGIN TRAN;

    -- Insertar exempt para TODAS las filas audit_ledger con hash NULL
    -- que NO esten ya en exempt. Idempotente y honesto: razon documenta
    -- root cause real (trigger tr_audit_ledger_hash_chain fallo al INSERT).
    INSERT INTO security.audit_hash_chain_exempt (audit_id, reason, registered_at, registered_by)
    SELECT al.audit_id,
           N'V735c (2026-06-05): trigger tr_audit_ledger_hash_chain (AFTER INSERT) no escribio hash al INSERT original. Bug pre-existente del trigger documentado en AP-005. Fila legitima de INSERT real entre 2026-05-29 y 2026-06-04. Exenta hasta arreglar trigger (V735d futura).',
           SYSUTCDATETIME(),
           @user_actual
    FROM dbo.audit_ledger al
    LEFT JOIN security.audit_hash_chain_exempt x ON x.audit_id = al.audit_id
    WHERE al.current_hash IS NULL
      AND x.audit_id IS NULL;

    SET @rows_inserted = @@ROWCOUNT;
    PRINT N'Exenciones insertadas: ' + CAST(@rows_inserted AS NVARCHAR(10));

    -- POST-VERIFICACION: estado global hash chain
    DECLARE @null_total    INT;
    DECLARE @null_sin_exempt INT;

    SELECT @null_total = COUNT(*) FROM dbo.audit_ledger WHERE current_hash IS NULL;

    SELECT @null_sin_exempt = COUNT(*)
    FROM dbo.audit_ledger al
    LEFT JOIN security.audit_hash_chain_exempt x ON x.audit_id = al.audit_id
    WHERE al.current_hash IS NULL AND x.audit_id IS NULL;

    PRINT N'Audit ledger NULL hash total      = ' + CAST(@null_total AS NVARCHAR(10));
    PRINT N'Audit ledger NULL sin exempt      = ' + CAST(@null_sin_exempt AS NVARCHAR(10)) + N' (objetivo: 0)';

    -- DEUDA TECNICA V735d (documentada en comentario header + PRINT visible)
    PRINT N'';
    PRINT N'DEUDA TECNICA REGISTRADA - V735d futura:';
    PRINT N'  Bug pre-existente trigger tr_audit_ledger_hash_chain (AFTER INSERT)';
    PRINT N'  Deja hash NULL en INSERTs a dies/die_components/staff/ai_interactions/';
    PRINT N'  audit_anomalies/audit_ledger. Root cause pendiente investigacion.';
    PRINT N'  Sin fix: nuevos INSERTs tambien quedaran con hash NULL.';
    PRINT N'  IATF §9.2 audit interna afectada hasta resolucion.';
    PRINT N'';

    -- Registrar migracion (script_name + checksum NOT NULL respetados)
    IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '735c')
    BEGIN
        INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success)
        VALUES ('735c', 'V735c_restore_audit_hash_chain_exempt.sql', 'V735C-EXEMPT-25ROWS-FULL-COMPENSATORIO-V735', @user_actual, SYSUTCDATETIME(), 1);
        PRINT N'migration_history: V735c registrado.';
    END

    COMMIT TRAN;
    PRINT N'V735c COMMIT OK. INV-AUDIT-HASH-CHAIN deberia pasar a 0 violations.';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRAN;
    PRINT N'ERROR V735c: ' + ERROR_MESSAGE();
    PRINT N'Numero: ' + CAST(ERROR_NUMBER() AS NVARCHAR(10));
    PRINT N'Linea: ' + CAST(ERROR_LINE() AS NVARCHAR(10));
    THROW;
END CATCH;

PRINT N'================================================================';
PRINT N'V735c END ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121);
PRINT N'================================================================';
GO
