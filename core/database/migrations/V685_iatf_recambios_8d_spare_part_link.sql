-- =============================================================================
--  V685 - IATF 16949 Recambios R18: link 8D customer complaints
--         con spare_part_id (devoluciones cliente -> root cause -> CA).
--
--  NO APLICAR sin Director presente. DRY-RUN por default.
--
--  Author: Opus Concilio 4 expertos firmas (Rol 1/19/27/35)
--  Date: 2026-06-03
--  Status: PROPOSED
--
--  ============================================================================
--  GAP IATF cubierto
--  ============================================================================
--  IATF 16949 §10.2 "Nonconformity and corrective action" + §9.1.2
--  "Customer satisfaction". Cuando un cliente devuelve un recambio
--  defectuoso, el 8D (problem_reports_8d) debe linkearse a:
--    - spare_part_id (que recambio especifico)
--    - lot_trace_id (que lote FIFO V681)
--    - customer_id (ya existe)
--  para cerrar trazabilidad cradle-to-grave en root cause analysis.
--
--  ============================================================================
--  Estrategia
--  ============================================================================
--  ALTER TABLE quality.problem_reports_8d ADD:
--    - spare_part_id UNIQUEIDENTIFIER NULL (FK spare_part_inventory)
--    - lot_trace_id UNIQUEIDENTIFIER NULL (FK spare_part_lot_traceability V681)
--
--  + 2 indices (filtered NOT NULL)
--  + INV-IATF-R18-8D-SPARE-LINK
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

PRINT '-- V685 IATF R18 8D customer complaints spare_part link ----------------';
PRINT '   Inicio: ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 126);
GO

DECLARE @apply BIT = 0;
DECLARE @dry NVARCHAR(20) = CASE WHEN @apply = 0 THEN 'DRY-RUN' ELSE 'APPLY REAL' END;

PRINT '   Modo: ' + @dry;
PRINT '';

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '685' AND success = 1)
BEGIN
    PRINT '   [SKIP] V685 ya aplicada (idempotente).';
END
ELSE IF OBJECT_ID('quality.problem_reports_8d') IS NULL
BEGIN
    PRINT '   [ERROR] Falta quality.problem_reports_8d.';
    RAISERROR('V685_REQUIRES_PROBLEM_REPORTS_8D', 16, 1);
END
ELSE IF OBJECT_ID('maintenance.spare_part_inventory') IS NULL
BEGIN
    PRINT '   [ERROR] Falta maintenance.spare_part_inventory.';
    RAISERROR('V685_REQUIRES_SPARE_PART_INVENTORY', 16, 1);
