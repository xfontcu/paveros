-- =============================================================================
-- V416 — Service Broker ON + RCSI ON + ALLOW_SNAPSHOT_ISOLATION ON
-- =============================================================================
-- Autor: Director Xavier Fontcuberta (decisión 2026-05-24 post forense mitocondrial)
-- ADR-related: ADR-008.1 (Service Broker policy), ADR-011 (pool watchdog)
-- Forense: 00_INFORME_EJECUTIVO.md → P0-01, P0-02
--
-- OBJETIVO:
--   1. Encender Service Broker en PaverBD (633 triggers cableados al bus,
--      pipeline IA-Observabilidad inerte hasta esta migración).
--   2. Activar READ_COMMITTED_SNAPSHOT — elimina bloqueos lector-escritor con
--      2047 triggers bajo SYSTEM_MODE=NORMAL.
--   3. Activar ALLOW_SNAPSHOT_ISOLATION — habilita tx con SET TRANSACTION
--      ISOLATION LEVEL SNAPSHOT (lectores consistentes sin locks).
--
-- PRE-REQS (verificados antes de aplicar):
--   - Backup full reciente: PaverBD_PRE_V416_*.bak (F:\PaverOS\database\backups\critical\)
--   - 0 sesiones usuario bloqueantes (6 SQLAgent sleeping son OK)
--   - Recovery model FULL (necesario tras SYSTEM_MODE=NORMAL)
--
-- ROLLBACK:
--   USE master;
--   ALTER DATABASE PaverBD SET DISABLE_BROKER WITH ROLLBACK IMMEDIATE;
--   ALTER DATABASE PaverBD SET READ_COMMITTED_SNAPSHOT OFF WITH ROLLBACK IMMEDIATE;
--   ALTER DATABASE PaverBD SET ALLOW_SNAPSHOT_ISOLATION OFF;
--   DELETE FROM dbo.business_invariants WHERE code IN ('INV-BROKER-ENABLED','INV-RCSI-ENABLED','INV-SNAP-ISO-ENABLED');
--
-- ATÓMICA: usa TRY/CATCH; captura errores; registra success=0 si algo falla.
-- =============================================================================

SET NOCOUNT ON;
SET XACT_ABORT ON;

USE master;
GO

DECLARE @start datetime2 = SYSUTCDATETIME();
DECLARE @log NVARCHAR(2000) = '';
DECLARE @errcount INT = 0;

PRINT '════════════════════════════════════════════════════════════';
PRINT 'V416 START ' + CONVERT(VARCHAR(30), @start, 121);
PRINT '════════════════════════════════════════════════════════════';

-- ─── ESTADO PRE ──────────────────────────────────────────────────────────────
DECLARE @pre_broker BIT, @pre_rcsi BIT, @pre_snap_iso NVARCHAR(60);
SELECT @pre_broker = is_broker_enabled,
       @pre_rcsi = is_read_committed_snapshot_on,
       @pre_snap_iso = snapshot_isolation_state_desc
FROM sys.databases WHERE name = 'PaverBD';

PRINT 'PRE  → broker=' + CAST(@pre_broker AS VARCHAR(1))
     + ' | rcsi=' + CAST(@pre_rcsi AS VARCHAR(1))
     + ' | snap_iso=' + @pre_snap_iso;

-- ─── 1. ALLOW_SNAPSHOT_ISOLATION (sin lock exclusivo) ────────────────────────
BEGIN TRY
    IF @pre_snap_iso <> 'ON'
    BEGIN
        ALTER DATABASE PaverBD SET ALLOW_SNAPSHOT_ISOLATION ON;
        PRINT '  [OK] ALLOW_SNAPSHOT_ISOLATION → ON';
    END
    ELSE
        PRINT '  [SKIP] ALLOW_SNAPSHOT_ISOLATION ya estaba ON';
END TRY
BEGIN CATCH
    SET @errcount = @errcount + 1;
    SET @log = @log + N'SNAPSHOT_ISO: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT '  [ERR] SNAPSHOT_ISO: ' + ERROR_MESSAGE();
END CATCH;

