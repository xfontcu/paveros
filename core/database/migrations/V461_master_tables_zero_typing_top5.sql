-- =============================================================================
-- V461 — Master tables para las 5 zero-typing violations críticas (V444 top-5)
-- =============================================================================
-- Targets:
--   1. maintenance.documents.entity_type        (8691 rows, 6 distinct)
--   2. maintenance.documents.mime_type           (8691 rows, 2 distinct)
--   3. maintenance.work_order_operations.operation_name (2871 rows, 31 distinct)
--   4. nexus.object_index.object_type            (2627 rows, 9 distinct)
--   5. maintenance.cnc_programs.machine_type     (396 rows, 4 distinct)
--
-- Estrategia:
--   - Crear tabla master si no existe (IDEMPOTENTE via IF NOT EXISTS)
--   - Backfill desde valores reales detectados en BD (cero ficciones)
--   - Añadir columnas FK NULL (NO breaking changes — columnas legacy coexisten)
--   - Backfill FK columns por lookup name/code→id
--   - Trigger AFTER INSERT/UPDATE sync text→id en cada tabla objetivo
--   - Marcar violations como 'planned_fix' en ai.zero_typing_violations
--   - Registrar en dbo.migration_history
-- =============================================================================
-- REQUISITOS: sqlcmd -S localhost -d PaverBD -E -W -b -I
-- NOTA: Triggers requieren batch GO — se ejecutan fuera de transacción DDL.
--       DML (UPDATE/INSERT) sigue en transacción propia.
-- =============================================================================

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET NOCOUNT ON;
SET XACT_ABORT ON;
PRINT '=== V461 START === ' + CAST(SYSUTCDATETIME() AS varchar(30));
GO

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

-- ============================================================
-- BLOQUE 0: Idempotencia — salir si ya aplicada
-- ============================================================
IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '461')
BEGIN
    PRINT 'V461 ya aplicada — salida idempotente.';
    -- Marcar sesión para que bloques GO posteriores no re-ejecuten
    -- Usamos variable de sesión via CONTEXT_INFO
    DECLARE @skip binary(128) = 0x56343631534B4950; -- 'V461SKIP'
    SET CONTEXT_INFO @skip;
END
GO

-- ============================================================
-- BLOQUE 1: Crear master.document_entity_types
-- ============================================================
IF CAST(CONTEXT_INFO() AS binary(8)) = 0x56343631534B4950 GOTO skip_block1;

IF NOT EXISTS (
    SELECT 1 FROM INFORMATION_SCHEMA.TABLES
    WHERE TABLE_SCHEMA = 'master' AND TABLE_NAME = 'document_entity_types'
)
BEGIN
    CREATE TABLE master.document_entity_types (
        id            smallint        NOT NULL IDENTITY(1,1),
        name          varchar(50)     NOT NULL,
        description   nvarchar(200)   NULL,
        is_active     bit             NOT NULL CONSTRAINT df_det_is_active  DEFAULT 1,
        created_at    datetime2       NOT NULL CONSTRAINT df_det_created_at DEFAULT SYSUTCDATETIME(),
        CONSTRAINT pk_document_entity_types    PRIMARY KEY (id),
        CONSTRAINT uq_document_entity_types_name UNIQUE (name)
    );
    PRINT 'CREATED: master.document_entity_types';
END
ELSE PRINT 'EXISTS:  master.document_entity_types';

skip_block1:;
GO

-- ============================================================
-- BLOQUE 2: Crear master.mime_types
-- ============================================================
IF CAST(CONTEXT_INFO() AS binary(8)) = 0x56343631534B4950 GOTO skip_block2;

IF NOT EXISTS (
    SELECT 1 FROM INFORMATION_SCHEMA.TABLES
    WHERE TABLE_SCHEMA = 'master' AND TABLE_NAME = 'mime_types'
)
BEGIN
    CREATE TABLE master.mime_types (
        id          smallint        NOT NULL IDENTITY(1,1),
        mime_type   varchar(100)    NOT NULL,
        extension   varchar(10)     NULL,
        description nvarchar(200)   NULL,
        is_active   bit             NOT NULL CONSTRAINT df_mt_is_active  DEFAULT 1,
        created_at  datetime2       NOT NULL CONSTRAINT df_mt_created_at DEFAULT SYSUTCDATETIME(),
        CONSTRAINT pk_mime_types          PRIMARY KEY (id),
        CONSTRAINT uq_mime_types_mime_type UNIQUE (mime_type)
    );
    PRINT 'CREATED: master.mime_types';
END
ELSE PRINT 'EXISTS:  master.mime_types';

skip_block2:;
GO

-- ============================================================
-- BLOQUE 3: Crear master.work_order_operation_types
-- (manufacturing_phase_types = fases de OF; operation_types = ops mantenimiento — diferente dominio)
-- ============================================================
IF CAST(CONTEXT_INFO() AS binary(8)) = 0x56343631534B4950 GOTO skip_block3;

