/*
================================================================================
  PaverOS — Migración V002 (Sprint 1.2) — Instancias componentes + ciclo vida
================================================================================
  Número:      V002
  Nombre:      paveros_recambios_fase1_2_instances_lifecycle
  Fecha:       2026-05-17
  Autores:     Opus (análisis + diseño arquitectónico) +
               Sonnet (implementación SQL + idempotencia)
  ADR:         ADR-004-paveros-recambios-fundacional (accepted 2026-05-17)
  Director:    Xavier Fontcuberta (firma 2026-05-17)

  Alcance Sprint 1.2:
    - EXTENSIÓN de engineering.component_instances (tabla PaverBD heredada)
      SIEMPRE CASO B (ALTER ADD): la tabla hereda de PaverBD y EXISTE en STAGING
    - Columnas PaverOS añadidas (decisiones 9, 10, 12, 13, 14 ADR-004):
        minimum_safe_length_mm    — Decisión 9 (auto-scrap; NO existe en PaverBD heredado)
        grinding_offset_mm        — Decisión 12 (medición regrind obligatoria, Rol 26)
        quality_status            — Decisión 10 (Quality_Hold default)
        released_by_user_id       — Decisión 10
        released_at               — Decisión 10
        released_certificate_path — Decisión 14 (validada por trigger, no constraint)
        rejected_by_user_id       — audit rechazo
        rejected_at               — audit rechazo
        rejected_reason           — audit rechazo
        manufacturer_id           — Decisión 13 (NULL transitorio en BD con datos)
        scrapped_at               — trigger auto-scrap
        scrapped_reason           — trigger auto-scrap
        scrapped_by               — trigger auto-scrap ('system_auto' o user_id)
    - CONSTRAINT chk_quality_released (integridad liberación; released_certificate_path
      se valida en trigger según Decisión 14 — solo externos)
    - FK activada: master.code_translations.instance_id → component_instances.id
    - 3 triggers de seguridad nuevos:
        tr_paveros_auto_scrap_below_safe_length   — Decisión 9
        tr_paveros_regrind_requires_measurement   — Decisión 12 (sobre lifecycle_log)
        tr_paveros_prevent_install_quality_hold   — Decisión 10
    - Trigger auditoría engineering.TR_component_instances_paveros_audit
      → nexus.change_log (solo 9 columnas PaverOS; las 26 heredadas ya auditadas)

  PK real de engineering.component_instances: columna `id` (UNIQUEIDENTIFIER)
  Columna barcode: `barcode_id` (NVARCHAR, UNIQUE)

  Normas obligatorias:
    - IDEMPOTENTE: IF NOT EXISTS antes de cada CREATE / IF EXISTS antes de ALTER
    - ADITIVO: nunca DROP ni modificación de columnas PaverBD existentes
    - ATÓMICO: SET XACT_ABORT ON + BEGIN TRY/BEGIN TRANSACTION/COMMIT
    - MENSAJES: RAISERROR en castellano
    - COMENTARIOS: castellano

  Dependencias:
    - V001 ejecutado (master.manufacturers debe existir)
    - nexus.change_log debe existir (herencia PaverBD)
    - engineering schema debe existir (herencia PaverBD)
    - engineering.component_instances debe existir (herencia PaverBD — siempre)

  NO EJECUTAR contra PaverBD directamente. Solo archivo fuente.
================================================================================
*/

SET XACT_ABORT ON;
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

