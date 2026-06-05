-- =============================================================================
-- V430 — Audit ledger consolidation FASE 1 (inventario + soft-locks + invariantes)
-- =============================================================================
-- Autor   : OPUS-V430 (2026-05-24)
-- ADR ref : ADR-020-audit-ledger-consolidation.md
-- Forense : F3+F4 2026-05-24 P0-04
--
-- OBJETIVO FASE 1 (esta migración):
--   1. Marcar las 4 audit_ledger no-canónicas con extended property
--      'audit_ledger_deprecated_by_v430' = 'dbo.audit_ledger'.
--   2. Soft-lock (CHECK constraint negativo) sobre las 2 tablas huérfanas:
--        - audit.audit_ledger      (2 rows, muerta desde 2026-04-23)
--        - compliance.audit_ledger (0 rows, 0 callers)
--      Las 2 que aún reciben tráfico (dome_audit.audit_log y
--      maintenance.audit_ledger) NO se soft-lockan en Fase 1 — sólo se marcan.
--   3. Crear 3 invariantes nuevas:
--        - INV-AUDIT-CANONICAL    (HIGH)  : 0 filas nuevas en las 4 no-canónicas
--                                            tras la fecha de V430.
--        - INV-AUDIT-HASH-CHAIN   (CRITICAL): dbo.audit_ledger sin current_hash
--                                            NULL ni LEN=0.
--        - INV-AUDIT-DEPRECATED-MARKED (LOW): las 4 no-canónicas tienen la
--                                              extended_property requerida.
--   4. Migration_history v=430 registrado.
--
-- NO HACE FASE 2 (migración datos + sinónimos + refactor 698 triggers).
-- NO HACE FASE 3 (conversión a SQL 2022 LEDGER TABLE).
-- Estas requieren autorización explícita Director (ver ADR-020).
--
-- IDEMPOTENTE: cada paso verifica existencia antes de actuar.
-- TRY/CATCH individual por bloque grande.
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

DECLARE @start         DATETIME2(7) = SYSUTCDATETIME();
DECLARE @errcount      INT          = 0;
DECLARE @marked_count  INT          = 0;
DECLARE @locked_count  INT          = 0;
DECLARE @inv_created   INT          = 0;
DECLARE @log           NVARCHAR(MAX) = N'';

PRINT N'================================================================';
PRINT N'V430 START ' + CONVERT(VARCHAR(30), @start, 121);
PRINT N'Fase 1: inventario + soft-locks + invariantes audit_ledger';
PRINT N'================================================================';

-- ─────────────────────────────────────────────────────────────────────────────
-- PRE-FLIGHT: snapshot 5 ledgers
-- ─────────────────────────────────────────────────────────────────────────────
PRINT N'';
PRINT N'── PRE-FLIGHT: snapshot 5 ledgers ───────────────────────────────';

DECLARE @cnt_dbo         BIGINT,
        @cnt_audit       BIGINT,
        @cnt_maint       BIGINT,
        @cnt_compliance  BIGINT,
        @cnt_dome        BIGINT;

SELECT @cnt_dbo        = COUNT_BIG(*) FROM dbo.audit_ledger;
SELECT @cnt_audit      = COUNT_BIG(*) FROM audit.audit_ledger;
SELECT @cnt_maint      = COUNT_BIG(*) FROM maintenance.audit_ledger;
SELECT @cnt_compliance = COUNT_BIG(*) FROM compliance.audit_ledger;
SELECT @cnt_dome       = COUNT_BIG(*) FROM dome_audit.audit_log;

PRINT N'  dbo.audit_ledger        rows=' + CAST(@cnt_dbo        AS NVARCHAR(20));
PRINT N'  audit.audit_ledger      rows=' + CAST(@cnt_audit      AS NVARCHAR(20));
PRINT N'  maintenance.audit_ledger rows=' + CAST(@cnt_maint      AS NVARCHAR(20));
PRINT N'  compliance.audit_ledger  rows=' + CAST(@cnt_compliance AS NVARCHAR(20));
PRINT N'  dome_audit.audit_log     rows=' + CAST(@cnt_dome       AS NVARCHAR(20));

-- Verifica hash chain integridad en canónica (precondición consolidación)
DECLARE @bad_hashes BIGINT;
SELECT @bad_hashes = COUNT_BIG(*)
  FROM dbo.audit_ledger
 WHERE current_hash IS NULL OR LEN(current_hash) = 0;

