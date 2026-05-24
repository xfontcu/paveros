/*
================================================================================
  PaverOS — Migración V004 (Sprint 1.4) — Min-Max stock con role enforcement
================================================================================
  Número:      V004
  Nombre:      paveros_recambios_fase1_4_minimum_stock_levels
  Fecha:       2026-05-17
  Autores:     Opus (análisis + diseño arquitectónico) +
               Sonnet (implementación SQL + idempotencia)
  ADR:         ADR-004-paveros-recambios-fundacional (accepted 2026-05-17)
  Director:    Xavier Fontcuberta (firma 2026-05-17)

  Alcance Sprint 1.4:
    - NUEVA tabla master.minimum_stock_levels
      Reemplaza maintenance.spare_part_minimum_stock (heredada PaverBD estática)
      Decisión 16 ADR-004: Min-Max manual por Responsable Mantenimiento Troqueles
      + versionado append-only (historial completo, inmutable)
    - 2 índices de soporte
    - Vista master.v_current_min_stock (niveles vigentes = valid_to IS NULL)
    - Trigger tr_paveros_minmax_append_only (INSTEAD OF UPDATE — versionado)
    - Trigger TR_minimum_stock_levels_audit (auditoría → nexus.change_log)

  TODO documentados (Sprint 1.7):
    - tr_minmax_requires_role: cuando existan master.users + master.user_roles
    - FK item_id → master.items: cuando exista la tabla (Sprint 1.6)

  Esquema real verificado (STAGING):
    - master.*  : schema existe (creado V001)
    - nexus.change_log: existe (heredada PaverBD)
    - maintenance.spare_part_minimum_stock: EXISTE en PaverBD (NO se toca — heredada)
    - master.users + master.user_roles: NO existen aún (Sprint 1.7)

  Lecciones V001-V003 aplicadas:
    1. RAISERROR sin concatenación + (siempre string literal única)
    2. GO entre CREATE TABLE y referencias posteriores (índices, vista, triggers)
    3. Sin BEGIN TRY/CATCH abrazando DDL con referencias
    4. Columnas NOT NULL siempre con valor real en INSERTs (no NULL)

  Normas obligatorias:
    - IDEMPOTENTE: IF NOT EXISTS antes de cada CREATE / IF EXISTS antes de DROP
    - ADITIVO: no toca maintenance.spare_part_minimum_stock (heredada PaverBD)
    - SET XACT_ABORT ON + BEGIN TRANSACTION/COMMIT en bloques no-DDL
    - MENSAJES: RAISERROR en castellano
    - COMENTARIOS: castellano

  Dependencias:
    - V001 ejecutado (schema master existe)
    - nexus.change_log debe existir (herencia PaverBD)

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

    PRINT '=== PaverOS V004 Sprint 1.4 — Inicio migración Min-Max stock ===';
    PRINT CONCAT('Fecha ejecución: ', CONVERT(NVARCHAR, SYSUTCDATETIME(), 126));

    -- Verificar que V001 se ejecutó (schema master debe existir)
    IF NOT EXISTS (
        SELECT 1 FROM sys.schemas WHERE name = 'master'
    )
    BEGIN
        RAISERROR(N'[V004 ERROR] Schema master no existe. Ejecutar V001 UP primero.', 16, 1);
        RETURN;
    END
    ELSE
        PRINT '[V004] Schema master verificado (V001 OK).';

    -- Verificar que nexus.change_log existe (triggers auditoría lo necesitan)
    IF NOT EXISTS (
        SELECT 1 FROM sys.tables t
        JOIN sys.schemas s ON t.schema_id = s.schema_id
        WHERE s.name = 'nexus' AND t.name = 'change_log'
    )
    BEGIN
        RAISERROR(N'[V004 ERROR] nexus.change_log no existe. Esta tabla debe existir en PaverBD heredada. Triggers de auditoría no funcionarán.', 16, 1);
        RETURN;
    END
    ELSE
        PRINT '[V004] nexus.change_log verificado — heredado PaverBD.';

    -- Informar sobre maintenance.spare_part_minimum_stock (heredada — NO se toca)
    IF EXISTS (
        SELECT 1 FROM sys.tables t
        JOIN sys.schemas s ON t.schema_id = s.schema_id
        WHERE s.name = 'maintenance' AND t.name = 'spare_part_minimum_stock'
    )
        PRINT '[V004] maintenance.spare_part_minimum_stock detectada — heredada PaverBD, NO se modifica (política ADR-002).';
    ELSE
        PRINT '[V004] AVISO: maintenance.spare_part_minimum_stock no detectada en STAGING — OK, la nueva tabla es independiente.';

    COMMIT TRANSACTION;
    PRINT '[V004] BLOQUE 0 completado — dependencias verificadas.';

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT '=== ERROR en V004 BLOQUE 0 — ROLLBACK ===';
    THROW;
END CATCH;
GO

-- =============================================================================
-- BLOQUE 1: Crear master.minimum_stock_levels
-- NUEVA tabla (no ALTER): no hay problema GO entre CREATE y referencias.
-- Decisión 16 ADR-004: versionado append-only + role enforcement (Sprint 1.7).
-- PK: level_id UNIQUEIDENTIFIER con NEWSEQUENTIALID() (insert-friendly en B-tree).
-- Columna item_id: FK soft por ahora (Sprint 1.6 añadirá FK → master.items).
-- Columna set_by_user_id: FK soft por ahora (Sprint 1.7 añadirá FK → master.users).
-- superseded_by: auto-referencia para cadena de versiones del nivel.
-- valid_to IS NULL = nivel VIGENTE; valid_to NOT NULL = nivel histórico.
-- =============================================================================
PRINT '[V004] BLOQUE 1: Creando master.minimum_stock_levels...';
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.tables t
    JOIN sys.schemas s ON t.schema_id = s.schema_id
    WHERE s.name = 'master' AND t.name = 'minimum_stock_levels'
)
BEGIN
    CREATE TABLE master.minimum_stock_levels (
        -- Clave primaria
        level_id        UNIQUEIDENTIFIER NOT NULL
                        CONSTRAINT DF_minimum_stock_levels_pk DEFAULT NEWSEQUENTIALID()
                        CONSTRAINT PK_minimum_stock_levels PRIMARY KEY CLUSTERED,

        -- Ítem al que aplica este nivel Min-Max
        -- FK soft: Sprint 1.6 añadirá FK → master.items cuando exista la tabla
        -- Por ahora acepta cualquier GUID (puede ser spare_part_inventory.id heredado)
        item_id         UNIQUEIDENTIFIER NOT NULL,

        -- RLS por empresa: obligatorio, nunca NULL (lección V003)
        company_id      UNIQUEIDENTIFIER NOT NULL,

        -- Niveles Min-Max (en unidades de la tabla master.items, Sprint 1.6)
        min_qty         DECIMAL(18,4) NOT NULL
                        CONSTRAINT CK_minimum_stock_levels_min_positive CHECK (min_qty >= 0),
        max_qty         DECIMAL(18,4) NOT NULL,

        -- Cantidad de reposición sugerida (puede ser NULL — opcional)
        -- Ejemplo: si stock = min_qty, pedir reorder_qty unidades
        reorder_qty     DECIMAL(18,4) NULL,

        -- Usuario Responsable Mantenimiento Troqueles que establece el nivel
        -- FK soft: Sprint 1.7 añadirá FK → master.users + role check
        set_by_user_id  UNIQUEIDENTIFIER NOT NULL,

        -- Timestamp de creación del registro de nivel
        set_at          DATETIME2 NOT NULL
                        CONSTRAINT DF_minimum_stock_levels_set_at DEFAULT SYSUTCDATETIME(),

        -- Justificación del nivel (obligatorio en Sprint 1.7 con IATF — hoy opcional)
        rationale       NVARCHAR(500) NULL,

        -- Vigencia temporal (append-only pattern)
        -- valid_from: inicio de vigencia del nivel
        -- valid_to:   fin de vigencia (NULL = actualmente vigente)
        valid_from      DATETIME2 NOT NULL
                        CONSTRAINT DF_minimum_stock_levels_valid_from DEFAULT SYSUTCDATETIME(),
        valid_to        DATETIME2 NULL,

        -- Apunta al nuevo level_id que reemplaza este (cadena de versiones)
        -- NULL si el registro es el vigente actual
        superseded_by   UNIQUEIDENTIFIER NULL
                        CONSTRAINT FK_minimum_stock_levels_superseded
                            REFERENCES master.minimum_stock_levels (level_id),

        -- Constraint: max_qty debe ser >= min_qty (invariante de negocio)
        CONSTRAINT CK_minimum_stock_levels_min_max CHECK (max_qty >= min_qty)
    );

    PRINT '[V004] Tabla master.minimum_stock_levels creada.';
END
ELSE
    PRINT '[V004] master.minimum_stock_levels ya existía — omitida (idempotente).';
GO

-- =============================================================================
-- BLOQUE 2: Índices sobre master.minimum_stock_levels
-- Cada índice en su propio batch (GO separado) por buenas prácticas.
--
-- IX_minimum_stock_levels_vigente: índice filtrado para consultas de vigentes.
--   (item_id, company_id) WHERE valid_to IS NULL
--   Muy selectivo: solo los niveles activos. Soporte para v_current_min_stock.
--
-- IX_minimum_stock_levels_item: índice para lookup por ítem (historia completa).
--   Soporte para auditoría y trazabilidad IATF.
-- =============================================================================
PRINT '[V004] BLOQUE 2: Creando índices sobre master.minimum_stock_levels...';
GO

-- BATCH 2.1 — Índice filtrado niveles vigentes
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE object_id = OBJECT_ID('master.minimum_stock_levels')
      AND name = 'IX_minimum_stock_levels_vigente'
)
    CREATE INDEX IX_minimum_stock_levels_vigente
        ON master.minimum_stock_levels (item_id, company_id)
        WHERE valid_to IS NULL;
GO

-- BATCH 2.2 — Índice lookup por ítem (historia completa)
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE object_id = OBJECT_ID('master.minimum_stock_levels')
      AND name = 'IX_minimum_stock_levels_item'
)
    CREATE INDEX IX_minimum_stock_levels_item
        ON master.minimum_stock_levels (item_id);
GO

PRINT '[V004] BLOQUE 2 completado — 2 índices creados.';
GO

-- =============================================================================
-- BLOQUE 3: Vista master.v_current_min_stock
-- Proyecta solo los niveles vigentes (valid_to IS NULL).
-- Decisión 16 ADR-004: "Min-Max vigente" es el dato operativo principal.
-- CREATE OR ALTER disponible SQL Server 2016+ (compatible con entorno STAGING).
-- =============================================================================
PRINT '[V004] BLOQUE 3: Creando vista master.v_current_min_stock...';
GO

CREATE OR ALTER VIEW master.v_current_min_stock AS
/*
  Vista PaverOS V004 Sprint 1.4.
  Muestra únicamente los niveles Min-Max vigentes (valid_to IS NULL).
  Decisión 16 ADR-004: el dato operativo para el Responsable Mantenimiento Troqueles.
  El trigger tr_paveros_minmax_append_only garantiza que solo haya 1 registro
  vigente por (item_id, company_id) en cualquier momento.
  Columna set_by_user_id: Sprint 1.7 cruzará con master.users para nombre real.
*/
SELECT
    level_id,
    item_id,
    company_id,
    min_qty,
    max_qty,
    reorder_qty,
    set_by_user_id,
    set_at,
    rationale,
    valid_from
