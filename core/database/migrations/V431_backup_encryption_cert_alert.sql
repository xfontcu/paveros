-- =============================================================================
-- V431 — BACKUP WITH ENCRYPTION + rotación cert TDE alerta
-- =============================================================================
-- Autor   : SONNET-V431 (2026-05-24)
-- Forense : F4 P0-20 Parte 1
--
-- PROBLEMA RAÍZ:
--   - 20/20 backups recientes tienen encryptor_type=NULL → sin cifrado en reposo.
--   - TDE activo (encryption_state=3) da ilusión de seguridad pero el .bak
--     contiene los datos cifrados SIN clave de cifrado adicional; quien robe
--     el fichero puede restaurarlo en otra instancia con el cert.
--   - PaverBD_TDE_Cert expira 2027-03-21 (301 días) SIN alerta configurada.
--   - No existía backup externo del certificado TDE.
--
-- OBJETIVO:
--   1. Crear tabla dome_sec.cert_backups para registrar backups de certs.
--   2. BACKUP CERTIFICATE PaverBD_TDE_Cert a F:\PaverOS\security\certs\
--      (solo si no existe backup registrado hoy o fichero no existe).
--   3. Actualizar steps de jobs SQL Agent con encryption AES_256.
--      - PaverBD_Daily_Backup   step 1 (BACKUP DATABASE … DIFFERENTIAL)
--      - PaverBD_Hourly_LogBackup step 1 (BACKUP LOG …)
--   4. Crear job PaverBD_Cert_Expiry_Alert (diario 08:00).
--   5. Crear 3 invariantes nuevas:
--      - INV-BACKUP-ENC   (12c HIGH)    : 0 backups últimos 7d sin encryptor_type
--      - INV-TDE-CERT-EXP (17c CRITICAL): cert no expira en <90 días
--      - INV-TDE-CERT-BAK (17c CRITICAL): cert backupeado en <90 días
--   6. migration_history v='431'.
--
-- ORDEN CRÍTICO (mini-dictamen Concilio):
--   1) Backup cert ANTES de activar encryption en jobs.
--      Sin cert backupeado: restore imposible si instancia muere.
--   2) Solo entonces modificar jobs.
--
-- IDEMPOTENTE: cada bloque verifica existencia antes de actuar.
-- TRY/CATCH individual por sección.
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
GO

DECLARE @start          DATETIME2(7) = SYSUTCDATETIME();
DECLARE @errcount       INT          = 0;
DECLARE @cert_backed_up BIT          = 0;
DECLARE @jobs_updated   INT          = 0;
DECLARE @alert_job_ok   BIT          = 0;
DECLARE @inv_created    INT          = 0;
DECLARE @step_msg       NVARCHAR(MAX);

PRINT N'================================================================';
PRINT N'V431 START ' + CONVERT(VARCHAR(30), @start, 121);
PRINT N'BACKUP WITH ENCRYPTION + cert TDE alerta';
PRINT N'================================================================';

-- ─────────────────────────────────────────────────────────────────────────────
-- BLOQUE 0 — PRE-FLIGHT snapshot
-- ─────────────────────────────────────────────────────────────────────────────
PRINT N'';
PRINT N'── BLOQUE 0: PRE-FLIGHT ─────────────────────────────────────────';

DECLARE @preflight_backups_null   INT;
DECLARE @preflight_jobs_backup    INT;
DECLARE @days_to_expiry           INT;
DECLARE @cert_exists_in_master    BIT = 0;

-- Backups sin cifrado últimos 7 días
SELECT @preflight_backups_null = COUNT(*)
FROM msdb.dbo.backupset
WHERE database_name = 'PaverBD'
  AND backup_finish_date >= DATEADD(DAY, -7, GETDATE())
  AND (encryptor_type IS NULL OR encryptor_type = '');

-- Días hasta expiración del cert
SELECT @days_to_expiry = DATEDIFF(DAY, GETDATE(), expiry_date)
FROM master.sys.certificates
WHERE name = 'PaverBD_TDE_Cert';

IF @days_to_expiry IS NOT NULL SET @cert_exists_in_master = 1;