IF NOT EXISTS (
    SELECT 1 FROM INFORMATION_SCHEMA.TABLES
    WHERE TABLE_SCHEMA = 'master' AND TABLE_NAME = 'work_order_operation_types'
)
BEGIN
    CREATE TABLE master.work_order_operation_types (
        id          smallint        NOT NULL IDENTITY(1,1),
        code        varchar(60)     NOT NULL,
        name        nvarchar(200)   NOT NULL,
        description nvarchar(500)   NULL,
        is_active   bit             NOT NULL CONSTRAINT df_woot_is_active  DEFAULT 1,
        created_at  datetime2       NOT NULL CONSTRAINT df_woot_created_at DEFAULT SYSUTCDATETIME(),
        CONSTRAINT pk_work_order_operation_types PRIMARY KEY (id),
        CONSTRAINT uq_woot_name                  UNIQUE (name),
        CONSTRAINT uq_woot_code                  UNIQUE (code)
    );
    PRINT 'CREATED: master.work_order_operation_types';
END
ELSE PRINT 'EXISTS:  master.work_order_operation_types';

skip_block3:;
GO

-- ============================================================
-- BLOQUE 4: Crear master.nexus_object_types
-- ============================================================
IF CAST(CONTEXT_INFO() AS binary(8)) = 0x56343631534B4950 GOTO skip_block4;

IF NOT EXISTS (
    SELECT 1 FROM INFORMATION_SCHEMA.TABLES
    WHERE TABLE_SCHEMA = 'master' AND TABLE_NAME = 'nexus_object_types'
)
BEGIN
    CREATE TABLE master.nexus_object_types (
        id          smallint        NOT NULL IDENTITY(1,1),
        name        varchar(50)     NOT NULL,
        description nvarchar(200)   NULL,
        is_active   bit             NOT NULL CONSTRAINT df_not_is_active  DEFAULT 1,
        created_at  datetime2       NOT NULL CONSTRAINT df_not_created_at DEFAULT SYSUTCDATETIME(),
        CONSTRAINT pk_nexus_object_types      PRIMARY KEY (id),
        CONSTRAINT uq_nexus_object_types_name UNIQUE (name)
    );
    PRINT 'CREATED: master.nexus_object_types';
END
ELSE PRINT 'EXISTS:  master.nexus_object_types';

skip_block4:;
GO

-- ============================================================
-- BLOQUE 5: Crear master.cnc_machine_types
-- (Los 4 valores de cnc_programs.machine_type son subconjunto CNC
--  de master.machines.machine_category — se formaliza como lookup propio)
-- ============================================================
IF CAST(CONTEXT_INFO() AS binary(8)) = 0x56343631534B4950 GOTO skip_block5;

IF NOT EXISTS (
    SELECT 1 FROM INFORMATION_SCHEMA.TABLES
    WHERE TABLE_SCHEMA = 'master' AND TABLE_NAME = 'cnc_machine_types'
)
BEGIN
    CREATE TABLE master.cnc_machine_types (
        id          smallint        NOT NULL IDENTITY(1,1),
        code        varchar(30)     NOT NULL,
        name        varchar(100)    NOT NULL,
        description nvarchar(200)   NULL,
        is_active   bit             NOT NULL CONSTRAINT df_cmt_is_active  DEFAULT 1,
        created_at  datetime2       NOT NULL CONSTRAINT df_cmt_created_at DEFAULT SYSUTCDATETIME(),
        CONSTRAINT pk_cnc_machine_types      PRIMARY KEY (id),
        CONSTRAINT uq_cnc_machine_types_code UNIQUE (code)
    );
    PRINT 'CREATED: master.cnc_machine_types';
END
ELSE PRINT 'EXISTS:  master.cnc_machine_types';

skip_block5:;
GO

-- ============================================================
-- BLOQUE 6: Backfill master tables (MERGE — datos reales BD)
-- ============================================================
IF CAST(CONTEXT_INFO() AS binary(8)) = 0x56343631534B4950 GOTO skip_block6;

-- 6a. document_entity_types (6 distinct reales)
MERGE master.document_entity_types AS tgt
USING (
    VALUES
        ('component_def',       N'Definición de componente (plano/spec normalizado)'),
        ('component_instance',  N'Instancia física de componente fabricado'),
        ('die',                 N'Troquel/utillaje de prensa'),
        ('manufacturing_order', N'Orden de fabricación'),
        ('of_component_phase',  N'Fase de componente en OF'),
        ('work_order',          N'Orden de trabajo de mantenimiento')
) AS src (name, description)
ON tgt.name = src.name
WHEN NOT MATCHED BY TARGET THEN
    INSERT (name, description) VALUES (src.name, src.description);
PRINT 'BACKFILL: master.document_entity_types — ' + CAST(@@ROWCOUNT AS varchar) + ' rows merged';

-- 6b. mime_types (2 distinct reales)
MERGE master.mime_types AS tgt
USING (
    VALUES
        ('application/pdf',
         '.pdf',
         N'Documento PDF — planos, informes, especificaciones'),
        ('application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
         '.xlsx',
         N'Hoja de cálculo Excel (OpenXML)')
) AS src (mime_type, extension, description)
ON tgt.mime_type = src.mime_type
WHEN NOT MATCHED BY TARGET THEN
    INSERT (mime_type, extension, description)
    VALUES (src.mime_type, src.extension, src.description);
