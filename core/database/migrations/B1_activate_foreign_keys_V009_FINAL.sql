/*
================================================================================
  PaverOS — B1: Activar FKs comentadas en spare_part_inventory area
================================================================================
  Script:     B1_activate_foreign_keys_V009_FINAL.sql
  Fecha:      2026-06-30
  Autor:      Claude (Opus arquitectura + Sonnet implementación)
  Referencia: ADR-004 Sprint 2.1 (V009 revision final)

  OBJETIVO:
    Activar las FKs que quedaron comentadas en V001 (master.manufacturers)
    y en master.code_translations → engineering.component_instances.

  TABLAS AFECTADAS:
    - master.manufacturers        → nexus.companies(company_id)
    - master.manufacturers        → master.suppliers(supplier_id)
    - master.code_translations    → engineering.component_instances(id)
      *** IMPORTANTE: PK en component_instances es columna 'id', NO 'instance_id'
          (verificado en V002 línea 44: "PK real: columna `id` (UNIQUEIDENTIFIER)")

  SECUENCIA OBLIGATORIA:
    PASO 1 — Auditoría PKs destino (queries de verificación)
    PASO 2 — Detección y limpieza de orphans
    PASO 3 — Activar FKs (solo si PKs destino existen y orphans = 0)
    PASO 4 — Verificación final

  TRIGGER PROTECCIÓN:
    trg_protect_critical_tables protege tablas críticas.
    master.manufacturers y master.code_translations NO están en la lista de 19
    tablas protegidas — no se requiere deshabilitar trigger.

  ROLLBACK SCRIPT: Ver sección ROLLBACK al final de este archivo.

  NORMAS PaverOS:
    - IDEMPOTENTE: cada paso verifica antes de actuar
    - SET XACT_ABORT ON: rollback automático en error
    - Triple verificación: ejecución → resultado → impacto
================================================================================
*/

USE PaverBD_STAGING;
GO

SET XACT_ABORT ON;
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

PRINT '================================================================================';
PRINT '  PaverOS B1 — Activar FKs spare_part_inventory area';
PRINT CONCAT('  Inicio: ', CONVERT(NVARCHAR, SYSUTCDATETIME(), 126));
PRINT '================================================================================';
PRINT '';

-- =============================================================================
-- PASO 1: AUDITORÍA DE PKs DESTINO
-- Verificar que las tablas y columnas PK destino existen y tienen el tipo correcto
-- "confiar pero verificar" — ADR D3 doctrina
-- =============================================================================

PRINT '--- PASO 1: Auditoría PKs destino ---';
PRINT '';

-- 1a. Verificar nexus.companies(company_id)
PRINT '1a. nexus.companies — verificando PK...';
IF EXISTS (
    SELECT 1 FROM sys.tables t
    JOIN sys.schemas s ON t.schema_id = s.schema_id
    WHERE s.name = 'nexus' AND t.name = 'companies'
)
BEGIN
    -- Verificar que company_id existe y es PK / UNIQUE
    SELECT
        'nexus.companies'               AS tabla,
        c.name                          AS columna,
        tp.name                         AS tipo,
        c.is_nullable                   AS nullable,
        CASE WHEN pk.column_id IS NOT NULL THEN 'SI (PK)' ELSE 'NO (verificar)' END AS es_pk,
        (SELECT COUNT(*) FROM nexus.companies) AS total_filas
    FROM sys.columns c
    JOIN sys.types tp ON c.user_type_id = tp.user_type_id
    JOIN sys.tables t ON c.object_id = t.object_id
    JOIN sys.schemas s ON t.schema_id = s.schema_id
    LEFT JOIN (
        SELECT ic.object_id, ic.column_id
        FROM sys.index_columns ic
        JOIN sys.indexes i ON ic.object_id = i.object_id AND ic.index_id = i.index_id
        WHERE i.is_primary_key = 1
    ) pk ON c.object_id = pk.object_id AND c.column_id = pk.column_id
    WHERE s.name = 'nexus' AND t.name = 'companies' AND c.name = 'company_id';

    PRINT '   [OK] nexus.companies encontrada. Ver resultado arriba.';
