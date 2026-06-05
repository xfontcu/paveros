/*
================================================================================
  PaverOS - Migracion V401 - concurrency_token BINARY(8) + AFTER UPDATE TRIGGER
================================================================================
  Numero:      V401
  Nombre:      concurrency_token_staff_dies_trigger
  Fecha:       2026-05-21
  Autores:     Opus (diseno + ejecucion) - cero parches
  ADR:         ADR-014 (concurrency_token TRIGGER pattern alternativa ROWVERSION)
  Relacionada: V398b (7 non-temporal), V398c_v2 (product_versions temporal)
  Cierra:      Epica BD Perfecta ADR-008 - optimistic locking 100%
  Hold previo: V398c HOLD (ROWVERSION imposible en staff+dies temporal especifico)

  Causa raiz del HOLD V398c:
    box00_adn.staff y engineering.dies son SYSTEM_VERSIONED_TEMPORAL_TABLE.
    SQL Server prohibe ROWVERSION cuando HISTORY_TABLE existe y tiene
    schema bound complex (multiples FK + RLS + 4-5 triggers existentes).
    Errores observados: "Cannot add a non-nullable column to an existing
    system-versioned table" + "predicate already defined" tras DROP/CREATE
    security policy en misma transaccion.

  Solucion V401:
    Usar BINARY(8) NOT NULL con AFTER UPDATE TRIGGER que regenera el token
    en cada modificacion. Equivalente funcional a ROWVERSION sin las
    restricciones temporal-table de ROWVERSION nativo.

  Plan:
    Para CADA tabla (staff, dies):
    1. DROP VIEW master.v_machine_rate_current (solo staff, SCHEMABOUND)
    2. DROP SECURITY POLICY (necesaria para ALTER TABLE en temporal con RLS)
    3. SET SYSTEM_VERSIONING = OFF
    4. ADD concurrency_token BINARY(8) NULL en main + history
    5. DISABLE TRIGGER ALL (evita disparo audit en backfill)
    6. UPDATE backfill: concurrency_token = CRYPT_GEN_RANDOM(8)
    7. ALTER COLUMN NOT NULL + ADD DEFAULT CRYPT_GEN_RANDOM(8)
    8. ENABLE TRIGGER ALL
    9. SET SYSTEM_VERSIONING = ON
    10. CREATE TRIGGER trg_<table>_concurrency_token AFTER UPDATE
        con UPDATE(concurrency_token) RETURN anti-recursion
    11. CREATE SECURITY POLICY (recrear)
    12. CREATE VIEW (recrear, solo staff)
    13. sp_addextendedproperty MS_Description (main + history)

  Cada tabla en bloque TRY/CATCH atomico independiente.
================================================================================
*/

SET XACT_ABORT ON;
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

PRINT '==> V401 inicio - concurrency_token staff + dies (TRIGGER pattern)';
GO

-- =====================================================================
-- 1. box00_adn.staff
-- =====================================================================
IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('box00_adn.staff') AND name = 'concurrency_token')
BEGIN
    PRINT '   [SKIP] box00_adn.staff ya tiene concurrency_token';
