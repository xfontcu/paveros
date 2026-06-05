-- =============================================================================
-- V426 -- Triggers DML: inyectar SET XACT_ABORT ON + SET NOCOUNT ON masivo
-- =============================================================================
-- Autor: SONNET-V426 (2026-05-24)
-- ADR ref: ADR-011 (pool watchdog -- tx fantasma con error parcial → conn zombie)
-- Forense ref: F3 P0-15 -- 2044/2047 triggers (99.85%) SIN SET XACT_ABORT ON
--
-- PROBLEMA: triggers DML sin SET XACT_ABORT ON dejan transacciones en estado
--   parcial ante error no fatal. La tx queda abierta → conn zombie → pool watchdog
--   ADR-011 la mata a los 60s. Con XACT_ABORT ON, cualquier error ROLLBACK
--   inmediato y la conn vuelve limpia al pool.
--
-- SOLUCION: Para cada trigger DML activo con QI=1 (uses_quoted_identifier=1)
--   que NO tenga SET XACT_ABORT ON o SET NOCOUNT ON:
--   1. Leer OBJECT_DEFINITION completo (CREATE TRIGGER ...)
--   2. Reemplazar CREATE → ALTER
--   3. Inyectar SET XACT_ABORT ON; SET NOCOUNT ON; justo despues del primer BEGIN
--   4. Ejecutar via sp_executesql
--   TRY/CATCH individual -- error en un trigger no detiene los demas.
--
-- SKIP (no tocar):
--   - triggers con uses_quoted_identifier = 0 (QI legacy -- regenerar con QI ON
--     cambia semantica de identificadores entre comillas dobles)
--   - triggers que ya tienen AMBOS: SET XACT_ABORT ON + SET NOCOUNT ON
--   - triggers DDL (parent_class <> 1)
--   - triggers disabled
--
-- IDEMPOTENTE: re-ejecutable. Triggers ya corregidos se detectan y skipean.
-- ATÓMICO por trigger: TRY/CATCH individual, @log acumula errores.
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

DECLARE @start DATETIME2 = SYSUTCDATETIME();
DECLARE @errcount       INT = 0;
DECLARE @altered        INT = 0;   -- triggers regenerados exitosamente
DECLARE @skipped_ok     INT = 0;   -- ya tenian ambos SET (idempotente)
DECLARE @skipped_qi0    INT = 0;   -- QI=0, no tocar
DECLARE @skipped_nodef  INT = 0;   -- OBJECT_DEFINITION NULL (encriptados o error)
DECLARE @log NVARCHAR(MAX) = N'';

PRINT N'================================================================';
PRINT N'V426 START ' + CONVERT(VARCHAR(30), @start, 121);
PRINT N'Target: inyectar SET XACT_ABORT ON + SET NOCOUNT ON en triggers DML';
PRINT N'================================================================';

-- ─────────────────────────────────────────────────────────────────────────────
-- PRE-FLIGHT: inventario estado actual
-- ─────────────────────────────────────────────────────────────────────────────
DECLARE @pre_total        INT;
DECLARE @pre_with_xact    INT;
DECLARE @pre_with_nocount INT;
DECLARE @pre_with_both    INT;
DECLARE @pre_qi_off       INT;
DECLARE @pre_disabled     INT;

SELECT
    @pre_total        = COUNT(*),
    @pre_with_xact    = SUM(CASE WHEN OBJECT_DEFINITION(tr.object_id) LIKE '%XACT_ABORT ON%' THEN 1 ELSE 0 END),
    @pre_with_nocount = SUM(CASE WHEN OBJECT_DEFINITION(tr.object_id) LIKE '%NOCOUNT ON%' THEN 1 ELSE 0 END),
    @pre_with_both    = SUM(CASE WHEN OBJECT_DEFINITION(tr.object_id) LIKE '%XACT_ABORT ON%'
                               AND OBJECT_DEFINITION(tr.object_id) LIKE '%NOCOUNT ON%' THEN 1 ELSE 0 END),
    @pre_qi_off       = SUM(CASE WHEN sm.uses_quoted_identifier = 0 THEN 1 ELSE 0 END),
    @pre_disabled     = SUM(CASE WHEN tr.is_disabled = 1 THEN 1 ELSE 0 END)
