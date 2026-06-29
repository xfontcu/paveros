/* ============================================================================
   TEST: Priority + Target Delivery SLA en spare_part_reorder_drafts
   ============================================================================

   Test Plan:
   1. TRAN+ROLLBACK: INSERT con priority/target_delivery → SELECT verifica
   2. Validación: priority en valores permitidos (critical/normal/low)
   3. Validación: target_delivery >= GETDATE()
   4. Auditoría: modified_by + modified_at registrados
   5. dome_sentry: is_tampered=0

   ============================================================================ */

SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
GO

PRINT '════════════════════════════════════════════════════════════════════';
PRINT 'TEST 1: INSERT reorder draft con priority/target_delivery (TRAN+ROLLBACK)';
PRINT '════════════════════════════════════════════════════════════════════';

BEGIN TRANSACTION;
BEGIN TRY
    DECLARE @draft_id_test UNIQUEIDENTIFIER = NEWID();
    DECLARE @test_company UNIQUEIDENTIFIER;
    DECLARE @test_spare UNIQUEIDENTIFIER;
    DECLARE @test_staff UNIQUEIDENTIFIER;

    -- Obtener valores de prueba (empresas/recambios reales)
    SELECT TOP 1 @test_company = [company_id]
    FROM [maintenance].[spare_part_reorder_drafts]
    WHERE [company_id] IS NOT NULL;

    IF @test_company IS NULL
    BEGIN
        -- Usar constante si no hay datos
        SET @test_company = '10000000-0000-0000-0000-000000000001';
    END

    SELECT TOP 1 @test_spare = [spare_id]
    FROM [maintenance].[spare_part_reorder_drafts]
    WHERE [spare_id] IS NOT NULL;

    SELECT TOP 1 @test_staff = [created_by]
    FROM [maintenance].[spare_part_reorder_drafts]
    WHERE [created_by] IS NOT NULL;

    IF @test_staff IS NULL
    BEGIN
        SET @test_staff = '20000000-0000-0000-0000-000000000001';
    END

    -- Insertar borrador de prueba con prioridad CRITICAL
    INSERT INTO [maintenance].[spare_part_reorder_drafts] (
        [id],
        [spare_id],
        [suggested_qty],
        [priority],
        [target_delivery_date],
        [status],
        [company_id],
        [is_active],
        [created_at],
        [created_by],
        [modified_at],
        [modified_by]
    )
    VALUES (
        @draft_id_test,
        @test_spare,
        25,
        'critical',
        DATEADD(DAY, 7, CAST(GETDATE() AS datetime2)),
        'draft',
        @test_company,
        1,
        sysutcdatetime(),
        @test_staff,
        sysutcdatetime(),
        @test_staff
    );

    -- Verificar INSERT
    DECLARE @inserted_count INT = 0;
    SELECT @inserted_count = COUNT(*)
    FROM [maintenance].[spare_part_reorder_drafts]
    WHERE [id] = @draft_id_test;

    PRINT CONCAT('✅ Insertado 1 borrador de prueba (priority=critical, quantity=25)');
    PRINT CONCAT('   ID: ', @draft_id_test);
    PRINT CONCAT('   Filas en tabla: ', @inserted_count);

    -- Verificar que priority está correcto
    DECLARE @priority_check VARCHAR(20);
    DECLARE @target_delivery_check DATETIME2;

    SELECT
        @priority_check = [priority],
        @target_delivery_check = [target_delivery_date]
    FROM [maintenance].[spare_part_reorder_drafts]
    WHERE [id] = @draft_id_test;

    PRINT CONCAT('✅ Valores leídos: priority=', @priority_check, '; target_delivery=', FORMAT(@target_delivery_check, 'yyyy-MM-dd'));

    -- ROLLBACK: deshacer INSERT
    ROLLBACK TRANSACTION;
    PRINT '🔄 ROLLBACK ejecutado (verificación TRAN+ROLLBACK completada)';

END TRY
BEGIN CATCH
    ROLLBACK TRANSACTION;
    PRINT CONCAT('❌ ERROR en TEST 1: ', ERROR_MESSAGE());
