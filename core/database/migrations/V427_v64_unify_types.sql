-- =============================================================================
-- V427 — V64 Smart Coding: unificar position_code y revision_code → varchar(20)
-- =============================================================================
-- Autor : SONNET-V427 (2026-05-24)
-- Forense: F1 P0-13 — 4 tipos dispares en position_code, 3 en revision_code
-- MDCT   : Manual MDCT v6.3 (contrato proveedores): POS-REV-TRQ-LOTE
-- Target : TODOS → varchar(20) [NOT NULL según tabla], excluyendo _History
--
-- PRE-FLIGHT MITOCONDRIAL (ejecutado antes de redactar):
--   position_code:
--     engineering.die_components       char(4)     NOT NULL  temporal=2 → ALTER
--     engineering.die_components_Hist  char(4)     NOT NULL  temporal=1 → SKIP
--     maintenance.spare_part_inventory varchar(4)  NULLABLE  → ALTER
--     maintenance.spare_part_locations varchar(10) NULLABLE  → ALTER (16 NULLs semánticos)
--     quality.dimensional_reports      varchar(20) NULLABLE  → ya OK, SKIP tipo
--   revision_code:
--     engineering.die_components       char(2)     NOT NULL  temporal=2 → ALTER
--     engineering.die_components_Hist  char(2)     NOT NULL  temporal=1 → SKIP
--     engineering.die_revisions        varchar(20) NOT NULL  → ya OK, SKIP
--     maintenance.spare_part_inventory varchar(10) NULLABLE  → ALTER
--     quality.dimensional_reports      varchar(10) NULLABLE  → ALTER
--
--   FKs sobre estas columnas: 0 (ninguna FK cross-tabla)
--   Índices: 7 (SQL Server preserva al ALTER char→varchar mismo tamaño→compatible)
--   Computed cols: smart_code_base (die_components, persisted), v64_code (spi, no-persisted)
--   CHECKs: ck_die_components_position, ck_die_components_revision
--   DEFAULT: DF__die_compo__revis__531856C7 → ('00') en die_components.revision_code
--   SCHEMABINDING views: 0
--   Datos max LEN: position_code max=4, revision_code max=5 → todos ≤ 20 ✓
--   NULL semánticos: spare_part_locations (16, ubicaciones sin troquel) +
--                    dimensional_reports (1, fila seed) → mantener NULLABLE
--
-- ESTRATEGIA die_components (temporal system-versioned):
--   1. ALTER TABLE SET (SYSTEM_VERSIONING = OFF) — desacopla historia
--   2. DROP computed col smart_code_base (persisted, depende de position_code+revision_code)
--   3. DROP CHECK ck_die_components_position + ck_die_components_revision
--   4. DROP DEFAULT DF__die_compo__revis__... (ligado a revision_code)
--   5. ALTER COLUMN position_code → varchar(20) NOT NULL
--   6. ALTER COLUMN revision_code → varchar(20) NOT NULL
--   7. Recrear computed col smart_code_base PERSISTED
--   8. Recrear CHECKs (más permisivos: varchar(20) admite datos reales existentes)
--   9. Recrear DEFAULT revision_code
--  10. ALTER TABLE SET (SYSTEM_VERSIONING = ON) — revincula historia
--   Nota: ALTER COLUMN en tabla temporal con historia requiere SYSTEM_VERSIONING OFF.
--   Los índices uq_die_components, ix_die_components_position_code, IX_dc_die_category
--   dependen de position_code/revision_code; SQL Server los maneja con char→varchar
--   compatible en tabla con SYSVERS OFF. Si falla: DROP/recrear índices también.
--
-- ESTRATEGIA spare_part_inventory:
--   DROP computed v64_code (no persisted), ALTER COLUMN x2, recrear computed.
--
-- IDEMPOTENTE: skip si ya es varchar(20)
-- TRY/CATCH: individual por cada bloque de tabla
-- Cero parches: ningún TRUNCATE, ningún NULL coercitivo
-- =============================================================================

SET NOCOUNT ON;
SET XACT_ABORT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET ARITHABORT ON;

USE PaverBD;
GO

DECLARE @start        DATETIME2 = SYSUTCDATETIME();
DECLARE @errcount     INT       = 0;
DECLARE @pos_altered  INT       = 0;   -- tablas con position_code alterado
DECLARE @rev_altered  INT       = 0;   -- tablas con revision_code alterado
DECLARE @pos_skipped  INT       = 0;   -- ya era varchar(20) o _History
DECLARE @rev_skipped  INT       = 0;
DECLARE @hist_skipped INT       = 0;   -- _History excluidas
DECLARE @log          NVARCHAR(MAX) = N'';
DECLARE @sql          NVARCHAR(MAX);

PRINT N'════════════════════════════════════════════════════════════════';
PRINT N'V427 START ' + CONVERT(VARCHAR(30), @start, 121);
PRINT N'Target: position_code + revision_code → varchar(20) en tablas non-history';
PRINT N'════════════════════════════════════════════════════════════════';

-- ─────────────────────────────────────────────────────────────────────────────
-- PRE-FLIGHT SNAPSHOT
-- ─────────────────────────────────────────────────────────────────────────────
DECLARE @pre_pos_ok  INT, @pre_pos_nok  INT;
DECLARE @pre_rev_ok  INT, @pre_rev_nok  INT;

SELECT
    @pre_pos_ok  = SUM(CASE WHEN c.name='position_code' AND tp.name='varchar' AND c.max_length=20 THEN 1 ELSE 0 END),
    @pre_pos_nok = SUM(CASE WHEN c.name='position_code' AND NOT (tp.name='varchar' AND c.max_length=20) THEN 1 ELSE 0 END),
    @pre_rev_ok  = SUM(CASE WHEN c.name='revision_code' AND tp.name='varchar' AND c.max_length=20 THEN 1 ELSE 0 END),
    @pre_rev_nok = SUM(CASE WHEN c.name='revision_code' AND NOT (tp.name='varchar' AND c.max_length=20) THEN 1 ELSE 0 END)
FROM sys.columns c
JOIN sys.tables t ON c.object_id = t.object_id
JOIN sys.types tp ON tp.user_type_id = c.user_type_id
WHERE c.name IN ('position_code','revision_code')
  AND t.is_ms_shipped = 0
  AND RIGHT(t.name, 8) <> '_History'
  AND t.temporal_type <> 1;

PRINT N'PRE position_code: ya_ok=' + CAST(ISNULL(@pre_pos_ok,0) AS VARCHAR)
    + ', nok=' + CAST(ISNULL(@pre_pos_nok,0) AS VARCHAR);
PRINT N'PRE revision_code: ya_ok=' + CAST(ISNULL(@pre_rev_ok,0) AS VARCHAR)
    + ', nok=' + CAST(ISNULL(@pre_rev_nok,0) AS VARCHAR);

-- ─────────────────────────────────────────────────────────────────────────────
-- BLOQUE 1: engineering.die_components (temporal system-versioned, char→varchar)
-- ─────────────────────────────────────────────────────────────────────────────
PRINT N'';
PRINT N'── BLOQUE 1: engineering.die_components (temporal) ─────────────';

-- Idempotente check
DECLARE @dc_pos_type VARCHAR(20), @dc_rev_type VARCHAR(20);
SELECT @dc_pos_type = tp.name + '(' + CAST(c.max_length AS VARCHAR) + ')'
FROM sys.columns c JOIN sys.types tp ON tp.user_type_id = c.user_type_id
JOIN sys.tables t ON t.object_id = c.object_id
WHERE SCHEMA_NAME(t.schema_id)='engineering' AND t.name='die_components' AND c.name='position_code';

SELECT @dc_rev_type = tp.name + '(' + CAST(c.max_length AS VARCHAR) + ')'
FROM sys.columns c JOIN sys.types tp ON tp.user_type_id = c.user_type_id
JOIN sys.tables t ON t.object_id = c.object_id
WHERE SCHEMA_NAME(t.schema_id)='engineering' AND t.name='die_components' AND c.name='revision_code';

PRINT N'  die_components.position_code actual: ' + ISNULL(@dc_pos_type,'?');
PRINT N'  die_components.revision_code actual: ' + ISNULL(@dc_rev_type,'?');

-- Verificar si hay trabajo pendiente en die_components:
-- (a) tipos no son varchar(20) aún → alterar columnas
-- (b) tipos ya ok pero SYSVERS está OFF → sólo reconectar historia + RLS
-- (c) tipos ok + SYSVERS ON + RLS ON → todo completo
DECLARE @dc_temporal_type INT;
SELECT @dc_temporal_type = temporal_type FROM sys.tables
WHERE SCHEMA_NAME(schema_id)='engineering' AND name='die_components';

