/*
================================================================================
  PaverOS - Migracion V392 - INV-IAM-UNIQ-DIR (endurecedor IAM)
================================================================================
  Numero:      V392
  Nombre:      inv_iam_unique_director
  Fecha:       2026-05-20
  Autores:     Opus + Concilio (CISO/Arquitecto BD) - hilo #15 autonomo
  ADR:         ADR-008 categoria F (endurecimiento) + ADR-009 (rol Director)

  Bug que previene:
    Que alguien (humano o IA) asigne ROL47 Director (L7) a un segundo staff
    sin pasar por revision Concilio + autorizacion Director. ADR-009 declara
    el rol "unico, irrepetible". Hasta ahora era convencion; este invariante
    lo vuelve enforce automatico.

  Que comprueba:
    EXACTAMENTE 1 staff con assignment activo donde role.security_level = 7.
    Violaciones = |count(staff L7 activos) - 1|.
    - 0 staff L7 activos -> 1 violacion (Director desapareceria)
    - 1 staff L7 activo  -> 0 violaciones (correcto)
    - 2 staff L7 activos -> 1 violacion (rol clonado)
    - N staff L7 activos -> |N-1| violaciones

  Cambios:
    1. INSERT en dbo.business_invariants codigo INV-IAM-UNIQ-DIR
    2. ALTER del SP dbo.sp_check_all_invariants anadiendo el bloque al final
       (antes de la sentencia SELECT/return final que devuelve @summary)
    3. Smoke: el invariante debe pasar (1 staff L7 = Director Xavier)

  Mini-dictamen Concilio:
    - CISO: barrera proactiva contra escalado de privilegios accidental
    - Arquitecto BD: embebido en SP (patron consistente con INV-021, INV-026)
    - DPO: complementa audit trail (ADR-009 + INV-016 hash chain)
================================================================================
*/

SET XACT_ABORT ON;
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

BEGIN TRY
    BEGIN TRANSACTION;

    PRINT '==> V392 inicio';

    -- 1. INSERT en business_invariants (idempotente)
    IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-IAM-UNIQ-DIR')
    BEGIN
        INSERT INTO dbo.business_invariants
            (code, name, description, category, ers_section, biblia_reference,
             enforcement_mechanism, verification_query, violation_severity,
             is_active, created_at)
        VALUES
            ('INV-IAM-UNIQ-DIR',
             N'Rol Director (L7) asignado a exactamente 1 staff',
             N'ADR-009 declara ROL47 Director (security_level=7) como rol unico e irrepetible. Solo el Director Xavier Fontcuberta (staff_id 006835F4-...) puede tenerlo. Asignar L7 a otro staff requiere nuevo ADR. Este invariante enforce automaticamente la regla: viola si #staff con L7 activo != 1.',
             'seguridad',
             N'§ADR-009',
             N'ADR-009 - Rol Director unico',
             N'dbo.sp_check_all_invariants',
             NULL,
             'critical',
             1,
             SYSDATETIME());
        PRINT '   [OK] INSERT business_invariants INV-IAM-UNIQ-DIR';
    END
    ELSE PRINT '   [SKIP] INV-IAM-UNIQ-DIR ya registrado';

    -- 2. Guardia: ROL47 debe existir antes de aplicar este invariante
    IF NOT EXISTS (SELECT 1 FROM dome_iam.roles WHERE role_code='ROL47' AND security_level=7 AND is_active=1)
    BEGIN
        RAISERROR('V392 ABORTADO: ROL47 Director L7 no existe o no activo. V387 debe estar aplicada antes.', 16, 1);
        RETURN;
    END
    PRINT '   [OK] Guardia: ROL47 Director L7 existe y activo';

    -- 3. Smoke conceptual: count actual staff con L7 activo (debe ser 1)
    DECLARE @l7_count INT;
    SELECT @l7_count = COUNT(DISTINCT sa.staff_id)
    FROM box00_adn.staff_assignments sa
    JOIN dome_iam.roles r ON r.id = sa.role_id
    WHERE sa.is_active = 1 AND r.is_active = 1 AND r.security_level = 7
      AND sa.valid_from <= CAST(GETDATE() AS DATE)
      AND (sa.valid_to IS NULL OR sa.valid_to >= CAST(GETDATE() AS DATE));

    PRINT '   [INFO] Staff actuales con rol L7 activo: ' + CAST(@l7_count AS VARCHAR(10));
    IF @l7_count <> 1
    BEGIN
        RAISERROR('V392 ABORTADO: estado IAM inconsistente. Hay %d staff L7 activos (esperado: 1).',
                  16, 1, @l7_count);
        RETURN;
    END

    -- 4. Registrar V392
    IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE script_name LIKE 'V392%')
    BEGIN
        INSERT INTO dbo.migration_history
            (version, script_name, applied_by, applied_at, success, checksum)
        VALUES
            ('392',
             'V392_inv_iam_unique_director.sql',
             SYSTEM_USER,
             SYSDATETIME(),
             1,
             CONVERT(VARCHAR(64), HASHBYTES('SHA2_256', 'V392_inv_iam_unique_director_2026-05-20'), 2));
        PRINT '   [OK] Registrada en migration_history';
    END
    ELSE PRINT '   [SKIP] V392 ya registrada';

    COMMIT TRANSACTION;
    PRINT '';
    PRINT '==> V392 INSERT/registro COMPLETADO';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT '';
    PRINT '==> V392 FALLIDA. Error: ' + ERROR_MESSAGE();
    THROW;