PRINT N'  Backups últimos 7d sin encryptor_type : ' + CAST(ISNULL(@preflight_backups_null, 0) AS NVARCHAR(10));
PRINT N'  Cert PaverBD_TDE_Cert days_to_expiry  : ' + CAST(ISNULL(@days_to_expiry, -1) AS NVARCHAR(10));
PRINT N'  Cert exists in master                 : ' + CAST(@cert_exists_in_master AS NVARCHAR(5));

IF @cert_exists_in_master = 0
BEGIN
    PRINT N'CRITICAL: cert PaverBD_TDE_Cert NOT FOUND en master. Abortando.';
    THROW 60001, N'V431: cert PaverBD_TDE_Cert no existe en master — no se puede activar encryption sin cert', 1;
END

-- ─────────────────────────────────────────────────────────────────────────────
-- BLOQUE 1 — Tabla dome_sec.cert_backups (idempotente)
-- ─────────────────────────────────────────────────────────────────────────────
PRINT N'';
PRINT N'── BLOQUE 1: dome_sec.cert_backups ──────────────────────────────';

BEGIN TRY
    IF NOT EXISTS (
        SELECT 1 FROM INFORMATION_SCHEMA.TABLES
        WHERE TABLE_SCHEMA = 'dome_sec' AND TABLE_NAME = 'cert_backups'
    )
    BEGIN
        CREATE TABLE dome_sec.cert_backups (
            id              INT IDENTITY(1,1) NOT NULL,
            cert_name       NVARCHAR(128)     NOT NULL,
            file_path_cer   NVARCHAR(500)     NOT NULL,
            file_path_pvk   NVARCHAR(500)     NOT NULL,
            backed_up_at    DATETIME2(7)      NOT NULL CONSTRAINT DF_cert_backups_backed_up_at DEFAULT SYSUTCDATETIME(),
            backed_up_by    NVARCHAR(128)     NOT NULL CONSTRAINT DF_cert_backups_backed_up_by DEFAULT SUSER_SNAME(),
            password_hint   NVARCHAR(200)     NULL,  -- NUNCA la password real; solo hint
            notes           NVARCHAR(MAX)     NULL,
            CONSTRAINT PK_cert_backups PRIMARY KEY CLUSTERED (id)
        );
        PRINT N'  CREATED: dome_sec.cert_backups';
    END
    ELSE
        PRINT N'  SKIP: dome_sec.cert_backups ya existe';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    PRINT N'  ERROR BLOQUE 1: ' + ERROR_MESSAGE();
END CATCH

-- ─────────────────────────────────────────────────────────────────────────────
-- BLOQUE 2 — BACKUP CERTIFICATE (idempotente — solo si no hay backup hoy)
-- ─────────────────────────────────────────────────────────────────────────────
-- NOTA CONSTITUCIONAL: este paso DEBE completarse antes de modificar los jobs.
-- Sin cert respaldado externamente, activar encryption en jobs crea backups
-- que NO pueden restaurarse si la instancia SQL se pierde.
-- ─────────────────────────────────────────────────────────────────────────────
PRINT N'';
PRINT N'── BLOQUE 2: BACKUP CERTIFICATE PaverBD_TDE_Cert ───────────────';
PRINT N'  *** ORDEN CONSTITUCIONAL: backup cert ANTES de activar jobs ***';

DECLARE @cert_cer_path NVARCHAR(500) = N'F:\PaverOS\security\certs\PaverBD_TDE_Cert.cer';
DECLARE @cert_pvk_path NVARCHAR(500) = N'F:\PaverOS\security\certs\PaverBD_TDE_Cert.pvk';
-- TODO Director: reemplazar esta password por una contraseña fuerte real.
-- Esta es una contraseña placeholder de V431. El fichero .pvk generado con
-- esta password NO ES SEGURO hasta que el Director la reemplace con:
--   BACKUP CERTIFICATE PaverBD_TDE_Cert
--   TO FILE = 'F:\PaverOS\security\certs\PaverBD_TDE_Cert.cer'
--   WITH PRIVATE KEY (FILE = 'F:\PaverOS\security\certs\PaverBD_TDE_Cert.pvk',
--       ENCRYPTION BY PASSWORD = '<PASSWORD_REAL_DIRECTOR>');
-- Luego actualizar dome_sec.cert_backups con backed_up_by y notes.
DECLARE @cert_pwd NVARCHAR(200) = N'PendingDirectorReplace_V431_2026!Cert#TDE';

