-- ============================================================================
-- MIGRATION V229: INSTRUCCIONES DE TRABAJO VERSIONADAS (Work Instructions)
-- Fichero  : V229_work_instructions_versioned.sql
-- Version  : REGENERADA desde cero con esquema verificado
-- Fecha    : 2026-05-09
--
-- PROPOSITO:
--   Proporcionar contexto tecnico completo a cada sesion de operario,
--   registrando bajo que version de instruccion se trabajo. Requisito
--   obligatorio en auditoria VDA 6.3 (P6, P7) e IATF 16949 (8.5.1.1).
--   Elimina el "contexto tecnico ausente" que hoy genera hallazgos
--   mayores en auditoria de proceso de mecanizados.
--
-- ESQUEMA VERIFICADO APLICADO:
--   - phase_type_id: UNIQUEIDENTIFIER NULL FK master.manufacturing_phase_types(id)
--   - company_id:    UNIQUEIDENTIFIER NOT NULL FK box00_adn.companies(id)
--   - Auditoria:     maintenance.audit_ledger (tabla canonica)
--   - Nombre staff:  s.first_name + N' ' + s.last_name  (NO full_name)
--   - NO USE PaverBD; - BD destino determinada por la conexion
--   - Idempotencia: IF NOT EXISTS / IF COL_LENGTH IS NULL
--   - TRY/CATCH con THROW en todos los bloques
-- ============================================================================

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

PRINT '============================================================================';
PRINT 'MIGRATION V229: INSTRUCCIONES DE TRABAJO VERSIONADAS';
PRINT 'Fecha: 2026-05-09 | Esquema: VERIFICADO';
PRINT '============================================================================';
PRINT '';

-- ============================================================================
-- SECCION 1: SCHEMA engineering (idempotente)
-- ============================================================================

PRINT 'SECCION 1: Verificando schema engineering...';

BEGIN TRY
    IF NOT EXISTS (
        SELECT 1 FROM sys.schemas WHERE name = N'engineering'
    )
    BEGIN
        EXEC('CREATE SCHEMA engineering AUTHORIZATION dbo');
        PRINT '  [OK] Schema engineering creado.';
    END
    ELSE
        PRINT '  [OK] Schema engineering ya existe. Sin cambios.';
END TRY
BEGIN CATCH
    PRINT '  [ERROR] Seccion 1: ' + ERROR_MESSAGE();
    THROW;
END CATCH;
GO

-- ============================================================================
-- SECCION 2: TABLA engineering.work_instructions
--
-- VERIFICADO:
--   phase_type_id: UNIQUEIDENTIFIER NULL -> FK master.manufacturing_phase_types(id)
--   company_id:    UNIQUEIDENTIFIER NOT NULL -> FK box00_adn.companies(id)
-- ============================================================================

PRINT 'SECCION 2: Creando tabla engineering.work_instructions...';

BEGIN TRY
    IF NOT EXISTS (
        SELECT 1 FROM INFORMATION_SCHEMA.TABLES
        WHERE TABLE_SCHEMA = N'engineering' AND TABLE_NAME = N'work_instructions'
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
                                            N'machine', N'machining_template',
                                            N'die', N'process', N'generic'
                                        )
                                    ),

            -- UUID del activo especifico (maquina, molde, plantilla...)
            applies_to_entity_id    UNIQUEIDENTIFIER    NULL,

            -- VERIFICADO: UNIQUEIDENTIFIER (PK real de master.manufacturing_phase_types es UUID)
            phase_type_id           UNIQUEIDENTIFIER    NULL
                                    CONSTRAINT FK_wi_phase_type
                                        REFERENCES master.manufacturing_phase_types(id)
                                        ON UPDATE NO ACTION
                                        ON DELETE NO ACTION,

            -- ----------------------------------------------------------------
            -- Multiempresa
            -- VERIFICADO: company_id es UNIQUEIDENTIFIER, FK a companies(id) (PK real)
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
                                    CONSTRAINT DF_wi_status     DEFAULT N'draft'
                                    CONSTRAINT CK_wi_status CHECK (
                                        status IN (
                                            N'draft', N'in_review', N'approved',
                                            N'published', N'obsolete'
                                        )
                                    ),

            is_active               BIT                 NOT NULL
                                    CONSTRAINT DF_wi_is_active  DEFAULT 1,

            -- ----------------------------------------------------------------
            -- Auditoria de creacion y modificacion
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

        -- Indice de consulta frecuente: por tipo/id de entidad
        -- (ej. todas las instrucciones de una maquina concreta)
        CREATE INDEX IX_wi_entity_type_id
            ON engineering.work_instructions (applies_to_entity_type, applies_to_entity_id)
            WHERE applies_to_entity_id IS NOT NULL;

        PRINT '  [OK] Tabla engineering.work_instructions creada (+ 3 indices).';
    END
    ELSE
        PRINT '  [OK] Tabla engineering.work_instructions ya existe. Sin cambios.';
