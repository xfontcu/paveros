-- ============================================================================
-- MIGRATION V229: INSTRUCCIONES DE TRABAJO VERSIONADAS (Work Instructions)
-- Date: 2026-05-09
-- Purpose: Proporcionar contexto tecnico completo a cada sesion de operario,
--          registrando bajo que version de instruccion se trabajo. Requisito
--          obligatorio en auditoria VDA 6.3 (P6, P7) e IATF 16949 (8.5.1.1).
--          Elimina el "contexto tecnico ausente" que hoy genera hallazgos
--          mayores en auditoria de proceso de mecanizados.
-- ============================================================================
-- VERIFIED: Bloqueantes del .proposed corregidos:
--   FIX 1: phase_type_id cambiado a INT NULL (PK de manufacturing_phase_types es INT)
--   FIX 2: company_id cambiado a TINYINT NOT NULL FK a companies(company_id)
--   FIX 3: INSERT en audit.audit_ledger con columnas reales de la tabla canonica
--   FIX 4: Guarda TRIGGER_NESTLEVEL() > 1 en trigger de inmutabilidad
--   FIX 5: Trigger INSTEAD OF DELETE en work_instruction_versions (inmutabilidad)
--   FIX 6: UPDLOCK + ROWLOCK en SELECT de version current (concurrencia)
--   FIX 7: CHECK file_checksum_sha256 con LEN = 64 y solo hex
--   FIX 8: CREATE OR ALTER VIEW (sin DROP previo)
--   FIX 9: ALTER TABLE columnas OMS idempotente via COL_LENGTH IS NULL
-- FIXED (v227→v233):
--   FIXED A: Eliminado USE PaverBD; (BD destino determinada por la conexión).
--   FIXED B: phase_type_id UNIQUEIDENTIFIER NULL (PK real de manufacturing_phase_types es UNIQUEIDENTIFIER).
--   FIXED C: company_id UNIQUEIDENTIFIER NOT NULL, FK a companies(id) (columna PK real).
-- ============================================================================

-- USE PaverBD; -- FIXED A: eliminado; la BD destino la determina la conexión
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

PRINT '============================================================================';
PRINT 'MIGRATION V229: INSTRUCCIONES DE TRABAJO VERSIONADAS';
PRINT 'Date: 2026-05-09';
PRINT '============================================================================';
PRINT '';

-- ============================================================================
-- SECCION 1: SCHEMA engineering (idempotente)
-- ============================================================================

PRINT 'SECCION 1: Verificando schema engineering...';

BEGIN TRY
    IF NOT EXISTS (
        SELECT 1 FROM sys.schemas WHERE name = 'engineering'
    )
    BEGIN
        EXEC('CREATE SCHEMA engineering AUTHORIZATION dbo');
        PRINT '  [OK] Schema engineering creado.';
    END
    ELSE
    BEGIN
        PRINT '  [OK] Schema engineering ya existe. Sin cambios.';
    END
END TRY
BEGIN CATCH
    PRINT '  [ERROR] Seccion 1: ' + ERROR_MESSAGE();
    THROW;
END CATCH;
GO

-- ============================================================================
-- SECCION 2: TABLA engineering.work_instructions
-- FIXED B: phase_type_id UNIQUEIDENTIFIER NULL (PK real de manufacturing_phase_types)
-- FIXED C: company_id UNIQUEIDENTIFIER NOT NULL, FK a companies(id)
-- ============================================================================

PRINT 'SECCION 2: Creando tabla engineering.work_instructions...';

