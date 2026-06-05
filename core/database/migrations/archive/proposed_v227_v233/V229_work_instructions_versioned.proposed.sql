-- ============================================================================
-- MIGRATION V229: INSTRUCCIONES DE TRABAJO VERSIONADAS (Work Instructions)
-- Date: 2026-05-09
-- Purpose: Proporcionar contexto técnico completo a cada sesión de operario,
--          registrando bajo qué versión de instrucción se trabajó. Requisito
--          obligatorio en auditoría VDA 6.3 (P6, P7) e IATF 16949 (8.5.1.1).
--          Elimina el "contexto técnico ausente" que hoy genera hallazgos
--          mayores en auditoría de proceso de mecanizados.
-- ============================================================================

USE PaverBD;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

PRINT '============================================================================';
PRINT 'MIGRATION V229: INSTRUCCIONES DE TRABAJO VERSIONADAS';
PRINT 'Date: 2026-05-09';
PRINT '============================================================================';
PRINT '';

-- ============================================================================
-- SECCIÓN 1: SCHEMA engineering (idempotente)
-- ============================================================================

PRINT 'SECCIÓN 1: Verificando schema engineering...';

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
    PRINT '  [ERROR] Sección 1: ' + ERROR_MESSAGE();
    THROW;
END CATCH;
GO

-- ============================================================================
-- SECCIÓN 2: TABLA engineering.work_instructions
-- ============================================================================

PRINT 'SECCIÓN 2: Creando tabla engineering.work_instructions...';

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
            -- Identificación documental
            -- ----------------------------------------------------------------
            -- Código único de instrucción (ej: 'WI-MECH-2026-001')
            instruction_code        NVARCHAR(50)        NOT NULL,

            title                   NVARCHAR(200)       NOT NULL,
            description             NVARCHAR(MAX)       NULL,

            -- ----------------------------------------------------------------
            -- Ámbito de aplicación
            -- ----------------------------------------------------------------
            -- Tipo de entidad a la que aplica la instrucción
            applies_to_entity_type  NVARCHAR(50)        NULL
                                    CONSTRAINT CK_wi_entity_type CHECK (
                                        applies_to_entity_type IN (
                                            'machine', 'machining_template',
                                            'die', 'process', 'generic'
                                        )
                                    ),

            -- UUID del activo específico (máquina, molde, plantilla…)
            applies_to_entity_id    UNIQUEIDENTIFIER    NULL,

            -- Fase de fabricación a la que pertenece (si aplica)
            phase_type_id           UNIQUEIDENTIFIER    NULL
                                    CONSTRAINT FK_wi_phase_type
                                        REFERENCES master.manufacturing_phase_types(id)
                                        ON UPDATE NO ACTION
                                        ON DELETE NO ACTION,

            -- ----------------------------------------------------------------
            -- Multiempresa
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
            -- Auditoría de cambios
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

        -- Índice único filtrado: un mismo código solo puede estar activo una vez
        CREATE UNIQUE INDEX UQ_wi_instruction_code_active
            ON engineering.work_instructions (instruction_code)
            WHERE is_active = 1;

        -- Índice de consulta frecuente: instrucciones por empresa y estado
        CREATE INDEX IX_wi_company_status
            ON engineering.work_instructions (company_id, status)
            INCLUDE (instruction_code, title, applies_to_entity_type);

        -- Índice de consulta frecuente: por tipo/id de entidad (p.ej. todas
        -- las instrucciones de una máquina concreta)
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
    PRINT '  [ERROR] Sección 2: ' + ERROR_MESSAGE();
    THROW;
END CATCH;
GO

-- ============================================================================
-- SECCIÓN 3: TABLA engineering.work_instruction_versions
-- ============================================================================