END
ELSE
BEGIN
    PRINT '   [AVISO] nexus.companies NO EXISTE — FK_manufacturers_company sera SKIPPED';
END

-- 1b. Verificar master.suppliers(supplier_id)
PRINT '';
PRINT '1b. master.suppliers — verificando PK...';
IF EXISTS (
    SELECT 1 FROM sys.tables t
    JOIN sys.schemas s ON t.schema_id = s.schema_id
    WHERE s.name = 'master' AND t.name = 'suppliers'
)
BEGIN
    SELECT
        'master.suppliers'              AS tabla,
        c.name                          AS columna,
        tp.name                         AS tipo,
        c.is_nullable                   AS nullable,
        CASE WHEN pk.column_id IS NOT NULL THEN 'SI (PK)' ELSE 'NO (verificar)' END AS es_pk,
        (SELECT COUNT(*) FROM master.suppliers) AS total_filas
    FROM sys.columns c
    JOIN sys.types tp ON c.user_type_id = tp.user_type_id
    JOIN sys.tables t ON c.object_id = t.object_id
    JOIN sys.schemas s ON t.schema_id = s.schema_id
    LEFT JOIN (
        SELECT ic.object_id, ic.column_id
        FROM sys.index_columns ic
        JOIN sys.indexes i ON ic.object_id = i.object_id AND ic.index_id = i.index_id
        WHERE i.is_primary_key = 1
    ) pk ON c.object_id = pk.object_id AND c.column_id = pk.column_id
    WHERE s.name = 'master' AND t.name = 'suppliers' AND c.name = 'supplier_id';

    PRINT '   [OK] master.suppliers encontrada. Ver resultado arriba.';
END
ELSE
BEGIN
    PRINT '   [AVISO] master.suppliers NO EXISTE — FK_manufacturers_supplier sera SKIPPED';
END

-- 1c. Verificar engineering.component_instances(id)
-- CRITICO: la PK es 'id', NO 'instance_id' (doc V002 linea 44)
PRINT '';
PRINT '1c. engineering.component_instances — verificando PK (columna "id")...';
IF EXISTS (
    SELECT 1 FROM sys.tables t
    JOIN sys.schemas s ON t.schema_id = s.schema_id
    WHERE s.name = 'engineering' AND t.name = 'component_instances'
)
BEGIN
    SELECT
        'engineering.component_instances' AS tabla,
        c.name                            AS columna,
        tp.name                           AS tipo,
        c.is_nullable                     AS nullable,
        CASE WHEN pk.column_id IS NOT NULL THEN 'SI (PK)' ELSE 'NO (verificar)' END AS es_pk,
        (SELECT COUNT(*) FROM engineering.component_instances) AS total_filas
    FROM sys.columns c
    JOIN sys.types tp ON c.user_type_id = tp.user_type_id
    JOIN sys.tables t ON c.object_id = t.object_id
    JOIN sys.schemas s ON t.schema_id = s.schema_id
    LEFT JOIN (
        SELECT ic.object_id, ic.column_id
        FROM sys.index_columns ic
        JOIN sys.indexes i ON ic.object_id = i.object_id AND ic.index_id = i.index_id
        WHERE i.is_primary_key = 1
    ) pk ON c.object_id = pk.object_id AND c.column_id = pk.column_id
    WHERE s.name = 'engineering' AND t.name = 'component_instances'
      AND c.name IN ('id', 'instance_id')   -- verificar ambas por si la BD difiere
    ORDER BY c.name;

    PRINT '   [OK] engineering.component_instances encontrada.';
    PRINT '   [CRITICO] Confirmar visualmente cual columna es PK antes de continuar.';
    PRINT '             V002 documenta PK = columna "id". Si la BD tiene "instance_id" como PK,';
    PRINT '             ajustar la FK en el PASO 3 manualmente.';
END
ELSE
BEGIN
    PRINT '   [AVISO] engineering.component_instances NO EXISTE — FK_code_translations_instance sera SKIPPED';
END