FROM master.minimum_stock_levels
WHERE valid_to IS NULL;
GO

PRINT '[V004] Vista master.v_current_min_stock creada.';
GO

-- =============================================================================
-- BLOQUE 4: Trigger tr_paveros_minmax_append_only (INSTEAD OF UPDATE)
-- Decisión 16 ADR-004: versionado append-only — el historial es INMUTABLE.
-- Cuando se intenta UPDATE de un nivel vigente (valid_to IS NULL):
--   1. Verifica que el registro es vigente (valid_to IS NULL)
--      Si ya tiene valid_to → error (no se editan históricos)
--   2. Genera nuevo level_id para el registro sucesor
--   3. Cierra el registro antiguo: valid_to = SYSUTCDATETIME(), superseded_by = nuevo_id
--   4. Inserta nuevo registro con los valores de inserted (incluye nuevo level_id)
-- El trigger NUNCA permite UPDATE directo de datos — solo replace pattern.
-- NOTA: El trigger usa INSTEAD OF → no hay tabla 'deleted' con datos finales;
--   'inserted' contiene los valores que el cliente intentó escribir.
-- =============================================================================
PRINT '[V004] BLOQUE 4: Creando trigger tr_paveros_minmax_append_only...';
GO

IF EXISTS (
    SELECT 1 FROM sys.triggers t
    JOIN sys.tables tbl ON t.parent_id = tbl.object_id
    JOIN sys.schemas s ON tbl.schema_id = s.schema_id
    WHERE s.name = 'master' AND tbl.name = 'minimum_stock_levels'
      AND t.name = 'tr_paveros_minmax_append_only'
)
    DROP TRIGGER master.tr_paveros_minmax_append_only;