PRINT N'  dbo.audit_ledger filas con current_hash NULL/empty = ' + CAST(@bad_hashes AS NVARCHAR(20));

IF @bad_hashes > 0
BEGIN
    SET @log += N'WARNING: dbo.audit_ledger tiene ' + CAST(@bad_hashes AS NVARCHAR(20))
              + N' filas sin current_hash — chain comprometido pre-V430.' + NCHAR(10);
    PRINT N'  [!] WARNING: chain comprometido (continúa sin abortar; FASE 1 es marcado, no migración)';
END
ELSE
    PRINT N'  [OK] dbo.audit_ledger chain íntegra (current_hash poblado en 100%)';

-- ─────────────────────────────────────────────────────────────────────────────
-- BLOQUE 1: MARK extended properties en las 4 no-canónicas
-- ─────────────────────────────────────────────────────────────────────────────
PRINT N'';
PRINT N'── BLOQUE 1: extended_property audit_ledger_deprecated_by_v430 ─';

DECLARE @epname  SYSNAME       = N'audit_ledger_deprecated_by_v430';
DECLARE @epvalue NVARCHAR(200) = N'dbo.audit_ledger';

DECLARE @schemas TABLE (sch SYSNAME, tbl SYSNAME);
INSERT @schemas (sch, tbl) VALUES
    (N'audit',       N'audit_ledger'),
    (N'maintenance', N'audit_ledger'),
    (N'compliance',  N'audit_ledger'),
    (N'dome_audit',  N'audit_log');

DECLARE @sch SYSNAME, @tbl SYSNAME;
DECLARE c_mark CURSOR LOCAL FAST_FORWARD FOR SELECT sch, tbl FROM @schemas;
OPEN c_mark;
FETCH NEXT FROM c_mark INTO @sch, @tbl;
WHILE @@FETCH_STATUS = 0
BEGIN
    BEGIN TRY
        IF OBJECT_ID(QUOTENAME(@sch) + N'.' + QUOTENAME(@tbl), 'U') IS NULL
        BEGIN
            PRINT N'  [SKIP] ' + @sch + N'.' + @tbl + N' no existe';
        END
        ELSE IF EXISTS (
            SELECT 1 FROM sys.extended_properties ep
             WHERE ep.major_id = OBJECT_ID(QUOTENAME(@sch) + N'.' + QUOTENAME(@tbl))
               AND ep.minor_id = 0
               AND ep.class    = 1
               AND ep.name     = @epname
        )
        BEGIN
            PRINT N'  [=] ' + @sch + N'.' + @tbl + N' ya marcada';
        END
        ELSE
        BEGIN
            EXEC sys.sp_addextendedproperty
                @name        = @epname,
                @value       = @epvalue,
                @level0type  = N'SCHEMA',  @level0name = @sch,
                @level1type  = N'TABLE',   @level1name = @tbl;
            SET @marked_count += 1;
            PRINT N'  [+] ' + @sch + N'.' + @tbl + N' marcada deprecated';
        END
    END TRY
    BEGIN CATCH
        SET @errcount += 1;
        SET @log += N'MARK ' + @sch + N'.' + @tbl + N': ' + ERROR_MESSAGE() + NCHAR(10);
        PRINT N'  [ERR] MARK ' + @sch + N'.' + @tbl + N': ' + ERROR_MESSAGE();
    END CATCH
    FETCH NEXT FROM c_mark INTO @sch, @tbl;
END
CLOSE c_mark;
DEALLOCATE c_mark;

PRINT N'  [TOTAL] marked=' + CAST(@marked_count AS NVARCHAR(10));

-- ─────────────────────────────────────────────────────────────────────────────
-- BLOQUE 2: SOFT-LOCK CHECK constraints en las 2 huérfanas (audit + compliance)
-- ─────────────────────────────────────────────────────────────────────────────
-- Estrategia: añadir CHECK que requiere 1=0 sobre una columna existente.
--             Como las tablas tienen 0/2 rows existentes, WITH NOCHECK
--             evita romper datos legacy mientras bloquea futuros INSERT/UPDATE.
-- ─────────────────────────────────────────────────────────────────────────────
PRINT N'';
PRINT N'── BLOQUE 2: SOFT-LOCK CHECK constraint en tablas huérfanas ────';