BEGIN TRY
    IF NOT EXISTS (
        SELECT 1 FROM INFORMATION_SCHEMA.TABLES
        WHERE TABLE_SCHEMA = 'engineering' AND TABLE_NAME = 'work_instructions'
    )
    BEGIN
        CREATE TABLE engineering.work_instructions (

            -- ----------------------------------------------------------------
            -- Clave primaria
            -- ----------------------------------------------------------------
            id                      UNIQUEIDENTIFIER    NOT NULL
                                    CONSTRAINT PK_work_instructions
                                        PRIMARY KEY DEFAULT NEWSEQUENTIALID(),

            -- ----------------------------------------------------------------
            -- Identificacion documental
            -- ----------------------------------------------------------------
            -- Codigo unico de instruccion (ej: 'WI-MECH-2026-001')
            instruction_code        NVARCHAR(50)        NOT NULL,

            title                   NVARCHAR(200)       NOT NULL,
            description             NVARCHAR(MAX)       NULL,

            -- ----------------------------------------------------------------
            -- Ambito de aplicacion
            -- ----------------------------------------------------------------
            -- Tipo de entidad a la que aplica la instruccion
            applies_to_entity_type  NVARCHAR(50)        NULL
                                    CONSTRAINT CK_wi_entity_type CHECK (
                                        applies_to_entity_type IN (
                                            'machine', 'machining_template',
                                            'die', 'process', 'generic'
                                        )
                                    ),

            -- UUID del activo especifico (maquina, molde, plantilla...)
            applies_to_entity_id    UNIQUEIDENTIFIER    NULL,

            -- FIXED B: phase_type_id es UNIQUEIDENTIFIER (PK real de master.manufacturing_phase_types)
            phase_type_id           UNIQUEIDENTIFIER    NULL
                                    CONSTRAINT FK_wi_phase_type
                                        REFERENCES master.manufacturing_phase_types(id)
                                        ON UPDATE NO ACTION
                                        ON DELETE NO ACTION,

            -- ----------------------------------------------------------------
            -- Multiempresa
            -- FIXED C: company_id es UNIQUEIDENTIFIER y la columna referenciada es id (PK real)
            -- ----------------------------------------------------------------
            company_id              UNIQUEIDENTIFIER    NOT NULL
                                    CONSTRAINT FK_wi_company
                                        REFERENCES box00_adn.companies(id)
                                        ON UPDATE NO ACTION
                                        ON DELETE NO ACTION,

            -- ----------------------------------------------------------------
            -- Estado del ciclo de vida del documento
            -- ----------------------------------------------------------------
            status                  NVARCHAR(30)        NOT NULL
                                    CONSTRAINT DF_wi_status     DEFAULT 'draft'
                                    CONSTRAINT CK_wi_status CHECK (
                                        status IN (
                                            'draft', 'in_review', 'approved',
                                            'published', 'obsolete'
                                        )
                                    ),

            is_active               BIT                 NOT NULL
                                    CONSTRAINT DF_wi_is_active  DEFAULT 1,

            -- ----------------------------------------------------------------
            -- Auditoria de cambios
            -- ----------------------------------------------------------------
            created_at              DATETIME2           NOT NULL
                                    CONSTRAINT DF_wi_created_at DEFAULT SYSUTCDATETIME(),

            created_by              UNIQUEIDENTIFIER    NULL
                                    CONSTRAINT FK_wi_created_by
                                        REFERENCES box00_adn.staff(id)
                                        ON UPDATE NO ACTION
                                        ON DELETE NO ACTION,

            updated_at              DATETIME2           NULL,

            updated_by              UNIQUEIDENTIFIER    NULL
                                    CONSTRAINT FK_wi_updated_by
                                        REFERENCES box00_adn.staff(id)
                                        ON UPDATE NO ACTION
                                        ON DELETE NO ACTION
        );

        -- Indice unico filtrado: un mismo codigo solo puede estar activo una vez
        CREATE UNIQUE INDEX UQ_wi_instruction_code_active
            ON engineering.work_instructions (instruction_code)
            WHERE is_active = 1;

        -- Indice de consulta frecuente: instrucciones por empresa y estado
        CREATE INDEX IX_wi_company_status
            ON engineering.work_instructions (company_id, status)
            INCLUDE (instruction_code, title, applies_to_entity_type);

        -- Indice de consulta frecuente: por tipo/id de entidad (ej. todas
        -- las instrucciones de una maquina concreta)
        CREATE INDEX IX_wi_entity_type_id
            ON engineering.work_instructions (applies_to_entity_type, applies_to_entity_id)
            WHERE applies_to_entity_id IS NOT NULL;

        PRINT '  [OK] Tabla engineering.work_instructions creada.';
    END
    ELSE
    BEGIN
        PRINT '  [OK] Tabla engineering.work_instructions ya existe. Sin cambios.';
    END
