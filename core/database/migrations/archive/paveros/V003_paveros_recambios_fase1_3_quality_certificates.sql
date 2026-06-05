/*
================================================================================
  PaverOS — Migración V003 (Sprint 1.3) — Calidad + certificados
================================================================================
  Número:      V003
  Nombre:      paveros_recambios_fase1_3_quality_certificates
  Fecha:       2026-05-17
  Autores:     Opus (análisis + diseño arquitectónico) +
               Sonnet (implementación SQL + idempotencia)
  ADR:         ADR-004-paveros-recambios-fundacional (accepted 2026-05-17)
  Director:    Xavier Fontcuberta (firma 2026-05-17)

  Alcance Sprint 1.3:
    - EXTENSIÓN de quality.certificates (tabla PaverBD heredada, 19 columnas)
      SIEMPRE CASO B (ALTER ADD): la tabla hereda de PaverBD y EXISTE en STAGING
    - Columna PaverOS añadida (Decisión 14 ADR-004):
        applies_to_component_instance_id — vínculo certificado ↔ instancia componente
    - Tipos certificados canónicos IATF 16949 (Decisión 14):
        CK_certificates_type: material | heat_treatment | surface_treatment |
        dimensional | IATF_full | msa | calibration | other
    - 3 triggers de seguridad:
        tr_paveros_quality_release_requires_certificate (Decisión 14 — externo)
        tr_paveros_quality_release_requires_role        (Decisión 14 — Rol 8/24)
        TR_certificates_paveros_audit                   (auditoría → nexus.change_log)

  Esquema REAL verificado quality.certificates (19 columnas existentes):
    id, certificate_type, certificate_number, supplier_id, issue_date,
    expiry_date, file_path, file_hash, verified_by, verified_at,
    verification_status, notes, created_at, created_by, modified_at,
    modified_by, is_active, company_id, spare_part_id
  Columna file_hash ya existe — NO se añade file_sha256 (columna usada: file_hash)
  Columna spare_part_id ya existe — apunta a maintenance.spare_part_inventory.id
  FK supplier: master.suppliers.id (PK real, NO supplier_id)

  Columna NUEVA añadida por V003:
    applies_to_component_instance_id UNIQUEIDENTIFIER NULL
    FK → engineering.component_instances(id)

  Diferido a Sprint 1.6:
    applies_to_consumable_batch_id — tabla master.consumable_batches aún no existe

  PK real de quality.certificates: columna `id`
  PK real de engineering.component_instances: columna `id`

  Lecciones V002 aplicadas:
    1. RAISERROR sin concatenación + (siempre string literal única)
    2. GO entre ALTER ADD column y CHECK/FK/INDEX que la referencia
    3. Sin BEGIN TRY/CATCH abrazando ALTER ADD + CHECK referenciadores
    4. Cada ALTER ADD en su propio batch (separado por GO)

  Normas obligatorias:
    - IDEMPOTENTE: IF NOT EXISTS antes de cada CREATE / IF EXISTS antes de DROP
    - ADITIVO: nunca DROP ni modificación de columnas PaverBD existentes
    - SET XACT_ABORT ON + BEGIN TRANSACTION/COMMIT en bloques no-DDL
    - MENSAJES: RAISERROR en castellano
    - COMENTARIOS: castellano

  Dependencias:
    - V001 ejecutado (master schema, master.manufacturers)
    - V002 ejecutado (engineering.component_instances + columnas PaverOS)
    - quality.certificates debe existir (herencia PaverBD)
    - nexus.change_log debe existir (herencia PaverBD)
    - engineering.component_instances debe existir (herencia PaverBD + V002)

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

    PRINT '=== PaverOS V003 Sprint 1.3 — Inicio migración Calidad + certificados ===';
    PRINT CONCAT('Fecha ejecución: ', CONVERT(NVARCHAR, SYSUTCDATETIME(), 126));

    -- Verificar que V001 se ejecutó (master.manufacturers debe existir)
    IF NOT EXISTS (
        SELECT 1 FROM sys.tables t
        JOIN sys.schemas s ON t.schema_id = s.schema_id
        WHERE s.name = 'master' AND t.name = 'manufacturers'
    )
    BEGIN
        RAISERROR(N'[V003 ERROR] master.manufacturers no existe. Ejecutar V001 UP primero.', 16, 1);
        RETURN;
    END
    ELSE
        PRINT '[V003] master.manufacturers verificado (V001 OK).';

    -- Verificar que V002 se ejecutó (calidad quality_status debe existir en component_instances)
    IF NOT EXISTS (
        SELECT 1 FROM sys.columns
        WHERE object_id = OBJECT_ID('engineering.component_instances')
          AND name = 'quality_status'
    )
    BEGIN
        RAISERROR(N'[V003 ERROR] engineering.component_instances.quality_status no existe. Ejecutar V002 UP primero.', 16, 1);
        RETURN;
    END
    ELSE
        PRINT '[V003] engineering.component_instances.quality_status verificado (V002 OK).';

    -- Verificar que quality.certificates existe (herencia PaverBD — obligatorio)
    IF NOT EXISTS (
        SELECT 1 FROM sys.tables t
        JOIN sys.schemas s ON t.schema_id = s.schema_id
        WHERE s.name = 'quality' AND t.name = 'certificates'
    )
    BEGIN
        RAISERROR(N'[V003 ERROR] quality.certificates no existe. Esta tabla debe existir en PaverBD heredada. Verificar estado del STAGING antes de continuar.', 16, 1);
        RETURN;
    END
    ELSE
        PRINT '[V003] quality.certificates verificada — heredada PaverBD.';

    -- Verificar que engineering.component_instances existe (herencia PaverBD)
    IF NOT EXISTS (
        SELECT 1 FROM sys.tables t
        JOIN sys.schemas s ON t.schema_id = s.schema_id
        WHERE s.name = 'engineering' AND t.name = 'component_instances'
    )
    BEGIN
        RAISERROR(N'[V003 ERROR] engineering.component_instances no existe. Esta tabla debe existir en PaverBD heredada + V002.', 16, 1);
        RETURN;
    END
    ELSE
        PRINT '[V003] engineering.component_instances verificada.';

    -- Verificar que nexus.change_log existe (herencia PaverBD — triggers auditoría)
    IF NOT EXISTS (
        SELECT 1 FROM sys.tables t
        JOIN sys.schemas s ON t.schema_id = s.schema_id
        WHERE s.name = 'nexus' AND t.name = 'change_log'
    )
    BEGIN
        RAISERROR(N'[V003 ERROR] nexus.change_log no existe. Esta tabla debe existir en PaverBD heredada. Triggers de auditoría no funcionarán.', 16, 1);
        RETURN;
    END
    ELSE
        PRINT '[V003] nexus.change_log verificado — heredado PaverBD.';

    COMMIT TRANSACTION;
    PRINT '[V003] BLOQUE 0 completado — dependencias verificadas.';

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT '=== ERROR en V003 BLOQUE 0 — ROLLBACK ===';
    THROW;
END CATCH;
GO

-- =============================================================================
-- BLOQUE 1: quality.certificates — Extensión PaverOS
-- La tabla SIEMPRE existe (heredada de PaverBD). Solo añadimos columnas nuevas.
-- PK real: columna `id` (UNIQUEIDENTIFIER)
-- NUNCA se modifica ni elimina ninguna columna PaverBD existente (19 columnas).
-- NOTA SQL Server: cada ALTER ADD column en su propio batch (GO tras cada uno).
--   Las referencias (FK/CHECK/INDEX) a esa columna DEBEN ir en batch posterior.
--   Sin BEGIN TRY/CATCH abrazando los ALTER (rompe la regla de batch).
-- =============================================================================
PRINT '[V003] BLOQUE 1: Añadiendo columna PaverOS a quality.certificates...';
GO

-- BATCH 1.1 — applies_to_component_instance_id (Decisión 14 ADR-004)
-- Vínculo certificado ↔ instancia componente (NULL: el cert puede no estar
-- asociado aún a instancia, o estar vinculado solo a spare_part_id heredado)
IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('quality.certificates')
      AND name = 'applies_to_component_instance_id'
)
    ALTER TABLE quality.certificates
        ADD applies_to_component_instance_id UNIQUEIDENTIFIER NULL;
GO

-- BATCH 1.2 — FK → engineering.component_instances.id
-- Separado del ALTER ADD (lección V002 obligatoria: SQL Server valida en compilación del batch)
IF NOT EXISTS (
    SELECT 1 FROM sys.foreign_keys
    WHERE name = 'FK_certificates_component_instance'
      AND parent_object_id = OBJECT_ID('quality.certificates')
)
    ALTER TABLE quality.certificates
        ADD CONSTRAINT FK_certificates_component_instance
            FOREIGN KEY (applies_to_component_instance_id)
            REFERENCES engineering.component_instances(id);
GO

-- BATCH 1.3 — Índice filtrado sobre la nueva columna
-- WHERE NOT NULL: la mayoría de certs heredados no tienen instancia vinculada
-- → índice parcial muy eficiente para consultas de release validation
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE object_id = OBJECT_ID('quality.certificates')
      AND name = 'IX_certificates_component_instance'
)
    CREATE INDEX IX_certificates_component_instance
        ON quality.certificates(applies_to_component_instance_id)
        WHERE applies_to_component_instance_id IS NOT NULL;
GO

-- BATCH 1.4 — CHECK certificate_type valores canónicos (Decisión 14 IATF 16949)
-- Tipos: material | heat_treatment | surface_treatment | dimensional |
--        IATF_full | msa | calibration | other
-- Idempotente: solo añade si no existe el constraint
-- NOTA: No se sabe si certificate_type ya tiene CHECK en PaverBD heredado.
--   Si existe otro CHECK con nombre distinto, este convive sin conflicto.
IF NOT EXISTS (
    SELECT 1 FROM sys.check_constraints
    WHERE parent_object_id = OBJECT_ID('quality.certificates')
      AND name = 'CK_certificates_type'
)
    ALTER TABLE quality.certificates
        ADD CONSTRAINT CK_certificates_type
            CHECK (certificate_type IN (
                'material',
                'heat_treatment',
                'surface_treatment',
                'dimensional',
                'IATF_full',
                'msa',
                'calibration',
                'other'
            ));
GO

-- BATCH 1.5 — Índice de soporte sobre verification_status (columna heredada PaverBD)
-- Necesario para que el trigger tr_paveros_quality_release_requires_certificate
-- pueda hacer lookup eficiente: certificado válido para una instancia concreta
-- Solo se crea si no existe (puede venir de migración PaverBD anterior)
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE object_id = OBJECT_ID('quality.certificates')
      AND name = 'IX_certificates_verification_status'
)
    CREATE INDEX IX_certificates_verification_status
        ON quality.certificates(verification_status, applies_to_component_instance_id)
        WHERE is_active = 1;
GO

PRINT '[V003] BLOQUE 1 completado — 1 columna PaverOS + 1 FK + 1 CHECK + 2 índices.';
GO

-- =============================================================================
-- BLOQUE 2: Triggers de seguridad — Decisión 14 ADR-004
-- Norma PaverOS: automatización máxima — el humano NO puede cometer el error
--
-- PK referenciada quality.certificates: columna `id`
-- PK referenciada component_instances: columna `id`
-- RAISERROR siempre string literal única (sin concatenación +)
-- =============================================================================

-- ----------------------------------------------------------------------------
-- 2a. tr_paveros_quality_release_requires_certificate
-- Decisión 14 ADR-004: Bloquea release de componente EXTERNO sin certificado válido.
-- Trigger AFTER UPDATE ON engineering.component_instances.
--
-- Condición de bloqueo:
--   quality_status cambia de 'quality_hold' → 'released'
--   AND el fabricante (manufacturer_id) corresponde a tipo='external'
--   AND NO existe en quality.certificates ningún cert con:
--     applies_to_component_instance_id = i.id
--     AND verification_status = 'valid'
--     AND is_active = 1
--
-- Lógica "externo": manufacturer_id apunta a master.manufacturers donde
--   manufacturer_type = 'external'. Internos (talleres propios) pueden
--   liberarse sin certificado de proveedor.
--
-- NOTA: usa columna `id` (PK real), no barcode_id ni instance_id.
-- RAISERROR sin concatenación + (lección obligatoria V002).
-- ----------------------------------------------------------------------------
IF EXISTS (
    SELECT 1 FROM sys.triggers t
    JOIN sys.tables tbl ON t.parent_id = tbl.object_id
    JOIN sys.schemas s ON tbl.schema_id = s.schema_id
    WHERE s.name = 'engineering' AND tbl.name = 'component_instances'
      AND t.name = 'tr_paveros_quality_release_requires_certificate'
)
    DROP TRIGGER engineering.tr_paveros_quality_release_requires_certificate;
GO

CREATE TRIGGER engineering.tr_paveros_quality_release_requires_certificate
ON engineering.component_instances
AFTER UPDATE
AS
/*
  Trigger de bloqueo — Decisión 14 ADR-004 (V003 Sprint 1.3).
  Impide que un componente EXTERNO sea liberado por Calidad sin certificado válido.

  Comprobación:
    - quality_status: 'quality_hold' → 'released' (transición de liberación)
    - manufacturer_id → master.manufacturers.manufacturer_type = 'external'
    - quality.certificates: debe existir 1 cert con applies_to_component_instance_id=i.id
      AND verification_status='valid' AND is_active=1

  Invariante INV-PAVEROS-002: 100% de recambios externos tienen certificado adjunto.

  PK engineering.component_instances: columna `id`
  RAISERROR: string literal única, sin concatenación +
*/
BEGIN
    SET NOCOUNT ON;

    -- Detectar filas donde:
    -- 1. La transición es quality_hold → released (liberación)
    -- 2. El fabricante es tipo 'external'
    -- 3. NO existe certificado válido vinculado a esta instancia
    IF EXISTS (
        SELECT 1
        FROM inserted i
        JOIN deleted d ON d.id = i.id
        WHERE d.quality_status = 'quality_hold'
          AND i.quality_status = 'released'
          AND i.manufacturer_id IS NOT NULL
          AND EXISTS (
              SELECT 1 FROM master.manufacturers m
              WHERE m.manufacturer_id = i.manufacturer_id
                AND m.manufacturer_type = 'external'
          )
          AND NOT EXISTS (
              SELECT 1 FROM quality.certificates c
              WHERE c.applies_to_component_instance_id = i.id
                AND c.verification_status = 'valid'
                AND c.is_active = 1
          )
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
                'BLOCKED_RELEASE_NO_CERT',
                'quality_status',
                'quality_hold',
                CONCAT(
                    'intento_released|sin_certificado_valido',
                    '|manufacturer_id=', ISNULL(CAST(i.manufacturer_id AS NVARCHAR(40)), 'NULL')
                ),
                NULL,
                NULL
            FROM inserted i
            JOIN deleted d ON d.id = i.id
            WHERE d.quality_status = 'quality_hold'
              AND i.quality_status = 'released'
              AND i.manufacturer_id IS NOT NULL
              AND EXISTS (
                  SELECT 1 FROM master.manufacturers m
                  WHERE m.manufacturer_id = i.manufacturer_id
                    AND m.manufacturer_type = 'external'
              )
              AND NOT EXISTS (
                  SELECT 1 FROM quality.certificates c
                  WHERE c.applies_to_component_instance_id = i.id
                    AND c.verification_status = 'valid'
                    AND c.is_active = 1
              );
        END TRY
        BEGIN CATCH
            -- El log no debe impedir que el RAISERROR llegue al usuario
            NULL;
        END CATCH;

        RAISERROR(N'[PaverOS BLOQUEO] Decisión 14 ADR-004: No se puede liberar un componente externo sin certificado de calidad válido. Adjuntar certificado en quality.certificates con verification_status=valid antes de liberar. Contactar con Rol 8 (Calidad) o Rol 29 (Calidad Externo).', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END
END;
GO

PRINT '[V003] Trigger engineering.tr_paveros_quality_release_requires_certificate creado.';
GO

-- ----------------------------------------------------------------------------
-- 2b. tr_paveros_quality_release_requires_role
-- Decisión 14 ADR-004: Solo usuarios con rol CALIDAD_IATF (Rol 24) o
-- CALIDAD_RESPONSABLE (Rol 8) pueden liberar un componente.
-- Trigger AFTER UPDATE ON engineering.component_instances.
--
-- Condición de bloqueo:
--   quality_status cambia de 'quality_hold' → 'released'
--   AND i.released_by_user_id NO tiene rol 'CALIDAD_IATF' NI 'CALIDAD_RESPONSABLE'
--     en master.user_roles
--
-- SKIP AUTOMÁTICO si master.users o master.user_roles no existen:
--   El trigger se crea siempre, pero internamente verifica si las tablas
--   existen antes de consultar. Si no existen → WARN en change_log + PASS.
-- ----------------------------------------------------------------------------
IF EXISTS (
    SELECT 1 FROM sys.triggers t
    JOIN sys.tables tbl ON t.parent_id = tbl.object_id
    JOIN sys.schemas s ON tbl.schema_id = s.schema_id
    WHERE s.name = 'engineering' AND tbl.name = 'component_instances'
      AND t.name = 'tr_paveros_quality_release_requires_role'
)
    DROP TRIGGER engineering.tr_paveros_quality_release_requires_role;
GO

CREATE TRIGGER engineering.tr_paveros_quality_release_requires_role
ON engineering.component_instances
AFTER UPDATE
AS
/*
  Trigger de bloqueo — Decisión 14 ADR-004 (V003 Sprint 1.3).
  Solo usuarios con rol CALIDAD_IATF (Rol 24) o CALIDAD_RESPONSABLE (Rol 8)
  pueden marcar quality_status = 'released'.

  Si master.users o master.user_roles no existen en este entorno:
    → El trigger registra WARN en nexus.change_log y PERMITE la operación
      (modo degradado documentado, revisable en Sprint 1.7 cuando existan tablas).

  PK engineering.component_instances: columna `id`
  Columna de autor: released_by_user_id (UUID del usuario que libera)
  RAISERROR: string literal única, sin concatenación +
*/
BEGIN
    SET NOCOUNT ON;

    -- Solo actuar en transición quality_hold → released
    IF NOT EXISTS (
        SELECT 1
        FROM inserted i
        JOIN deleted d ON d.id = i.id
        WHERE d.quality_status = 'quality_hold'
          AND i.quality_status = 'released'
    )
        RETURN;

    -- Verificar si master.user_roles existe
    IF NOT EXISTS (
        SELECT 1 FROM sys.tables t
        JOIN sys.schemas s ON t.schema_id = s.schema_id
        WHERE s.name = 'master' AND t.name = 'user_roles'
    )
    BEGIN
        -- Modo degradado: tablas de roles no existen aún (Sprint 1.7 pendiente)
        -- Registrar advertencia en change_log para trazabilidad IATF
        BEGIN TRY
            INSERT INTO nexus.change_log (
                table_schema, table_name, pk_value, action_type,
                column_name, old_value, new_value, changed_by, company_id
            )
            SELECT
                'engineering',
                'component_instances',
                CAST(i.id AS NVARCHAR(40)),
                'WARN_RELEASE_ROLE_UNVERIFIED',
                'quality_status',
                'quality_hold',
                'released|master.user_roles no existe aun (Sprint 1.7 pendiente)|rol no verificado',
                NULL,
                NULL
            FROM inserted i
            JOIN deleted d ON d.id = i.id
            WHERE d.quality_status = 'quality_hold'
              AND i.quality_status = 'released';
        END TRY
        BEGIN CATCH
            NULL;
        END CATCH;
        -- SKIP: se permite la liberación sin verificar rol
        RETURN;
    END

    -- master.user_roles existe: verificar que released_by_user_id tiene rol de Calidad
    IF EXISTS (
        SELECT 1
        FROM inserted i
        JOIN deleted d ON d.id = i.id
        WHERE d.quality_status = 'quality_hold'
          AND i.quality_status = 'released'
          AND (
              i.released_by_user_id IS NULL
              OR NOT EXISTS (
                  SELECT 1 FROM master.user_roles ur
                  WHERE ur.user_id = i.released_by_user_id
                    AND ur.role_name IN ('CALIDAD_IATF', 'CALIDAD_RESPONSABLE')
                    AND (ur.is_active IS NULL OR ur.is_active = 1)
              )
          )
    )
    BEGIN
        -- Registrar intento bloqueado en nexus.change_log
        BEGIN TRY
            INSERT INTO nexus.change_log (
                table_schema, table_name, pk_value, action_type,
                column_name, old_value, new_value, changed_by, company_id
            )
            SELECT
                'engineering',
                'component_instances',
                CAST(i.id AS NVARCHAR(40)),
                'BLOCKED_RELEASE_WRONG_ROLE',
                'quality_status',
                'quality_hold',
                CONCAT(
                    'intento_released|rol_no_autorizado',
                    '|released_by_user_id=', ISNULL(CAST(i.released_by_user_id AS NVARCHAR(40)), 'NULL')
                ),
                NULL,
                NULL
            FROM inserted i
            JOIN deleted d ON d.id = i.id
            WHERE d.quality_status = 'quality_hold'
              AND i.quality_status = 'released'
              AND (
                  i.released_by_user_id IS NULL
                  OR NOT EXISTS (
                      SELECT 1 FROM master.user_roles ur
                      WHERE ur.user_id = i.released_by_user_id
                        AND ur.role_name IN ('CALIDAD_IATF', 'CALIDAD_RESPONSABLE')
                        AND (ur.is_active IS NULL OR ur.is_active = 1)
                  )
              );
        END TRY
        BEGIN CATCH
            NULL;
        END CATCH;

        RAISERROR(N'[PaverOS BLOQUEO] Decisión 14 ADR-004: Solo usuarios con rol CALIDAD_IATF (Rol 24) o CALIDAD_RESPONSABLE (Rol 8) pueden liberar componentes. El campo released_by_user_id debe pertenecer a uno de esos roles. Contactar con Rol 8 o Rol 24.', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END
END;
GO

PRINT '[V003] Trigger engineering.tr_paveros_quality_release_requires_role creado.';
GO

-- ----------------------------------------------------------------------------
-- 2c. TR_certificates_paveros_audit
-- Trigger AFTER INSERT/UPDATE/DELETE on quality.certificates.
-- Escribe a nexus.change_log (patrón V001/V002).
-- PK quality.certificates: columna `id`
-- Audita columna añadida por V003 (applies_to_component_instance_id)
-- más columnas clave del flujo de certificación:
--   certificate_type, verification_status, is_active, spare_part_id
-- Las demás columnas ya auditadas por triggers PaverBD heredados (si los hay).
-- ----------------------------------------------------------------------------
IF EXISTS (
    SELECT 1 FROM sys.triggers t
    JOIN sys.tables tbl ON t.parent_id = tbl.object_id
    JOIN sys.schemas s ON tbl.schema_id = s.schema_id
    WHERE s.name = 'quality' AND tbl.name = 'certificates'
      AND t.name = 'TR_certificates_paveros_audit'
)
    DROP TRIGGER quality.TR_certificates_paveros_audit;
GO

CREATE TRIGGER quality.TR_certificates_paveros_audit
ON quality.certificates
AFTER INSERT, UPDATE, DELETE
AS
/*
  Trigger de auditoría PaverOS — V003 Sprint 1.3.
  Registra cambios en quality.certificates → nexus.change_log.
  Patrón heredado de Migración 171 PaverBD + V001/V002 PaverOS.

  Columnas auditadas (foco PaverOS V003):
    applies_to_component_instance_id — nueva en V003
    certificate_type                 — tipo canónico IATF
    verification_status              — estado verificación (valid/pending/rejected)
    is_active                        — baja lógica
    spare_part_id                    — vínculo heredado PaverBD

  PK referenciada: columna `id` (NO certificate_id)
  Usa i.id / d.id (no concatenación + en RAISERROR ni en CONCAT)
*/
BEGIN
    SET NOCOUNT ON;

    -- INSERT de nuevo certificado
    IF EXISTS (SELECT 1 FROM inserted) AND NOT EXISTS (SELECT 1 FROM deleted)
    BEGIN
        INSERT INTO nexus.change_log (
            table_schema, table_name, pk_value, action_type,
            column_name, old_value, new_value, changed_by, company_id
        )
        SELECT
            'quality',
            'certificates',
            CAST(i.id AS NVARCHAR(40)),
            'INSERT_CERT_PAVEROS',
            'certificate_type+verification_status+applies_to_component_instance_id',
            NULL,
            CONCAT(
                'certificate_type=', ISNULL(i.certificate_type, 'NULL'),
                '|certificate_number=', ISNULL(i.certificate_number, 'NULL'),
                '|verification_status=', ISNULL(i.verification_status, 'NULL'),
                '|is_active=', CAST(i.is_active AS NVARCHAR(1)),
                '|spare_part_id=', ISNULL(CAST(i.spare_part_id AS NVARCHAR(40)), 'NULL'),
                '|applies_to_component_instance_id=', ISNULL(CAST(i.applies_to_component_instance_id AS NVARCHAR(40)), 'NULL')
            ),
            NULL,
            NULL
        FROM inserted i;
    END

    -- UPDATE (solo si cambió algo relevante a PaverOS)
    IF EXISTS (SELECT 1 FROM inserted) AND EXISTS (SELECT 1 FROM deleted)
    BEGIN
        INSERT INTO nexus.change_log (
            table_schema, table_name, pk_value, action_type,
            column_name, old_value, new_value, changed_by, company_id
        )
        SELECT
            'quality',
            'certificates',
            CAST(i.id AS NVARCHAR(40)),
            'UPDATE_CERT_PAVEROS',
            'certificate_type+verification_status+applies_to_component_instance_id',
            CONCAT(
                'certificate_type=', ISNULL(d.certificate_type, 'NULL'),
                '|verification_status=', ISNULL(d.verification_status, 'NULL'),
                '|is_active=', CAST(d.is_active AS NVARCHAR(1)),
                '|spare_part_id=', ISNULL(CAST(d.spare_part_id AS NVARCHAR(40)), 'NULL'),
                '|applies_to_component_instance_id=', ISNULL(CAST(d.applies_to_component_instance_id AS NVARCHAR(40)), 'NULL')
            ),
            CONCAT(
                'certificate_type=', ISNULL(i.certificate_type, 'NULL'),
                '|verification_status=', ISNULL(i.verification_status, 'NULL'),
                '|is_active=', CAST(i.is_active AS NVARCHAR(1)),
                '|spare_part_id=', ISNULL(CAST(i.spare_part_id AS NVARCHAR(40)), 'NULL'),
                '|applies_to_component_instance_id=', ISNULL(CAST(i.applies_to_component_instance_id AS NVARCHAR(40)), 'NULL')
            ),
            NULL,
            NULL
        FROM inserted i
        JOIN deleted d ON d.id = i.id
        WHERE
            -- Solo registrar si cambió algún campo relevante PaverOS
            ISNULL(i.certificate_type, '')                != ISNULL(d.certificate_type, '')
            OR ISNULL(i.verification_status, '')          != ISNULL(d.verification_status, '')
            OR i.is_active                                 != d.is_active
            OR ISNULL(i.spare_part_id, 0x00)              != ISNULL(d.spare_part_id, 0x00)
            OR ISNULL(i.applies_to_component_instance_id, 0x00)
               != ISNULL(d.applies_to_component_instance_id, 0x00);
    END

    -- DELETE (hard delete — PaverOS prefiere soft delete via is_active=0)
    IF NOT EXISTS (SELECT 1 FROM inserted) AND EXISTS (SELECT 1 FROM deleted)
    BEGIN
        INSERT INTO nexus.change_log (
            table_schema, table_name, pk_value, action_type,
            column_name, old_value, new_value, changed_by, company_id
        )
        SELECT
            'quality',
            'certificates',
            CAST(d.id AS NVARCHAR(40)),
            'DELETE_CERT_PAVEROS',
            'certificate_type+certificate_number',
            CONCAT(
                'certificate_type=', ISNULL(d.certificate_type, 'NULL'),
                '|certificate_number=', ISNULL(d.certificate_number, 'NULL'),
                '|verification_status=', ISNULL(d.verification_status, 'NULL'),
                '|applies_to_component_instance_id=', ISNULL(CAST(d.applies_to_component_instance_id AS NVARCHAR(40)), 'NULL')
            ),
            NULL,
            NULL,
            NULL
        FROM deleted d;
    END
END;
GO

PRINT '[V003] Trigger quality.TR_certificates_paveros_audit creado.';
GO

-- =============================================================================
-- BLOQUE 3: Verificación final del UP
-- Cuenta artefactos creados por V003 para confirmar éxito
-- =============================================================================
PRINT '=== Verificación final V003: artefactos en quality.certificates ===';

-- Columna añadida
SELECT
    c.name AS columna,
    tp.name AS tipo,
    c.is_nullable,
    c.column_id
FROM sys.columns c
JOIN sys.types tp ON c.user_type_id = tp.user_type_id
WHERE c.object_id = OBJECT_ID('quality.certificates')
  AND c.name = 'applies_to_component_instance_id';
-- Debe devolver 1 fila

-- FK
SELECT
    fk.name AS constraint_fk,
    OBJECT_NAME(fk.referenced_object_id) AS tabla_referenciada
FROM sys.foreign_keys fk
WHERE fk.parent_object_id = OBJECT_ID('quality.certificates')
  AND fk.name = 'FK_certificates_component_instance';
-- Debe devolver 1 fila (referencia a component_instances)

-- CHECK
SELECT
    cc.name AS constraint_check,
    cc.definition
FROM sys.check_constraints cc
WHERE cc.parent_object_id = OBJECT_ID('quality.certificates')
  AND cc.name = 'CK_certificates_type';
-- Debe devolver 1 fila con los 8 tipos canónicos

-- Índices
SELECT
    i.name AS indice,
    i.has_filter,
    i.filter_definition
FROM sys.indexes i
WHERE i.object_id = OBJECT_ID('quality.certificates')
  AND i.name IN ('IX_certificates_component_instance', 'IX_certificates_verification_status');
-- Debe devolver 2 filas

-- Triggers
SELECT
    t.name AS trigger_nombre,
    OBJECT_NAME(t.parent_id) AS tabla
FROM sys.triggers t
WHERE t.name IN (
    'tr_paveros_quality_release_requires_certificate',
    'tr_paveros_quality_release_requires_role',
    'TR_certificates_paveros_audit'
);
-- Debe devolver 3 filas

PRINT '=== PaverOS V003 Sprint 1.3 completado. Ejecutar SEED a continuación. ===';
GO