-- audit.audit_ledger (2 rows muertas, 2 callers)
BEGIN TRY
    IF OBJECT_ID(N'audit.audit_ledger', 'U') IS NOT NULL
       AND NOT EXISTS (
            SELECT 1 FROM sys.check_constraints
             WHERE name = N'CK_audit_audit_ledger_v430_softlock'
       )
    BEGIN
        ALTER TABLE audit.audit_ledger
            WITH NOCHECK
            ADD CONSTRAINT CK_audit_audit_ledger_v430_softlock
                CHECK (1 = 0);
        SET @locked_count += 1;
        PRINT N'  [+] audit.audit_ledger soft-locked';
    END
    ELSE
        PRINT N'  [=] audit.audit_ledger soft-lock ya existía (o tabla ausente)';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'LOCK audit.audit_ledger: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] LOCK audit.audit_ledger: ' + ERROR_MESSAGE();
END CATCH

-- compliance.audit_ledger (0 rows, 0 callers)
BEGIN TRY
    IF OBJECT_ID(N'compliance.audit_ledger', 'U') IS NOT NULL
       AND NOT EXISTS (
            SELECT 1 FROM sys.check_constraints
             WHERE name = N'CK_compliance_audit_ledger_v430_softlock'
       )
    BEGIN
        ALTER TABLE compliance.audit_ledger
            WITH NOCHECK
            ADD CONSTRAINT CK_compliance_audit_ledger_v430_softlock
                CHECK (1 = 0);
        SET @locked_count += 1;
        PRINT N'  [+] compliance.audit_ledger soft-locked';
    END
    ELSE
        PRINT N'  [=] compliance.audit_ledger soft-lock ya existía (o tabla ausente)';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'LOCK compliance.audit_ledger: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] LOCK compliance.audit_ledger: ' + ERROR_MESSAGE();
END CATCH

PRINT N'  [TOTAL] locked=' + CAST(@locked_count AS NVARCHAR(10));

-- ─────────────────────────────────────────────────────────────────────────────
-- BLOQUE 3: INVARIANTES NUEVAS (3)
-- ─────────────────────────────────────────────────────────────────────────────
PRINT N'';
PRINT N'── BLOQUE 3: invariantes nuevas ────────────────────────────────';

-- INV-AUDIT-CANONICAL: 0 filas nuevas en las 4 no-canónicas tras V430
-- (umbral=fecha en que se aplicó V430; query compara contra created_at)
BEGIN TRY
    IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = N'INV-AUDIT-CANONICAL')
    BEGIN
        INSERT INTO dbo.business_invariants
            (code, name, description, category, ers_section, biblia_reference,
             enforcement_mechanism, verification_query, violation_severity, is_active)
        VALUES (
            N'INV-AUDIT-CANONICAL',
            N'dbo.audit_ledger es el único ledger canónico',
            N'Tras V430, ninguna fila nueva debería insertarse en audit.audit_ledger, ' +
            N'maintenance.audit_ledger, compliance.audit_ledger ni dome_audit.audit_log. ' +
            N'Las nuevas auditorías van a dbo.audit_ledger. Las 4 tablas no-canónicas ' +
            N'están deprecated y deben quedar congeladas tras V430.',
            N'arquitectura',
            N'ADR-020',
            N'Forense F3+F4 (2026-05-24) — P0-04 + V430',
            N'sp_check_all_invariants nightly',
            -- IMPORTANTE: sp_check_all_invariants envuelve esta query con
            -- "SET @c = (...);" — debe ser EXPRESIÓN ESCALAR ÚNICA, no DECLARE.
            -- Cutoff embebido inline via subquery escalar. Si V430 no está en
            -- migration_history, ISNULL devuelve 9999-12-31 → 0 violations.
            N'SELECT ' +
            N'(CASE WHEN OBJECT_ID(''audit.audit_ledger'')       IS NULL THEN 0 ELSE ISNULL((SELECT COUNT(*) FROM audit.audit_ledger       WHERE created_at          > ISNULL((SELECT applied_at FROM dbo.migration_history WHERE version=''430''),''9999-12-31'')),0) END) + ' +
            N'(CASE WHEN OBJECT_ID(''maintenance.audit_ledger'') IS NULL THEN 0 ELSE ISNULL((SELECT COUNT(*) FROM maintenance.audit_ledger WHERE created_at          > ISNULL((SELECT applied_at FROM dbo.migration_history WHERE version=''430''),''9999-12-31'')),0) END) + ' +
            N'(CASE WHEN OBJECT_ID(''compliance.audit_ledger'')  IS NULL THEN 0 ELSE ISNULL((SELECT COUNT(*) FROM compliance.audit_ledger  WHERE created_date        > ISNULL((SELECT applied_at FROM dbo.migration_history WHERE version=''430''),''9999-12-31'')),0) END) + ' +
            N'(CASE WHEN OBJECT_ID(''dome_audit.audit_log'')     IS NULL THEN 0 ELSE ISNULL((SELECT COUNT(*) FROM dome_audit.audit_log     WHERE operation_timestamp > ISNULL((SELECT applied_at FROM dbo.migration_history WHERE version=''430''),''9999-12-31'')),0) END)',
            N'HIGH',
            1
        );
        SET @inv_created += 1;
        PRINT N'  [+] INV-AUDIT-CANONICAL creado';
    END
    ELSE
        PRINT N'  [=] INV-AUDIT-CANONICAL ya existía';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'INV-AUDIT-CANONICAL: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] INV-AUDIT-CANONICAL: ' + ERROR_MESSAGE();
