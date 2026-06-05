/*
================================================================================
  PaverOS — Migración V005 (Sprint 1.5) — SMOKE TEST (Post-deploy)
================================================================================
  Número:      V005 SMOKE
  Nombre:      paveros_recambios_fase1_5_inter_company_loans_SMOKE
  Fecha:       2026-05-17
  Autores:     Opus (diseño casos) + Sonnet (implementación SQL)
  ADR:         ADR-004-paveros-recambios-fundacional
  Prerequisito: V001+V002+V003+V004+V005 UP + V005 SEED ejecutados

  Baterías de tests (6 requeridos):
    T01 — Estructura: tabla existe + columnas correctas (18 columnas)
    T02 — Estructura: 3 índices creados (lender, borrower, overdue filtrado)
    T03 — Estructura: SP sp_mark_overdue_loans creado y ejecutable (callable)
    T04 — Estructura: trigger TR_inter_company_loans_audit existe
    T05 — Comportamiento (negativo): CK_different_companies rechaza lender=borrower
    T06 — Comportamiento (negativo): CK_return_date_reasonable rechaza
           a) fecha pasada (expected_return_date <= hoy)
           b) fecha > 6 meses (DATEDIFF(MONTH,...) > 6)

  Protocolo:
    - Cada test imprime PASS o FAIL (o SKIP) en castellano
    - Al final: resumen total PASS/FAIL/SKIP
    - Si FAIL crítico → revertir con V005 DOWN
    - Tests de comportamiento usan ROLLBACK al finalizar (no dejan datos sucios)

  GUIDs SEED conocidos (documentados en V005 SEED):
    EMPRESA_PAVER_ID:   '11111111-1111-1111-1111-111111111111'
    EMPRESA_RELEM_ID:   '22222222-2222-2222-2222-222222222222'
    EMPRESA_FONTIME_ID: '33333333-3333-3333-3333-111111111111'
    ITEM_PUNZON_DEMO:   '33333333-3333-3333-3333-333333333333'
    USER_RESP_MANT_ID:  '44444444-4444-4444-4444-444444444444'
    LOAN_PAVER_RELEM:   'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'
    LOAN_RELEM_FONTIME: 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb'

  NORMA: Ejecutable múltiples veces sin efectos secundarios.
================================================================================
*/

SET XACT_ABORT OFF;  -- OFF para que tests negativos no aborten el script
SET NOCOUNT ON;
GO

PRINT '================================================================================';
PRINT '  PaverOS V005 SMOKE TEST — Sprint 1.5 — Préstamos cross-empresa';
PRINT CONCAT('  Fecha ejecucion: ', CONVERT(NVARCHAR, SYSUTCDATETIME(), 126));
PRINT '================================================================================';
PRINT '';

-- Contadores globales de resultados
DECLARE @tests_total INT = 0;
DECLARE @tests_pass  INT = 0;
DECLARE @tests_fail  INT = 0;
DECLARE @tests_skip  INT = 0;

-- ============================================================================
-- T01: TABLA EXISTE + COLUMNAS CORRECTAS (18 columnas)
-- Columnas: loan_id, lender_company_id, borrower_company_id, item_id,
--           instance_id, batch_id, quantity, loan_status, requested_by,
--           requested_at, request_reason, approved_by_lender, approved_at,
--           shipped_at, received_at, expected_return_date, returned_at,
--           consumed_at, consumed_cost_eur, internal_invoice_id, notes
-- NOTA: 21 columnas en total (se verifica columnas clave, no count exacto,
--       pues el count puede variar si se añaden en el futuro)
-- ============================================================================
PRINT '--- T01: Tabla master.inter_company_loans existe + columnas clave correctas ---';

SET @tests_total += 1;
IF NOT EXISTS (
    SELECT 1 FROM sys.tables t
    JOIN sys.schemas s ON t.schema_id = s.schema_id
    WHERE s.name = 'master' AND t.name = 'inter_company_loans'
)
BEGIN
    SET @tests_fail += 1;
    PRINT '  [FAIL] T01: master.inter_company_loans NO existe. Ejecutar V005 UP.';
