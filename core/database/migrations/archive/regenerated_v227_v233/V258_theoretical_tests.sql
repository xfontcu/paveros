-- ============================================================================
-- V258: Tests teóricos exhaustivos con datos sintéticos V257
-- Date: 2026-05-10
-- Ejecuta los flujos críticos del ERS Nexus 4.0 y reporta resultados.
-- ============================================================================

SET ANSI_NULLS ON; SET QUOTED_IDENTIFIER ON;
SET CONCAT_NULL_YIELDS_NULL ON; SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON; SET ARITHABORT ON;
GO

PRINT '============================================================================';
PRINT 'V258: TESTS TEORICOS EXHAUSTIVOS';
PRINT '============================================================================';
GO

-- ─────────── TEST 1: Triple Check FAIL (sin material) ───────────
PRINT '';
PRINT '== TEST 1: Triple Check sin material -> debe FAIL ==';
DECLARE @po_no_material UNIQUEIDENTIFIER = (
    SELECT TOP 1 po.id FROM production.production_orders po
    WHERE po.material_lot_id IS NULL AND po.is_active = 1
);
DECLARE @company_id UNIQUEIDENTIFIER = (SELECT TOP 1 id FROM box00_adn.companies WHERE is_active=1);
DECLARE @validator UNIQUEIDENTIFIER = (SELECT TOP 1 id FROM box00_adn.staff WHERE is_active=1);

IF @po_no_material IS NOT NULL
BEGIN
    DECLARE @r1 NVARCHAR(20), @reasons1 NVARCHAR(MAX);
    EXEC security.sp_triple_check_blocking
        @entity_type='production_order', @entity_id=@po_no_material,
        @company_id=@company_id, @validated_by=@validator,
        @result=@r1 OUTPUT, @reasons=@reasons1 OUTPUT;
    PRINT '   Resultado: ' + ISNULL(@r1, 'NULL');
    PRINT '   Razones:   ' + LEFT(ISNULL(@reasons1, 'NULL'), 200);
    IF @r1 = 'failed' PRINT '   [OK] Bloqueo correcto'; ELSE PRINT '   [FAIL] Deberia haber bloqueado!';
END
GO

-- ─────────── TEST 2: Triple Check PASS (con material aprobado + maquina + die) ───────────
PRINT '';
PRINT '== TEST 2: Triple Check con OF + material aprobado -> PASS ==';
DECLARE @company_id UNIQUEIDENTIFIER = (SELECT TOP 1 id FROM box00_adn.companies WHERE is_active=1);
DECLARE @validator UNIQUEIDENTIFIER = (SELECT TOP 1 id FROM box00_adn.staff WHERE is_active=1);
DECLARE @lot_aprobado UNIQUEIDENTIFIER = (SELECT TOP 1 id FROM materials.material_lots
    WHERE status='approved' AND hardness_hrc IS NOT NULL AND spectrometry_passed=1);
DECLARE @po_test UNIQUEIDENTIFIER = (SELECT TOP 1 id FROM production.production_orders WHERE is_active=1);

UPDATE production.production_orders SET material_lot_id = @lot_aprobado WHERE id = @po_test;

DECLARE @r2 NVARCHAR(20), @reasons2 NVARCHAR(MAX);
EXEC security.sp_triple_check_blocking
    @entity_type='production_order', @entity_id=@po_test,
    @company_id=@company_id, @validated_by=@validator,
    @result=@r2 OUTPUT, @reasons=@reasons2 OUTPUT;
PRINT '   Resultado: ' + ISNULL(@r2, 'NULL');
PRINT '   Razones:   ' + LEFT(ISNULL(@reasons2, 'NULL'), 200);
GO

-- ─────────── TEST 3: Cierre OMS sin checkout_reason -> bloquear ───────────
PRINT '';
PRINT '== TEST 3: Cierre OMS sin reason -> debe BLOQUEAR ==';
BEGIN TRY
    BEGIN TRANSACTION;
    DECLARE @oms_id UNIQUEIDENTIFIER = NEWID();
    DECLARE @op UNIQUEIDENTIFIER = (SELECT TOP 1 id FROM box00_adn.staff WHERE is_active=1);
    DECLARE @ma UNIQUEIDENTIFIER = (SELECT TOP 1 id FROM master.machines WHERE is_active=1);
    DECLARE @co UNIQUEIDENTIFIER = (SELECT company_id FROM master.machines WHERE id=@ma);

    INSERT INTO production.operator_machine_sessions
        (id, operator_id, machine_id, role, started_at, operator_checkin_at,
         cost_allocation_pct, is_active, created_at, company_id, primary_time_category)
    VALUES (@oms_id, @op, @ma, 'primary', SYSUTCDATETIME(), SYSUTCDATETIME(),
            100, 1, SYSUTCDATETIME(), @co, 'production');

    UPDATE production.operator_machine_sessions
    SET ended_at = SYSUTCDATETIME() WHERE id = @oms_id;

    PRINT '   [FAIL] No se bloqueo!';
    ROLLBACK;
END TRY BEGIN CATCH
    PRINT '   [OK] Bloqueado: ' + LEFT(ERROR_MESSAGE(), 200);
    IF @@TRANCOUNT > 0 ROLLBACK;
END CATCH
GO

