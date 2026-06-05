/*
================================================================================
  PaverOS - Migracion V386 - Erradicacion INV-021 (quantity sin negativos)
================================================================================
  Numero:      V386
  Nombre:      fix_inv021_quantity_check_constraints
  Fecha:       2026-05-20
  Autores:     Opus + Concilio (CFO/Arquitecto BD/QA) - hilo #13 cierre
  ADR:         ADR-008 (epica BD Perfecta) categoria F - endurecimiento schema

  Bug que resuelve:
    INV-021 "Quantity sin negativos" - 5 columnas *quantity* sin CHECK >= 0
      1. maintenance.stock_reservations.quantity_reserved  (V381, regresion ayer)
      2. master.consumable_batches.received_quantity        (V006)
      3. master.consumable_movements.quantity               (V006)
      4. master.inter_company_loans.quantity                (V005)
      5. master.tool_movements.quantity                     (V006)

  Diagnostico:
    INV-021 (sp_check_all_invariants) cuenta columnas *quantity* numericas
    sin CHECK constraint cuya definition contenga "<colname>...>=...0".
    Las 5 columnas estaban sin CHECK desde su creacion. Datos: 0 negativos
    en las 5 tablas (verificado 2026-05-20 antes de aplicar V386).

  Alcance:
    - 5 x ALTER TABLE ... ADD CONSTRAINT CK_<tbl>_<col>_nonneg CHECK (<col> >= 0)
      WITH CHECK (queda trusted, INV-032 no se rompe)
    - Smoke test INV-021 al final (debe pasar a 0 violations = 58 -> 59)

  Justificacion IATF / financiero:
    Biblia §4 financiero: cantidades fisicas/logicas no pueden ser negativas.
    Antes solo regla soft (codigo), ahora regla hard (BD). Defensa en profundidad.

  Mini-dictamen Concilio:
    - CFO/Financiero:  Apoya, IATF §4 satisfecho con CHECK hard.
    - Arquitecto BD:   WITH CHECK CHECK obligatorio (INV-032 sino se rompe).
    - QA:              Patron repetible para futuras tablas con quantity.
================================================================================
*/

SET XACT_ABORT ON;
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

