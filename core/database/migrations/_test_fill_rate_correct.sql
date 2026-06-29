/* ============================================================================
   TEST: Fill Rate Correcto — Agregación Mensual (TRAN+ROLLBACK)
   ============================================================================

   CASOS:
   1. Petición 1: pass (servida)
   2. Petición 2: fail (no servida)
   3. Petición 3: pass (servida)
   → Esperado: 2/3 = 66.67%

   MÉTODO: TRAN+ROLLBACK para validar sin persistir

   ============================================================================ */

SET NOCOUNT ON;
SET XACT_ABORT ON;
SET QUOTED_IDENTIFIER ON;
GO

BEGIN TRANSACTION;

PRINT '=== TEST: Fill Rate Agregación Mensual ===';
PRINT '';

-- ─────────────────────────────────────────────────────────────────────────
-- SETUP: Obtener IDs de prueba
-- ─────────────────────────────────────────────────────────────────────────

DECLARE @test_company_id UNIQUEIDENTIFIER;
DECLARE @test_die_id UNIQUEIDENTIFIER;
DECLARE @test_staff_id UNIQUEIDENTIFIER;
DECLARE @test_year INT = YEAR(GETDATE());
DECLARE @test_month INT = MONTH(GETDATE());

-- Obtener empresa de prueba (empresa 1)
SELECT TOP 1 @test_company_id = [id]
FROM [box00_adn].[companies]
WHERE [is_active] = 1
ORDER BY [created_at] ASC;

-- Obtener troquel de prueba
SELECT TOP 1 @test_die_id = [id]
FROM [engineering].[dies]
WHERE [is_active] = 1
  AND [company_id] = @test_company_id
ORDER BY [created_at] ASC;

-- Obtener staff para registro
SELECT TOP 1 @test_staff_id = [id]
FROM [dome_iam].[users]
WHERE [is_active] = 1
  AND [security_level] >= 3
ORDER BY [created_at] ASC;

PRINT CONCAT('Company: ', @test_company_id);
PRINT CONCAT('Die: ', @test_die_id);
PRINT CONCAT('Staff: ', @test_staff_id);
PRINT CONCAT('Period: ', @test_year, '-', FORMAT(@test_month, '00'));
PRINT '';

-- ─────────────────────────────────────────────────────────────────────────
-- VERIFICAR SI EXISTEN TABLAS (condición para test)
-- ─────────────────────────────────────────────────────────────────────────

IF OBJECT_ID('maintenance.triple_check_log', 'U') IS NULL
BEGIN
    PRINT '⚠️  Tabla triple_check_log NO existe. Creando tabla de prueba...';
    CREATE TABLE #triple_check_log_test (
        [id] UNIQUEIDENTIFIER PRIMARY KEY DEFAULT NEWID(),
        [die_id] UNIQUEIDENTIFIER,
        [result] NVARCHAR(20),
        [created_at] DATETIME2 DEFAULT GETDATE(),
        [is_active] BIT DEFAULT 1
    );
END

-- ─────────────────────────────────────────────────────────────────────────
-- TEST 1: Insertar 3 peticiones (2 servidas, 1 no servida)
-- ─────────────────────────────────────────────────────────────────────────

PRINT '>>> TEST 1: Insertar 3 peticiones en triple_check_log';

DECLARE @test_id_1 UNIQUEIDENTIFIER = NEWID();
DECLARE @test_id_2 UNIQUEIDENTIFIER = NEWID();
DECLARE @test_id_3 UNIQUEIDENTIFIER = NEWID();
DECLARE @month_date DATE = DATEFROMPARTS(@test_year, @test_month, 15);

IF OBJECT_ID('maintenance.triple_check_log', 'U') IS NOT NULL
BEGIN
    INSERT INTO [maintenance].[triple_check_log] (
        [id], [die_id], [result], [created_at], [is_active]
    )
    VALUES
        (@test_id_1, @test_die_id, 'pass', @month_date, 1),
        (@test_id_2, @test_die_id, 'fail', @month_date, 1),
        (@test_id_3, @test_die_id, 'pass', @month_date, 1);

    PRINT CONCAT('✓ Insertadas 3 peticiones: pass, fail, pass (en ', @month_date, ')');
END
ELSE
BEGIN
    PRINT '⚠️  No se pueden insertar en triple_check_log (tabla no existe)';
END

-- ─────────────────────────────────────────────────────────────────────────
-- TEST 2: Ejecutar sp_calculate_fill_rate
-- ─────────────────────────────────────────────────────────────────────────

PRINT '';
PRINT '>>> TEST 2: Ejecutar sp_calculate_fill_rate para mes actual';

DECLARE @out_fill_rate DECIMAL(5,2);
DECLARE @out_total INT;
DECLARE @out_fulfilled INT;