-- =============================================================================
-- BLOQUE 0: Verificación de dependencias previas
-- =============================================================================
BEGIN TRY
    BEGIN TRANSACTION;

    PRINT '=== PaverOS V002 Sprint 1.2 — Inicio migración instancias + ciclo vida ===';
    PRINT CONCAT('Fecha ejecución: ', CONVERT(NVARCHAR, SYSUTCDATETIME(), 126));

    -- Verificar que V001 se ejecutó (master.manufacturers debe existir)
    IF NOT EXISTS (
        SELECT 1 FROM sys.tables t
        JOIN sys.schemas s ON t.schema_id = s.schema_id
        WHERE s.name = 'master' AND t.name = 'manufacturers'
    )
    BEGIN
        RAISERROR(N'[V002 ERROR] master.manufacturers no existe. Ejecutar V001 UP primero.', 16, 1);
        RETURN;
    END

    -- Verificar que engineering.component_instances existe (debe heredar de PaverBD)
    IF NOT EXISTS (
        SELECT 1 FROM sys.tables t
        JOIN sys.schemas s ON t.schema_id = s.schema_id
        WHERE s.name = 'engineering' AND t.name = 'component_instances'
    )
    BEGIN
        RAISERROR(
            N'[V002 ERROR] engineering.component_instances NO existe. Esta tabla debe existir en PaverBD heredada. Verificar estado del STAGING antes de continuar.',
            16, 1
        );
        RETURN;
    END
    ELSE
        PRINT '[V002] engineering.component_instances verificada — heredada PaverBD.';

    -- Verificar que nexus.change_log existe (herencia PaverBD)
    IF NOT EXISTS (
        SELECT 1 FROM sys.tables t
        JOIN sys.schemas s ON t.schema_id = s.schema_id
        WHERE s.name = 'nexus' AND t.name = 'change_log'
    )
    BEGIN
        RAISERROR(
            N'[V002 ERROR] nexus.change_log no existe. Esta tabla debe existir en PaverBD heredada. Triggers de auditoría no funcionarán.',
            16, 1
        );
        RETURN;
    END
    ELSE
        PRINT '[V002] nexus.change_log verificado — heredado PaverBD.';

    COMMIT TRANSACTION;

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT '=== ERROR en V002 BLOQUE 0 — ROLLBACK ===';
    THROW;
END CATCH;
GO

-- =============================================================================
-- BLOQUE 1: engineering.component_instances — ALTER TABLE ADD columnas PaverOS
-- La tabla SIEMPRE existe (heredada de PaverBD). Solo añadimos columnas nuevas.
-- PK real: columna `id` (UNIQUEIDENTIFIER)
-- Barcode real: columna `barcode_id` (NVARCHAR, UNIQUE)
-- NUNCA se modifica ni elimina ninguna columna PaverBD existente.
-- =============================================================================
-- NOTA: SQL Server valida columnas en tiempo de compilación de cada batch.
-- Por eso ALTER ADD column y CONSTRAINT/INDEX que la referencien deben estar
-- en BATCHES SEPARADOS (con GO entre medias). Sin BEGIN TRY/CATCH abrazador.

PRINT '[V002] BLOQUE 1: Añadiendo columnas PaverOS a engineering.component_instances...';
GO

-- BATCH 1.1 — minimum_safe_length_mm (Decisión 9)
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('engineering.component_instances') AND name = 'minimum_safe_length_mm')
    ALTER TABLE engineering.component_instances ADD minimum_safe_length_mm DECIMAL(10, 3) NULL;
GO

-- BATCH 1.2 — grinding_offset_mm (Decisión 12)
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('engineering.component_instances') AND name = 'grinding_offset_mm')
    ALTER TABLE engineering.component_instances ADD grinding_offset_mm DECIMAL(10, 3) NULL;
GO

-- BATCH 1.3 — quality_status (Decisión 10) con DEFAULT
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('engineering.component_instances') AND name = 'quality_status')
    ALTER TABLE engineering.component_instances ADD quality_status NVARCHAR(20) NOT NULL CONSTRAINT DF_ci_quality_status DEFAULT 'quality_hold';
GO

-- BATCH 1.4 — CHECK quality_status (referencia columna recién creada → batch separado)
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE parent_object_id = OBJECT_ID('engineering.component_instances') AND name = 'CK_component_instances_quality_status')
    ALTER TABLE engineering.component_instances ADD CONSTRAINT CK_component_instances_quality_status CHECK (quality_status IN ('quality_hold', 'released', 'rejected'));
GO

-- BATCH 1.5 — released_by_user_id (Decisión 10)
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('engineering.component_instances') AND name = 'released_by_user_id')
    ALTER TABLE engineering.component_instances ADD released_by_user_id UNIQUEIDENTIFIER NULL;
GO

-- BATCH 1.6 — released_at (Decisión 10)
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('engineering.component_instances') AND name = 'released_at')
    ALTER TABLE engineering.component_instances ADD released_at DATETIME2 NULL;