PRINT 'BACKFILL: master.mime_types — ' + CAST(@@ROWCOUNT AS varchar) + ' rows merged';

-- 6c. work_order_operation_types (31 distinct reales)
-- ESTRATEGIA: insertar nombres directamente desde woo para preservar bytes exactos.
-- Un code slug se deriva desde el nombre usando LOWER+REPLACE (el slug no se usa en el JOIN
-- de backfill FK — el JOIN es name=operation_name, garantizando concordancia perfecta de bytes).
-- Los nombres con caracteres UTF-8 garbled en BD se insertan tal cual — corrección de encoding
-- es tarea ADR separada.
INSERT INTO master.work_order_operation_types (code, name, description)
SELECT
    -- Derivar code único desde nombre limpio ASCII (primeras 60 chars normalizado)
    LEFT(
        LOWER(
            REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(
                REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(
                REPLACE(REPLACE(REPLACE(REPLACE(
                src.operation_name,
                ' ', '_'),'-','_'),'/','_'),':','_'),'(',''),')',''),
                ',',''),'ó','o'),'ñ','n'),'é','e'),'í','i'),'á','a'),'ú','u'),
                'à','a'),'ã','a'),'â','a'),'ê','e'),'î','i'),'ô','o'),'û','u')
        ),
        60
    ) + '_' + CAST(ROW_NUMBER() OVER (ORDER BY src.operation_name) AS varchar(3)),
    src.operation_name,
    NULL
FROM (SELECT DISTINCT operation_name FROM maintenance.work_order_operations WHERE operation_name IS NOT NULL) src
WHERE NOT EXISTS (
    SELECT 1 FROM master.work_order_operation_types t WHERE t.name = src.operation_name
);

-- Ahora actualizar descriptions y codes limpios para las 22 filas sin garbling
-- usando UPDATE por name-match exacto (ASCII-safe names)
UPDATE master.work_order_operation_types SET
    code = 'acabado_cnc', description = N'Operación de acabado en centro de mecanizado CNC'
WHERE name = N'Acabado CNC' AND (code <> 'acabado_cnc' OR description IS NULL);

UPDATE master.work_order_operation_types SET
    code = 'acabado_edm_hilo', description = N'Acabado por electroerosión de hilo'
WHERE name = N'Acabado EDM hilo' AND (code <> 'acabado_edm_hilo' OR description IS NULL);

UPDATE master.work_order_operation_types SET
    code = 'control_dim_post_afilado', description = N'Control dimensional tras operación de afilado'
WHERE name = N'Control dimensional post-afilado' AND (code <> 'control_dim_post_afilado' OR description IS NULL);

UPDATE master.work_order_operation_types SET
    code = 'desbaste_cnc', description = N'Desbaste genérico en CNC'
WHERE name = N'Desbaste CNC' AND (code <> 'desbaste_cnc' OR description IS NULL);

UPDATE master.work_order_operation_types SET
    code = 'desbaste_cnc_5ejes', description = N'Desbaste en centro CNC de 5 ejes'
WHERE name = N'Desbaste CNC 5 ejes' AND (code <> 'desbaste_cnc_5ejes' OR description IS NULL);

UPDATE master.work_order_operation_types SET
    code = 'desbaste_cnc_fresadora', description = N'Desbaste en fresadora CNC'
WHERE name = N'Desbaste CNC fresadora' AND (code <> 'desbaste_cnc_fresadora' OR description IS NULL);

UPDATE master.work_order_operation_types SET
    code = 'desmontaje_comp_afilar', description = N'Extracción de componentes para envío a afilado'
WHERE name = N'Desmontaje componentes a afilar' AND (code <> 'desmontaje_comp_afilar' OR description IS NULL);

UPDATE master.work_order_operation_types SET
    code = 'desmontaje_troquel_prensa', description = N'Extracción del troquel de la línea de prensas'
WHERE name = N'Desmontaje troquel de prensa' AND (code <> 'desmontaje_troquel_prensa' OR description IS NULL);

UPDATE master.work_order_operation_types SET
    code = 'edm_hilo_perfil', description = N'Electroerosión de hilo para perfiles complejos'
WHERE name = N'EDM hilo perfil' AND (code <> 'edm_hilo_perfil' OR description IS NULL);

UPDATE master.work_order_operation_types SET
    code = 'montaje_comp_en_troquel', description = N'Montaje de un único componente en el troquel'
WHERE name = N'Montaje componente en troquel' AND (code <> 'montaje_comp_en_troquel' OR description IS NULL);

UPDATE master.work_order_operation_types SET
    code = 'montaje_componente_nuevo', description = N'Instalación de componente nuevo (recambio)'
WHERE name = N'Montaje componente nuevo' AND (code <> 'montaje_componente_nuevo' OR description IS NULL);

UPDATE master.work_order_operation_types SET
    code = 'montaje_componentes_troquel', description = N'Montaje de múltiples componentes en el troquel'
WHERE name = N'Montaje componentes en troquel' AND (code <> 'montaje_componentes_troquel' OR description IS NULL);

UPDATE master.work_order_operation_types SET
    code = 'montaje_troquel_prensa', description = N'Instalación del troquel en la línea de prensas'