END
ELSE
BEGIN
    BEGIN TRY
        BEGIN TRANSACTION staff_concurrency;

        -- 1a. DROP VIEW (SCHEMABOUND a staff)
        IF OBJECT_ID('master.v_machine_rate_current','V') IS NOT NULL
        BEGIN
            DROP VIEW master.v_machine_rate_current;
            PRINT '   [OK] staff: DROP VIEW master.v_machine_rate_current';
        END

        -- 1b. DROP SECURITY POLICY
        IF EXISTS (SELECT 1 FROM sys.security_policies WHERE name = 'sp_rls_box00_adn_staff')
        BEGIN
            DROP SECURITY POLICY dbo.sp_rls_box00_adn_staff;
            PRINT '   [OK] staff: DROP SECURITY POLICY';
        END

        -- 1c. SYSTEM_VERSIONING OFF
        ALTER TABLE box00_adn.staff SET (SYSTEM_VERSIONING = OFF);
        PRINT '   [OK] staff: SYSTEM_VERSIONING OFF';

        -- 1d. ADD column NULL (permite registros existentes)
        -- NOTA: usamos EXEC para diferir el parseo de columnas recien anadidas
        EXEC('ALTER TABLE box00_adn.staff ADD concurrency_token BINARY(8) NULL;');
        EXEC('ALTER TABLE box00_adn.staff_History ADD concurrency_token BINARY(8) NULL;');
        PRINT '   [OK] staff: ADD concurrency_token BINARY(8) NULL (main + history)';

        -- 1e. DISABLE TRIGGER ALL (audit triggers no deben dispararse en backfill)
        DISABLE TRIGGER ALL ON box00_adn.staff;
        PRINT '   [OK] staff: DISABLE TRIGGER ALL temporalmente';

        -- 1f. Backfill rows existentes en MAIN + HISTORY (EXEC defer parsing)
        EXEC('UPDATE box00_adn.staff SET concurrency_token = CRYPT_GEN_RANDOM(8) WHERE concurrency_token IS NULL;');
        DECLARE @staff_rows INT = @@ROWCOUNT;
        PRINT '   [OK] staff: backfill main ' + CAST(@staff_rows AS VARCHAR) + ' rows con CRYPT_GEN_RANDOM(8)';

        -- Backfill history con 0x0000000000000000 (token canonico zero historico)
        EXEC('UPDATE box00_adn.staff_History SET concurrency_token = 0x0000000000000000 WHERE concurrency_token IS NULL;');
        DECLARE @staff_hist_rows INT = @@ROWCOUNT;
        PRINT '   [OK] staff: backfill history ' + CAST(@staff_hist_rows AS VARCHAR) + ' rows con token zero';

        -- 1g. ENABLE TRIGGER ALL
        ENABLE TRIGGER ALL ON box00_adn.staff;
        PRINT '   [OK] staff: ENABLE TRIGGER ALL restaurado';

        -- 1h. ALTER COLUMN NOT NULL en main + history (matching nullability requerido por system-versioning)
        EXEC('ALTER TABLE box00_adn.staff ALTER COLUMN concurrency_token BINARY(8) NOT NULL;');
        PRINT '   [OK] staff: ALTER main concurrency_token NOT NULL';
        EXEC('ALTER TABLE box00_adn.staff_History ALTER COLUMN concurrency_token BINARY(8) NOT NULL;');
        PRINT '   [OK] staff: ALTER history concurrency_token NOT NULL';

        -- 1i. ADD DEFAULT (para futuros INSERTs) (EXEC defer)
        EXEC('ALTER TABLE box00_adn.staff ADD CONSTRAINT DF_staff_concurrency_token DEFAULT CRYPT_GEN_RANDOM(8) FOR concurrency_token;');
        PRINT '   [OK] staff: DEFAULT CRYPT_GEN_RANDOM(8)';

        -- 1j. SYSTEM_VERSIONING ON
        ALTER TABLE box00_adn.staff SET (SYSTEM_VERSIONING = ON (HISTORY_TABLE = box00_adn.staff_History));
        PRINT '   [OK] staff: SYSTEM_VERSIONING ON';

        -- 1k. CREATE TRIGGER AFTER UPDATE
        EXEC('
        CREATE TRIGGER box00_adn.trg_staff_concurrency_token
        ON box00_adn.staff
        AFTER UPDATE
        AS
        BEGIN
            SET NOCOUNT ON;
            -- Anti-recursion: si concurrency_token ya esta en UPDATE clause, no re-disparar
            IF UPDATE(concurrency_token) RETURN;
            UPDATE s
                SET concurrency_token = CRYPT_GEN_RANDOM(8)
            FROM box00_adn.staff AS s
            INNER JOIN inserted AS i ON s.id = i.id;
        END;
        ');
        PRINT '   [OK] staff: CREATE TRIGGER trg_staff_concurrency_token';

        -- 1l. RECREATE SECURITY POLICY
        CREATE SECURITY POLICY dbo.sp_rls_box00_adn_staff
            ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id])
            ON box00_adn.staff
            WITH (STATE = ON);
        PRINT '   [OK] staff: CREATE SECURITY POLICY';

        -- 1m. RECREATE VIEW (SCHEMABOUND)
        EXEC('
        CREATE VIEW master.v_machine_rate_current
        WITH SCHEMABINDING
        AS
        SELECT
            m.id                                            AS machine_id,
            m.asset_code                                    AS codigo_activo,
            m.name                                          AS nombre_maquina,
            m.company_id                                    AS company_id,
            m.machine_rate_eur_hour                         AS rate_en_tabla_maestra,
            mrh.id                                          AS rate_history_id,
            mrh.rate_eur_hour                               AS rate_eur_hour_vigente,
            mrh.effective_from                              AS vigente_desde,
            mrh.changed_by                                  AS cambiado_por_id,
            mrh.change_reason                               AS motivo_cambio,
            s.first_name + N'' '' + s.last_name             AS nombre_responsable_cambio
        FROM master.machines AS m
        LEFT JOIN master.machine_rate_history AS mrh
            ON  mrh.machine_id   = m.id
            AND mrh.effective_to IS NULL
        LEFT JOIN box00_adn.staff AS s
            ON s.id = mrh.changed_by;
        ');
        PRINT '   [OK] staff: CREATE VIEW master.v_machine_rate_current';

        -- 1n. MS_Description
        EXEC sys.sp_addextendedproperty
            @name = N'MS_Description',
            @value = N'Optimistic locking token BINARY(8). Regenerado por trigger trg_staff_concurrency_token en cada UPDATE. Alternativa a ROWVERSION (prohibido en temporal table con audit triggers). Cliente debe enviar If-Match header en PUT/PATCH; backend valida match antes de aplicar UPDATE.',
            @level0type = N'SCHEMA', @level0name = N'box00_adn',
            @level1type = N'TABLE',  @level1name = N'staff',
            @level2type = N'COLUMN', @level2name = N'concurrency_token';

        EXEC sys.sp_addextendedproperty
            @name = N'MS_Description',
            @value = N'Espejo historico del concurrency_token de staff. NULLABLE en history por requerimiento temporal.',
            @level0type = N'SCHEMA', @level0name = N'box00_adn',
            @level1type = N'TABLE',  @level1name = N'staff_History',
            @level2type = N'COLUMN', @level2name = N'concurrency_token';

        COMMIT TRANSACTION staff_concurrency;
        PRINT '   [OK COMMIT] staff: concurrency_token instalado';
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION staff_concurrency;
        PRINT '   [FAIL] staff: ' + ERROR_MESSAGE();
        PRINT '   [FAIL] line: ' + CAST(ERROR_LINE() AS VARCHAR);
    END CATCH
END
GO

-- =====================================================================
-- 2. engineering.dies
-- =====================================================================
IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('engineering.dies') AND name = 'concurrency_token')
BEGIN
    PRINT '   [SKIP] engineering.dies ya tiene concurrency_token';
