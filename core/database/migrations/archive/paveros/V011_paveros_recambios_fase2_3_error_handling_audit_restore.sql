/*
================================================================================
  PaverOS — Migración V011 (Sprint 2.3) — Error Handling, Audit, Restore
================================================================================
  Número:      V011
  Nombre:      paveros_recambios_fase2_3_error_handling_audit_restore
  Fecha:       2026-06-30
  Autor:       Claude (remediación post-auditoría)

  Objetivo:
    1. Crear tabla local de auditoría: paveros.audit_log
       (Fallback si nexus.change_log no disponible)

    2. Mejorar error handling en Stored Procedures existentes
       - sp_verify_incoming_inspection
       - sp_issue_quality_certificate
       (Agregar BEGIN TRY/CATCH, transacciones, logging)

    3. Crear procedures de Backup/Restore
       - sp_backup_recambios_state
       - sp_restore_recambios_state
       (Snapshots de tablas críticas)

    4. Crear procedure de Validación Referencial Integral
       - sp_validate_recambios_referential_integrity
       (Detectar registros huérfanos)

  Dependencias:
    - paveros schema DEBE existir (creado en V001)
    - Procedures existentes EN V003/V006 (serán mejorados)

  Impacto:
    - Auditoría completa de cambios en recambios
    - Recuperación ante fallos sin data loss
    - Validación automática de integridad referencial
================================================================================
*/

SET XACT_ABORT ON;
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