-- ─────────── TEST 4: Detectar zombies ───────────
PRINT '';
PRINT '== TEST 4: sp_detect_and_close_zombie_sessions (esperando 0 zombies) ==';
EXEC production.sp_detect_and_close_zombie_sessions;
GO

-- ─────────── TEST 5: Cadena hash notario ───────────
PRINT '';
PRINT '== TEST 5: Verificar cadena hash notario (17 entradas) ==';
EXEC security.sp_verify_notary_chain;
GO

-- ─────────── TEST 6: Detectar bottleneck ───────────
PRINT '';
PRINT '== TEST 6: sp_detect_bottleneck_and_balance ==';
DECLARE @company UNIQUEIDENTIFIER = (SELECT TOP 1 id FROM box00_adn.companies WHERE is_active=1 ORDER BY name);
EXEC nexus.sp_detect_bottleneck_and_balance @company_id=@company, @threshold=10;
GO

-- ─────────── TEST 7: Consolidar a Hub Central ───────────
PRINT '';
PRINT '== TEST 7: sp_consolidate_holding_demand ==';
EXEC dbo.sp_consolidate_holding_demand;
GO

-- ─────────── TEST 8: Orquestar global ───────────
PRINT '';
PRINT '== TEST 8: sp_orchestrate_global ==';
UPDATE nexus.global_priority_queue
SET stoppage_cost_eur_hour = 1500, margin_eur = 250
WHERE status = 'pending' AND stoppage_cost_eur_hour IS NULL;
EXEC nexus.sp_orchestrate_global;
GO

-- ─────────── TEST 9: PLC ARM REQUEST (V251) ───────────
PRINT '';
PRINT '== TEST 9: sp_plc_arm_request (Triple Check + token + LED) ==';
DECLARE @company_id UNIQUEIDENTIFIER = (SELECT TOP 1 id FROM box00_adn.companies WHERE is_active=1);
DECLARE @validator UNIQUEIDENTIFIER = (SELECT TOP 1 id FROM box00_adn.staff WHERE is_active=1);
DECLARE @machine UNIQUEIDENTIFIER = (SELECT TOP 1 id FROM master.machines WHERE is_active=1);
DECLARE @po UNIQUEIDENTIFIER = (SELECT TOP 1 id FROM production.production_orders
    WHERE material_lot_id IS NOT NULL AND is_active=1);

DECLARE @token NVARCHAR(64), @auth BIT, @reasons NVARCHAR(MAX);
EXEC security.sp_plc_arm_request
    @machine_id=@machine, @entity_type='production_order', @entity_id=@po,
    @validated_by=@validator,
    @plc_arm_token=@token OUTPUT, @arm_authorized=@auth OUTPUT, @reasons=@reasons OUTPUT;
PRINT '   arm_authorized: ' + CAST(@auth AS NVARCHAR(5));
PRINT '   token (16 chars): ' + LEFT(ISNULL(@token, 'NULL'), 16);
PRINT '   reasons: ' + LEFT(@reasons, 100);
GO

-- ─────────── TEST 10: GDPR pseudo determinismo ───────────
PRINT '';
PRINT '== TEST 10: GDPR Pseudonimizacion deterministica ==';
DECLARE @staff_id UNIQUEIDENTIFIER = (SELECT TOP 1 id FROM box00_adn.staff WHERE is_active=1);
DECLARE @p1 NVARCHAR(40) = dbo.fn_gdpr_pseudo_id(@staff_id);
DECLARE @p2 NVARCHAR(40) = dbo.fn_gdpr_pseudo_id(@staff_id);
PRINT '   Pseudo 1: ' + ISNULL(@p1, 'NULL');
PRINT '   Pseudo 2: ' + ISNULL(@p2, 'NULL');
PRINT '   Determinismo: ' + CASE WHEN @p1=@p2 THEN '[OK]' ELSE '[FAIL]' END;
GO

-- ─────────── TEST 11: ILUO compliance vista ───────────
PRINT '';
PRINT '== TEST 11: ILUO compliance vista (top 5) ==';
SELECT TOP 5 maquina_codigo, nivel_requerido, total_operarios_activos, operarios_cualificados, ratio_cobertura
FROM rrhh.v_iluo_compliance_by_machine
ORDER BY ratio_cobertura ASC;
GO

-- ─────────── TEST 12: Estado fractal ───────────
PRINT '';
PRINT '== TEST 12: Reporte fractal compliance ==';
SELECT * FROM dbo.v_fractal_compliance_report;
GO

-- ─────────── TEST 13: KPIs holding ───────────
PRINT '';
PRINT '== TEST 13: KPIs holding ==';
SELECT * FROM dbo.v_hub_central_kpis;
GO

-- ─────────── TEST 14: Estado SO completo ───────────
PRINT '';
PRINT '== TEST 14: BD-as-OS sp_os_status ==';
EXEC dbo.sp_os_status;
GO

-- ─────────── TEST 15: Compliance 100% ───────────
PRINT '';
PRINT '== TEST 15: Compliance ERS Nexus 4.0 ==';
SELECT * FROM dbo.v_compliance_100_report;
GO

PRINT '============================================================================';
PRINT 'V258 COMPLETADA — 15 tests teoricos ejecutados';
PRINT '============================================================================';
GO