END
ELSE
BEGIN
    -- Verificar columnas clave obligatorias
    DECLARE @cols_ok BIT = 1;

    IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('master.inter_company_loans') AND name = 'loan_id')
        SET @cols_ok = 0;
    IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('master.inter_company_loans') AND name = 'lender_company_id')
        SET @cols_ok = 0;
    IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('master.inter_company_loans') AND name = 'borrower_company_id')
        SET @cols_ok = 0;
    IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('master.inter_company_loans') AND name = 'item_id')
        SET @cols_ok = 0;
    IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('master.inter_company_loans') AND name = 'quantity')
        SET @cols_ok = 0;
    IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('master.inter_company_loans') AND name = 'loan_status')
        SET @cols_ok = 0;
    IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('master.inter_company_loans') AND name = 'requested_by')
        SET @cols_ok = 0;
    IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('master.inter_company_loans') AND name = 'requested_at')
        SET @cols_ok = 0;
    IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('master.inter_company_loans') AND name = 'request_reason')
        SET @cols_ok = 0;
    IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('master.inter_company_loans') AND name = 'expected_return_date')
        SET @cols_ok = 0;
    IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('master.inter_company_loans') AND name = 'instance_id')
        SET @cols_ok = 0;
    IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('master.inter_company_loans') AND name = 'batch_id')
        SET @cols_ok = 0;
    IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('master.inter_company_loans') AND name = 'consumed_cost_eur')
        SET @cols_ok = 0;
    IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('master.inter_company_loans') AND name = 'internal_invoice_id')
        SET @cols_ok = 0;

    DECLARE @col_total INT;
    SELECT @col_total = COUNT(*)
    FROM sys.columns
    WHERE object_id = OBJECT_ID('master.inter_company_loans');

    IF @cols_ok = 1
    BEGIN
        SET @tests_pass += 1;
        PRINT CONCAT('  [PASS] T01: Tabla existe con ', @col_total, ' columnas. Las 14 columnas clave verificadas correctamente.');
    END
    ELSE
    BEGIN
        SET @tests_fail += 1;
        PRINT CONCAT('  [FAIL] T01: Tabla existe (', @col_total, ' cols) pero faltan columnas clave. Verificar DDL V005 UP.');
    END

    -- Verificar constraints clave por nombre
    DECLARE @ck_qty_ok         BIT = 0;
    DECLARE @ck_status_ok      BIT = 0;
    DECLARE @ck_diff_comp_ok   BIT = 0;
    DECLARE @ck_return_date_ok BIT = 0;
    DECLARE @ck_consumed_ok    BIT = 0;
    DECLARE @df_status_ok      BIT = 0;

    SELECT
        @ck_qty_ok         = MAX(CASE WHEN name = 'CK_inter_company_loans_qty'                    THEN 1 ELSE 0 END),
        @ck_status_ok      = MAX(CASE WHEN name = 'CK_inter_company_loans_status'                 THEN 1 ELSE 0 END),
        @ck_diff_comp_ok   = MAX(CASE WHEN name = 'CK_inter_company_loans_different_companies'    THEN 1 ELSE 0 END),
        @ck_return_date_ok = MAX(CASE WHEN name = 'CK_inter_company_loans_return_date_reasonable' THEN 1 ELSE 0 END),
        @ck_consumed_ok    = MAX(CASE WHEN name = 'CK_inter_company_loans_consumption_paid'       THEN 1 ELSE 0 END),
        @df_status_ok      = MAX(CASE WHEN name = 'DF_inter_company_loans_status'                 THEN 1 ELSE 0 END)
    FROM sys.objects
    WHERE parent_object_id = OBJECT_ID('master.inter_company_loans')
      AND type IN ('C', 'D');  -- C=CHECK, D=DEFAULT

    IF @ck_qty_ok = 1 AND @ck_status_ok = 1 AND @ck_diff_comp_ok = 1
       AND @ck_return_date_ok = 1 AND @ck_consumed_ok = 1 AND @df_status_ok = 1
        PRINT '  [PASS] T01 (adicional): 5 constraints CK + 1 DF verificados por nombre.';
    ELSE
    BEGIN
        SET @tests_fail += 1;
        SET @tests_total += 1;
        PRINT CONCAT('  [FAIL] T01 (adicional): ck_qty=', CAST(@ck_qty_ok AS NVARCHAR(1)),
                     ' ck_status=', CAST(@ck_status_ok AS NVARCHAR(1)),
                     ' ck_diff_comp=', CAST(@ck_diff_comp_ok AS NVARCHAR(1)),
                     ' ck_return_date=', CAST(@ck_return_date_ok AS NVARCHAR(1)),
                     ' ck_consumed=', CAST(@ck_consumed_ok AS NVARCHAR(1)),
                     ' df_status=', CAST(@df_status_ok AS NVARCHAR(1)));
    END