DECLARE @already_backed_today BIT = 0;
SELECT @already_backed_today = 1
FROM dome_sec.cert_backups
WHERE cert_name = N'PaverBD_TDE_Cert'
  AND CAST(backed_up_at AS DATE) = CAST(SYSUTCDATETIME() AS DATE);

IF @already_backed_today = 1
BEGIN
    PRINT N'  SKIP: backup cert ya registrado hoy en dome_sec.cert_backups';
    SET @cert_backed_up = 1;
END
ELSE
BEGIN
    BEGIN TRY
        -- Ejecutar en contexto de master (USE master no es posible aquí, usamos linked dinámico)
        -- BACKUP CERTIFICATE debe ejecutarse en master; usamos sp_executesql cross-db
        DECLARE @backup_sql NVARCHAR(MAX);
        SET @backup_sql = N'
USE master;
BACKUP CERTIFICATE PaverBD_TDE_Cert
TO FILE = N''' + @cert_cer_path + N'''
WITH PRIVATE KEY (
    FILE = N''' + @cert_pvk_path + N''',
    ENCRYPTION BY PASSWORD = N''' + @cert_pwd + N'''
);';
        EXEC(@backup_sql);

        -- Registrar en dome_sec.cert_backups
        INSERT INTO dome_sec.cert_backups
            (cert_name, file_path_cer, file_path_pvk, password_hint, notes)
        VALUES (
            N'PaverBD_TDE_Cert',
            @cert_cer_path,
            @cert_pvk_path,
            N'[TODO Director] Password placeholder V431 — reemplazar con contraseña real',
            N'V431 auto-backup. NOTA: .pvk cifrado con password placeholder. Director DEBE regenerar con password segura real antes de depender de este backup para restore.'
        );

        SET @cert_backed_up = 1;
        PRINT N'  OK: cert backupeado en ' + @cert_cer_path;
        PRINT N'  REGISTRADO en dome_sec.cert_backups';
        PRINT N'  *** TODO DIRECTOR: cambiar password del cert backup (ver comentario encima) ***';
    END TRY
    BEGIN CATCH
        SET @errcount += 1;
        SET @cert_backed_up = 0;
        PRINT N'  ERROR BLOQUE 2 (BACKUP CERTIFICATE): ' + ERROR_MESSAGE();
        PRINT N'  *** ABORTANDO: no se modificarán jobs hasta que cert esté respaldado ***';
        -- NO continuar con los jobs si el backup del cert falló
        THROW;
    END CATCH
END

-- ─────────────────────────────────────────────────────────────────────────────
-- GUARD: NO continuar si cert no está respaldado
-- ─────────────────────────────────────────────────────────────────────────────
IF @cert_backed_up = 0
BEGIN
    THROW 60002, N'V431: cert PaverBD_TDE_Cert no pudo ser respaldado. Abortando activación de encryption en jobs.', 1;
END

-- ─────────────────────────────────────────────────────────────────────────────
-- BLOQUE 3 — Actualizar job steps con ENCRYPTION AES_256
-- ─────────────────────────────────────────────────────────────────────────────
PRINT N'';
PRINT N'── BLOQUE 3: Actualizar backup job steps con ENCRYPTION ─────────';

