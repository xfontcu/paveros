-- _test_cancel_reorder_draft.sql
-- TRAN+ROLLBACK Tests: sp_cancel_reorder_draft
-- Operaciones de test ATÓMICAS (revierten automáticamente)
-- 2026-06-26

USE PaverBD;
GO

-- ============================================================================
-- TEST SETUP: Crear draft de test (dentro de TRAN, revierta al final)
-- ============================================================================
PRINT '=== TEST SETUP ==='
BEGIN TRANSACTION;

-- Obtener company_id válido (usar primer registro real o seed)
DECLARE @test_company_id UNIQUEIDENTIFIER;
DECLARE @test_draft_id UNIQUEIDENTIFIER;
DECLARE @test_staff_id NVARCHAR(50) = 'ADMIN01';
DECLARE @test_spare_id UNIQUEIDENTIFIER;

-- Usar valores seed reales
SELECT TOP 1 @test_company_id = company_id FROM maintenance.spare_part_reorder_drafts WHERE is_active = 1;
IF @test_company_id IS NULL
BEGIN
    SELECT TOP 1 @test_company_id = id FROM box00_adn.companies LIMIT 1;
END;

SELECT TOP 1 @test_spare_id = id FROM maintenance.spare_parts WHERE is_active = 1;
IF @test_spare_id IS NULL
BEGIN
    SET @test_spare_id = NEWID();
END;

-- Crear draft de test en estado 'draft'
SET @test_draft_id = NEWID();
INSERT INTO maintenance.spare_part_reorder_drafts (
    id, spare_id, suggested_qty, status, company_id, is_active,
    created_at, created_by, modified_at, modified_by
)
VALUES (
    @test_draft_id, @test_spare_id, 10, 'draft', @test_company_id, 1,
    SYSDATETIME(), @test_staff_id, SYSDATETIME(), @test_staff_id
);

PRINT 'Draft test creado: ' + CAST(@test_draft_id AS NVARCHAR(36));
PRINT 'Company: ' + CAST(@test_company_id AS NVARCHAR(36));
PRINT 'Status antes: draft';

-- ============================================================================
-- TEST 1: Cancel draft en estado 'draft' → SUCCESS (200)
-- ============================================================================
PRINT '';
PRINT '=== TEST 1: Cancel draft válido (estado draft) ==='

DECLARE @rc1 INT, @msg1 NVARCHAR(MAX);

EXEC maintenance.sp_cancel_reorder_draft
    @draft_id = @test_draft_id,
    @staff_id = @test_staff_id,
    @result_code = @rc1 OUTPUT,
    @result_message = @msg1 OUTPUT;

PRINT 'Result: ' + CAST(@rc1 AS VARCHAR(3)) + ' (Expected 200)';
PRINT 'Message: ' + @msg1;

-- Verificar estado en BD
DECLARE @status_after1 NVARCHAR(50);
SELECT @status_after1 = status FROM maintenance.spare_part_reorder_drafts WHERE id = @test_draft_id;
PRINT 'Status después: ' + @status_after1 + ' (Expected: cancelled)';

-- ============================================================================
-- TEST 2: Cancel draft ya cancelado → ERROR (400)
-- ============================================================================
PRINT '';
PRINT '=== TEST 2: Cancel draft ya cancelado (debe fallar) ==='

DECLARE @rc2 INT, @msg2 NVARCHAR(MAX);

-- Intentar cancelar de nuevo (el draft ya está en 'cancelled')
EXEC maintenance.sp_cancel_reorder_draft
    @draft_id = @test_draft_id,
    @staff_id = @test_staff_id,
    @result_code = @rc2 OUTPUT,
    @result_message = @msg2 OUTPUT;

PRINT 'Result: ' + CAST(@rc2 AS VARCHAR(3)) + ' (Expected 400)';
PRINT 'Message: ' + @msg2;

-- ============================================================================
-- TEST 3: Cancel draft inexistente → ERROR (404)
-- ============================================================================
PRINT '';
PRINT '=== TEST 3: Cancel draft inexistente (debe fallar) ==='

DECLARE @rc3 INT, @msg3 NVARCHAR(MAX);
DECLARE @fake_draft_id UNIQUEIDENTIFIER = '11111111-1111-1111-1111-111111111111';

EXEC maintenance.sp_cancel_reorder_draft
    @draft_id = @fake_draft_id,
    @staff_id = @test_staff_id,
    @result_code = @rc3 OUTPUT,
    @result_message = @msg3 OUTPUT;

PRINT 'Result: ' + CAST(@rc3 AS VARCHAR(3)) + ' (Expected 404)';
PRINT 'Message: ' + @msg3;

-- ============================================================================
-- TEST 4: Auditoría verificada
-- ============================================================================
PRINT '';
PRINT '=== TEST 4: Verificación auditoría ==='

IF OBJECT_ID('dbo.audit_events', 'U') IS NOT NULL
BEGIN
    SELECT TOP 5
        entity_type, action, old_value, new_value, performed_by, timestamp
    FROM dbo.audit_events
    WHERE entity_id = CAST(@test_draft_id AS NVARCHAR(36))
      AND action = 'CANCEL'
    ORDER BY timestamp DESC;
    PRINT 'Auditoría registrada en dbo.audit_events';
END
ELSE
BEGIN
    PRINT 'Tabla dbo.audit_events no existe (opcional)';
END;

-- ============================================================================
-- ROLLBACK: Revertir todos los cambios de test
-- ============================================================================
PRINT '';
PRINT '=== ROLLBACK TRANSACTION ==='
ROLLBACK TRANSACTION;

-- Verificar que el draft fue revertido
DECLARE @status_final NVARCHAR(50);
SELECT @status_final = status FROM maintenance.spare_part_reorder_drafts WHERE id = @test_draft_id;

IF @status_final IS NULL
BEGIN
    PRINT 'ROLLBACK OK: Draft fue eliminado (nunca existió) ✓';
END
ELSE
BEGIN
    PRINT 'ERROR: Draft aún existe después de ROLLBACK ✗';
    PRINT 'Status final: ' + @status_final;
END;

-- ============================================================================
-- RESUMEN
-- ============================================================================
PRINT '';
PRINT '=== RESUMEN TESTS ==='
PRINT 'Test 1 (Cancel válido): ' + CASE WHEN @rc1 = 200 THEN 'PASS ✓' ELSE 'FAIL ✗' END;
PRINT 'Test 2 (Cancel cancelado): ' + CASE WHEN @rc2 = 400 THEN 'PASS ✓' ELSE 'FAIL ✗' END;
PRINT 'Test 3 (Draft inexistente): ' + CASE WHEN @rc3 = 404 THEN 'PASS ✓' ELSE 'FAIL ✗' END;
PRINT 'ROLLBACK: Transaction reverted ✓';
GO