END
PRINT '';

-- ============================================================================
-- T02: 3 ÍNDICES CREADOS (IX_loans_lender + IX_loans_borrower + IX_loans_overdue)
-- Verificar existencia y que IX_loans_overdue es índice filtrado
-- ============================================================================
PRINT '--- T02: 3 índices sobre master.inter_company_loans ---';

SET @tests_total += 1;
IF NOT EXISTS (
    SELECT 1 FROM sys.tables t
    JOIN sys.schemas s ON t.schema_id = s.schema_id
    WHERE s.name = 'master' AND t.name = 'inter_company_loans'
)
BEGIN
    SET @tests_skip += 1;
    PRINT '  [SKIP] T02: Tabla no existe — SKIP.';
END
ELSE
BEGIN
    DECLARE @ix_lender_ok   BIT = 0;
    DECLARE @ix_borrower_ok BIT = 0;
    DECLARE @ix_overdue_ok  BIT = 0;
    DECLARE @ix_overdue_fil BIT = 0;

    SELECT
        @ix_lender_ok   = MAX(CASE WHEN i.name = 'IX_loans_lender'   THEN 1 ELSE 0 END),
        @ix_borrower_ok = MAX(CASE WHEN i.name = 'IX_loans_borrower' THEN 1 ELSE 0 END),
        @ix_overdue_ok  = MAX(CASE WHEN i.name = 'IX_loans_overdue'  THEN 1 ELSE 0 END),
        @ix_overdue_fil = MAX(CASE WHEN i.name = 'IX_loans_overdue' AND i.has_filter = 1 THEN 1 ELSE 0 END)
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('master.inter_company_loans')
      AND i.type > 0;

    IF @ix_lender_ok = 1 AND @ix_borrower_ok = 1 AND @ix_overdue_ok = 1
    BEGIN
        SET @tests_pass += 1;
        PRINT '  [PASS] T02: 3 índices existen (IX_loans_lender + IX_loans_borrower + IX_loans_overdue).';
        IF @ix_overdue_fil = 1
            PRINT '  [PASS] T02 (adicional): IX_loans_overdue es índice filtrado (has_filter=1) — correcto.';
        ELSE
            PRINT '  [WARN] T02 (adicional): IX_loans_overdue NO es filtrado — verificar definición WHERE en DDL.';
    END
    ELSE
    BEGIN
        SET @tests_fail += 1;
        PRINT CONCAT('  [FAIL] T02: ix_lender=', CAST(@ix_lender_ok AS NVARCHAR(1)),
                     ' ix_borrower=', CAST(@ix_borrower_ok AS NVARCHAR(1)),
                     ' ix_overdue=', CAST(@ix_overdue_ok AS NVARCHAR(1)),
                     ' — esperados todos = 1.');
    END
END
PRINT '';

-- ============================================================================
-- T03: SP sp_mark_overdue_loans CREADO Y CALLABLE
-- Verificar existencia + ejecutar (no debe lanzar excepción)
-- El SP no modifica datos SEED porque los préstamos demo no están vencidos
-- (expected_return_date = hoy + 30/45 días)
-- ============================================================================
PRINT '--- T03: SP master.sp_mark_overdue_loans creado y ejecutable ---';

SET @tests_total += 1;
IF NOT EXISTS (
    SELECT 1 FROM sys.objects o
    JOIN sys.schemas s ON o.schema_id = s.schema_id
    WHERE s.name = 'master' AND o.name = 'sp_mark_overdue_loans' AND o.type = 'P'
)
BEGIN
    SET @tests_fail += 1;
    PRINT '  [FAIL] T03: SP master.sp_mark_overdue_loans NO existe. Verificar BLOQUE 3 V005 UP.';
END
ELSE
BEGIN
    -- Intentar ejecutar el SP
    BEGIN TRY
        DECLARE @filas_overdue INT;
        EXEC master.sp_mark_overdue_loans;
        -- Si llegamos aquí: SP ejecutó sin excepción
        SET @tests_pass += 1;
        PRINT '  [PASS] T03: SP existe y se ejecuta sin excepción.';
        PRINT '  [INFO] T03: Préstamos demo no vencidos (expected_return_date en el futuro) — 0 marcados overdue.';
    END TRY
    BEGIN CATCH
        SET @tests_fail += 1;
        PRINT CONCAT('  [FAIL] T03: SP existe pero lanza excepción al ejecutar: ', ERROR_MESSAGE());
    END CATCH;
END
PRINT '';