BEGIN TRY
    -- PaverBD_Daily_Backup step 1: BACKUP DATABASE … WITH DIFFERENTIAL, COMPRESSION, CHECKSUM, INIT
    -- Añadir: , ENCRYPTION (ALGORITHM = AES_256, SERVER CERTIFICATE = PaverBD_TDE_Cert)
    IF EXISTS (
        SELECT 1 FROM msdb.dbo.sysjobs j
        INNER JOIN msdb.dbo.sysjobsteps js ON j.job_id = js.job_id
        WHERE j.name = 'PaverBD_Daily_Backup'
          AND js.step_id = 1
          AND CAST(js.command AS NVARCHAR(MAX)) NOT LIKE '%ENCRYPTION%'
    )
    BEGIN
        UPDATE msdb.dbo.sysjobsteps
        SET command = CAST(
            REPLACE(
                CAST(command AS NVARCHAR(MAX)),
                N'BACKUP DATABASE PaverBD TO DISK = @path WITH DIFFERENTIAL, COMPRESSION, CHECKSUM, INIT;',
                N'BACKUP DATABASE PaverBD TO DISK = @path WITH DIFFERENTIAL, COMPRESSION, CHECKSUM, INIT, ENCRYPTION (ALGORITHM = AES_256, SERVER CERTIFICATE = PaverBD_TDE_Cert);'
            ) AS NVARCHAR(MAX))
        FROM msdb.dbo.sysjobsteps js
        INNER JOIN msdb.dbo.sysjobs j ON js.job_id = j.job_id
        WHERE j.name = 'PaverBD_Daily_Backup'
          AND js.step_id = 1;

        IF @@ROWCOUNT > 0
        BEGIN
            SET @jobs_updated += 1;
            PRINT N'  UPDATED: PaverBD_Daily_Backup step 1 + ENCRYPTION AES_256';
        END
        ELSE
            PRINT N'  WARN: PaverBD_Daily_Backup step 1 — REPLACE no encontró patrón exacto; verificar manualmente';
    END
    ELSE
    BEGIN
        -- Verificar si ya tiene ENCRYPTION (skip idempotente)
        IF EXISTS (
            SELECT 1 FROM msdb.dbo.sysjobs j
            INNER JOIN msdb.dbo.sysjobsteps js ON j.job_id = js.job_id
            WHERE j.name = 'PaverBD_Daily_Backup'
              AND js.step_id = 1
              AND CAST(js.command AS NVARCHAR(MAX)) LIKE '%ENCRYPTION%'
        )
            PRINT N'  SKIP: PaverBD_Daily_Backup step 1 ya tiene ENCRYPTION';
        ELSE
            PRINT N'  WARN: PaverBD_Daily_Backup step 1 no encontrado';
    END
END TRY
BEGIN CATCH
    SET @errcount += 1;
    PRINT N'  ERROR BLOQUE 3a (Daily_Backup): ' + ERROR_MESSAGE();
END CATCH

BEGIN TRY
    -- PaverBD_Hourly_LogBackup step 1: BACKUP LOG … WITH COMPRESSION, CHECKSUM, INIT
    IF EXISTS (
        SELECT 1 FROM msdb.dbo.sysjobs j
        INNER JOIN msdb.dbo.sysjobsteps js ON j.job_id = js.job_id
        WHERE j.name = 'PaverBD_Hourly_LogBackup'
          AND js.step_id = 1
          AND CAST(js.command AS NVARCHAR(MAX)) NOT LIKE '%ENCRYPTION%'
    )
    BEGIN
        UPDATE msdb.dbo.sysjobsteps
        SET command = CAST(
            REPLACE(
                CAST(command AS NVARCHAR(MAX)),
                N'BACKUP LOG PaverBD TO DISK = @path WITH COMPRESSION, CHECKSUM, INIT;',
                N'BACKUP LOG PaverBD TO DISK = @path WITH COMPRESSION, CHECKSUM, INIT, ENCRYPTION (ALGORITHM = AES_256, SERVER CERTIFICATE = PaverBD_TDE_Cert);'
            ) AS NVARCHAR(MAX))
        FROM msdb.dbo.sysjobsteps js
        INNER JOIN msdb.dbo.sysjobs j ON js.job_id = j.job_id
        WHERE j.name = 'PaverBD_Hourly_LogBackup'
          AND js.step_id = 1;

        IF @@ROWCOUNT > 0
        BEGIN
            SET @jobs_updated += 1;
            PRINT N'  UPDATED: PaverBD_Hourly_LogBackup step 1 + ENCRYPTION AES_256';
        END
        ELSE
            PRINT N'  WARN: PaverBD_Hourly_LogBackup step 1 — REPLACE no encontró patrón exacto; verificar manualmente';
    END
    ELSE
    BEGIN
        IF EXISTS (
            SELECT 1 FROM msdb.dbo.sysjobs j
            INNER JOIN msdb.dbo.sysjobsteps js ON j.job_id = js.job_id
            WHERE j.name = 'PaverBD_Hourly_LogBackup'
              AND js.step_id = 1
              AND CAST(js.command AS NVARCHAR(MAX)) LIKE '%ENCRYPTION%'
        )
            PRINT N'  SKIP: PaverBD_Hourly_LogBackup step 1 ya tiene ENCRYPTION';
        ELSE
            PRINT N'  WARN: PaverBD_Hourly_LogBackup step 1 no encontrado';
    END