WHERE name = N'Montaje troquel en prensa' AND (code <> 'montaje_troquel_prensa' OR description IS NULL);

UPDATE master.work_order_operation_types SET
    code = 'rectificado_matrices', description = N'Rectificado de matrices e insertos de corte'
WHERE name = N'Rectificado matrices (insertos)' AND (code <> 'rectificado_matrices' OR description IS NULL);

UPDATE master.work_order_operation_types SET
    code = 'rectificado_plano', description = N'Rectificado plano de superficies de referencia'
WHERE name = N'Rectificado plano' AND (code <> 'rectificado_plano' OR description IS NULL);

UPDATE master.work_order_operation_types SET
    code = 'rectificado_post_tto', description = N'Rectificado dimensional tras tratamiento térmico'
WHERE name = N'Rectificado post-tratamiento' AND (code <> 'rectificado_post_tto' OR description IS NULL);

UPDATE master.work_order_operation_types SET
    code = 'rectificado_punzones', description = N'Afilado y rectificado de punzones de corte'
WHERE name = N'Rectificado punzones' AND (code <> 'rectificado_punzones' OR description IS NULL);

UPDATE master.work_order_operation_types SET
    code = 'recubrimiento_dlc', description = N'Aplicación de recubrimiento DLC (Diamond-Like Carbon)'
WHERE name = N'Recubrimiento DLC' AND (code <> 'recubrimiento_dlc' OR description IS NULL);

UPDATE master.work_order_operation_types SET
    code = 'recubrimiento_pvd_sub', description = N'Recubrimiento PVD/CVD por proveedor externo'
WHERE name = N'Recubrimiento PVD/CVD (SUBCONTRATADO)' AND (code <> 'recubrimiento_pvd_sub' OR description IS NULL);

UPDATE master.work_order_operation_types SET
    code = 'recubrimiento_tin', description = N'Aplicación de recubrimiento TiN (nitruro de titanio)'
WHERE name = N'Recubrimiento TiN' AND (code <> 'recubrimiento_tin' OR description IS NULL);

UPDATE master.work_order_operation_types SET
    code = 'tratamiento_termico', description = N'Tratamiento térmico interno'
WHERE name = N'Tratamiento termico' AND (code <> 'tratamiento_termico' OR description IS NULL);

UPDATE master.work_order_operation_types SET
    code = 'tryout_primera_pieza', description = N'Validación del primer golpe OK tras reacondicionamiento'
WHERE name = N'Tryout primera pieza' AND (code <> 'tryout_primera_pieza' OR description IS NULL);

-- Para las 9 filas con garbling: fix codes por LIKE-match (bytes parciales conocidos)
UPDATE master.work_order_operation_types SET
    code = 'control_metrologico_final', description = N'Inspección metrológica de cierre de OT'
WHERE name LIKE 'Control metr%gico final' AND code NOT IN ('control_metrologico_final');

UPDATE master.work_order_operation_types SET
    code = 'desmontaje_componente_dano', description = N'Extracción de componente deteriorado del troquel'
WHERE name LIKE 'Desmontaje componente da%ado' AND code NOT IN ('desmontaje_componente_dano');

UPDATE master.work_order_operation_types SET
    code = 'diagnostico_fallo', description = N'Análisis de causa raíz del fallo detectado'
WHERE name LIKE 'Diagn%stico del fallo' AND code NOT IN ('diagnostico_fallo');

UPDATE master.work_order_operation_types SET
    code = 'electroerosion_edm', description = N'Electroerosión genérica (hilo o penetración)'
WHERE name LIKE 'Electroerosi%n (EDM)' AND code NOT IN ('electroerosion_edm');

UPDATE master.work_order_operation_types SET
    code = 'fabricacion_recambio_urgente', description = N'Fabricación urgente de recambio no en stock'
WHERE name LIKE 'Fabricaci%n recambio urgente' AND code NOT IN ('fabricacion_recambio_urgente');

UPDATE master.work_order_operation_types SET
    code = 'sierra_preparacion_material', description = N'Corte y escuadrado de bloque de materia prima'
WHERE name LIKE 'Sierra - Preparaci%n material' AND code NOT IN ('sierra_preparacion_material');

UPDATE master.work_order_operation_types SET
    code = 'sustitucion_desde_stock', description = N'Sustitución directa desde almacén de recambios'
WHERE name LIKE 'Sustituci%n desde stock' AND code NOT IN ('sustitucion_desde_stock');

UPDATE master.work_order_operation_types SET
    code = 'tratamiento_termico_sub', description = N'Temple y revenido por proveedor especializado externo'
WHERE name LIKE 'Tratamiento t%rmico (SUBCONTRATADO)' AND code NOT IN ('tratamiento_termico_sub');

UPDATE master.work_order_operation_types SET
    code = 'tryout_verificacion', description = N'Tryout completo con verificación dimensional final'
WHERE name LIKE 'Tryout y verificaci%n' AND code NOT IN ('tryout_verificacion');

PRINT 'BACKFILL: master.work_order_operation_types — done (31 distinct from woo source)';

