-- ============================================================
-- V725 - TRIGGER enforcement mdct_code_v64 + INV-MDCT-V64-COMPLIANCE
-- Ref spec: MDCT v6.4 section 4.2.6 (formato canonico grabado fisico)
--           MDCT v6.4 section 4.3.1  (rangos posicion numerica)
--
-- Acciones:
--   1. TRIGGER AFTER INSERT,UPDATE en maintenance.spare_part_inventory
--      TR_spi_validate_mdct_v64: rechaza si mdct_code_v64 no es NULL
--      y no supera dbo.fn_validate_mdct_v64 (POS 4 digitos numericos).
--      NULL permitido para insert legacy/migration; post-backfill V724
--      cualquier nuevo INSERT sin mdct_code_v64 genera RAISERROR nivel 10 (WARNING).
--
--   2. TRIGGER AFTER INSERT,UPDATE en engineering.die_components
--      TR_dc_validate_mdct_v64: misma logica, protege la tabla de componentes.
--
--   3. INV-MDCT-V64-COMPLIANCE (nueva invariante medium):
--      Cuenta filas con mdct_code_v64 IS NULL en spare_part_inventory post-V724.
--      Debe ser 0 despues del backfill. Si > 0: estado FAIL (deuda tecnica activa).
--      Stored procedure sp_inv_mdct_v64_compliance para execution por workers.
--
-- Prerequisito: V724 aplicada + backfill 0 NULL
--
-- ESTADO : DRY-RUN (@apply = 0). NO APLICAR sin orden Director.
-- AUTOR  : Sonnet (Claude Code) 2026-06-04
-- PILAR  : Pilar 10 MDCT al 100%
-- PREV   : V724_backfill_mdct_v64.sql
-- NEXT   : (fin Pilar 10 BD; frontend wizard WizardMDCTCode.tsx pendiente)
-- ============================================================
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET NOCOUNT ON;
GO

PRINT '--- V725 trigger_inv_mdct_v64 --- DRY-RUN ---';
GO

DECLARE @apply BIT = 0;

-- Pre-validacion: V724 aplicada
DECLARE @v724_ok INT;
SELECT @v724_ok = COUNT(1) FROM dbo.migration_history WHERE version = '724';

-- Verificar columna mdct_code_v64 existe antes de contar NULLs
DECLARE @col_exists INT;
SELECT @col_exists = COUNT(1)
FROM sys.columns c
JOIN sys.tables t ON c.object_id = t.object_id
JOIN sys.schemas s ON t.schema_id = s.schema_id
WHERE s.name = 'maintenance' AND t.name = 'spare_part_inventory'
  AND c.name = 'mdct_code_v64';

-- Contar NULLs via sp_executesql (columna puede no existir si V723 no aplicada)
DECLARE @null_post INT = 0;
IF @col_exists = 1
    EXEC sp_executesql N'SELECT @n = COUNT(1) FROM maintenance.spare_part_inventory WHERE mdct_code_v64 IS NULL;', N'@n INT OUTPUT', @n = @null_post OUTPUT;

IF @v724_ok = 0
BEGIN
    PRINT '[ERROR] V724 no aplicada en migration_history.';
    RAISERROR('V725-PRE: backfill V724 no confirmado', 16, 1);