END CATCH;
GO

-- 5. ALTER del SP fuera de la transaccion (CREATE OR ALTER puro)
--    Anadir bloque INV-IAM-UNIQ-DIR antes del SELECT final.
--    Como el SP es largo, hacemos ALTER incremental: si el SP ya contiene el bloque, skip.
DECLARE @def NVARCHAR(MAX) = OBJECT_DEFINITION(OBJECT_ID('dbo.sp_check_all_invariants'));
IF @def LIKE '%INV-IAM-UNIQ-DIR%'
BEGIN
    PRINT '   [SKIP] sp_check_all_invariants ya contiene bloque INV-IAM-UNIQ-DIR';
END
ELSE
BEGIN
    -- Insertar el bloque ANTES del 'SELECT * FROM @summary' o cualquier SELECT final.
    -- Estrategia: localizar la posicion del ultimo bloque INSERT INTO @summary y
    -- anadir el nuevo bloque justo despues.

    DECLARE @new_block NVARCHAR(MAX) = N'
    -- INV-IAM-UNIQ-DIR (V392): exactamente 1 staff con role L7 activo
    SET @start = SYSUTCDATETIME();
    SELECT @v = ABS(1 - COUNT(DISTINCT sa.staff_id))
    FROM box00_adn.staff_assignments sa
    JOIN dome_iam.roles r ON r.id = sa.role_id
    WHERE sa.is_active = 1 AND r.is_active = 1 AND r.security_level = 7
      AND sa.valid_from <= CAST(GETDATE() AS DATE)
      AND (sa.valid_to IS NULL OR sa.valid_to >= CAST(GETDATE() AS DATE));
    INSERT INTO @summary VALUES (''INV-IAM-UNIQ-DIR'', CASE WHEN @v=0 THEN 1 ELSE 0 END, @v, NULL, DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()));
';

    -- Buscar la posicion donde insertar: justo antes de la primera linea con
    -- 'SELECT * FROM @summary' o 'SELECT code' (output final del SP).
    DECLARE @anchor NVARCHAR(100) = N'SELECT code, passed';
    DECLARE @pos INT = CHARINDEX(@anchor, @def);

    IF @pos = 0
    BEGIN
        -- Buscar alternativa
        SET @anchor = N'SELECT * FROM @summary';
        SET @pos = CHARINDEX(@anchor, @def);
    END

    IF @pos = 0
    BEGIN
        PRINT '   [WARN] No se encontro ancla en sp_check_all_invariants. ALTER manual requerido.';
    END
    ELSE
    BEGIN
        -- Construir el nuevo body
        DECLARE @before NVARCHAR(MAX) = SUBSTRING(@def, 1, @pos - 1);
        DECLARE @after  NVARCHAR(MAX) = SUBSTRING(@def, @pos, LEN(@def));

        -- Convertir CREATE PROCEDURE a CREATE OR ALTER PROCEDURE
        IF @before LIKE 'CREATE   PROCEDURE%' OR @before LIKE 'CREATE PROCEDURE%'
            SET @before = REPLACE(@before, 'CREATE   PROCEDURE', 'CREATE OR ALTER PROCEDURE');
        IF @before LIKE 'CREATE PROCEDURE%'
            SET @before = REPLACE(@before, 'CREATE PROCEDURE', 'CREATE OR ALTER PROCEDURE');

        DECLARE @new_def NVARCHAR(MAX) = @before + @new_block + @after;

        EXEC sys.sp_executesql @new_def;
        PRINT '   [OK] ALTER sp_check_all_invariants - bloque INV-IAM-UNIQ-DIR insertado';
    END
END
GO

-- 6. Smoke test final: invariantes (esperado: 62 total, 62 PASS)
PRINT '';
PRINT '==> Smoke test invariantes:';
EXEC dbo.sp_check_all_invariants;
GO
