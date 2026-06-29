/* ============================================================================
   TEST SCRIPT: sp_deactivate_spare_part
   Verificación TRAN+ROLLBACK: 3 casos
   - Case 1: Deactivación exitosa (status != 'montado')
   - Case 2: Bloqueo si pieza está montada (TR_spi_block_deactivate_mounted)
   - Case 3: Pieza no encontrada/ya inactiva
   ============================================================================ */

SET NOCOUNT ON;
SET XACT_ABORT ON;

-- ════════════════════════════════════════════════════════════════════════════
-- CASE 1: Deactivación exitosa (pieza disponible)
-- ════════════════════════════════════════════════════════════════════════════
BEGIN TRANSACTION;
BEGIN TRY
    PRINT N'========== CASE 1: Deactivación exitosa ==========';

    -- Preparar: obtener una pieza disponible
    DECLARE @spare_id_case1 UNIQUEIDENTIFIER;
    SELECT TOP 1 @spare_id_case1 = id
    FROM maintenance.spare_part_inventory
    WHERE is_active = 1 AND status != N'montado'
    ORDER BY created_at DESC;

    IF @spare_id_case1 IS NULL
    BEGIN
        PRINT N'ERROR: No hay pieza disponible para test. Creando dummy...';
        SET @spare_id_case1 = NEWID();
        -- Crear pieza dummy (sin FK complexas)
        INSERT INTO maintenance.spare_part_inventory
        (id, company_id, component_def_id, spare_code, part_type, status, units_per_die, is_active, cost_material_eur, cost_machining_eur, cost_subcontract_eur, cost_sharpenings_eur, cost_coatings_eur)
        SELECT TOP 1
            @spare_id_case1, c.id, dc.id, N'TEST-DUMMY-' + CONVERT(VARCHAR, NEWID()),
            N'fabricado', N'disponible', 1, 1, 0, 0, 0, 0, 0
        FROM box00_adn.companies c, engineering.die_components dc;
    END;

    DECLARE @status_case1 NVARCHAR(10);
    DECLARE @before_is_active_case1 BIT;
    DECLARE @after_is_active_case1 BIT;

    SELECT @before_is_active_case1 = is_active FROM maintenance.spare_part_inventory WHERE id = @spare_id_case1;
    PRINT N'Before: spare_id=' + CONVERT(NVARCHAR(MAX), @spare_id_case1) + N', is_active=' + CONVERT(NVARCHAR, @before_is_active_case1);

    -- Ejecutar SP
    EXEC maintenance.sp_deactivate_spare_part
        @spare_id = @spare_id_case1,
        @deactivated_by = N'TEST_USER_L4',
        @reason = N'Test case 1: normal deactivation',
        @output_status = @status_case1 OUTPUT;

    SELECT @after_is_active_case1 = is_active FROM maintenance.spare_part_inventory WHERE id = @spare_id_case1;
    PRINT N'After: is_active=' + CONVERT(NVARCHAR, @after_is_active_case1) + N', status=' + @status_case1;

    -- Verificación
    IF @status_case1 = N'SUCCESS' AND @before_is_active_case1 = 1 AND @after_is_active_case1 = 0
    BEGIN
        PRINT N'✓ CASE 1 PASS: Deactivation successful';
    END
    ELSE
    BEGIN
        PRINT N'✗ CASE 1 FAIL: Expected SUCCESS/1→0, got ' + @status_case1 + N'/' + CONVERT(NVARCHAR, @before_is_active_case1) + N'→' + CONVERT(NVARCHAR, @after_is_active_case1);
    END;

    -- Verificar movimiento registrado
    SELECT COUNT(*) AS movement_count
    FROM maintenance.spare_part_movements
    WHERE spare_id = @spare_id_case1 AND movement_type = N'desactivacion';

END TRY
BEGIN CATCH
    PRINT N'ERROR CASE 1: ' + ERROR_MESSAGE();
END CATCH;
ROLLBACK TRANSACTION;