END TRY
BEGIN CATCH
    PRINT '  [ERROR] Seccion 2: ' + ERROR_MESSAGE();
    THROW;
END CATCH;
GO

-- ============================================================================
-- SECCION 3: TABLA engineering.work_instruction_versions
-- ============================================================================

PRINT 'SECCION 3: Creando tabla engineering.work_instruction_versions...';

BEGIN TRY
    IF NOT EXISTS (
        SELECT 1 FROM INFORMATION_SCHEMA.TABLES
        WHERE TABLE_SCHEMA = 'engineering' AND TABLE_NAME = 'work_instruction_versions'
    )
    BEGIN
        CREATE TABLE engineering.work_instruction_versions (

            -- ----------------------------------------------------------------
            -- Clave primaria
            -- ----------------------------------------------------------------
            id                      UNIQUEIDENTIFIER    NOT NULL
                                    CONSTRAINT PK_work_instruction_versions
                                        PRIMARY KEY DEFAULT NEWSEQUENTIALID(),

            -- ----------------------------------------------------------------
            -- Relacion con la instruccion padre
            -- ----------------------------------------------------------------
            instruction_id          UNIQUEIDENTIFIER    NOT NULL
                                    CONSTRAINT FK_wiv_instruction
                                        REFERENCES engineering.work_instructions(id)
                                        ON UPDATE NO ACTION
                                        ON DELETE NO ACTION,

            -- Numero de version secuencial: 1, 2, 3...
            version_number          INT                 NOT NULL
                                    CONSTRAINT CK_wiv_version_number CHECK (version_number >= 1),

            -- ----------------------------------------------------------------
            -- Contenido del documento
            -- ----------------------------------------------------------------
            -- Cuerpo principal en HTML enriquecido (imagenes embebidas, tablas)
            content_html            NVARCHAR(MAX)       NULL,

            -- Alternativa en Markdown (ligero, control de versiones en Git)
            content_md              NVARCHAR(MAX)       NULL,

            -- Ruta al PDF firmado digitalmente (almacenado fuera de BD)
            file_path               NVARCHAR(500)       NULL,

            -- FIX 7: SHA-256 del PDF — CHECK con LEN = 64 Y solo caracteres hex validos
            file_checksum_sha256    CHAR(64)            NULL
                                    CONSTRAINT CK_wiv_checksum_hex CHECK (
                                        file_checksum_sha256 IS NULL
                                        OR (
                                            LEN(file_checksum_sha256) = 64
                                            AND file_checksum_sha256 NOT LIKE '%[^0-9A-Fa-f]%'
                                        )
                                    ),

            -- ----------------------------------------------------------------
            -- Trazabilidad de publicacion y aprobacion (VDA 6.3 P6.4)
            -- ----------------------------------------------------------------
            released_at             DATETIME2           NULL,

            released_by             UNIQUEIDENTIFIER    NULL
                                    CONSTRAINT FK_wiv_released_by
                                        REFERENCES box00_adn.staff(id)
                                        ON UPDATE NO ACTION
                                        ON DELETE NO ACTION,

            approved_at             DATETIME2           NULL,

            approved_by             UNIQUEIDENTIFIER    NULL
                                    CONSTRAINT FK_wiv_approved_by
                                        REFERENCES box00_adn.staff(id)
                                        ON UPDATE NO ACTION
                                        ON DELETE NO ACTION,

            -- ----------------------------------------------------------------
            -- Control de version vigente
            -- ----------------------------------------------------------------
            -- Solo UNA version puede ser la vigente por instruccion.
            -- El indice filtrado UQ_wiv_current garantiza esta restriccion.
            is_current              BIT                 NOT NULL
                                    CONSTRAINT DF_wiv_is_current DEFAULT 0,

            -- Marca de cuando esta version fue superada por una nueva
            obsoleted_at            DATETIME2           NULL,

            -- Notas de cambio (changelog de la version)
            notes                   NVARCHAR(MAX)       NULL,

            -- ----------------------------------------------------------------
            -- Auditoria de creacion
            -- ----------------------------------------------------------------
            created_at              DATETIME2           NOT NULL
                                    CONSTRAINT DF_wiv_created_at DEFAULT SYSUTCDATETIME()
        );

        -- Restriccion: solo una version activa por instruccion
        CREATE UNIQUE INDEX UQ_wiv_current_per_instruction
            ON engineering.work_instruction_versions (instruction_id)
            WHERE is_current = 1;

        -- Restriccion: numero de version unico dentro de cada instruccion
        ALTER TABLE engineering.work_instruction_versions
            ADD CONSTRAINT UQ_wiv_instruction_version
                UNIQUE (instruction_id, version_number);

        -- Indice de consulta: historial de versiones de una instruccion
        CREATE INDEX IX_wiv_instruction_id_version
            ON engineering.work_instruction_versions (instruction_id, version_number DESC)
            INCLUDE (is_current, released_at, approved_at, file_path);

        PRINT '  [OK] Tabla engineering.work_instruction_versions creada.';
    END
    ELSE
    BEGIN
        PRINT '  [OK] Tabla engineering.work_instruction_versions ya existe. Sin cambios.';
    END