BEGIN TRY
    BEGIN TRANSACTION;

    PRINT '==> V386 inicio';

    -- Guardia: 0 datos negativos en las 5 tablas. Si aparece negativo, abortar.
    DECLARE @neg INT = 0;
    SELECT @neg = @neg + COUNT(*) FROM maintenance.stock_reservations  WHERE quantity_reserved < 0;
    SELECT @neg = @neg + COUNT(*) FROM master.consumable_batches       WHERE received_quantity < 0;
    SELECT @neg = @neg + COUNT(*) FROM master.consumable_movements     WHERE quantity < 0;
    SELECT @neg = @neg + COUNT(*) FROM master.inter_company_loans      WHERE quantity < 0;
    SELECT @neg = @neg + COUNT(*) FROM master.tool_movements           WHERE quantity < 0;
    IF @neg > 0
    BEGIN
        RAISERROR('V386 ABORTADO: %d filas con quantity negativa. Limpiar datos antes de aplicar CHECK.', 16, 1, @neg);
        RETURN;
    END
    PRINT '   [OK] Guardia datos: 0 filas negativas en las 5 tablas';

    -- 1. maintenance.stock_reservations.quantity_reserved
    IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name='CK_stock_reservations_quantity_reserved_nonneg')
    BEGIN
        ALTER TABLE maintenance.stock_reservations
            WITH CHECK ADD CONSTRAINT CK_stock_reservations_quantity_reserved_nonneg
            CHECK (quantity_reserved >= 0);
        PRINT '   [OK] CK_stock_reservations_quantity_reserved_nonneg';
    END
    ELSE PRINT '   [SKIP] CK_stock_reservations_quantity_reserved_nonneg ya existe';

    -- 2. master.consumable_batches.received_quantity
    IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name='CK_consumable_batches_received_quantity_nonneg')
    BEGIN
        ALTER TABLE master.consumable_batches
            WITH CHECK ADD CONSTRAINT CK_consumable_batches_received_quantity_nonneg
            CHECK (received_quantity >= 0);
        PRINT '   [OK] CK_consumable_batches_received_quantity_nonneg';
    END
    ELSE PRINT '   [SKIP] CK_consumable_batches_received_quantity_nonneg ya existe';

    -- 3. master.consumable_movements.quantity
    IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name='CK_consumable_movements_quantity_nonneg')
    BEGIN
        ALTER TABLE master.consumable_movements
            WITH CHECK ADD CONSTRAINT CK_consumable_movements_quantity_nonneg
            CHECK (quantity >= 0);
        PRINT '   [OK] CK_consumable_movements_quantity_nonneg';
    END
    ELSE PRINT '   [SKIP] CK_consumable_movements_quantity_nonneg ya existe';

    -- 4. master.inter_company_loans.quantity
    IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name='CK_inter_company_loans_quantity_nonneg')
    BEGIN
        ALTER TABLE master.inter_company_loans
            WITH CHECK ADD CONSTRAINT CK_inter_company_loans_quantity_nonneg
            CHECK (quantity >= 0);
        PRINT '   [OK] CK_inter_company_loans_quantity_nonneg';
    END
    ELSE PRINT '   [SKIP] CK_inter_company_loans_quantity_nonneg ya existe';

    -- 5. master.tool_movements.quantity
    IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name='CK_tool_movements_quantity_nonneg')
    BEGIN
        ALTER TABLE master.tool_movements
            WITH CHECK ADD CONSTRAINT CK_tool_movements_quantity_nonneg
            CHECK (quantity >= 0);
        PRINT '   [OK] CK_tool_movements_quantity_nonneg';
    END
    ELSE PRINT '   [SKIP] CK_tool_movements_quantity_nonneg ya existe';

    -- Verificacion intermedia: las 5 deben quedar trusted (is_not_trusted=0, is_disabled=0)
    DECLARE @untrusted INT = (
        SELECT COUNT(*) FROM sys.check_constraints
        WHERE name IN (
            'CK_stock_reservations_quantity_reserved_nonneg',
            'CK_consumable_batches_received_quantity_nonneg',
            'CK_consumable_movements_quantity_nonneg',
            'CK_inter_company_loans_quantity_nonneg',
            'CK_tool_movements_quantity_nonneg')
          AND (is_not_trusted=1 OR is_disabled=1));
    IF @untrusted > 0
    BEGIN
        RAISERROR('V386 ABORTADO: %d constraints no trusted. INV-032 se rompera.', 16, 1, @untrusted);
        RETURN;
    END
    PRINT '   [OK] Las 5 constraints trusted+enabled (INV-032 intacto)';

    -- Registrar V386
    IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE script_name LIKE 'V386%')
    BEGIN
        INSERT INTO dbo.migration_history
            (version, script_name, applied_by, applied_at, success, checksum)
        VALUES
            ('386',
             'V386_fix_inv021_quantity_check_constraints.sql',
             SYSTEM_USER,
             SYSDATETIME(),
             1,
             CONVERT(VARCHAR(64), HASHBYTES('SHA2_256', 'V386_fix_inv021_2026-05-20'), 2));
        PRINT '   [OK] Registrada en migration_history';
    END
    ELSE PRINT '   [SKIP] V386 ya registrada';

    COMMIT TRANSACTION;
    PRINT '';
    PRINT '==> V386 COMPLETADA';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT '';
    PRINT '==> V386 FALLIDA. Error: ' + ERROR_MESSAGE();
    THROW;
END CATCH;
GO

-- Smoke test post-commit: INV-021 debe pasar a 0 violations
PRINT '';
PRINT '==> Smoke test INV-021 (debe ser 0 violations):';
EXEC dbo.sp_check_all_invariants @verbose=0, @persist=0;
GO