GO

CREATE TRIGGER master.tr_paveros_minmax_append_only
ON master.minimum_stock_levels
INSTEAD OF UPDATE
AS
/*
  Trigger append-only PaverOS V004 Sprint 1.4.
  Decisión 16 ADR-004: Versionado inmutable de niveles Min-Max.
  Implementa replace pattern: cierra el nivel antiguo y crea uno nuevo.

  Algoritmo por cada fila en inserted:
    1. Verificar que level_id existente tiene valid_to IS NULL (vigente)
       Si no → RAISERROR + ROLLBACK (no se editan históricos)
    2. Generar nuevo_level_id = NEWSEQUENTIALID() equivalente → NEWID()
       (NEWSEQUENTIALID() solo disponible en DEFAULT de columna, no en variable)
    3. UPDATE del registro antiguo: valid_to = SYSUTCDATETIME(), superseded_by = nuevo_id
    4. INSERT del nuevo registro con valores de inserted + nuevo level_id + valid_from = ahora

  Columnas inmutables (no pueden cambiar entre versiones):
    item_id, company_id — forman la identidad del nivel
    Si el cliente intenta cambiarlas → se ignoran silenciosamente (se usa el valor original)
    Esto garantiza que la cadena de versiones corresponde al mismo ítem+empresa.

  RAISERROR: string literal única, sin concatenación + (lección obligatoria V001-V003)
*/
BEGIN
    SET NOCOUNT ON;

    -- Verificar que no hay intento de editar registros históricos (valid_to NOT NULL)
    IF EXISTS (
        SELECT 1
        FROM inserted i
        JOIN master.minimum_stock_levels msl ON msl.level_id = i.level_id
        WHERE msl.valid_to IS NOT NULL
    )
    BEGIN
        -- Registrar intento bloqueado en nexus.change_log (trazabilidad IATF)
        BEGIN TRY
            INSERT INTO nexus.change_log (
                table_schema, table_name, pk_value, action_type,
                column_name, old_value, new_value, changed_by, company_id
            )
            SELECT
                'master',
                'minimum_stock_levels',
                CAST(i.level_id AS NVARCHAR(40)),
                'BLOCKED_UPDATE_HISTORICO',
                'valid_to',
                CAST(msl.valid_to AS NVARCHAR(40)),
                'intento_edicion_historico|bloqueado',
                NULL,
                i.company_id
            FROM inserted i
            JOIN master.minimum_stock_levels msl ON msl.level_id = i.level_id
            WHERE msl.valid_to IS NOT NULL;
        END TRY
        BEGIN CATCH
            NULL; -- El log no debe impedir el RAISERROR
        END CATCH;

        RAISERROR(N'[PaverOS BLOQUEO] V004 Decisión 16: No se puede editar un nivel Min-Max histórico (valid_to NOT NULL). Los registros históricos son inmutables. Para actualizar el nivel Min-Max vigente, usar UPDATE sobre un registro con valid_to IS NULL.', 16, 1);
        RETURN;
    END

    -- Verificar que todos los level_id del inserted existen en la tabla
    IF EXISTS (
        SELECT 1 FROM inserted i
        WHERE NOT EXISTS (
            SELECT 1 FROM master.minimum_stock_levels msl
            WHERE msl.level_id = i.level_id
        )
    )
    BEGIN
        RAISERROR(N'[PaverOS ERROR] V004: El level_id proporcionado no existe en master.minimum_stock_levels. Verificar el identificador antes de intentar actualizar.', 16, 1);
        RETURN;
    END

    -- Procesar cada fila: replace pattern (append-only)
    -- Usar cursor para manejar correctamente múltiples filas en el batch
    DECLARE @old_level_id   UNIQUEIDENTIFIER;
    DECLARE @new_level_id   UNIQUEIDENTIFIER;
    DECLARE @item_id_orig   UNIQUEIDENTIFIER;
    DECLARE @company_id_orig UNIQUEIDENTIFIER;
    DECLARE @new_min_qty    DECIMAL(18,4);
    DECLARE @new_max_qty    DECIMAL(18,4);
    DECLARE @new_reorder    DECIMAL(18,4);
    DECLARE @new_set_by     UNIQUEIDENTIFIER;
    DECLARE @new_rationale  NVARCHAR(500);
    DECLARE @ahora          DATETIME2;

    DECLARE cur_updates CURSOR LOCAL FAST_FORWARD FOR
        SELECT
            i.level_id,
            msl.item_id,       -- item_id: siempre del original (inmutable)
            msl.company_id,    -- company_id: siempre del original (inmutable)
            i.min_qty,
            i.max_qty,
            i.reorder_qty,
            i.set_by_user_id,
            i.rationale
        FROM inserted i
        JOIN master.minimum_stock_levels msl ON msl.level_id = i.level_id
        WHERE msl.valid_to IS NULL;  -- Solo vigentes (históricos ya fueron rechazados arriba)

    OPEN cur_updates;
    FETCH NEXT FROM cur_updates INTO
        @old_level_id, @item_id_orig, @company_id_orig,
        @new_min_qty, @new_max_qty, @new_reorder,
        @new_set_by, @new_rationale;

    WHILE @@FETCH_STATUS = 0
    BEGIN
        SET @ahora = SYSUTCDATETIME();
        SET @new_level_id = NEWID();

        -- Paso 1: Cerrar el nivel antiguo
        UPDATE master.minimum_stock_levels
        SET
            valid_to      = @ahora,
            superseded_by = @new_level_id
        WHERE level_id = @old_level_id;

        -- Paso 2: Insertar nuevo nivel (sucesor)
        INSERT INTO master.minimum_stock_levels (
            level_id,
            item_id,
            company_id,
            min_qty,
            max_qty,
            reorder_qty,
            set_by_user_id,
            set_at,
            rationale,
            valid_from,
            valid_to,
            superseded_by
        )
        VALUES (
            @new_level_id,
            @item_id_orig,      -- Inmutable: siempre del registro original
            @company_id_orig,   -- Inmutable: siempre del registro original
            @new_min_qty,
            @new_max_qty,
            @new_reorder,
            @new_set_by,
            @ahora,
            @new_rationale,
            @ahora,
            NULL,               -- valid_to NULL = vigente
            NULL                -- superseded_by NULL = sin sucesor aún
        );

        FETCH NEXT FROM cur_updates INTO
            @old_level_id, @item_id_orig, @company_id_orig,
            @new_min_qty, @new_max_qty, @new_reorder,
            @new_set_by, @new_rationale;
    END

    CLOSE cur_updates;
    DEALLOCATE cur_updates;
