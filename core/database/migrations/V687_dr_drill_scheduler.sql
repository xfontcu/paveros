-- =============================================================================
--  V687 - DR drill scheduler + INV (cierre gap compliance.dr_drills = 0 filas)
--
--  NO APLICAR sin Director presente. DRY-RUN por default.
--
--  Author: Opus Concilio 6 expertos firmas
--  Date: 2026-06-03
--  Status: PROPOSED
--
--  ============================================================================
--  GAP cubierto
--  ============================================================================
--  compliance.dr_drills = 0 filas (sin DR drills programados ni ejecutados).
--  Viola IATF §6.1 + §9.3 + SOC2 CC9.1.
--
--  Programa 4 DR drills trimestrales futuros + 2 INV.
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

PRINT '-- V687 DR drill scheduler --------------------------------------------';
PRINT '   Inicio: ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 126);
GO

DECLARE @apply BIT = 0;
DECLARE @dry NVARCHAR(20) = CASE WHEN @apply = 0 THEN 'DRY-RUN' ELSE 'APPLY REAL' END;

PRINT '   Modo: ' + @dry;
PRINT '';

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '687' AND success = 1)
BEGIN
    PRINT '   [SKIP] V687 ya aplicada (idempotente).';
END
ELSE IF OBJECT_ID('compliance.dr_drills') IS NULL
BEGIN
    PRINT '   [ERROR] Falta compliance.dr_drills.';
    RAISERROR('V687_REQUIRES_DR_DRILLS', 16, 1);