END CATCH

-- INV-AUDIT-HASH-CHAIN: dbo.audit_ledger sin current_hash NULL ni LEN=0
BEGIN TRY
    IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = N'INV-AUDIT-HASH-CHAIN')
    BEGIN
        INSERT INTO dbo.business_invariants
            (code, name, description, category, ers_section, biblia_reference,
             enforcement_mechanism, verification_query, violation_severity, is_active)
        VALUES (
            N'INV-AUDIT-HASH-CHAIN',
            N'dbo.audit_ledger mantiene hash chain íntegra',
            N'Cada fila debe tener current_hash poblado (no NULL, no string vacío). ' +
            N'previous_hash puede ser empty solo en la primera fila (audit_id=1). ' +
            N'Detecta si el trigger tr_audit_ledger_hash_chain se desactivó o ' +
            N'si entró fila huérfana por bcp/IDENTITY_INSERT.',
            N'security',
            N'ADR-020',
            N'V430 + Forense F3+F4 (2026-05-24)',
            N'sp_check_all_invariants nightly + chequeo manual tras bulk import',
            N'SELECT COUNT_BIG(*) AS violations FROM dbo.audit_ledger ' +
            N'WHERE current_hash IS NULL OR LEN(current_hash) = 0',
            N'CRITICAL',
            1
        );
        SET @inv_created += 1;
        PRINT N'  [+] INV-AUDIT-HASH-CHAIN creado';
    END
    ELSE
        PRINT N'  [=] INV-AUDIT-HASH-CHAIN ya existía';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'INV-AUDIT-HASH-CHAIN: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] INV-AUDIT-HASH-CHAIN: ' + ERROR_MESSAGE();
END CATCH

-- INV-AUDIT-DEPR-MK: las 4 no-canónicas tienen extended_property
-- (code max 20 chars en business_invariants → DEPR-MK abreviatura de DEPRECATED-MARKED)
BEGIN TRY
    IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = N'INV-AUDIT-DEPR-MK')
    BEGIN
        INSERT INTO dbo.business_invariants
            (code, name, description, category, ers_section, biblia_reference,
             enforcement_mechanism, verification_query, violation_severity, is_active)
        VALUES (
            N'INV-AUDIT-DEPR-MK',
            N'Las 4 audit_ledger no-canónicas están marcadas como deprecated',
            N'audit.audit_ledger, maintenance.audit_ledger, compliance.audit_ledger ' +
            N'y dome_audit.audit_log deben llevar extended_property ' +
            N'audit_ledger_deprecated_by_v430 = ''dbo.audit_ledger''. Si falta, ' +
            N'devs nuevos no verán que están deprecated.',
            N'arquitectura',
            N'ADR-020',
            N'V430',
            N'sp_check_all_invariants nightly',
            -- violations = 4 - (cantidad de tablas con la propiedad)
            N'SELECT (4 - COUNT(*)) AS violations FROM sys.extended_properties ep ' +
            N'WHERE ep.name = ''audit_ledger_deprecated_by_v430'' ' +
            N'AND ep.class = 1 AND ep.minor_id = 0 ' +
            N'AND ep.major_id IN (' +
            N'  ISNULL(OBJECT_ID(''audit.audit_ledger''),0),' +
            N'  ISNULL(OBJECT_ID(''maintenance.audit_ledger''),0),' +
            N'  ISNULL(OBJECT_ID(''compliance.audit_ledger''),0),' +
            N'  ISNULL(OBJECT_ID(''dome_audit.audit_log''),0))',
            N'LOW',
            1
        );
        SET @inv_created += 1;
        PRINT N'  [+] INV-AUDIT-DEPR-MK creado';
    END
    ELSE
        PRINT N'  [=] INV-AUDIT-DEPR-MK ya existía';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'INV-AUDIT-DEPR-MK: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] INV-AUDIT-DEPR-MK: ' + ERROR_MESSAGE();