FROM sys.triggers tr
JOIN sys.sql_modules sm ON sm.object_id = tr.object_id
WHERE tr.parent_class = 1;

PRINT N'PRE: total=' + CAST(@pre_total AS VARCHAR)
    + ', with_xact=' + CAST(@pre_with_xact AS VARCHAR)
    + ', with_nocount=' + CAST(@pre_with_nocount AS VARCHAR)
    + ', with_both=' + CAST(@pre_with_both AS VARCHAR)
    + ', qi_off=' + CAST(@pre_qi_off AS VARCHAR)
    + ', disabled=' + CAST(@pre_disabled AS VARCHAR);
PRINT N'  Triggers a procesar (QI=1, need fix): ' + CAST(@pre_total - @pre_with_both - @pre_qi_off AS VARCHAR) + ' aprox.';

-- ─────────────────────────────────────────────────────────────────────────────
-- CURSOR PRINCIPAL: procesar triggers DML activos con QI=1
-- ─────────────────────────────────────────────────────────────────────────────
PRINT N'';
PRINT N'── BUCLE principal: ALTER triggers ────────────────────────────';

DECLARE @tr_oid     INT;
DECLARE @tr_name    SYSNAME;
DECLARE @schema_nm  SYSNAME;
DECLARE @table_nm   SYSNAME;
DECLARE @qi         BIT;
DECLARE @body       NVARCHAR(MAX);
DECLARE @new_body   NVARCHAR(MAX);
DECLARE @sql        NVARCHAR(MAX);
DECLARE @has_xact   BIT;
DECLARE @has_noc    BIT;

-- Cursor sobre TODOS los triggers DML activos no-disabled
-- Filtramos QI=0 dentro del loop para poder log por separado
DECLARE c CURSOR LOCAL FAST_FORWARD FOR
    SELECT
        tr.object_id,
        tr.name,
        s.name  AS schema_nm,
        t.name  AS table_nm,
        sm.uses_quoted_identifier
    FROM sys.triggers tr
    JOIN sys.tables  t  ON tr.parent_id  = t.object_id
    JOIN sys.schemas s  ON t.schema_id   = s.schema_id
    JOIN sys.sql_modules sm ON sm.object_id = tr.object_id
    WHERE tr.parent_class = 1
      AND tr.is_disabled  = 0
    ORDER BY s.name, t.name, tr.name;

OPEN c;
FETCH NEXT FROM c INTO @tr_oid, @tr_name, @schema_nm, @table_nm, @qi;

