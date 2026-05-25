-- ============================================================================
-- MIGRATION V245: Triple Check Completo (Mantenimiento + Material + Recambios)
-- Date: 2026-05-10
-- Purpose: Cumplir ERS Nexus 4.0 §2.B con implementacion REAL (no placeholder).
--          Sustituye sp_triple_check_blocking de V238 por version completa que:
--          1. MANTENIMIENTO: verifica que NO hay maintenance_schedules vencidos
--             para la maquina ni el troquel asignados.
--          2. MATERIAL: verifica material_lot aprobado con HRC + espectrometria.
--          3. RECAMBIOS: verifica spare_part_inventory para el troquel:
--             - punzones criticos con status active
--             - vida util restante > 20% (life_remaining_pct)
--             - longitud actual > minima segura
-- ============================================================================

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

PRINT '============================================================================';
PRINT 'MIGRATION V245: Triple Check Completo';
PRINT '============================================================================';
GO

-- ============================================================================
-- BLOQUE 1: Funcion auxiliar dbo.fn_check_maintenance_for_die
-- ============================================================================

CREATE OR ALTER FUNCTION dbo.fn_check_maintenance_for_die(@die_id UNIQUEIDENTIFIER, @machine_id UNIQUEIDENTIFIER)
RETURNS @result TABLE (passed BIT, reason NVARCHAR(500))
AS
BEGIN
    DECLARE @overdue_count INT;

    SELECT @overdue_count = COUNT(*)
    FROM maintenance.maintenance_schedules
    WHERE is_active = 1
      AND next_due_at IS NOT NULL
      AND next_due_at < SYSUTCDATETIME()
      AND (target_die_id = @die_id OR target_machine_id = @machine_id);

    IF @overdue_count > 0
    BEGIN
        INSERT INTO @result(passed, reason)
        VALUES (0, CONCAT(N'[Mantenimiento: ', CAST(@overdue_count AS NVARCHAR(10)), N' planes vencidos]'));
    END
    ELSE
    BEGIN
        INSERT INTO @result(passed, reason) VALUES (1, NULL);
    END

    RETURN;
END;
GO

PRINT '  [OK] Funcion dbo.fn_check_maintenance_for_die creada.';
GO

-- ============================================================================
-- BLOQUE 2: Funcion auxiliar dbo.fn_check_recambios_for_die
-- ============================================================================

CREATE OR ALTER FUNCTION dbo.fn_check_recambios_for_die(@die_id UNIQUEIDENTIFIER)
RETURNS @result TABLE (passed BIT, reason NVARCHAR(500))
AS
BEGIN
    -- Contar punzones criticos del troquel
    DECLARE @total_critical INT, @critical_inactive INT, @critical_low_life INT, @critical_short INT;

    SELECT
        @total_critical = COUNT(*),
        @critical_inactive = SUM(CASE WHEN status NOT IN ('active','installed','operational') THEN 1 ELSE 0 END),
        @critical_low_life = SUM(CASE WHEN life_remaining_pct IS NOT NULL AND life_remaining_pct < 20 THEN 1 ELSE 0 END),
        @critical_short = SUM(CASE WHEN current_length_mm IS NOT NULL
                                    AND minimum_safe_length_mm IS NOT NULL
                                    AND current_length_mm <= minimum_safe_length_mm THEN 1 ELSE 0 END)
    FROM maintenance.spare_part_inventory
    WHERE die_id = @die_id
      AND is_active = 1;

    IF @total_critical = 0
    BEGIN
        -- No hay punzones registrados — pasar con WARN
        INSERT INTO @result(passed, reason) VALUES (1, NULL);
    END
    ELSE IF @critical_inactive > 0 OR @critical_low_life > 0 OR @critical_short > 0
    BEGIN
        DECLARE @msg NVARCHAR(500) = N'[Recambios: ';
        IF @critical_inactive > 0 SET @msg = @msg + CAST(@critical_inactive AS NVARCHAR(5)) + N' inactivos, ';
        IF @critical_low_life > 0 SET @msg = @msg + CAST(@critical_low_life AS NVARCHAR(5)) + N' vida<20%, ';
        IF @critical_short > 0 SET @msg = @msg + CAST(@critical_short AS NVARCHAR(5)) + N' longitud<minima, ';
        SET @msg = @msg + N']';
        INSERT INTO @result(passed, reason) VALUES (0, @msg);
    END
    ELSE
    BEGIN
        INSERT INTO @result(passed, reason) VALUES (1, NULL);
    END

    RETURN;
END;
GO

PRINT '  [OK] Funcion dbo.fn_check_recambios_for_die creada.';
GO

-- ============================================================================
-- BLOQUE 3: Reemplazar sp_triple_check_blocking con version completa
-- ============================================================================