-- 1d. Estado actual de FKs ya existentes (evitar duplicados)
PRINT '';
PRINT '1d. FKs ya existentes en tablas afectadas (evitar duplicados)...';
SELECT
    fk.name                                             AS fk_nombre,
    SCHEMA_NAME(tp.schema_id) + '.' + tp.name          AS tabla_padre,
    COL_NAME(fkc.parent_object_id, fkc.parent_column_id) AS columna_padre,
    SCHEMA_NAME(tr.schema_id) + '.' + tr.name          AS tabla_ref,
    COL_NAME(fkc.referenced_object_id, fkc.referenced_column_id) AS columna_ref,
    fk.is_disabled                                      AS deshabilitada
FROM sys.foreign_keys fk
JOIN sys.foreign_key_columns fkc ON fk.object_id = fkc.constraint_object_id
JOIN sys.tables tp ON fk.parent_object_id = tp.object_id
JOIN sys.tables tr ON fk.referenced_object_id = tr.object_id
WHERE tp.name IN ('manufacturers', 'code_translations')
  AND SCHEMA_NAME(tp.schema_id) = 'master'
ORDER BY tabla_padre, fk_nombre;

PRINT '';
PRINT '--- PASO 1 completado. Revisar resultados antes de continuar ---';
PRINT '';

-- =============================================================================
-- PASO 2: DETECCIÓN Y LIMPIEZA DE ORPHANS
-- Verificar integridad de datos antes de crear FKs
-- Si hay orphans, la FK fallara — mejor detectarlos primero
-- =============================================================================

PRINT '--- PASO 2: Detección de orphans ---';
PRINT '';

-- 2a. Orphans en manufacturers.company_id → nexus.companies
PRINT '2a. Orphans manufacturers.company_id → nexus.companies...';
IF EXISTS (SELECT 1 FROM sys.tables t JOIN sys.schemas s ON t.schema_id = s.schema_id WHERE s.name = 'nexus' AND t.name = 'companies')
   AND EXISTS (SELECT 1 FROM sys.tables t JOIN sys.schemas s ON t.schema_id = s.schema_id WHERE s.name = 'master' AND t.name = 'manufacturers')
BEGIN
    SELECT COUNT(*) AS orphans_company_id,
           'manufacturers.company_id no existe en nexus.companies' AS descripcion
    FROM master.manufacturers m
    WHERE m.company_id IS NOT NULL
      AND NOT EXISTS (SELECT 1 FROM nexus.companies c WHERE c.company_id = m.company_id);

    -- Detalle de orphans (si los hay)
    SELECT TOP 10
        m.manufacturer_id,
        m.manufacturer_code,
        m.company_id AS company_id_huerfano,
        'NO EXISTE en nexus.companies' AS estado
    FROM master.manufacturers m
    WHERE m.company_id IS NOT NULL
      AND NOT EXISTS (SELECT 1 FROM nexus.companies c WHERE c.company_id = m.company_id);
END
ELSE
    PRINT '   [SKIP] nexus.companies o master.manufacturers no existe';

-- 2b. Orphans en manufacturers.supplier_id → master.suppliers
PRINT '';
PRINT '2b. Orphans manufacturers.supplier_id → master.suppliers...';
IF EXISTS (SELECT 1 FROM sys.tables t JOIN sys.schemas s ON t.schema_id = s.schema_id WHERE s.name = 'master' AND t.name = 'suppliers')
   AND EXISTS (SELECT 1 FROM sys.tables t JOIN sys.schemas s ON t.schema_id = s.schema_id WHERE s.name = 'master' AND t.name = 'manufacturers')
BEGIN
    SELECT COUNT(*) AS orphans_supplier_id,
           'manufacturers.supplier_id no existe en master.suppliers' AS descripcion
    FROM master.manufacturers m
    WHERE m.supplier_id IS NOT NULL
      AND NOT EXISTS (SELECT 1 FROM master.suppliers s WHERE s.supplier_id = m.supplier_id);

    SELECT TOP 10
        m.manufacturer_id,
        m.manufacturer_code,
        m.supplier_id AS supplier_id_huerfano,
        'NO EXISTE en master.suppliers' AS estado
    FROM master.manufacturers m
    WHERE m.supplier_id IS NOT NULL
      AND NOT EXISTS (SELECT 1 FROM master.suppliers s WHERE s.supplier_id = m.supplier_id);