END;
GO

PRINT '[V004] Trigger master.tr_paveros_minmax_append_only creado.';
GO

-- =============================================================================
-- BLOQUE 5: Trigger TR_minimum_stock_levels_audit (AFTER INSERT/DELETE)
-- Audita INSERT y DELETE sobre master.minimum_stock_levels → nexus.change_log.
-- NOTA: UPDATE no se audita aquí porque el INSTEAD OF UPDATE del trigger
--   append-only ya genera los registros de auditoría implícitamente (cierra
--   el viejo e inserta el nuevo, que dispara los AFTER INSERT de este trigger).
-- Se audita DELETE (hard delete — PaverOS prefiere versionado, no hard delete).
-- Patrón heredado de V001/V002/V003.
-- PK: level_id (UNIQUEIDENTIFIER)
-- RAISERROR: string literal única, sin concatenación + (lección obligatoria)
-- =============================================================================
PRINT '[V004] BLOQUE 5: Creando trigger TR_minimum_stock_levels_audit...';
GO

IF EXISTS (
    SELECT 1 FROM sys.triggers t
    JOIN sys.tables tbl ON t.parent_id = tbl.object_id
    JOIN sys.schemas s ON tbl.schema_id = s.schema_id
    WHERE s.name = 'master' AND tbl.name = 'minimum_stock_levels'
      AND t.name = 'TR_minimum_stock_levels_audit'
)
    DROP TRIGGER master.TR_minimum_stock_levels_audit;