END TRY
BEGIN CATCH
    PRINT '  [ERROR] Seccion 2: ' + ERROR_MESSAGE();
    THROW;
END CATCH;
GO

-- ============================================================================
-- SECCION 3: TABLA engineering.work_instruction_versions
--
-- Cada version es inmutable una vez publicada (released_at IS NOT NULL).
-- Solo una version puede ser la vigente por instruccion (is_current = 1).
-- ============================================================================

PRINT 'SECCION 3: Creando tabla engineering.work_instruction_versions...';

BEGIN TRY
    IF NOT EXISTS (
        SELECT 1 FROM INFORMATION_SCHEMA.TABLES
        WHERE TABLE_SCHEMA = N'engineering'
          AND TABLE_NAME   = N'work_instruction_versions'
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
                                    CONSTRAINT CK_wiv_version_number
                                        CHECK (version_number >= 1),

            -- ----------------------------------------------------------------
            -- Contenido del documento
            -- ----------------------------------------------------------------
            -- Cuerpo principal en HTML enriquecido (imagenes embebidas, tablas)
            content_html            NVARCHAR(MAX)       NULL,

            -- Alternativa en Markdown (ligero, control de versiones en Git)
            content_md              NVARCHAR(MAX)       NULL,

            -- Ruta al PDF firmado digitalmente (almacenado fuera de BD)
            file_path               NVARCHAR(500)       NULL,

            -- SHA-256 del PDF: 64 caracteres hexadecimales exactos
            file_checksum_sha256    CHAR(64)            NULL
                                    CONSTRAINT CK_wiv_checksum_hex CHECK (
                                        file_checksum_sha256 IS NULL
                                        OR (
                                            LEN(file_checksum_sha256) = 64
                                            AND file_checksum_sha256 NOT LIKE N'%[^0-9A-Fa-f]%'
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
            -- El indice filtrado UQ_wiv_current_per_instruction lo garantiza.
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

        -- Restriccion: solo una version vigente por instruccion a la vez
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

        PRINT '  [OK] Tabla engineering.work_instruction_versions creada (+ 3 indices).';
    END
    ELSE
        PRINT '  [OK] Tabla engineering.work_instruction_versions ya existe. Sin cambios.';
END TRY
BEGIN CATCH
    PRINT '  [ERROR] Seccion 3: ' + ERROR_MESSAGE();
    THROW;
END CATCH;
GO

-- ============================================================================
-- SECCION 4: COLUMNAS EN production.operator_machine_sessions
--
-- Idempotencia via COL_LENGTH IS NULL.
-- La tabla OMS NO esta protegida por DDL trigger.
-- ============================================================================

PRINT 'SECCION 4: Anadiendo columnas de instruccion a operator_machine_sessions...';

BEGIN TRY

    -- Columna: referencia a la instruccion de trabajo usada en la sesion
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
        PRINT '  [SKIP] Columna work_instruction_id ya existe.';

    -- Columna: referencia a la version exacta de la instruccion en el momento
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
        PRINT '  [SKIP] Columna work_instruction_version_id ya existe.';

    -- Columna: numero de version denormalizado para historico inmutable
    -- (permite consultas BI sin JOIN aunque la version sea archivada)
    IF COL_LENGTH('production.operator_machine_sessions', 'work_instruction_version_number') IS NULL
    BEGIN
        ALTER TABLE production.operator_machine_sessions
            ADD work_instruction_version_number INT NULL;

        PRINT '  [OK] Columna work_instruction_version_number anadida.';
    END
    ELSE
        PRINT '  [SKIP] Columna work_instruction_version_number ya existe.';

    -- Indice para busquedas por instruccion (trazabilidad VDA/IATF)
    IF NOT EXISTS (
        SELECT 1 FROM sys.indexes
        WHERE object_id = OBJECT_ID('production.operator_machine_sessions')
          AND name = N'IX_oms_work_instruction_id'
    )
    BEGIN
        CREATE INDEX IX_oms_work_instruction_id
            ON production.operator_machine_sessions (work_instruction_id)
            WHERE work_instruction_id IS NOT NULL;

        PRINT '  [OK] Indice IX_oms_work_instruction_id creado.';
    END
    ELSE
        PRINT '  [SKIP] Indice IX_oms_work_instruction_id ya existe.';

END TRY
BEGIN CATCH
    PRINT '  [ERROR] Seccion 4: ' + ERROR_MESSAGE();
    THROW;
END CATCH;
GO

-- ============================================================================
-- SECCION 5: TRIGGER trg_wiv_immutability_and_current (AFTER UPDATE)
--            en engineering.work_instruction_versions
--
-- Regla 1 (Inmutabilidad): Si se intenta modificar content_html, content_md,
--          file_path o file_checksum_sha256 en una version ya publicada
--          (released_at IS NOT NULL) -> ROLLBACK + error.
-- Regla 2 (Version unica): Si is_current cambia a 1, marcar el resto de
--          versiones de esa instruccion como is_current=0 + obsoleted_at.
-- GUARDA: TRIGGER_NESTLEVEL() > 1 para evitar recursividad infinita.
-- ============================================================================

PRINT 'SECCION 5: Creando trigger trg_wiv_immutability_and_current...';

BEGIN TRY
    IF OBJECT_ID('engineering.trg_wiv_immutability_and_current', 'TR') IS NOT NULL
        DROP TRIGGER engineering.trg_wiv_immutability_and_current;
END TRY
BEGIN CATCH
    PRINT '  [WARN] No se pudo eliminar trigger previo: ' + ERROR_MESSAGE();
END CATCH;
GO

CREATE TRIGGER engineering.trg_wiv_immutability_and_current
ON engineering.work_instruction_versions
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    -- Guarda anti-recursividad: si llamado desde otro trigger, salir.
    IF TRIGGER_NESTLEVEL() > 1 RETURN;

    -- ------------------------------------------------------------------
    -- REGLA 1: Inmutabilidad de versiones publicadas.
    -- Los campos de contenido y referencia de fichero son inmutables
    -- una vez que released_at IS NOT NULL.
    -- ------------------------------------------------------------------
    IF UPDATE(content_html) OR UPDATE(content_md)
       OR UPDATE(file_path) OR UPDATE(file_checksum_sha256)
    BEGIN
        IF EXISTS (
            SELECT 1
            FROM inserted i
            INNER JOIN deleted  d ON i.id = d.id
            WHERE d.released_at IS NOT NULL
              AND (
                    ISNULL(i.content_html,        N'') <> ISNULL(d.content_html,        N'')
                 OR ISNULL(i.content_md,          N'') <> ISNULL(d.content_md,          N'')
                 OR ISNULL(i.file_path,           N'') <> ISNULL(d.file_path,           N'')
                 OR ISNULL(i.file_checksum_sha256,N'') <> ISNULL(d.file_checksum_sha256,N'')
              )
        )
        BEGIN
            RAISERROR(
                N'Version publicada inmutable. No se puede modificar content_html, content_md, '
                + N'file_path ni file_checksum_sha256 una vez que released_at tiene valor. '
                + N'Cree una nueva version.',
                16, 1
            );
            ROLLBACK TRANSACTION;
            RETURN;
        END
    END

    -- ------------------------------------------------------------------
    -- REGLA 2: Solo una version vigente por instruccion.
    -- Si alguna fila actualizada pasa a is_current=1, desmarcar las demas
    -- versiones de esa instruccion y registrar su obsoleted_at.
    -- ------------------------------------------------------------------
    IF UPDATE(is_current)
    BEGIN
        UPDATE wiv
        SET    wiv.is_current   = 0,
               wiv.obsoleted_at = SYSUTCDATETIME()
        FROM   engineering.work_instruction_versions wiv
        INNER JOIN (
            SELECT DISTINCT instruction_id
            FROM   inserted
            WHERE  is_current = 1
        ) AS nuevas_vigentes ON wiv.instruction_id = nuevas_vigentes.instruction_id
        -- Excluir las filas que acaban de marcarse como vigentes
        WHERE  wiv.id NOT IN (SELECT id FROM inserted WHERE is_current = 1)
          AND  wiv.is_current = 1;
    END
END;
GO

PRINT '  [OK] Trigger trg_wiv_immutability_and_current creado.';
GO

-- ============================================================================
-- SECCION 5b: TRIGGER trg_wiv_no_delete_published (INSTEAD OF DELETE)
--             en engineering.work_instruction_versions
--
-- Bloquea DELETE en versiones ya publicadas (released_at IS NOT NULL).
-- Las versiones en borrador (released_at IS NULL) si pueden eliminarse.
-- ============================================================================

PRINT 'SECCION 5b: Creando trigger trg_wiv_no_delete_published...';

BEGIN TRY
    IF OBJECT_ID('engineering.trg_wiv_no_delete_published', 'TR') IS NOT NULL
        DROP TRIGGER engineering.trg_wiv_no_delete_published;
END TRY
BEGIN CATCH
    PRINT '  [WARN] No se pudo eliminar trigger previo: ' + ERROR_MESSAGE();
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
            N'No se puede eliminar una version de instruccion ya publicada '
            + N'(released_at IS NOT NULL). Las versiones publicadas son inmutables. '
            + N'Marque la instruccion como obsoleta si ya no aplica.',
            16, 1
        );
        ROLLBACK TRANSACTION;
        RETURN;
    END

    -- Solo llegar aqui si TODAS las filas son borradores (released_at IS NULL).
    DELETE wiv
    FROM   engineering.work_instruction_versions wiv
    INNER JOIN deleted d ON wiv.id = d.id;
END;
GO

PRINT '  [OK] Trigger trg_wiv_no_delete_published creado.';
GO

-- ============================================================================
-- SECCION 6: TRIGGER trg_oms_auto_assign_work_instruction (AFTER INSERT)
--            en production.operator_machine_sessions
--
-- Si se abre una sesion con work_instruction_id NOT NULL pero sin
-- work_instruction_version_id, asigna automaticamente la version vigente
-- (is_current=1) usando UPDLOCK+ROWLOCK para evitar race condition.
-- Audita en maintenance.audit_ledger (tabla canonica verificada).
--
-- VERIFICADO: INSERT en maintenance.audit_ledger con columnas canonicas:
--   (table_name, record_id, action, new_values, performed_by, performed_at,
--    company_id, is_active, created_at, modified_at)
-- ============================================================================

PRINT 'SECCION 6: Creando trigger trg_oms_auto_assign_work_instruction...';

BEGIN TRY
    IF OBJECT_ID('production.trg_oms_auto_assign_work_instruction', 'TR') IS NOT NULL
        DROP TRIGGER production.trg_oms_auto_assign_work_instruction;
END TRY
BEGIN CATCH
    PRINT '  [WARN] No se pudo eliminar trigger previo: ' + ERROR_MESSAGE();
END CATCH;
GO

CREATE TRIGGER production.trg_oms_auto_assign_work_instruction
ON production.operator_machine_sessions
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;

    -- Solo actuar si hay sesiones con instruccion pero sin version asignada
    IF NOT EXISTS (
        SELECT 1 FROM inserted
        WHERE work_instruction_id     IS NOT NULL
          AND work_instruction_version_id IS NULL
    )
        RETURN;

    -- ------------------------------------------------------------------
    -- Paso 1: Autoasignar la version vigente (is_current = 1)
    -- UPDLOCK + ROWLOCK en la lectura de la version current para evitar
    -- que dos inserciones concurrentes asignen versiones distintas si
    -- se esta haciendo un cambio de version vigente en paralelo.
    -- ------------------------------------------------------------------
    UPDATE oms
    SET    oms.work_instruction_version_id     = wiv.id,
           oms.work_instruction_version_number = wiv.version_number
    FROM   production.operator_machine_sessions oms
    INNER JOIN inserted i
           ON oms.id = i.id
    INNER JOIN engineering.work_instruction_versions wiv WITH (UPDLOCK, ROWLOCK)
           ON wiv.instruction_id = i.work_instruction_id
          AND wiv.is_current      = 1
    WHERE  i.work_instruction_id         IS NOT NULL
      AND  i.work_instruction_version_id IS NULL;

    -- ------------------------------------------------------------------
    -- Paso 2: Registrar asignacion en maintenance.audit_ledger
    -- VERIFICADO: columnas canonicas de la tabla
    -- Fallback de user_id: '00000000-0000-0000-0000-000000000000' (sistema)
    -- ------------------------------------------------------------------
    BEGIN TRY
        DECLARE @session_id   UNIQUEIDENTIFIER;
        DECLARE @user_id      UNIQUEIDENTIFIER;
        DECLARE @company_id   UNIQUEIDENTIFIER;
        DECLARE @json_details NVARCHAR(MAX);

        SELECT TOP 1
            @session_id   = oms_upd.id,
            @user_id      = ISNULL(i.operator_id,
                                   CAST('00000000-0000-0000-0000-000000000000' AS UNIQUEIDENTIFIER)),
            @company_id   = i.company_id,
            @json_details = CONCAT(
                N'{"session_id":"',                 CAST(oms_upd.id AS NVARCHAR(36)),
                N'","work_instruction_id":"',        ISNULL(CAST(i.work_instruction_id AS NVARCHAR(36)), N'null'),
                N'","version_id_autoasignado":"',    ISNULL(CAST(oms_upd.work_instruction_version_id AS NVARCHAR(36)), N'null'),
                N'","version_number":',              ISNULL(CAST(oms_upd.work_instruction_version_number AS NVARCHAR(10)), N'null'),
                N'}'
            )
        FROM inserted i
        INNER JOIN production.operator_machine_sessions oms_upd
               ON oms_upd.id = i.id
        WHERE i.work_instruction_id IS NOT NULL;

        IF @session_id IS NOT NULL
        BEGIN
            INSERT INTO maintenance.audit_ledger (
                table_name,
                record_id,
                action,
                new_values,
                performed_by,
                performed_at,
                company_id,
                is_active,
                created_at,
                modified_at
            )
            VALUES (
                N'production.operator_machine_sessions',
                @session_id,
                N'WORK_INSTRUCTION_ASSIGNED',
                @json_details,
                ISNULL(@user_id, CAST('00000000-0000-0000-0000-000000000000' AS UNIQUEIDENTIFIER)),
                SYSUTCDATETIME(),
                @company_id,
                1,
                SYSUTCDATETIME(),
                SYSUTCDATETIME()
            );
        END
    END TRY
    BEGIN CATCH
        -- El fallo en auditoria NO debe abortar la insercion de la sesion.
        PRINT N'ADVERTENCIA: Fallo al registrar en maintenance.audit_ledger (no critico): '
              + ERROR_MESSAGE();
    END CATCH;
END;
GO

PRINT '  [OK] Trigger trg_oms_auto_assign_work_instruction creado.';
GO

-- ============================================================================
-- SECCION 7: VISTA engineering.v_active_work_instructions
--
-- Instrucciones publicadas con su version vigente.
-- VERIFICADO: s.first_name + N' ' + s.last_name  (NO s.full_name)
-- CREATE OR ALTER VIEW (evita problemas de permisos con DROP + CREATE)
-- ============================================================================

PRINT 'SECCION 7: Creando/actualizando vista engineering.v_active_work_instructions...';
GO

CREATE OR ALTER VIEW engineering.v_active_work_instructions
AS
/*
  Vista   : engineering.v_active_work_instructions
  Proposito: Instrucciones de trabajo activas y publicadas, con los datos
             de su version vigente (is_current = 1).
  Uso tipico: Panel de consulta para operarios, auditorias VDA 6.3 P6/P7,
              resolucion de instruccion en apertura de sesion.
  Actualizada en: V229 (esquema verificado)

  NOTA: Se usa first_name + N' ' + last_name porque box00_adn.staff
        NO tiene columna full_name.
*/
SELECT
    -- Instruccion base
    wi.id                                               AS instruction_id,
    wi.instruction_code,
    wi.title,
    wi.description,
    wi.applies_to_entity_type,
    wi.applies_to_entity_id,
    wi.company_id,
    wi.status,
    wi.phase_type_id,

    -- Version vigente
    wiv.id                                              AS version_id,
    wiv.version_number,
    wiv.file_path,
    wiv.file_checksum_sha256,
    wiv.released_at,
    wiv.approved_at,
    wiv.notes                                           AS version_notes,

    -- VERIFICADO: NO full_name; usar first_name + ' ' + last_name
    -- Staff que aprobo la version
    sa.first_name + N' ' + sa.last_name                 AS approved_by_name,

    -- Staff que publico la version
    sr.first_name + N' ' + sr.last_name                 AS released_by_name,

    -- Metadatos del documento principal
    wi.created_at,
    wi.updated_at

FROM engineering.work_instructions         wi
INNER JOIN engineering.work_instruction_versions wiv
        ON wiv.instruction_id = wi.id
       AND wiv.is_current = 1
LEFT JOIN box00_adn.staff sa
       ON sa.id = wiv.approved_by
LEFT JOIN box00_adn.staff sr
       ON sr.id = wiv.released_by
WHERE wi.status   = N'published'
  AND wi.is_active = 1;
GO

PRINT '  [OK] Vista engineering.v_active_work_instructions creada/actualizada.';
GO

-- ============================================================================
-- PRINT FINAL
-- ============================================================================

PRINT '';
PRINT '============================================================================';
PRINT 'MIGRATION V229 COMPLETADA CORRECTAMENTE (REGENERADA, ESQUEMA VERIFICADO)';
PRINT '----------------------------------------------------------------------------';
PRINT '  Sec. 1  : Schema engineering                       -> verificado/creado';
PRINT '  Sec. 2  : engineering.work_instructions            -> creada (+ 3 indices)';
PRINT '            phase_type_id: UNIQUEIDENTIFIER FK manufacturing_phase_types(id)';
PRINT '            company_id:    UNIQUEIDENTIFIER NOT NULL FK companies(id)';
PRINT '  Sec. 3  : engineering.work_instruction_versions    -> creada (+ 3 indices)';
PRINT '            file_checksum_sha256: CHECK LEN=64 Y solo hex [0-9A-Fa-f]';
PRINT '  Sec. 4  : production.operator_machine_sessions     -> 3 columnas + 1 indice';
PRINT '            Idempotencia via COL_LENGTH IS NULL';
PRINT '  Sec. 5  : Trigger trg_wiv_immutability_and_current -> AFTER UPDATE';
PRINT '            TRIGGER_NESTLEVEL() > 1 guarda anti-recursividad';
PRINT '            content_html + content_md + file_path + checksum inmutables';
PRINT '  Sec. 5b : Trigger trg_wiv_no_delete_published      -> INSTEAD OF DELETE';
PRINT '            Bloquea borrado de versiones publicadas (released_at NOT NULL)';
PRINT '  Sec. 6  : Trigger trg_oms_auto_assign_work_instruction -> AFTER INSERT';
PRINT '            UPDLOCK + ROWLOCK en lectura version vigente';
PRINT '            Auditoria en maintenance.audit_ledger (columnas canonicas)';
PRINT '  Sec. 7  : Vista v_active_work_instructions         -> CREATE OR ALTER';
PRINT '            Nombre staff: first_name + last_name (NO full_name)';
PRINT '----------------------------------------------------------------------------';
PRINT '  IMPACTO VDA 6.3 : Cada sesion operario vinculada a version exacta vigente.';
PRINT '  IMPACTO IATF 16949: Trazabilidad completa instruccion -> sesion -> pieza.';
PRINT '============================================================================';
GO