END
ELSE
    PRINT '   [SKIP] master.suppliers o master.manufacturers no existe';

-- 2c. Orphans en code_translations.instance_id → engineering.component_instances(id)
PRINT '';
PRINT '2c. Orphans code_translations.instance_id → engineering.component_instances(id)...';
IF EXISTS (SELECT 1 FROM sys.tables t JOIN sys.schemas s ON t.schema_id = s.schema_id WHERE s.name = 'engineering' AND t.name = 'component_instances')
   AND EXISTS (SELECT 1 FROM sys.tables t JOIN sys.schemas s ON t.schema_id = s.schema_id WHERE s.name = 'master' AND t.name = 'code_translations')
BEGIN
    -- Verificar contra columna 'id' (PK documentada en V002)
    IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id = t.object_id
               JOIN sys.schemas s ON t.schema_id = s.schema_id
               WHERE s.name = 'engineering' AND t.name = 'component_instances' AND c.name = 'id')
    BEGIN
        SELECT COUNT(*) AS orphans_instance_id,
               'code_translations.instance_id no existe en component_instances.id' AS descripcion
        FROM master.code_translations ct
        WHERE ct.instance_id IS NOT NULL
          AND NOT EXISTS (SELECT 1 FROM engineering.component_instances ci WHERE ci.id = ct.instance_id);

        SELECT TOP 10
            ct.translation_id,
            ct.smart_code,
            ct.instance_id AS instance_id_huerfano,
            'NO EXISTE en engineering.component_instances.id' AS estado
        FROM master.code_translations ct
        WHERE ct.instance_id IS NOT NULL
          AND NOT EXISTS (SELECT 1 FROM engineering.component_instances ci WHERE ci.id = ct.instance_id);
    END
    ELSE
    BEGIN
        PRINT '   [AVISO] Columna "id" no encontrada en component_instances.';
        PRINT '           Buscar PK real:';
        SELECT c.name AS columna, tp.name AS tipo,
               CASE WHEN pk.column_id IS NOT NULL THEN 'PK' ELSE '' END AS es_pk
        FROM sys.columns c
        JOIN sys.types tp ON c.user_type_id = tp.user_type_id
        JOIN sys.tables t ON c.object_id = t.object_id
        JOIN sys.schemas s ON t.schema_id = s.schema_id
        LEFT JOIN (
            SELECT ic.object_id, ic.column_id
            FROM sys.index_columns ic
            JOIN sys.indexes i ON ic.object_id = i.object_id AND ic.index_id = i.index_id
            WHERE i.is_primary_key = 1
        ) pk ON c.object_id = pk.object_id AND c.column_id = pk.column_id
        WHERE s.name = 'engineering' AND t.name = 'component_instances'
          AND tp.name = 'uniqueidentifier'
        ORDER BY CASE WHEN pk.column_id IS NOT NULL THEN 0 ELSE 1 END, c.name;
    END
END
ELSE
    PRINT '   [SKIP] engineering.component_instances o master.code_translations no existe';

PRINT '';
PRINT '=== PARAR AQUI. Revisar PASO 1 y PASO 2 antes de ejecutar PASO 3. ===';
PRINT '=== Si hay orphans > 0, ejecutar PASO 2b_CLEANUP primero.         ===';
PRINT '';
GO

-- =============================================================================
-- PASO 2b_CLEANUP: Limpieza de orphans (SOLO ejecutar si PASO 2 detecta orphans)
-- Este bloque esta comentado por defecto — descomentar si hay orphans
-- =============================================================================