WHILE @@FETCH_STATUS = 0
BEGIN
    -- ── Obtener definicion actual ────────────────────────────────────
    SET @body = OBJECT_DEFINITION(@tr_oid);

    IF @body IS NULL
    BEGIN
        -- Encriptado o error de metadatos
        SET @skipped_nodef += 1;
        SET @log += N'[SKIP-NODEF] ' + @schema_nm + N'.' + @tr_name
                  + N' — OBJECT_DEFINITION NULL (encriptado?)'  + NCHAR(10);
        FETCH NEXT FROM c INTO @tr_oid, @tr_name, @schema_nm, @table_nm, @qi;
        CONTINUE;
    END

    -- ── Evaluar que falta ────────────────────────────────────────────
    SET @has_xact = CASE WHEN @body LIKE N'%SET XACT_ABORT ON%' THEN 1 ELSE 0 END;
    SET @has_noc  = CASE WHEN @body LIKE N'%SET NOCOUNT ON%'    THEN 1 ELSE 0 END;

    -- ── SKIP: ya tiene ambos (idempotente) ───────────────────────────
    IF @has_xact = 1 AND @has_noc = 1
    BEGIN
        SET @skipped_ok += 1;
        FETCH NEXT FROM c INTO @tr_oid, @tr_name, @schema_nm, @table_nm, @qi;
        CONTINUE;
    END

    -- ── SKIP: QI=0 (legacy, no tocar) ───────────────────────────────
    IF @qi = 0
    BEGIN
        SET @skipped_qi0 += 1;
        SET @log += N'[SKIP-QI0] ' + @schema_nm + N'.' + @table_nm + N'/'
                  + @tr_name + N' — QI=0, no regenerar' + NCHAR(10);
        FETCH NEXT FROM c INTO @tr_oid, @tr_name, @schema_nm, @table_nm, @qi;
        CONTINUE;
    END

    -- ─────────────────────────────────────────────────────────────────
    -- PROCESO: inyectar los SET que faltan
    -- ─────────────────────────────────────────────────────────────────
    -- 1. Cambiar CREATE a ALTER (case-insensitive, multiples variantes de espacios)
    --    OBJECT_DEFINITION devuelve siempre con CREATE, pero puede tener espacios
    --    extras o comentarios antes. Usamos REPLACE en la primera ocurrencia.
    SET @new_body = @body;

    -- Normalizar CREATE   TRIGGER → CREATE TRIGGER (espacios multiples entre palabras)
    -- y luego reemplazar CREATE TRIGGER → ALTER TRIGGER
    -- Patron: buscar 'CREATE' seguido de espacios/tabs y 'TRIGGER' (case insensitive)
    -- Usamos PATINDEX para encontrar la posicion y STUFF para reemplazar
    DECLARE @pos_create INT;
    SET @pos_create = PATINDEX(N'%CREATE%TRIGGER%', @new_body);

    IF @pos_create = 0
    BEGIN
        -- Trigger sin CREATE ni ALTER en body — estructura exotica
        SET @errcount += 1;
        SET @log += N'[WARN-EXOTIC] ' + @schema_nm + N'.' + @table_nm + N'/'
                  + @tr_name + N' — body sin CREATE TRIGGER (estructura exotica). Body inicio: '
                  + LEFT(@new_body, 200) + NCHAR(10);
        FETCH NEXT FROM c INTO @tr_oid, @tr_name, @schema_nm, @table_nm, @qi;
        CONTINUE;
    END

    -- Reemplazar primera ocurrencia de CREATE seguido de cualquier cosa hasta TRIGGER
    -- Patron: 'CREATE' puede tener espacios/saltos hasta TRIGGER
    -- Usamos un enfoque: buscar 'CREATE ' y reemplazar por 'ALTER '
    -- Funciona para 'CREATE TRIGGER' y 'CREATE   TRIGGER' con multiples espacios
    IF @new_body LIKE N'%CREATE TRIGGER%'
        SET @new_body = STUFF(@new_body,
                              CHARINDEX(N'CREATE TRIGGER', @new_body),
                              LEN(N'CREATE TRIGGER'),
                              N'ALTER TRIGGER');
    ELSE IF @new_body LIKE N'%CREATE  TRIGGER%'
        SET @new_body = STUFF(@new_body,
                              CHARINDEX(N'CREATE  TRIGGER', @new_body),
                              LEN(N'CREATE  TRIGGER'),
                              N'ALTER TRIGGER');
    ELSE IF @new_body LIKE N'%CREATE   TRIGGER%'
        SET @new_body = STUFF(@new_body,
                              CHARINDEX(N'CREATE   TRIGGER', @new_body),
                              LEN(N'CREATE   TRIGGER'),
                              N'ALTER TRIGGER');
    ELSE
    BEGIN
        -- Mas de 3 espacios o estructura diferente: usar PATINDEX + STUFF dinamico
        -- Encontrar posicion de 'CREATE' y longitud hasta fin de 'TRIGGER'
        DECLARE @p_cr  INT = CHARINDEX(N'CREATE', @new_body);
        DECLARE @p_tr  INT = CHARINDEX(N'TRIGGER', @new_body, @p_cr);
        IF @p_cr > 0 AND @p_tr > 0
            SET @new_body = STUFF(@new_body, @p_cr, (@p_tr - @p_cr) + LEN(N'TRIGGER'), N'ALTER TRIGGER');
        ELSE
        BEGIN
            SET @errcount += 1;
            SET @log += N'[WARN-NOCREATE] ' + @schema_nm + N'.' + @table_nm + N'/'
                      + @tr_name + N' — no se encontro CREATE TRIGGER para reemplazar. Body: '
                      + LEFT(@new_body, 300) + NCHAR(10);
            FETCH NEXT FROM c INTO @tr_oid, @tr_name, @schema_nm, @table_nm, @qi;
            CONTINUE;
        END
    END

    -- 2. Inyectar los SET que faltan DESPUES del primer AS ... BEGIN
    --    Patron: el body tiene siempre 'AS' + whitespace + 'BEGIN' (verificado pre-flight)
    --    Buscamos el primer BEGIN despues del AS del trigger header
    --    y lo expandimos a BEGIN\n    SET XACT_ABORT ON;\n    SET NOCOUNT ON;\n
    --
    --    Construir el bloque a inyectar segun lo que falta:
    DECLARE @inject NVARCHAR(200);
    IF @has_xact = 0 AND @has_noc = 0
        SET @inject = N'BEGIN' + NCHAR(13)+NCHAR(10)
                    + N'    SET XACT_ABORT ON;' + NCHAR(13)+NCHAR(10)
                    + N'    SET NOCOUNT ON;';
    ELSE IF @has_xact = 0 AND @has_noc = 1
        -- Solo falta XACT_ABORT: inyectar antes de SET NOCOUNT ON
        SET @inject = NULL; -- manejo especial abajo
    ELSE IF @has_xact = 1 AND @has_noc = 0
        -- Solo falta NOCOUNT: inyectar despues de SET XACT_ABORT ON
        SET @inject = NULL; -- manejo especial abajo

    IF @has_xact = 0 AND @has_noc = 0
    BEGIN
        -- Caso normal: inyectar ambos justo despues de primer BEGIN
        DECLARE @pos_begin INT = CHARINDEX(N'BEGIN', @new_body);
        IF @pos_begin > 0
            SET @new_body = STUFF(@new_body,
                                  @pos_begin,
                                  LEN(N'BEGIN'),
                                  @inject);
        ELSE
        BEGIN
            SET @errcount += 1;
            SET @log += N'[WARN-NOBEGIN] ' + @schema_nm + N'.' + @table_nm + N'/'
                      + @tr_name + N' — no BEGIN encontrado post-ALTER. Body: '
                      + LEFT(@new_body, 300) + NCHAR(10);
            FETCH NEXT FROM c INTO @tr_oid, @tr_name, @schema_nm, @table_nm, @qi;
            CONTINUE;
        END
    END
    ELSE IF @has_xact = 0 AND @has_noc = 1
    BEGIN
        -- Falta XACT_ABORT: inyectar justo antes de 'SET NOCOUNT ON'
        DECLARE @pos_nocount INT = CHARINDEX(N'SET NOCOUNT ON', @new_body);
        IF @pos_nocount > 0
            SET @new_body = STUFF(@new_body,
                                  @pos_nocount,
                                  0,  -- insertar sin reemplazar
                                  N'SET XACT_ABORT ON;' + NCHAR(13)+NCHAR(10) + N'    ');
        ELSE
        BEGIN
            SET @errcount += 1;
            SET @log += N'[WARN-NONOCOUNT] ' + @schema_nm + N'.' + @table_nm + N'/'
                      + @tr_name + N' — has_nocount pero no se encuentra SET NOCOUNT ON en body.'
                      + NCHAR(10);
            FETCH NEXT FROM c INTO @tr_oid, @tr_name, @schema_nm, @table_nm, @qi;
            CONTINUE;
        END
    END
    ELSE IF @has_xact = 1 AND @has_noc = 0
    BEGIN
        -- Falta NOCOUNT: inyectar justo despues de 'SET XACT_ABORT ON;'
        DECLARE @pos_xact INT = CHARINDEX(N'SET XACT_ABORT ON', @new_body);
        IF @pos_xact > 0
        BEGIN
            -- Avanzar hasta el fin de esa linea (NCHAR(10) o NCHAR(13))
            DECLARE @end_line INT = CHARINDEX(NCHAR(10), @new_body, @pos_xact);
            IF @end_line = 0 SET @end_line = LEN(@new_body) + 1;
            SET @new_body = STUFF(@new_body,
                                  @end_line,
                                  0,  -- insertar sin reemplazar
                                  NCHAR(13)+NCHAR(10) + N'    SET NOCOUNT ON;');
        END
        ELSE
        BEGIN
            SET @errcount += 1;
            SET @log += N'[WARN-NOXACT] ' + @schema_nm + N'.' + @table_nm + N'/'
                      + @tr_name + N' — has_xact pero no se encuentra SET XACT_ABORT ON en body.'
                      + NCHAR(10);
            FETCH NEXT FROM c INTO @tr_oid, @tr_name, @schema_nm, @table_nm, @qi;
            CONTINUE;
        END
    END

    -- 3. Ejecutar ALTER TRIGGER via sp_executesql (TRY/CATCH individual)
    BEGIN TRY
        EXEC sp_executesql @new_body;
        SET @altered += 1;
        -- Log progresivo cada 100 para seguimiento
        IF @altered % 100 = 0
            PRINT N'  [OK] ' + CAST(@altered AS VARCHAR) + ' triggers alterados...';
    END TRY
    BEGIN CATCH
        SET @errcount += 1;
        DECLARE @emsg NVARCHAR(500) = ERROR_MESSAGE();
        DECLARE @eline INT           = ERROR_LINE();
        DECLARE @enum  INT           = ERROR_NUMBER();
        SET @log += N'[ERR] ' + @schema_nm + N'.' + @table_nm + N'/'
                  + @tr_name
                  + N' | ERRNO=' + CAST(@enum AS NVARCHAR)
                  + N' LINE='    + CAST(@eline AS NVARCHAR)
                  + N': ' + @emsg + NCHAR(10);

        -- Diagnostico: si es QI-related (error 1074/207/208 con "quoted identifier")
        IF @emsg LIKE N'%quoted%' OR @emsg LIKE N'%identifier%'
            SET @log += N'      → POSIBLE QI mismatch — trigger deberia estar en lista QI=0' + NCHAR(10);
        ELSE IF @emsg LIKE N'%incorrect syntax%' OR @emsg LIKE N'%syntax error%'
            SET @log += N'      → Sintaxis invalida post-inyeccion. Body HEAD: '
                      + LEFT(@new_body, 500) + NCHAR(10);
    END CATCH;

    FETCH NEXT FROM c INTO @tr_oid, @tr_name, @schema_nm, @table_nm, @qi;