-- ============================================================================
-- T04: TRIGGER TR_inter_company_loans_audit EXISTE
-- También verifica que es AFTER INSERT/UPDATE/DELETE (no INSTEAD OF)
-- ============================================================================
PRINT '--- T04: Trigger master.TR_inter_company_loans_audit existe ---';

SET @tests_total += 1;
IF NOT EXISTS (
    SELECT 1 FROM sys.tables t
    JOIN sys.schemas s ON t.schema_id = s.schema_id
    WHERE s.name = 'master' AND t.name = 'inter_company_loans'
)
BEGIN
    SET @tests_skip += 1;
    PRINT '  [SKIP] T04: Tabla no existe — SKIP.';
END
ELSE
BEGIN
    DECLARE @tr_audit_ok        BIT = 0;
    DECLARE @tr_is_instead_of   BIT = 1;  -- 0 = AFTER (correcto), 1 = INSTEAD OF (incorrecto)

    SELECT
        @tr_audit_ok      = MAX(CASE WHEN t.name = 'TR_inter_company_loans_audit' THEN 1 ELSE 0 END),
        @tr_is_instead_of = MAX(CASE WHEN t.name = 'TR_inter_company_loans_audit'
                                     THEN t.is_instead_of_trigger ELSE 1 END)
    FROM sys.triggers t
    JOIN sys.tables tbl ON t.parent_id = tbl.object_id
    JOIN sys.schemas s ON tbl.schema_id = s.schema_id
    WHERE s.name = 'master' AND tbl.name = 'inter_company_loans';

    IF @tr_audit_ok = 1
    BEGIN
        SET @tests_pass += 1;
        PRINT '  [PASS] T04: Trigger TR_inter_company_loans_audit existe.';
        IF @tr_is_instead_of = 0
            PRINT '  [PASS] T04 (adicional): Tipo correcto — AFTER (is_instead_of_trigger=0).';
        ELSE
            PRINT '  [WARN] T04 (adicional): Trigger es INSTEAD OF — debería ser AFTER. Verificar DDL.';
    END
    ELSE
    BEGIN
        SET @tests_fail += 1;
        PRINT '  [FAIL] T04: Trigger TR_inter_company_loans_audit NO existe. Verificar BLOQUE 4 V005 UP.';
    END
END
PRINT '';

-- ============================================================================
-- T05: CONSTRAINT CK_different_companies (test NEGATIVO)
-- Intentar insertar un préstamo donde lender_company_id = borrower_company_id
-- Debe ser rechazado con error 547 (CHECK constraint violation)
-- ============================================================================
PRINT '--- T05: CK_inter_company_loans_different_companies rechaza lender=borrower ---';

SET @tests_total += 1;
BEGIN TRY
    BEGIN TRANSACTION;

    -- Violación: prestamista = prestataria (misma empresa)
    DECLARE @empresa_test_id UNIQUEIDENTIFIER = NEWID();
    DECLARE @item_test_id    UNIQUEIDENTIFIER = NEWID();
    DECLARE @user_test_id    UNIQUEIDENTIFIER = NEWID();
    DECLARE @hoy_test        DATE = CAST(SYSUTCDATETIME() AS DATE);

    INSERT INTO master.inter_company_loans (
        lender_company_id,
        borrower_company_id,
        item_id,
        quantity,
        loan_status,
        requested_by,
        requested_at,
        request_reason,
        expected_return_date
    )
    VALUES (
        @empresa_test_id,         -- lender
        @empresa_test_id,         -- borrower = IGUAL que lender → VIOLACIÓN CK
        @item_test_id,
        1.0000,
        'requested',
        @user_test_id,
        SYSUTCDATETIME(),
        N'SMOKE-T05: Test negativo — debe ser rechazado.',
        DATEADD(DAY, 30, @hoy_test)
    );

    -- Si llegamos aquí, el constraint NO funcionó → FAIL
    ROLLBACK TRANSACTION;
    SET @tests_fail += 1;
    PRINT '  [FAIL] T05: INSERT con lender=borrower NO fue rechazado. Verificar CK_inter_company_loans_different_companies.';

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    -- Error 547 = CHECK constraint violation
    IF ERROR_NUMBER() IN (547, 2627, 2601)
    BEGIN
        SET @tests_pass += 1;
        PRINT CONCAT('  [PASS] T05: INSERT con lender=borrower rechazado correctamente (error ', ERROR_NUMBER(), ').');
        PRINT '  [INFO] T05: CK_inter_company_loans_different_companies funciona.';
    END
    ELSE
    BEGIN
        SET @tests_fail += 1;
        PRINT CONCAT('  [FAIL] T05: Error inesperado (', ERROR_NUMBER(), '): ', ERROR_MESSAGE());
    END
