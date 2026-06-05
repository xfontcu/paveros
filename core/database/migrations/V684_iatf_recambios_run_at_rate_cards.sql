-- =============================================================================
--  V684 - IATF 16949 Recambios R14: Run-at-rate cards (RaR) para validacion
--         capacidad produccion recambios pre-aprobacion masiva.
--
--  NO APLICAR sin Director presente. DRY-RUN por default.
--
--  Author: Opus Concilio 4 expertos firmas (Rol 1/19/29/35)
--  Date: 2026-06-03
--  Status: PROPOSED
--
--  ============================================================================
--  GAP IATF cubierto
--  ============================================================================
--  IATF 16949 §8.3.4.3 "Prototype programme" + §8.3.4.4 "Product approval
--  process" + AIAG PPAP §2.2.10.7 Run-at-Rate. Cada nueva pieza recambio
--  o cambio significativo DEBE pasar un run-at-rate (RaR) que demuestre:
--    - cycle_time real en condiciones produccion
--    - yield > target (typically 95%)
--    - Cpk >= 1.33 (capacidad proceso estadistica)
--    - First-time-right (FTR) > 90%
--    - condiciones (cavities, machine_id, shift, operator)
--
--  ============================================================================
--  Estrategia
--  ============================================================================
--  Nueva tabla quality.run_at_rate_cards con:
--    - FK spare_part_id (master)
--    - FK die_id (troquel produccion)
--    - FK machine_id (estampadora) + shift_id + operator_id
--    - cycle_time_seconds + cavities + parts_per_run
--    - yield_pct + cpk + ftr_pct
--    - status (DRAFT | RUNNING | PASSED | FAILED)
--    - approved_by + approved_at (gate auto-fabricacion masiva)
--    - ppap_submission_id link
--    - company_id + department_id + is_demo_data (RLS 4-dim)
--
--  + 5 indices performance
--  + RLS 4-dim
--  + INV-IATF-R14-RUN-AT-RATE
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

PRINT '-- V684 IATF R14 Run-at-rate cards -------------------------------------';
PRINT '   Inicio: ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 126);
GO

DECLARE @apply BIT = 0;
DECLARE @dry NVARCHAR(20) = CASE WHEN @apply = 0 THEN 'DRY-RUN' ELSE 'APPLY REAL' END;

PRINT '   Modo: ' + @dry;
PRINT '';

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '684' AND success = 1)
BEGIN
    PRINT '   [SKIP] V684 ya aplicada (idempotente).';
END
ELSE IF OBJECT_ID('maintenance.spare_part_inventory') IS NULL
BEGIN
    PRINT '   [ERROR] Falta maintenance.spare_part_inventory.';
    RAISERROR('V684_REQUIRES_SPARE_PART_INVENTORY', 16, 1);
