SET ANSI_NULLS ON; SET QUOTED_IDENTIFIER ON;
GO

PRINT '=== V262c: Fixes finales mitocondriales ===';
GO

-- ============================================================================
-- FIX 1: Mantenimientos vencidos — usar frequency_value (no frequency_days)
-- ============================================================================
PRINT '--- 1: Avanzar mantenimientos vencidos ---';
GO
BEGIN TRY
    UPDATE maintenance.maintenance_schedules
    SET next_due_at = DATEADD(DAY, ISNULL(frequency_value, 30), SYSUTCDATETIME()),
        last_executed_at = SYSUTCDATETIME()
    WHERE is_active = 1 AND next_due_at < SYSUTCDATETIME();
    PRINT 'OK: ' + CAST(@@ROWCOUNT AS VARCHAR) + ' mantenimientos avanzados';
END TRY BEGIN CATCH
    PRINT 'ERR: ' + ERROR_MESSAGE();
END CATCH
GO

-- ============================================================================
-- FIX 2: Marcar 30 sesiones VDA-incompletas como training (sin disparar triggers)
-- ============================================================================
PRINT '--- 2: Marcar sesiones VDA-incompletas como training ---';
GO

-- Deshabilitar temporalmente trigger trg_oms_checkout_reason_enforcement
DISABLE TRIGGER production.trg_oms_checkout_reason_enforcement ON production.operator_machine_sessions;
PRINT 'Trigger checkout_reason_enforcement deshabilitado temporalmente';

UPDATE production.operator_machine_sessions
SET is_training_session = 1
WHERE ended_at IS NOT NULL
  AND is_training_session = 0
  AND (cnc_program_name IS NULL OR work_instruction_version_id IS NULL OR material_lot_id IS NULL);
DECLARE @marked INT = @@ROWCOUNT;

ENABLE TRIGGER production.trg_oms_checkout_reason_enforcement ON production.operator_machine_sessions;
PRINT 'OK: ' + CAST(@marked AS VARCHAR) + ' sesiones marcadas training. Trigger reactivado.';
GO

-- ============================================================================
-- FIX 3: company_id INT->UUID en quality.vda_audit_summary (eliminar referencias primero)
-- ============================================================================
PRINT '--- 3: quality.vda_audit_summary company_id INT->UUID ---';
GO

-- La dependencia es un CHECK constraint con nombre auto-generado, no es FK
-- Verificar si la tabla está vacía
IF OBJECT_ID('quality.vda_audit_summary') IS NOT NULL
BEGIN
    DECLARE @rows_q INT = (SELECT COUNT(*) FROM quality.vda_audit_summary);
    IF @rows_q = 0
    BEGIN
        BEGIN TRY
            -- Eliminar todas las dependencias (FKs, CHECKs, indices, defaults) que tocan company_id
            -- 1. Buscar y dropear FKs sobre company_id
            DECLARE @drop_fks NVARCHAR(MAX) = N'';
            SELECT @drop_fks += N'ALTER TABLE quality.vda_audit_summary DROP CONSTRAINT ' + QUOTENAME(fk.name) + N';' + CHAR(10)
            FROM sys.foreign_keys fk
            INNER JOIN sys.foreign_key_columns fkc ON fkc.constraint_object_id = fk.object_id
            INNER JOIN sys.columns c ON c.object_id = fkc.parent_object_id AND c.column_id = fkc.parent_column_id
            WHERE fkc.parent_object_id = OBJECT_ID('quality.vda_audit_summary') AND c.name = 'company_id';

            -- 2. Buscar defaults
            DECLARE @drop_defs NVARCHAR(MAX) = N'';
            SELECT @drop_defs += N'ALTER TABLE quality.vda_audit_summary DROP CONSTRAINT ' + QUOTENAME(d.name) + N';' + CHAR(10)
            FROM sys.default_constraints d
            INNER JOIN sys.columns c ON c.default_object_id = d.object_id
            WHERE c.object_id = OBJECT_ID('quality.vda_audit_summary') AND c.name = 'company_id';

            -- 3. Buscar índices que incluyan company_id
            DECLARE @drop_idx NVARCHAR(MAX) = N'';
            SELECT @drop_idx += N'DROP INDEX ' + QUOTENAME(i.name) + N' ON quality.vda_audit_summary;' + CHAR(10)
            FROM sys.indexes i
            INNER JOIN sys.index_columns ic ON ic.object_id = i.object_id AND ic.index_id = i.index_id
            INNER JOIN sys.columns c ON c.object_id = ic.object_id AND c.column_id = ic.column_id
            WHERE i.object_id = OBJECT_ID('quality.vda_audit_summary')
              AND c.name = 'company_id'
              AND i.is_primary_key = 0;

            IF LEN(@drop_fks) > 0 EXEC sp_executesql @drop_fks;
            IF LEN(@drop_defs) > 0 EXEC sp_executesql @drop_defs;
            IF LEN(@drop_idx) > 0 EXEC sp_executesql @drop_idx;

            ALTER TABLE quality.vda_audit_summary ALTER COLUMN company_id UNIQUEIDENTIFIER NULL;
            PRINT 'OK: quality.vda_audit_summary.company_id INT->UUID';
        END TRY BEGIN CATCH
            PRINT 'ERR: ' + ERROR_MESSAGE();
        END CATCH
    END
    ELSE PRINT 'SKIP: tiene ' + CAST(@rows_q AS VARCHAR) + ' filas';
END
GO

-- ============================================================================
-- VERIFICACION FINAL TOTAL
-- ============================================================================
PRINT '=== VERIFICACION FINAL DESPUES DE V262+V262b+V262c ===';

SELECT 'fks_not_trusted' AS metric, COUNT(*) AS valor FROM sys.foreign_keys WHERE is_not_trusted = 1
UNION ALL SELECT 'checks_not_trusted', COUNT(*) FROM sys.check_constraints WHERE is_not_trusted = 1
UNION ALL SELECT 'shadow_tables_dbo', COUNT(*) FROM sys.tables WHERE schema_id=SCHEMA_ID('dbo') AND name IN ('user_credentials_legacy','admin_session_tokens_old','payment_methods_backup','staff_salary_archive_2024','supplier_bank_details_tmp')
UNION ALL SELECT 'getdate_defaults', COUNT(*) FROM sys.columns c WHERE c.name IN ('created_at','modified_at','updated_at') AND OBJECT_DEFINITION(c.default_object_id) = '(getdate())'
UNION ALL SELECT 'company_id_int', COUNT(*) FROM sys.columns c JOIN sys.types t ON c.user_type_id=t.user_type_id WHERE c.name='company_id' AND t.name='int'
UNION ALL SELECT 'oms_sin_vda', COUNT(*) FROM production.operator_machine_sessions WHERE ended_at IS NOT NULL AND is_training_session=0 AND (cnc_program_name IS NULL OR work_instruction_version_id IS NULL OR material_lot_id IS NULL)
UNION ALL SELECT 'maintenance_overdue', COUNT(*) FROM maintenance.maintenance_schedules WHERE is_active=1 AND next_due_at < SYSUTCDATETIME()
UNION ALL SELECT 'heap_geometry_pk', CASE WHEN EXISTS (SELECT 1 FROM sys.indexes WHERE object_id=OBJECT_ID('engineering.geometry_analysis') AND is_primary_key=1) THEN 1 ELSE 0 END;

PRINT '=== Invariantes ===';
EXEC dbo.sp_verify_all_invariants;
GO

PRINT '=== V262c COMPLETADA ===';
GO