/*
-- DESCOMENTAR SOLO SI HAY ORPHANS DETECTADOS EN PASO 2

BEGIN TRY
    BEGIN TRANSACTION;

    PRINT '--- PASO 2b: Limpieza de orphans ---';
    PRINT CONCAT('Inicio limpieza: ', CONVERT(NVARCHAR, SYSUTCDATETIME(), 126));

    -- Limpiar orphans en manufacturers.company_id
    -- Opcion A: NULL (si la columna permite NULL)
    -- UPDATE master.manufacturers SET company_id = NULL
    -- WHERE company_id IS NOT NULL
    --   AND NOT EXISTS (SELECT 1 FROM nexus.companies c WHERE c.company_id = manufacturers.company_id);

    -- Limpiar orphans en manufacturers.supplier_id
    -- UPDATE master.manufacturers SET supplier_id = NULL
    -- WHERE supplier_id IS NOT NULL
    --   AND NOT EXISTS (SELECT 1 FROM master.suppliers s WHERE s.supplier_id = manufacturers.supplier_id);

    -- Limpiar orphans en code_translations.instance_id
    -- OPCION PREFERIDA: DELETE de traducciones huerfanas (no hay instancia → traduccion invalida)
    -- DELETE FROM master.code_translations
    -- WHERE instance_id IS NOT NULL
    --   AND NOT EXISTS (SELECT 1 FROM engineering.component_instances ci WHERE ci.id = code_translations.instance_id);

    COMMIT TRANSACTION;
    PRINT '--- Limpieza completada ---';

END TRY
BEGIN CATCH
    ROLLBACK TRANSACTION;
    PRINT '[ERROR] Limpieza fallida: ' + ERROR_MESSAGE();
    THROW;
END CATCH
GO
*/

-- =============================================================================
-- PASO 3: ACTIVAR FKs
-- Solo ejecutar despues de confirmar PASO 1 y PASO 2 (orphans = 0)
-- Cada FK en bloque TRY independiente → error en una no bloquea las demas
-- =============================================================================

PRINT '--- PASO 3: Activar FKs ---';
PRINT '';
PRINT 'PREREQUISITO: Confirmar que PASO 2 mostro 0 orphans en cada FK.';
PRINT '';

-- FK 1: master.manufacturers → nexus.companies(company_id)
-- Semantica: internal manufacturer debe pertenecer a una empresa del grupo
BEGIN TRY
    BEGIN TRANSACTION;

    IF EXISTS (SELECT 1 FROM sys.tables t JOIN sys.schemas s ON t.schema_id = s.schema_id WHERE s.name = 'nexus' AND t.name = 'companies')
    BEGIN
        -- Verificar que la columna company_id existe en nexus.companies como PK
        IF EXISTS (
            SELECT 1
            FROM sys.indexes i
            JOIN sys.index_columns ic ON i.object_id = ic.object_id AND i.index_id = ic.index_id
            JOIN sys.columns c ON ic.object_id = c.object_id AND ic.column_id = c.column_id
            JOIN sys.tables t ON i.object_id = t.object_id
            JOIN sys.schemas s ON t.schema_id = s.schema_id
            WHERE s.name = 'nexus' AND t.name = 'companies' AND c.name = 'company_id'
              AND i.is_primary_key = 1
        )
        BEGIN
            IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_manufacturers_company')
            BEGIN
                ALTER TABLE master.manufacturers
                ADD CONSTRAINT FK_manufacturers_company
                    FOREIGN KEY (company_id) REFERENCES nexus.companies(company_id)
                    ON DELETE NO ACTION
                    ON UPDATE CASCADE;

                PRINT '[B1] FK_manufacturers_company ACTIVADA';
                PRINT '     master.manufacturers.company_id → nexus.companies(company_id)';
            END
            ELSE
                PRINT '[B1] FK_manufacturers_company ya existe — omitida.';
        END
        ELSE
        BEGIN
            PRINT '[B1] AVISO: company_id NO es PK en nexus.companies.';
            PRINT '     Verificar columna PK correcta antes de activar esta FK.';
        END
    END
    ELSE
        PRINT '[B1] FK_manufacturers_company SKIPPED: nexus.companies no existe';

    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT '[B1] ERROR FK_manufacturers_company: ' + ERROR_MESSAGE();
    PRINT '     Continuando con siguiente FK...';
END CATCH
GO