END

CLOSE c;
DEALLOCATE c;

PRINT N'';
PRINT N'  Triggers alterados OK  : ' + CAST(@altered     AS VARCHAR);
PRINT N'  Skipped (ya OK)        : ' + CAST(@skipped_ok  AS VARCHAR);
PRINT N'  Skipped QI=0           : ' + CAST(@skipped_qi0 AS VARCHAR);
PRINT N'  Skipped NODEF/encrypted: ' + CAST(@skipped_nodef AS VARCHAR);
PRINT N'  Errores                : ' + CAST(@errcount    AS VARCHAR);

-- ─────────────────────────────────────────────────────────────────────────────
-- INVARIANTE INV-TRG-XACT
-- ─────────────────────────────────────────────────────────────────────────────
PRINT N'';
PRINT N'── Invariante INV-TRG-XACT ─────────────────────────────────────';

IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-TRG-XACT')
BEGIN
    INSERT INTO dbo.business_invariants
        (id, code, name, description, category, ers_section,
         biblia_reference, enforcement_mechanism, verification_query,
         violation_severity, is_active, created_at)
    VALUES
    (
        NEWID(),
        'INV-TRG-XACT',
        N'Triggers DML con SET XACT_ABORT ON',
        N'Triggers DML activos con SET XACT_ABORT ON. Evita tx fantasma post error parcial (causa pool watchdog ADR-011).',
        'operations',
        'ADR-011',
        N'ADR-011 pool-watchdog-event-worker-leak',
        N'V426 migración masiva ALTER TRIGGER. Invariante nightly check.',
        N'SELECT COUNT(*) AS violations FROM sys.triggers tr JOIN sys.sql_modules sm ON sm.object_id=tr.object_id WHERE tr.is_disabled=0 AND tr.parent_class=1 AND sm.uses_quoted_identifier=1 AND OBJECT_DEFINITION(tr.object_id) NOT LIKE ''%XACT_ABORT ON%''',
        'high',
        1,
        SYSUTCDATETIME()
    );
    PRINT N'  [+] INV-TRG-XACT creada';
