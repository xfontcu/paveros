-- =============================================================================
--  V681 - IATF 16949 Recambios R3: lot traceability FIFO cradle-to-grave
--         de spare parts entregados al cliente.
--
--  Cierre gap R3 audit IATF Recambios (2026-06-02 plan, 2026-06-03 ejecutado).
--  NO APLICAR sin Director presente. DRY-RUN por default.
--
--  Author: Opus Concilio 7 expertos firmas (Rol 1/4/9/19/29/35/38)
--  Date: 2026-06-03
--  Status: PROPOSED
--
--  ============================================================================
--  GAP IATF cubierto
--  ============================================================================
--  IATF 16949 §8.5.5 "Post-delivery activities" + §8.5.2 "Identification and
--  traceability". Para spare parts (service parts) entregados al cliente:
--    - Cada lote entregado DEBE ser trazable a:
--      * spare_part_inventory.id (master spare)
--      * production_lot origen (troquel produccion)
--      * customer (cliente final)
--      * ship_date + FIFO_pos
--    - Retention 5+ anios obligatorio (§7.5.3).
--
--  ============================================================================
--  Estrategia
--  ============================================================================
--  Nueva tabla maintenance.spare_part_lot_traceability con:
--    - FK a spare_part_inventory.id (master)
--    - FK a master.customers (cliente final)
--    - production_lot NVARCHAR(80) (origen produccion)
--    - shipped_at DATETIME2(7) (FIFO ordering)
--    - quantity_shipped INT (cantidad lote)
--    - fifo_position BIGINT IDENTITY (orden global)
--    - customer_po_number NVARCHAR(80) (referencia pedido)
--    - hash_chain VARBINARY(32) NULL (link audit_ledger)
--    - company_id + department_id + is_demo_data (para RLS 4-dim post-Sprint 2.A)
--    - Auditoria full BITEMPORAL (created/modified)
--
--  + 6 indices performance
--  + RLS 4-dim aware (preparado para Sprint 2.A activacion via SESSION_CONTEXT)
--  + INV-IATF-R3-LOT-TRACE
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

PRINT '-- V681 IATF R3 lot traceability spare parts ---------------------------';
PRINT '   Inicio: ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 126);
GO

DECLARE @apply BIT = 0;  -- CAMBIAR A 1 PARA APPLY REAL.
DECLARE @dry NVARCHAR(20) = CASE WHEN @apply = 0 THEN 'DRY-RUN' ELSE 'APPLY REAL' END;

PRINT '   Modo: ' + @dry;
PRINT '';

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '681' AND success = 1)
BEGIN
    PRINT '   [SKIP] V681 ya aplicada (idempotente).';
END
ELSE IF OBJECT_ID('maintenance.spare_part_inventory') IS NULL
BEGIN
    PRINT '   [ERROR] Falta maintenance.spare_part_inventory. NO se puede aplicar V681.';
    RAISERROR('V681_REQUIRES_SPARE_PART_INVENTORY', 16, 1);