GO

-- BATCH 1.7 — released_certificate_path (Decisión 14)
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('engineering.component_instances') AND name = 'released_certificate_path')
    ALTER TABLE engineering.component_instances ADD released_certificate_path NVARCHAR(500) NULL;
GO

-- BATCH 1.8 — rejected_by_user_id
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('engineering.component_instances') AND name = 'rejected_by_user_id')
    ALTER TABLE engineering.component_instances ADD rejected_by_user_id UNIQUEIDENTIFIER NULL;
GO

-- BATCH 1.9 — rejected_at
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('engineering.component_instances') AND name = 'rejected_at')
    ALTER TABLE engineering.component_instances ADD rejected_at DATETIME2 NULL;
GO

-- BATCH 1.10 — rejected_reason
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('engineering.component_instances') AND name = 'rejected_reason')
    ALTER TABLE engineering.component_instances ADD rejected_reason NVARCHAR(500) NULL;
GO

-- BATCH 1.11 — manufacturer_id (Decisión 13, NULL transitorio)
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('engineering.component_instances') AND name = 'manufacturer_id')
    ALTER TABLE engineering.component_instances ADD manufacturer_id UNIQUEIDENTIFIER NULL;
GO

-- BATCH 1.12 — FK manufacturer_id → master.manufacturers (referencia columna recién creada)
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_ci_manufacturer' AND parent_object_id = OBJECT_ID('engineering.component_instances'))
    ALTER TABLE engineering.component_instances ADD CONSTRAINT FK_ci_manufacturer FOREIGN KEY (manufacturer_id) REFERENCES master.manufacturers (manufacturer_id);
GO

-- BATCH 1.13 — scrapped_at
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('engineering.component_instances') AND name = 'scrapped_at')
    ALTER TABLE engineering.component_instances ADD scrapped_at DATETIME2 NULL;
GO

-- BATCH 1.14 — scrapped_reason
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('engineering.component_instances') AND name = 'scrapped_reason')
    ALTER TABLE engineering.component_instances ADD scrapped_reason NVARCHAR(500) NULL;
GO

-- BATCH 1.15 — scrapped_by
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('engineering.component_instances') AND name = 'scrapped_by')
    ALTER TABLE engineering.component_instances ADD scrapped_by NVARCHAR(50) NULL;
GO

-- BATCH 1.16 — chk_quality_released (referencia 3 columnas recién creadas)
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE parent_object_id = OBJECT_ID('engineering.component_instances') AND name = 'chk_quality_released')
    ALTER TABLE engineering.component_instances ADD CONSTRAINT chk_quality_released CHECK (quality_status != 'released' OR (released_by_user_id IS NOT NULL AND released_at IS NOT NULL));
GO

-- BATCH 1.17 — IX_ci_quality_status (referencia columnas recién creadas)
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE object_id = OBJECT_ID('engineering.component_instances') AND name = 'IX_ci_quality_status')
    CREATE INDEX IX_ci_quality_status ON engineering.component_instances (quality_status) INCLUDE (id, barcode_id, released_at);
GO

-- BATCH 1.18 — IX_ci_manufacturer_id (referencia columna recién creada)
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE object_id = OBJECT_ID('engineering.component_instances') AND name = 'IX_ci_manufacturer_id')
    CREATE INDEX IX_ci_manufacturer_id ON engineering.component_instances (manufacturer_id) WHERE manufacturer_id IS NOT NULL;
GO

PRINT '[V002] BLOQUE 1 completado — 13 columnas PaverOS + 2 CHECK + 1 FK + 2 índices.';
GO

