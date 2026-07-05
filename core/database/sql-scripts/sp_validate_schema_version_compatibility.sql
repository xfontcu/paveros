-- ============================================================================
-- sp_validate_schema_version_compatibility.sql
-- SEMANA 1 / EQUIPO A / A1 -- Descentralizacion SQL: sync 48 departamentos
-- BD: PaverBD_STAGING | Patron: gate de validacion pre-sync
--
-- REQUISITO DE EJECUCION: QUOTED_IDENTIFIER ON (SSMS por defecto; sqlcmd -I).
--
-- SEMANTICA (no obvia):
--   Version central = MAX(id) de dome_core.schema_version (contador IDENTITY
--   monotono de migraciones aplicadas; verificado que id es IDENTITY).
--   Version depto  = @target_version si se informa; si es NULL se usa la ultima
--   version reportada en sync.sync_state.reported_schema_version.
--   Fail-closed: si la version del depto es desconocida (nunca reportada y sin
--   @target_version) el gate responde @compatible = 0 y el sync queda rechazado;
--   nunca se asume compatibilidad.
--   Umbral: gap = ABS(depto - central); gap > 50 => incompatible.
-- ============================================================================
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

IF SCHEMA_ID(N'sync') IS NULL
    EXEC (N'CREATE SCHEMA sync AUTHORIZATION dbo;');
GO

IF OBJECT_ID(N'sync.depto_registry', N'U') IS NULL
BEGIN
    CREATE TABLE sync.depto_registry (
        depto_id      INT              NOT NULL CONSTRAINT pk_sync_depto_registry PRIMARY KEY,
        depto_code    VARCHAR(30)      NOT NULL CONSTRAINT uq_sync_depto_registry_code UNIQUE,
        department_id UNIQUEIDENTIFIER NULL,
        is_active     BIT              NOT NULL CONSTRAINT df_sync_depto_registry_active DEFAULT (1),
        created_at    DATETIME2(7)     NOT NULL CONSTRAINT df_sync_depto_registry_created DEFAULT (SYSUTCDATETIME()),
        CONSTRAINT ck_sync_depto_registry_id CHECK (depto_id BETWEEN 1 AND 999)
    );
END
GO

IF OBJECT_ID(N'sync.sync_state', N'U') IS NULL
BEGIN
    CREATE TABLE sync.sync_state (
        source_depto_id         INT          NOT NULL CONSTRAINT pk_sync_sync_state PRIMARY KEY,
        last_stock_sync_at      DATETIME2(7) NOT NULL CONSTRAINT df_sync_state_last_stock DEFAULT ('1900-01-01'),
        last_audit_hash         CHAR(64)     NULL,
        reported_schema_version INT          NULL,
        last_validation_at      DATETIME2(7) NULL,
        last_validation_result  BIT          NULL,
        updated_at              DATETIME2(7) NOT NULL CONSTRAINT df_sync_state_updated DEFAULT (SYSUTCDATETIME()),
        CONSTRAINT fk_sync_state_depto FOREIGN KEY (source_depto_id) REFERENCES sync.depto_registry (depto_id)
    );
END
GO