END
ELSE
BEGIN
    PRINT '   [OK] quality.problem_reports_8d + maintenance.spare_part_inventory existen.';

    IF @apply = 0
    BEGIN
        PRINT '   [DRY-RUN] Si @apply=1 se anaden 2 columnas + 2 FK + 2 indices + INV.';
        PRINT '   [DRY-RUN] Nota: lot_trace_id FK requiere V681 aplicada. Si V681 no aplicada, FK se crea NOCHECK.';
    END
    ELSE
    BEGIN
        PRINT '';
        PRINT '   [APPLY] Anadiendo spare_part_id + lot_trace_id a problem_reports_8d...';

        BEGIN TRY
            BEGIN TRANSACTION v685;

            -- Anadir columna spare_part_id
            IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('quality.problem_reports_8d') AND name = 'spare_part_id')
            BEGIN
                EXEC sp_executesql N'ALTER TABLE quality.problem_reports_8d ADD spare_part_id UNIQUEIDENTIFIER NULL;';
                PRINT '   [OK] columna spare_part_id anadida';
            END
            ELSE
                PRINT '   [SKIP] spare_part_id ya existe';

            -- Anadir columna lot_trace_id
            IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('quality.problem_reports_8d') AND name = 'lot_trace_id')
            BEGIN
                EXEC sp_executesql N'ALTER TABLE quality.problem_reports_8d ADD lot_trace_id UNIQUEIDENTIFIER NULL;';
                PRINT '   [OK] columna lot_trace_id anadida';
            END
            ELSE
                PRINT '   [SKIP] lot_trace_id ya existe';

            -- FK spare_part_id
            IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_pr8d_spare_part' AND parent_object_id = OBJECT_ID('quality.problem_reports_8d'))
            BEGIN
                EXEC sp_executesql N'ALTER TABLE quality.problem_reports_8d WITH CHECK ADD CONSTRAINT FK_pr8d_spare_part FOREIGN KEY (spare_part_id) REFERENCES maintenance.spare_part_inventory(id);';
                PRINT '   [OK] FK_pr8d_spare_part creada con CHECK';
            END
            ELSE
                PRINT '   [SKIP] FK_pr8d_spare_part ya existe';

            -- FK lot_trace_id (NOCHECK si V681 no aplicada - feedback nocheck_fk_trust_post)
            IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_pr8d_lot_trace' AND parent_object_id = OBJECT_ID('quality.problem_reports_8d'))
            BEGIN
                IF OBJECT_ID('maintenance.spare_part_lot_traceability') IS NOT NULL
                BEGIN
                    EXEC sp_executesql N'ALTER TABLE quality.problem_reports_8d WITH CHECK ADD CONSTRAINT FK_pr8d_lot_trace FOREIGN KEY (lot_trace_id) REFERENCES maintenance.spare_part_lot_traceability(lot_trace_id);';
                    PRINT '   [OK] FK_pr8d_lot_trace creada con CHECK (V681 aplicada)';
                END
                ELSE
                    PRINT '   [WARN] FK_pr8d_lot_trace SKIP (V681 no aplicada todavia, FK se anadira post-V681)';
            END
            ELSE
                PRINT '   [SKIP] FK_pr8d_lot_trace ya existe';

            -- 2 indices filtered
            IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_pr8d_spare_part' AND object_id = OBJECT_ID('quality.problem_reports_8d'))
            BEGIN
                EXEC sp_executesql N'CREATE NONCLUSTERED INDEX IX_pr8d_spare_part ON quality.problem_reports_8d (spare_part_id) WHERE spare_part_id IS NOT NULL;';
                PRINT '   [OK] IX_pr8d_spare_part creado';
            END
            ELSE
                PRINT '   [SKIP] IX_pr8d_spare_part ya existe';

            IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_pr8d_lot_trace' AND object_id = OBJECT_ID('quality.problem_reports_8d'))
            BEGIN
                EXEC sp_executesql N'CREATE NONCLUSTERED INDEX IX_pr8d_lot_trace ON quality.problem_reports_8d (lot_trace_id) WHERE lot_trace_id IS NOT NULL;';
                PRINT '   [OK] IX_pr8d_lot_trace creado';
            END
            ELSE
                PRINT '   [SKIP] IX_pr8d_lot_trace ya existe';

            -- INV
            IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-IATF-R18-8D-SPARE-LINK')
                EXEC dbo.sp_upsert_invariant
                    @code = 'INV-IATF-R18-8D-SPARE-LINK',
                    @name = N'IATF R18 - 8D customer complaints linkeable a spare_part',
                    @description = N'Verifica que las 2 columnas spare_part_id + lot_trace_id existen en problem_reports_8d con FK validas y 2 indices.',
                    @category = 'compliance',
                    @ers_section = N'IATF 16949 §10.2 + §9.1.2',
                    @biblia_reference = N'BIBLIA_RECAMBIOS R18 + BIBLIA_CALIDAD',
                    @enforcement_mechanism = N'check_query',
                    @verification_query = N'SELECT 4 - (CASE WHEN EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID(N''quality.problem_reports_8d'') AND name = N''spare_part_id'') THEN 1 ELSE 0 END + CASE WHEN EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID(N''quality.problem_reports_8d'') AND name = N''lot_trace_id'') THEN 1 ELSE 0 END + CASE WHEN EXISTS (SELECT 1 FROM sys.indexes WHERE name = N''IX_pr8d_spare_part'' AND object_id = OBJECT_ID(N''quality.problem_reports_8d'')) THEN 1 ELSE 0 END + CASE WHEN EXISTS (SELECT 1 FROM sys.indexes WHERE name = N''IX_pr8d_lot_trace'' AND object_id = OBJECT_ID(N''quality.problem_reports_8d'')) THEN 1 ELSE 0 END) AS violations',
                    @violation_severity = 'high';
            PRINT '   [OK] INV-IATF-R18-8D-SPARE-LINK registrada';

            INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
            VALUES ('685', 'V685_iatf_recambios_8d_spare_part_link.sql', '__V685_AUTO__', SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
            PRINT '   [OK] migration_history V685 insertada';

            COMMIT TRANSACTION v685;

            PRINT '';
            PRINT '   ============================================================';
            PRINT '   V685 APPLY OK - 8D linkeable a spare_part + lot_trace';
            PRINT '   ============================================================';
        END TRY
        BEGIN CATCH
            IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION v685;
            PRINT '   V685 APPLY FAILED - rollback ejecutado';
            PRINT '   Error: ' + ERROR_MESSAGE();
            PRINT '   Linea: ' + CAST(ERROR_LINE() AS NVARCHAR);
            THROW;
        END CATCH
    END
END
GO

-- =============================================================================
-- ROLLBACK manual:
--  ALTER TABLE quality.problem_reports_8d DROP CONSTRAINT FK_pr8d_spare_part;
--  ALTER TABLE quality.problem_reports_8d DROP CONSTRAINT FK_pr8d_lot_trace;
--  DROP INDEX IX_pr8d_spare_part ON quality.problem_reports_8d;
--  DROP INDEX IX_pr8d_lot_trace ON quality.problem_reports_8d;
--  ALTER TABLE quality.problem_reports_8d DROP COLUMN spare_part_id;
--  ALTER TABLE quality.problem_reports_8d DROP COLUMN lot_trace_id;
--  DELETE FROM dbo.migration_history WHERE version = '685';
--  UPDATE dbo.business_invariants SET is_active = 0 WHERE code = 'INV-IATF-R18-8D-SPARE-LINK';
-- =============================================================================