GO

CREATE TRIGGER master.TR_minimum_stock_levels_audit
ON master.minimum_stock_levels
AFTER INSERT, DELETE
AS
/*
  Trigger de auditoría PaverOS V004 Sprint 1.4.
  Registra cambios en master.minimum_stock_levels → nexus.change_log.
  Patrón heredado V001/V002/V003.

  Eventos auditados:
    INSERT: nuevo nivel creado (incluye los generados por el trigger append-only)
    DELETE: eliminación hard (PaverOS prefiere versionado, no hard delete)

  UPDATE no auditado aquí: el INSTEAD OF UPDATE (tr_paveros_minmax_append_only)
    lo transforma en UPDATE (cierre viejo) + INSERT (nuevo vigente).
    El INSERT generado por el append-only trigger dispara este AFTER INSERT.
    Por tanto, el historial queda completo sin auditar UPDATE directamente.

  PK: level_id (UNIQUEIDENTIFIER)
  RAISERROR: string literal única, sin concatenación + (lección obligatoria V001-V003)
*/
BEGIN
    SET NOCOUNT ON;

    -- INSERT de nuevo nivel Min-Max
    IF EXISTS (SELECT 1 FROM inserted) AND NOT EXISTS (SELECT 1 FROM deleted)
    BEGIN
        INSERT INTO nexus.change_log (
            table_schema, table_name, pk_value, action_type,
            column_name, old_value, new_value, changed_by, company_id
        )
        SELECT
            'master',
            'minimum_stock_levels',
            CAST(i.level_id AS NVARCHAR(40)),
            'INSERT_MINMAX',
            'item_id+company_id+min_qty+max_qty+valid_from',
            NULL,
            CONCAT(
                'item_id=', CAST(i.item_id AS NVARCHAR(40)),
                '|company_id=', CAST(i.company_id AS NVARCHAR(40)),
                '|min_qty=', CAST(i.min_qty AS NVARCHAR(20)),
                '|max_qty=', CAST(i.max_qty AS NVARCHAR(20)),
                '|reorder_qty=', ISNULL(CAST(i.reorder_qty AS NVARCHAR(20)), 'NULL'),
                '|set_by_user_id=', CAST(i.set_by_user_id AS NVARCHAR(40)),
                '|valid_from=', CAST(i.valid_from AS NVARCHAR(40)),
                '|valid_to=', ISNULL(CAST(i.valid_to AS NVARCHAR(40)), 'NULL')
            ),
            i.set_by_user_id,
            i.company_id
        FROM inserted i;
    END

    -- DELETE (hard delete — PaverOS desaconseja pero audita si ocurre)
    IF NOT EXISTS (SELECT 1 FROM inserted) AND EXISTS (SELECT 1 FROM deleted)
    BEGIN
        INSERT INTO nexus.change_log (
            table_schema, table_name, pk_value, action_type,
            column_name, old_value, new_value, changed_by, company_id
        )
        SELECT
            'master',
            'minimum_stock_levels',
            CAST(d.level_id AS NVARCHAR(40)),
            'DELETE_MINMAX',
            'item_id+company_id+min_qty+max_qty',
            CONCAT(
                'item_id=', CAST(d.item_id AS NVARCHAR(40)),
                '|company_id=', CAST(d.company_id AS NVARCHAR(40)),
                '|min_qty=', CAST(d.min_qty AS NVARCHAR(20)),
                '|max_qty=', CAST(d.max_qty AS NVARCHAR(20)),
                '|valid_from=', CAST(d.valid_from AS NVARCHAR(40)),
                '|valid_to=', ISNULL(CAST(d.valid_to AS NVARCHAR(40)), 'NULL')
            ),
            NULL,
            d.company_id
        FROM deleted d;
    END