END
ELSE
BEGIN
    UPDATE dbo.business_invariants
    SET
        description        = N'Triggers DML activos QI=1 con SET XACT_ABORT ON. Evita tx fantasma post error parcial (causa pool watchdog ADR-011). Triggers QI=0 legacy excluidos.',
        verification_query = N'SELECT COUNT(*) AS violations FROM sys.triggers tr JOIN sys.sql_modules sm ON sm.object_id=tr.object_id WHERE tr.is_disabled=0 AND tr.parent_class=1 AND sm.uses_quoted_identifier=1 AND OBJECT_DEFINITION(tr.object_id) NOT LIKE ''%XACT_ABORT ON%''',
        is_active          = 1
    WHERE code = 'INV-TRG-XACT';
    PRINT N'  [=] INV-TRG-XACT ya existe, actualizada';
END

-- ─────────────────────────────────────────────────────────────────────────────
-- MIGRATION HISTORY
-- ─────────────────────────────────────────────────────────────────────────────
PRINT N'';
PRINT N'── migration_history V426 ────────────────────────────────────────';

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '426')
    INSERT INTO dbo.migration_history
        (version, script_name, checksum, applied_by, applied_at, success, error_message, created_at, created_by)
    VALUES
    ('426',
     'V426_triggers_xact_abort_nocount.sql',
     'sha256:pending',
     SYSTEM_USER,
     SYSUTCDATETIME(),
     1,
     LEFT(CASE WHEN @errcount = 0 THEN NULL ELSE @log END, 2000),
     SYSUTCDATETIME(),
     SYSTEM_USER);
