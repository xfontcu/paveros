-- =============================================================================
--  V686 - DR RTO/RPO objetivos formalizados en dome_core.config_kv
--
--  NO APLICAR sin Director presente. DRY-RUN por default.
--
--  Author: Opus Concilio 6 expertos firmas (Rol 1/4/16/22/23/35)
--  Date: 2026-06-03
--  Status: PROPOSED
--
--  ============================================================================
--  GAP cubierto
--  ============================================================================
--  IATF 16949 §6.1 + SOC2 CC9.1 + ISO 27001 A.17: BCP objetivos RTO/RPO
--  cuantificados obligatorios. Sin este V686, "ojo de buen cubero" sin meta.
--
--  ============================================================================
--  Estrategia
--  ============================================================================
--  10 keys en dome_core.config_kv con RTO (Recovery Time Objective, max downtime)
--  y RPO (Recovery Point Objective, max data loss) por servicio.
--
--  + INV-DR-RTO-RPO-DEFINED verifica las 10 keys existen + values numericos.
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

PRINT '-- V686 DR RTO/RPO config ---------------------------------------------';
PRINT '   Inicio: ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 126);
GO

DECLARE @apply BIT = 0;
DECLARE @dry NVARCHAR(20) = CASE WHEN @apply = 0 THEN 'DRY-RUN' ELSE 'APPLY REAL' END;

PRINT '   Modo: ' + @dry;
PRINT '';

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '686' AND success = 1)
BEGIN
    PRINT '   [SKIP] V686 ya aplicada (idempotente).';
END
ELSE IF OBJECT_ID('dome_core.config_kv') IS NULL
BEGIN
    PRINT '   [ERROR] Falta dome_core.config_kv (V665).';
    RAISERROR('V686_REQUIRES_V665', 16, 1);
