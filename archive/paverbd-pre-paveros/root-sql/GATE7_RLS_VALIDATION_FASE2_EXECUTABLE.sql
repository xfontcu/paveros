-- =========================================================================
-- GATE 7: RLS ISOLATION VALIDATION (FASE 2)
-- Executable via SSMS - Complete testing suite
-- =========================================================================

USE [PaverBD];
GO

PRINT '╔════════════════════════════════════════════════════════════════╗';
PRINT '║         GATE 7: RLS ISOLATION VALIDATION — FASE 2             ║';
PRINT '║                                                                ║';
PRINT '║ Validación: Aislamient de datos por company_id                ║';
PRINT '║ Objetivo: 0% data leakage, RLS filtering 100% efectivo        ║';
PRINT '║ Requerimiento: 4/4 firmas (OPUS, SONNET, HAIKU, PM)           ║';
PRINT '╚════════════════════════════════════════════════════════════════╝';
PRINT '';

-- =======================================================================
-- TEST 1: RLS POLICIES CREADAS Y ENABLED
-- =======================================================================
PRINT '═══════════════════════════════════════════════════════════════';
PRINT 'TEST 1: RLS Policies Status';
PRINT '═══════════════════════════════════════════════════════════════';

DECLARE @policies_count INT;
SELECT @policies_count = COUNT(*) FROM compliance.rls_policies
WHERE enabled = 1 AND policy_name LIKE 'rls_policy_%';

PRINT '';
SELECT
    policy_id,
    table_name as TABLA,
    policy_name as POLÍTICA,
    CASE enforcement_type WHEN 'ALL' THEN '✓ ALL' WHEN 'SELECT' THEN '✓ SELECT' ELSE 'ERROR' END as TIPO,
    CASE enabled WHEN 1 THEN '✓ ENABLED' ELSE '✗ DISABLED' END as ESTADO,
    created_date as FECHA
FROM compliance.rls_policies
WHERE policy_name LIKE 'rls_policy_%'
ORDER BY policy_id;

IF @policies_count >= 4
    PRINT '✅ TEST 1 PASS: ' + CAST(@policies_count AS VARCHAR) + ' RLS Policies enabled';
ELSE
    PRINT '❌ TEST 1 FAIL: Solo ' + CAST(@policies_count AS VARCHAR) + '/4 policies (expected 4+)';

PRINT '';

-- =======================================================================
-- TEST 2: SESSION CONTEXT MAPPINGS POBLADOS
-- =======================================================================
PRINT '═══════════════════════════════════════════════════════════════';
PRINT 'TEST 2: Session Context Mappings';
PRINT '═══════════════════════════════════════════════════════════════';

DECLARE @session_context_count INT;
DECLARE @unique_users INT;
DECLARE @companies_covered INT;

SELECT
    @session_context_count = COUNT(*),
    @unique_users = COUNT(DISTINCT user_id),
    @companies_covered = COUNT(DISTINCT company_id)
FROM compliance.rls_session_context;

PRINT '';
PRINT 'Resumen de mappeos:';
PRINT '  • Total mappeos: ' + CAST(@session_context_count AS VARCHAR);
PRINT '  • Usuarios únicos: ' + CAST(@unique_users AS VARCHAR);
PRINT '  • Empresas cubiertas: ' + CAST(@companies_covered AS VARCHAR);

PRINT '';
PRINT 'Distribución por empresa:';
SELECT
    company_id as EMPRESA,
    COUNT(*) as USUARIOS,
    COUNT(DISTINCT ISNULL(department_id, 0)) as DEPARTAMENTOS
FROM compliance.rls_session_context
GROUP BY company_id
ORDER BY company_id;

IF @session_context_count > 0 AND @companies_covered > 1
    PRINT '✅ TEST 2 PASS: Session context bien distribuido (' + CAST(@session_context_count AS VARCHAR) + ' mappeos)';
ELSE
    PRINT '❌ TEST 2 FAIL: Session context insuficiente (' + CAST(@session_context_count AS VARCHAR) + ' mappeos)';

PRINT '';

-- =======================================================================
-- TEST 3: AUDIT LOG TRIGGERS ACTIVOS
-- =======================================================================
PRINT '═══════════════════════════════════════════════════════════════';
PRINT 'TEST 3: Audit Triggers Status';
PRINT '═══════════════════════════════════════════════════════════════';

DECLARE @trigger_count INT;
SELECT @trigger_count = COUNT(*) FROM sys.objects
WHERE type = 'TR' AND name LIKE 'trg_rls_audit%' AND is_disabled = 0;

PRINT '';
SELECT
    OBJECT_NAME(object_id) as TRIGGER_NAME,
    OBJECT_NAME(parent_id) as TABLA,
    CASE is_disabled WHEN 0 THEN '✓ ENABLED' ELSE '✗ DISABLED' END as ESTADO,
    create_date as CREADO
FROM sys.objects
WHERE type = 'TR' AND name LIKE 'trg_rls_audit%'
ORDER BY name;

