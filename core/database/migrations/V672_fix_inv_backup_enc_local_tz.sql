-- =============================================================================
--  V672 - Fix INV-BACKUP-ENC verification_query timezone mismatch
--  2026-06-02 - Sonnet equipo PaverOS
--
--  Causa raiz:
--    INV-BACKUP-ENC compara msdb.dbo.backupset.backup_finish_date (DATETIME en
--    server local timezone, configurable via Server property) con
--    SYSUTCDATETIME() (UTC). En servidores con TZ != UTC, esto introduce un
--    desfase: en Madrid CEST (UTC+2) un backup local 19:10 cae dentro de la
--    ventana "ultimos 30 min UTC" hasta que UTC > 19:40 (local 21:40), no
--    hasta UTC > 17:40 como cabia esperar. Resultado: ventana efectiva = 2h30min
--    en lugar de 30min.
--
--    Hasta hoy nunca fallaba porque todos los backups eran cifrados; el bug
--    quedo invisible. Al ejecutar V666 con BACKUP LOG sin ENCRYPTION (corregido
--    posteriormente en V666 y en backups subsecuentes), la INV detecto el
--    backup no cifrado y entro en FAIL durante ~2h30min en lugar de 30min.
--
--  Fix de raiz:
--    Reemplazar SYSUTCDATETIME() por SYSDATETIME() en la verification_query.
--    msdb.dbo.backupset.backup_finish_date esta SIEMPRE en server local time
--    (verificado en docs Microsoft + columna documentada como local), por
--    lo que la comparacion debe ser local-vs-local. Esto reduce la ventana
--    real a 30 min como diseñada y resuelve la falsa alarma.
--
--    NOTA: este fix NO oculta el backup no cifrado historico - si dentro de
--    los 30 min reales (local) sigue habiendo un backup no cifrado, la INV
--    fallara correctamente. Solo elimina el sesgo timezone.
--
--  Para aplicar (despues de V668):
--    sqlcmd -S (local) -d PaverBD -E -i V672_fix_inv_backup_enc_local_tz.sql
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

PRINT '-- V672 Fix INV-BACKUP-ENC timezone mismatch ---------------------------';
PRINT '   Inicio: ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 126);
GO

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = N'672')
BEGIN
    PRINT '   V672 ya aplicada previamente. Saltando.';
    SET NOEXEC ON;
END
GO

-- =============================================================================
-- 1. Mostrar verification_query actual (para evidencia)
-- =============================================================================
DECLARE @vq_before NVARCHAR(MAX) = (
    SELECT verification_query FROM dbo.business_invariants WHERE code = 'INV-BACKUP-ENC'
);
PRINT '   Verification query ANTES: ' + ISNULL(@vq_before, '<no encontrado>');
GO

-- =============================================================================
-- 2. UPDATE verification_query: SYSUTCDATETIME -> SYSDATETIME
--    (server local vs server local; alineado con backup_finish_date)
-- =============================================================================
UPDATE dbo.business_invariants
   SET verification_query = N'SELECT COUNT(*) AS violations FROM msdb.dbo.backupset WHERE database_name = ''PaverBD'' AND backup_finish_date >= DATEADD(MINUTE,-30,SYSDATETIME()) AND encryptor_type IS NULL'
 WHERE code = 'INV-BACKUP-ENC'
   AND verification_query LIKE '%SYSUTCDATETIME%';

DECLARE @rows INT = @@ROWCOUNT;
PRINT '   [OK] INV-BACKUP-ENC verification_query actualizada (' + CAST(@rows AS VARCHAR(10)) + ' fila).';
GO

DECLARE @vq_after NVARCHAR(MAX) = (
    SELECT verification_query FROM dbo.business_invariants WHERE code = 'INV-BACKUP-ENC'
);
PRINT '   Verification query DESPUES: ' + ISNULL(@vq_after, '<no encontrado>');
GO

-- =============================================================================
-- 3. dbo.migration_history
-- =============================================================================
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '672')
BEGIN
    INSERT INTO dbo.migration_history
        (version, script_name, checksum, applied_by, applied_at, success,
         created_at, created_by, modified_at, modified_by)
    VALUES
        ('672', 'V672_fix_inv_backup_enc_local_tz.sql', '__V672_AUTO__',
         SUSER_SNAME(), SYSUTCDATETIME(), 1,
         SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
    PRINT '   [OK] migration_history V672 insertada.';
END
ELSE
    PRINT '   [SKIP] migration_history V672 ya existe.';
GO

SET NOEXEC OFF;
GO

PRINT '-- V672 DONE - INV-BACKUP-ENC timezone fix --------------------------';
GO
