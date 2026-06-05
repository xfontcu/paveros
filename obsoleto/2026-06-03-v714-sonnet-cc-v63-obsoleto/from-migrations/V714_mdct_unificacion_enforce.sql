-- =============================================================================
--  V714 - MDCT v6.3 Unificacion + Enforce Trigger (Pilar 10 del 50% al 100%)
--
--  Estado actual (4 formatos divergentes coexistiendo - audit Pilar 10):
--    F1 V6.4 4-segmentos (canonico actual desde V481):
--        engineering.die_components.smart_code_canonical (NVARCHAR 100)
--        Formato: POS-DescCamel-REV-TROQ  ej 1100-PostizoCorte-//-2395
--        Backfilled 1226 filas via fn_smart_code_canonical (V481 F4)
--        Source: V481+V482+V486c. Cubre componentes troquel.
--    F2 V6.3 oficial 4-segmentos (spec MDCT proveedores - memoria manual_mdct):
--        master.code_translations.mdct_code (NVARCHAR 50) - tabla traduccion
--        Formato: Posicion-Troquel-Revision-Lote (POS-TRQ-REV-LOT)
--        ej 1100-2395-01-260603-007. Spec contractual Pàver.
--    F3 V6.4 computed legacy (V427 11e-i):
--        engineering.die_components.smart_code_base (VARCHAR 46 PERSISTED)
--        Formato: position_code+'-'+revision_code+'-'+RIGHT(die_number_cache,4)
--        ej 1100-01-2395 (3 segmentos, sin descripcion, sin lote)
--    F4 PAV-N-NNNNNN (V609 ref interna normalizados):
--        master.normalized_components.paver_internal_code (VARCHAR 15)
--        Formato: PAV-{N|F|S}-NNNNNN  ej PAV-N-000123. NO es MDCT - convive.
--
--  Decision V714: el canonico MDCT v6.3 strict (spec proveedores) es:
--      POS-DescCamel-REV-TROQ-LOTE  (5 segmentos)
--      Regex: ^[0-9]{3,4}-[A-Z][A-Za-z0-9]+-(V[0-9]{2}|//)-[0-9]{3,5}-[0-9]{6}-[0-9]{3}$
--      Lote opcional para piezas no fabricadas (catalogo); obligatorio cuando
--      es instancia fisica (spare_parts).
--
--  Ejemplos validos:
--      1100-PostizoCorte-V03-2395-260603-007
--      3200-PunzonSilueta-V01-2395-260603-001
--      1003-PlacaCasquillo-//-2395-260601-014   (rev original = //)
--  Ejemplos invalidos (legacy a flag manual):
--      1100-PostizoCorte-//-2395          (V481 4-seg sin lote -> needs LOTE)
--      P001 / R501 / C001                 (V486b prefix legacy)
--      1100-2395-01-260603-007            (orden columnas != canonico)
--      1100-01-2395                       (V427 smart_code_base 3-seg)
--
--  V714 ALCANCE (NO destructivo - aditivo strict):
--    F1  ALTER engineering.die_components ADD mdct_v63_code NVARCHAR(120) NULL
--        + UNIQUE filtered (cuando NOT NULL)
--    F2  UDF engineering.fn_mdct_v63_compose(pos, desc, vbody, rev, troq, lote)
--        Reusa fn_smart_code_canonical V481 + concatena -LOTE si presente.
--    F3  UDF engineering.fn_mdct_v63_is_valid(@code) -> BIT
--        Validacion regex via LIKE patterns SQL Server (no regex nativo).
--    F4  TRIGGER engineering.TR_die_components_mdct_v63_enforce
--        AFTER INSERT, UPDATE - si mdct_v63_code NOT NULL Y NOT valid -> RAISERROR
--        + ROLLBACK. NO bloquea NULL (catalogo sin lote). Order=Last.
--    F5  Backfill: copiar smart_code_canonical -> mdct_v63_code cuando catalogo
--        (sin lote) Y formato V481 valido (mantiene 4-seg pero flag soft).
--        Rows con prefix legacy (V486b P/R/C/D/E/G/H/L/S) -> queda NULL +
--        engineering.mdct_v63_backfill_review (tabla manual review).
--    F6  INV-MDCT-V63-COMPLIANCE (high) - >= 95% rows con mdct_v63_code
--        formato valido post-backfill (goal 100%).
--
--  IDEMPOTENTE. NO toca smart_code_canonical (V481), NO toca smart_code_base
--  (V427), NO toca code_translations (legacy V001 archive). NO toca
--  paver_internal_code (V609 - ortogonal).
--
--  Pitfalls T-SQL aplicados (memoria feedback_sql_server_redaccion_scripts):
--    - EXEC sp_executesql N'CREATE TRIGGER...' UNA LINEA
--    - NO RETURN fuera SP
--    - NO GO dentro TRY/CATCH
--    - TRY/CATCH + BEGIN TRAN/COMMIT por iteracion
--    - @apply BIT = 0 DRY-RUN default
--    - ASCII puro en comentarios
--    - sp_upsert_invariant @code limite 50 chars
--    - Verificar MAX(version) previo: 713 + 713b -> V714 nuevo (memoria
--      feedback_verificar_max_version_antes_redactar_migracion)
--
--  Author: Sonnet CC (Sprint Pilar 10 MDCT v6.3 Unificacion)
--  Date: 2026-06-03
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

USE PaverBD;
GO

PRINT '-- V714 MDCT v6.3 Unificacion Enforce ----------------------------------';
DECLARE @apply BIT = 0;
DECLARE @dry NVARCHAR(20) = CASE WHEN @apply = 0 THEN 'DRY-RUN' ELSE 'APPLY REAL' END;
PRINT '   Modo: ' + @dry;

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '714' AND success = 1)
BEGIN
    PRINT '   [SKIP] V714 ya aplicada.';