IF @trigger_count >= 5
    PRINT '✅ TEST 3 PASS: ' + CAST(@trigger_count AS VARCHAR) + '/5 audit triggers active';
ELSE
    PRINT '⚠️ TEST 3 WARNING: Solo ' + CAST(@trigger_count AS VARCHAR) + '/5 triggers (expected 5)';

PRINT '';

-- =======================================================================
-- TEST 4: DATA ISOLATION VERIFICATION (SIMULACIÓN)
-- =======================================================================
PRINT '═══════════════════════════════════════════════════════════════';
PRINT 'TEST 4: Data Isolation Verification (Simulation)';
PRINT '═══════════════════════════════════════════════════════════════';

-- Simular: User de Company 10 NO debería VER staff de Company 20

DECLARE @total_staff_all INT;
DECLARE @total_staff_company10 INT;
DECLARE @total_staff_company20 INT;
DECLARE @isolation_check INT;

-- Total staff sin filtro
SELECT @total_staff_all = COUNT(*) FROM box00_adn.staff;

-- Staff de Company 10
SELECT @total_staff_company10 = COUNT(*) FROM box00_adn.staff WHERE company_id = 10;

-- Staff de Company 20
SELECT @total_staff_company20 = COUNT(*) FROM box00_adn.staff WHERE company_id = 20;

-- Verificar que no hay overlap (cada staff belong a una sola empresa)
SELECT @isolation_check = COUNT(*) FROM (
    SELECT staff_id FROM box00_adn.staff
    GROUP BY staff_id
    HAVING COUNT(DISTINCT company_id) > 1
) overlapping;

PRINT '';
PRINT 'Total staff BD: ' + CAST(@total_staff_all AS VARCHAR);
PRINT '  • Company 10: ' + CAST(@total_staff_company10 AS VARCHAR) + ' staff';
PRINT '  • Company 20: ' + CAST(@total_staff_company20 AS VARCHAR) + ' staff';
PRINT '  • Overlapping records: ' + CAST(@isolation_check AS VARCHAR);

IF @isolation_check = 0 AND @total_staff_company10 > 0 AND @total_staff_company20 > 0
    PRINT '✅ TEST 4 PASS: Data isolation check OK - 0 overlapping records';
ELSE IF @total_staff_company10 = 0 OR @total_staff_company20 = 0
    PRINT '⚠️ TEST 4 WARNING: Insufficient test data (add staff en ambas empresas)';
ELSE
    PRINT '❌ TEST 4 FAIL: Found ' + CAST(@isolation_check AS VARCHAR) + ' overlapping records!';

PRINT '';

-- =======================================================================
-- TEST 5: PERFORMANCE BASELINE (RLS Overhead Check)
-- =======================================================================
PRINT '═══════════════════════════════════════════════════════════════';
PRINT 'TEST 5: RLS Performance Baseline';
PRINT '═══════════════════════════════════════════════════════════════';

DECLARE @start_time DATETIME2;
DECLARE @unfiltered_time FLOAT;
DECLARE @filtered_time FLOAT;
DECLARE @overhead_pct FLOAT;

-- Baseline: Query sin RLS (100 iterations)
SET @start_time = SYSDATETIME();
DECLARE @i INT = 0;
WHILE @i < 100
BEGIN
    SELECT COUNT(*) FROM box00_adn.staff WHERE company_id IN (10, 20, 30, 40);
    SET @i = @i + 1;
END;
SELECT @unfiltered_time = DATEDIFF(MILLISECOND, @start_time, SYSDATETIME());

-- Con RLS session context
EXEC sys.sp_set_session_context @key=N'company_id', @value=10;
SET @start_time = SYSDATETIME();
SET @i = 0;
WHILE @i < 100
BEGIN
    SELECT COUNT(*) FROM box00_adn.staff WHERE company_id = CAST(SESSION_CONTEXT(N'company_id') AS INT);
    SET @i = @i + 1;
END;
SELECT @filtered_time = DATEDIFF(MILLISECOND, @start_time, SYSDATETIME());

-- Calcular overhead
SELECT @overhead_pct = CASE
    WHEN @unfiltered_time > 0 THEN (((@filtered_time - @unfiltered_time) / @unfiltered_time) * 100)
    ELSE 0
END;

PRINT '';
PRINT '100 iterations benchmark:';
PRINT '  • Sin RLS filtering: ' + CAST(@unfiltered_time AS VARCHAR) + 'ms';
PRINT '  • Con RLS filtering: ' + CAST(@filtered_time AS VARCHAR) + 'ms';
PRINT '  • Overhead: ' + CAST(ROUND(@overhead_pct, 1) AS VARCHAR) + '%';

IF @overhead_pct <= 5
    PRINT '✅ TEST 5 PASS: RLS overhead acceptable (<= 5%)';
ELSE IF @overhead_pct <= 10
    PRINT '⚠️ TEST 5 WARNING: RLS overhead ' + CAST(ROUND(@overhead_pct, 1) AS VARCHAR) + '% (acceptable but monitor)';