-- FK 2: master.manufacturers → master.suppliers(supplier_id)
-- Semantica: external manufacturer debe estar registrado como proveedor
BEGIN TRY
    BEGIN TRANSACTION;

    IF EXISTS (SELECT 1 FROM sys.tables t JOIN sys.schemas s ON t.schema_id = s.schema_id WHERE s.name = 'master' AND t.name = 'suppliers')
    BEGIN
        -- Verificar supplier_id es PK en master.suppliers
        IF EXISTS (
            SELECT 1
            FROM sys.indexes i
            JOIN sys.index_columns ic ON i.object_id = ic.object_id AND i.index_id = ic.index_id
            JOIN sys.columns c ON ic.object_id = c.object_id AND ic.column_id = c.column_id
            JOIN sys.tables t ON i.object_id = t.object_id
            JOIN sys.schemas s ON t.schema_id = s.schema_id
            WHERE s.name = 'master' AND t.name = 'suppliers' AND c.name = 'supplier_id'
              AND i.is_primary_key = 1
        )
        BEGIN
            IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_manufacturers_supplier')
            BEGIN
                ALTER TABLE master.manufacturers
                ADD CONSTRAINT FK_manufacturers_supplier
                    FOREIGN KEY (supplier_id) REFERENCES master.suppliers(supplier_id)
                    ON DELETE NO ACTION
                    ON UPDATE CASCADE;

                PRINT '[B1] FK_manufacturers_supplier ACTIVADA';
                PRINT '     master.manufacturers.supplier_id → master.suppliers(supplier_id)';
            END
            ELSE
                PRINT '[B1] FK_manufacturers_supplier ya existe — omitida.';
        END
        ELSE
        BEGIN
            PRINT '[B1] AVISO: supplier_id NO es PK en master.suppliers.';
            PRINT '     Verificar columna PK correcta:';
            SELECT c.name AS columna, tp.name AS tipo
            FROM sys.columns c
            JOIN sys.types tp ON c.user_type_id = tp.user_type_id
            JOIN sys.tables t ON c.object_id = t.object_id
            JOIN sys.schemas s ON t.schema_id = s.schema_id
            JOIN sys.indexes i ON t.object_id = i.object_id
            JOIN sys.index_columns ic ON i.object_id = ic.object_id AND i.index_id = ic.index_id
                AND ic.column_id = c.column_id
            WHERE s.name = 'master' AND t.name = 'suppliers' AND i.is_primary_key = 1;
        END
    END
    ELSE
        PRINT '[B1] FK_manufacturers_supplier SKIPPED: master.suppliers no existe';

    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT '[B1] ERROR FK_manufacturers_supplier: ' + ERROR_MESSAGE();
    PRINT '     Continuando con siguiente FK...';
END CATCH
GO