END
ELSE
BEGIN
    PRINT '   [OK] maintenance.spare_part_inventory existe.';

    IF @apply = 0
    BEGIN
        PRINT '   [DRY-RUN] Si @apply=1 se crea quality.run_at_rate_cards + 5 indices + RLS + INV.';
    END
    ELSE
    BEGIN
        PRINT '';
        PRINT '   [APPLY] Creando quality.run_at_rate_cards...';

        BEGIN TRY
            BEGIN TRANSACTION v684;

            EXEC sp_executesql N'
            CREATE TABLE quality.run_at_rate_cards (
                rar_id                UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_rar_id DEFAULT (NEWSEQUENTIALID()),
                rar_code              VARCHAR(30) NOT NULL,
                spare_part_id         UNIQUEIDENTIFIER NOT NULL,
                die_id                UNIQUEIDENTIFIER NULL,
                machine_id            UNIQUEIDENTIFIER NULL,
                operator_id           UNIQUEIDENTIFIER NULL,
                shift_id              UNIQUEIDENTIFIER NULL,
                run_started_at        DATETIME2(7) NOT NULL,
                run_ended_at          DATETIME2(7) NULL,
                cavities              INT NOT NULL CONSTRAINT CK_rar_cavities CHECK (cavities > 0),
                cycle_time_seconds    DECIMAL(10,3) NOT NULL CONSTRAINT CK_rar_cycle CHECK (cycle_time_seconds > 0),
                parts_per_run         BIGINT NOT NULL CONSTRAINT CK_rar_parts CHECK (parts_per_run > 0),
                good_parts            BIGINT NOT NULL CONSTRAINT DF_rar_good DEFAULT (0),
                scrap_parts           BIGINT NOT NULL CONSTRAINT DF_rar_scrap DEFAULT (0),
                yield_pct             DECIMAL(5,2) NULL,
                cpk                   DECIMAL(6,3) NULL,
                ftr_pct               DECIMAL(5,2) NULL,
                target_yield_pct      DECIMAL(5,2) NOT NULL CONSTRAINT DF_rar_target_yield DEFAULT (95.00),
                target_cpk            DECIMAL(6,3) NOT NULL CONSTRAINT DF_rar_target_cpk DEFAULT (1.330),
                target_ftr_pct        DECIMAL(5,2) NOT NULL CONSTRAINT DF_rar_target_ftr DEFAULT (90.00),
                status                VARCHAR(20) NOT NULL CONSTRAINT DF_rar_status DEFAULT (''DRAFT'') CONSTRAINT CK_rar_status CHECK (status IN (''DRAFT'', ''RUNNING'', ''PASSED'', ''FAILED'', ''ABORTED'')),
                approved_by           UNIQUEIDENTIFIER NULL,
                approved_at           DATETIME2(7) NULL,
                rejected_reason       NVARCHAR(800) NULL,
                ppap_submission_id    UNIQUEIDENTIFIER NULL,
                notes                 NVARCHAR(MAX) NULL,
                company_id            UNIQUEIDENTIFIER NOT NULL,
                department_id         UNIQUEIDENTIFIER NULL,
                is_demo_data          BIT NOT NULL CONSTRAINT DF_rar_demo DEFAULT (0),
                created_at            DATETIME2(7) NOT NULL CONSTRAINT DF_rar_created_at DEFAULT (SYSUTCDATETIME()),
                created_by            NVARCHAR(128) NOT NULL CONSTRAINT DF_rar_created_by DEFAULT (SUSER_SNAME()),
                modified_at           DATETIME2(7) NULL,
                modified_by           NVARCHAR(128) NULL,
                CONSTRAINT PK_quality_run_at_rate_cards PRIMARY KEY CLUSTERED (rar_id),
                CONSTRAINT UQ_rar_code UNIQUE (rar_code),
                CONSTRAINT FK_rar_spare_part FOREIGN KEY (spare_part_id) REFERENCES maintenance.spare_part_inventory(id)
            );';
            PRINT '   [OK] tabla quality.run_at_rate_cards creada';

            -- 5 indices
            EXEC sp_executesql N'CREATE NONCLUSTERED INDEX IX_rar_spare_status ON quality.run_at_rate_cards (spare_part_id, status, run_started_at DESC);';
            EXEC sp_executesql N'CREATE NONCLUSTERED INDEX IX_rar_status_running ON quality.run_at_rate_cards (status, run_started_at DESC) WHERE status IN (''DRAFT'', ''RUNNING'');';
            EXEC sp_executesql N'CREATE NONCLUSTERED INDEX IX_rar_passed ON quality.run_at_rate_cards (approved_at DESC) WHERE status = ''PASSED'';';
            EXEC sp_executesql N'CREATE NONCLUSTERED INDEX IX_rar_company_dept ON quality.run_at_rate_cards (company_id, department_id) INCLUDE (is_demo_data);';
            EXEC sp_executesql N'CREATE NONCLUSTERED INDEX IX_rar_ppap_link ON quality.run_at_rate_cards (ppap_submission_id) WHERE ppap_submission_id IS NOT NULL;';
            PRINT '   [OK] 5 indices performance';

            -- RLS 4-dim
            EXEC sp_executesql N'CREATE SECURITY POLICY quality.sp_rls_run_at_rate_cards ADD FILTER PREDICATE dbo.fn_rls_dept_company_demo(department_id, company_id, is_demo_data) ON quality.run_at_rate_cards, ADD BLOCK PREDICATE dbo.fn_rls_dept_company_demo(department_id, company_id, is_demo_data) ON quality.run_at_rate_cards AFTER INSERT, ADD BLOCK PREDICATE dbo.fn_rls_dept_company_demo(department_id, company_id, is_demo_data) ON quality.run_at_rate_cards AFTER UPDATE, ADD BLOCK PREDICATE dbo.fn_rls_dept_company_demo(department_id, company_id, is_demo_data) ON quality.run_at_rate_cards BEFORE UPDATE, ADD BLOCK PREDICATE dbo.fn_rls_dept_company_demo(department_id, company_id, is_demo_data) ON quality.run_at_rate_cards BEFORE DELETE WITH (STATE = ON);';
            PRINT '   [OK] RLS 4-dim FILTER + 4 BLOCK';

            -- MS_Description
            EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'V684 IATF 16949 §8.3.4.3 + AIAG PPAP §2.2.10.7 Run-at-rate cards. Validacion capacidad produccion pre-aprobacion masiva. Targets: yield >= 95% + Cpk >= 1.33 + FTR >= 90%. Gate auto-fabricacion masiva.', @level0type=N'SCHEMA', @level0name=N'quality', @level1type=N'TABLE', @level1name=N'run_at_rate_cards';
            PRINT '   [OK] MS_Description';

            -- INV
            IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-IATF-R14-RUN-AT-RATE')
                EXEC dbo.sp_upsert_invariant
                    @code = 'INV-IATF-R14-RUN-AT-RATE',
                    @name = N'IATF R14 - run-at-rate cards status PASSED cumple targets',
                    @description = N'Cada rar_card status=PASSED debe tener yield_pct >= target_yield_pct AND cpk >= target_cpk AND ftr_pct >= target_ftr_pct AND approved_by NOT NULL.',
                    @category = 'compliance',
                    @ers_section = N'IATF 16949 §8.3.4.3 + AIAG PPAP §2.2.10.7',
                    @biblia_reference = N'BIBLIA_RECAMBIOS R14 + BIBLIA_CALIDAD',
                    @enforcement_mechanism = N'check_query',
                    @verification_query = N'SELECT COUNT_BIG(*) AS violations FROM quality.run_at_rate_cards WHERE status = ''PASSED'' AND (yield_pct IS NULL OR yield_pct < target_yield_pct OR cpk IS NULL OR cpk < target_cpk OR ftr_pct IS NULL OR ftr_pct < target_ftr_pct OR approved_by IS NULL OR approved_at IS NULL)',
                    @violation_severity = 'high';
            PRINT '   [OK] INV-IATF-R14-RUN-AT-RATE registrada';

            INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
            VALUES ('684', 'V684_iatf_recambios_run_at_rate_cards.sql', '__V684_AUTO__', SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
            PRINT '   [OK] migration_history V684 insertada';

            COMMIT TRANSACTION v684;

            PRINT '';
            PRINT '   ============================================================';
            PRINT '   V684 APPLY OK - run-at-rate cards operativas';
            PRINT '   ============================================================';
        END TRY
        BEGIN CATCH
            IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION v684;
            PRINT '   V684 APPLY FAILED - rollback ejecutado';
            PRINT '   Error: ' + ERROR_MESSAGE();
            PRINT '   Linea: ' + CAST(ERROR_LINE() AS NVARCHAR);
            THROW;
        END CATCH
    END
END
GO

-- =============================================================================
-- ROLLBACK manual:
--  DROP SECURITY POLICY quality.sp_rls_run_at_rate_cards;
--  DROP TABLE quality.run_at_rate_cards;
--  DELETE FROM dbo.migration_history WHERE version = '684';
--  UPDATE dbo.business_invariants SET is_active = 0 WHERE code = 'INV-IATF-R14-RUN-AT-RATE';
-- =============================================================================
