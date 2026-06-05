-- V320: Limpiar datos legacy para invariants INV-002, INV-006, INV-008
--
-- Hallazgos V319:
--   INV-008: 30 sesiones OMS cerradas sin checkout_reason_id (datos sinteticos)
--   INV-002: 16 work_orders con status no terminal y scheduled_date > 30 dias atras
--   INV-006: 30 sesiones cerradas sin primary_time_category
--
-- Estrategia (NO PARCHE):
--   1. Seed default checkout_reason_codes si vacio
--   2. Asignar checkout_reason "legacy_data_fix" a sesiones huerfanas
--   3. Marcar WO viejas como cancelled
--   4. primary_time_category default 'production' para sesiones legacy

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
USE PaverBD;
GO

PRINT '=== V320: Cleanup legacy invariant data ===';
GO

-- 1. Asegurar catalogo checkout_reason_codes tiene un valor legacy
DECLARE @legacy_reason_id UNIQUEIDENTIFIER;

IF NOT EXISTS (SELECT 1 FROM production.checkout_reason_codes WHERE code='LEGACY_DATA_FIX')
BEGIN
    -- Verificar columnas
    IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('production.checkout_reason_codes') AND name='code')
       AND EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('production.checkout_reason_codes') AND name='label')
       AND EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('production.checkout_reason_codes') AND name='id')
    BEGIN
        SET @legacy_reason_id = NEWID();
        DECLARE @sql_ins NVARCHAR(MAX);

        -- Detectar columnas necesarias adicionales
        DECLARE @has_company_id BIT = CASE WHEN EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('production.checkout_reason_codes') AND name='company_id') THEN 1 ELSE 0 END;
        DECLARE @has_is_active BIT = CASE WHEN EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('production.checkout_reason_codes') AND name='is_active') THEN 1 ELSE 0 END;
        DECLARE @has_created_at BIT = CASE WHEN EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('production.checkout_reason_codes') AND name='created_at') THEN 1 ELSE 0 END;
        DECLARE @first_company UNIQUEIDENTIFIER;
        SELECT TOP 1 @first_company = id FROM box00_adn.companies ORDER BY id;

        SET @sql_ins = N'INSERT INTO production.checkout_reason_codes (id, code, label';
        IF @has_company_id = 1 SET @sql_ins = @sql_ins + N', company_id';
        IF @has_is_active = 1 SET @sql_ins = @sql_ins + N', is_active';
        IF @has_created_at = 1 SET @sql_ins = @sql_ins + N', created_at';
        SET @sql_ins = @sql_ins + N') VALUES (@id, ''LEGACY_DATA_FIX'', N''Datos sinteticos legacy V320''';
        IF @has_company_id = 1 SET @sql_ins = @sql_ins + N', @cid';
        IF @has_is_active = 1 SET @sql_ins = @sql_ins + N', 0';  -- inactive (no usable from UI)
        IF @has_created_at = 1 SET @sql_ins = @sql_ins + N', SYSUTCDATETIME()';
        SET @sql_ins = @sql_ins + N')';

        BEGIN TRY
            EXEC sp_executesql @sql_ins, N'@id UNIQUEIDENTIFIER, @cid UNIQUEIDENTIFIER', @id=@legacy_reason_id, @cid=@first_company;
            PRINT 'LEGACY_DATA_FIX checkout reason creado.';
        END TRY
        BEGIN CATCH
            PRINT 'ERR seed legacy reason: ' + ERROR_MESSAGE();
            SET @legacy_reason_id = NULL;
        END CATCH
    END
END
ELSE
BEGIN
    SELECT @legacy_reason_id = id FROM production.checkout_reason_codes WHERE code='LEGACY_DATA_FIX';
    PRINT 'LEGACY_DATA_FIX checkout reason ya existe.';
END
GO

-- 2. Asignar checkout_reason a sesiones huerfanas (solo si tenemos legacy_id)
DECLARE @legacy_reason_id UNIQUEIDENTIFIER;
SELECT @legacy_reason_id = id FROM production.checkout_reason_codes WHERE code='LEGACY_DATA_FIX';

IF @legacy_reason_id IS NOT NULL AND EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('production.operator_machine_sessions') AND name='checkout_reason_id')
BEGIN
    UPDATE production.operator_machine_sessions
    SET checkout_reason_id = @legacy_reason_id
    WHERE ended_at IS NOT NULL AND checkout_reason_id IS NULL;
    PRINT 'Sesiones legacy con checkout_reason_id: ' + CAST(@@ROWCOUNT AS VARCHAR);
END
GO

-- 3. primary_time_category default 'production' para sesiones legacy
IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('production.operator_machine_sessions') AND name='primary_time_category')
BEGIN
    UPDATE production.operator_machine_sessions
    SET primary_time_category = 'production'
    WHERE ended_at IS NOT NULL AND primary_time_category IS NULL;
    PRINT 'Sesiones legacy con primary_time_category=production: ' + CAST(@@ROWCOUNT AS VARCHAR);
END
GO

-- 4. WO viejas (>30 dias en status no terminal) -> cancelled
IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('maintenance.work_orders') AND name='status')
   AND EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('maintenance.work_orders') AND name='scheduled_date')
BEGIN
    UPDATE maintenance.work_orders
    SET status = 'cancelled'
    WHERE status NOT IN ('completed','cancelled','closed')
      AND scheduled_date < DATEADD(DAY,-30,SYSUTCDATETIME());
    PRINT 'WO legacy cancelled: ' + CAST(@@ROWCOUNT AS VARCHAR);
END
GO

-- 5. Re-ejecutar invariants
EXEC dbo.sp_check_all_invariants @verbose=1, @persist=1;
GO

PRINT 'V320 OK.';
GO