END TRY
BEGIN CATCH
    PRINT '  [ERROR] Seccion 3: ' + ERROR_MESSAGE();
    THROW;
END CATCH;
GO

-- ============================================================================
-- SECCION 4: COLUMNAS EN production.operator_machine_sessions
-- FIX 9: Idempotencia via COL_LENGTH IS NULL (en vez de INFORMATION_SCHEMA)
-- ============================================================================

PRINT 'SECCION 4: Anadiendo columnas de instruccion a operator_machine_sessions...';

BEGIN TRY

    -- Columna: referencia a la instruccion de trabajo usada
    IF COL_LENGTH('production.operator_machine_sessions', 'work_instruction_id') IS NULL
    BEGIN
        ALTER TABLE production.operator_machine_sessions
            ADD work_instruction_id UNIQUEIDENTIFIER NULL
                CONSTRAINT FK_oms_work_instruction
                    REFERENCES engineering.work_instructions(id)
                    ON UPDATE NO ACTION
                    ON DELETE NO ACTION;

        PRINT '  [OK] Columna work_instruction_id anadida.';
    END
    ELSE
        PRINT '  [OK] Columna work_instruction_id ya existe.';

    -- Columna: referencia a la version exacta de la instruccion
    IF COL_LENGTH('production.operator_machine_sessions', 'work_instruction_version_id') IS NULL
    BEGIN
        ALTER TABLE production.operator_machine_sessions
            ADD work_instruction_version_id UNIQUEIDENTIFIER NULL
                CONSTRAINT FK_oms_work_instruction_version
                    REFERENCES engineering.work_instruction_versions(id)
                    ON UPDATE NO ACTION
                    ON DELETE NO ACTION;

        PRINT '  [OK] Columna work_instruction_version_id anadida.';
    END
    ELSE
        PRINT '  [OK] Columna work_instruction_version_id ya existe.';

    -- Columna: numero de version denormalizado para historico inmutable
    -- (permite consultas de BI sin JOIN aunque la version sea eliminada/archivada)
    IF COL_LENGTH('production.operator_machine_sessions', 'work_instruction_version_number') IS NULL
    BEGIN
        ALTER TABLE production.operator_machine_sessions
            ADD work_instruction_version_number INT NULL;

        PRINT '  [OK] Columna work_instruction_version_number anadida.';
    END
    ELSE
        PRINT '  [OK] Columna work_instruction_version_number ya existe.';

    -- Indice para busquedas por instruccion (trazabilidad auditoria)
    IF NOT EXISTS (
        SELECT 1 FROM sys.indexes
        WHERE object_id = OBJECT_ID('production.operator_machine_sessions')
          AND name = 'IX_oms_work_instruction_id'
    )
    BEGIN
        CREATE INDEX IX_oms_work_instruction_id
            ON production.operator_machine_sessions (work_instruction_id)
            WHERE work_instruction_id IS NOT NULL;

        PRINT '  [OK] Indice IX_oms_work_instruction_id creado.';
    END
    ELSE
        PRINT '  [OK] Indice IX_oms_work_instruction_id ya existe.';