-- =============================================================================
-- BLOQUE 2: Activar FK de master.code_translations → component_instances
-- V001 dejó la FK pendiente (TODO Sprint 1.2). Ahora la activamos.
-- FK referencia a engineering.component_instances.id (PK real de la tabla)
-- Idempotente: si ya existe, no hace nada.
-- =============================================================================
BEGIN TRY
    BEGIN TRANSACTION;

    IF EXISTS (
        SELECT 1 FROM sys.tables t
        JOIN sys.schemas s ON t.schema_id = s.schema_id
        WHERE s.name = 'master' AND t.name = 'code_translations'
    )
    BEGIN
        IF NOT EXISTS (
            SELECT 1 FROM sys.foreign_keys
            WHERE parent_object_id = OBJECT_ID('master.code_translations')
              AND name = 'FK_code_translations_instance'
        )
        BEGIN
            ALTER TABLE master.code_translations
                ADD CONSTRAINT FK_code_translations_instance
                    FOREIGN KEY (instance_id)
                    REFERENCES engineering.component_instances (id);
            PRINT '[V002] FK FK_code_translations_instance activada (código Smart ↔ instancia).';
        END
        ELSE
            PRINT '[V002] FK FK_code_translations_instance ya existía — omitida.';
    END
    ELSE
        PRINT '[V002] master.code_translations no existe — FK no aplicada.';

    COMMIT TRANSACTION;
    PRINT '[V002] BLOQUE 2 completado — FK code_translations → component_instances.id.';

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT '=== ERROR en V002 BLOQUE 2 — ROLLBACK ===';
    THROW;
END CATCH;
GO

-- =============================================================================
-- BLOQUE 3: Triggers de seguridad — decisiones 9, 10, 12 ADR-004
-- Norma PaverOS: automatización máxima — el humano NO puede cometer el error
--
-- PK referenciada en todos los triggers: columna `id`
-- Barcode referenciado: columna `barcode_id`
-- =============================================================================

-- ----------------------------------------------------------------------------
-- 3a. tr_paveros_auto_scrap_below_safe_length
-- Decisión 9 ADR-004: Auto-scrap si current_length_mm < minimum_safe_length_mm
-- Sin intervención humana. Invariante INV-PAVEROS-003.
-- Actualiza status='scrapped', scrapped_at, scrapped_reason, scrapped_by.
-- ----------------------------------------------------------------------------
IF EXISTS (
    SELECT 1 FROM sys.triggers t
    JOIN sys.tables tbl ON t.parent_id = tbl.object_id
    JOIN sys.schemas s ON tbl.schema_id = s.schema_id
    WHERE s.name = 'engineering' AND tbl.name = 'component_instances'
      AND t.name = 'tr_paveros_auto_scrap_below_safe_length'
)
    DROP TRIGGER engineering.tr_paveros_auto_scrap_below_safe_length;
GO

CREATE TRIGGER engineering.tr_paveros_auto_scrap_below_safe_length
ON engineering.component_instances
AFTER UPDATE
AS
/*
  Trigger de seguridad — Decisión 9 ADR-004.
  Si una actualización deja current_length_mm por debajo de minimum_safe_length_mm,
  el sistema fuerza automáticamente status='scrapped', registra scrapped_at,
  scrapped_reason='AUTO: longitud por debajo de límite seguridad', scrapped_by='system_auto'
  y deja trazabilidad en nexus.change_log.

  Invariante INV-PAVEROS-003: 0 instancias con current_length < minimum_safe y
  status != 'scrapped'.

  PK de la tabla: columna `id` (UNIQUEIDENTIFIER)
  Auditoría: escribe en nexus.change_log con action_type='AUTO_SCRAP_SAFETY'.
*/
BEGIN
    SET NOCOUNT ON;

    -- Detectar filas donde la longitud actual es insegura Y el status no es ya 'scrapped'
    IF EXISTS (
        SELECT 1 FROM inserted i
        WHERE i.current_length_mm IS NOT NULL
          AND i.minimum_safe_length_mm IS NOT NULL
          AND i.current_length_mm < i.minimum_safe_length_mm
          AND i.status != 'scrapped'
    )
    BEGIN
        -- Forzar status='scrapped' + campos de trazabilidad scrapped_*
        UPDATE engineering.component_instances
        SET
            status          = 'scrapped',
            scrapped_at     = SYSUTCDATETIME(),
            scrapped_reason = N'AUTO: longitud por debajo de límite seguridad',
            scrapped_by     = 'system_auto'
        WHERE id IN (
            SELECT i.id FROM inserted i
            WHERE i.current_length_mm IS NOT NULL
              AND i.minimum_safe_length_mm IS NOT NULL
              AND i.current_length_mm < i.minimum_safe_length_mm
              AND i.status != 'scrapped'
        );

        -- Registrar auto-scrap en nexus.change_log (trazabilidad IATF 16949)
        INSERT INTO nexus.change_log (
            table_schema, table_name, pk_value, action_type,
            column_name, old_value, new_value, changed_by, company_id
        )
        SELECT
            'engineering',
            'component_instances',
            CAST(i.id AS NVARCHAR(40)),
            'AUTO_SCRAP_SAFETY',
            'status+current_length_mm',
            CONCAT(
                'status=', i.status,
                '|current_length_mm=', CAST(i.current_length_mm AS NVARCHAR(20)),
                '|minimum_safe=', CAST(i.minimum_safe_length_mm AS NVARCHAR(20))
            ),
            CONCAT(
                'status=scrapped',
                '|motivo=longitud_por_debajo_de_limite_seguro',
                '|scrapped_by=system_auto',
                '|current_length_mm=', CAST(i.current_length_mm AS NVARCHAR(20)),
                '|minimum_safe=', CAST(i.minimum_safe_length_mm AS NVARCHAR(20))
            ),
            NULL,
            NULL
        FROM inserted i
        WHERE i.current_length_mm IS NOT NULL
          AND i.minimum_safe_length_mm IS NOT NULL
          AND i.current_length_mm < i.minimum_safe_length_mm
          AND i.status != 'scrapped';

        PRINT '[SEGURIDAD PAVEROS] Auto-scrap aplicado: componente(s) con longitud por debajo del límite seguro.';
    END
