-- ============================================================
-- V723 - ADD COLUMN mdct_code_v64 en spare_part_inventory y die_components
-- Ref spec: MDCT v6.4 section 4.2.6 (formato canonico grabado fisico)
--           MDCT v6.4 section 4.3.1  (rangos posicion numerica)
--
-- Acciones:
--   1. ADD COLUMN mdct_code_v64 NVARCHAR(50) NULL en maintenance.spare_part_inventory
--   2. ADD COLUMN mdct_code_v64 NVARCHAR(50) NULL en engineering.die_components
--   3. CHECK CONSTRAINT en cada tabla: acepta NULL (durante backfill V724)
--      o codigo valido segun dbo.fn_validate_mdct_v64 (POS 4 digitos numericos)
--
-- Columna NUEVA (no reemplaza v64_code): decision Director 2026-06-04.
-- La columna v64_code se preserva para historial y compatibilidad backward.
-- NULL permitido durante fase backfill (V724). Post-V724 debe ser 0 NULL.
--
-- Prerequisito: V722 (dbo.fn_validate_mdct_v64 existente)
--
-- ESTADO : DRY-RUN (@apply = 0). NO APLICAR sin orden Director.
-- AUTOR  : Sonnet (Claude Code) 2026-06-04
-- PILAR  : Pilar 10 MDCT al 100%
-- PREV   : V722_fn_validate_mdct_v64.sql
-- NEXT   : V724_backfill_mdct_v64.sql
-- ============================================================
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET NOCOUNT ON;
GO

PRINT '--- V723 add_mdct_code_v64_column --- DRY-RUN ---';
GO

DECLARE @apply BIT = 0;

-- Pre-validacion: V722 aplicada
DECLARE @v722_ok INT;
SELECT @v722_ok = COUNT(1) FROM dbo.migration_history WHERE version = '722';

DECLARE @fn_ok INT;
SELECT @fn_ok = OBJECT_ID('dbo.fn_validate_mdct_v64', 'FN');

IF @v722_ok = 0
BEGIN
    PRINT '[ERROR] V722 no aplicada en migration_history.';
    RAISERROR('V723-PRE: fn_validate_mdct_v64 no existe (V722 no aplicada)', 16, 1);
END
ELSE IF @fn_ok IS NULL
BEGIN
    PRINT '[ERROR] dbo.fn_validate_mdct_v64 no existe en BD (aunque V722 en history).';
    RAISERROR('V723-PRE: fn_validate_mdct_v64 ausente', 16, 1);