-- ─── 2. READ_COMMITTED_SNAPSHOT (requiere ROLLBACK IMMEDIATE) ────────────────
BEGIN TRY
    IF @pre_rcsi = 0
    BEGIN
        ALTER DATABASE PaverBD SET READ_COMMITTED_SNAPSHOT ON WITH ROLLBACK IMMEDIATE;
        PRINT '  [OK] READ_COMMITTED_SNAPSHOT → ON';
    END
    ELSE
        PRINT '  [SKIP] READ_COMMITTED_SNAPSHOT ya estaba ON';
END TRY
BEGIN CATCH
    SET @errcount = @errcount + 1;
    SET @log = @log + N'RCSI: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT '  [ERR] RCSI: ' + ERROR_MESSAGE();
END CATCH;

-- ─── 3. ENABLE_BROKER (requiere ROLLBACK IMMEDIATE) ──────────────────────────
BEGIN TRY
    IF @pre_broker = 0
    BEGIN
        ALTER DATABASE PaverBD SET ENABLE_BROKER WITH ROLLBACK IMMEDIATE;
        PRINT '  [OK] ENABLE_BROKER → ON';
    END
    ELSE
        PRINT '  [SKIP] Broker ya estaba enabled';
END TRY
BEGIN CATCH
    SET @errcount = @errcount + 1;
    SET @log = @log + N'BROKER: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT '  [ERR] BROKER: ' + ERROR_MESSAGE();
END CATCH;

-- ─── VERIFICACIÓN POST ───────────────────────────────────────────────────────
DECLARE @post_broker BIT, @post_rcsi BIT, @post_snap_iso NVARCHAR(60);
SELECT @post_broker = is_broker_enabled,
       @post_rcsi = is_read_committed_snapshot_on,
       @post_snap_iso = snapshot_isolation_state_desc
FROM sys.databases WHERE name = 'PaverBD';

PRINT 'POST → broker=' + CAST(@post_broker AS VARCHAR(1))
     + ' | rcsi=' + CAST(@post_rcsi AS VARCHAR(1))
     + ' | snap_iso=' + @post_snap_iso;

-- Valida que los 3 estados son ON ahora
IF @post_broker = 1 AND @post_rcsi = 1 AND @post_snap_iso = 'ON'
    PRINT '  [✓] Los 3 settings ACTIVOS — V416 ALTER block OK';
ELSE
BEGIN
    SET @errcount = @errcount + 1;
    SET @log = @log + N'POST verify failed: broker=' + CAST(@post_broker AS VARCHAR(1))
                    + N' rcsi=' + CAST(@post_rcsi AS VARCHAR(1))
                    + N' snap_iso=' + @post_snap_iso + NCHAR(10);
    PRINT '  [✗] POST verify FAILED';
END

PRINT '────────────────────────────────────────────────────────────';

-- ─── 4. INVARIANTES NUEVAS (en PaverBD) ──────────────────────────────────────
USE PaverBD;

-- INV-BROKER-ENABLED
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-BROKER-ENABLED')
BEGIN
    INSERT INTO dbo.business_invariants
        (code, name, description, category, ers_section, biblia_reference,
         enforcement_mechanism, verification_query, violation_severity, is_active)
    VALUES
        ('INV-BROKER-ENABLED',
         N'Service Broker activo en PaverBD',
         N'El bus de eventos nexus.event_bus + 633 triggers cableados requieren ENABLE_BROKER=1. Sin broker, el pilar IA-Observabilidad es inerte y los triggers gritan al vacío.',
         'arquitectura',
         'ADR-008.1',
         N'Forense FORENSE-3 + FORENSE-6 + FORENSE-7 (2026-05-24)',
         N'sp_check_all_invariants nightly + sys.databases.is_broker_enabled query',
         N'SELECT CASE WHEN is_broker_enabled = 1 THEN 0 ELSE 1 END AS violations FROM sys.databases WHERE name = ''PaverBD''',
         'CRITICAL',
         1);
    PRINT '  [+] INV-BROKER-ENABLED creado';
END
ELSE PRINT '  [=] INV-BROKER-ENABLED ya existía';