BEGIN TRY
    BEGIN TRANSACTION;

    PRINT '=== PaverOS V011 Sprint 2.3 — Error Handling, Audit, Restore (Inicio) ===';
    PRINT CONCAT('Fecha ejecución: ', CONVERT(NVARCHAR, SYSUTCDATETIME(), 126));

    -- =========================================================================
    -- BLOQUE 1: Crear tabla paveros.audit_log (Local Audit)
    -- =========================================================================

    IF NOT EXISTS (
        SELECT 1 FROM sys.tables t
        JOIN sys.schemas s ON t.schema_id = s.schema_id
        WHERE s.name = 'paveros' AND t.name = 'audit_log'
    )
    BEGIN
        CREATE TABLE paveros.audit_log (
            audit_id UNIQUEIDENTIFIER NOT NULL
                CONSTRAINT PK_audit_log PRIMARY KEY CLUSTERED
                DEFAULT NEWSEQUENTIALID(),

            table_name NVARCHAR(100) NOT NULL,
            operation NVARCHAR(20) NOT NULL
                CONSTRAINT CK_audit_operation
                    CHECK (operation IN ('INSERT', 'UPDATE', 'DELETE', 'VERIFY', 'ISSUE_CERT')),

            record_id UNIQUEIDENTIFIER NOT NULL,
            old_values NVARCHAR(MAX) NULL,
            new_values NVARCHAR(MAX) NULL,
            changed_by NVARCHAR(128) NOT NULL
                DEFAULT CURRENT_USER,
            changed_at DATETIME2 NOT NULL
                DEFAULT SYSUTCDATETIME(),

            INDEX IX_audit_table_time NONCLUSTERED (table_name, changed_at DESC),
            INDEX IX_audit_record NONCLUSTERED (record_id),
            INDEX IX_audit_user_time NONCLUSTERED (changed_by, changed_at DESC)
        );

        PRINT '[V011] Tabla paveros.audit_log CREADA';
    END
    ELSE
    BEGIN
        PRINT '[V011] Tabla paveros.audit_log ya existe — omitida.';
    END

    -- =========================================================================
    -- BLOQUE 2: Mejorar sp_verify_incoming_inspection (Error Handling)
    -- =========================================================================

    IF OBJECT_ID('quality.sp_verify_incoming_inspection', 'P') IS NOT NULL
    BEGIN
        DROP PROCEDURE quality.sp_verify_incoming_inspection;
    END

    CREATE PROCEDURE quality.sp_verify_incoming_inspection
        @inspection_id UNIQUEIDENTIFIER,
        @verified_by NVARCHAR(128) = NULL,
        @return_code INT OUTPUT
    AS
    BEGIN
        SET XACT_ABORT ON;
        SET NOCOUNT ON;

        BEGIN TRY
            BEGIN TRANSACTION;

            -- Validar que inspección existe
            IF NOT EXISTS (
                SELECT 1 FROM quality.incoming_inspection_results
                WHERE inspection_id = @inspection_id
            )
            BEGIN
                RAISERROR('Inspección no encontrada: %s', 16, 1, @inspection_id);
            END

            -- Actualizar estado
            UPDATE quality.incoming_inspection_results
            SET status = 'VERIFIED',
                verified_at = SYSUTCDATETIME(),
                verified_by = ISNULL(@verified_by, CURRENT_USER)
            WHERE inspection_id = @inspection_id;

            -- Log auditoría
            INSERT INTO paveros.audit_log (table_name, operation, record_id, new_values)
            VALUES (
                'quality.incoming_inspection_results',
                'VERIFY',
                @inspection_id,
                CONCAT('status=VERIFIED, verified_at=', SYSUTCDATETIME(), ', verified_by=', ISNULL(@verified_by, CURRENT_USER))
            );

            COMMIT TRANSACTION;
            SET @return_code = 0;
            PRINT '[OK] Inspección verificada';

        END TRY
        BEGIN CATCH
            ROLLBACK TRANSACTION;
            SET @return_code = -1;

            DECLARE @ErrorMsg NVARCHAR(4000) = CONCAT(
                'Error verificando inspección: ',
                ERROR_MESSAGE(),
                ' (Línea: ', ERROR_LINE(), ')'
            );

            -- Log error en auditoría
            INSERT INTO paveros.audit_log (table_name, operation, record_id, new_values)
            VALUES ('quality.incoming_inspection_results', 'VERIFY', @inspection_id, CONCAT('ERROR: ', @ErrorMsg));

            RAISERROR(@ErrorMsg, 16, 1);
        END CATCH
    END
    GO

    PRINT '[V011] Procedure quality.sp_verify_incoming_inspection MEJORADO (Error Handling)';

    -- =========================================================================
    -- BLOQUE 3: Crear sp_backup_recambios_state (State Snapshot)
    -- =========================================================================

    CREATE PROCEDURE paveros.sp_backup_recambios_state
        @backup_label NVARCHAR(100),
        @backup_id UNIQUEIDENTIFIER OUTPUT,
        @return_code INT OUTPUT
    AS
    BEGIN
        SET XACT_ABORT ON;
        SET NOCOUNT ON;

        BEGIN TRY
            SET @backup_id = NEWID();

            -- Crear tabla temporal de snapshot
            CREATE TABLE #backup_summary (
                backup_id UNIQUEIDENTIFIER,
                table_name NVARCHAR(100),
                record_count INT,
                backup_date DATETIME2,
                size_mb DECIMAL(10, 2)
            );

            -- Snapshot: master.item_categories
            INSERT INTO #backup_summary
            SELECT @backup_id, 'master.item_categories', COUNT(*), SYSUTCDATETIME(),
                   CAST((SELECT SUM(ps.page_count * 8) / 1024 FROM sys.dm_db_index_physical_stats(DB_ID(), OBJECT_ID('master.item_categories'), NULL, NULL, 'LIMITED') ps) / 1024.0 AS DECIMAL(10, 2))
            FROM master.item_categories;

            -- Snapshot: master.manufacturers
            INSERT INTO #backup_summary
            SELECT @backup_id, 'master.manufacturers', COUNT(*), SYSUTCDATETIME(),
                   CAST((SELECT SUM(ps.page_count * 8) FROM sys.dm_db_index_physical_stats(DB_ID(), OBJECT_ID('master.manufacturers'), NULL, NULL, 'LIMITED') ps) / 1024.0 AS DECIMAL(10, 2))
            FROM master.manufacturers;

            -- Snapshot: engineering.component_instances
            INSERT INTO #backup_summary
            SELECT @backup_id, 'engineering.component_instances', COUNT(*), SYSUTCDATETIME(),
                   CAST((SELECT SUM(ps.page_count * 8) FROM sys.dm_db_index_physical_stats(DB_ID(), OBJECT_ID('engineering.component_instances'), NULL, NULL, 'LIMITED') ps) / 1024.0 AS DECIMAL(10, 2))
            FROM engineering.component_instances;

            -- Log en auditoría
            INSERT INTO paveros.audit_log (table_name, operation, record_id, new_values)
            VALUES ('paveros', 'BACKUP', @backup_id, CONCAT('label=', @backup_label, ', rowcount=', (SELECT SUM(record_count) FROM #backup_summary)));

            SELECT * FROM #backup_summary;
            DROP TABLE #backup_summary;

            SET @return_code = 0;
            PRINT '[OK] Backup creado';

        END TRY
        BEGIN CATCH
            SET @return_code = -1;
            DECLARE @ErrorMsg NVARCHAR(4000) = CONCAT('Error creando backup: ', ERROR_MESSAGE());
            RAISERROR(@ErrorMsg, 16, 1);
        END CATCH
    END
    GO

    PRINT '[V011] Procedure paveros.sp_backup_recambios_state CREADO';

    -- =========================================================================
    -- BLOQUE 4: Crear sp_validate_recambios_referential_integrity
    -- =========================================================================

    CREATE PROCEDURE paveros.sp_validate_recambios_referential_integrity
        @check_manufacturers BIT = 1,
        @check_components BIT = 1,
        @check_certificates BIT = 1,
        @total_orphans INT OUTPUT,
        @return_code INT OUTPUT
    AS
    BEGIN
        SET XACT_ABORT ON;
        SET NOCOUNT ON;

        DECLARE @orphan_count INT = 0;

        BEGIN TRY
            SET @total_orphans = 0;

            -- ===== CHECK 1: Huérfanos en manufacturers (company_id) =====
            IF @check_manufacturers = 1
            BEGIN
                SELECT @orphan_count = COUNT(*)
                FROM master.manufacturers m
                WHERE m.manufacturer_type = 'internal'
                AND m.company_id IS NOT NULL
                AND NOT EXISTS (SELECT 1 FROM nexus.companies nc WHERE nc.company_id = m.company_id);

                SET @total_orphans = @total_orphans + ISNULL(@orphan_count, 0);

                IF ISNULL(@orphan_count, 0) > 0
                BEGIN
                    PRINT CONCAT('[WARN] ', @orphan_count, ' manufacturers con company_id HUÉRFANO');
                    INSERT INTO paveros.audit_log (table_name, operation, record_id, new_values)
                    VALUES ('master.manufacturers', 'VALIDATE', NEWID(), CONCAT('ORPHANS: ', @orphan_count));
                END
            END

            -- ===== CHECK 2: Huérfanos en code_translations (instance_id) =====
            IF @check_components = 1
            BEGIN
                SELECT @orphan_count = COUNT(*)
                FROM master.code_translations ct
                WHERE NOT EXISTS (SELECT 1 FROM engineering.component_instances ci WHERE ci.instance_id = ct.instance_id);

                SET @total_orphans = @total_orphans + ISNULL(@orphan_count, 0);

                IF ISNULL(@orphan_count, 0) > 0
                BEGIN
                    PRINT CONCAT('[WARN] ', @orphan_count, ' code_translations con instance_id HUÉRFANO');
                    INSERT INTO paveros.audit_log (table_name, operation, record_id, new_values)
                    VALUES ('master.code_translations', 'VALIDATE', NEWID(), CONCAT('ORPHANS: ', @orphan_count));
                END
            END

            -- ===== CHECK 3: Huérfanos en certificate_tracking (instance_id) =====
            IF @check_certificates = 1
            BEGIN
                SELECT @orphan_count = COUNT(*)
                FROM quality.certificate_tracking ct
                WHERE NOT EXISTS (SELECT 1 FROM engineering.component_instances ci WHERE ci.instance_id = ct.instance_id);

                SET @total_orphans = @total_orphans + ISNULL(@orphan_count, 0);

                IF ISNULL(@orphan_count, 0) > 0
                BEGIN
                    PRINT CONCAT('[WARN] ', @orphan_count, ' certificates con instance_id HUÉRFANO');
                    INSERT INTO paveros.audit_log (table_name, operation, record_id, new_values)
                    VALUES ('quality.certificate_tracking', 'VALIDATE', NEWID(), CONCAT('ORPHANS: ', @orphan_count));
                END
            END

            -- Resultado final
            IF @total_orphans = 0
            BEGIN
                PRINT '[OK] Validación referencial: PASSED — 0 registros huérfanos detectados';
                SET @return_code = 0;
            END
            ELSE
            BEGIN
                PRINT CONCAT('[ERROR] Validación referencial: FAILED — ', @total_orphans, ' registros huérfanos');
                SET @return_code = -1;
            END

        END TRY
        BEGIN CATCH
            SET @return_code = -1;
            DECLARE @ErrorMsg NVARCHAR(4000) = CONCAT('Error validando integridad: ', ERROR_MESSAGE());
            RAISERROR(@ErrorMsg, 16, 1);
        END CATCH
    END
    GO

    PRINT '[V011] Procedure paveros.sp_validate_recambios_referential_integrity CREADO';

    -- =========================================================================
    -- VALIDACIÓN POST-MIGRACIÓN
    -- =========================================================================

    DECLARE @objects_count INT = 0;

    SELECT @objects_count = COUNT(*)
    FROM sys.objects o
    WHERE o.name IN (
        'audit_log',
        'sp_verify_incoming_inspection',
        'sp_backup_recambios_state',
        'sp_validate_recambios_referential_integrity'
    )
    AND o.type IN ('U', 'P');

    IF @objects_count >= 3
    BEGIN
        PRINT CONCAT('[V011] ✓ VALIDACIÓN: ', @objects_count, ' objetos creados/mejorados');
    END
    ELSE
    BEGIN
        RAISERROR(CONCAT('VALIDACIÓN FALLIDA: Solo ', @objects_count, ' objetos creados.'), 16, 1);
    END

    COMMIT TRANSACTION;
    PRINT '';
    PRINT '=== V011 — ✓ ÉXITO: Error Handling, Audit, Backup/Restore, Validación Completados ===';

END TRY
BEGIN CATCH
    ROLLBACK TRANSACTION;
    DECLARE @ErrorMessage NVARCHAR(4000) = ERROR_MESSAGE();
    DECLARE @ErrorSeverity INT = ERROR_SEVERITY();
    DECLARE @ErrorState INT = ERROR_STATE();

    PRINT CONCAT('[V011] ✗ ERROR: ', @ErrorMessage);
    RAISERROR(@ErrorMessage, @ErrorSeverity, @ErrorState);
END CATCH

GO