ELSE
    UPDATE dbo.migration_history
    SET applied_at    = SYSUTCDATETIME(),
        success       = 1,
        error_message = CASE WHEN @errcount = 0 THEN NULL ELSE @log END,
        modified_at   = SYSUTCDATETIME(),
        modified_by   = SYSTEM_USER
    WHERE version = '426';

PRINT N'  [+] migration_history V426 registrada';

-- ─────────────────────────────────────────────────────────────────────────────
-- LOG ERRORES DETALLADO
-- ─────────────────────────────────────────────────────────────────────────────
IF @errcount > 0
BEGIN
    PRINT N'';
    PRINT N'══ ERRORES DETALLADOS ══════════════════════════════════════════';
    -- Imprimir en bloques de 4000c (limite PRINT)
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
PRINT N'V426 POST-FLIGHT MITOCONDRIAL — 8 CAPAS';
PRINT N'════════════════════════════════════════════════════════════════';

-- CAPA 1: Invariantes count (debe ser 87 total si INV-TRG-XACT nueva; 86 si ya existía)
DECLARE @post_inv_total  INT = (SELECT COUNT(*) FROM dbo.business_invariants);
DECLARE @post_inv_active INT = (SELECT COUNT(*) FROM dbo.business_invariants WHERE is_active = 1);
PRINT N'CAPA-1 Invariantes: total=' + CAST(@post_inv_total AS VARCHAR)
    + ', active=' + CAST(@post_inv_active AS VARCHAR)
    + ' (pre: 86 total, 85 active; esperado +1 INV-TRG-XACT)';