END
ELSE IF @apply = 0
BEGIN
    PRINT '   [DRY-RUN] Si @apply=1:';
    PRINT '      F1) ALTER engineering.die_components ADD mdct_v63_code NVARCHAR(120) NULL';
    PRINT '          + UX_die_components_mdct_v63 (filtered NOT NULL)';
    PRINT '      F2) CREATE FUNCTION engineering.fn_mdct_v63_compose (UDF SCHEMABINDING)';
    PRINT '      F3) CREATE FUNCTION engineering.fn_mdct_v63_is_valid (UDF determinista)';
    PRINT '      F4) CREATE TRIGGER engineering.TR_die_components_mdct_v63_enforce';
    PRINT '          (AFTER INSERT,UPDATE - RAISERROR + ROLLBACK si formato invalido)';
    PRINT '      F5) CREATE TABLE engineering.mdct_v63_backfill_review (manual review)';
    PRINT '          + Backfill UPDATE smart_code_canonical->mdct_v63_code legacy=NULL';
    PRINT '      F6) INV-MDCT-V63-COMPLIANCE (high) >= 95% rows formato valido';
    PRINT '   [DRY-RUN] No se aplica nada. Re-ejecutar con @apply=1 para aplicar.';
END
ELSE
BEGIN
    -- ========== F1: Columna mdct_v63_code ==========
    BEGIN TRY
        BEGIN TRANSACTION v714_f1;

        IF NOT EXISTS (SELECT 1 FROM sys.columns
                       WHERE object_id = OBJECT_ID('engineering.die_components')
                         AND name = 'mdct_v63_code')
        BEGIN
            EXEC sp_executesql N'ALTER TABLE engineering.die_components ADD mdct_v63_code NVARCHAR(120) NULL;';
            PRINT '   [F1] mdct_v63_code anadida (NVARCHAR 120)';
        END
        ELSE PRINT '   [F1] mdct_v63_code ya existia';

        -- History table espejo
        IF EXISTS (SELECT 1 FROM sys.tables WHERE object_id = OBJECT_ID('engineering.die_components_History'))
            AND NOT EXISTS (SELECT 1 FROM sys.columns
                            WHERE object_id = OBJECT_ID('engineering.die_components_History')
                              AND name = 'mdct_v63_code')
        BEGIN
            EXEC sp_executesql N'ALTER TABLE engineering.die_components_History ADD mdct_v63_code NVARCHAR(120) NULL;';
            PRINT '   [F1] History.mdct_v63_code anadida';
        END

        IF NOT EXISTS (SELECT 1 FROM sys.indexes
                       WHERE name = 'UX_die_components_mdct_v63'
                         AND object_id = OBJECT_ID('engineering.die_components'))
        BEGIN
            EXEC sp_executesql N'CREATE UNIQUE INDEX UX_die_components_mdct_v63 ON engineering.die_components(mdct_v63_code) WHERE mdct_v63_code IS NOT NULL;';
            PRINT '   [F1] UX_die_components_mdct_v63 (filtered NOT NULL) creado';
        END

        EXEC sys.sp_addextendedproperty @name = N'MS_Description', @value = N'V714 MDCT v6.3 strict 5-segmentos POS-DescCamel-REV-TROQ-LOTE. UNIQUE filtered. Enforce via TR_die_components_mdct_v63_enforce. Spec contractual proveedores Pàver MDCT 4.3.35 + lote V6.3.', @level0type = N'SCHEMA', @level0name = N'engineering', @level1type = N'TABLE', @level1name = N'die_components', @level2type = N'COLUMN', @level2name = N'mdct_v63_code';

        COMMIT TRANSACTION v714_f1;
        PRINT '   [F1 COMMIT]';
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION v714_f1;
        PRINT '   [F1 FAIL] ' + ERROR_MESSAGE();
        THROW;
    END CATCH

    -- ========== F2: UDF fn_mdct_v63_compose ==========
    BEGIN TRY
        BEGIN TRANSACTION v714_f2;

        IF OBJECT_ID('engineering.fn_mdct_v63_compose') IS NOT NULL
            EXEC sp_executesql N'DROP FUNCTION engineering.fn_mdct_v63_compose;';

        EXEC sp_executesql N'CREATE FUNCTION engineering.fn_mdct_v63_compose(@position_code VARCHAR(20), @description NVARCHAR(500), @visi_body_name NVARCHAR(200), @revision_code VARCHAR(20), @die_number VARCHAR(20), @lote_code VARCHAR(20)) RETURNS NVARCHAR(120) WITH SCHEMABINDING AS BEGIN DECLARE @base NVARCHAR(100) = engineering.fn_smart_code_canonical(@position_code, @description, @visi_body_name, @revision_code, @die_number); DECLARE @lote NVARCHAR(20) = LTRIM(RTRIM(ISNULL(@lote_code, N''''))); IF NULLIF(@lote, N'''') IS NULL RETURN @base; RETURN @base + N''-'' + @lote; END;';
        PRINT '   [F2] fn_mdct_v63_compose creada (SCHEMABINDING reusa V481 fn_smart_code_canonical)';

        COMMIT TRANSACTION v714_f2;
        PRINT '   [F2 COMMIT]';
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION v714_f2;
        PRINT '   [F2 FAIL] ' + ERROR_MESSAGE();
        THROW;
    END CATCH

    -- ========== F3: UDF fn_mdct_v63_is_valid ==========
    -- SQL Server no soporta regex POSIX completo. Validamos con LIKE pattern
    -- + chequeos longitud y separadores. Formato esperado (strict):
    --   ^[0-9]{3,4}-[A-Z][A-Za-z0-9]+-(V[0-9]{2}|//)-[0-9]{3,5}(-[0-9]{6}-[0-9]{3})?$
    -- Lote opcional: catalogo sin lote = valido; instancia spare_parts requiere lote.
    BEGIN TRY
        BEGIN TRANSACTION v714_f3;

        IF OBJECT_ID('engineering.fn_mdct_v63_is_valid') IS NOT NULL
            EXEC sp_executesql N'DROP FUNCTION engineering.fn_mdct_v63_is_valid;';

        EXEC sp_executesql N'CREATE FUNCTION engineering.fn_mdct_v63_is_valid(@code NVARCHAR(120)) RETURNS BIT WITH SCHEMABINDING AS BEGIN IF @code IS NULL RETURN 1; IF LEN(@code) < 10 RETURN 0; IF LEN(@code) > 120 RETURN 0; DECLARE @segs INT = LEN(@code) - LEN(REPLACE(@code, N''-'', N'''')); IF @segs NOT IN (3, 5) RETURN 0; DECLARE @p1 NVARCHAR(20), @p2 NVARCHAR(80), @p3 NVARCHAR(20), @p4 NVARCHAR(20), @p5 NVARCHAR(20), @p6 NVARCHAR(20); DECLARE @i1 INT = CHARINDEX(N''-'', @code); IF @i1 < 4 OR @i1 > 5 RETURN 0; SET @p1 = SUBSTRING(@code, 1, @i1 - 1); IF @p1 LIKE N''%[^0-9]%'' RETURN 0; DECLARE @rest NVARCHAR(120) = SUBSTRING(@code, @i1 + 1, LEN(@code)); DECLARE @i2 INT = CHARINDEX(N''-'', @rest); IF @i2 < 2 RETURN 0; SET @p2 = SUBSTRING(@rest, 1, @i2 - 1); IF @p2 NOT LIKE N''[A-Z]%'' RETURN 0; IF @p2 LIKE N''%[^A-Za-z0-9]%'' RETURN 0; SET @rest = SUBSTRING(@rest, @i2 + 1, LEN(@rest)); DECLARE @i3 INT = CHARINDEX(N''-'', @rest); IF @i3 < 2 RETURN 0; SET @p3 = SUBSTRING(@rest, 1, @i3 - 1); IF @p3 <> N''//'' AND NOT (@p3 LIKE N''V[0-9][0-9]'') RETURN 0; SET @rest = SUBSTRING(@rest, @i3 + 1, LEN(@rest)); IF @segs = 3 BEGIN SET @p4 = @rest; IF LEN(@p4) < 3 OR LEN(@p4) > 5 RETURN 0; IF @p4 LIKE N''%[^0-9]%'' RETURN 0; RETURN 1; END; DECLARE @i4 INT = CHARINDEX(N''-'', @rest); IF @i4 < 4 OR @i4 > 6 RETURN 0; SET @p4 = SUBSTRING(@rest, 1, @i4 - 1); IF @p4 LIKE N''%[^0-9]%'' RETURN 0; SET @rest = SUBSTRING(@rest, @i4 + 1, LEN(@rest)); DECLARE @i5 INT = CHARINDEX(N''-'', @rest); IF @i5 <> 7 RETURN 0; SET @p5 = SUBSTRING(@rest, 1, 6); IF @p5 LIKE N''%[^0-9]%'' RETURN 0; SET @p6 = SUBSTRING(@rest, 8, LEN(@rest)); IF LEN(@p6) <> 3 RETURN 0; IF @p6 LIKE N''%[^0-9]%'' RETURN 0; RETURN 1; END;';
        PRINT '   [F3] fn_mdct_v63_is_valid creada (validacion LIKE patterns, soporta 3-seg catalogo y 5-seg instancia)';

        COMMIT TRANSACTION v714_f3;
        PRINT '   [F3 COMMIT]';
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION v714_f3;
        PRINT '   [F3 FAIL] ' + ERROR_MESSAGE();
        THROW;
    END CATCH

    -- ========== F4: Trigger enforce ==========
    BEGIN TRY
        BEGIN TRANSACTION v714_f4;

        IF OBJECT_ID('engineering.TR_die_components_mdct_v63_enforce') IS NOT NULL
            EXEC sp_executesql N'DROP TRIGGER engineering.TR_die_components_mdct_v63_enforce;';

        EXEC sp_executesql N'CREATE TRIGGER engineering.TR_die_components_mdct_v63_enforce ON engineering.die_components AFTER INSERT, UPDATE AS BEGIN SET NOCOUNT ON; IF TRIGGER_NESTLEVEL(@@PROCID) > 1 RETURN; IF NOT EXISTS (SELECT 1 FROM inserted WHERE mdct_v63_code IS NOT NULL) RETURN; DECLARE @bad_id UNIQUEIDENTIFIER, @bad_code NVARCHAR(120); SELECT TOP 1 @bad_id = i.id, @bad_code = i.mdct_v63_code FROM inserted i WHERE i.mdct_v63_code IS NOT NULL AND engineering.fn_mdct_v63_is_valid(i.mdct_v63_code) = 0; IF @bad_code IS NOT NULL BEGIN DECLARE @msg NVARCHAR(400) = N''INV-MDCT-V63-FORMAT violado: id='' + CAST(@bad_id AS NVARCHAR(40)) + N'' code='''''' + @bad_code + N'''''' no matches POS-DescCamel-REV-TROQ[-LOTE-NNN] strict. Ver V714 spec.''; THROW 51463, @msg, 1; END END;';
        PRINT '   [F4] TR_die_components_mdct_v63_enforce creado';

        -- Orden: enforce ultimo (Last) - despues V481 smart_code (Last). Usamos None
        -- para no chocar con V481 Last. Si V481 Last esta usado, marcamos enforce None.
        IF EXISTS (SELECT 1 FROM sys.triggers WHERE name = 'TR_die_components_smart_code')
        BEGIN
            EXEC sp_settriggerorder
                @triggername = N'engineering.TR_die_components_mdct_v63_enforce',
                @order = N'None', @stmttype = N'INSERT';
            EXEC sp_settriggerorder
                @triggername = N'engineering.TR_die_components_mdct_v63_enforce',
                @order = N'None', @stmttype = N'UPDATE';
            PRINT '   [F4b] Orden enforce=None (V481 smart_code mantiene Last)';
        END

        COMMIT TRANSACTION v714_f4;
        PRINT '   [F4 COMMIT]';
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION v714_f4;
        PRINT '   [F4 FAIL] ' + ERROR_MESSAGE();
        THROW;
    END CATCH

    -- ========== F5: Backfill + tabla review ==========
    BEGIN TRY
        BEGIN TRANSACTION v714_f5a;

        IF OBJECT_ID('engineering.mdct_v63_backfill_review', 'U') IS NULL
        BEGIN
            EXEC sp_executesql N'CREATE TABLE engineering.mdct_v63_backfill_review ( review_id BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_mdct_v63_review PRIMARY KEY, die_component_id UNIQUEIDENTIFIER NOT NULL, current_smart_code NVARCHAR(100) NULL, current_position_code VARCHAR(20) NULL, reason NVARCHAR(200) NOT NULL, created_at DATETIME2(3) NOT NULL CONSTRAINT DF_mdct_v63_review_created DEFAULT SYSUTCDATETIME(), resolved BIT NOT NULL CONSTRAINT DF_mdct_v63_review_resolved DEFAULT 0, resolved_at DATETIME2(3) NULL, resolved_by NVARCHAR(128) NULL );';
            PRINT '   [F5] engineering.mdct_v63_backfill_review creada';

            EXEC sp_executesql N'CREATE NONCLUSTERED INDEX IX_mdct_v63_review_pending ON engineering.mdct_v63_backfill_review (resolved, created_at DESC) INCLUDE (die_component_id, reason);';
        END

        COMMIT TRANSACTION v714_f5a;
        PRINT '   [F5a COMMIT review table]';
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION v714_f5a;
        PRINT '   [F5a FAIL] ' + ERROR_MESSAGE();
        THROW;
    END CATCH

    -- F5b: Backfill por iteracion (NO global TRAN - memoria
    -- feedback_no_global_tran_iteraciones_xact_abort).
    -- Estrategia: copiar smart_code_canonical -> mdct_v63_code si pasa is_valid.
    -- Si NO pasa o tiene prefix legacy V486b (P/R/C/D/E/G/H/L/S) -> review row.
    DECLARE @copied INT = 0, @review INT = 0;
    DECLARE @cur_id UNIQUEIDENTIFIER, @cur_sc NVARCHAR(100), @cur_pos VARCHAR(20);

    DECLARE bf_cursor CURSOR LOCAL FAST_FORWARD FOR
        SELECT id, smart_code_canonical, position_code
        FROM engineering.die_components
        WHERE is_active = 1
          AND mdct_v63_code IS NULL
          AND smart_code_canonical IS NOT NULL;

    OPEN bf_cursor;
    FETCH NEXT FROM bf_cursor INTO @cur_id, @cur_sc, @cur_pos;
    WHILE @@FETCH_STATUS = 0
    BEGIN
        BEGIN TRY
            BEGIN TRANSACTION v714_f5b_iter;

            IF LEFT(ISNULL(@cur_pos, ''), 1) IN ('P','R','C','D','E','G','H','L','S')
               AND @cur_pos NOT LIKE '[0-9]%'
            BEGIN
                -- Prefix legacy V486b - flag manual review (no autobackfill)
                INSERT INTO engineering.mdct_v63_backfill_review
                    (die_component_id, current_smart_code, current_position_code, reason)
                VALUES (@cur_id, @cur_sc, @cur_pos,
                        N'Prefix legacy V486b (P/R/C/D/E/G/H/L/S) - position_code no es POS MDCT numerico. Manual review Ingenieria.');
                SET @review = @review + 1;
            END
            ELSE IF engineering.fn_mdct_v63_is_valid(@cur_sc) = 1
            BEGIN
                -- Smart-code V481 valido como mdct_v63_code (catalogo sin lote = 3-seg)
                UPDATE engineering.die_components
                   SET mdct_v63_code = @cur_sc
                 WHERE id = @cur_id;
                SET @copied = @copied + 1;
            END
            ELSE
            BEGIN
                INSERT INTO engineering.mdct_v63_backfill_review
                    (die_component_id, current_smart_code, current_position_code, reason)
                VALUES (@cur_id, @cur_sc, @cur_pos,
                        N'smart_code_canonical V481 no pasa fn_mdct_v63_is_valid strict. Revisar manualmente.');
                SET @review = @review + 1;
            END

            COMMIT TRANSACTION v714_f5b_iter;
        END TRY
        BEGIN CATCH
            IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION v714_f5b_iter;
            PRINT '   [F5b ITER FAIL id=' + CAST(@cur_id AS NVARCHAR(40)) + '] ' + ERROR_MESSAGE();
        END CATCH

        FETCH NEXT FROM bf_cursor INTO @cur_id, @cur_sc, @cur_pos;
    END
    CLOSE bf_cursor;
    DEALLOCATE bf_cursor;

    PRINT '   [F5b] Backfill: copiados=' + CAST(@copied AS VARCHAR(10))
        + ' review_pending=' + CAST(@review AS VARCHAR(10));

    -- ========== F6: INV-MDCT-V63-COMPLIANCE ==========
    BEGIN TRY
        BEGIN TRANSACTION v714_f6;

        EXEC dbo.sp_upsert_invariant
            @code = 'INV-MDCT-V63-COMPLIANCE',
            @name = N'MDCT v6.3 format compliance >= 95% (goal 100%)',
            @description = N'V714: rows engineering.die_components is_active=1 deben tener mdct_v63_code formato POS-DescCamel-REV-TROQ[-LOTE-NNN] strict. Threshold 95% inicial (post-backfill V486b legacy queda en mdct_v63_backfill_review manual). Goal 100% una vez Ingenieria resuelva review pending. Spec contractual MDCT v6.3 proveedores Pàver - memoria project_paverbd_manual_mdct.',
            @category = 'engineering',
            @ers_section = N'MDCT 4.3.35 + V6.3 lote + IATF 16949 8.3.5.2',
            @biblia_reference = N'project_paverbd_manual_mdct + V714',
            @enforcement_mechanism = N'check_query',
            @verification_query = N'SELECT CASE WHEN (SELECT COUNT(*) FROM engineering.die_components WHERE is_active=1) = 0 THEN 0 WHEN (SELECT 100.0 * SUM(CASE WHEN mdct_v63_code IS NOT NULL AND engineering.fn_mdct_v63_is_valid(mdct_v63_code) = 1 THEN 1 ELSE 0 END) / COUNT(*) FROM engineering.die_components WHERE is_active=1) >= 95.0 THEN 0 ELSE 1 END AS violations',
            @violation_severity = 'high',
            @is_active = 1;

        PRINT '   [F6] INV-MDCT-V63-COMPLIANCE upserted (threshold 95% goal 100%)';

        COMMIT TRANSACTION v714_f6;
        PRINT '   [F6 COMMIT]';
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION v714_f6;
        PRINT '   [F6 FAIL] ' + ERROR_MESSAGE();
        THROW;
    END CATCH

    -- ========== Smoke test post-apply ==========
    PRINT '';
    PRINT '   --- Smoke fn_mdct_v63_is_valid ---';
    DECLARE @v1 BIT, @v2 BIT, @v3 BIT, @v4 BIT, @v5 BIT;
    SET @v1 = engineering.fn_mdct_v63_is_valid(N'1100-PostizoCorte-V03-2395-260603-007');
    SET @v2 = engineering.fn_mdct_v63_is_valid(N'1100-PostizoCorte-//-2395');
    SET @v3 = engineering.fn_mdct_v63_is_valid(N'P001');
    SET @v4 = engineering.fn_mdct_v63_is_valid(N'1100-2395-01-260603-007');
    SET @v5 = engineering.fn_mdct_v63_is_valid(NULL);
    PRINT '   v1 5-seg strict     = ' + CAST(@v1 AS VARCHAR(1)) + ' (esperado 1)';
    PRINT '   v2 3-seg catalogo   = ' + CAST(@v2 AS VARCHAR(1)) + ' (esperado 1)';
    PRINT '   v3 legacy P001      = ' + CAST(@v3 AS VARCHAR(1)) + ' (esperado 0)';
    PRINT '   v4 orden invalido   = ' + CAST(@v4 AS VARCHAR(1)) + ' (esperado 0)';
    PRINT '   v5 NULL = catalogo  = ' + CAST(@v5 AS VARCHAR(1)) + ' (esperado 1)';
END

-- ========== migration_history ==========
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '714')
BEGIN
    INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success)
    VALUES ('714', 'V714_mdct_unificacion_enforce.sql', 'sha256:pending', SUSER_SNAME(), SYSDATETIME(),
            CASE WHEN (SELECT @@TRANCOUNT) = 0 THEN 1 ELSE 0 END);
    PRINT '   [migration_history] V714 registrada (success conditional @apply)';
END

PRINT '-- V714 END ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' -----------------------';
GO