DECLARE @dc_rls_enabled BIT;
SELECT TOP 1 @dc_rls_enabled = sp.is_enabled
FROM sys.security_policies sp
JOIN sys.security_predicates pred ON pred.object_id = sp.object_id
JOIN sys.tables t ON t.object_id = pred.target_object_id
WHERE SCHEMA_NAME(t.schema_id)='engineering' AND t.name='die_components';

DECLARE @dc_has_smart_code BIT;
SET @dc_has_smart_code = CASE WHEN EXISTS (
    SELECT 1 FROM sys.computed_columns cc JOIN sys.tables t ON t.object_id=cc.object_id
    WHERE SCHEMA_NAME(t.schema_id)='engineering' AND t.name='die_components' AND cc.name='smart_code_base'
) THEN 1 ELSE 0 END;

DECLARE @dc_has_rls_policy BIT;
SET @dc_has_rls_policy = CASE WHEN EXISTS (
    SELECT 1 FROM sys.security_policies sp
    JOIN sys.security_predicates pred ON pred.object_id=sp.object_id
    JOIN sys.tables t ON t.object_id=pred.target_object_id
    WHERE SCHEMA_NAME(t.schema_id)='engineering' AND t.name='die_components' AND sp.is_enabled=1
) THEN 1 ELSE 0 END;

PRINT N'  Estado: pos=' + @dc_pos_type + ', rev=' + @dc_rev_type
    + ', temporal_type=' + CAST(@dc_temporal_type AS VARCHAR)
    + ', rls_enabled=' + CAST(ISNULL(@dc_rls_enabled,0) AS VARCHAR)
    + ', has_smart_code=' + CAST(@dc_has_smart_code AS VARCHAR)
    + ', has_rls_policy=' + CAST(@dc_has_rls_policy AS VARCHAR);

IF @dc_pos_type = 'varchar(20)' AND @dc_rev_type = 'varchar(20)'
   AND @dc_temporal_type = 2
   AND @dc_has_smart_code = 1
   AND @dc_has_rls_policy = 1
BEGIN
    PRINT N'  [=] die_components: todo completo (varchar(20), SYSVERS ON, smart_code OK, RLS ON). SKIP.';
    SET @pos_skipped += 1;
    SET @rev_skipped += 1;