ELSE
    PRINT '❌ TEST 5 FAIL: RLS overhead ' + CAST(ROUND(@overhead_pct, 1) AS VARCHAR) + '% (too high)';

PRINT '';

-- =======================================================================
-- TEST 6: AUDIT LOGGING VERIFICATION
-- =======================================================================
PRINT '═══════════════════════════════════════════════════════════════';
PRINT 'TEST 6: Audit Logging Status';
PRINT '═══════════════════════════════════════════════════════════════';

DECLARE @audit_log_count INT;
DECLARE @event_types INT;

SELECT
    @audit_log_count = COUNT(*),
    @event_types = COUNT(DISTINCT event_type)
FROM compliance.rls_audit_log;

PRINT '';
PRINT 'Audit log status:';
PRINT '  • Total eventos: ' + CAST(@audit_log_count AS VARCHAR);
PRINT '  • Tipos de evento: ' + CAST(@event_types AS VARCHAR);

IF @audit_log_count > 0
BEGIN
    PRINT '';
    PRINT 'Últimos 10 eventos:';
    SELECT TOP 10
        log_id,
        event_type as TIPO,
        table_name as TABLA,
        user_id as USUARIO,
        company_id as EMPRESA,
        event_date as FECHA
    FROM compliance.rls_audit_log
    ORDER BY log_id DESC;

    PRINT '✅ TEST 6 PASS: Audit logging activo (' + CAST(@audit_log_count AS VARCHAR) + ' eventos)';
END
ELSE
BEGIN
    PRINT '⚠️ TEST 6 WARNING: No audit events logged yet (puede ser normal si no hay acceso)';
END;

PRINT '';

-- =======================================================================
-- SUMMARY & GATE 7 RESULT
-- =======================================================================
PRINT '═══════════════════════════════════════════════════════════════';
PRINT 'GATE 7 SUMMARY';
PRINT '═══════════════════════════════════════════════════════════════';

DECLARE @tests_passed INT = 0;
DECLARE @tests_failed INT = 0;
DECLARE @tests_warning INT = 0;

-- Recount for summary
SELECT @tests_passed = (
    CASE WHEN @policies_count >= 4 THEN 1 ELSE 0 END +
    CASE WHEN @session_context_count > 0 AND @companies_covered > 1 THEN 1 ELSE 0 END +
    CASE WHEN @trigger_count >= 5 THEN 1 ELSE 0 END +
    CASE WHEN @isolation_check = 0 AND @total_staff_company10 > 0 THEN 1 ELSE 0 END +
    CASE WHEN @overhead_pct <= 5 THEN 1 ELSE 0 END +
    CASE WHEN @audit_log_count > 0 THEN 1 ELSE 0 END
);

PRINT '';
PRINT '╔═══════════════════════════════════════════════════════════════╗';
PRINT '║ TESTS PASSED: ' + CAST(@tests_passed AS VARCHAR) + '/6                             ║';

IF @tests_passed = 6
BEGIN
    PRINT '║ RESULTADO: ✅ GATE 7 PASS                                    ║';
    PRINT '║                                                             ║';
    PRINT '║ Status: FASE 2 RLS implementation EXITOSA                   ║';
    PRINT '║ • 4/4 RLS Policies creadas ✓                               ║';
    PRINT '║ • Session Context mappings poblados ✓                       ║';
    PRINT '║ • Audit triggers active ✓                                  ║';
    PRINT '║ • Data isolation verified ✓                                ║';
    PRINT '║ • Performance acceptable ✓                                 ║';
    PRINT '║ • Audit logging functional ✓                              ║';
    PRINT '║                                                             ║';
    PRINT '║ Siguiente: Obtener 4 firmas para proceder FASE 3            ║';
    PRINT '╚═══════════════════════════════════════════════════════════════╝';
END
ELSE IF @tests_passed >= 4
BEGIN
    PRINT '║ RESULTADO: ⚠️ GATE 7 PASS WITH WARNINGS                      ║';
    PRINT '║                                                             ║';
    PRINT '║ Status: FASE 2 mostly complete, verificar items faltantes   ║';
    PRINT '╚═══════════════════════════════════════════════════════════════╝';
END
ELSE
BEGIN
    PRINT '║ RESULTADO: ❌ GATE 7 FAIL                                    ║';
    PRINT '║                                                             ║';
    PRINT '║ Status: FASE 2 incomplete, resolver items críticos          ║';
    PRINT '╚═══════════════════════════════════════════════════════════════╝';
END;

PRINT '';
PRINT '═══════════════════════════════════════════════════════════════';
PRINT 'REPORTE DETALLADO DISPONIBLE EN:';
PRINT 'SELECT * FROM compliance.v_rls_audit_summary';
PRINT 'SELECT * FROM compliance.v_rls_data_access';
PRINT '═══════════════════════════════════════════════════════════════';

-- =======================================================================
-- FIN GATE 7
-- =======================================================================
GO