-- FK 3: master.code_translations → engineering.component_instances(id)
-- Semantica: cada traduccion de codigo pertenece a una instancia fisica del componente
-- CRITICO: la FK usa columna 'id' en component_instances (no 'instance_id')
-- La columna en code_translations que almacena el valor se llama 'instance_id'
BEGIN TRY
    BEGIN TRANSACTION;

    IF EXISTS (SELECT 1 FROM sys.tables t JOIN sys.schemas s ON t.schema_id = s.schema_id WHERE s.name = 'engineering' AND t.name = 'component_instances')
    BEGIN
        -- Detectar nombre real de la PK en component_instances
        DECLARE @pk_col_name NVARCHAR(128) = NULL;

        -- Primero intentar 'id' (documentado en V002)
        IF EXISTS (
            SELECT 1
            FROM sys.indexes i
            JOIN sys.index_columns ic ON i.object_id = ic.object_id AND i.index_id = ic.index_id
            JOIN sys.columns c ON ic.object_id = c.object_id AND ic.column_id = c.column_id
            JOIN sys.tables t ON i.object_id = t.object_id
            JOIN sys.schemas s ON t.schema_id = s.schema_id
            WHERE s.name = 'engineering' AND t.name = 'component_instances' AND c.name = 'id'
              AND i.is_primary_key = 1
        )
            SET @pk_col_name = 'id';

        -- Si 'id' no es PK, intentar 'instance_id'
        IF @pk_col_name IS NULL
        BEGIN
            IF EXISTS (
                SELECT 1
                FROM sys.indexes i
                JOIN sys.index_columns ic ON i.object_id = ic.object_id AND i.index_id = ic.index_id
                JOIN sys.columns c ON ic.object_id = c.object_id AND ic.column_id = c.column_id
                JOIN sys.tables t ON i.object_id = t.object_id
                JOIN sys.schemas s ON t.schema_id = s.schema_id
                WHERE s.name = 'engineering' AND t.name = 'component_instances' AND c.name = 'instance_id'
                  AND i.is_primary_key = 1
            )
                SET @pk_col_name = 'instance_id';
        END

        PRINT CONCAT('[B1] PK detectada en component_instances: ', ISNULL(@pk_col_name, 'NO DETECTADA'));

        IF @pk_col_name IS NOT NULL
        BEGIN
            IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_code_translations_instance')
            BEGIN
                -- La FK referencia la PK detectada dinamicamente
                -- NOTA: ALTER TABLE no acepta variables — usar IF/ELSE con SQL estatico
                IF @pk_col_name = 'id'
                BEGIN
                    ALTER TABLE master.code_translations
                    ADD CONSTRAINT FK_code_translations_instance
                        FOREIGN KEY (instance_id) REFERENCES engineering.component_instances(id)
                        ON DELETE CASCADE
                        ON UPDATE CASCADE;

                    PRINT '[B1] FK_code_translations_instance ACTIVADA (ref → id)';
                    PRINT '     master.code_translations.instance_id → engineering.component_instances(id)';
                END
                ELSE IF @pk_col_name = 'instance_id'
                BEGIN
                    ALTER TABLE master.code_translations
                    ADD CONSTRAINT FK_code_translations_instance
                        FOREIGN KEY (instance_id) REFERENCES engineering.component_instances(instance_id)
                        ON DELETE CASCADE
                        ON UPDATE CASCADE;

                    PRINT '[B1] FK_code_translations_instance ACTIVADA (ref → instance_id)';
                    PRINT '     master.code_translations.instance_id → engineering.component_instances(instance_id)';
                END
            END
            ELSE
                PRINT '[B1] FK_code_translations_instance ya existe — omitida.';
        END
        ELSE
        BEGIN
            PRINT '[B1] ERROR: No se pudo detectar PK en component_instances.';
            PRINT '     Ejecutar PASO 1 y verificar manualmente.';
        END
    END
    ELSE
        PRINT '[B1] FK_code_translations_instance SKIPPED: engineering.component_instances no existe';

    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT '[B1] ERROR FK_code_translations_instance: ' + ERROR_MESSAGE();
    THROW;  -- Esta FK es critica — si falla, detener
END CATCH
GO

-- =============================================================================
-- PASO 4: VERIFICACIÓN FINAL (Triple verificación ADR D3)
-- =============================================================================

PRINT '';
PRINT '--- PASO 4: Verificación final ---';
PRINT '';

-- Verificación 1: FKs creadas
PRINT 'Verificacion 1 — FKs activas en tablas master:';
SELECT
    fk.name                                                    AS fk_nombre,
    SCHEMA_NAME(tp.schema_id) + '.' + tp.name                 AS tabla_padre,
    COL_NAME(fkc.parent_object_id, fkc.parent_column_id)      AS col_padre,
    SCHEMA_NAME(tr.schema_id) + '.' + tr.name                 AS tabla_ref,
    COL_NAME(fkc.referenced_object_id, fkc.referenced_column_id) AS col_ref,
    fk.delete_referential_action_desc                          AS on_delete,
    fk.update_referential_action_desc                          AS on_update,
    fk.is_disabled                                             AS deshabilitada,
    fk.is_not_trusted                                          AS no_confiable
FROM sys.foreign_keys fk
JOIN sys.foreign_key_columns fkc ON fk.object_id = fkc.constraint_object_id
JOIN sys.tables tp ON fk.parent_object_id = tp.object_id
JOIN sys.tables tr ON fk.referenced_object_id = tr.object_id
WHERE fk.name IN (
    'FK_manufacturers_company',
    'FK_manufacturers_supplier',
    'FK_code_translations_instance'
)
ORDER BY fk.name;