END TRY
BEGIN CATCH
    PRINT '  [ERROR] Seccion 4: ' + ERROR_MESSAGE();
    THROW;
END CATCH;
GO

-- ============================================================================
-- SECCION 5: TRIGGER trg_wiv_immutability_and_current
--            en engineering.work_instruction_versions (AFTER UPDATE)
--
-- Regla 1: Si is_current cambia a 1, marcar el resto de versiones de esa
--          instruccion como is_current = 0 (solo una version vigente).
-- Regla 2: Si se intenta modificar content_html, file_path o
--          file_checksum_sha256 en una version ya publicada (released_at
--          NOT NULL) -> ROLLBACK + error.
-- FIX 4: Guarda TRIGGER_NESTLEVEL() > 1 para evitar recursividad infinita.
-- ============================================================================

PRINT 'SECCION 5: Creando trigger trg_wiv_immutability_and_current...';

BEGIN TRY
    IF OBJECT_ID('engineering.trg_wiv_immutability_and_current', 'TR') IS NOT NULL
        DROP TRIGGER engineering.trg_wiv_immutability_and_current;
END TRY
BEGIN CATCH
    PRINT '  [WARN] No se pudo eliminar el trigger previo: ' + ERROR_MESSAGE();
END CATCH;
GO

CREATE TRIGGER engineering.trg_wiv_immutability_and_current
ON engineering.work_instruction_versions
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    -- FIX 4: Evitar recursividad: si este trigger ha sido llamado
    -- desde otro trigger (NESTLEVEL > 1), salir inmediatamente.
    IF TRIGGER_NESTLEVEL() > 1 RETURN;

    -- ------------------------------------------------------------------
    -- REGLA 1: Inmutabilidad de versiones publicadas
    -- Si se intenta cambiar content_html, file_path o file_checksum_sha256
    -- en una version que ya tiene released_at NOT NULL -> error.
    -- ------------------------------------------------------------------
    IF UPDATE(content_html) OR UPDATE(file_path) OR UPDATE(file_checksum_sha256)
    BEGIN
        IF EXISTS (
            SELECT 1
            FROM inserted i
            INNER JOIN deleted d ON i.id = d.id
            WHERE d.released_at IS NOT NULL  -- version ya publicada
              AND (
                    -- Al menos uno de los campos inmutables cambio
                    ISNULL(i.content_html,        '') <> ISNULL(d.content_html,        '')
                 OR ISNULL(i.file_path,           '') <> ISNULL(d.file_path,           '')
                 OR ISNULL(i.file_checksum_sha256,'') <> ISNULL(d.file_checksum_sha256,'')
              )
        )
        BEGIN
            RAISERROR(
                'Version publicada inmutable. No se puede modificar content_html, file_path ni file_checksum_sha256 una vez publicada. Cree una nueva version.',
                16, 1
            );
            ROLLBACK TRANSACTION;
            RETURN;
        END
    END

    -- ------------------------------------------------------------------
    -- REGLA 2: Solo una version vigente por instruccion
    -- Si alguna fila de inserted tiene is_current = 1, desmarca el
    -- resto de versiones de esa instruccion.
    -- ------------------------------------------------------------------
    IF UPDATE(is_current)
    BEGIN
        UPDATE wiv
        SET    wiv.is_current   = 0,
               wiv.obsoleted_at = SYSUTCDATETIME()
        FROM   engineering.work_instruction_versions wiv
        -- Solo las versiones de las instrucciones afectadas en este UPDATE
        INNER JOIN (
            SELECT DISTINCT instruction_id
            FROM   inserted
            WHERE  is_current = 1
        ) AS nuevas_vigentes ON wiv.instruction_id = nuevas_vigentes.instruction_id
        -- Que NO sean las filas que acaban de ponerse como vigentes
        WHERE  wiv.id NOT IN (SELECT id FROM inserted WHERE is_current = 1)
          AND  wiv.is_current = 1;
    END