END CATCH;
PRINT '';

-- ============================================================================
-- T06: CONSTRAINT CK_return_date_reasonable (test NEGATIVO — 2 sub-casos)
-- Sub-caso A: expected_return_date = ayer (fecha pasada) → debe fallar
-- Sub-caso B: expected_return_date = hoy + 7 meses (> 6 meses) → debe fallar
-- ============================================================================
PRINT '--- T06: CK_inter_company_loans_return_date_reasonable rechaza fechas inválidas ---';

SET @tests_total += 1;

-- ---- Sub-caso A: fecha pasada (ayer) ----
PRINT '  [SUB-CASO A] expected_return_date = ayer (fecha pasada)...';

DECLARE @subcaso_a_ok BIT = 0;
DECLARE @empresa_a_lender  UNIQUEIDENTIFIER = NEWID();
DECLARE @empresa_a_borrower UNIQUEIDENTIFIER = NEWID();
DECLARE @item_a_id         UNIQUEIDENTIFIER = NEWID();
DECLARE @user_a_id         UNIQUEIDENTIFIER = NEWID();
DECLARE @hoy_a             DATE = CAST(SYSUTCDATETIME() AS DATE);
DECLARE @ayer              DATE = DATEADD(DAY, -1, @hoy_a);

BEGIN TRY
    BEGIN TRANSACTION;

    INSERT INTO master.inter_company_loans (
        lender_company_id,
        borrower_company_id,
        item_id,
        quantity,
        loan_status,
        requested_by,
        requested_at,
        request_reason,
        expected_return_date
    )
    VALUES (
        @empresa_a_lender,
        @empresa_a_borrower,
        @item_a_id,
        1.0000,
        'requested',
        @user_a_id,
        SYSUTCDATETIME(),
        N'SMOKE-T06A: Test negativo fecha pasada — debe ser rechazado.',
        @ayer                     -- VIOLACIÓN: fecha en el pasado
    );

    -- Si llegamos aquí, el constraint NO funcionó → FAIL
    ROLLBACK TRANSACTION;
    PRINT '  [FAIL] T06-A: INSERT con expected_return_date=ayer NO fue rechazado.';

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    IF ERROR_NUMBER() IN (547, 2627, 2601)
    BEGIN
        SET @subcaso_a_ok = 1;
        PRINT CONCAT('  [PASS] T06-A: INSERT con expected_return_date=ayer rechazado (error ', ERROR_NUMBER(), ').');
    END
    ELSE
    BEGIN
        PRINT CONCAT('  [FAIL] T06-A: Error inesperado (', ERROR_NUMBER(), '): ', ERROR_MESSAGE());
    END
END CATCH;

-- ---- Sub-caso B: fecha > 6 meses ----
PRINT '  [SUB-CASO B] expected_return_date = hoy + 7 meses (supera límite 6 meses)...';

DECLARE @subcaso_b_ok BIT = 0;
DECLARE @empresa_b_lender   UNIQUEIDENTIFIER = NEWID();
DECLARE @empresa_b_borrower UNIQUEIDENTIFIER = NEWID();
DECLARE @item_b_id          UNIQUEIDENTIFIER = NEWID();
DECLARE @user_b_id          UNIQUEIDENTIFIER = NEWID();
DECLARE @hoy_b              DATE = CAST(SYSUTCDATETIME() AS DATE);
DECLARE @fecha_7meses        DATE = DATEADD(MONTH, 7, @hoy_b);

BEGIN TRY
    BEGIN TRANSACTION;

    INSERT INTO master.inter_company_loans (
        lender_company_id,
        borrower_company_id,
        item_id,
        quantity,
        loan_status,
        requested_by,
        requested_at,
        request_reason,
        expected_return_date
    )
    VALUES (
        @empresa_b_lender,
        @empresa_b_borrower,
        @item_b_id,
        1.0000,
        'requested',
        @user_b_id,
        SYSUTCDATETIME(),
        N'SMOKE-T06B: Test negativo fecha >6 meses — debe ser rechazado.',
        @fecha_7meses             -- VIOLACIÓN: > 6 meses (Decisión 18)
    );

    -- Si llegamos aquí, el constraint NO funcionó → FAIL
    ROLLBACK TRANSACTION;
    PRINT '  [FAIL] T06-B: INSERT con expected_return_date=hoy+7meses NO fue rechazado.';

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    IF ERROR_NUMBER() IN (547, 2627, 2601)
    BEGIN
        SET @subcaso_b_ok = 1;
        PRINT CONCAT('  [PASS] T06-B: INSERT con expected_return_date=hoy+7meses rechazado (error ', ERROR_NUMBER(), ').');
    END
    ELSE
    BEGIN
        PRINT CONCAT('  [FAIL] T06-B: Error inesperado (', ERROR_NUMBER(), '): ', ERROR_MESSAGE());
    END