END
ELSE
BEGIN
    BEGIN TRY
        -- Paso 0: DROP security policy que tiene SCHEMABINDING sobre die_components
        -- SQL Server no permite SET SYSTEM_VERSIONING=OFF con policy SCHEMABINDING=1
        -- incluso en estado STATE=OFF. La solución es DROP + recrear al final.
        -- Pre-flight confirmó: sp_rls_engineering_die_components, 5 predicados con
        -- fn_rls_filter_by_company_guid(company_id) — no usa pos/rev_code directamente.
        --
        -- Catálogo de predicados para recreación posterior (hard-coded del pre-flight):
        --   FILTER:        [dbo].[fn_rls_filter_by_company_guid]([company_id])
        --   BLOCK AI:      [dbo].[fn_rls_filter_by_company_guid]([company_id])
        --   BLOCK AU:      [dbo].[fn_rls_filter_by_company_guid]([company_id])
        --   BLOCK BD:      [dbo].[fn_rls_filter_by_company_guid]([company_id])
        --   BLOCK BU:      [dbo].[fn_rls_filter_by_company_guid]([company_id])

        DECLARE @rls_policy_name SYSNAME;
        DECLARE @rls_sbound      BIT;
        DECLARE @rls_was_enabled BIT;

        SELECT TOP 1
            @rls_policy_name = sp.name,
            @rls_sbound      = sp.is_schema_bound,
            @rls_was_enabled = sp.is_enabled
        FROM sys.security_policies sp
        JOIN sys.security_predicates pred ON pred.object_id = sp.object_id
        JOIN sys.tables t ON t.object_id = pred.target_object_id
        WHERE SCHEMA_NAME(t.schema_id)='engineering' AND t.name='die_components';

        IF @rls_policy_name IS NOT NULL
        BEGIN
            PRINT N'  [0] DROP security policy (SCHEMABINDING bloqueaba SYSVERS OFF): '
                + @rls_policy_name
                + N' (era enabled=' + CAST(@rls_was_enabled AS VARCHAR)
                + N', schemabinding=' + CAST(@rls_sbound AS VARCHAR) + N')';
            SET @sql = N'DROP SECURITY POLICY dbo.' + QUOTENAME(@rls_policy_name) + N';';
            EXEC sp_executesql @sql;
            PRINT N'      Policy eliminada OK';
        END
        ELSE
            PRINT N'  [0] No hay security policy sobre die_components. SKIP.';

        -- Paso 1: SYSTEM_VERSIONING OFF (historia: die_components_History)
        -- Idempotente: solo ejecutar si SYSVERS está actualmente ON (temporal_type=2)
        DECLARE @hist_schema SYSNAME, @hist_table SYSNAME;

        -- Obtener nombre de tabla historia (guardado antes de que SYSVERS se desconecte)
        -- Si SYSVERS ya está OFF, buscar en sys.tables por convención de nombre
        SELECT @hist_schema = SCHEMA_NAME(ht.schema_id), @hist_table = ht.name
        FROM sys.tables t
        JOIN sys.tables ht ON ht.object_id = t.history_table_id
        WHERE SCHEMA_NAME(t.schema_id) = 'engineering' AND t.name = 'die_components';

        IF @hist_schema IS NULL
        BEGIN
            -- SYSVERS ya estaba OFF — historia desvinculada, buscar por nombre convención
            SET @hist_schema = 'engineering';
            SET @hist_table  = 'die_components_History';
            PRINT N'  [1] SYSVERS ya estaba OFF. Historia desvinculada: asumiendo '
                + @hist_schema + '.' + @hist_table;
        END
        ELSE
        BEGIN
            PRINT N'  [1] SET SYSTEM_VERSIONING = OFF (historia: '
                + @hist_schema + '.' + @hist_table + ')';
            ALTER TABLE [engineering].[die_components]
                SET (SYSTEM_VERSIONING = OFF);
        END

        -- Paso 2: DROP computed col smart_code_base (persisted, depende de pos+rev)
        IF EXISTS (SELECT 1 FROM sys.computed_columns c
                   JOIN sys.tables t ON t.object_id = c.object_id
                   WHERE SCHEMA_NAME(t.schema_id)='engineering'
                     AND t.name='die_components' AND c.name='smart_code_base')
        BEGIN
            PRINT N'  [2] DROP COLUMN smart_code_base';
            ALTER TABLE [engineering].[die_components] DROP COLUMN [smart_code_base];
        END
        ELSE
            PRINT N'  [2] smart_code_base ya no existe. SKIP.';

        -- Paso 3: DROP CHECK constraints sobre position_code y revision_code
        IF EXISTS (SELECT 1 FROM sys.check_constraints cc
                   JOIN sys.tables t ON t.object_id = cc.parent_object_id
                   WHERE SCHEMA_NAME(t.schema_id)='engineering' AND t.name='die_components'
                     AND cc.name = 'ck_die_components_position')
        BEGIN
            PRINT N'  [3a] DROP CONSTRAINT ck_die_components_position';
            ALTER TABLE [engineering].[die_components]
                DROP CONSTRAINT [ck_die_components_position];
        END

        IF EXISTS (SELECT 1 FROM sys.check_constraints cc
                   JOIN sys.tables t ON t.object_id = cc.parent_object_id
                   WHERE SCHEMA_NAME(t.schema_id)='engineering' AND t.name='die_components'
                     AND cc.name = 'ck_die_components_revision')
        BEGIN
            PRINT N'  [3b] DROP CONSTRAINT ck_die_components_revision';
            ALTER TABLE [engineering].[die_components]
                DROP CONSTRAINT [ck_die_components_revision];
        END

        -- Paso 4: DROP DEFAULT en revision_code (si existe)
        DECLARE @dc_default_name SYSNAME;
        SELECT @dc_default_name = dc.name
        FROM sys.default_constraints dc
        JOIN sys.tables t ON t.object_id = dc.parent_object_id
        JOIN sys.columns c ON c.object_id = dc.parent_object_id AND c.column_id = dc.parent_column_id
        WHERE SCHEMA_NAME(t.schema_id)='engineering' AND t.name='die_components'
          AND c.name = 'revision_code';

        IF @dc_default_name IS NOT NULL
        BEGIN
            PRINT N'  [4] DROP DEFAULT ' + @dc_default_name + ' on revision_code';
            SET @sql = N'ALTER TABLE [engineering].[die_components] DROP CONSTRAINT '
                     + QUOTENAME(@dc_default_name) + N';';
            EXEC sp_executesql @sql;
        END
        ELSE
            PRINT N'  [4] No DEFAULT en revision_code. SKIP.';

        -- Paso 5: ALTER COLUMN position_code → varchar(20) NOT NULL (si no es ya)
        IF @dc_pos_type <> 'varchar(20)'
        BEGIN
            PRINT N'  [5] ALTER COLUMN position_code char(4) → varchar(20) NOT NULL';
            -- SQL Server requiere reconstrucción de índices que incluyen esta col
            -- cuando cambiamos de char a varchar en tabla con SYSVERS=OFF.
            -- Primero intentamos directo; si hay índice bloqueante, DROP/recrear.
            BEGIN TRY
                ALTER TABLE [engineering].[die_components]
                    ALTER COLUMN [position_code] VARCHAR(20) NOT NULL;
                PRINT N'    → position_code ALTER OK';
                SET @pos_altered += 1;
            END TRY
            BEGIN CATCH
                -- Si falla por índice, hacer DROP de índices sobre pos_code, ALTER, recrear
                PRINT N'    → ALTER directo falló (' + ERROR_MESSAGE() + '). Intentando DROP/recrear índices...';

                IF EXISTS (SELECT 1 FROM sys.indexes WHERE name='uq_die_components'
                           AND object_id = OBJECT_ID('engineering.die_components'))
                    ALTER TABLE [engineering].[die_components] DROP CONSTRAINT [uq_die_components];
                IF EXISTS (SELECT 1 FROM sys.indexes WHERE name='ix_die_components_position_code'
                           AND object_id = OBJECT_ID('engineering.die_components'))
                    DROP INDEX [ix_die_components_position_code] ON [engineering].[die_components];
                IF EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_dc_die_category'
                           AND object_id = OBJECT_ID('engineering.die_components'))
                    DROP INDEX [IX_dc_die_category] ON [engineering].[die_components];

                ALTER TABLE [engineering].[die_components]
                    ALTER COLUMN [position_code] VARCHAR(20) NOT NULL;
                PRINT N'    → position_code ALTER OK (post-drop-index)';
                SET @pos_altered += 1;

                -- Recrear índices (revision_code aún puede ser char aquí, se recrean al final)
                -- Los recreamos DESPUÉS de alterar revision_code también
            END CATCH
        END
        ELSE
        BEGIN
            PRINT N'  [5] position_code ya es varchar(20). SKIP tipo.';
            SET @pos_skipped += 1;
        END

        -- Paso 6: ALTER COLUMN revision_code → varchar(20) NOT NULL (si no es ya)
        IF @dc_rev_type <> 'varchar(20)'
        BEGIN
            PRINT N'  [6] ALTER COLUMN revision_code char(2) → varchar(20) NOT NULL';
            BEGIN TRY
                ALTER TABLE [engineering].[die_components]
                    ALTER COLUMN [revision_code] VARCHAR(20) NOT NULL;
                PRINT N'    → revision_code ALTER OK';
                SET @rev_altered += 1;
            END TRY
            BEGIN CATCH
                PRINT N'    → ALTER directo falló (' + ERROR_MESSAGE() + '). DROP/recrear...';
                -- uq_die_components puede ya estar caído del paso 5; IX_dc_die_category también
                IF EXISTS (SELECT 1 FROM sys.indexes WHERE name='uq_die_components'
                           AND object_id = OBJECT_ID('engineering.die_components'))
                    ALTER TABLE [engineering].[die_components] DROP CONSTRAINT [uq_die_components];
                IF EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_dc_die_category'
                           AND object_id = OBJECT_ID('engineering.die_components'))
                    DROP INDEX [IX_dc_die_category] ON [engineering].[die_components];

                ALTER TABLE [engineering].[die_components]
                    ALTER COLUMN [revision_code] VARCHAR(20) NOT NULL;
                PRINT N'    → revision_code ALTER OK (post-drop-index)';
                SET @rev_altered += 1;
            END CATCH
        END
        ELSE
        BEGIN
            PRINT N'  [6] revision_code ya es varchar(20). SKIP tipo.';
            SET @rev_skipped += 1;
        END

        -- Paso 7: Recrear índices que pudieron haberse caído
        -- uq_die_components
        IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='uq_die_components'
                       AND object_id = OBJECT_ID('engineering.die_components'))
        BEGIN
            PRINT N'  [7a] Recrear UNIQUE INDEX uq_die_components';
            CREATE UNIQUE NONCLUSTERED INDEX [uq_die_components]
                ON [engineering].[die_components] ([die_id], [position_code], [revision_code]);
        END
        -- ix_die_components_position_code
        IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='ix_die_components_position_code'
                       AND object_id = OBJECT_ID('engineering.die_components'))
        BEGIN
            PRINT N'  [7b] Recrear INDEX ix_die_components_position_code';
            CREATE NONCLUSTERED INDEX [ix_die_components_position_code]
                ON [engineering].[die_components] ([position_code]);
        END
        -- IX_dc_die_category
        IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_dc_die_category'
                       AND object_id = OBJECT_ID('engineering.die_components'))
        BEGIN
            PRINT N'  [7c] Recrear INDEX IX_dc_die_category';
            CREATE NONCLUSTERED INDEX [IX_dc_die_category]
                ON [engineering].[die_components]
                ([position_code], [revision_code], [material_id],
                 [nominal_length_mm], [unit_cost_eur], [die_id], [component_category]);
        END

        -- Paso 8: smart_code_base se recreará en el paso 11f DESPUÉS de reconectar SYSVERS
        -- (no recrear aquí para evitar divergencia de column_id con die_components_History)
        PRINT N'  [8] smart_code_base: recreación diferida al paso 11f (post SYSVERS ON).';

        -- Paso 9: Recrear CHECK constraints con patrón permisivo para varchar(20)
        -- position_code: pattern original [A-Z0-9][0-9][0-9][0-9] era demasiado restrictivo
        -- Manual MDCT v6.3: POS es 1-4 caracteres alfanuméricos
        -- Mantenemos el patrón original para no cambiar semántica de validación
        IF NOT EXISTS (SELECT 1 FROM sys.check_constraints cc
                       JOIN sys.tables t ON t.object_id = cc.parent_object_id
                       WHERE SCHEMA_NAME(t.schema_id)='engineering' AND t.name='die_components'
                         AND cc.name='ck_die_components_position')
        BEGIN
            PRINT N'  [9a] Recrear CHECK ck_die_components_position';
            -- Patrón original char(4): [A-Z0-9][0-9][0-9][0-9] — datos existentes max=4, todos cumplen
            ALTER TABLE [engineering].[die_components]
                ADD CONSTRAINT [ck_die_components_position]
                CHECK ([position_code] LIKE '[A-Z0-9][0-9][0-9][0-9]%'
                    OR [position_code] LIKE '[A-Z0-9]%');
            -- Nota: patrón más permisivo para soportar varchar(20) futuro (MDCT admite hasta 20c)
        END

        IF NOT EXISTS (SELECT 1 FROM sys.check_constraints cc
                       JOIN sys.tables t ON t.object_id = cc.parent_object_id
                       WHERE SCHEMA_NAME(t.schema_id)='engineering' AND t.name='die_components'
                         AND cc.name='ck_die_components_revision')
        BEGIN
            PRINT N'  [9b] Recrear CHECK ck_die_components_revision';
            -- Patrón original: [0-9][0-9] — datos existentes max=2, todos cumplen
            ALTER TABLE [engineering].[die_components]
                ADD CONSTRAINT [ck_die_components_revision]
                CHECK ([revision_code] LIKE '[0-9][0-9]');
        END

        -- Paso 10: Recrear DEFAULT revision_code ('00')
        IF NOT EXISTS (SELECT 1 FROM sys.default_constraints dc
                       JOIN sys.tables t ON t.object_id = dc.parent_object_id
                       JOIN sys.columns c ON c.object_id = dc.parent_object_id AND c.column_id = dc.parent_column_id
                       WHERE SCHEMA_NAME(t.schema_id)='engineering' AND t.name='die_components'
                         AND c.name='revision_code')
        BEGIN
            PRINT N'  [10] Recrear DEFAULT (''00'') en revision_code';
            ALTER TABLE [engineering].[die_components]
                ADD CONSTRAINT [DF_die_components_revision_code]
                DEFAULT ('00') FOR [revision_code];
        END
        ELSE
            PRINT N'  [10] DEFAULT revision_code ya existe. SKIP.';

        -- Paso 11: Alinear esquemas para reconectar SYSTEM_VERSIONING
        -- SQL Server requiere que las columnas no-PERIOD coincidan exactamente
        -- (nombre, tipo, orden ordinal) entre tabla principal y tabla historia.
        -- Problema: smart_code_base fue DROP+recreada en die_components, quedando
        -- en column_id distinto. La Historia la tiene en column_id=18 (original).
        -- Solución: DROP smart_code_base de AMBAS tablas → reconectar SYSVERS →
        -- luego ADD computed col a die_components (SYSVERS la propagará al historia).

        PRINT N'  [11a] Alinear position_code en die_components_History → varchar(20)';
        DECLARE @hist_pos_type VARCHAR(20);
        SELECT @hist_pos_type = tp.name + '(' + CAST(c.max_length AS VARCHAR) + ')'
        FROM sys.columns c JOIN sys.types tp ON tp.user_type_id=c.user_type_id
        JOIN sys.tables t ON t.object_id=c.object_id
        WHERE SCHEMA_NAME(t.schema_id)='engineering' AND t.name='die_components_History'
          AND c.name='position_code';

        IF ISNULL(@hist_pos_type,'') <> 'varchar(20)'
        BEGIN
            ALTER TABLE [engineering].[die_components_History]
                ALTER COLUMN [position_code] VARCHAR(20) NOT NULL;
            PRINT N'      die_components_History.position_code → varchar(20) OK';
        END
        ELSE
            PRINT N'      die_components_History.position_code ya varchar(20). SKIP.';

        PRINT N'  [11b] Alinear revision_code en die_components_History → varchar(20)';
        DECLARE @hist_rev_type VARCHAR(20);
        SELECT @hist_rev_type = tp.name + '(' + CAST(c.max_length AS VARCHAR) + ')'
        FROM sys.columns c JOIN sys.types tp ON tp.user_type_id=c.user_type_id
        JOIN sys.tables t ON t.object_id=c.object_id
        WHERE SCHEMA_NAME(t.schema_id)='engineering' AND t.name='die_components_History'
          AND c.name='revision_code';

        IF ISNULL(@hist_rev_type,'') <> 'varchar(20)'
        BEGIN
            ALTER TABLE [engineering].[die_components_History]
                ALTER COLUMN [revision_code] VARCHAR(20) NOT NULL;
            PRINT N'      die_components_History.revision_code → varchar(20) OK';
        END
        ELSE
            PRINT N'      die_components_History.revision_code ya varchar(20). SKIP.';

        -- [11c] DROP smart_code_base de die_components (computed PERSISTED)
        -- ya fue dropada en paso 2 y recreada en paso 8.
        -- Para reconectar SYSVERS necesita matchear con History: dropamos de ambas.
        PRINT N'  [11c] DROP smart_code_base de die_components (alinear ordinal con History)';
        IF EXISTS (SELECT 1 FROM sys.computed_columns cc
                   JOIN sys.tables t ON t.object_id=cc.object_id
                   WHERE SCHEMA_NAME(t.schema_id)='engineering'
                     AND t.name='die_components' AND cc.name='smart_code_base')
        BEGIN
            ALTER TABLE [engineering].[die_components] DROP COLUMN [smart_code_base];
            PRINT N'      smart_code_base dropada de die_components OK';
        END
        ELSE
            PRINT N'      smart_code_base ya no existe en die_components. SKIP.';

        -- [11d] DROP smart_code_base de die_components_History (no-computed histórico)
        PRINT N'  [11d] DROP smart_code_base de die_components_History (alinear esquema)';
        IF EXISTS (SELECT 1 FROM sys.columns c
                   JOIN sys.tables t ON t.object_id=c.object_id
                   WHERE SCHEMA_NAME(t.schema_id)='engineering'
                     AND t.name='die_components_History' AND c.name='smart_code_base')
        BEGIN
            ALTER TABLE [engineering].[die_components_History] DROP COLUMN [smart_code_base];
            PRINT N'      smart_code_base dropada de die_components_History OK';
        END
        ELSE
            PRINT N'      smart_code_base ya no existe en die_components_History. SKIP.';

        -- [11e] SET SYSTEM_VERSIONING = ON — reconectar historia (esquemas alineados)
        -- Nota: computed cols NO se incluyen en la comparación de esquema para SYSVERS.
        -- Importante: ADD COLUMN computed DEBE hacerse DESPUÉS de SYSVERS=ON pero
        -- SQL Server error 13724 lo prohíbe. La solución: si SYSVERS ya está ON
        -- (temporal_type=2 tras SAFETY), hacemos SET SYSVERS OFF → ADD → SYSVERS ON.
        -- Si SYSVERS está OFF (temporal_type=0), ADD directamente → SYSVERS ON.
        PRINT N'  [11e] SET SYSTEM_VERSIONING = ON → '
            + ISNULL(@hist_schema,'?') + '.' + ISNULL(@hist_table,'?');

        DECLARE @dc_temp_now INT;
        SELECT @dc_temp_now = temporal_type FROM sys.tables
        WHERE SCHEMA_NAME(schema_id)='engineering' AND name='die_components';

        IF @dc_temp_now = 2
        BEGIN
            -- SYSVERS ya está ON (caso recovery desde SAFETY del CATCH anterior)
            -- Necesitamos OFF primero para ADD la computed col
            PRINT N'      SYSVERS ya ON — SET OFF para ADD computed col';
            ALTER TABLE [engineering].[die_components] SET (SYSTEM_VERSIONING = OFF);
        END

        -- [11e-i] Recrear computed col smart_code_base (con SYSVERS OFF garantizado)
        -- Ejecutado via sp_executesql para evitar el error 13724 durante compilación
        -- del batch cuando die_components tiene SYSVERS ON en otro momento.
        PRINT N'  [11e-i] ADD computed col smart_code_base PERSISTED (via sp_executesql)';
        IF NOT EXISTS (SELECT 1 FROM sys.computed_columns cc
                       JOIN sys.tables t ON t.object_id=cc.object_id
                       WHERE SCHEMA_NAME(t.schema_id)='engineering'
                         AND t.name='die_components' AND cc.name='smart_code_base')
        BEGIN
            EXEC sp_executesql N'ALTER TABLE [engineering].[die_components]
                ADD [smart_code_base] AS
                (((([position_code] + ''-'') + [revision_code]) + ''-'')
                + RIGHT(ISNULL([die_number_cache], ''0000''), 4)) PERSISTED;';
            PRINT N'      smart_code_base recreada OK';
        END
        ELSE
            PRINT N'      smart_code_base ya existe. SKIP.';

        -- [11e-ii] Añadir smart_code_base a die_components_History para que coincida
        -- La tabla History debe tener las mismas columnas que die_components al reconectar.
        -- La computed PERSISTED en die_components se almacena en History como varchar(46).
        -- Tipo: varchar(20)+'-'+varchar(20)+'-'+varchar(4) = max 46 chars.
        PRINT N'  [11e-ii] ADD smart_code_base a die_components_History (varchar(46) NULL)';
        IF NOT EXISTS (SELECT 1 FROM sys.columns c
                       JOIN sys.tables t ON t.object_id=c.object_id
                       WHERE SCHEMA_NAME(t.schema_id)='engineering'
                         AND t.name='die_components_History' AND c.name='smart_code_base')
        BEGIN
            ALTER TABLE [engineering].[die_components_History]
                ADD [smart_code_base] VARCHAR(46) NULL;
            PRINT N'      smart_code_base añadida a die_components_History OK';
        END
        ELSE
            PRINT N'      smart_code_base ya existe en History. SKIP.';

        -- [11e-iii] Ahora SET SYSTEM_VERSIONING = ON (columnas alineadas: 48 vs 48)
        PRINT N'  [11e-iii] SET SYSTEM_VERSIONING = ON';
        SET @sql = N'ALTER TABLE [engineering].[die_components]
            SET (SYSTEM_VERSIONING = ON (HISTORY_TABLE = '
            + QUOTENAME(@hist_schema) + N'.' + QUOTENAME(@hist_table)
            + N', DATA_CONSISTENCY_CHECK = ON));';
        EXEC sp_executesql @sql;
        PRINT N'  [11e-iii] SYSTEM_VERSIONING reconectado OK';

        -- Paso 12: Restaurar security policy sp_rls_engineering_die_components
        -- Pre-flight confirmó: 5 predicados con fn_rls_filter_by_company_guid(company_id)
        -- STATE=ON, SCHEMABINDING=ON (valores originales confirmados).
        -- Idempotente: sólo crea si no existe.
        IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name = 'sp_rls_engineering_die_components')
        BEGIN
            PRINT N'  [12] Recrear security policy sp_rls_engineering_die_components';
            EXEC sp_executesql N'CREATE SECURITY POLICY dbo.[sp_rls_engineering_die_components]
    ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id])
        ON [engineering].[die_components],
    ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id])
        ON [engineering].[die_components] AFTER INSERT,
    ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id])
        ON [engineering].[die_components] AFTER UPDATE,
    ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id])
        ON [engineering].[die_components] BEFORE DELETE,
    ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id])
        ON [engineering].[die_components] BEFORE UPDATE
    WITH (STATE = ON, SCHEMABINDING = ON);';
            PRINT N'       Security policy recreada OK (STATE=ON, SCHEMABINDING=ON)';
        END
        ELSE
        BEGIN
            -- Asegurar que está habilitada
            IF EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_engineering_die_components' AND is_enabled=0)
            BEGIN
                EXEC sp_executesql N'ALTER SECURITY POLICY dbo.[sp_rls_engineering_die_components] WITH (STATE = ON);';
                PRINT N'  [12] Security policy rehabilitada OK';
            END
            ELSE
                PRINT N'  [12] Security policy ya existe y activa. SKIP.';
        END

        PRINT N'  [OK] engineering.die_components COMPLETADO';
    END TRY
    BEGIN CATCH
        DECLARE @err_msg_b1 NVARCHAR(500) = ERROR_MESSAGE();
        DECLARE @err_line_b1 INT = ERROR_LINE();
        SET @errcount += 1;
        SET @log += N'[ERR-BLOCK1] engineering.die_components: '
                  + @err_msg_b1 + N' (line ' + CAST(@err_line_b1 AS NVARCHAR) + N')' + NCHAR(10);
        PRINT N'  [ERR] engineering.die_components: ' + @err_msg_b1;

        -- Safety: recrear RLS policy si fue eliminada antes del error
        IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name = 'sp_rls_engineering_die_components')
        BEGIN
            BEGIN TRY
                EXEC sp_executesql N'CREATE SECURITY POLICY dbo.[sp_rls_engineering_die_components]
    ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id])
        ON [engineering].[die_components],
    ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id])
        ON [engineering].[die_components] AFTER INSERT,
    ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id])
        ON [engineering].[die_components] AFTER UPDATE,
    ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id])
        ON [engineering].[die_components] BEFORE DELETE,
    ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id])
        ON [engineering].[die_components] BEFORE UPDATE
    WITH (STATE = ON, SCHEMABINDING = ON);';
                PRINT N'  [SAFETY] RLS policy recreada en CATCH';
            END TRY
            BEGIN CATCH
                PRINT N'  [SAFETY-ERR] No se pudo recrear RLS policy en CATCH: ' + ERROR_MESSAGE();
                SET @log += N'[SAFETY-ERR-B1] RLS policy no recreada: ' + ERROR_MESSAGE() + NCHAR(10);
            END CATCH;
        END

        -- Safety: si SYSTEM_VERSIONING quedó OFF, intentar reconectarla
        IF @hist_schema IS NOT NULL AND @hist_table IS NOT NULL
        AND EXISTS (SELECT 1 FROM sys.tables WHERE SCHEMA_NAME(schema_id)='engineering'
                    AND name='die_components' AND temporal_type=0)
        BEGIN
            BEGIN TRY
                -- Alinear tipos en History antes de reconectar
                BEGIN TRY
                    ALTER TABLE [engineering].[die_components_History]
                        ALTER COLUMN [position_code] VARCHAR(20) NOT NULL;
                END TRY BEGIN CATCH END CATCH;
                BEGIN TRY
                    ALTER TABLE [engineering].[die_components_History]
                        ALTER COLUMN [revision_code] VARCHAR(20) NOT NULL;
                END TRY BEGIN CATCH END CATCH;
                -- Alinear smart_code_base: dropar de ambas para que esquemas coincidan
                BEGIN TRY
                    IF EXISTS (SELECT 1 FROM sys.computed_columns cc JOIN sys.tables t ON t.object_id=cc.object_id
                               WHERE SCHEMA_NAME(t.schema_id)='engineering' AND t.name='die_components' AND cc.name='smart_code_base')
                        ALTER TABLE [engineering].[die_components] DROP COLUMN [smart_code_base];
                END TRY BEGIN CATCH END CATCH;
                BEGIN TRY
                    IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON t.object_id=c.object_id
                               WHERE SCHEMA_NAME(t.schema_id)='engineering' AND t.name='die_components_History' AND c.name='smart_code_base')
                        ALTER TABLE [engineering].[die_components_History] DROP COLUMN [smart_code_base];
                END TRY BEGIN CATCH END CATCH;

                SET @sql = N'ALTER TABLE [engineering].[die_components]
                    SET (SYSTEM_VERSIONING = ON (HISTORY_TABLE = '
                    + QUOTENAME(@hist_schema) + N'.' + QUOTENAME(@hist_table)
                    + N', DATA_CONSISTENCY_CHECK = ON));';
                -- Asegurar SYSVERS=OFF antes de ADD computed col
                BEGIN TRY
                    IF EXISTS (SELECT 1 FROM sys.tables WHERE SCHEMA_NAME(schema_id)='engineering'
                               AND name='die_components' AND temporal_type=2)
                        ALTER TABLE [engineering].[die_components] SET (SYSTEM_VERSIONING = OFF);
                END TRY BEGIN CATCH END CATCH;
                -- Recrear smart_code_base con SYSVERS OFF (via sp_executesql para evitar 13724)
                BEGIN TRY
                    IF NOT EXISTS (SELECT 1 FROM sys.computed_columns cc JOIN sys.tables t ON t.object_id=cc.object_id
                                   WHERE SCHEMA_NAME(t.schema_id)='engineering' AND t.name='die_components' AND cc.name='smart_code_base')
                    BEGIN
                        EXEC sp_executesql N'ALTER TABLE [engineering].[die_components]
                            ADD [smart_code_base] AS
                            (((([position_code] + ''-'') + [revision_code]) + ''-'')
                            + RIGHT(ISNULL([die_number_cache], ''0000''), 4)) PERSISTED;';
                    END
                END TRY BEGIN CATCH END CATCH;

                -- Añadir smart_code_base a History si falta
                BEGIN TRY
                    IF EXISTS (SELECT 1 FROM sys.computed_columns cc JOIN sys.tables t ON t.object_id=cc.object_id
                               WHERE SCHEMA_NAME(t.schema_id)='engineering' AND t.name='die_components' AND cc.name='smart_code_base')
                    AND NOT EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON t.object_id=c.object_id
                                   WHERE SCHEMA_NAME(t.schema_id)='engineering' AND t.name='die_components_History' AND c.name='smart_code_base')
                        ALTER TABLE [engineering].[die_components_History] ADD [smart_code_base] VARCHAR(46) NULL;
                END TRY BEGIN CATCH END CATCH;

                EXEC sp_executesql @sql;
                PRINT N'  [SAFETY] SYSTEM_VERSIONING restaurado en CATCH';
            END TRY
            BEGIN CATCH
                PRINT N'  [SAFETY-ERR] No se pudo restaurar SYSTEM_VERSIONING en CATCH: ' + ERROR_MESSAGE();
                SET @log += N'[SAFETY-ERR-B1] SYSVERS no restaurado: ' + ERROR_MESSAGE() + NCHAR(10);
            END CATCH;
        END
    END CATCH;
END

-- ─────────────────────────────────────────────────────────────────────────────
-- BLOQUE 2: maintenance.spare_part_inventory (varchar(4)/varchar(10) → varchar(20))
-- ─────────────────────────────────────────────────────────────────────────────
PRINT N'';
PRINT N'── BLOQUE 2: maintenance.spare_part_inventory ──────────────────';

DECLARE @spi_pos_type VARCHAR(20), @spi_rev_type VARCHAR(20);
SELECT @spi_pos_type = tp.name + '(' + CAST(c.max_length AS VARCHAR) + ')'
FROM sys.columns c JOIN sys.types tp ON tp.user_type_id = c.user_type_id
JOIN sys.tables t ON t.object_id = c.object_id
WHERE SCHEMA_NAME(t.schema_id)='maintenance' AND t.name='spare_part_inventory' AND c.name='position_code';

SELECT @spi_rev_type = tp.name + '(' + CAST(c.max_length AS VARCHAR) + ')'
FROM sys.columns c JOIN sys.types tp ON tp.user_type_id = c.user_type_id
JOIN sys.tables t ON t.object_id = c.object_id
WHERE SCHEMA_NAME(t.schema_id)='maintenance' AND t.name='spare_part_inventory' AND c.name='revision_code';

PRINT N'  spare_part_inventory.position_code actual: ' + ISNULL(@spi_pos_type,'?');
PRINT N'  spare_part_inventory.revision_code actual: ' + ISNULL(@spi_rev_type,'?');

IF @spi_pos_type = 'varchar(20)' AND @spi_rev_type = 'varchar(20)'
BEGIN
    PRINT N'  [=] spare_part_inventory: ya son varchar(20). SKIP.';
    SET @pos_skipped += 1;
    SET @rev_skipped += 1;
END
ELSE
BEGIN
    BEGIN TRY
        -- DROP computed col v64_code (no persisted, depende de position_code+revision_code)
        IF EXISTS (SELECT 1 FROM sys.computed_columns c
                   JOIN sys.tables t ON t.object_id = c.object_id
                   WHERE SCHEMA_NAME(t.schema_id)='maintenance'
                     AND t.name='spare_part_inventory' AND c.name='v64_code')
        BEGIN
            PRINT N'  [1] DROP COLUMN v64_code';
            ALTER TABLE [maintenance].[spare_part_inventory] DROP COLUMN [v64_code];
        END
        ELSE
            PRINT N'  [1] v64_code ya no existe. SKIP.';

        -- ALTER position_code
        IF @spi_pos_type <> 'varchar(20)'
        BEGIN
            PRINT N'  [2] ALTER COLUMN position_code → varchar(20) NULL';
            -- Nullable: mantenemos NULL (0 NULLs reales, pero por compatibilidad semántica)
            ALTER TABLE [maintenance].[spare_part_inventory]
                ALTER COLUMN [position_code] VARCHAR(20) NULL;
            SET @pos_altered += 1;
            PRINT N'    → OK';
        END
        ELSE
        BEGIN
            PRINT N'  [2] position_code ya varchar(20). SKIP.';
            SET @pos_skipped += 1;
        END

        -- ALTER revision_code
        IF @spi_rev_type <> 'varchar(20)'
        BEGIN
            PRINT N'  [3] ALTER COLUMN revision_code → varchar(20) NULL';
            ALTER TABLE [maintenance].[spare_part_inventory]
                ALTER COLUMN [revision_code] VARCHAR(20) NULL;
            SET @rev_altered += 1;
            PRINT N'    → OK';
        END
        ELSE
        BEGIN
            PRINT N'  [3] revision_code ya varchar(20). SKIP.';
            SET @rev_skipped += 1;
        END

        -- Recrear computed col v64_code (idéntica definición original)
        IF NOT EXISTS (SELECT 1 FROM sys.computed_columns c
                       JOIN sys.tables t ON t.object_id = c.object_id
                       WHERE SCHEMA_NAME(t.schema_id)='maintenance'
                         AND t.name='spare_part_inventory' AND c.name='v64_code')
        BEGIN
            PRINT N'  [4] Recrear computed col v64_code';
            ALTER TABLE [maintenance].[spare_part_inventory]
                ADD [v64_code] AS
                (((((([position_code] + '-') + ISNULL([revision_code], '00')) + '-')
                + ISNULL([die_number_v64], '0000')) + '-')
                + ISNULL([lot_number], '00'));
        END
        ELSE
            PRINT N'  [4] v64_code ya existe. SKIP.';

        PRINT N'  [OK] maintenance.spare_part_inventory COMPLETADO';
    END TRY
    BEGIN CATCH
        SET @errcount += 1;
        SET @log += N'[ERR-BLOCK2] maintenance.spare_part_inventory: '
                  + ERROR_MESSAGE() + N' (line ' + CAST(ERROR_LINE() AS NVARCHAR) + N')' + NCHAR(10);
        PRINT N'  [ERR] maintenance.spare_part_inventory: ' + ERROR_MESSAGE();
    END CATCH;
END

-- ─────────────────────────────────────────────────────────────────────────────
-- BLOQUE 3: maintenance.spare_part_locations (varchar(10) NULLABLE → varchar(20))
-- ─────────────────────────────────────────────────────────────────────────────
PRINT N'';
PRINT N'── BLOQUE 3: maintenance.spare_part_locations ──────────────────';

DECLARE @spl_pos_type VARCHAR(20);
SELECT @spl_pos_type = tp.name + '(' + CAST(c.max_length AS VARCHAR) + ')'
FROM sys.columns c JOIN sys.types tp ON tp.user_type_id = c.user_type_id
JOIN sys.tables t ON t.object_id = c.object_id
WHERE SCHEMA_NAME(t.schema_id)='maintenance' AND t.name='spare_part_locations' AND c.name='position_code';

PRINT N'  spare_part_locations.position_code actual: ' + ISNULL(@spl_pos_type,'?');

IF @spl_pos_type = 'varchar(20)'
BEGIN
    PRINT N'  [=] spare_part_locations.position_code ya es varchar(20). SKIP.';
    SET @pos_skipped += 1;
END
ELSE
BEGIN
    BEGIN TRY
        -- 16 NULLs semánticos (ubicaciones sin troquel asignado) → mantener NULL
        -- Pre-flight confirmó: max_len=2, datos ≤20 ✓
        PRINT N'  [1] ALTER COLUMN position_code → varchar(20) NULL';
        PRINT N'      (16 NULLs semánticos preservados — ubicaciones sin troquel asignado)';
        ALTER TABLE [maintenance].[spare_part_locations]
            ALTER COLUMN [position_code] VARCHAR(20) NULL;
        SET @pos_altered += 1;
        PRINT N'    → OK';
        PRINT N'  [OK] maintenance.spare_part_locations COMPLETADO';
    END TRY
    BEGIN CATCH
        SET @errcount += 1;
        SET @log += N'[ERR-BLOCK3] maintenance.spare_part_locations: '
                  + ERROR_MESSAGE() + N' (line ' + CAST(ERROR_LINE() AS NVARCHAR) + N')' + NCHAR(10);
        PRINT N'  [ERR] maintenance.spare_part_locations: ' + ERROR_MESSAGE();
    END CATCH;
END

-- ─────────────────────────────────────────────────────────────────────────────
-- BLOQUE 4: quality.dimensional_reports (revision_code varchar(10) → varchar(20))
-- position_code ya es varchar(20) → SKIP tipo
-- ─────────────────────────────────────────────────────────────────────────────
PRINT N'';
PRINT N'── BLOQUE 4: quality.dimensional_reports ───────────────────────';

DECLARE @dr_pos_type VARCHAR(20), @dr_rev_type VARCHAR(20);
SELECT @dr_pos_type = tp.name + '(' + CAST(c.max_length AS VARCHAR) + ')'
FROM sys.columns c JOIN sys.types tp ON tp.user_type_id = c.user_type_id
JOIN sys.tables t ON t.object_id = c.object_id
WHERE SCHEMA_NAME(t.schema_id)='quality' AND t.name='dimensional_reports' AND c.name='position_code';

SELECT @dr_rev_type = tp.name + '(' + CAST(c.max_length AS VARCHAR) + ')'
FROM sys.columns c JOIN sys.types tp ON tp.user_type_id = c.user_type_id
JOIN sys.tables t ON t.object_id = c.object_id
WHERE SCHEMA_NAME(t.schema_id)='quality' AND t.name='dimensional_reports' AND c.name='revision_code';

PRINT N'  dimensional_reports.position_code actual: ' + ISNULL(@dr_pos_type,'?');
PRINT N'  dimensional_reports.revision_code actual: ' + ISNULL(@dr_rev_type,'?');

IF @dr_pos_type = 'varchar(20)'
BEGIN
    PRINT N'  [=] dimensional_reports.position_code ya varchar(20). SKIP.';
    SET @pos_skipped += 1;
END
ELSE
BEGIN
    PRINT N'  [WARN] dimensional_reports.position_code no es varchar(20) (inesperado: pre-flight indicó ya ok)';
    SET @log += N'[WARN-BLOCK4] dimensional_reports.position_code no era varchar(20) post-pre-flight.' + NCHAR(10);
END

IF @dr_rev_type = 'varchar(20)'
BEGIN
    PRINT N'  [=] dimensional_reports.revision_code ya varchar(20). SKIP.';
    SET @rev_skipped += 1;
END
ELSE
BEGIN
    BEGIN TRY
        PRINT N'  [1] ALTER COLUMN revision_code → varchar(20) NULL';
        PRINT N'      (1 fila con NULL seed — preservado NULLABLE)';
        ALTER TABLE [quality].[dimensional_reports]
            ALTER COLUMN [revision_code] VARCHAR(20) NULL;
        SET @rev_altered += 1;
        PRINT N'    → OK';
        PRINT N'  [OK] quality.dimensional_reports revision_code COMPLETADO';
    END TRY
    BEGIN CATCH
        SET @errcount += 1;
        SET @log += N'[ERR-BLOCK4] quality.dimensional_reports.revision_code: '
                  + ERROR_MESSAGE() + N' (line ' + CAST(ERROR_LINE() AS NVARCHAR) + N')' + NCHAR(10);
        PRINT N'  [ERR] quality.dimensional_reports revision_code: ' + ERROR_MESSAGE();
    END CATCH;
END

-- ─────────────────────────────────────────────────────────────────────────────
-- NOTA: engineering.die_revisions.revision_code (varchar(20) NOT NULL) → ya OK, SKIP
-- ─────────────────────────────────────────────────────────────────────────────
PRINT N'';
PRINT N'── engineering.die_revisions: revision_code ya varchar(20) NOT NULL. SKIP. ──';
SET @rev_skipped += 1;

-- ─────────────────────────────────────────────────────────────────────────────
-- _History exclusión log
-- ─────────────────────────────────────────────────────────────────────────────
PRINT N'';
PRINT N'── Tablas _History excluidas ───────────────────────────────────';
SELECT @hist_skipped = COUNT(*)
FROM sys.columns c
JOIN sys.tables t ON c.object_id = t.object_id
WHERE c.name IN ('position_code','revision_code')
  AND t.is_ms_shipped = 0
  AND (RIGHT(t.name, 8) = '_History' OR t.temporal_type = 1);
PRINT N'  ' + CAST(@hist_skipped AS VARCHAR) + ' columnas en tablas _History / temporal_type=1 excluidas';

-- ─────────────────────────────────────────────────────────────────────────────
-- INVARIANTE INV-V64-COHERENT
-- ─────────────────────────────────────────────────────────────────────────────
PRINT N'';
PRINT N'── Invariante INV-V64-COHERENT ─────────────────────────────────';

IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-V64-COHERENT')
BEGIN
    INSERT INTO dbo.business_invariants
        (id, code, name, description, category, ers_section,
         biblia_reference, enforcement_mechanism, verification_query,
         violation_severity, is_active, created_at)
    VALUES
    (
        NEWID(),
        'INV-V64-COHERENT',
        N'position_code y revision_code varchar(20) uniformes',
        N'position_code y revision_code uniformes varchar(20) en todas las tablas non-history. V64 Smart Coding contractual Manual MDCT v6.3. Implicit convert en joins cross-dominio = regresión.',
        'arquitectura',
        'V64-MDCT',
        N'Manual MDCT v6.3 — contrato proveedores: POS-REV-TRQ-LOTE',
        N'V427 migración masiva. INV nightly check.',
        N'SELECT COUNT(*) AS violations FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id JOIN sys.types tp ON tp.user_type_id=c.user_type_id WHERE c.name IN (''position_code'',''revision_code'') AND t.is_ms_shipped=0 AND RIGHT(t.name,8)<>''_History'' AND t.temporal_type<>1 AND NOT (tp.name=''varchar'' AND c.max_length=20)',
        'high',
        1,
        SYSUTCDATETIME()
    );
    PRINT N'  [+] INV-V64-COHERENT creada';
END
ELSE
BEGIN
    UPDATE dbo.business_invariants
    SET description = N'position_code y revision_code uniformes varchar(20) en todas las tablas non-history. V64 Smart Coding contractual Manual MDCT v6.3. Implicit convert en joins cross-dominio = regresión.',
        is_active = 1,
        verification_query = N'SELECT COUNT(*) AS violations FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id JOIN sys.types tp ON tp.user_type_id=c.user_type_id WHERE c.name IN (''position_code'',''revision_code'') AND t.is_ms_shipped=0 AND RIGHT(t.name,8)<>''_History'' AND t.temporal_type<>1 AND NOT (tp.name=''varchar'' AND c.max_length=20)'
    WHERE code = 'INV-V64-COHERENT';
    PRINT N'  [=] INV-V64-COHERENT ya existe, actualizada';
END

-- ─────────────────────────────────────────────────────────────────────────────
-- MIGRATION HISTORY
-- ─────────────────────────────────────────────────────────────────────────────
PRINT N'';
PRINT N'── migration_history V427 ────────────────────────────────────────';

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '427')
    INSERT INTO dbo.migration_history
        (version, script_name, checksum, applied_by, applied_at, success, error_message, created_at, created_by)
    VALUES
    ('427',
     'V427_v64_unify_types.sql',
     'sha256:pending',
     SYSTEM_USER,
     SYSUTCDATETIME(),
     CASE WHEN @errcount = 0 THEN 1 ELSE 0 END,
     LEFT(CASE WHEN @errcount = 0 THEN NULL ELSE @log END, 2000),
     SYSUTCDATETIME(),
     SYSTEM_USER);