-- 6d. nexus_object_types (9 distinct reales)
MERGE master.nexus_object_types AS tgt
USING (
    VALUES
        ('department',          N'Departamento organizativo'),
        ('die',                 N'Troquel/utillaje de prensa'),
        ('machine',             N'Máquina o equipo de planta'),
        ('manufacturing_order', N'Orden de fabricación (OF)'),
        ('product',             N'Producto o referencia de catálogo'),
        ('staff',               N'Empleado o usuario del sistema'),
        ('table',               N'Tabla de base de datos (objeto BD)'),
        ('view',                N'Vista de base de datos (objeto BD)'),
        ('work_order',          N'Orden de trabajo de mantenimiento')
) AS src (name, description)
ON tgt.name = src.name
WHEN NOT MATCHED BY TARGET THEN
    INSERT (name, description) VALUES (src.name, src.description);
PRINT 'BACKFILL: master.nexus_object_types — ' + CAST(@@ROWCOUNT AS varchar) + ' rows merged';

-- 6e. cnc_machine_types (4 distinct reales)
MERGE master.cnc_machine_types AS tgt
USING (
    VALUES
        ('cnc_mill', 'Fresadora CNC',   N'Centro de mecanizado CNC de fresado'),
        ('grinder',  'Rectificadora',   N'Rectificadora plana o cilíndrica'),
        ('edm_sink', 'EDM Penetración', N'Electroerosión por penetración (sinker EDM)'),
        ('edm_wire', 'EDM Hilo',        N'Electroerosión por hilo (wire EDM)')
) AS src (code, name, description)
ON tgt.code = src.code
WHEN NOT MATCHED BY TARGET THEN
    INSERT (code, name, description) VALUES (src.code, src.name, src.description);
PRINT 'BACKFILL: master.cnc_machine_types — ' + CAST(@@ROWCOUNT AS varchar) + ' rows merged';

skip_block6:;
GO

-- ============================================================
-- BLOQUE 7: Añadir columnas FK NULL (sin breaking changes)
-- ============================================================
IF CAST(CONTEXT_INFO() AS binary(8)) = 0x56343631534B4950 GOTO skip_block7;

-- 7a. maintenance.documents.entity_type_id
IF NOT EXISTS (
    SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA='maintenance' AND TABLE_NAME='documents' AND COLUMN_NAME='entity_type_id'
)
BEGIN
    ALTER TABLE maintenance.documents
        ADD entity_type_id smallint NULL
            CONSTRAINT fk_documents_entity_type_id
                FOREIGN KEY REFERENCES master.document_entity_types(id);
    PRINT 'ADDED FK COL: maintenance.documents.entity_type_id';
END
ELSE PRINT 'EXISTS FK COL: maintenance.documents.entity_type_id';

-- 7b. maintenance.documents.mime_type_id
IF NOT EXISTS (
    SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA='maintenance' AND TABLE_NAME='documents' AND COLUMN_NAME='mime_type_id'
)
BEGIN
    ALTER TABLE maintenance.documents
        ADD mime_type_id smallint NULL
            CONSTRAINT fk_documents_mime_type_id
                FOREIGN KEY REFERENCES master.mime_types(id);
    PRINT 'ADDED FK COL: maintenance.documents.mime_type_id';
END
ELSE PRINT 'EXISTS FK COL: maintenance.documents.mime_type_id';

-- 7c. maintenance.work_order_operations.operation_type_id
IF NOT EXISTS (
    SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA='maintenance' AND TABLE_NAME='work_order_operations' AND COLUMN_NAME='operation_type_id'
)
BEGIN
    ALTER TABLE maintenance.work_order_operations
        ADD operation_type_id smallint NULL
            CONSTRAINT fk_woo_operation_type_id
                FOREIGN KEY REFERENCES master.work_order_operation_types(id);
    PRINT 'ADDED FK COL: maintenance.work_order_operations.operation_type_id';
END
ELSE PRINT 'EXISTS FK COL: maintenance.work_order_operations.operation_type_id';

-- 7d. nexus.object_index.object_type_id
IF NOT EXISTS (
    SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA='nexus' AND TABLE_NAME='object_index' AND COLUMN_NAME='object_type_id'
)
BEGIN
    ALTER TABLE nexus.object_index
        ADD object_type_id smallint NULL
            CONSTRAINT fk_object_index_object_type_id
                FOREIGN KEY REFERENCES master.nexus_object_types(id);
    PRINT 'ADDED FK COL: nexus.object_index.object_type_id';
END
ELSE PRINT 'EXISTS FK COL: nexus.object_index.object_type_id';

-- 7e. maintenance.cnc_programs.machine_type_id
IF NOT EXISTS (
    SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA='maintenance' AND TABLE_NAME='cnc_programs' AND COLUMN_NAME='machine_type_id'
)
BEGIN
    ALTER TABLE maintenance.cnc_programs
        ADD machine_type_id smallint NULL
            CONSTRAINT fk_cnc_programs_machine_type_id
                FOREIGN KEY REFERENCES master.cnc_machine_types(id);
    PRINT 'ADDED FK COL: maintenance.cnc_programs.machine_type_id';
END
ELSE PRINT 'EXISTS FK COL: maintenance.cnc_programs.machine_type_id';

skip_block7:;
GO