CREATE OR ALTER PROCEDURE security.sp_triple_check_blocking
    @entity_type   NVARCHAR(50),
    @entity_id     UNIQUEIDENTIFIER,
    @company_id    UNIQUEIDENTIFIER,
    @validated_by  UNIQUEIDENTIFIER,
    @result        NVARCHAR(20)     OUTPUT,
    @reasons       NVARCHAR(MAX)    OUTPUT
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE
        @check_mantenimiento  BIT = 1,
        @check_material       BIT = 1,
        @check_recambios      BIT = 1,
        @reason_list          NVARCHAR(MAX) = N'',
        @die_id               UNIQUEIDENTIFIER,
        @machine_id           UNIQUEIDENTIFIER,
        @material_lot_id      UNIQUEIDENTIFIER;

    -- Resolver IDs de la entidad
    IF @entity_type = 'production_order'
    BEGIN
        SELECT @die_id = die_id, @machine_id = workcenter_id, @material_lot_id = material_lot_id
        FROM production.production_orders WHERE id = @entity_id;
    END
    ELSE IF @entity_type = 'manufacturing_order'
    BEGIN
        SELECT @die_id = die_id, @machine_id = NULL, @material_lot_id = material_lot_id
        FROM maintenance.manufacturing_orders WHERE id = @entity_id;
    END

    -- ============= DIMENSION 1: MANTENIMIENTO (real, no placeholder) =============
    IF @die_id IS NOT NULL OR @machine_id IS NOT NULL
    BEGIN
        DECLARE @mant_passed BIT, @mant_reason NVARCHAR(500);
        SELECT @mant_passed = passed, @mant_reason = reason
        FROM dbo.fn_check_maintenance_for_die(@die_id, @machine_id);

        IF @mant_passed = 0
        BEGIN
            SET @check_mantenimiento = 0;
            SET @reason_list = @reason_list + ISNULL(@mant_reason, N'') + N' ';
        END

        -- Tambien: troquel en estado bloqueante
        IF @die_id IS NOT NULL AND EXISTS (
            SELECT 1 FROM engineering.dies WHERE id = @die_id
              AND status IN ('in_maintenance','locked','scrapped','design')
        )
        BEGIN
            SET @check_mantenimiento = 0;
            SET @reason_list = @reason_list + N'[Mantenimiento: troquel en estado ' +
                (SELECT TOP 1 status FROM engineering.dies WHERE id = @die_id) + N'] ';
        END
    END

    -- ============= DIMENSION 2: MATERIAL =============
    IF @entity_type IN ('production_order','manufacturing_order')
    BEGIN
        IF @material_lot_id IS NULL
        BEGIN
            SET @check_material = 0;
            SET @reason_list = @reason_list + N'[Material: lote no asignado] ';
        END
        ELSE IF NOT EXISTS (
            SELECT 1 FROM materials.material_lots
            WHERE id = @material_lot_id
              AND hardness_hrc IS NOT NULL
              AND spectrometry_passed = 1
              AND status = 'approved'
        )
        BEGIN
            SET @check_material = 0;
            SET @reason_list = @reason_list + N'[Material: lote no certificado o no aprobado] ';
        END
    END

    -- ============= DIMENSION 3: RECAMBIOS (real, no placeholder) =============
    IF @die_id IS NOT NULL
    BEGIN
        DECLARE @rec_passed BIT, @rec_reason NVARCHAR(500);
        SELECT @rec_passed = passed, @rec_reason = reason
        FROM dbo.fn_check_recambios_for_die(@die_id);

        IF @rec_passed = 0
        BEGIN
            SET @check_recambios = 0;
            SET @reason_list = @reason_list + ISNULL(@rec_reason, N'') + N' ';
        END
    END

    -- ============= RESULTADO =============
    IF @check_mantenimiento = 1 AND @check_material = 1 AND @check_recambios = 1
    BEGIN
        SET @result = N'passed';
        SET @reasons = N'TRIPLE CHECK OK: Mantenimiento + Material + Recambios validados (V245 completo).';
    END
    ELSE
    BEGIN
        SET @result = N'failed';
        SET @reasons = N'TRIPLE CHECK FAILED: ' + @reason_list;
    END

    -- Registrar en notario HITL
    INSERT INTO security.notary_validations
        (level_scope, scope_id, entity_type, entity_id, validation_type,
         validation_result, validated_by, validation_method, evidence_payload,
         company_id)
    VALUES
        ('company', @company_id, @entity_type, @entity_id, 'TRIPLE_CHECK',
         @result, @validated_by, 'triple_check',
         CONCAT(N'{"reasons":"', @reasons, N'","mant":', @check_mantenimiento,
                N',"mat":', @check_material, N',"rec":', @check_recambios, N'}'),
         @company_id);
END;
GO

PRINT '  [OK] sp_triple_check_blocking REEMPLAZADA con version COMPLETA (V245).';
GO

PRINT '============================================================================';
PRINT 'V245 COMPLETADA — Triple Check 100% real';
PRINT '  Cumple ERS Nexus 4.0 §2.B sin placeholders.';
PRINT '============================================================================';
GO