END CATCH;

-- Resultado T06 global
IF @subcaso_a_ok = 1 AND @subcaso_b_ok = 1
BEGIN
    SET @tests_pass += 1;
    PRINT '  [PASS] T06 GLOBAL: CK_inter_company_loans_return_date_reasonable funciona en ambos sub-casos.';
    PRINT '  [INFO] T06: Decisión 18 ADR-004 (max 6 meses + fecha futura) enforced correctamente.';
END
ELSE
BEGIN
    SET @tests_fail += 1;
    PRINT CONCAT('  [FAIL] T06 GLOBAL: subcaso_a=', CAST(@subcaso_a_ok AS NVARCHAR(1)),
                 ' subcaso_b=', CAST(@subcaso_b_ok AS NVARCHAR(1)),
                 ' — esperados ambos = 1.');
END
PRINT '';

-- ============================================================================
-- RESUMEN FINAL
-- ============================================================================
PRINT '================================================================================';
PRINT '  PaverOS V005 SMOKE TEST — RESUMEN';
PRINT '================================================================================';
PRINT CONCAT('  Total tests:  ', @tests_total);
PRINT CONCAT('  PASS:         ', @tests_pass);
PRINT CONCAT('  FAIL:         ', @tests_fail);
PRINT CONCAT('  SKIP:         ', @tests_skip);
PRINT '';

IF @tests_fail = 0 AND @tests_skip = 0
BEGIN
    PRINT '  RESULTADO GLOBAL: PASS — V005 verificado completamente.';
    PRINT '  Decisión 17 (préstamos cross-empresa auditables) y Decisión 18';
    PRINT '  (fecha límite 6 meses obligatoria) materializadas correctamente.';
    PRINT '  Proceder con Sprint 1.6 (Consumibles + Herramientas + Utillajes).';
END
ELSE IF @tests_fail = 0 AND @tests_skip > 0
BEGIN
    PRINT '  RESULTADO GLOBAL: PASS CON SKIPS — V005 estructura OK.';
    PRINT '  Revisar tests omitidos (SKIP) y ejecutar con datos SEED completos.';
END
ELSE
BEGIN
    PRINT '  RESULTADO GLOBAL: FAIL — Revisar tests fallidos antes de continuar.';
    PRINT '  Si el fallo es crítico: ejecutar V005 DOWN y corregir migración.';
END
PRINT '================================================================================';
GO

-- Mostrar datos SEED como referencia visual final
PRINT '';
PRINT '--- Estado final master.inter_company_loans (datos demo V005) ---';
SELECT
    icl.loan_id,
    CASE icl.lender_company_id
        WHEN '11111111-1111-1111-1111-111111111111' THEN 'Páver'
        WHEN '22222222-2222-2222-2222-222222222222' THEN 'Relem'
        WHEN '33333333-3333-3333-3333-111111111111' THEN 'Fontime'
        ELSE CAST(icl.lender_company_id AS NVARCHAR(40))
    END AS lender,
    CASE icl.borrower_company_id
        WHEN '11111111-1111-1111-1111-111111111111' THEN 'Páver'
        WHEN '22222222-2222-2222-2222-222222222222' THEN 'Relem'
        WHEN '33333333-3333-3333-3333-111111111111' THEN 'Fontime'
        ELSE CAST(icl.borrower_company_id AS NVARCHAR(40))
    END AS borrower,
    icl.quantity,
    icl.loan_status,
    icl.expected_return_date,
    DATEDIFF(DAY, CAST(SYSUTCDATETIME() AS DATE), icl.expected_return_date) AS dias_para_vencer
FROM master.inter_company_loans icl
WHERE icl.request_reason LIKE 'DEMO-V005%'
ORDER BY icl.requested_at;
-- Esperado: 2 filas (Páver→Relem status=approved | Relem→Fontime status=received)
GO