END;
GO

PRINT '  [OK] Trigger trg_wiv_immutability_and_current creado.';
GO

-- ============================================================================
-- SECCION 5b: TRIGGER trg_wiv_no_delete_published (INSTEAD OF DELETE)
-- FIX 5: Bloquea DELETE en versiones ya publicadas (released_at IS NOT NULL).
--        Las versiones en borrador (released_at IS NULL) si pueden eliminarse.
-- ============================================================================

PRINT 'SECCION 5b: Creando trigger trg_wiv_no_delete_published...';

BEGIN TRY
    IF OBJECT_ID('engineering.trg_wiv_no_delete_published', 'TR') IS NOT NULL
        DROP TRIGGER engineering.trg_wiv_no_delete_published;
END TRY
BEGIN CATCH
    PRINT '  [WARN] No se pudo eliminar el trigger previo: ' + ERROR_MESSAGE();
END CATCH;
GO

CREATE TRIGGER engineering.trg_wiv_no_delete_published
ON engineering.work_instruction_versions
INSTEAD OF DELETE
AS
BEGIN
    SET NOCOUNT ON;

    -- Si alguna fila borrada tiene released_at NOT NULL, cancelar toda la operacion.
    IF EXISTS (
        SELECT 1 FROM deleted WHERE released_at IS NOT NULL
    )
    BEGIN
        RAISERROR(
            'No se puede eliminar una version de instruccion ya publicada (released_at IS NOT NULL). Las versiones publicadas son inmutables. Marque la instruccion como obsoleta si ya no aplica.',
            16, 1
        );
        ROLLBACK TRANSACTION;
        RETURN;
    END

    -- Solo llegar aqui si TODAS las filas borradas son borradores (released_at IS NULL).
    DELETE wiv
    FROM   engineering.work_instruction_versions wiv
    INNER JOIN deleted d ON wiv.id = d.id;
END;
GO

PRINT '  [OK] Trigger trg_wiv_no_delete_published creado.';
GO

-- ============================================================================
-- SECCION 6: TRIGGER trg_oms_auto_assign_work_instruction
--            en production.operator_machine_sessions (AFTER INSERT)
--
-- Regla: Si se inicia sesion con work_instruction_id NOT NULL pero sin
--        especificar work_instruction_version_id, asignar automaticamente
--        la version vigente (is_current = 1) y registrar en audit.audit_ledger.
-- FIX 3: INSERT en audit.audit_ledger con columnas REALES de la tabla canonica.
-- FIX 6: UPDLOCK + ROWLOCK en SELECT de version current para evitar race condition.
-- ============================================================================

PRINT 'SECCION 6: Creando trigger trg_oms_auto_assign_work_instruction...';

BEGIN TRY
    IF OBJECT_ID('production.trg_oms_auto_assign_work_instruction', 'TR') IS NOT NULL
        DROP TRIGGER production.trg_oms_auto_assign_work_instruction;
END TRY
BEGIN CATCH
    PRINT '  [WARN] No se pudo eliminar el trigger previo: ' + ERROR_MESSAGE();
END CATCH;
GO