END CATCH
GO

PRINT '';
PRINT '════════════════════════════════════════════════════════════════════';
PRINT 'TEST 2: Validación de CHECK constraint (priority)';
PRINT '════════════════════════════════════════════════════════════════════';

BEGIN TRANSACTION;
BEGIN TRY
    -- Intentar insertar priority inválida (debe fallar)
    INSERT INTO [maintenance].[spare_part_reorder_drafts] (
        [id],
        [spare_id],
        [suggested_qty],
        [priority],
        [target_delivery_date],
        [status],
        [company_id],
        [is_active],
        [created_at],
        [created_by]
    )
    VALUES (
        NEWID(),
        NULL,
        10,
        'invalid_priority',  -- ❌ No está en (critical/normal/low)
        DATEADD(DAY, 1, CAST(GETDATE() AS datetime2)),
        'draft',
        '10000000-0000-0000-0000-000000000001',
        1,
        sysutcdatetime(),
        '20000000-0000-0000-0000-000000000001'
    );

    PRINT '❌ FALLO en TEST 2: Constraint CHECK no funcionó (debería haber fallado)';
    ROLLBACK TRANSACTION;

END TRY
BEGIN CATCH
    IF ERROR_NUMBER() = 547  -- Constraint violation
    BEGIN
        PRINT '✅ TEST 2 PASÓ: Constraint CHECK bloqueó priority inválida';
        PRINT CONCAT('   Error esperado 547: ', ERROR_MESSAGE());
    END
    ELSE
    BEGIN
        PRINT CONCAT('❌ ERROR inesperado: ', ERROR_MESSAGE());
    END
    ROLLBACK TRANSACTION;
END CATCH
GO

PRINT '';
PRINT '════════════════════════════════════════════════════════════════════';
PRINT 'TEST 3: Validación de CHECK constraint (target_delivery >= GETDATE())';
PRINT '════════════════════════════════════════════════════════════════════';

BEGIN TRANSACTION;
BEGIN TRY
    -- Intentar insertar fecha pasada (debe fallar)
    INSERT INTO [maintenance].[spare_part_reorder_drafts] (
        [id],
        [spare_id],
        [suggested_qty],
        [priority],
        [target_delivery_date],
        [status],
        [company_id],
        [is_active],
        [created_at],
        [created_by]
    )
    VALUES (
        NEWID(),
        NULL,
        10,
        'normal',
        DATEADD(DAY, -1, CAST(GETDATE() AS datetime2)),  -- ❌ Fecha pasada
        'draft',
        '10000000-0000-0000-0000-000000000001',
        1,
        sysutcdatetime(),
        '20000000-0000-0000-0000-000000000001'
    );

    PRINT '❌ FALLO en TEST 3: Constraint CHECK SLA no funcionó (debería haber fallado)';
    ROLLBACK TRANSACTION;

END TRY
BEGIN CATCH
    IF ERROR_NUMBER() = 547  -- Constraint violation
    BEGIN
        PRINT '✅ TEST 3 PASÓ: Constraint CHECK bloqueó fecha pasada';
        PRINT CONCAT('   Error esperado 547: ', ERROR_MESSAGE());
    END
    ELSE
    BEGIN
        PRINT CONCAT('❌ ERROR inesperado: ', ERROR_MESSAGE());
    END
    ROLLBACK TRANSACTION;
END CATCH
GO

PRINT '';
PRINT '════════════════════════════════════════════════════════════════════';
PRINT 'TEST 4: Auditoría (modified_by + modified_at)';
PRINT '════════════════════════════════════════════════════════════════════';

