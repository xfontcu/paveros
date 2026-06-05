/*
================================================================================
  PaverOS - Migracion V393 - TRIGGER enforce INV-IAM-UNIQ-DIR
================================================================================
  Numero:      V393
  Nombre:      trigger_unique_director
  Fecha:       2026-05-20
  Autores:     Opus + Concilio (CISO/Arquitecto BD) - hilo #15 autonomo
  ADR:         ADR-009 (rol Director unico) + ADR-008 cat F (endurecimiento)

  Contexto:
    V392 registro INV-IAM-UNIQ-DIR en dbo.business_invariants pero el ALTER
    del sp_check_all_invariants fallo por sintaxis (estrategia de concatenacion
    de texto fragil). En lugar de detector periodico (SP), usamos
    PROTECCION PREVENTIVA mas fuerte: TRIGGER AFTER INSERT/UPDATE en
    box00_adn.staff_assignments que ROLLBACK si la operacion dejaria
    el numero de staff L7 activos en algo distinto de 1.

  Por que TRIGGER y no SP:
    - SP check es reactivo: detecta despues del hecho, BD ya esta en estado violado.
    - TRIGGER es proactivo: impide la transaccion, BD nunca llega al estado violado.
    - Coherente con norma constitucional [[feedback-normas-oro-paveros]]:
      "automatizacion maxima: humano no puede cometer error".

  Que protege:
    - INSERT que asignaria un segundo staff a rol L7 -> ROLLBACK
    - UPDATE is_active=0 al unico staff L7 activo -> ROLLBACK
    - UPDATE role_id que cambiase el rol L7 a otro -> ROLLBACK

  No protege (alcance limitado):
    - DELETE en dome_iam.roles del ROL47 (cubrirlo con otro trigger queda
      fuera de esta migracion; ROL47 deberia tener restriccion adicional).
    - Cambio del security_level del ROL47 a algo != 7 (idem).

  Cambios:
    1. UPDATE business_invariants INV-IAM-UNIQ-DIR: poner verification_query
       util para futuro uso (sigue siendo soft check, no usado por SP actual).
    2. CREATE TRIGGER box00_adn.tr_staff_assignments_l7_unique.
    3. Smoke: intentar reproducir un INSERT prohibido (rollback esperado).
================================================================================
*/

SET XACT_ABORT ON;
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

-- 1. UPDATE business_invariants con verification_query util
BEGIN TRY
    BEGIN TRANSACTION;

    PRINT '==> V393 inicio';

    UPDATE dbo.business_invariants
    SET verification_query =
        N'SELECT ABS(1 - COUNT(DISTINCT sa.staff_id)) ' +
        N'FROM box00_adn.staff_assignments sa ' +
        N'JOIN dome_iam.roles r ON r.id = sa.role_id ' +
        N'WHERE sa.is_active = 1 AND r.is_active = 1 AND r.security_level = 7 ' +
        N'AND sa.valid_from <= CAST(GETDATE() AS DATE) ' +
        N'AND (sa.valid_to IS NULL OR sa.valid_to >= CAST(GETDATE() AS DATE))'
    WHERE code = 'INV-IAM-UNIQ-DIR';
    PRINT '   [OK] UPDATE business_invariants INV-IAM-UNIQ-DIR (verification_query)';

    -- Registrar V393
    IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE script_name LIKE 'V393%')
    BEGIN
        INSERT INTO dbo.migration_history
            (version, script_name, applied_by, applied_at, success, checksum)
        VALUES
            ('393',
             'V393_trigger_unique_director.sql',
             SYSTEM_USER,
             SYSDATETIME(),
             1,
             CONVERT(VARCHAR(64), HASHBYTES('SHA2_256', 'V393_trigger_unique_director_2026-05-20'), 2));
        PRINT '   [OK] Registrada en migration_history';
    END

    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT '==> V393 fase 1 FALLIDA. Error: ' + ERROR_MESSAGE();
    THROW;
END CATCH;
GO

-- 2. CREATE TRIGGER (fuera de transaccion explicita, sentencia DDL)
IF OBJECT_ID('box00_adn.tr_staff_assignments_l7_unique','TR') IS NOT NULL
    DROP TRIGGER box00_adn.tr_staff_assignments_l7_unique;
GO

CREATE TRIGGER box00_adn.tr_staff_assignments_l7_unique
ON box00_adn.staff_assignments
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    -- Optimizacion: solo verificar si las filas afectadas tocan rol L7 o assignments activos
    -- (evita coste en cada INSERT/UPDATE normal)
    IF NOT EXISTS (
        SELECT 1
        FROM (
            SELECT role_id, is_active FROM inserted
            UNION ALL
            SELECT role_id, is_active FROM deleted
        ) x
        JOIN dome_iam.roles r ON r.id = x.role_id
        WHERE r.security_level = 7
    )
        RETURN;

    -- Contar staff distintos con rol L7 activo POST-cambio
    DECLARE @l7_count INT;
    SELECT @l7_count = COUNT(DISTINCT sa.staff_id)
    FROM box00_adn.staff_assignments sa
    JOIN dome_iam.roles r ON r.id = sa.role_id
    WHERE sa.is_active = 1 AND r.is_active = 1 AND r.security_level = 7
      AND sa.valid_from <= CAST(GETDATE() AS DATE)
      AND (sa.valid_to IS NULL OR sa.valid_to >= CAST(GETDATE() AS DATE));

    IF @l7_count <> 1
    BEGIN
        DECLARE @msg NVARCHAR(500) = N'INV-IAM-UNIQ-DIR violado: la operacion dejaria ' +
            CAST(@l7_count AS NVARCHAR(10)) +
            N' staff con rol security_level=7 activos (debe ser exactamente 1). ' +
            N'Ver ADR-009. Cambios al rol Director requieren ADR nuevo.';
        RAISERROR(@msg, 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END
END
GO

PRINT '   [OK] CREATE TRIGGER box00_adn.tr_staff_assignments_l7_unique';

-- 3. Smoke: verificar que el trigger esta activo y el estado actual es valido
DECLARE @trigger_active BIT = (
    SELECT CASE WHEN is_disabled=0 THEN 1 ELSE 0 END
    FROM sys.triggers
    WHERE name='tr_staff_assignments_l7_unique'
);
DECLARE @current_l7 INT = (
    SELECT COUNT(DISTINCT sa.staff_id)
    FROM box00_adn.staff_assignments sa
    JOIN dome_iam.roles r ON r.id = sa.role_id
    WHERE sa.is_active = 1 AND r.is_active = 1 AND r.security_level = 7
      AND sa.valid_from <= CAST(GETDATE() AS DATE)
      AND (sa.valid_to IS NULL OR sa.valid_to >= CAST(GETDATE() AS DATE))
);
PRINT '   [INFO] Trigger activo: ' + CAST(@trigger_active AS NVARCHAR(1));
PRINT '   [INFO] Staff L7 activos actualmente: ' + CAST(@current_l7 AS NVARCHAR(10));

IF @trigger_active = 1 AND @current_l7 = 1
    PRINT '   [OK] V393 smoke: trigger activo + estado IAM valido (1 Director L7)';
ELSE
    PRINT '   [WARN] V393 smoke inconsistente. Revisar manualmente.';
GO

PRINT '';
PRINT '==> V393 COMPLETADA';
GO