END
ELSE
BEGIN
    PRINT '   [OK] dome_core.config_kv existe.';

    IF @apply = 0
    BEGIN
        PRINT '   [DRY-RUN] Si @apply=1 se insertan 10 keys RTO/RPO + INV.';
    END
    ELSE
    BEGIN
        PRINT '';
        PRINT '   [APPLY] Insertando RTO/RPO targets...';

        BEGIN TRY
            BEGIN TRANSACTION v686;

            -- RPO (Recovery Point Objective - max data loss minutos)
            IF NOT EXISTS (SELECT 1 FROM dome_core.config_kv WHERE [key] = N'dr_rpo_database_minutes')
                INSERT INTO dome_core.config_kv ([key], [value], category, description) VALUES (N'dr_rpo_database_minutes', N'15', N'dr', N'Maximo data loss BD producion: 15 min (log backup cada 15 min)');
            IF NOT EXISTS (SELECT 1 FROM dome_core.config_kv WHERE [key] = N'dr_rpo_backend_minutes')
                INSERT INTO dome_core.config_kv ([key], [value], category, description) VALUES (N'dr_rpo_backend_minutes', N'60', N'dr', N'Maximo data loss backend API: 60 min (git config + stateless)');
            IF NOT EXISTS (SELECT 1 FROM dome_core.config_kv WHERE [key] = N'dr_rpo_llm_minutes')
                INSERT INTO dome_core.config_kv ([key], [value], category, description) VALUES (N'dr_rpo_llm_minutes', N'1440', N'dr', N'Maximo data loss Ollama: 24h (modelos re-pull from registry)');
            IF NOT EXISTS (SELECT 1 FROM dome_core.config_kv WHERE [key] = N'dr_rpo_dms_minutes')
                INSERT INTO dome_core.config_kv ([key], [value], category, description) VALUES (N'dr_rpo_dms_minutes', N'60', N'dr', N'Maximo data loss DMS storage: 60 min (rsync horario)');
            IF NOT EXISTS (SELECT 1 FROM dome_core.config_kv WHERE [key] = N'dr_rpo_audit_ledger_minutes')
                INSERT INTO dome_core.config_kv ([key], [value], category, description) VALUES (N'dr_rpo_audit_ledger_minutes', N'5', N'dr', N'Maximo data loss audit_ledger: 5 min (log backup + TDE offsite quincenal)');
            PRINT '   [OK] 5 RPO keys insertadas';

            -- RTO (Recovery Time Objective - max downtime horas)
            IF NOT EXISTS (SELECT 1 FROM dome_core.config_kv WHERE [key] = N'dr_rto_database_hours')
                INSERT INTO dome_core.config_kv ([key], [value], category, description) VALUES (N'dr_rto_database_hours', N'4', N'dr', N'Maximo downtime BD: 4h (restore full + log replay)');
            IF NOT EXISTS (SELECT 1 FROM dome_core.config_kv WHERE [key] = N'dr_rto_backend_hours')
                INSERT INTO dome_core.config_kv ([key], [value], category, description) VALUES (N'dr_rto_backend_hours', N'2', N'dr', N'Maximo downtime backend API: 2h (NSSM service restart + nginx)');
            IF NOT EXISTS (SELECT 1 FROM dome_core.config_kv WHERE [key] = N'dr_rto_llm_hours')
                INSERT INTO dome_core.config_kv ([key], [value], category, description) VALUES (N'dr_rto_llm_hours', N'4', N'dr', N'Maximo downtime Ollama stack: 4h (modelos re-pull + servicio)');
            IF NOT EXISTS (SELECT 1 FROM dome_core.config_kv WHERE [key] = N'dr_rto_dms_hours')
                INSERT INTO dome_core.config_kv ([key], [value], category, description) VALUES (N'dr_rto_dms_hours', N'8', N'dr', N'Maximo downtime DMS storage: 8h');
            IF NOT EXISTS (SELECT 1 FROM dome_core.config_kv WHERE [key] = N'dr_rto_audit_ledger_hours')
                INSERT INTO dome_core.config_kv ([key], [value], category, description) VALUES (N'dr_rto_audit_ledger_hours', N'4', N'dr', N'Maximo downtime audit_ledger: 4h (TDE retrieval + restore)');
            PRINT '   [OK] 5 RTO keys insertadas';

            -- INV
            IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-DR-RTO-RPO-DEFINED')
                EXEC dbo.sp_upsert_invariant
                    @code = 'INV-DR-RTO-RPO-DEFINED',
                    @name = N'DR RTO/RPO objetivos formalizados (10 keys)',
                    @description = N'V686 inserta 10 keys dr_rpo_* + dr_rto_* en dome_core.config_kv. Esta INV verifica las 10 keys existen con values numericos.',
                    @category = 'compliance',
                    @ers_section = N'IATF 16949 §6.1 + SOC2 CC9.1 + ISO 27001 A.17',
                    @biblia_reference = N'BIBLIA_CONTINUIDAD_DIGITAL',
                    @enforcement_mechanism = N'check_query',
                    @verification_query = N'SELECT 10 - COUNT_BIG(*) AS violations FROM dome_core.config_kv WHERE [key] LIKE N''dr_r%'' AND TRY_CAST([value] AS INT) IS NOT NULL',
                    @violation_severity = 'high';
            PRINT '   [OK] INV-DR-RTO-RPO-DEFINED registrada';

            INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
            VALUES ('686', 'V686_dr_rto_rpo_config.sql', '__V686_AUTO__', SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
            PRINT '   [OK] migration_history V686 insertada';

            COMMIT TRANSACTION v686;

            PRINT '';
            PRINT '   ============================================================';
            PRINT '   V686 APPLY OK - DR RTO/RPO objetivos formalizados';
            PRINT '   ============================================================';
        END TRY
        BEGIN CATCH
            IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION v686;
            PRINT '   V686 APPLY FAILED - rollback ejecutado';
            PRINT '   Error: ' + ERROR_MESSAGE();
            PRINT '   Linea: ' + CAST(ERROR_LINE() AS NVARCHAR);
            THROW;
        END CATCH
    END
END
GO

-- =============================================================================
-- ROLLBACK manual:
--  DELETE FROM dome_core.config_kv WHERE [key] LIKE N'dr_r%' AND category = N'dr';
--  DELETE FROM dbo.migration_history WHERE version = '686';
--  UPDATE dbo.business_invariants SET is_active = 0 WHERE code = 'INV-DR-RTO-RPO-DEFINED';
-- =============================================================================