-- INV-RCSI-ENABLED
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-RCSI-ENABLED')
BEGIN
    INSERT INTO dbo.business_invariants
        (code, name, description, category, ers_section, biblia_reference,
         enforcement_mechanism, verification_query, violation_severity, is_active)
    VALUES
        ('INV-RCSI-ENABLED',
         N'Read Committed Snapshot Isolation activo',
         N'Con 2047 triggers + SYSTEM_MODE=NORMAL, lectores y escritores se bloquean mutuamente sin RCSI. RCSI ON elimina locks lector-escritor usando versionado de filas.',
         'arquitectura',
         'ADR-011',
         N'Forense FORENSE-2 + FORENSE-6 (2026-05-24) — wait LCK_M_S 40s, LCK_M_X 7s, 152 tasks',
         N'sp_check_all_invariants nightly + sys.databases.is_read_committed_snapshot_on query',
         N'SELECT CASE WHEN is_read_committed_snapshot_on = 1 THEN 0 ELSE 1 END AS violations FROM sys.databases WHERE name = ''PaverBD''',
         'CRITICAL',
         1);
    PRINT '  [+] INV-RCSI-ENABLED creado';
END
ELSE PRINT '  [=] INV-RCSI-ENABLED ya existía';

-- INV-SNAP-ISO-ENABLED
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-SNAP-ISO-ENABLED')
BEGIN
    INSERT INTO dbo.business_invariants
        (code, name, description, category, ers_section, biblia_reference,
         enforcement_mechanism, verification_query, violation_severity, is_active)
    VALUES
        ('INV-SNAP-ISO-ENABLED',
         N'Snapshot Isolation habilitado',
         N'Permite SET TRANSACTION ISOLATION LEVEL SNAPSHOT para lecturas consistentes durante tx largas sin locks. Complementa RCSI para reports/dashboards.',
         'arquitectura',
         'ADR-011',
         N'Forense FORENSE-2 + FORENSE-6 (2026-05-24)',
         N'sp_check_all_invariants nightly + sys.databases.snapshot_isolation_state query',
         N'SELECT CASE WHEN snapshot_isolation_state = 1 THEN 0 ELSE 1 END AS violations FROM sys.databases WHERE name = ''PaverBD''',
         'HIGH',
         1);
    PRINT '  [+] INV-SNAP-ISO-ENABLED creado';
END
ELSE PRINT '  [=] INV-SNAP-ISO-ENABLED ya existía';

-- ─── 5. REGISTRO migration_history (idempotente) ────────────────────────────
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '416')
BEGIN
    INSERT INTO dbo.migration_history
        (version, script_name, checksum, applied_by, applied_at, success, error_message)
    VALUES
        ('416',
         'V416_broker_rcsi_snapshot_iso.sql',
         'sha256:pending',
         SUSER_SNAME(),
         SYSDATETIME(),
         CASE WHEN @errcount = 0 THEN 1 ELSE 0 END,
         NULLIF(@log, ''));
    PRINT '  [+] migration_history V416 registrado';
END
ELSE
BEGIN
    UPDATE dbo.migration_history
       SET success = CASE WHEN @errcount = 0 THEN 1 ELSE 0 END,
           error_message = NULLIF(@log, ''),
           modified_at = SYSUTCDATETIME(),
           applied_at = SYSDATETIME()
     WHERE version = '416';
    PRINT '  [~] migration_history V416 actualizado';
END

PRINT '────────────────────────────────────────────────────────────';
DECLARE @elapsed_ms INT = DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME());
PRINT 'V416 END    ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121)
     + ' (elapsed ' + CAST(@elapsed_ms AS VARCHAR(20)) + ' ms)';
PRINT 'errors=' + CAST(@errcount AS VARCHAR(10));
PRINT '════════════════════════════════════════════════════════════';

-- Resultado final visible
SELECT 'V416_RESULT' AS k,
       @post_broker AS broker_on,
       @post_rcsi AS rcsi_on,
       @post_snap_iso AS snap_iso,
       @errcount AS errors,
       CASE WHEN @errcount = 0 AND @post_broker = 1 AND @post_rcsi = 1
                 AND @post_snap_iso = 'ON' THEN 'PASS' ELSE 'FAIL' END AS verdict;
GO