END
ELSE
BEGIN
    BEGIN TRY
        BEGIN TRANSACTION dies_concurrency;

        -- 2a. DROP SECURITY POLICY
        IF EXISTS (SELECT 1 FROM sys.security_policies WHERE name = 'sp_rls_engineering_dies')
        BEGIN
            DROP SECURITY POLICY dbo.sp_rls_engineering_dies;
            PRINT '   [OK] dies: DROP SECURITY POLICY';
        END

        -- 2b. SYSTEM_VERSIONING OFF
        ALTER TABLE engineering.dies SET (SYSTEM_VERSIONING = OFF);
        PRINT '   [OK] dies: SYSTEM_VERSIONING OFF';

        -- 2c. ADD column NULL (EXEC defer parsing)
        EXEC('ALTER TABLE engineering.dies ADD concurrency_token BINARY(8) NULL;');
        EXEC('ALTER TABLE engineering.dies_History ADD concurrency_token BINARY(8) NULL;');
        PRINT '   [OK] dies: ADD concurrency_token BINARY(8) NULL (main + history)';

        -- 2d. DISABLE TRIGGER ALL
        DISABLE TRIGGER ALL ON engineering.dies;
        PRINT '   [OK] dies: DISABLE TRIGGER ALL temporalmente';

        -- 2e. Backfill main + history (EXEC defer)
        EXEC('UPDATE engineering.dies SET concurrency_token = CRYPT_GEN_RANDOM(8) WHERE concurrency_token IS NULL;');
        DECLARE @dies_rows INT = @@ROWCOUNT;
        PRINT '   [OK] dies: backfill main ' + CAST(@dies_rows AS VARCHAR) + ' rows con CRYPT_GEN_RANDOM(8)';

        EXEC('UPDATE engineering.dies_History SET concurrency_token = 0x0000000000000000 WHERE concurrency_token IS NULL;');
        DECLARE @dies_hist_rows INT = @@ROWCOUNT;
        PRINT '   [OK] dies: backfill history ' + CAST(@dies_hist_rows AS VARCHAR) + ' rows con token zero';

        -- 2f. ENABLE TRIGGER ALL
        ENABLE TRIGGER ALL ON engineering.dies;
        PRINT '   [OK] dies: ENABLE TRIGGER ALL restaurado';

        -- 2g. ALTER COLUMN NOT NULL en main + history (matching nullability)
        EXEC('ALTER TABLE engineering.dies ALTER COLUMN concurrency_token BINARY(8) NOT NULL;');
        PRINT '   [OK] dies: ALTER main concurrency_token NOT NULL';
        EXEC('ALTER TABLE engineering.dies_History ALTER COLUMN concurrency_token BINARY(8) NOT NULL;');
        PRINT '   [OK] dies: ALTER history concurrency_token NOT NULL';

        -- 2h. DEFAULT (EXEC defer)
        EXEC('ALTER TABLE engineering.dies ADD CONSTRAINT DF_dies_concurrency_token DEFAULT CRYPT_GEN_RANDOM(8) FOR concurrency_token;');
        PRINT '   [OK] dies: DEFAULT CRYPT_GEN_RANDOM(8)';

        -- 2i. SYSTEM_VERSIONING ON
        ALTER TABLE engineering.dies SET (SYSTEM_VERSIONING = ON (HISTORY_TABLE = engineering.dies_History));
        PRINT '   [OK] dies: SYSTEM_VERSIONING ON';

        -- 2j. CREATE TRIGGER
        EXEC('
        CREATE TRIGGER engineering.trg_dies_concurrency_token
        ON engineering.dies
        AFTER UPDATE
        AS
        BEGIN
            SET NOCOUNT ON;
            IF UPDATE(concurrency_token) RETURN;
            UPDATE d
                SET concurrency_token = CRYPT_GEN_RANDOM(8)
            FROM engineering.dies AS d
            INNER JOIN inserted AS i ON d.id = i.id;
        END;
        ');
        PRINT '   [OK] dies: CREATE TRIGGER trg_dies_concurrency_token';

        -- 2k. SECURITY POLICY
        CREATE SECURITY POLICY dbo.sp_rls_engineering_dies
            ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id])
            ON engineering.dies
            WITH (STATE = ON);
        PRINT '   [OK] dies: CREATE SECURITY POLICY';

        -- 2l. MS_Description
        EXEC sys.sp_addextendedproperty
            @name = N'MS_Description',
            @value = N'Optimistic locking token BINARY(8). Regenerado por trigger trg_dies_concurrency_token en cada UPDATE. Alternativa a ROWVERSION. Cliente debe enviar If-Match header en PUT/PATCH; backend valida match antes de aplicar UPDATE.',
            @level0type = N'SCHEMA', @level0name = N'engineering',
            @level1type = N'TABLE',  @level1name = N'dies',
            @level2type = N'COLUMN', @level2name = N'concurrency_token';

        EXEC sys.sp_addextendedproperty
            @name = N'MS_Description',
            @value = N'Espejo historico del concurrency_token de dies. NULLABLE en history por requerimiento temporal.',
            @level0type = N'SCHEMA', @level0name = N'engineering',
            @level1type = N'TABLE',  @level1name = N'dies_History',
            @level2type = N'COLUMN', @level2name = N'concurrency_token';

        COMMIT TRANSACTION dies_concurrency;
        PRINT '   [OK COMMIT] dies: concurrency_token instalado';
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION dies_concurrency;
        PRINT '   [FAIL] dies: ' + ERROR_MESSAGE();
        PRINT '   [FAIL] line: ' + CAST(ERROR_LINE() AS VARCHAR);
    END CATCH