CREATE TRIGGER production.trg_oms_auto_assign_work_instruction
ON production.operator_machine_sessions
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;

    -- Solo actuamos si hay sesiones con instruccion pero sin version asignada
    IF NOT EXISTS (
        SELECT 1 FROM inserted
        WHERE work_instruction_id IS NOT NULL
          AND work_instruction_version_id IS NULL
    )
        RETURN;

    -- ------------------------------------------------------------------
    -- Paso 1: Autoasignar la version vigente (is_current = 1)
    -- FIX 6: UPDLOCK + ROWLOCK en la lectura de la version current para
    --        evitar que dos sesiones concurrentes asignen versiones distintas
    --        si se esta haciendo un cambio de version vigente en paralelo.
    -- ------------------------------------------------------------------
    UPDATE oms
    SET    oms.work_instruction_version_id     = wiv.id,
           oms.work_instruction_version_number = wiv.version_number
    FROM   production.operator_machine_sessions oms
    INNER JOIN inserted i
           ON oms.id = i.id
    -- FIX 6: hint de bloqueo en la version current
    INNER JOIN engineering.work_instruction_versions wiv WITH (UPDLOCK, ROWLOCK)
           ON wiv.instruction_id = i.work_instruction_id
          AND wiv.is_current = 1
    WHERE  i.work_instruction_id IS NOT NULL
      AND  i.work_instruction_version_id IS NULL;

    -- ------------------------------------------------------------------
    -- Paso 2: Registrar en audit.audit_ledger (no bloqueante)
    -- FIX 3: columnas correctas de audit.audit_ledger (tabla canonica)
    --   entity_type, entity_id, action, changed_by, timestamp, details
    -- ------------------------------------------------------------------
    BEGIN TRY
        DECLARE @session_id   UNIQUEIDENTIFIER;
        DECLARE @user_id      UNIQUEIDENTIFIER;
        DECLARE @details      NVARCHAR(MAX);

        SELECT
            @session_id = i.id,
            @user_id    = i.operator_id,
            @details    = CONCAT(
                              'work_instruction_id=',         ISNULL(CAST(i.work_instruction_id AS NVARCHAR(36)), 'NULL'),
                              ' version_autoasignada=',       ISNULL(CAST(oms_upd.work_instruction_version_id AS NVARCHAR(36)), 'NULL'),
                              ' version_number=',             ISNULL(CAST(oms_upd.work_instruction_version_number AS NVARCHAR(10)), 'NULL')
                          )
        FROM inserted i
        INNER JOIN production.operator_machine_sessions oms_upd
               ON oms_upd.id = i.id
        WHERE i.work_instruction_id IS NOT NULL;

        IF @session_id IS NOT NULL
        BEGIN
            INSERT INTO audit.audit_ledger (
                entity_type,
                entity_id,
                action,
                changed_by,
                timestamp,
                details
            )
            VALUES (
                'operator_machine_session',
                @session_id,
                'WORK_INSTRUCTION_ASSIGNED',
                @user_id,
                SYSUTCDATETIME(),
                @details
            );
        END
    END TRY
    BEGIN CATCH
        -- El fallo en auditoria no debe abortar la insercion de la sesion
        PRINT 'ADVERTENCIA: Fallo al registrar en audit.audit_ledger (no critico): '
              + ERROR_MESSAGE();
    END CATCH;
END;
GO

PRINT '  [OK] Trigger trg_oms_auto_assign_work_instruction creado.';
GO

-- ============================================================================
-- SECCION 7: VISTA engineering.v_active_work_instructions
--            Instrucciones publicadas con su version vigente
-- FIX 8: CREATE OR ALTER VIEW (evita problemas de permisos con DROP + CREATE)
-- ============================================================================

PRINT 'SECCION 7: Creando/actualizando vista engineering.v_active_work_instructions...';

GO