END;
GO

PRINT '[V002] Trigger engineering.tr_paveros_auto_scrap_below_safe_length creado.';
GO

-- ----------------------------------------------------------------------------
-- 3b. tr_paveros_regrind_requires_measurement
-- Decisión 12 ADR-004: evento regrind en component_lifecycle_log requiere
-- new_current_length_mm en el JSON event_data.
--
-- NOTA: Este trigger se aplica sobre engineering.component_lifecycle_log
-- (tabla PaverBD existente). Si NO existe, el trigger se difiere a Sprint 1.3+
-- y se documenta como TODO.
-- ----------------------------------------------------------------------------

-- Verificar existencia de la tabla objetivo antes de crear el trigger
IF EXISTS (
    SELECT 1 FROM sys.tables t
    JOIN sys.schemas s ON t.schema_id = s.schema_id
    WHERE s.name = 'engineering' AND t.name = 'component_lifecycle_log'
)
BEGIN
    -- Eliminar trigger previo si existe
    IF EXISTS (
        SELECT 1 FROM sys.triggers t
        JOIN sys.tables tbl ON t.parent_id = tbl.object_id
        JOIN sys.schemas s ON tbl.schema_id = s.schema_id
        WHERE s.name = 'engineering' AND tbl.name = 'component_lifecycle_log'
          AND t.name = 'tr_paveros_regrind_requires_measurement'
    )
    BEGIN
        EXEC('DROP TRIGGER engineering.tr_paveros_regrind_requires_measurement');
        PRINT '[V002] Trigger tr_paveros_regrind_requires_measurement (previo) eliminado para recrear.';
    END

    EXEC('
CREATE TRIGGER engineering.tr_paveros_regrind_requires_measurement
ON engineering.component_lifecycle_log
INSTEAD OF INSERT
AS
/*
  Trigger de bloqueo — Decisión 12 ADR-004.
  Intercepta todo INSERT en engineering.component_lifecycle_log.
  Si event_type = ''regrind'' y el JSON de event_data NO contiene la clave
  ''new_current_length_mm'' → ROLLBACK con RAISERROR en castellano.

  Invariante INV-PAVEROS-004: 100% de eventos regrind tienen new_current_length_mm.

  Para eventos distintos de ''regrind'', el INSERT continúa normalmente.
*/
BEGIN
    SET NOCOUNT ON;

    -- Bloquear inserción de eventos regrind sin medición
    IF EXISTS (
        SELECT 1 FROM inserted i
        WHERE i.event_type = ''regrind''
          AND (
              i.event_data IS NULL
              OR JSON_VALUE(i.event_data, ''$.new_current_length_mm'') IS NULL
          )
    )
    BEGIN
        RAISERROR(N''[PaverOS BLOQUEO] Decisión 12 ADR-004: regrind requiere medición. event_data debe contener new_current_length_mm como JSON. Contactar con Rol 26 (Mecanización).'', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END

    -- Para todos los demás eventos (incluidos regrind válidos), insertar normalmente
    INSERT INTO engineering.component_lifecycle_log
    SELECT * FROM inserted;
END;
    ');
    PRINT '[V002] Trigger engineering.tr_paveros_regrind_requires_measurement creado sobre component_lifecycle_log.';
END
ELSE
BEGIN
    PRINT '[V002] AVISO: engineering.component_lifecycle_log no existe en este entorno.';
    PRINT '[V002] TODO Sprint 1.3+: Crear tr_paveros_regrind_requires_measurement cuando exista la tabla.';
    PRINT '[V002] Decisión 12 ADR-004 parcialmente enforced hasta Sprint 1.3.';
END
GO

-- ----------------------------------------------------------------------------
-- 3c. tr_paveros_prevent_install_quality_hold
-- Decisión 10 ADR-004: Bloquea instalación de componente en Quality_Hold
-- Un componente con quality_status != 'released' NO puede tener installed_at NOT NULL.
-- Lógica: si installed_at pasa de NULL (DELETED) a NOT NULL (INSERTED) y
--         quality_status != 'released' → ROLLBACK.
-- ----------------------------------------------------------------------------
IF EXISTS (
    SELECT 1 FROM sys.triggers t
    JOIN sys.tables tbl ON t.parent_id = tbl.object_id
    JOIN sys.schemas s ON tbl.schema_id = s.schema_id
    WHERE s.name = 'engineering' AND tbl.name = 'component_instances'
      AND t.name = 'tr_paveros_prevent_install_quality_hold'
)
    DROP TRIGGER engineering.tr_paveros_prevent_install_quality_hold;
GO

CREATE TRIGGER engineering.tr_paveros_prevent_install_quality_hold
ON engineering.component_instances
AFTER UPDATE
AS
/*
  Trigger de bloqueo — Decisión 10 ADR-004.
  Impide que un componente con quality_status != 'released' sea instalado.

  La instalación se detecta por: installed_at pasa de NULL (deleted) a NOT NULL (inserted).
  Si ocurre esa transición AND quality_status != 'released' → BLOQUEAR.

  PK de la tabla: columna `id`
  Auditoría del intento bloqueado: escribe en nexus.change_log.

  Norma constitucional Error Cero: el operario no puede cometer este error
  ni accidentalmente.
*/
BEGIN
    SET NOCOUNT ON;

    IF EXISTS (
        SELECT 1
        FROM inserted i
        JOIN deleted d ON d.id = i.id
        WHERE d.installed_at IS NULL       -- antes: no instalado
          AND i.installed_at IS NOT NULL   -- ahora: se intenta instalar
          AND i.quality_status != 'released'
    )
    BEGIN
        -- Registrar intento bloqueado en nexus.change_log (trazabilidad IATF)
        BEGIN TRY
            INSERT INTO nexus.change_log (
                table_schema, table_name, pk_value, action_type,
                column_name, old_value, new_value, changed_by, company_id
            )
            SELECT
                'engineering',
                'component_instances',
                CAST(i.id AS NVARCHAR(40)),
                'BLOCKED_INSTALL_QUALITY_HOLD',
                'installed_at+quality_status',
                NULL,
                CONCAT(
                    'intento_instalar|quality_status=', i.quality_status,
                    '|barcode_id=', ISNULL(i.barcode_id, '(sin barcode_id)')
                ),
                NULL,
                NULL
            FROM inserted i
            JOIN deleted d ON d.id = i.id
            WHERE d.installed_at IS NULL
              AND i.installed_at IS NOT NULL
              AND i.quality_status != 'released';
        END TRY
        BEGIN CATCH
            -- El log no debe impedir que el RAISERROR llegue al usuario
            NULL;
        END CATCH;

        RAISERROR(N'[PaverOS BLOQUEO] Decisión 10 ADR-004: No se puede instalar un componente que no ha sido liberado por Calidad. quality_status debe ser released antes de asignar installed_at. Contactar con Rol 8 (Calidad) o Rol 24 (Calidad Automotriz IATF).', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END
END;
GO

PRINT '[V002] Trigger engineering.tr_paveros_prevent_install_quality_hold creado.';
GO

-- =============================================================================
-- BLOQUE 4: Trigger auditoría → nexus.change_log
-- Registra INSERT, UPDATE, DELETE en engineering.component_instances.
-- SOLO audita las columnas PaverOS nuevas (las 26 heredadas PaverBD ya tienen
-- sus propios triggers de auditoría desde las migraciones PaverBD 1-226).
-- PK: columna `id`; barcode: columna `barcode_id`
-- =============================================================================
IF EXISTS (
    SELECT 1 FROM sys.triggers t
    JOIN sys.tables tbl ON t.parent_id = tbl.object_id
    JOIN sys.schemas s ON tbl.schema_id = s.schema_id
    WHERE s.name = 'engineering' AND tbl.name = 'component_instances'
      AND t.name = 'TR_component_instances_paveros_audit'
)
    DROP TRIGGER engineering.TR_component_instances_paveros_audit;
GO

CREATE TRIGGER engineering.TR_component_instances_paveros_audit
ON engineering.component_instances
AFTER INSERT, UPDATE, DELETE
AS
/*
  Trigger de auditoría PaverOS — V002 Sprint 1.2.
  Registra cambios en las 13 columnas PaverOS nuevas → nexus.change_log.
  Patrón heredado de Migración 171 PaverBD + ADR-003 lección.

  Columnas PaverOS auditadas:
    minimum_safe_length_mm, grinding_offset_mm,
    quality_status, released_by_user_id, released_at, released_certificate_path,
    rejected_by_user_id, rejected_at, rejected_reason,
    manufacturer_id, scrapped_at, scrapped_reason, scrapped_by

  PK referenciada: columna `id` (NO instance_id)
  Barcode referenciado: columna `barcode_id` (NO barcode)

  NOTA: Los triggers de seguridad (auto_scrap, prevent_install) también escriben
  al change_log con action_type específico. Este trigger captura el historial
  general INSERT/UPDATE/DELETE de las columnas PaverOS.
*/
BEGIN
    SET NOCOUNT ON;

    -- INSERT de nueva fila
    IF EXISTS (SELECT 1 FROM inserted) AND NOT EXISTS (SELECT 1 FROM deleted)
    BEGIN
        INSERT INTO nexus.change_log (
            table_schema, table_name, pk_value, action_type,
            column_name, old_value, new_value, changed_by, company_id
        )
        SELECT
            'engineering',
            'component_instances',
            CAST(i.id AS NVARCHAR(40)),
            'INSERT_PAVEROS',
            'columnas_paveros_nuevas',
            NULL,
            CONCAT(
                'barcode_id=', ISNULL(i.barcode_id, '(null)'),
                '|quality_status=', ISNULL(i.quality_status, '(null)'),
                '|minimum_safe_length_mm=', ISNULL(CAST(i.minimum_safe_length_mm AS NVARCHAR(20)), 'NULL'),
                '|manufacturer_id=', ISNULL(CAST(i.manufacturer_id AS NVARCHAR(40)), 'NULL')
            ),
            NULL,
            NULL
        FROM inserted i;
    END

    -- UPDATE de columnas PaverOS (solo si cambiaron valores relevantes)
    IF EXISTS (SELECT 1 FROM inserted) AND EXISTS (SELECT 1 FROM deleted)
    BEGIN
        INSERT INTO nexus.change_log (
            table_schema, table_name, pk_value, action_type,
            column_name, old_value, new_value, changed_by, company_id
        )
        SELECT
            'engineering',
            'component_instances',
            CAST(i.id AS NVARCHAR(40)),
            'UPDATE_PAVEROS',
            'columnas_paveros_nuevas',
            CONCAT(
                'quality_status=', ISNULL(d.quality_status, 'NULL'),
                '|minimum_safe_length_mm=', ISNULL(CAST(d.minimum_safe_length_mm AS NVARCHAR(20)), 'NULL'),
                '|grinding_offset_mm=', ISNULL(CAST(d.grinding_offset_mm AS NVARCHAR(20)), 'NULL'),
                '|scrapped_by=', ISNULL(d.scrapped_by, 'NULL')
            ),
            CONCAT(
                'quality_status=', ISNULL(i.quality_status, 'NULL'),
                '|minimum_safe_length_mm=', ISNULL(CAST(i.minimum_safe_length_mm AS NVARCHAR(20)), 'NULL'),
                '|grinding_offset_mm=', ISNULL(CAST(i.grinding_offset_mm AS NVARCHAR(20)), 'NULL'),
                '|scrapped_by=', ISNULL(i.scrapped_by, 'NULL')
            ),
            NULL,
            NULL
        FROM inserted i
        JOIN deleted d ON d.id = i.id
        WHERE
            -- Solo registrar si cambió alguna columna PaverOS
            ISNULL(i.quality_status, '')               != ISNULL(d.quality_status, '')
            OR ISNULL(i.minimum_safe_length_mm, -1)    != ISNULL(d.minimum_safe_length_mm, -1)
            OR ISNULL(i.grinding_offset_mm, -1)        != ISNULL(d.grinding_offset_mm, -1)
            OR ISNULL(i.released_by_user_id, 0x00)     != ISNULL(d.released_by_user_id, 0x00)
            OR ISNULL(CAST(i.released_at AS NVARCHAR(30)), '') != ISNULL(CAST(d.released_at AS NVARCHAR(30)), '')
            OR ISNULL(i.released_certificate_path, '') != ISNULL(d.released_certificate_path, '')
            OR ISNULL(i.rejected_by_user_id, 0x00)     != ISNULL(d.rejected_by_user_id, 0x00)
            OR ISNULL(CAST(i.rejected_at AS NVARCHAR(30)), '') != ISNULL(CAST(d.rejected_at AS NVARCHAR(30)), '')
            OR ISNULL(i.rejected_reason, '')            != ISNULL(d.rejected_reason, '')
            OR ISNULL(i.manufacturer_id, 0x00)          != ISNULL(d.manufacturer_id, 0x00)
            OR ISNULL(i.scrapped_by, '')                != ISNULL(d.scrapped_by, '');
    END

    -- DELETE (hard delete; PaverOS prefiere soft delete via status='scrapped'/'baja')
    IF NOT EXISTS (SELECT 1 FROM inserted) AND EXISTS (SELECT 1 FROM deleted)
    BEGIN
        INSERT INTO nexus.change_log (
            table_schema, table_name, pk_value, action_type,
            column_name, old_value, new_value, changed_by, company_id
        )
        SELECT
            'engineering',
            'component_instances',
            CAST(d.id AS NVARCHAR(40)),
            'DELETE_PAVEROS',
            'barcode_id+quality_status',
            CONCAT(
                'barcode_id=', ISNULL(d.barcode_id, '(null)'),
                '|quality_status=', ISNULL(d.quality_status, 'NULL')
            ),
            NULL,
            NULL,
            NULL
        FROM deleted d;
    END
END;
GO

PRINT '[V002] Trigger engineering.TR_component_instances_paveros_audit creado.';
GO

-- =============================================================================
-- BLOQUE 5: Verificación final del UP
-- =============================================================================
PRINT '=== Verificación final V002: columnas PaverOS en component_instances ===';

SELECT
    c.name AS columna,
    tp.name AS tipo,
    c.is_nullable,
    c.column_id
FROM sys.columns c
JOIN sys.types tp ON c.user_type_id = tp.user_type_id
WHERE c.object_id = OBJECT_ID('engineering.component_instances')
  AND c.name IN (
    'minimum_safe_length_mm',
    'grinding_offset_mm',
    'quality_status',
    'released_by_user_id',
    'released_at',
    'released_certificate_path',
    'rejected_by_user_id',
    'rejected_at',
    'rejected_reason',
    'manufacturer_id',
    'scrapped_at',
    'scrapped_reason',
    'scrapped_by'
  )
ORDER BY c.column_id;
-- Debe devolver 13 filas para confirmar éxito

PRINT '=== PaverOS V002 Sprint 1.2 completado. Ejecutar SEED a continuación. ===';
GO