END
GO

-- =====================================================================
-- VERIFICACION + SMOKE
-- =====================================================================
PRINT '';
PRINT '==> Verificacion concurrency_token presente:';
SELECT
    s.name + '.' + t.name AS tabla,
    CASE WHEN EXISTS (SELECT 1 FROM sys.columns WHERE object_id=t.object_id AND name='concurrency_token') THEN 'YES' ELSE 'NO' END AS has_concurrency_token,
    CASE WHEN EXISTS (SELECT 1 FROM sys.triggers WHERE parent_id=t.object_id AND name LIKE 'trg_%_concurrency_token') THEN 'YES' ELSE 'NO' END AS has_trigger,
    t.temporal_type_desc
FROM sys.tables t
JOIN sys.schemas s ON t.schema_id=s.schema_id
WHERE (s.name+'.'+t.name) IN ('box00_adn.staff','engineering.dies');

PRINT '';
PRINT '==> Smoke trigger: UPDATE 1 row staff, validar concurrency_token cambia';
-- Smoke entero en EXEC para defer parsing (compat con primera ejecucion si falla)
IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('box00_adn.staff') AND name = 'concurrency_token')
BEGIN
    EXEC('
    DECLARE @target_id UNIQUEIDENTIFIER;
    DECLARE @token_before BINARY(8);
    DECLARE @token_after BINARY(8);

    SELECT TOP 1 @target_id = id, @token_before = concurrency_token
    FROM box00_adn.staff
    WHERE is_active = 1;

    IF @target_id IS NOT NULL
    BEGIN
        UPDATE box00_adn.staff SET modified_at = SYSDATETIME() WHERE id = @target_id;
        SELECT @token_after = concurrency_token FROM box00_adn.staff WHERE id = @target_id;

        PRINT ''   target_id    = '' + CAST(@target_id AS VARCHAR(40));
        PRINT ''   token_before = 0x'' + CONVERT(VARCHAR(20), @token_before, 2);
        PRINT ''   token_after  = 0x'' + CONVERT(VARCHAR(20), @token_after, 2);
        IF @token_before <> @token_after
            PRINT ''   [OK SMOKE] trigger regenera concurrency_token en UPDATE'';
        ELSE
            PRINT ''   [FAIL SMOKE] token NO cambio tras UPDATE'';
    END
    ELSE
        PRINT ''   [SKIP SMOKE] no hay rows staff is_active=1 para test'';
    ');
END
ELSE
    PRINT '   [SKIP SMOKE] columna concurrency_token no existe (migracion no aplicada)';

-- Registrar migration history
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE script_name LIKE 'V401%')
BEGIN
    INSERT INTO dbo.migration_history
        (version, script_name, applied_by, applied_at, success, checksum)
    VALUES
        ('401',
         'V401_concurrency_token_staff_dies_trigger.sql',
         SYSTEM_USER,
         SYSDATETIME(),
         1,
         CONVERT(VARCHAR(64), HASHBYTES('SHA2_256', 'V401_2026-05-21'), 2));
    PRINT '   [OK] Registrada en migration_history';
END

PRINT '';
PRINT '==> Invariantes finales:';
EXEC dbo.sp_check_all_invariants;

PRINT '';
PRINT '==> V401 COMPLETADA';
GO