-- ============================================================
-- BLOQUE 8: Backfill FK columns desde columnas texto legacy
-- NOTA: SET QUOTED_IDENTIFIER ON obligatorio — tablas tienen filtered indexes
-- ============================================================
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
IF CAST(CONTEXT_INFO() AS binary(8)) = 0x56343631534B4950 GOTO skip_block8;

-- 8a. maintenance.documents.entity_type_id
UPDATE d
    SET d.entity_type_id = det.id
FROM maintenance.documents d
JOIN master.document_entity_types det ON det.name = d.entity_type
WHERE d.entity_type_id IS NULL AND d.entity_type IS NOT NULL;
PRINT 'BACKFILL FK: maintenance.documents.entity_type_id — ' + CAST(@@ROWCOUNT AS varchar) + ' rows updated';

-- 8b. maintenance.documents.mime_type_id
UPDATE d
    SET d.mime_type_id = mt.id
FROM maintenance.documents d
JOIN master.mime_types mt ON mt.mime_type = d.mime_type
WHERE d.mime_type_id IS NULL AND d.mime_type IS NOT NULL;
PRINT 'BACKFILL FK: maintenance.documents.mime_type_id — ' + CAST(@@ROWCOUNT AS varchar) + ' rows updated';

-- 8c. maintenance.work_order_operations.operation_type_id
UPDATE woo
    SET woo.operation_type_id = woot.id
FROM maintenance.work_order_operations woo
JOIN master.work_order_operation_types woot ON woot.name = woo.operation_name
WHERE woo.operation_type_id IS NULL AND woo.operation_name IS NOT NULL;
PRINT 'BACKFILL FK: maintenance.work_order_operations.operation_type_id — ' + CAST(@@ROWCOUNT AS varchar) + ' rows updated';

-- 8d. nexus.object_index.object_type_id
UPDATE oi
    SET oi.object_type_id = not_.id
FROM nexus.object_index oi
JOIN master.nexus_object_types not_ ON not_.name = oi.object_type
WHERE oi.object_type_id IS NULL AND oi.object_type IS NOT NULL;
PRINT 'BACKFILL FK: nexus.object_index.object_type_id — ' + CAST(@@ROWCOUNT AS varchar) + ' rows updated';

-- 8e. maintenance.cnc_programs.machine_type_id
UPDATE cp
    SET cp.machine_type_id = cmt.id
FROM maintenance.cnc_programs cp
JOIN master.cnc_machine_types cmt ON cmt.code = cp.machine_type
WHERE cp.machine_type_id IS NULL AND cp.machine_type IS NOT NULL;
PRINT 'BACKFILL FK: maintenance.cnc_programs.machine_type_id — ' + CAST(@@ROWCOUNT AS varchar) + ' rows updated';

skip_block8:;
GO

-- ============================================================
-- BLOQUES 9a-9e: Triggers de sincronización text→FK_id
-- CREATE OR ALTER TRIGGER (SQL Server 2016+) — idempotente por diseño
-- SET QUOTED_IDENTIFIER ON obligatorio antes del batch CREATE OR ALTER
-- (tablas con filtered indexes requieren esta opción activa en el trigger)
-- ============================================================

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

-- 9a: maintenance.documents sync entity_type_id
CREATE OR ALTER TRIGGER maintenance.tr_documents_sync_entity_type_id
ON maintenance.documents
AFTER INSERT, UPDATE
AS
BEGIN
    SET XACT_ABORT ON;
    SET NOCOUNT ON;
    IF NOT (UPDATE(entity_type)) RETURN;
    UPDATE d
        SET d.entity_type_id = det.id
    FROM maintenance.documents d
    JOIN inserted i ON i.id = d.id
    JOIN master.document_entity_types det ON det.name = i.entity_type
    WHERE i.entity_type IS NOT NULL;
END;
GO

PRINT 'TRIGGER: maintenance.tr_documents_sync_entity_type_id OK';
GO

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

-- 9b: maintenance.documents sync mime_type_id
CREATE OR ALTER TRIGGER maintenance.tr_documents_sync_mime_type_id
ON maintenance.documents
AFTER INSERT, UPDATE
AS
BEGIN
    SET XACT_ABORT ON;
    SET NOCOUNT ON;
    IF NOT (UPDATE(mime_type)) RETURN;
    UPDATE d
        SET d.mime_type_id = mt.id
    FROM maintenance.documents d
    JOIN inserted i ON i.id = d.id
    JOIN master.mime_types mt ON mt.mime_type = i.mime_type
    WHERE i.mime_type IS NOT NULL;
END;
GO

PRINT 'TRIGGER: maintenance.tr_documents_sync_mime_type_id OK';
GO

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

-- 9c: maintenance.work_order_operations sync operation_type_id
CREATE OR ALTER TRIGGER maintenance.tr_woo_sync_operation_type_id
ON maintenance.work_order_operations
AFTER INSERT, UPDATE
AS
BEGIN
    SET XACT_ABORT ON;
    SET NOCOUNT ON;
    IF NOT (UPDATE(operation_name)) RETURN;
    UPDATE woo
        SET woo.operation_type_id = woot.id
    FROM maintenance.work_order_operations woo
    JOIN inserted i ON i.id = woo.id
    JOIN master.work_order_operation_types woot ON woot.name = i.operation_name
    WHERE i.operation_name IS NOT NULL;