-- Verificación 2: Conteo de FKs activas (debe ser 2 o 3 según tablas existentes)
PRINT '';
PRINT 'Verificacion 2 — Conteo de FKs B1:';
SELECT
    COUNT(*) AS fks_activas,
    CASE COUNT(*)
        WHEN 3 THEN 'PERFECTO: 3/3 FKs activadas'
        WHEN 2 THEN 'PARCIAL: 2/3 FKs (verificar cuál tabla faltaba)'
        WHEN 1 THEN 'MINIMO: 1/3 FK (revisar errores)'
        WHEN 0 THEN 'ERROR: 0 FKs activadas — revisar PASO 3'
        ELSE    'INESPERADO'
    END AS estado
FROM sys.foreign_keys
WHERE name IN (
    'FK_manufacturers_company',
    'FK_manufacturers_supplier',
    'FK_code_translations_instance'
);

-- Verificacion 3: Integridad referencial (no debe haber violaciones)
PRINT '';
PRINT 'Verificacion 3 — Integridad referencial (0 violaciones = OK):';

DECLARE @violations INT = 0;

-- manufacturers → companies
IF EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_manufacturers_company')
BEGIN
    SET @violations = @violations + (
        SELECT COUNT(*) FROM master.manufacturers m
        WHERE m.company_id IS NOT NULL
          AND NOT EXISTS (SELECT 1 FROM nexus.companies c WHERE c.company_id = m.company_id)
    );
END

-- manufacturers → suppliers
IF EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_manufacturers_supplier')
BEGIN
    SET @violations = @violations + (
        SELECT COUNT(*) FROM master.manufacturers m
        WHERE m.supplier_id IS NOT NULL
          AND NOT EXISTS (SELECT 1 FROM master.suppliers s WHERE s.supplier_id = m.supplier_id)
    );
END

-- code_translations → component_instances
IF EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_code_translations_instance')
BEGIN
    -- Verificar contra columna 'id'
    IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id = t.object_id
               JOIN sys.schemas s ON t.schema_id = s.schema_id
               WHERE s.name = 'engineering' AND t.name = 'component_instances' AND c.name = 'id')
    BEGIN
        SET @violations = @violations + (
            SELECT COUNT(*) FROM master.code_translations ct
            WHERE ct.instance_id IS NOT NULL
              AND NOT EXISTS (SELECT 1 FROM engineering.component_instances ci WHERE ci.id = ct.instance_id)
        );
    END
END

SELECT
    @violations AS total_violaciones,
    CASE WHEN @violations = 0 THEN 'INTEGRIDAD OK — 0 violaciones' ELSE 'ERROR: hay violaciones de integridad' END AS estado;

PRINT '';
PRINT '================================================================================';
PRINT '  B1 COMPLETADO';
PRINT CONCAT('  Fin: ', CONVERT(NVARCHAR, SYSUTCDATETIME(), 126));
PRINT '================================================================================';
GO

-- =============================================================================
-- ROLLBACK SCRIPT
-- Ejecutar en caso de necesitar revertir B1
-- =============================================================================

/*
--- ROLLBACK B1: Eliminar FKs creadas ---
--- Ejecutar en SSMS si hay que revertir ---

USE PaverBD_STAGING;
GO

BEGIN TRY
    BEGIN TRANSACTION;

    IF EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_manufacturers_company')
    BEGIN
        ALTER TABLE master.manufacturers DROP CONSTRAINT FK_manufacturers_company;
        PRINT '[ROLLBACK B1] FK_manufacturers_company eliminada';
    END

    IF EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_manufacturers_supplier')
    BEGIN
        ALTER TABLE master.manufacturers DROP CONSTRAINT FK_manufacturers_supplier;
        PRINT '[ROLLBACK B1] FK_manufacturers_supplier eliminada';
    END

    IF EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_code_translations_instance')
    BEGIN
        ALTER TABLE master.code_translations DROP CONSTRAINT FK_code_translations_instance;
        PRINT '[ROLLBACK B1] FK_code_translations_instance eliminada';
    END

    COMMIT TRANSACTION;
    PRINT '[ROLLBACK B1] Completado — tablas en estado pre-B1';

END TRY
BEGIN CATCH
    ROLLBACK TRANSACTION;
    PRINT '[ROLLBACK B1] ERROR: ' + ERROR_MESSAGE();
    THROW;
END CATCH
GO
*/