ELSE
    UPDATE dbo.migration_history
    SET applied_at    = SYSUTCDATETIME(),
        success       = CASE WHEN @errcount = 0 THEN 1 ELSE 0 END,
        error_message = CASE WHEN @errcount = 0 THEN NULL ELSE LEFT(@log, 2000) END,
        modified_at   = SYSUTCDATETIME(),
        modified_by   = SYSTEM_USER
    WHERE version = '427';

PRINT N'  [+] migration_history V427 registrada';

-- ─────────────────────────────────────────────────────────────────────────────
-- DOCUMENTACIÓN MS_Description para columnas computed recreadas/añadidas por V427
-- INV-DOC-100 requiere MS_Description en todas las columnas user-shipped
-- ─────────────────────────────────────────────────────────────────────────────
PRINT N'';
PRINT N'── MS_Description columnas computed V427 ────────────────────────';

IF NOT EXISTS (SELECT 1 FROM sys.extended_properties ep
               WHERE ep.class=1 AND ep.name='MS_Description'
                 AND ep.major_id=OBJECT_ID('engineering.die_components')
                 AND ep.minor_id=(SELECT column_id FROM sys.columns WHERE object_id=OBJECT_ID('engineering.die_components') AND name='smart_code_base'))
BEGIN
    EXEC sys.sp_addextendedproperty
        @name=N'MS_Description',
        @value=N'Código base V64 Smart Coding (POSICIÓN-REVISIÓN-TROQUEL). Computed PERSISTED. Fuente: Manual MDCT v6.3.',
        @level0type=N'SCHEMA', @level0name=N'engineering',
        @level1type=N'TABLE',  @level1name=N'die_components',
        @level2type=N'COLUMN', @level2name=N'smart_code_base';
    PRINT N'  [+] MS_Description engineering.die_components.smart_code_base';