END;
GO

PRINT 'TRIGGER: maintenance.tr_woo_sync_operation_type_id OK';
GO

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

-- 9d: nexus.object_index sync object_type_id
CREATE OR ALTER TRIGGER nexus.tr_object_index_sync_object_type_id
ON nexus.object_index
AFTER INSERT, UPDATE
AS
BEGIN
    SET XACT_ABORT ON;
    SET NOCOUNT ON;
    IF NOT (UPDATE(object_type)) RETURN;
    UPDATE oi
        SET oi.object_type_id = not_.id
    FROM nexus.object_index oi
    JOIN inserted i ON i.id = oi.id
    JOIN master.nexus_object_types not_ ON not_.name = i.object_type
    WHERE i.object_type IS NOT NULL;
END;
GO

PRINT 'TRIGGER: nexus.tr_object_index_sync_object_type_id OK';
GO

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

-- 9e: maintenance.cnc_programs sync machine_type_id
CREATE OR ALTER TRIGGER maintenance.tr_cnc_programs_sync_machine_type_id
ON maintenance.cnc_programs
AFTER INSERT, UPDATE
AS
BEGIN
    SET XACT_ABORT ON;
    SET NOCOUNT ON;
    IF NOT (UPDATE(machine_type)) RETURN;
    UPDATE cp
        SET cp.machine_type_id = cmt.id
    FROM maintenance.cnc_programs cp
    JOIN inserted i ON i.id = cp.id
    JOIN master.cnc_machine_types cmt ON cmt.code = i.machine_type
    WHERE i.machine_type IS NOT NULL;
END;
GO

PRINT 'TRIGGER: maintenance.tr_cnc_programs_sync_machine_type_id OK';
GO

-- ============================================================
-- BLOQUE 10: ai.zero_typing_violations → 'planned_fix'
--            + dbo.migration_history INSERT
-- ============================================================
IF CAST(CONTEXT_INFO() AS binary(8)) = 0x56343631534B4950 GOTO skip_block10;

BEGIN TRY
BEGIN TRANSACTION;

UPDATE ai.zero_typing_violations
SET status = 'planned_fix'
WHERE
    (schema_name='maintenance' AND table_name='documents'              AND column_name='entity_type')
 OR (schema_name='maintenance' AND table_name='documents'              AND column_name='mime_type')
 OR (schema_name='maintenance' AND table_name='work_order_operations'  AND column_name='operation_name')
 OR (schema_name='nexus'       AND table_name='object_index'           AND column_name='object_type')
 OR (schema_name='maintenance' AND table_name='cnc_programs'           AND column_name='machine_type');

PRINT 'STATUS UPDATE: ai.zero_typing_violations → planned_fix (' + CAST(@@ROWCOUNT AS varchar) + ' rows)';

INSERT INTO dbo.migration_history
    (version, script_name, checksum, applied_by, applied_at, success, created_at)
VALUES (
    '461',
    'V461_master_tables_zero_typing_top5.sql',
    CONVERT(varchar(64), HASHBYTES('SHA2_256',
        'V461:master.document_entity_types+master.mime_types+master.work_order_operation_types+master.nexus_object_types+master.cnc_machine_types'
    ), 2),
    SYSTEM_USER,
    SYSUTCDATETIME(),
    1,
    SYSUTCDATETIME()
);
PRINT 'REGISTERED: dbo.migration_history version=461';

COMMIT TRANSACTION;
PRINT '=== V461 COMMIT OK ===';

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    DECLARE @err nvarchar(4000) = ERROR_MESSAGE();
    DECLARE @sev int = ERROR_SEVERITY();
    DECLARE @sta int = ERROR_STATE();
    PRINT 'V461 ROLLBACK: ' + @err;
    RAISERROR(@err, @sev, @sta);
END CATCH;

skip_block10:;
GO

-- ============================================================
-- BLOQUE 11: POST-FLIGHT verificación (8 capas)
-- ============================================================
PRINT '';
PRINT '=== V461 POST-FLIGHT CHECK ===';

-- Capa 1: 5 master tables existen
SELECT
    'master.document_entity_types'     AS tbl, COUNT(*) AS rows FROM master.document_entity_types
UNION ALL SELECT 'master.mime_types',           COUNT(*) FROM master.mime_types
UNION ALL SELECT 'master.work_order_operation_types', COUNT(*) FROM master.work_order_operation_types
UNION ALL SELECT 'master.nexus_object_types',   COUNT(*) FROM master.nexus_object_types
UNION ALL SELECT 'master.cnc_machine_types',    COUNT(*) FROM master.cnc_machine_types;

-- Capa 2: 5 FK columns existen
SELECT
    TABLE_SCHEMA + '.' + TABLE_NAME + '.' + COLUMN_NAME AS fk_col,
    DATA_TYPE, IS_NULLABLE