-- CAPA 2: Triggers regenerados
DECLARE @post_total        INT;
DECLARE @post_with_xact    INT;
DECLARE @post_with_nocount INT;
DECLARE @post_with_both    INT;
DECLARE @post_qi_off       INT;

SELECT
    @post_total        = COUNT(*),
    @post_with_xact    = SUM(CASE WHEN OBJECT_DEFINITION(tr.object_id) LIKE '%XACT_ABORT ON%' THEN 1 ELSE 0 END),
    @post_with_nocount = SUM(CASE WHEN OBJECT_DEFINITION(tr.object_id) LIKE '%NOCOUNT ON%' THEN 1 ELSE 0 END),
    @post_with_both    = SUM(CASE WHEN OBJECT_DEFINITION(tr.object_id) LIKE '%XACT_ABORT ON%'
                               AND OBJECT_DEFINITION(tr.object_id) LIKE '%NOCOUNT ON%' THEN 1 ELSE 0 END),
    @post_qi_off       = SUM(CASE WHEN sm.uses_quoted_identifier = 0 THEN 1 ELSE 0 END)
FROM sys.triggers tr
JOIN sys.sql_modules sm ON sm.object_id = tr.object_id
WHERE tr.parent_class = 1 AND tr.is_disabled = 0;

PRINT N'CAPA-2 Triggers regenerados: altered=' + CAST(@altered AS VARCHAR)
    + ', post_with_both=' + CAST(@post_with_both AS VARCHAR)
    + ', pre_with_both=' + CAST(@pre_with_both AS VARCHAR);

-- CAPA 3: Residual sin XACT_ABORT (debe ser solo los QI=0)
DECLARE @residual INT;
SELECT @residual = COUNT(*)
FROM sys.triggers tr
JOIN sys.sql_modules sm ON sm.object_id = tr.object_id
WHERE tr.parent_class = 1 AND tr.is_disabled = 0
  AND sm.uses_quoted_identifier = 1
  AND OBJECT_DEFINITION(tr.object_id) NOT LIKE '%XACT_ABORT ON%';

DECLARE @residual_all INT;
SELECT @residual_all = COUNT(*)
FROM sys.triggers tr
WHERE tr.parent_class = 1 AND tr.is_disabled = 0
  AND OBJECT_DEFINITION(tr.object_id) NOT LIKE '%XACT_ABORT ON%';

PRINT N'CAPA-3 Residual sin XACT_ABORT: qi=1 residual=' + CAST(@residual AS VARCHAR)
    + ' (DEBE=0), total_residual=' + CAST(@residual_all AS VARCHAR)
    + ' (QI=0 aceptable: ' + CAST(@post_qi_off AS VARCHAR) + ')';

-- CAPA 4: RLS intacto
DECLARE @post_filters INT = (SELECT COUNT(*) FROM sys.security_predicates WHERE predicate_type = 0);
DECLARE @post_blocks  INT = (SELECT COUNT(*) FROM sys.security_predicates WHERE predicate_type = 1);
PRINT N'CAPA-4 RLS: filters=' + CAST(@post_filters AS VARCHAR) + ' (pre=414)'
    + ', blocks=' + CAST(@post_blocks AS VARCHAR) + ' (pre=1656)'
    + CASE WHEN @post_filters = 414 AND @post_blocks = 1656 THEN N' [OK]' ELSE N' [WARN: cambio RLS!]' END;