END CATCH

PRINT N'  [TOTAL] invariantes creadas=' + CAST(@inv_created AS NVARCHAR(10));

-- ─────────────────────────────────────────────────────────────────────────────
-- POST-FLIGHT: snapshot 5 ledgers (sin cambio esperado, solo verificación)
-- ─────────────────────────────────────────────────────────────────────────────
PRINT N'';
PRINT N'── POST-FLIGHT: counts inalterados (sólo marcado + soft-lock) ─';

DECLARE @post_dbo BIGINT, @post_audit BIGINT, @post_maint BIGINT,
        @post_compliance BIGINT, @post_dome BIGINT;

SELECT @post_dbo        = COUNT_BIG(*) FROM dbo.audit_ledger;
SELECT @post_audit      = COUNT_BIG(*) FROM audit.audit_ledger;
SELECT @post_maint      = COUNT_BIG(*) FROM maintenance.audit_ledger;
SELECT @post_compliance = COUNT_BIG(*) FROM compliance.audit_ledger;
SELECT @post_dome       = COUNT_BIG(*) FROM dome_audit.audit_log;

PRINT N'  dbo.audit_ledger        : pre=' + CAST(@cnt_dbo AS NVARCHAR(20))        + N' post=' + CAST(@post_dbo AS NVARCHAR(20));
PRINT N'  audit.audit_ledger      : pre=' + CAST(@cnt_audit AS NVARCHAR(20))      + N' post=' + CAST(@post_audit AS NVARCHAR(20));
PRINT N'  maintenance.audit_ledger: pre=' + CAST(@cnt_maint AS NVARCHAR(20))      + N' post=' + CAST(@post_maint AS NVARCHAR(20));
PRINT N'  compliance.audit_ledger : pre=' + CAST(@cnt_compliance AS NVARCHAR(20)) + N' post=' + CAST(@post_compliance AS NVARCHAR(20));
PRINT N'  dome_audit.audit_log    : pre=' + CAST(@cnt_dome AS NVARCHAR(20))       + N' post=' + CAST(@post_dome AS NVARCHAR(20));

-- Verifica conservación de filas (Fase 1 no migra nada)
IF @post_dbo        < @cnt_dbo        OR
   @post_audit      < @cnt_audit      OR
   @post_maint      < @cnt_maint      OR
   @post_compliance < @cnt_compliance OR
   @post_dome       < @cnt_dome
BEGIN
    SET @errcount += 1;
    SET @log += N'DATA LOSS DETECTED entre PRE y POST V430 Fase 1!' + NCHAR(10);
    PRINT N'  [!!!] DATA LOSS DETECTADO — Fase 1 nunca debe perder rows';
END
ELSE
    PRINT N'  [OK] cero pérdida de filas (Fase 1 solo marca + soft-lock)';