CREATE OR ALTER VIEW engineering.v_active_work_instructions
AS
/*
  Vista: engineering.v_active_work_instructions
  Descripcion: Instrucciones de trabajo activas, con estado 'published',
               junto con los datos de su version vigente (is_current = 1).
  Uso tipico: panel de consulta para operarios, auditorias VDA 6.3 P6/P7.
  Actualizada en: V229
*/
SELECT
    -- Instruccion
    wi.id                           AS instruction_id,
    wi.instruction_code,
    wi.title,
    wi.description,
    wi.applies_to_entity_type,
    wi.applies_to_entity_id,
    wi.company_id,
    wi.status,
    wi.phase_type_id,

    -- Version vigente
    wiv.id                          AS version_id,
    wiv.version_number,
    wiv.file_path,
    wiv.file_checksum_sha256,
    wiv.released_at,
    wiv.approved_at,
    wiv.notes                       AS version_notes,

    -- Staff: quien aprobo
    sa.full_name                    AS approved_by_name,

    -- Staff: quien publico
    sr.full_name                    AS released_by_name,

    -- Metadatos de creacion del documento
    wi.created_at,
    wi.updated_at

FROM engineering.work_instructions wi
INNER JOIN engineering.work_instruction_versions wiv
        ON wiv.instruction_id = wi.id
       AND wiv.is_current = 1
LEFT JOIN box00_adn.staff sa
       ON sa.id = wiv.approved_by
LEFT JOIN box00_adn.staff sr
       ON sr.id = wiv.released_by
WHERE wi.status = 'published'
  AND wi.is_active = 1;
GO

PRINT '  [OK] Vista engineering.v_active_work_instructions creada/actualizada.';
GO

-- ============================================================================
-- PRINT FINAL
-- ============================================================================

PRINT '';
PRINT '============================================================================';
PRINT 'MIGRATION V229 COMPLETADA CORRECTAMENTE (VERSIÓN FIXED)';
PRINT '----------------------------------------------------------------------------';
PRINT '  Seccion 1: Schema engineering                    -> verificado/creado';
PRINT '  Seccion 2: engineering.work_instructions         -> creada (+ 3 indices)';
PRINT '             phase_type_id: UNIQUEIDENTIFIER FK manufacturing_phase_types(id)';
PRINT '             company_id:    UNIQUEIDENTIFIER FK companies(id)';
PRINT '  Seccion 3: engineering.work_instruction_versions -> creada (+ 3 indices)';
PRINT '             file_checksum_sha256: CHECK LEN=64 AND solo hex';
PRINT '  Seccion 4: production.operator_machine_sessions  -> 3 columnas + 1 indice';
PRINT '             Idempotencia via COL_LENGTH IS NULL';
PRINT '  Seccion 5: Trigger trg_wiv_immutability_and_current -> creado';
PRINT '             Con guarda TRIGGER_NESTLEVEL() > 1';
PRINT '  Seccion 5b: Trigger trg_wiv_no_delete_published  -> creado';
PRINT '             INSTEAD OF DELETE: bloquea borrado de versiones publicadas';
PRINT '  Seccion 6: Trigger trg_oms_auto_assign_work_instruction -> creado';
PRINT '             INSERT en audit.audit_ledger con columnas canonicas';
PRINT '             UPDLOCK + ROWLOCK en lectura version current';
PRINT '  Seccion 7: Vista v_active_work_instructions       -> CREATE OR ALTER';
PRINT '----------------------------------------------------------------------------';
PRINT '  FIXED A: USE PaverBD eliminado (BD por conexion)';
PRINT '  FIXED B: phase_type_id UNIQUEIDENTIFIER (PK real de manufacturing_phase_types)';
PRINT '  FIXED C: company_id UNIQUEIDENTIFIER NOT NULL FK companies(id)';
PRINT '----------------------------------------------------------------------------';
PRINT '  IMPACTO VDA 6.3: Cada sesion de operario queda vinculada a la version';
PRINT '  exacta de instruccion vigente en el momento del trabajo.';
PRINT '  IMPACTO IATF 16949: Trazabilidad completa instruccion -> sesion -> pieza.';
PRINT '============================================================================';
GO
