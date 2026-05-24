-- Migration 200: Row Level Security (RLS)
-- Objetivo: Garantizar que usuario vea solo datos de su empresa
-- Implementacion: FILTER PREDICATE en maestras criticas

PRINT '[200] Implementando Row Level Security'

-- PASO 1: Crear funcion RLS que filtra por company_id
BEGIN TRY
    DROP FUNCTION [dbo].[fn_rls_company_isolation]
END TRY
BEGIN CATCH
END CATCH

CREATE FUNCTION [dbo].[fn_rls_company_isolation](@company_id INT)
RETURNS TABLE WITH SCHEMABINDING AS
RETURN SELECT 1 as result
WHERE @company_id = CAST(SESSION_CONTEXT(N'company_id') AS INT)
   OR CAST(SESSION_CONTEXT(N'security_level') AS INT) >= 5  -- Admin bypass

PRINT '[200] RLS function created'

-- PASO 2: Crear security policy y agregar filtros
BEGIN TRY
    DROP SECURITY POLICY [rls_company_isolation]
END TRY
BEGIN CATCH
END CATCH

CREATE SECURITY POLICY [rls_company_isolation]

-- Tablas maestras (company_id filter)
ADD FILTER PREDICATE [dbo].[fn_rls_company_isolation]([company_id]) ON [box00_adn].[staff],
ADD FILTER PREDICATE [dbo].[fn_rls_company_isolation]([company_id]) ON [master].[machines],
ADD FILTER PREDICATE [dbo].[fn_rls_company_isolation]([company_id]) ON [engineering].[dies],
ADD FILTER PREDICATE [dbo].[fn_rls_company_isolation]([company_id]) ON [production].[production_orders],
ADD FILTER PREDICATE [dbo].[fn_rls_company_isolation]([company_id]) ON [commercial].[quotations],
ADD FILTER PREDICATE [dbo].[fn_rls_company_isolation]([company_id]) ON [commercial].[invoices],
ADD FILTER PREDICATE [dbo].[fn_rls_company_isolation]([company_id]) ON [commercial].[customers],
ADD FILTER PREDICATE [dbo].[fn_rls_company_isolation]([company_id]) ON [accounting].[asiento],

-- Tablas satélites (heredan via FK a maestra con RLS)
ADD FILTER PREDICATE [dbo].[fn_rls_company_isolation]([company_id]) ON [maintenance].[work_orders]

WITH (STATE = ON)

PRINT '[200] RLS Security Policy aplicada en maestras criticas'

-- PASO 3: Crear procedimiento para setear SESSION_CONTEXT (debe ejecutarse en login)
BEGIN TRY
    DROP PROCEDURE [dbo].[sp_set_rls_context]
END TRY
BEGIN CATCH
END CATCH

CREATE PROCEDURE [dbo].[sp_set_rls_context]
    @user_id INT,
    @company_id INT,
    @security_level INT
AS BEGIN
    SET NOCOUNT ON

    -- Establecer variables de sesion para RLS filter
    EXEC sys.sp_set_session_context @key=N'user_id', @value=@user_id
    EXEC sys.sp_set_session_context @key=N'company_id', @value=@company_id
    EXEC sys.sp_set_session_context @key=N'security_level', @value=@security_level

    PRINT CONCAT('[RLS] Context set for user ', @user_id, ' in company ', @company_id, ', level ', @security_level)
END

PRINT '[200] RLS setup procedure created - call sp_set_rls_context on login'

PRINT '[200] Row Level Security implementada exitosamente'