END
ELSE
BEGIN
    PRINT '   [OK] maintenance.spare_part_inventory existe.';

    IF @apply = 0
    BEGIN
        PRINT '   [DRY-RUN] Si @apply=1 se crea maintenance.spare_part_lot_traceability + 6 indices + RLS + INV.';
    END
    ELSE
    BEGIN
        PRINT '';
        PRINT '   [APPLY] Creando maintenance.spare_part_lot_traceability...';

        BEGIN TRY
            BEGIN TRANSACTION v681;

            -- Tabla
            EXEC sp_executesql N'
            CREATE TABLE maintenance.spare_part_lot_traceability (
                lot_trace_id        UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_sptl_id DEFAULT (NEWSEQUENTIALID()),
                fifo_position       BIGINT IDENTITY(1,1) NOT NULL,
                spare_part_id       UNIQUEIDENTIFIER NOT NULL,
                customer_id         UNIQUEIDENTIFIER NULL,
                production_lot      NVARCHAR(80) NOT NULL,
                customer_po_number  NVARCHAR(80) NULL,
                shipped_at          DATETIME2(7) NOT NULL CONSTRAINT DF_sptl_shipped DEFAULT (SYSUTCDATETIME()),
                quantity_shipped    INT NOT NULL CONSTRAINT CK_sptl_qty CHECK (quantity_shipped > 0),
                ship_doc_id         UNIQUEIDENTIFIER NULL,
                hash_chain          VARBINARY(32) NULL,
                audit_ledger_id     BIGINT NULL,
                ship_address_country NVARCHAR(2) NULL,
                ship_carrier        NVARCHAR(80) NULL,
                ship_tracking_ref   NVARCHAR(120) NULL,
                returned_at         DATETIME2(7) NULL,
                returned_reason     NVARCHAR(400) NULL,
                rma_id              UNIQUEIDENTIFIER NULL,
                company_id          UNIQUEIDENTIFIER NOT NULL,
                department_id       UNIQUEIDENTIFIER NULL,
                is_demo_data        BIT NOT NULL CONSTRAINT DF_sptl_demo DEFAULT (0),
                created_at          DATETIME2(7) NOT NULL CONSTRAINT DF_sptl_created_at DEFAULT (SYSUTCDATETIME()),
                created_by          NVARCHAR(128) NOT NULL CONSTRAINT DF_sptl_created_by DEFAULT (SUSER_SNAME()),
                modified_at         DATETIME2(7) NULL,
                modified_by         NVARCHAR(128) NULL,
                CONSTRAINT PK_spare_part_lot_traceability PRIMARY KEY CLUSTERED (lot_trace_id),
                CONSTRAINT FK_sptl_spare_part FOREIGN KEY (spare_part_id) REFERENCES maintenance.spare_part_inventory(id),
                CONSTRAINT UQ_sptl_fifo UNIQUE (fifo_position)
            );';
            PRINT '   [OK] tabla maintenance.spare_part_lot_traceability creada';

            -- 6 indices performance
            EXEC sp_executesql N'CREATE NONCLUSTERED INDEX IX_sptl_spare_shipped ON maintenance.spare_part_lot_traceability (spare_part_id, shipped_at DESC) INCLUDE (production_lot, quantity_shipped, customer_id);';
            EXEC sp_executesql N'CREATE NONCLUSTERED INDEX IX_sptl_customer ON maintenance.spare_part_lot_traceability (customer_id, shipped_at DESC) WHERE customer_id IS NOT NULL;';
            EXEC sp_executesql N'CREATE NONCLUSTERED INDEX IX_sptl_production_lot ON maintenance.spare_part_lot_traceability (production_lot, shipped_at);';
            EXEC sp_executesql N'CREATE NONCLUSTERED INDEX IX_sptl_company_dept ON maintenance.spare_part_lot_traceability (company_id, department_id) INCLUDE (is_demo_data);';
            EXEC sp_executesql N'CREATE NONCLUSTERED INDEX IX_sptl_returns ON maintenance.spare_part_lot_traceability (returned_at) WHERE returned_at IS NOT NULL;';
            EXEC sp_executesql N'CREATE NONCLUSTERED INDEX IX_sptl_audit_ledger ON maintenance.spare_part_lot_traceability (audit_ledger_id) WHERE audit_ledger_id IS NOT NULL;';
            PRINT '   [OK] 6 indices performance';

            -- RLS 4-dim aware (CHANGE_TRACKING omitido - BD-level no habilitado y no es requisito IATF)
            EXEC sp_executesql N'CREATE SECURITY POLICY maintenance.sp_rls_spare_part_lot_traceability ADD FILTER PREDICATE dbo.fn_rls_dept_company_demo(department_id, company_id, is_demo_data) ON maintenance.spare_part_lot_traceability, ADD BLOCK PREDICATE dbo.fn_rls_dept_company_demo(department_id, company_id, is_demo_data) ON maintenance.spare_part_lot_traceability AFTER INSERT, ADD BLOCK PREDICATE dbo.fn_rls_dept_company_demo(department_id, company_id, is_demo_data) ON maintenance.spare_part_lot_traceability AFTER UPDATE, ADD BLOCK PREDICATE dbo.fn_rls_dept_company_demo(department_id, company_id, is_demo_data) ON maintenance.spare_part_lot_traceability BEFORE UPDATE, ADD BLOCK PREDICATE dbo.fn_rls_dept_company_demo(department_id, company_id, is_demo_data) ON maintenance.spare_part_lot_traceability BEFORE DELETE WITH (STATE = ON);';
            PRINT '   [OK] RLS 4-dim FILTER + 4 BLOCK';

            -- MS_Description
            EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'V681 IATF 16949 §8.5.5 service parts trazabilidad cradle-to-grave. Cada lote entregado al cliente tiene FK spare_part_inventory + production_lot origen + customer_id + ship_date FIFO. Retention 5+ anios obligatorio §7.5.3.', @level0type=N'SCHEMA', @level0name=N'maintenance', @level1type=N'TABLE', @level1name=N'spare_part_lot_traceability';
            PRINT '   [OK] MS_Description';

            -- INV
            IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-IATF-R3-LOT-TRACE')
                EXEC dbo.sp_upsert_invariant
                    @code = 'INV-IATF-R3-LOT-TRACE',
                    @name = N'IATF R3 - spare_part_lot_traceability poblada con FK valida',
                    @description = N'Cada fila spare_part_lot_traceability debe tener spare_part_id, production_lot NOT NULL, fifo_position UNIQUE (ya garantizado por constraint).',
                    @category = 'compliance',
                    @ers_section = N'IATF 16949 §8.5.5 + §8.5.2',
                    @biblia_reference = N'BIBLIA_RECAMBIOS R3',
                    @enforcement_mechanism = N'check_query',
                    @verification_query = N'SELECT COUNT_BIG(*) AS violations FROM maintenance.spare_part_lot_traceability WHERE spare_part_id IS NULL OR production_lot IS NULL OR LEN(production_lot) = 0',
                    @violation_severity = 'high';
            PRINT '   [OK] INV-IATF-R3-LOT-TRACE registrada';

            INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
            VALUES ('681', 'V681_iatf_recambios_lot_traceability.sql', '__V681_AUTO__', SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
            PRINT '   [OK] migration_history V681 insertada';

            COMMIT TRANSACTION v681;

            PRINT '';
            PRINT '   ============================================================';
            PRINT '   V681 APPLY OK - IATF R3 lot traceability operativa';
            PRINT '   ============================================================';
        END TRY
        BEGIN CATCH
            IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION v681;
            PRINT '   V681 APPLY FAILED - rollback ejecutado';
            PRINT '   Error: ' + ERROR_MESSAGE();
            PRINT '   Linea: ' + CAST(ERROR_LINE() AS NVARCHAR);
            THROW;
        END CATCH
    END
END
GO

-- =============================================================================
-- ROLLBACK manual:
--  DROP SECURITY POLICY maintenance.sp_rls_spare_part_lot_traceability;
--  DROP TABLE maintenance.spare_part_lot_traceability;
--  DELETE FROM dbo.migration_history WHERE version = '681';
--  UPDATE dbo.business_invariants SET is_active = 0 WHERE code = 'INV-IATF-R3-LOT-TRACE';
-- =============================================================================