PRINT 'SECCIÓN 3: Creando tabla engineering.work_instruction_versions...';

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
            -- Relación con la instrucción padre
            -- ----------------------------------------------------------------
            instruction_id          UNIQUEIDENTIFIER    NOT NULL
                                    CONSTRAINT FK_wiv_instruction
                                        REFERENCES engineering.work_instructions(id)
                                        ON UPDATE NO ACTION
                                        ON DELETE NO ACTION,

            -- Número de versión secuencial: 1, 2, 3...
            version_number          INT                 NOT NULL
                                    CONSTRAINT CK_wiv_version_number CHECK (version_number >= 1),

            -- ----------------------------------------------------------------
            -- Contenido del documento
            -- ----------------------------------------------------------------
            -- Cuerpo principal en HTML enriquecido (imágenes embebidas, tablas)
            content_html            NVARCHAR(MAX)       NULL,

            -- Alternativa en Markdown (ligero, control de versiones en Git)
            content_md              NVARCHAR(MAX)       NULL,

            -- Ruta al PDF firmado digitalmente (almacenado fuera de BD)
            file_path               NVARCHAR(500)       NULL,

            -- SHA-256 del PDF para detectar manipulación post-publicación
            file_checksum_sha256    CHAR(64)            NULL
                                    CONSTRAINT CK_wiv_checksum_hex CHECK (
                                        file_checksum_sha256 IS NULL OR
                                        file_checksum_sha256 NOT LIKE '%[^0-9A-Fa-f]%'
                                    ),

            -- ----------------------------------------------------------------
            -- Trazabilidad de publicación y aprobación (VDA 6.3 P6.4)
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
            -- Control de versión vigente
            -- ----------------------------------------------------------------
            -- Solo UNA versión puede ser la vigente por instrucción.
            -- El índice filtrado UQ_wiv_current garantiza esta restricción.
            is_current              BIT                 NOT NULL
                                    CONSTRAINT DF_wiv_is_current DEFAULT 0,

            -- Marca de cuando esta versión fue superada por una nueva
            obsoleted_at            DATETIME2           NULL,

            -- Notas de cambio (changelog de la versión)
            notes                   NVARCHAR(MAX)       NULL,

            -- ----------------------------------------------------------------
            -- Auditoría de creación
            -- ----------------------------------------------------------------
            created_at              DATETIME2           NOT NULL
                                    CONSTRAINT DF_wiv_created_at DEFAULT SYSUTCDATETIME()
        );

        -- Restricción: solo una versión activa por instrucción
        CREATE UNIQUE INDEX UQ_wiv_current_per_instruction
            ON engineering.work_instruction_versions (instruction_id)
            WHERE is_current = 1;

        -- Restricción: número de versión único dentro de cada instrucción
        ALTER TABLE engineering.work_instruction_versions
            ADD CONSTRAINT UQ_wiv_instruction_version
                UNIQUE (instruction_id, version_number);

        -- Índice de consulta: historial de versiones de una instrucción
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
    PRINT '  [ERROR] Sección 3: ' + ERROR_MESSAGE();
    THROW;
END CATCH;
GO

-- ============================================================================
-- SECCIÓN 4: COLUMNAS EN production.operator_machine_sessions
-- ============================================================================

PRINT 'SECCIÓN 4: Añadiendo columnas de instrucción a operator_machine_sessions...';

BEGIN TRY

    -- Columna: referencia a la instrucción de trabajo usada
    IF NOT EXISTS (
        SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
        WHERE TABLE_SCHEMA = 'production'
          AND TABLE_NAME  = 'operator_machine_sessions'
          AND COLUMN_NAME = 'work_instruction_id'
    )
    BEGIN
        ALTER TABLE production.operator_machine_sessions
            ADD work_instruction_id UNIQUEIDENTIFIER NULL
                CONSTRAINT FK_oms_work_instruction
                    REFERENCES engineering.work_instructions(id)
                    ON UPDATE NO ACTION
                    ON DELETE NO ACTION;

        PRINT '  [OK] Columna work_instruction_id añadida.';
    END
    ELSE
        PRINT '  [OK] Columna work_instruction_id ya existe.';

    -- Columna: referencia a la versión exacta de la instrucción
    IF NOT EXISTS (
        SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
        WHERE TABLE_SCHEMA = 'production'
          AND TABLE_NAME  = 'operator_machine_sessions'
          AND COLUMN_NAME = 'work_instruction_version_id'
    )
    BEGIN
        ALTER TABLE production.operator_machine_sessions
            ADD work_instruction_version_id UNIQUEIDENTIFIER NULL
                CONSTRAINT FK_oms_work_instruction_version
                    REFERENCES engineering.work_instruction_versions(id)
                    ON UPDATE NO ACTION
                    ON DELETE NO ACTION;

        PRINT '  [OK] Columna work_instruction_version_id añadida.';
    END
    ELSE
        PRINT '  [OK] Columna work_instruction_version_id ya existe.';

    -- Columna: número de versión denormalizado para histórico inmutable
    -- (permite consultas de BI sin JOIN aunque la versión sea eliminada/archivada)
    IF NOT EXISTS (
        SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
        WHERE TABLE_SCHEMA = 'production'
          AND TABLE_NAME  = 'operator_machine_sessions'
          AND COLUMN_NAME = 'work_instruction_version_number'
    )
    BEGIN
        ALTER TABLE production.operator_machine_sessions
            ADD work_instruction_version_number INT NULL;

        PRINT '  [OK] Columna work_instruction_version_number añadida.';
    END
    ELSE
        PRINT '  [OK] Columna work_instruction_version_number ya existe.';

    -- Índice para búsquedas por instrucción (trazabilidad auditoría)
    IF NOT EXISTS (
        SELECT 1 FROM sys.indexes
        WHERE object_id = OBJECT_ID('production.operator_machine_sessions')
          AND name = 'IX_oms_work_instruction_id'
    )
    BEGIN
        CREATE INDEX IX_oms_work_instruction_id
            ON production.operator_machine_sessions (work_instruction_id)
            WHERE work_instruction_id IS NOT NULL;

        PRINT '  [OK] Índice IX_oms_work_instruction_id creado.';
    END