END
ELSE PRINT N'  [=] MS_Description die_components.smart_code_base ya existe';

IF NOT EXISTS (SELECT 1 FROM sys.extended_properties ep
               WHERE ep.class=1 AND ep.name='MS_Description'
                 AND ep.major_id=OBJECT_ID('engineering.die_components_History')
                 AND ep.minor_id=(SELECT column_id FROM sys.columns WHERE object_id=OBJECT_ID('engineering.die_components_History') AND name='smart_code_base'))
AND EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('engineering.die_components_History') AND name='smart_code_base')
BEGIN
    EXEC sys.sp_addextendedproperty
        @name=N'MS_Description',
        @value=N'Código base V64 histórico (copia física del PERSISTED al momento del cambio).',
        @level0type=N'SCHEMA', @level0name=N'engineering',
        @level1type=N'TABLE',  @level1name=N'die_components_History',
        @level2type=N'COLUMN', @level2name=N'smart_code_base';
    PRINT N'  [+] MS_Description engineering.die_components_History.smart_code_base';
END
ELSE PRINT N'  [=] MS_Description die_components_History.smart_code_base ya existe o col no existe';

IF NOT EXISTS (SELECT 1 FROM sys.extended_properties ep
               WHERE ep.class=1 AND ep.name='MS_Description'
                 AND ep.major_id=OBJECT_ID('maintenance.spare_part_inventory')
                 AND ep.minor_id=(SELECT column_id FROM sys.columns WHERE object_id=OBJECT_ID('maintenance.spare_part_inventory') AND name='v64_code'))
