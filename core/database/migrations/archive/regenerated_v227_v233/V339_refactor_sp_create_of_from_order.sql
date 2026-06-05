-- V339: Refactor commercial.sp_create_of_from_order con TRY/CATCH + transaccion
--
-- Original: sin TRY/CATCH. Si INSERT en manufacturing_orders falla, el UPDATE
-- de client_orders se commitea igual -> inconsistencia.
-- Refactor: BEGIN TRANSACTION + TRY/CATCH + ROLLBACK + log en sp_error_log.

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
USE PaverBD;
GO

PRINT '=== V339: Refactor sp_create_of_from_order ===';
GO

CREATE OR ALTER PROCEDURE commercial.sp_create_of_from_order
    @order_id UNIQUEIDENTIFIER,
    @created_by UNIQUEIDENTIFIER = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @product_id UNIQUEIDENTIFIER, @die_id UNIQUEIDENTIFIER, @quantity INT,
            @customer_id UNIQUEIDENTIFIER, @order_code NVARCHAR(30), @order_status NVARCHAR(30),
            @existing_of_id UNIQUEIDENTIFIER, @company_id UNIQUEIDENTIFIER;

    BEGIN TRY
        -- Read with explicit lock to avoid race
        SELECT @product_id = product_id, @die_id = die_id, @quantity = quantity,
               @customer_id = customer_id, @order_code = order_code, @order_status = status,
               @existing_of_id = of_id, @company_id = company_id
        FROM commercial.client_orders WITH (UPDLOCK, HOLDLOCK)
        WHERE id = @order_id AND is_active = 1;

        IF @order_code IS NULL
            THROW 51001, 'Order not found or inactive', 1;

        IF @order_status <> 'confirmado'
            THROW 51002, 'Order must be in confirmado status', 1;

        IF @existing_of_id IS NOT NULL
            THROW 51003, 'Order already has a manufacturing order', 1;

        DECLARE @of_id UNIQUEIDENTIFIER = NEWID();
        DECLARE @ym NVARCHAR(4) = FORMAT(GETUTCDATE(), 'yyMM');
        DECLARE @next_seq INT;

        SELECT @next_seq = ISNULL(MAX(TRY_CAST(RIGHT(of_number, 3) AS INT)), 0) + 1
        FROM maintenance.manufacturing_orders
        WHERE of_number LIKE 'OF-' + @ym + '-%';

        DECLARE @of_number NVARCHAR(30) = 'OF-' + @ym + '-' + RIGHT('000' + CAST(@next_seq AS NVARCHAR), 3);

        BEGIN TRANSACTION;

        INSERT INTO maintenance.manufacturing_orders (
            id, company_id, of_number, product_id, die_id, customer_id,
            batch_size, status, priority,
            created_by, created_at, is_active
        )
        VALUES (
            @of_id, @company_id, @of_number, @product_id, @die_id, @customer_id,
            @quantity, 'planificada', 3,
            @created_by, SYSUTCDATETIME(), 1
        );

        UPDATE commercial.client_orders
        SET of_id = @of_id, status = 'en_produccion', modified_at = SYSUTCDATETIME()
        WHERE id = @order_id;

        COMMIT TRANSACTION;

        SELECT @of_id AS of_id, @of_number AS of_number, @order_code AS order_code;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

        -- Log structured error
        INSERT INTO dbo.sp_error_log
            (sp_schema, sp_name, error_number, error_severity, error_state, error_line, error_message, params_json, company_id)
        VALUES (
            'commercial', 'sp_create_of_from_order',
            ERROR_NUMBER(), ERROR_SEVERITY(), ERROR_STATE(), ERROR_LINE(),
            ERROR_MESSAGE(),
            CONCAT('{"order_id":"', CAST(@order_id AS NVARCHAR(36)),
                   '","created_by":"', ISNULL(CAST(@created_by AS NVARCHAR(36)), 'null'), '"}'),
            @company_id
        );

        THROW;  -- Re-raise para que el caller sepa
    END CATCH
END;
GO

-- Eliminar marca PENDING_TRY_CATCH_REFACTOR ya que está hecho
IF EXISTS (SELECT 1 FROM sys.extended_properties WHERE major_id=OBJECT_ID('commercial.sp_create_of_from_order') AND name='PENDING_TRY_CATCH_REFACTOR')
    EXEC sys.sp_dropextendedproperty
        @name=N'PENDING_TRY_CATCH_REFACTOR',
        @level0type=N'SCHEMA', @level0name=N'commercial',
        @level1type=N'PROCEDURE', @level1name=N'sp_create_of_from_order';

-- Quitar del audit
DELETE FROM dbo.sp_quality_audit
WHERE schema_name='commercial' AND procedure_name='sp_create_of_from_order' AND issue_type='MISSING_TRY_CATCH';

-- Re-doc
EXEC sys.sp_addextendedproperty
    @name=N'MS_Description',
    @value=N'Crea OF de fabricacion desde client_order. V339: BEGIN TRY/CATCH + transaccion atomica + structured error logging.',
    @level0type=N'SCHEMA', @level0name=N'commercial',
    @level1type=N'PROCEDURE', @level1name=N'sp_create_of_from_order';

PRINT 'sp_create_of_from_order refactored OK.';
GO