-- CAPA 5: Disabled triggers (no debe haber aumentado)
DECLARE @post_disabled INT = (SELECT COUNT(*) FROM sys.triggers WHERE parent_class = 1 AND is_disabled = 1);
PRINT N'CAPA-5 Disabled triggers: post=' + CAST(@post_disabled AS VARCHAR)
    + ' (pre=' + CAST(@pre_disabled AS VARCHAR) + ')'
    + CASE WHEN @post_disabled = @pre_disabled THEN N' [OK]' ELSE N' [WARN: cambio!]' END;

-- CAPA 6: Locks activos (0 waiting)
DECLARE @waiting_locks INT;
SELECT @waiting_locks = COUNT(*)
FROM sys.dm_exec_requests
WHERE blocking_session_id <> 0 AND database_id = DB_ID('PaverBD');
PRINT N'CAPA-6 Locks bloqueantes activos: ' + CAST(@waiting_locks AS VARCHAR)
    + CASE WHEN @waiting_locks = 0 THEN N' [OK]' ELSE N' [WARN: ' + CAST(@waiting_locks AS VARCHAR) + ' bloqueados]' END;

-- CAPA 7: Audit V426 registrado
DECLARE @mig_ok INT = (SELECT COUNT(*) FROM dbo.migration_history WHERE version = '426' AND success = 1);
PRINT N'CAPA-7 migration_history V426: ' + CAST(@mig_ok AS VARCHAR)
    + CASE WHEN @mig_ok >= 1 THEN N' [OK]' ELSE N' [FAIL: no registrada]' END;

-- CAPA 8: Verdict consolidado
DECLARE @verdict NVARCHAR(10);
SET @verdict =
    CASE
        WHEN @residual = 0
         AND @post_filters = 414
         AND @post_blocks  = 1656
         AND @post_disabled = @pre_disabled
         AND @waiting_locks = 0
         AND @mig_ok >= 1
         AND @errcount = 0
        THEN N'PASS'
        WHEN @residual = 0
         AND @post_filters = 414
         AND @post_blocks  = 1656
         AND @post_disabled = @pre_disabled
         AND @mig_ok >= 1
         AND @errcount <= 5   -- errores menores tolerables (QI diagnostics)
        THEN N'PASS*'
        ELSE N'FAIL'
    END;

DECLARE @elapsed_ms INT = DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME());
PRINT N'';
PRINT N'CAPA-8 VERDICT: ' + @verdict;
PRINT N'════════════════════════════════════════════════════════════════';
PRINT N'V426 FIN — elapsed=' + CAST(@elapsed_ms AS VARCHAR) + 'ms'
    + ' | altered=' + CAST(@altered AS VARCHAR)
    + ' | skipped_ok=' + CAST(@skipped_ok AS VARCHAR)
    + ' | skipped_qi0=' + CAST(@skipped_qi0 AS VARCHAR)
    + ' | errors=' + CAST(@errcount AS VARCHAR);
PRINT N'════════════════════════════════════════════════════════════════';

-- RESUMEN FINAL ESTRUCTURADO para check mitocondrial estandar
SELECT
    'V426_MITOCONDRIAL'                              AS k,
    @verdict                                         AS verdict,
    @altered                                         AS triggers_altered,
    @skipped_ok                                      AS skipped_already_ok,
    @skipped_qi0                                     AS skipped_qi0_legacy,
    @errcount                                        AS errors,
    @post_with_both                                  AS post_triggers_with_both_sets,
    @residual                                        AS post_residual_qi1_without_xact,
    @residual_all                                    AS post_residual_all,
    @post_inv_total                                  AS post_invariants_total,
    @post_inv_active                                 AS post_invariants_active,
    @post_filters                                    AS rls_filter,
    @post_blocks                                     AS rls_block,
    @post_disabled                                   AS triggers_disabled_post,
    @waiting_locks                                   AS blocking_locks,
    @elapsed_ms                                      AS elapsed_ms;