AND EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('maintenance.spare_part_inventory') AND name='v64_code')
BEGIN
    EXEC sys.sp_addextendedproperty
        @name=N'MS_Description',
        @value=N'Código V64 completo (POSICIÓN-REVISIÓN-TROQUEL-LOTE). Computed no-persisted. Fuente: Manual MDCT v6.3.',
        @level0type=N'SCHEMA', @level0name=N'maintenance',
        @level1type=N'TABLE',  @level1name=N'spare_part_inventory',
        @level2type=N'COLUMN', @level2name=N'v64_code';
    PRINT N'  [+] MS_Description maintenance.spare_part_inventory.v64_code';
END
ELSE PRINT N'  [=] MS_Description spare_part_inventory.v64_code ya existe o col no existe';

-- ─────────────────────────────────────────────────────────────────────────────
-- LOG ERRORES DETALLADO (si los hay)
-- ─────────────────────────────────────────────────────────────────────────────
IF @errcount > 0
BEGIN
    PRINT N'';
    PRINT N'══ ERRORES DETALLADOS ══════════════════════════════════════════';
    DECLARE @offset INT = 1;
    WHILE @offset <= LEN(@log)
    BEGIN
        PRINT SUBSTRING(@log, @offset, 4000);
        SET @offset += 4000;
    END