END
ELSE
BEGIN
    PRINT '[OK] Pre-validacion: V722 aplicada y fn_validate_mdct_v64 presente.';

    DECLARE @already INT;
    SELECT @already = COUNT(1) FROM dbo.migration_history WHERE version = '723';

    IF @already > 0
    BEGIN
        PRINT '[SKIP] V723 ya aplicada. Nada que hacer.';
    END
    ELSE
    BEGIN
        IF @apply = 0
        BEGIN
            PRINT '[DRY-RUN] Se ejecutaria:';
            PRINT '[DRY-RUN]   ALTER TABLE maintenance.spare_part_inventory ADD mdct_code_v64 NVARCHAR(50) NULL';
            PRINT '[DRY-RUN]   ALTER TABLE maintenance.spare_part_inventory ADD CONSTRAINT chk_spi_mdct_code_v64 CHECK (mdct_code_v64 IS NULL OR dbo.fn_validate_mdct_v64(mdct_code_v64) = 1)';
            PRINT '[DRY-RUN]   ALTER TABLE engineering.die_components ADD mdct_code_v64 NVARCHAR(50) NULL';
            PRINT '[DRY-RUN]   ALTER TABLE engineering.die_components ADD CONSTRAINT chk_dc_mdct_code_v64 CHECK (mdct_code_v64 IS NULL OR dbo.fn_validate_mdct_v64(mdct_code_v64) = 1)';
            PRINT '[DRY-RUN] Columna nueva: NO reemplaza v64_code existente (decision Director 2026-06-04)';
            PRINT '[DRY-RUN] NULL permitido durante backfill V724. Post-V724: 0 NULL esperado.';
            PRINT '[DRY-RUN] @apply=0: NO se ejecuta DDL.';
        END
        ELSE
        BEGIN
            BEGIN TRY
                BEGIN TRANSACTION tx_v723;

                -- 1. spare_part_inventory: ADD COLUMN
                IF NOT EXISTS (
                    SELECT 1 FROM sys.columns c
                    JOIN sys.tables t ON c.object_id = t.object_id
                    JOIN sys.schemas s ON t.schema_id = s.schema_id
                    WHERE s.name = 'maintenance' AND t.name = 'spare_part_inventory'
                      AND c.name = 'mdct_code_v64'
                )
                BEGIN
                    ALTER TABLE maintenance.spare_part_inventory
                        ADD mdct_code_v64 NVARCHAR(50) NULL;
                    PRINT '[OK] maintenance.spare_part_inventory.mdct_code_v64 agregada.';
                END
                ELSE
                    PRINT '[SKIP] maintenance.spare_part_inventory.mdct_code_v64 ya existe.';

                -- 2. spare_part_inventory: CHECK CONSTRAINT (1 EXEC 1 LINEA - pitfall #2)
                IF NOT EXISTS (
                    SELECT 1 FROM sys.check_constraints cc
                    JOIN sys.tables t ON cc.parent_object_id = t.object_id
                    JOIN sys.schemas s ON t.schema_id = s.schema_id
                    WHERE s.name = 'maintenance' AND t.name = 'spare_part_inventory'
                      AND cc.name = 'chk_spi_mdct_code_v64'
                )
                BEGIN
                    EXEC sp_executesql N'ALTER TABLE maintenance.spare_part_inventory ADD CONSTRAINT chk_spi_mdct_code_v64 CHECK (mdct_code_v64 IS NULL OR dbo.fn_validate_mdct_v64(mdct_code_v64) = 1);';
                    PRINT '[OK] chk_spi_mdct_code_v64 creado.';
                END
                ELSE
                    PRINT '[SKIP] chk_spi_mdct_code_v64 ya existe.';

                -- 3. die_components: ADD COLUMN
                IF NOT EXISTS (
                    SELECT 1 FROM sys.columns c
                    JOIN sys.tables t ON c.object_id = t.object_id
                    JOIN sys.schemas s ON t.schema_id = s.schema_id
                    WHERE s.name = 'engineering' AND t.name = 'die_components'
                      AND c.name = 'mdct_code_v64'
                )
                BEGIN
                    ALTER TABLE engineering.die_components
                        ADD mdct_code_v64 NVARCHAR(50) NULL;
                    PRINT '[OK] engineering.die_components.mdct_code_v64 agregada.';
                END
                ELSE
                    PRINT '[SKIP] engineering.die_components.mdct_code_v64 ya existe.';

                -- 4. die_components: CHECK CONSTRAINT (1 EXEC 1 LINEA - pitfall #2)
                IF NOT EXISTS (
                    SELECT 1 FROM sys.check_constraints cc
                    JOIN sys.tables t ON cc.parent_object_id = t.object_id
                    JOIN sys.schemas s ON t.schema_id = s.schema_id
                    WHERE s.name = 'engineering' AND t.name = 'die_components'
                      AND cc.name = 'chk_dc_mdct_code_v64'
                )
                BEGIN
                    EXEC sp_executesql N'ALTER TABLE engineering.die_components ADD CONSTRAINT chk_dc_mdct_code_v64 CHECK (mdct_code_v64 IS NULL OR dbo.fn_validate_mdct_v64(mdct_code_v64) = 1);';
                    PRINT '[OK] chk_dc_mdct_code_v64 creado.';
                END
                ELSE
                    PRINT '[SKIP] chk_dc_mdct_code_v64 ya existe.';

                -- Verificar is_not_trusted = 0 (no uso WITH NOCHECK, constraint trusted por defecto)
                DECLARE @untrusted INT;
                SELECT @untrusted = COUNT(1)
                FROM sys.check_constraints cc
                JOIN sys.tables t ON cc.parent_object_id = t.object_id
                JOIN sys.schemas s ON t.schema_id = s.schema_id
                WHERE cc.name IN ('chk_spi_mdct_code_v64', 'chk_dc_mdct_code_v64')
                  AND cc.is_not_trusted = 1;
                IF @untrusted > 0
                    PRINT '[WARN] ' + CAST(@untrusted AS VARCHAR) + ' constraint(s) is_not_trusted=1. Ejecutar WITH CHECK CHECK CONSTRAINT.';
                ELSE
                    PRINT '[OK] Constraints trusted.';

                INSERT INTO dbo.migration_history
                    (version, script_name, checksum, applied_by, applied_at, success)
                VALUES
                    ('723', 'V723_add_mdct_code_v64_column.sql', 'V723-ADD-MDCT-COL-SPI-DC-PILAR10', SUSER_SNAME(), GETDATE(), 1);
                PRINT '[OK] V723 registrada en migration_history.';

                COMMIT TRANSACTION tx_v723;
                PRINT '[DONE] V723 aplicada con exito.';
            END TRY
            BEGIN CATCH
                IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION tx_v723;
                PRINT '[FAIL] V723 revertida. Error: ' + ERROR_MESSAGE();
                THROW;
            END CATCH
        END
    END
END
GO