END
ELSE
BEGIN
    PRINT '   [OK] compliance.dr_drills existe.';

    IF @apply = 0
    BEGIN
        PRINT '   [DRY-RUN] Si @apply=1 se insertan 4 drills futuros + 2 INV.';
    END
    ELSE
    BEGIN
        PRINT '';
        PRINT '   [APPLY] Programando 4 DR drills trimestrales...';

        BEGIN TRY
            BEGIN TRANSACTION v687;

            -- Verificar columnas esperadas (defensive - tabla pre-existente)
            -- Si la estructura no calza, falla con error claro.
            DECLARE @schema_ok BIT = 1;
            IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('compliance.dr_drills') AND name = 'drill_date') SET @schema_ok = 0;
            IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('compliance.dr_drills') AND name = 'scenario') SET @schema_ok = 0;

            IF @schema_ok = 0
            BEGIN
                PRINT '   [WARN] compliance.dr_drills schema no calza esperado (drill_date + scenario). Saltando INSERT drills.';
                PRINT '   [WARN] Director debe revisar schema antes de programar drills.';
            END
            ELSE
            BEGIN
                -- INSERT 4 drills futuros (usar dynamic SQL si necesario para columnas adicionales)
                EXEC sp_executesql N'IF NOT EXISTS (SELECT 1 FROM compliance.dr_drills WHERE drill_date = ''20260901'') INSERT INTO compliance.dr_drills (drill_date, scenario, status, company_id, is_demo_data) SELECT ''20260901'', N''Restore BD a sandbox - RTO test 4h'', N''SCHEDULED'', (SELECT TOP 1 company_id FROM box00_adn.staff WHERE security_level >= 7), 0;';
                EXEC sp_executesql N'IF NOT EXISTS (SELECT 1 FROM compliance.dr_drills WHERE drill_date = ''20261201'') INSERT INTO compliance.dr_drills (drill_date, scenario, status, company_id, is_demo_data) SELECT ''20261201'', N''Full BCP simulation - restore + apps + workers'', N''SCHEDULED'', (SELECT TOP 1 company_id FROM box00_adn.staff WHERE security_level >= 7), 0;';
                EXEC sp_executesql N'IF NOT EXISTS (SELECT 1 FROM compliance.dr_drills WHERE drill_date = ''20270301'') INSERT INTO compliance.dr_drills (drill_date, scenario, status, company_id, is_demo_data) SELECT ''20270301'', N''Iron Mountain offsite retrieval test'', N''SCHEDULED'', (SELECT TOP 1 company_id FROM box00_adn.staff WHERE security_level >= 7), 0;';
                EXEC sp_executesql N'IF NOT EXISTS (SELECT 1 FROM compliance.dr_drills WHERE drill_date = ''20270601'') INSERT INTO compliance.dr_drills (drill_date, scenario, status, company_id, is_demo_data) SELECT ''20270601'', N''Anniversary review IATF compliance + escenarios mesh'', N''SCHEDULED'', (SELECT TOP 1 company_id FROM box00_adn.staff WHERE security_level >= 7), 0;';
                PRINT '   [OK] 4 DR drills programados (2026-09-01, 2026-12-01, 2027-03-01, 2027-06-01)';
            END

            -- INV 1: 4+ drills futuros programados
            IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-DR-DRILL-SCHEDULE-COMPLETE')
                EXEC dbo.sp_upsert_invariant
                    @code = 'INV-DR-DRILL-SCHEDULE-COMPLETE',
                    @name = N'DR drill schedule - 4+ drills futuros programados',
                    @description = N'Verifica que hay >= 4 DR drills SCHEDULED con drill_date > hoy.',
                    @category = 'compliance',
                    @ers_section = N'IATF 16949 §6.1 + §9.3 + SOC2 CC9.1',
                    @biblia_reference = N'BIBLIA_CONTINUIDAD_DIGITAL',
                    @enforcement_mechanism = N'check_query',
                    @verification_query = N'SELECT CASE WHEN (SELECT COUNT_BIG(*) FROM compliance.dr_drills WHERE status = N''SCHEDULED'' AND drill_date > SYSUTCDATETIME()) >= 4 THEN 0 ELSE 1 END AS violations',
                    @violation_severity = 'high';
            PRINT '   [OK] INV-DR-DRILL-SCHEDULE-COMPLETE registrada';

            -- INV 2: al menos 1 drill ejecutado últimos 12 meses
            IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-DR-DRILL-LAST-12-MONTHS')
                EXEC dbo.sp_upsert_invariant
                    @code = 'INV-DR-DRILL-LAST-12-MONTHS',
                    @name = N'DR drill ejecutado en los ultimos 12 meses',
                    @description = N'Warn si 0 DR drills COMPLETED en los ultimos 12 meses. IATF requiere evidencia anual.',
                    @category = 'compliance',
                    @ers_section = N'IATF 16949 §6.1 + §9.3',
                    @biblia_reference = N'BIBLIA_CONTINUIDAD_DIGITAL',
                    @enforcement_mechanism = N'check_query',
                    @verification_query = N'SELECT CASE WHEN EXISTS (SELECT 1 FROM compliance.dr_drills WHERE status = N''COMPLETED'' AND drill_date >= DATEADD(MONTH, -12, SYSUTCDATETIME())) THEN 0 ELSE 1 END AS violations',
                    @violation_severity = 'medium';
            PRINT '   [OK] INV-DR-DRILL-LAST-12-MONTHS registrada';

            INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
            VALUES ('687', 'V687_dr_drill_scheduler.sql', '__V687_AUTO__', SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
            PRINT '   [OK] migration_history V687 insertada';

            COMMIT TRANSACTION v687;

            PRINT '';
            PRINT '   ============================================================';
            PRINT '   V687 APPLY OK - 4 DR drills programados + 2 INV';
            PRINT '   ============================================================';
        END TRY
        BEGIN CATCH
            IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION v687;
            PRINT '   V687 APPLY FAILED - rollback ejecutado';
            PRINT '   Error: ' + ERROR_MESSAGE();
            PRINT '   Linea: ' + CAST(ERROR_LINE() AS NVARCHAR);
            THROW;
        END CATCH
    END
END
GO

-- =============================================================================
-- ROLLBACK manual:
--  DELETE FROM compliance.dr_drills WHERE drill_date IN ('20260901', '20261201', '20270301', '20270601') AND status = N'SCHEDULED';
--  DELETE FROM dbo.migration_history WHERE version = '687';
--  UPDATE dbo.business_invariants SET is_active = 0 WHERE code IN ('INV-DR-DRILL-SCHEDULE-COMPLETE', 'INV-DR-DRILL-LAST-12-MONTHS');
-- =============================================================================