END TRY
BEGIN CATCH
    PRINT '  [ERROR] Sección 4: ' + ERROR_MESSAGE();
    THROW;
END CATCH;
GO

-- ============================================================================
-- SECCIÓN 5: TRIGGER trg_wiv_immutability_and_current
--            en engineering.work_instruction_versions (AFTER UPDATE)
--
-- Regla 1: Si is_current cambia a 1, marcar el resto de versiones de esa
--          instrucción como is_current = 0 (solo una versión vigente).
-- Regla 2: Si se intenta modificar content_html, file_path o
--          file_checksum_sha256 en una versión ya publicada (released_at
--          NOT NULL) → ROLLBACK + error.
-- ============================================================================

PRINT 'SECCIÓN 5: Creando trigger trg_wiv_immutability_and_current...';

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

    -- ------------------------------------------------------------------
    -- REGLA 1: Inmutabilidad de versiones publicadas
    -- Si se intenta cambiar content_html, file_path o file_checksum_sha256
    -- en una versión que ya tiene released_at NOT NULL → error.
    -- ------------------------------------------------------------------
    IF UPDATE(content_html) OR UPDATE(file_path) OR UPDATE(file_checksum_sha256)
    BEGIN
        IF EXISTS (
            SELECT 1
            FROM inserted i
            INNER JOIN deleted d ON i.id = d.id
            WHERE d.released_at IS NOT NULL  -- versión ya publicada
              AND (
                    -- Al menos uno de los campos inmutables cambió
                    ISNULL(i.content_html,        '') <> ISNULL(d.content_html,        '')
                 OR ISNULL(i.file_path,           '') <> ISNULL(d.file_path,           '')
                 OR ISNULL(i.file_checksum_sha256,'') <> ISNULL(d.file_checksum_sha256,'')
              )
        )
        BEGIN
            RAISERROR(
                'Versión publicada inmutable. No se puede modificar content_html, file_path ni file_checksum_sha256 una vez publicada. Cree una nueva versión.',
                16, 1
            );
            ROLLBACK TRANSACTION;
            RETURN;
        END
    END

    -- ------------------------------------------------------------------
    -- REGLA 2: Solo una versión vigente por instrucción
    -- Si alguna fila de inserted tiene is_current = 1, desmarca el
    -- resto de versiones de esa instrucción.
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
-- SECCIÓN 6: TRIGGER trg_oms_auto_assign_work_instruction
--            en production.operator_machine_sessions (AFTER INSERT)
--
-- Regla: Si se inicia sesión con work_instruction_id NOT NULL pero sin
--        especificar work_instruction_version_id, asignar automáticamente
--        la versión vigente (is_current = 1) y registrar en audit.audit_ledger.
-- ============================================================================