-- Configurar SESSION_CONTEXT
EXEC sp_set_session_context @key = N'company_id', @value = @test_company_id;
EXEC sp_set_session_context @key = N'staff_id', @value = @test_staff_id;

IF OBJECT_ID('maintenance.sp_calculate_fill_rate', 'P') IS NOT NULL
BEGIN
    EXEC [maintenance].[sp_calculate_fill_rate]
        @year = @test_year,
        @month = @test_month,
        @die_id = @test_die_id,
        @fill_rate = @out_fill_rate OUTPUT,
        @total_requests = @out_total OUTPUT,
        @fulfilled_requests = @out_fulfilled OUTPUT;

    PRINT CONCAT('✓ SP ejecutado: ', @out_fulfilled, '/', @out_total, ' = ',
                 ISNULL(CAST(@out_fill_rate AS NVARCHAR(10)), 'NULL'), '%');
END
ELSE
BEGIN
    PRINT '⚠️  SP sp_calculate_fill_rate NO existe';
END

-- ─────────────────────────────────────────────────────────────────────────
-- TEST 3: Verificar resultados esperados
-- ─────────────────────────────────────────────────────────────────────────

PRINT '';
PRINT '>>> TEST 3: Validar resultados';

IF OBJECT_ID('maintenance.fill_rate_audit', 'U') IS NOT NULL
BEGIN
    SELECT TOP 1
        @out_total = [total_requests],
        @out_fulfilled = [fulfilled_requests],
        @out_fill_rate = [fill_rate_pct]
    FROM [maintenance].[fill_rate_audit]
    WHERE [company_id] = @test_company_id
      AND [calc_year] = @test_year
      AND [calc_month] = @test_month
      AND [die_id] = @test_die_id
    ORDER BY [calculated_at] DESC;

    PRINT CONCAT('Resultado auditoría: ', @out_fulfilled, '/', @out_total, ' = ', @out_fill_rate, '%');

    -- Validar
    IF @out_total = 3 AND @out_fulfilled = 2
    BEGIN
        PRINT '✅ PASS: Conteo correcto (2 servidas de 3 total)';
    END
    ELSE
    BEGIN
        PRINT CONCAT('❌ FAIL: Conteo incorrecto. Esperado 2/3, obtenido ', @out_fulfilled, '/', @out_total);
    END

    IF @out_fill_rate = 66.67
    BEGIN
        PRINT '✅ PASS: Porcentaje correcto (66.67%)';
    END
    ELSE
    BEGIN
        PRINT CONCAT('❌ FAIL: Porcentaje incorrecto. Esperado 66.67%, obtenido ', @out_fill_rate, '%');
    END
END
ELSE
BEGIN
    PRINT '⚠️  Tabla fill_rate_audit NO existe';
END

-- ─────────────────────────────────────────────────────────────────────────
-- TEST 4: Verificar vista v_spare_fill_rate
-- ─────────────────────────────────────────────────────────────────────────

PRINT '';
PRINT '>>> TEST 4: Verificar vista v_spare_fill_rate';

IF OBJECT_ID('maintenance.v_spare_fill_rate', 'V') IS NOT NULL
BEGIN
    SELECT TOP 5
        [month_start],
        [die_id],
        [die_number],
        [total_requests],
        [fulfilled_requests],
        [fill_rate_pct],
        [fill_rate_recalc_pct]
    FROM [maintenance].[v_spare_fill_rate]
    WHERE [company_id] = @test_company_id
    ORDER BY [month_start] DESC;

    PRINT '✅ Vista consultable';
END
ELSE
BEGIN
    PRINT '❌ Vista v_spare_fill_rate NO existe';
END

-- ─────────────────────────────────────────────────────────────────────────
-- VERIFICACIÓN FINAL
-- ─────────────────────────────────────────────────────────────────────────

PRINT '';
PRINT '=== VERIFICACIÓN FINAL ===';

-- Verificar que no hay datos tamperados en dome_sentry
IF OBJECT_ID('dbo.dome_sentry', 'U') IS NOT NULL
BEGIN
    SELECT COUNT(*) AS [tampered_objects]
    FROM [dbo].[dome_sentry]
    WHERE [is_tampered] = 1
      AND [object_name] IN (
        'v_spare_fill_rate',
        'sp_calculate_fill_rate',
        'fill_rate_audit'
    );
END

PRINT '';
PRINT '✅ Test completado (TRAN+ROLLBACK próximo)';

-- ─────────────────────────────────────────────────────────────────────────
-- ROLLBACK: Limpiar datos de prueba
-- ─────────────────────────────────────────────────────────────────────────

PRINT '';
PRINT 'ROLLBACK: Limpiando datos de prueba...';
ROLLBACK TRANSACTION;

PRINT '✅ Datos de prueba descartados (ROLLBACK completado)';
GO
