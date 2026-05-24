SET ANSI_NULLS ON; SET QUOTED_IDENTIFIER ON;
SET CONCAT_NULL_YIELDS_NULL ON; SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON; SET ARITHABORT ON;
GO
PRINT '===========================================================================';
PRINT 'TEST E2E FRACTAL: Encolar -> Escalar -> Puntuar -> TripleCheck -> Notario';
PRINT '===========================================================================';
GO

-- TEST 1: Encolar 25 tareas para forzar bottleneck
DECLARE @company_id UNIQUEIDENTIFIER, @company_name NVARCHAR(200), @dept_id UNIQUEIDENTIFIER;
SELECT TOP 1 @company_id = id, @company_name = name FROM box00_adn.companies WHERE is_active = 1 ORDER BY name;
SELECT @dept_id = id FROM master.departments WHERE company_id = @company_id AND department_code = 'PROD';

PRINT '[CONTEXTO] Empresa: ' + @company_name;

PRINT '';
PRINT '== TEST 1: Encolar 25 tareas en departamento PROD (Nivel 1) ==';
DECLARE @i INT = 0;
WHILE @i < 25 BEGIN
    DECLARE @payload NVARCHAR(500) = N'{"test":"fractal_e2e","seq":' + CAST(@i AS NVARCHAR(10)) + N'}';
    EXEC nexus.sp_enqueue_task @department_id = @dept_id, @task_type = N'TEST_E2E_TASK', @priority = 5, @payload_json = @payload;
    SET @i = @i + 1;
END

DECLARE @cnt1 INT = (SELECT COUNT(*) FROM nexus.department_queues WHERE department_id = @dept_id AND status = 'pending');
PRINT '   Tareas pendientes en Nivel 1: ' + CAST(@cnt1 AS NVARCHAR(10));

-- TEST 2: Detectar cuello de botella -> Nivel 2
PRINT '';
PRINT '== TEST 2: Detectar cuello de botella -> Nivel 2 ==';
EXEC nexus.sp_detect_bottleneck_and_balance @company_id = @company_id, @threshold = 20;
DECLARE @cnt2 INT = (SELECT COUNT(*) FROM nexus.company_queues WHERE company_id = @company_id AND bottleneck_detected = 1 AND status IN ('pending','balancing'));
PRINT '   Cuellos de botella detectados en Nivel 2: ' + CAST(@cnt2 AS NVARCHAR(10));

-- TEST 3: Consolidar al Nivel 3
PRINT '';
PRINT '== TEST 3: Consolidar a Hub Central (Nivel 3) ==';
EXEC dbo.sp_consolidate_holding_demand;
DECLARE @cnt3 INT = (SELECT COUNT(*) FROM nexus.global_priority_queue WHERE originating_company_id = @company_id AND status = 'pending');
PRINT '   Tareas escaladas al Hub Central: ' + CAST(@cnt3 AS NVARCHAR(10));

-- TEST 4: Orquestar con score
PRINT '';
PRINT '== TEST 4: Orquestar global con score (coste-parada + margen) ==';
UPDATE nexus.global_priority_queue
SET stoppage_cost_eur_hour = 1500, margin_eur = 250
WHERE originating_company_id = @company_id AND status = 'pending';

EXEC nexus.sp_orchestrate_global;

DECLARE @cnt4 INT = (SELECT COUNT(*) FROM nexus.global_priority_queue WHERE originating_company_id = @company_id AND status = 'assigned');
DECLARE @max_score DECIMAL(18,4) = (SELECT MAX(score) FROM nexus.global_priority_queue WHERE originating_company_id = @company_id);
PRINT '   Tareas con score asignadas: ' + CAST(@cnt4 AS NVARCHAR(10));
PRINT '   Max score calculado: ' + CAST(@max_score AS NVARCHAR(20));

-- TEST 5: Health
PRINT '';
PRINT '== TEST 5: Health de los 3 niveles ==';
SELECT nivel, scope_code, pendientes, procesando, fallidas
FROM nexus.v_queue_health
WHERE scope_id IN (CAST(@dept_id AS NVARCHAR(36)), CAST(@company_id AS NVARCHAR(36)), 'HOLDING');

GO

-- TEST 6: Triple Check
PRINT '';
PRINT '== TEST 6: Triple Check sobre OF sin material -> debe FAIL ==';
DECLARE @po_id UNIQUEIDENTIFIER = (SELECT TOP 1 id FROM production.production_orders WHERE material_lot_id IS NULL);
DECLARE @company_id UNIQUEIDENTIFIER;
SELECT @company_id = company_id FROM production.production_orders WHERE id = @po_id;
DECLARE @validator UNIQUEIDENTIFIER = (SELECT TOP 1 id FROM box00_adn.staff WHERE is_active = 1);
DECLARE @result NVARCHAR(20), @reasons NVARCHAR(MAX);

EXEC security.sp_triple_check_blocking
    @entity_type = 'production_order',
    @entity_id = @po_id,
    @company_id = @company_id,
    @validated_by = @validator,
    @result = @result OUTPUT,
    @reasons = @reasons OUTPUT;

PRINT '   Triple Check resultado: ' + ISNULL(@result, 'NULL');
PRINT '   Razones: ' + ISNULL(@reasons, 'NULL');

-- TEST 7: Notario con cadena hash
PRINT '';
PRINT '== TEST 7: Notario registró validación + cadena SHA-256 ==';
SELECT TOP 3
    validation_type,
    validation_result,
    LEFT(chain_previous_hash, 16) + '...' AS prev_hash,
    LEFT(chain_current_hash,  16) + '...' AS curr_hash,
    validated_at
FROM security.notary_validations
ORDER BY validated_at DESC;

-- TEST 8: Inmutabilidad notario
PRINT '';
PRINT '== TEST 8: UPDATE notary_validations -> debe BLOQUEAR ==';
BEGIN TRY
    BEGIN TRANSACTION;
    UPDATE security.notary_validations
    SET validation_result = 'tampered'
    WHERE id = (SELECT TOP 1 id FROM security.notary_validations);
    PRINT '   [FAIL] UPDATE no bloqueado!';
    ROLLBACK;
END TRY
BEGIN CATCH
    PRINT '   [OK] Bloqueado: ' + LEFT(ERROR_MESSAGE(), 200);
    IF @@TRANCOUNT > 0 ROLLBACK;
END CATCH

GO

PRINT '';
PRINT '===========================================================================';
PRINT 'TEST E2E FRACTAL COMPLETADO';
PRINT '===========================================================================';
GO