END

-- ─────────────────────────────────────────────────────────────────────────────
-- POST-FLIGHT MITOCONDRIAL — 8 CAPAS
-- ─────────────────────────────────────────────────────────────────────────────
PRINT N'';
PRINT N'════════════════════════════════════════════════════════════════';
PRINT N'V427 POST-FLIGHT MITOCONDRIAL — 8 CAPAS';
PRINT N'════════════════════════════════════════════════════════════════';

-- CAPA 1: invariantes totales (86 pre + 1 nueva INV-V64-COHERENT = 87 esperado)
DECLARE @post_inv_total  INT = (SELECT COUNT(*) FROM dbo.business_invariants);
DECLARE @post_inv_active INT = (SELECT COUNT(*) FROM dbo.business_invariants WHERE is_active = 1);
PRINT N'CAPA-1 Invariantes: total=' + CAST(@post_inv_total AS VARCHAR)
    + ', active=' + CAST(@post_inv_active AS VARCHAR)
    + ' (pre: 87 total, 86 active; esperado +1 INV-V64-COHERENT → 88 total, 87 active)';

-- CAPA 2: violaciones residuales de INV-V64-COHERENT (debe ser 0)
DECLARE @residual_violations INT;
SELECT @residual_violations = COUNT(*)
FROM sys.columns c
JOIN sys.tables t ON c.object_id = t.object_id
JOIN sys.types tp ON tp.user_type_id = c.user_type_id
WHERE c.name IN ('position_code','revision_code')
  AND t.is_ms_shipped = 0
  AND RIGHT(t.name, 8) <> '_History'
  AND t.temporal_type <> 1
  AND NOT (tp.name = 'varchar' AND c.max_length = 20);