CREATE OR ALTER PROCEDURE sync.sp_validate_schema_version_compatibility
    @source_depto_id INT,
    @target_version  INT = NULL,
    @compatible      BIT = NULL OUTPUT,
    @central_version INT = NULL OUTPUT,
    @depto_version   INT = NULL OUTPUT,
    @version_gap     INT = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @msg           NVARCHAR(2048),
            @MAX_GAP       INT = 50,
            @reject_reason NVARCHAR(200) = NULL,
            @details       NVARCHAR(MAX);
    SET @compatible      = 0;  -- fail-closed por defecto
    SET @central_version = NULL;
    SET @depto_version   = NULL;
    SET @version_gap     = NULL;

    IF NOT EXISTS (SELECT 1 FROM sync.depto_registry WHERE depto_id = @source_depto_id AND is_active = 1)
    BEGIN
        SET @msg = CONCAT(N'sp_validate_schema_version_compatibility: el depto ', @source_depto_id,
                          N' no esta registrado o esta inactivo en sync.depto_registry. ',
                          N'De de alta el departamento antes de validar.');
        THROW 51041, @msg, 1;
    END

    BEGIN TRY
        IF OBJECT_ID(N'dome_core.schema_version', N'U') IS NULL
        BEGIN
            SET @msg = N'sp_validate_schema_version_compatibility: no existe la tabla de versiones '
                     + N'dome_core.schema_version. Verifique el despliegue de migraciones en central; '
                     + N'sin tabla de versiones el gate queda cerrado (fail-closed).';
            THROW 51042, @msg, 1;
        END

        SELECT @central_version = MAX(id) FROM dome_core.schema_version;

        IF @central_version IS NULL
        BEGIN
            SET @msg = N'sp_validate_schema_version_compatibility: dome_core.schema_version esta vacia; '
                     + N'la version central es indeterminable y el gate queda cerrado (fail-closed). '
                     + N'Verifique que las migraciones registran su version al aplicarse.';
            THROW 51043, @msg, 1;
        END

        BEGIN TRANSACTION;

        INSERT INTO sync.sync_state (source_depto_id)
        SELECT @source_depto_id
        WHERE NOT EXISTS (SELECT 1 FROM sync.sync_state WITH (UPDLOCK, HOLDLOCK)
                          WHERE source_depto_id = @source_depto_id);

        SELECT @depto_version = COALESCE(@target_version, reported_schema_version)
        FROM sync.sync_state WITH (UPDLOCK, HOLDLOCK)
        WHERE source_depto_id = @source_depto_id;

        IF @depto_version IS NULL
        BEGIN
            SET @compatible    = 0;
            SET @reject_reason = N'DEPTO_VERSION_UNKNOWN: el depto nunca reporto version y no se paso @target_version';
        END
        ELSE
        BEGIN
            SET @version_gap = ABS(@depto_version - @central_version);
            SET @compatible  = CASE WHEN @version_gap > @MAX_GAP THEN 0 ELSE 1 END;
            IF @compatible = 0
                SET @reject_reason = CONCAT(N'VERSION_GAP_EXCEEDED: gap ', @version_gap,
                                            N' > umbral ', @MAX_GAP);
        END

        UPDATE sync.sync_state
        SET reported_schema_version = COALESCE(@target_version, reported_schema_version),
            last_validation_at      = SYSUTCDATETIME(),
            last_validation_result  = @compatible,
            updated_at              = SYSUTCDATETIME()
        WHERE source_depto_id = @source_depto_id;

        SET @details = (SELECT @source_depto_id AS source_depto_id,
                               @central_version AS central_version,
                               @depto_version   AS depto_version,
                               @version_gap     AS version_gap,
                               @MAX_GAP         AS max_gap_allowed,
                               @compatible      AS compatible,
                               @reject_reason   AS reject_reason
                        FOR JSON PATH, WITHOUT_ARRAY_WRAPPER, INCLUDE_NULL_VALUES);

        INSERT INTO audit.audit_ledger
            (id, entity_type, entity_id, action, changed_by, [timestamp], details,
             company_id, is_active, created_at, created_by)
        VALUES
            (NEWID(), N'sync.schema_validation', NULL,
             CASE WHEN @compatible = 1 THEN N'SYNC_GATE_PASS' ELSE N'SYNC_GATE_REJECT' END,
             NULL, SYSUTCDATETIME(), @details, NULL, 1, SYSUTCDATETIME(), SUSER_SNAME());

        COMMIT TRANSACTION;
        RETURN 0;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;

        SET @compatible = 0;  -- ante cualquier error el gate queda cerrado

        SET @msg = CONCAT(N'sp_validate_schema_version_compatibility fallo para depto ', @source_depto_id,
                          N' (error ', ERROR_NUMBER(), N', linea ', ERROR_LINE(), N'): ', ERROR_MESSAGE(),
                          N'. El gate queda CERRADO (@compatible = 0). Revise dome_core.schema_version ',
                          N'y sync.sync_state.');

        BEGIN TRY
            INSERT INTO audit.audit_ledger
                (id, entity_type, entity_id, action, changed_by, [timestamp], details,
                 company_id, is_active, created_at, created_by)
            VALUES
                (NEWID(), N'sync.schema_validation', NULL, N'SYNC_GATE_ERROR', NULL,
                 SYSUTCDATETIME(), LEFT(@msg, 4000), NULL, 1, SYSUTCDATETIME(), SUSER_SNAME());
        END TRY
        BEGIN CATCH
        END CATCH;

        THROW 51044, @msg, 1;
    END CATCH
END;
GO