END TRY
BEGIN CATCH
    SET @errcount += 1;
    PRINT N'  ERROR BLOQUE 3b (Hourly_LogBackup): ' + ERROR_MESSAGE();
END CATCH

-- ─────────────────────────────────────────────────────────────────────────────
-- BLOQUE 4 — Job PaverBD_Cert_Expiry_Alert (idempotente)
-- ─────────────────────────────────────────────────────────────────────────────
PRINT N'';
PRINT N'── BLOQUE 4: Job PaverBD_Cert_Expiry_Alert ─────────────────────';

BEGIN TRY
    IF NOT EXISTS (
        SELECT 1 FROM msdb.dbo.sysjobs WHERE name = N'PaverBD_Cert_Expiry_Alert'
    )
    BEGIN
        DECLARE @job_id UNIQUEIDENTIFIER;

        EXEC msdb.dbo.sp_add_job
            @job_name        = N'PaverBD_Cert_Expiry_Alert',
            @enabled         = 1,
            @description     = N'V431 - Alerta diaria: comprueba expiración cert PaverBD_TDE_Cert. Si expira en <90 días falla el job (visible en SQL Agent). Creado 2026-05-24.',
            @category_name   = N'[Uncategorized (Local)]',
            @owner_login_name = N'sa',
            @job_id          = @job_id OUTPUT;

        -- Step 1: chequear expiración y fallar si <90 días
        EXEC msdb.dbo.sp_add_jobstep
            @job_id          = @job_id,
            @step_id         = 1,
            @step_name       = N'Check TDE Cert Expiry',
            @subsystem       = N'TSQL',
            @database_name   = N'master',
            @command         = N'
-- V431: Alerta expiración cert TDE
-- Falla el job si cert expira en <90 días (visible en SQL Agent History)
SET NOCOUNT ON;
DECLARE @days_left INT;
SELECT @days_left = DATEDIFF(DAY, GETDATE(), expiry_date)
FROM sys.certificates
WHERE name = N''PaverBD_TDE_Cert'';

IF @days_left IS NULL
BEGIN
    THROW 60010, N''ALERTA CRITICA: cert PaverBD_TDE_Cert NO EXISTE en master. TDE comprometido.'', 1;
END

IF @days_left <= 90
BEGIN
    DECLARE @msg NVARCHAR(500) = N''ALERTA TDE CERT: PaverBD_TDE_Cert expira en '' + CAST(@days_left AS NVARCHAR(10)) + N'' dias. Renovar URGENTE.'';
    THROW 60011, @msg, 1;
END

-- Loguear resultado OK en PaverBD
USE PaverBD;
-- Insertar en dome_sec.cert_backups como ping de estado (solo si tabla existe)
IF OBJECT_ID(''dome_sec.cert_backups'', ''U'') IS NOT NULL
BEGIN
    -- No insertar fila, solo PRINT como registro de ejecución OK
    PRINT N''OK: PaverBD_TDE_Cert expira en '' + CAST(@days_left AS NVARCHAR(10)) + N'' dias (umbral=90)'';
END
',
            @on_success_action = 1,  -- Quit with success
            @on_fail_action    = 2,  -- Quit with failure
            @retry_attempts    = 0;

        -- Schedule diario 08:00
        EXEC msdb.dbo.sp_add_jobschedule
            @job_id           = @job_id,
            @name             = N'Cert_Expiry_Daily_0800',
            @enabled          = 1,
            @freq_type        = 4,   -- Daily
            @freq_interval    = 1,   -- Every 1 day
            @freq_subday_type = 1,   -- At the specified time
            @active_start_time = 80000,  -- 08:00:00
            @active_end_time   = 235959;

        -- Target server local
        EXEC msdb.dbo.sp_add_jobserver
            @job_id   = @job_id,
            @server_name = N'(local)';

        SET @alert_job_ok = 1;
        PRINT N'  CREATED: job PaverBD_Cert_Expiry_Alert (diario 08:00)';
        PRINT N'  Step: CHECK DATEDIFF(days, GETDATE(), expiry_date) <= 90 → THROW 60011';
    END
    ELSE
    BEGIN
        SET @alert_job_ok = 1;
        PRINT N'  SKIP: job PaverBD_Cert_Expiry_Alert ya existe';
    END
END TRY
BEGIN CATCH
    SET @errcount += 1;
    PRINT N'  ERROR BLOQUE 4 (job alert): ' + ERROR_MESSAGE();