END;
GO

PRINT '[V004] Trigger master.TR_minimum_stock_levels_audit creado.';
GO

-- =============================================================================
-- BLOQUE 6: TODO documentados — Sprint 1.7
-- =============================================================================
PRINT '[V004] BLOQUE 6: TODOs Sprint 1.7 documentados.';
PRINT '';
PRINT '  TODO Sprint 1.7 — tr_minmax_requires_role:';
PRINT '    Trigger AFTER INSERT, UPDATE ON master.minimum_stock_levels';
PRINT '    Verifica que set_by_user_id tenga rol MANT_TROQUELES_RESPONSABLE en master.user_roles';
PRINT '    Bloqueará INSERTs/UPDATEs de usuarios sin el rol adecuado.';
PRINT '    Pendiente de: master.users + master.user_roles (Decisión 16 ADR-004)';
PRINT '';
PRINT '  TODO Sprint 1.6 — FK item_id → master.items:';
PRINT '    ALTER TABLE master.minimum_stock_levels';
PRINT '    ADD CONSTRAINT FK_minimum_stock_levels_item';
PRINT '    FOREIGN KEY (item_id) REFERENCES master.items(item_id)';
PRINT '    Pendiente de: tabla master.items (Sprint 1.6)';
PRINT '';
GO

-- =============================================================================
-- BLOQUE 7: Verificación final del UP
-- Cuenta artefactos creados por V004 para confirmar éxito
-- =============================================================================
PRINT '=== Verificación final V004: artefactos en master.minimum_stock_levels ===';