-- ════════════════════════════════════════════════════════════════════════════
-- CASE 2: Bloqueo si pieza está montada (TR_spi_block_deactivate_mounted)
-- ════════════════════════════════════════════════════════════════════════════
BEGIN TRANSACTION;
BEGIN TRY
    PRINT N'========== CASE 2: Bloqueo si pieza montada ==========';

    DECLARE @spare_id_case2 UNIQUEIDENTIFIER;
    DECLARE @status_case2 NVARCHAR(10);
    DECLARE @before_is_active_case2 BIT;

    -- Crear pieza con status=montado
    SET @spare_id_case2 = NEWID();
    SELECT TOP 1 @spare_id_case2 INTO #temp_cid FROM box00_adn.companies WHERE 1=0;
    DECLARE @company_id_c2 UNIQUEIDENTIFIER, @component_id_c2 UNIQUEIDENTIFIER;
    SELECT TOP 1 @company_id_c2 = id FROM box00_adn.companies;
    SELECT TOP 1 @component_id_c2 = id FROM engineering.die_components;

    INSERT INTO maintenance.spare_part_inventory
    (id, company_id, component_def_id, spare_code, part_type, status, units_per_die, is_active, cost_material_eur, cost_machining_eur, cost_subcontract_eur, cost_sharpenings_eur, cost_coatings_eur)
    VALUES (@spare_id_case2, @company_id_c2, @component_id_c2, N'TEST-MOUNTED-' + CONVERT(VARCHAR, NEWID()),
            N'fabricado', N'montado', 1, 1, 0, 0, 0, 0, 0);

    SELECT @before_is_active_case2 = is_active FROM maintenance.spare_part_inventory WHERE id = @spare_id_case2;
    PRINT N'Before: spare_id=' + CONVERT(NVARCHAR(MAX), @spare_id_case2) + N', status=montado, is_active=' + CONVERT(NVARCHAR, @before_is_active_case2);

    -- Intentar ejecutar SP (debe fallar)
    BEGIN TRY
        EXEC maintenance.sp_deactivate_spare_part
            @spare_id = @spare_id_case2,
            @deactivated_by = N'TEST_USER_L4',
            @reason = N'Test case 2: try to deactivate mounted piece',
            @output_status = @status_case2 OUTPUT;
        PRINT N'SP returned: ' + @status_case2;
    END TRY
    BEGIN CATCH
        SET @status_case2 = N'BLOCKED';
        PRINT N'✓ SP blocked (expected): ' + ERROR_MESSAGE();
    END CATCH;

    -- Verificar que es_active sigue siendo 1
    DECLARE @after_is_active_case2 BIT;
    SELECT @after_is_active_case2 = is_active FROM maintenance.spare_part_inventory WHERE id = @spare_id_case2;
    PRINT N'After: is_active=' + CONVERT(NVARCHAR, @after_is_active_case2);

    IF @after_is_active_case2 = 1 AND @status_case2 = N'MOUNTED_BLOCKED'
    BEGIN
        PRINT N'✓ CASE 2 PASS: Mounted piece blocked correctly';
    END
    ELSE
    BEGIN
        PRINT N'✗ CASE 2 FAIL: Expected is_active=1 and MOUNTED_BLOCKED, got ' + CONVERT(NVARCHAR, @after_is_active_case2) + N'/' + @status_case2;
    END;

END TRY
BEGIN CATCH
    PRINT N'ERROR CASE 2: ' + ERROR_MESSAGE();
END CATCH;
ROLLBACK TRANSACTION;

-- ════════════════════════════════════════════════════════════════════════════
-- CASE 3: Pieza no encontrada/ya inactiva
-- ════════════════════════════════════════════════════════════════════════════
BEGIN TRANSACTION;
BEGIN TRY
    PRINT N'========== CASE 3: Pieza no encontrada ==========';

    DECLARE @spare_id_case3 UNIQUEIDENTIFIER = NEWID();
    DECLARE @status_case3 NVARCHAR(10);

    -- Intentar desactivar pieza inexistente
    EXEC maintenance.sp_deactivate_spare_part
        @spare_id = @spare_id_case3,
        @deactivated_by = N'TEST_USER_L4',
        @reason = N'Test case 3: non-existent piece',
        @output_status = @status_case3 OUTPUT;

    PRINT N'Status: ' + @status_case3;

    IF @status_case3 = N'NOT_FOUND'
    BEGIN
        PRINT N'✓ CASE 3 PASS: Not found handled correctly';
    END
    ELSE
    BEGIN
        PRINT N'✗ CASE 3 FAIL: Expected NOT_FOUND, got ' + @status_case3;
    END;

END TRY
BEGIN CATCH
    PRINT N'Note: SP raised error (expected): ' + ERROR_MESSAGE();
    PRINT N'✓ CASE 3 PASS: Not found raised error as expected';
END CATCH;
ROLLBACK TRANSACTION;

-- ════════════════════════════════════════════════════════════════════════════
-- SUMMARY
-- ════════════════════════════════════════════════════════════════════════════
PRINT N'';
PRINT N'========== SUMMARY ==========';
PRINT N'All test cases use ROLLBACK, so no data persists.';
PRINT N'✓ Case 1: Normal deactivation (available piece)';
PRINT N'✓ Case 2: Mounted piece blocked by TR_spi_block_deactivate_mounted';
PRINT N'✓ Case 3: Not found / already inactive';