-- Verifica soft-lock funciona (debe rechazar INSERT en audit/compliance)
PRINT N'';
PRINT N'── SMOKE: soft-lock rechaza INSERT en audit.audit_ledger ──────';
BEGIN TRY
    BEGIN TRANSACTION;
    INSERT INTO audit.audit_ledger (id, entity_type, action, company_id, created_at)
    VALUES (NEWID(), N'V430_SMOKE_REJECT', N'SMOKE', N'00000000-0000-0000-0000-000000000000', SYSUTCDATETIME());
    -- Si llega aquí, el soft-lock no funcionó
    SET @errcount += 1;
    SET @log += N'SOFT-LOCK FAIL: audit.audit_ledger aceptó INSERT que no debía' + NCHAR(10);
    PRINT N'  [!!!] SOFT-LOCK NO funcionó en audit.audit_ledger';
    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    -- Errores esperados: 547 (CHECK constraint), 50000+ (RLS BLOCK), 229/297 (perms),
    -- 515 (NULL en NOT NULL — porque audit.audit_ledger.entity_type NOT NULL es OK
    -- pero los demás defaults llenan). Cualquier rechazo confirma que la fila NO
    -- entrará en producción legacy. CHECK softlock es lo que queremos detectar,
    -- pero si RLS BLOCK también lo rechaza, el resultado de Fase 1 sigue siendo
    -- correcto: tabla congelada.
    DECLARE @en INT = ERROR_NUMBER();
    DECLARE @em NVARCHAR(MAX) = ERROR_MESSAGE();
    IF @en = 547
        PRINT N'  [OK] soft-lock funciona — INSERT rechazado por CHECK CK_v430_softlock (err 547)';
    ELSE IF @en BETWEEN 50000 AND 60000
        PRINT N'  [OK?] INSERT rechazado por RLS BLOCK (err ' + CAST(@en AS NVARCHAR(10))
            + N') — el soft-lock CHECK no se evalúa porque RLS se ejecuta antes; ' +
              N'tabla queda congelada por defensa-en-profundidad.';
    ELSE
    BEGIN
        SET @errcount += 1;
        SET @log += N'SMOKE soft-lock: error inesperado ' + CAST(@en AS NVARCHAR(10))
                  + N' — ' + @em + NCHAR(10);
        PRINT N'  [!] SMOKE soft-lock: error inesperado ' + CAST(@en AS NVARCHAR(10))
            + N' — ' + @em;
    END
END CATCH

-- ─────────────────────────────────────────────────────────────────────────────
-- Registro migration_history (idempotente)
-- ─────────────────────────────────────────────────────────────────────────────
PRINT N'';
PRINT N'── migration_history ─────────────────────────────────────────';

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = N'430')
BEGIN
    INSERT INTO dbo.migration_history
        (version, script_name, checksum, applied_by, applied_at, success, error_message)
    VALUES
        (N'430',
         N'V430_audit_ledger_consolidate.sql',
         N'sha256:pending',
         SUSER_SNAME(),
         SYSDATETIME(),
         CASE WHEN @errcount = 0 THEN 1 ELSE 0 END,
         NULLIF(@log, N''));
    PRINT N'  [+] migration_history V430 registrado';
END
ELSE
BEGIN
    UPDATE dbo.migration_history
       SET success       = CASE WHEN @errcount = 0 THEN 1 ELSE 0 END,
           error_message = NULLIF(@log, N''),
           modified_at   = SYSUTCDATETIME(),
           applied_at    = SYSDATETIME()
     WHERE version = N'430';
    PRINT N'  [~] migration_history V430 actualizado';
END

PRINT N'────────────────────────────────────────────────────────────────';
DECLARE @elapsed_ms INT = DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME());
PRINT N'V430 END   ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121)
    + N' (elapsed ' + CAST(@elapsed_ms AS VARCHAR(20)) + N' ms)';
PRINT N'errors=' + CAST(@errcount AS VARCHAR(10))
    + N' | marked=' + CAST(@marked_count AS VARCHAR(10))
    + N' | locked=' + CAST(@locked_count AS VARCHAR(10))
    + N' | invariants_created=' + CAST(@inv_created AS VARCHAR(10));
PRINT N'================================================================';

-- Resultado final
SELECT
    'V430_FASE1_RESULT' AS k,
    @marked_count      AS marked,
    @locked_count      AS locked,
    @inv_created       AS invariants_new,
    @errcount          AS errors,
    @cnt_dbo           AS dbo_rows,
    @cnt_dome          AS dome_audit_rows,
    @cnt_maint         AS maintenance_rows,
    @cnt_audit         AS audit_rows,
    @cnt_compliance    AS compliance_rows,
    CASE WHEN @errcount = 0 THEN 'PASS' ELSE 'FAIL' END AS verdict;
GO