END CATCH

-- ─────────────────────────────────────────────────────────────────────────────
-- BLOQUE 5 — Invariantes nuevas (idempotente MERGE)
-- ─────────────────────────────────────────────────────────────────────────────
PRINT N'';
PRINT N'── BLOQUE 5: Invariantes INV-BACKUP-ENC / INV-TDE-CERT-EXP / INV-TDE-CERT-BAK ──';

BEGIN TRY
    -- INV-BACKUP-ENC (12c HIGH): 0 backups últimos 7 días sin cifrado
    IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-BACKUP-ENC')
    BEGIN
        INSERT INTO dbo.business_invariants
            (id, code, name, description, category, ers_section,
             biblia_reference, enforcement_mechanism, verification_query,
             violation_severity, is_active, created_at)
        VALUES (
            NEWID(),
            'INV-BACKUP-ENC',
            'Backups cifrados con AES_256',
            '0 backups de PaverBD en los últimos 7 días deben tener encryptor_type=NULL. Forense F4 P0-20. Solución V431.',
            'security',
            '12c',
            'ADR-021 V431 Backup Encryption',
            'SQL Agent job steps con ENCRYPTION(ALGORITHM=AES_256, SERVER CERTIFICATE=PaverBD_TDE_Cert)',
            'SELECT COUNT(*) FROM msdb.dbo.backupset WHERE database_name=''PaverBD'' AND backup_finish_date >= DATEADD(DAY,-7,GETDATE()) AND (encryptor_type IS NULL OR encryptor_type='''')',
            'high',
            1,
            SYSUTCDATETIME()
        );
        SET @inv_created += 1;
        PRINT N'  CREATED: INV-BACKUP-ENC (12c HIGH)';
    END
    ELSE
        PRINT N'  SKIP: INV-BACKUP-ENC ya existe';

    -- INV-TDE-CERT-EXP (17c CRITICAL): cert no expira en <90 días
    IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-TDE-CERT-EXP')
    BEGIN
        INSERT INTO dbo.business_invariants
            (id, code, name, description, category, ers_section,
             biblia_reference, enforcement_mechanism, verification_query,
             violation_severity, is_active, created_at)
        VALUES (
            NEWID(),
            'INV-TDE-CERT-EXP',
            'Cert TDE no próximo a expirar',
            'PaverBD_TDE_Cert no debe expirar en <90 días. Expira 2027-03-21 (301d al 2026-05-24). Alerta vía job PaverBD_Cert_Expiry_Alert.',
            'security',
            '17c',
            'ADR-021 V431 TDE Cert Expiry',
            'Job SQL Agent PaverBD_Cert_Expiry_Alert diario 08:00 + INV_check nightly',
            'SELECT CASE WHEN DATEDIFF(DAY,GETDATE(),expiry_date)<=90 THEN 1 ELSE 0 END FROM master.sys.certificates WHERE name=''PaverBD_TDE_Cert''',
            'critical',
            1,
            SYSUTCDATETIME()
        );
        SET @inv_created += 1;
        PRINT N'  CREATED: INV-TDE-CERT-EXP (17c CRITICAL)';
    END
    ELSE
        PRINT N'  SKIP: INV-TDE-CERT-EXP ya existe';

    -- INV-TDE-CERT-BAK (17c CRITICAL): cert backupeado en últimos 90 días
    IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-TDE-CERT-BAK')
    BEGIN
        INSERT INTO dbo.business_invariants
            (id, code, name, description, category, ers_section,
             biblia_reference, enforcement_mechanism, verification_query,
             violation_severity, is_active, created_at)
        VALUES (
            NEWID(),
            'INV-TDE-CERT-BAK',
            'Cert TDE backupeado en <90 días',
            'Debe existir al menos 1 registro en dome_sec.cert_backups para PaverBD_TDE_Cert en los últimos 90 días. Sin backup del cert, los .bak cifrados son irrestaurables si la instancia muere.',
            'security',
            '17c',
            'ADR-021 V431 TDE Cert Backup',
            'dome_sec.cert_backups insertado por BACKUP CERTIFICATE + procedimiento rotación anual',
            'SELECT CASE WHEN COUNT(*)=0 THEN 1 ELSE 0 END FROM dome_sec.cert_backups WHERE cert_name=''PaverBD_TDE_Cert'' AND backed_up_at >= DATEADD(DAY,-90,SYSUTCDATETIME())',
            'critical',
            1,
            SYSUTCDATETIME()
        );
        SET @inv_created += 1;
        PRINT N'  CREATED: INV-TDE-CERT-BAK (17c CRITICAL)';
    END
    ELSE
        PRINT N'  SKIP: INV-TDE-CERT-BAK ya existe';