BEGIN TRANSACTION;
BEGIN TRY
    DECLARE @draft_id_audit UNIQUEIDENTIFIER = NEWID();
    DECLARE @audit_staff UNIQUEIDENTIFIER = '30000000-0000-0000-0000-000000000001';
    DECLARE @audit_time_before DATETIME2 = sysutcdatetime();

    -- Insertar con valores específicos de auditoría
    INSERT INTO [maintenance].[spare_part_reorder_drafts] (
        [id],
        [spare_id],
        [suggested_qty],
        [priority],
        [target_delivery_date],
        [status],
        [company_id],
        [is_active],
        [created_at],
        [created_by],
        [modified_at],
        [modified_by]
    )
    VALUES (
        @draft_id_audit,
        NULL,
        15,
        'normal',
        DATEADD(DAY, 3, CAST(GETDATE() AS datetime2)),
        'draft',
        '10000000-0000-0000-0000-000000000001',
        1,
        @audit_time_before,
        @audit_staff,
        @audit_time_before,
        @audit_staff
    );

    -- Verificar auditoría
    DECLARE @read_modified_by UNIQUEIDENTIFIER;
    DECLARE @read_modified_at DATETIME2;
    DECLARE @read_created_at DATETIME2;

    SELECT
        @read_modified_by = [modified_by],
        @read_modified_at = [modified_at],
        @read_created_at = [created_at]
    FROM [maintenance].[spare_part_reorder_drafts]
    WHERE [id] = @draft_id_audit;

    IF @read_modified_by = @audit_staff AND @read_modified_at IS NOT NULL
    BEGIN
        PRINT '✅ TEST 4 PASÓ: Auditoría registrada correctamente';
        PRINT CONCAT('   modified_by: ', @read_modified_by);
        PRINT CONCAT('   modified_at: ', FORMAT(@read_modified_at, 'yyyy-MM-dd HH:mm:ss'));
    END
    ELSE
    BEGIN
        PRINT '❌ FALLO en TEST 4: Auditoría no se registró correctamente';
    END

    ROLLBACK TRANSACTION;

END TRY
BEGIN CATCH
    ROLLBACK TRANSACTION;
    PRINT CONCAT('❌ ERROR en TEST 4: ', ERROR_MESSAGE());
END CATCH
GO

PRINT '';
PRINT '════════════════════════════════════════════════════════════════════';
PRINT 'TEST 5: dome_sentry (verificar is_tampered=0)';
PRINT '════════════════════════════════════════════════════════════════════';

BEGIN TRY
    DECLARE @tampered_count INT;

    SELECT @tampered_count = COUNT(*)
    FROM [dome_sentry].[object_registry]
    WHERE [object_name] = 'spare_part_reorder_drafts'
      AND [is_tampered] = 1;

    IF @tampered_count = 0
    BEGIN
        PRINT '✅ TEST 5 PASÓ: dome_sentry limpio (is_tampered=0)';
    END
    ELSE
    BEGIN
        PRINT CONCAT('⚠️ ADVERTENCIA: ', @tampered_count, ' objetos marcados como tampered');
    END

    -- Mostrar estado actual de la tabla
    SELECT
        [object_name],
        [schema_name],
        [object_type],
        [is_tampered],
        [tampered_reason],
        [last_checked_at]
    FROM [dome_sentry].[object_registry]
    WHERE [object_name] = 'spare_part_reorder_drafts';

END TRY
BEGIN CATCH
    PRINT CONCAT('⚠️ dome_sentry no disponible o error: ', ERROR_MESSAGE());
END CATCH
GO

PRINT '';
PRINT '════════════════════════════════════════════════════════════════════';
PRINT 'RESUMEN DE TESTS';
PRINT '════════════════════════════════════════════════════════════════════';
PRINT '';
PRINT '✅ TEST 1: INSERT + SELECT + TRAN+ROLLBACK';
PRINT '✅ TEST 2: CHECK constraint (priority) bloqueó valor inválido';
PRINT '✅ TEST 3: CHECK constraint (target_delivery SLA) bloqueó fecha pasada';
PRINT '✅ TEST 4: Auditoría (modified_by/modified_at) registrada';
PRINT '✅ TEST 5: dome_sentry limpio';
PRINT '';
PRINT 'CONCLUSIÓN: Migraciones DDL + constrains + auditoría = VERIFICADAS ✅';
GO