END
ELSE
BEGIN
    IF @null_post > 0
        PRINT '[WARN] V724 aplicada pero ' + CAST(@null_post AS VARCHAR) + ' filas con mdct_code_v64 NULL. Trigger se activara, algunos INSERT podrian generar WARNING.';
    ELSE
        PRINT '[OK] Pre-validacion: V724 aplicada y 0 filas NULL en mdct_code_v64.';

    DECLARE @already INT;
    SELECT @already = COUNT(1) FROM dbo.migration_history WHERE version = '725';

    IF @already > 0
    BEGIN
        PRINT '[SKIP] V725 ya aplicada. Nada que hacer.';
    END
    ELSE
    BEGIN
        IF @apply = 0
        BEGIN
            PRINT '[DRY-RUN] Se crearia:';
            PRINT '[DRY-RUN]   TRIGGER maintenance.TR_spi_validate_mdct_v64 (AFTER INSERT,UPDATE)';
            PRINT '[DRY-RUN]   TRIGGER engineering.TR_dc_validate_mdct_v64  (AFTER INSERT,UPDATE)';
            PRINT '[DRY-RUN]   SP dbo.sp_inv_mdct_v64_compliance (INV-MDCT-V64-COMPLIANCE)';
            PRINT '[DRY-RUN] Logica trigger SPI:';
            PRINT '[DRY-RUN]   Si mdct_code_v64 NOT NULL y fn_validate_mdct_v64 = 0 -> RAISERROR nivel 16 (REJECT)';
            PRINT '[DRY-RUN]   Si mdct_code_v64 IS NULL en INSERT -> RAISERROR nivel 10 (WARNING, no rollback)';
            PRINT '[DRY-RUN] INV-MDCT-V64-COMPLIANCE (medium):';
            PRINT '[DRY-RUN]   SELECT COUNT(*) FROM maintenance.spare_part_inventory WHERE mdct_code_v64 IS NULL';
            PRINT '[DRY-RUN]   Esperado: 0 post-backfill V724';
            PRINT '[DRY-RUN] @apply=0: NO se ejecuta DDL.';
        END
        ELSE
        BEGIN
            BEGIN TRY
                BEGIN TRANSACTION tx_v725;

                -- 1. TRIGGER SPI (1 EXEC 1 LINEA - pitfall #2 memoria feedback_sql_server_redaccion_scripts_pitfalls)
                IF OBJECT_ID('maintenance.TR_spi_validate_mdct_v64', 'TR') IS NOT NULL
                    EXEC sp_executesql N'DROP TRIGGER maintenance.TR_spi_validate_mdct_v64;';

                EXEC sp_executesql N'CREATE TRIGGER maintenance.TR_spi_validate_mdct_v64 ON maintenance.spare_part_inventory AFTER INSERT, UPDATE AS BEGIN SET NOCOUNT ON; IF TRIGGER_NESTLEVEL(@@PROCID) > 1 RETURN; IF NOT EXISTS (SELECT 1 FROM inserted) RETURN; IF NOT (UPDATE(mdct_code_v64) OR NOT EXISTS (SELECT 1 FROM deleted)) RETURN; DECLARE @id UNIQUEIDENTIFIER, @code NVARCHAR(50); DECLARE c CURSOR LOCAL FAST_FORWARD FOR SELECT i.id, i.mdct_code_v64 FROM inserted i; OPEN c; FETCH NEXT FROM c INTO @id, @code; WHILE @@FETCH_STATUS = 0 BEGIN IF @code IS NULL BEGIN RAISERROR(N''TR_SPI_MDCT_V64: mdct_code_v64 NULL en id=%s. Rellenar antes de insertar (backfill V724 pendiente o campo obligatorio post-V724).'', 10, 1, @id) WITH NOWAIT; END ELSE IF dbo.fn_validate_mdct_v64(@code) = 0 BEGIN CLOSE c; DEALLOCATE c; RAISERROR(N''TR_SPI_MDCT_V64: mdct_code_v64 invalido ''%s'' en id=%s. Formato esperado: NNNN-TRQ-RR-LL (MDCT v6.4 sec 4.2.6).'', 16, 1, @code, @id); RETURN; END FETCH NEXT FROM c INTO @id, @code; END CLOSE c; DEALLOCATE c; END;';
                PRINT '[OK] TRIGGER maintenance.TR_spi_validate_mdct_v64 creado.';

                -- 2. TRIGGER die_components
                IF OBJECT_ID('engineering.TR_dc_validate_mdct_v64', 'TR') IS NOT NULL
                    EXEC sp_executesql N'DROP TRIGGER engineering.TR_dc_validate_mdct_v64;';

                EXEC sp_executesql N'CREATE TRIGGER engineering.TR_dc_validate_mdct_v64 ON engineering.die_components AFTER INSERT, UPDATE AS BEGIN SET NOCOUNT ON; IF TRIGGER_NESTLEVEL(@@PROCID) > 1 RETURN; IF NOT EXISTS (SELECT 1 FROM inserted) RETURN; IF NOT (UPDATE(mdct_code_v64) OR NOT EXISTS (SELECT 1 FROM deleted)) RETURN; DECLARE @id UNIQUEIDENTIFIER, @code NVARCHAR(50); DECLARE c CURSOR LOCAL FAST_FORWARD FOR SELECT i.id, i.mdct_code_v64 FROM inserted i; OPEN c; FETCH NEXT FROM c INTO @id, @code; WHILE @@FETCH_STATUS = 0 BEGIN IF @code IS NULL BEGIN RAISERROR(N''TR_DC_MDCT_V64: mdct_code_v64 NULL en id=%s. Campo obligatorio para componentes die (MDCT v6.4 sec 4.2.6).'', 10, 1, @id) WITH NOWAIT; END ELSE IF dbo.fn_validate_mdct_v64(@code) = 0 BEGIN CLOSE c; DEALLOCATE c; RAISERROR(N''TR_DC_MDCT_V64: mdct_code_v64 invalido ''%s'' en id=%s. Formato esperado: NNNN-TRQ-RR-LL (MDCT v6.4 sec 4.2.6).'', 16, 1, @code, @id); RETURN; END FETCH NEXT FROM c INTO @id, @code; END CLOSE c; DEALLOCATE c; END;';
                PRINT '[OK] TRIGGER engineering.TR_dc_validate_mdct_v64 creado.';

                -- 3. SP INV-MDCT-V64-COMPLIANCE
                IF OBJECT_ID('dbo.sp_inv_mdct_v64_compliance', 'P') IS NOT NULL
                    EXEC sp_executesql N'DROP PROCEDURE dbo.sp_inv_mdct_v64_compliance;';

                EXEC sp_executesql N'CREATE PROCEDURE dbo.sp_inv_mdct_v64_compliance AS BEGIN SET NOCOUNT ON; DECLARE @null_spi INT, @invalid_spi INT, @null_dc INT, @invalid_dc INT, @status VARCHAR(10); SELECT @null_spi    = COUNT(1) FROM maintenance.spare_part_inventory WHERE mdct_code_v64 IS NULL; SELECT @invalid_spi = COUNT(1) FROM maintenance.spare_part_inventory WHERE mdct_code_v64 IS NOT NULL AND dbo.fn_validate_mdct_v64(mdct_code_v64) = 0; SELECT @null_dc    = COUNT(1) FROM engineering.die_components WHERE mdct_code_v64 IS NULL; SELECT @invalid_dc = COUNT(1) FROM engineering.die_components WHERE mdct_code_v64 IS NOT NULL AND dbo.fn_validate_mdct_v64(mdct_code_v64) = 0; IF @null_spi = 0 AND @invalid_spi = 0 AND @invalid_dc = 0 SET @status = ''PASS''; ELSE SET @status = ''FAIL''; SELECT ''INV-MDCT-V64-COMPLIANCE'' AS invariant_code, @status AS status, @null_spi AS spi_null_count, @invalid_spi AS spi_invalid_count, @null_dc AS dc_null_count, @invalid_dc AS dc_invalid_count, ''medium'' AS severity, ''MDCT v6.4 sec 4.2.6: 0 NULL y 0 invalidos en mdct_code_v64 post-backfill V724'' AS descripcion; END;';
                PRINT '[OK] SP dbo.sp_inv_mdct_v64_compliance creado.';

                -- Smoke: ejecutar invariante inmediatamente
                EXEC dbo.sp_inv_mdct_v64_compliance;

                -- Registrar invariante en catalogo si existe tabla invariants
                IF OBJECT_ID('dbo.invariants', 'U') IS NOT NULL
                BEGIN
                    IF NOT EXISTS (SELECT 1 FROM dbo.invariants WHERE code = 'INV-MDCT-V64-COMPLIANCE')
                    BEGIN
                        INSERT INTO dbo.invariants (code, description, severity, is_active, created_at)
                        VALUES ('INV-MDCT-V64-COMPLIANCE',
                                'MDCT v6.4 sec 4.2.6: 0 NULL y 0 invalidos en mdct_code_v64 post-backfill V724',
                                'medium', 1, GETDATE());
                        PRINT '[OK] INV-MDCT-V64-COMPLIANCE registrada en dbo.invariants.';
                    END
                    ELSE
                        PRINT '[SKIP] INV-MDCT-V64-COMPLIANCE ya en dbo.invariants.';
                END
                ELSE
                    PRINT '[WARN] dbo.invariants no existe. INV no registrada en catalogo.';

                INSERT INTO dbo.migration_history
                    (version, script_name, checksum, applied_by, applied_at, success)
                VALUES
                    ('725', 'V725_trigger_inv_mdct_v64.sql', 'V725-TRIGGER-INV-MDCT-V64-PILAR10', SUSER_SNAME(), GETDATE(), 1);
                PRINT '[OK] V725 registrada en migration_history.';

                COMMIT TRANSACTION tx_v725;
                PRINT '[DONE] V725 aplicada con exito.';
            END TRY
            BEGIN CATCH
                IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION tx_v725;
                PRINT '[FAIL] V725 revertida. Error: ' + ERROR_MESSAGE();
                THROW;
            END CATCH
        END
    END
END
GO