PRINT 'SECCIÓN 6: Creando trigger trg_oms_auto_assign_work_instruction...';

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

    -- Solo actuamos si hay sesiones con instrucción pero sin versión asignada
    IF NOT EXISTS (
        SELECT 1 FROM inserted
        WHERE work_instruction_id IS NOT NULL
          AND work_instruction_version_id IS NULL
    )
        RETURN;

    -- ------------------------------------------------------------------
    -- Paso 1: Autoasignar la versión vigente (is_current = 1)
    -- ------------------------------------------------------------------
    UPDATE oms
    SET    oms.work_instruction_version_id     = wiv.id,
           oms.work_instruction_version_number = wiv.version_number
    FROM   production.operator_machine_sessions oms
    INNER JOIN inserted i
           ON oms.id = i.id
    -- Buscar la versión current de esa instrucción
    INNER JOIN engineering.work_instruction_versions wiv
           ON wiv.instruction_id = i.work_instruction_id
          AND wiv.is_current = 1
    WHERE  i.work_instruction_id IS NOT NULL
      AND  i.work_instruction_version_id IS NULL;

    -- ------------------------------------------------------------------
    -- Paso 2: Registrar en audit.audit_ledger (no bloqueante)
    -- ------------------------------------------------------------------
    BEGIN TRY
        INSERT INTO audit.audit_ledger (
            table_name,
            record_id,
            action,
            changed_by,
            changed_at,
            details
        )
        SELECT
            'production.operator_machine_sessions'  AS table_name,
            i.id                                    AS record_id,
            'AUTO_ASSIGN_WORK_INSTRUCTION_VERSION'  AS action,
            i.operator_id                           AS changed_by,
            SYSUTCDATETIME()                        AS changed_at,
            CONCAT(
                'work_instruction_id=', CAST(i.work_instruction_id AS NVARCHAR(36)),
                ' version_autoasignada=', CAST(oms_upd.work_instruction_version_id AS NVARCHAR(36)),
                ' version_number=', CAST(oms_upd.work_instruction_version_number AS NVARCHAR(10))
            )                                       AS details
        FROM inserted i
        INNER JOIN production.operator_machine_sessions oms_upd
               ON oms_upd.id = i.id
        WHERE i.work_instruction_id IS NOT NULL;
    END TRY
    BEGIN CATCH
        -- El fallo en auditoría no debe abortar la inserción de la sesión
        PRINT 'ADVERTENCIA: Fallo al registrar en audit.audit_ledger (no crítico): '
              + ERROR_MESSAGE();
    END CATCH
END;
GO

PRINT '  [OK] Trigger trg_oms_auto_assign_work_instruction creado.';
GO

-- ============================================================================
-- SECCIÓN 7: VISTA engineering.v_active_work_instructions
--            Instrucciones publicadas con su versión vigente
-- ============================================================================

PRINT 'SECCIÓN 7: Creando vista engineering.v_active_work_instructions...';

BEGIN TRY
    IF OBJECT_ID('engineering.v_active_work_instructions', 'V') IS NOT NULL
        DROP VIEW engineering.v_active_work_instructions;
END TRY
BEGIN CATCH
    PRINT '  [WARN] No se pudo eliminar la vista previa: ' + ERROR_MESSAGE();
END CATCH;
GO

CREATE VIEW engineering.v_active_work_instructions
AS
/*
  Vista: engineering.v_active_work_instructions
  Descripción: Instrucciones de trabajo activas, con estado 'published',
               junto con los datos de su versión vigente (is_current = 1).
  Uso típico: panel de consulta para operarios, auditorías VDA 6.3 P6/P7.
*/
SELECT
    -- Instrucción
    wi.id                           AS instruction_id,
    wi.instruction_code,
    wi.title,
    wi.description,
    wi.applies_to_entity_type,
    wi.applies_to_entity_id,
    wi.company_id,
    wi.status,

    -- Versión vigente
    wiv.id                          AS version_id,
    wiv.version_number,
    wiv.file_path,
    wiv.file_checksum_sha256,
    wiv.released_at,
    wiv.approved_at,
    wiv.notes                       AS version_notes,

    -- Staff: quién aprobó
    sa.full_name                    AS approved_by_name,

    -- Staff: quién publicó
    sr.full_name                    AS released_by_name,

    -- Fase de fabricación (si aplica)
    wi.phase_type_id,

    -- Metadatos de creación del documento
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

PRINT '  [OK] Vista engineering.v_active_work_instructions creada.';
GO

-- ============================================================================
-- PRINT FINAL
-- ============================================================================

PRINT '';
PRINT '============================================================================';
PRINT 'MIGRATION V229 COMPLETADA CORRECTAMENTE';
PRINT '----------------------------------------------------------------------------';
PRINT '  Sección 1: Schema engineering            → verificado/creado';
PRINT '  Sección 2: engineering.work_instructions → creada (+ 3 índices)';
PRINT '  Sección 3: engineering.work_instruction_versions → creada (+ 3 índices)';
PRINT '  Sección 4: production.operator_machine_sessions → 3 columnas + 1 índice';
PRINT '  Sección 5: Trigger trg_wiv_immutability_and_current → creado';
PRINT '  Sección 6: Trigger trg_oms_auto_assign_work_instruction → creado';
PRINT '  Sección 7: Vista v_active_work_instructions → creada';
PRINT '----------------------------------------------------------------------------';
PRINT '  IMPACTO VDA 6.3: Cada sesión de operario queda vinculada a la versión';
PRINT '  exacta de instrucción vigente en el momento del trabajo.';
PRINT '  IMPACTO IATF 16949: Trazabilidad completa instrucción → sesión → pieza.';
PRINT '============================================================================';
GO