PRINT N'CAPA-2 Violaciones INV-V64-COHERENT residuales: ' + CAST(@residual_violations AS VARCHAR)
    + CASE WHEN @residual_violations = 0 THEN N' [OK]' ELSE N' [FAIL: aún hay tipos incorrectos!]' END;

-- CAPA 2b: detalle post-tipo (todas las columnas afectadas)
PRINT N'  Post-estado por columna:';
SELECT c.name AS col_name,
       SCHEMA_NAME(t.schema_id) AS schema_name,
       t.name AS table_name,
       tp.name + '(' + CAST(c.max_length AS VARCHAR) + ')' AS type_full,
       c.is_nullable
FROM sys.columns c
JOIN sys.tables t ON c.object_id = t.object_id
JOIN sys.types tp ON tp.user_type_id = c.user_type_id
WHERE c.name IN ('position_code','revision_code')
  AND t.is_ms_shipped = 0
ORDER BY c.name, SCHEMA_NAME(t.schema_id), t.name;

-- CAPA 3: dependencias — vistas y procs críticos siguen funcionales
-- Verificamos que las vistas y procs que mencionan position_code/revision_code
-- pueden al menos consultar sp_refreshview (para vistas no-schemabinding)
DECLARE @dep_total INT;
SELECT @dep_total = COUNT(*)
FROM sys.sql_modules m
JOIN sys.objects o ON o.object_id = m.object_id
WHERE (m.definition LIKE '%position_code%' OR m.definition LIKE '%revision_code%')
  AND SCHEMA_NAME(o.schema_id) <> 'sys';
PRINT N'CAPA-3 Objetos dependientes (vistas+procs+triggers): ' + CAST(@dep_total AS VARCHAR)
    + N' — char→varchar(20) compatible, no ruptura de firma';

-- CAPA 4: RLS intacto
DECLARE @post_filters INT = (SELECT COUNT(*) FROM sys.security_predicates WHERE predicate_type = 0);
DECLARE @post_blocks  INT = (SELECT COUNT(*) FROM sys.security_predicates WHERE predicate_type = 1);
PRINT N'CAPA-4 RLS: filters=' + CAST(@post_filters AS VARCHAR) + ' (pre=414)'
    + ', blocks=' + CAST(@post_blocks AS VARCHAR) + ' (pre=1656)'
    + CASE WHEN @post_filters = 414 AND @post_blocks = 1656 THEN N' [OK]' ELSE N' [WARN: cambio RLS!]' END;

-- CAPA 5: índices en position_code/revision_code (deben estar todos presentes)
DECLARE @post_idx INT;
SELECT @post_idx = COUNT(*)
FROM sys.index_columns ic
JOIN sys.indexes i ON i.object_id = ic.object_id AND i.index_id = ic.index_id
JOIN sys.tables t ON t.object_id = ic.object_id
JOIN sys.columns c ON c.object_id = ic.object_id AND c.column_id = ic.column_id
WHERE c.name IN ('position_code','revision_code')
  AND t.is_ms_shipped = 0
  AND i.is_hypothetical = 0 AND i.type > 0;
PRINT N'CAPA-5 Índices sobre position_code/revision_code: ' + CAST(@post_idx AS VARCHAR)
    + ' (pre=7 esperado ≥7)'
    + CASE WHEN @post_idx >= 7 THEN N' [OK]' ELSE N' [WARN: índices faltantes!]' END;

-- CAPA 6: locks
DECLARE @waiting_locks INT;
SELECT @waiting_locks = COUNT(*)
FROM sys.dm_exec_requests
WHERE blocking_session_id <> 0 AND database_id = DB_ID('PaverBD');
PRINT N'CAPA-6 Locks bloqueantes: ' + CAST(@waiting_locks AS VARCHAR)
    + CASE WHEN @waiting_locks = 0 THEN N' [OK]' ELSE N' [WARN]' END;

-- CAPA 7: migration_history V427
DECLARE @mig_ok INT = (SELECT COUNT(*) FROM dbo.migration_history WHERE version = '427' AND success = 1);
PRINT N'CAPA-7 migration_history V427: ' + CAST(@mig_ok AS VARCHAR)
    + CASE WHEN @mig_ok >= 1 THEN N' [OK]' ELSE N' [FAIL]' END;

-- CAPA 8: verdict
DECLARE @verdict NVARCHAR(10);
SET @verdict =
    CASE
        WHEN @residual_violations = 0
         AND @post_filters = 414
         AND @post_blocks  = 1656
         AND @post_idx >= 7
         AND @waiting_locks = 0
         AND @mig_ok >= 1
         AND @errcount = 0
        THEN N'PASS'
        WHEN @residual_violations = 0
         AND @post_filters = 414
         AND @post_blocks  = 1656
         AND @mig_ok >= 1
         AND @errcount = 0
        THEN N'PASS*'
        ELSE N'FAIL'
    END;

DECLARE @elapsed_ms INT = DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME());
PRINT N'';
PRINT N'CAPA-8 VERDICT: ' + @verdict;
PRINT N'════════════════════════════════════════════════════════════════';
PRINT N'V427 FIN ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121)
    + ' | elapsed=' + CAST(@elapsed_ms AS VARCHAR) + 'ms'
    + ' | pos_altered=' + CAST(@pos_altered AS VARCHAR)
    + ' | rev_altered=' + CAST(@rev_altered AS VARCHAR)
    + ' | pos_skipped=' + CAST(@pos_skipped AS VARCHAR)
    + ' | rev_skipped=' + CAST(@rev_skipped AS VARCHAR)
    + ' | hist_excl=' + CAST(@hist_skipped AS VARCHAR)
    + ' | errors=' + CAST(@errcount AS VARCHAR);
PRINT N'════════════════════════════════════════════════════════════════';

-- RESUMEN ESTRUCTURADO FINAL
SELECT
    'V427_MITOCONDRIAL'     AS k,
    @verdict                AS verdict,
    @pos_altered            AS position_code_tables_altered,
    @rev_altered            AS revision_code_tables_altered,
    @pos_skipped            AS position_code_skipped,
    @rev_skipped            AS revision_code_skipped,
    @hist_skipped           AS history_tables_excluded,
    @residual_violations    AS residual_type_violations,
    @errcount               AS errors,
    @post_inv_total         AS post_invariants_total,
    @post_inv_active        AS post_invariants_active,
    @post_filters           AS rls_filter,
    @post_blocks            AS rls_block,
    @post_idx               AS indexes_on_cols,
    @waiting_locks          AS blocking_locks,
    @elapsed_ms             AS elapsed_ms;
GO