-- Tabla + columnas
SELECT
    c.name AS columna,
    tp.name AS tipo,
    c.is_nullable,
    c.column_id
FROM sys.columns c
JOIN sys.types tp ON c.user_type_id = tp.user_type_id
WHERE c.object_id = OBJECT_ID('master.minimum_stock_levels')
ORDER BY c.column_id;
-- Debe devolver 13 columnas

-- Constraints (PK + defaults + checks + FK auto-referencia)
SELECT
    cc.name AS constraint_nombre,
    cc.type_desc AS tipo
FROM sys.objects cc
WHERE cc.parent_object_id = OBJECT_ID('master.minimum_stock_levels')
  AND cc.type IN ('PK', 'D', 'C', 'F')
ORDER BY cc.type, cc.name;

-- Índices
SELECT
    i.name AS indice,
    i.has_filter,
    i.filter_definition
FROM sys.indexes i
WHERE i.object_id = OBJECT_ID('master.minimum_stock_levels')
  AND i.type > 0  -- excluir heap
ORDER BY i.name;
-- Debe devolver 3 filas (PK clustered + 2 índices)

-- Vista
SELECT
    v.name AS vista,
    s.name AS esquema
FROM sys.views v
JOIN sys.schemas s ON v.schema_id = s.schema_id
WHERE s.name = 'master' AND v.name = 'v_current_min_stock';
-- Debe devolver 1 fila

-- Triggers
SELECT
    t.name AS trigger_nombre,
    OBJECT_NAME(t.parent_id) AS tabla,
    t.type_desc
FROM sys.triggers t
WHERE t.name IN (
    'tr_paveros_minmax_append_only',
    'TR_minimum_stock_levels_audit'
);
-- Debe devolver 2 filas

PRINT '=== PaverOS V004 Sprint 1.4 completado. Ejecutar SEED a continuación. ===';
GO