FROM INFORMATION_SCHEMA.COLUMNS
WHERE
    (TABLE_SCHEMA='maintenance' AND TABLE_NAME='documents'             AND COLUMN_NAME IN ('entity_type_id','mime_type_id'))
 OR (TABLE_SCHEMA='maintenance' AND TABLE_NAME='work_order_operations' AND COLUMN_NAME='operation_type_id')
 OR (TABLE_SCHEMA='nexus'       AND TABLE_NAME='object_index'          AND COLUMN_NAME='object_type_id')
 OR (TABLE_SCHEMA='maintenance' AND TABLE_NAME='cnc_programs'          AND COLUMN_NAME='machine_type_id')
ORDER BY fk_col;

-- Capa 3: FK backfill coverage
SELECT 'documents.entity_type_id'    AS col, COUNT(*) AS total,
       SUM(CASE WHEN entity_type_id IS NOT NULL THEN 1 ELSE 0 END) AS filled,
       SUM(CASE WHEN entity_type_id IS NULL AND entity_type IS NOT NULL THEN 1 ELSE 0 END) AS orphan
FROM maintenance.documents
UNION ALL
SELECT 'documents.mime_type_id',     COUNT(*),
       SUM(CASE WHEN mime_type_id IS NOT NULL THEN 1 ELSE 0 END),
       SUM(CASE WHEN mime_type_id IS NULL AND mime_type IS NOT NULL THEN 1 ELSE 0 END)
FROM maintenance.documents
UNION ALL
SELECT 'woo.operation_type_id',      COUNT(*),
       SUM(CASE WHEN operation_type_id IS NOT NULL THEN 1 ELSE 0 END),
       SUM(CASE WHEN operation_type_id IS NULL AND operation_name IS NOT NULL THEN 1 ELSE 0 END)
FROM maintenance.work_order_operations
UNION ALL
SELECT 'object_index.object_type_id',COUNT(*),
       SUM(CASE WHEN object_type_id IS NOT NULL THEN 1 ELSE 0 END),
       SUM(CASE WHEN object_type_id IS NULL AND object_type IS NOT NULL THEN 1 ELSE 0 END)
FROM nexus.object_index
UNION ALL
SELECT 'cnc_programs.machine_type_id',COUNT(*),
       SUM(CASE WHEN machine_type_id IS NOT NULL THEN 1 ELSE 0 END),
       SUM(CASE WHEN machine_type_id IS NULL AND machine_type IS NOT NULL THEN 1 ELSE 0 END)
FROM maintenance.cnc_programs;

-- Capa 4: 5 triggers existen
SELECT name AS trigger_name, OBJECT_SCHEMA_NAME(parent_id) AS tbl_schema
FROM sys.triggers
WHERE name IN (
    'tr_documents_sync_entity_type_id',
    'tr_documents_sync_mime_type_id',
    'tr_woo_sync_operation_type_id',
    'tr_object_index_sync_object_type_id',
    'tr_cnc_programs_sync_machine_type_id'
)
ORDER BY name;

-- Capa 5: violations actualizadas
SELECT schema_name, table_name, column_name, status
FROM ai.zero_typing_violations
WHERE
    (schema_name='maintenance' AND table_name='documents'              AND column_name IN ('entity_type','mime_type'))
 OR (schema_name='maintenance' AND table_name='work_order_operations'  AND column_name='operation_name')
 OR (schema_name='nexus'       AND table_name='object_index'           AND column_name='object_type')
 OR (schema_name='maintenance' AND table_name='cnc_programs'           AND column_name='machine_type')
ORDER BY table_name, column_name;

-- Capa 6: migration_history registrada
SELECT version, script_name, applied_at, success
FROM dbo.migration_history
WHERE version = '461';

-- Capa 7: FK constraints existen en sys.foreign_keys
SELECT fk.name AS fk_name,
       OBJECT_SCHEMA_NAME(fk.parent_object_id) + '.' + OBJECT_NAME(fk.parent_object_id) AS parent,
       OBJECT_SCHEMA_NAME(fk.referenced_object_id) + '.' + OBJECT_NAME(fk.referenced_object_id) AS ref
FROM sys.foreign_keys fk
WHERE fk.name IN (
    'fk_documents_entity_type_id',
    'fk_documents_mime_type_id',
    'fk_woo_operation_type_id',
    'fk_object_index_object_type_id',
    'fk_cnc_programs_machine_type_id'
)
ORDER BY fk.name;

-- Capa 8: columnas legacy intactas (NO se eliminaron)
SELECT TABLE_SCHEMA, TABLE_NAME, COLUMN_NAME, DATA_TYPE
FROM INFORMATION_SCHEMA.COLUMNS
WHERE
    (TABLE_SCHEMA='maintenance' AND TABLE_NAME='documents'             AND COLUMN_NAME IN ('entity_type','mime_type'))
 OR (TABLE_SCHEMA='maintenance' AND TABLE_NAME='work_order_operations' AND COLUMN_NAME='operation_name')
 OR (TABLE_SCHEMA='nexus'       AND TABLE_NAME='object_index'          AND COLUMN_NAME='object_type')
 OR (TABLE_SCHEMA='maintenance' AND TABLE_NAME='cnc_programs'          AND COLUMN_NAME='machine_type')
ORDER BY TABLE_NAME, COLUMN_NAME;

PRINT '=== V461 POST-FLIGHT COMPLETE ===';
GO