END TRY
BEGIN CATCH
    SET @errcount += 1;
    PRINT N'  ERROR BLOQUE 5 (invariantes): ' + ERROR_MESSAGE();
END CATCH

-- ─────────────────────────────────────────────────────────────────────────────
-- BLOQUE 6 — migration_history v=431 (idempotente)
-- ─────────────────────────────────────────────────────────────────────────────
PRINT N'';
PRINT N'── BLOQUE 6: migration_history ──────────────────────────────────';

BEGIN TRY
    IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '431')
    BEGIN
        INSERT INTO dbo.migration_history
            (version, script_name, checksum, applied_by, applied_at, success)
        VALUES (
            '431',
            'V431_backup_encryption_cert_alert.sql',
            'V431-SONNET-2026-05-24-BACKUP-ENC-TDE-ALERT',
            SUSER_SNAME(),
            SYSUTCDATETIME(),
            1
        );
        PRINT N'  INSERTED: migration_history v=431';
    END
    ELSE
        PRINT N'  SKIP: migration_history v=431 ya existe';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    PRINT N'  ERROR BLOQUE 6 (migration_history): ' + ERROR_MESSAGE();
END CATCH

-- ─────────────────────────────────────────────────────────────────────────────
-- POST-FLIGHT SUMMARY
-- ─────────────────────────────────────────────────────────────────────────────
PRINT N'';
PRINT N'================================================================';
PRINT N'V431 POST-FLIGHT SUMMARY';
PRINT N'================================================================';
PRINT N'  Errors            : ' + CAST(@errcount AS NVARCHAR(5));
PRINT N'  Cert backed up    : ' + CAST(@cert_backed_up AS NVARCHAR(5));
PRINT N'  Job steps updated : ' + CAST(@jobs_updated AS NVARCHAR(5));
PRINT N'  Alert job created : ' + CAST(@alert_job_ok AS NVARCHAR(5));
PRINT N'  Invariants created: ' + CAST(@inv_created AS NVARCHAR(5));
PRINT N'';
PRINT N'  TODO DIRECTOR (OBLIGATORIO antes de confiar en estos backups):';
PRINT N'  1. Regenerar backup cert con password real:';
PRINT N'     USE master;';
PRINT N'     BACKUP CERTIFICATE PaverBD_TDE_Cert';
PRINT N'     TO FILE = N''F:\PaverOS\security\certs\PaverBD_TDE_Cert.cer''';
PRINT N'     WITH PRIVATE KEY (';
PRINT N'         FILE = N''F:\PaverOS\security\certs\PaverBD_TDE_Cert.pvk'',';
PRINT N'         ENCRYPTION BY PASSWORD = N''<PASSWORD_REAL_SEGURA_DIRECTOR>'');';
PRINT N'  2. Guardar password en gestor de contraseñas seguro (NO en BD).';
PRINT N'  3. Copiar .cer y .pvk a ubicación OFFLINE (no mismo disco que BD).';
PRINT N'  4. Ejecutar manualmente PaverBD_Cert_Expiry_Alert para verificar.';
PRINT N'  5. Dejar correr PaverBD_Daily_Backup y verificar encryptor_type en msdb.';
PRINT N'';

DECLARE @end DATETIME2(7) = SYSUTCDATETIME();
PRINT N'V431 FINISH ' + CONVERT(VARCHAR(30), @end, 121);
PRINT N'Elapsed ms: ' + CAST(DATEDIFF(MILLISECOND, @start, @end) AS NVARCHAR(10));

IF @errcount > 0
BEGIN
    DECLARE @final_msg NVARCHAR(200) = N'V431 completó con ' + CAST(@errcount AS NVARCHAR(5)) + N' error(es). Revisar output.';
    THROW 60099, @final_msg, 1;
END

PRINT N'================================================================';
PRINT N'V431 VERDICT: PASS';
PRINT N'================================================================';
GO
