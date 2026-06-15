-- Verificación CONDUCTUAL de RLS en compliance.processing_activities
-- Crea filas de prueba en transacción y hace ROLLBACK (no persiste nada).
USE PaverBD_STAGING;
GO
SET NOCOUNT ON;
BEGIN TRAN;

IF DATABASE_PRINCIPAL_ID('rls_test_principal') IS NULL CREATE USER rls_test_principal WITHOUT LOGIN;
GRANT SELECT, INSERT ON compliance.processing_activities TO rls_test_principal;

DECLARE @A UNIQUEIDENTIFIER = NEWID(), @B UNIQUEIDENTIFIER = NEWID();

-- como admin (bypass) sembramos 1 fila de cada empresa
INSERT INTO compliance.processing_activities
 (company_id,activity_code,activity_name,purpose,legal_basis,data_subject_cats,data_categories,retention_period,security_measures,controller_name)
VALUES
 (@A,'TST-A','test A','test','consentimiento','empleados','basicos','5y','rls','ctrl A'),
 (@B,'TST-B','test B','test','consentimiento','empleados','basicos','5y','rls','ctrl B');

DECLARE @adminVe INT = (SELECT COUNT(*) FROM compliance.processing_activities WHERE activity_code IN('TST-A','TST-B'));
PRINT 'Admin (bypass) ve ambas filas sembradas: ' + CAST(@adminVe AS VARCHAR) + ' (esperado 2)';

-- ahora como usuario NO-admin con contexto de empresa A
DECLARE @veA INT, @veB INT, @blockNum INT = 0;
EXECUTE AS USER='rls_test_principal';
  EXEC sys.sp_set_session_context @key=N'user_company_id_guid', @value=@A;
  SELECT @veA = COUNT(*) FROM compliance.processing_activities WHERE activity_code IN('TST-A','TST-B');
  EXEC sys.sp_set_session_context @key=N'user_company_id_guid', @value=@B;
  SELECT @veB = COUNT(*) FROM compliance.processing_activities WHERE activity_code IN('TST-A','TST-B');
REVERT;

PRINT 'Usuario empresa A ve: ' + CAST(@veA AS VARCHAR) + ' (esperado 1 = solo TST-A)';
PRINT 'Usuario empresa B ve: ' + CAST(@veB AS VARCHAR) + ' (esperado 1 = solo TST-B)';
IF @veA = 1 AND @veB = 1 PRINT '>>> FILTER (lectura) OK: cada empresa ve solo lo suyo';
ELSE PRINT '>>> FILTER FALLO';

-- prueba de escritura cruzada: usuario A intenta insertar fila de empresa B -> BLOCK 33504
BEGIN TRY
  EXECUTE AS USER='rls_test_principal';
    EXEC sys.sp_set_session_context @key=N'user_company_id_guid', @value=@A;  -- soy A
    INSERT INTO compliance.processing_activities
     (company_id,activity_code,activity_name,purpose,legal_basis,data_subject_cats,data_categories,retention_period,security_measures,controller_name)
    VALUES (@B,'TST-X','cruzado','test','consentimiento','x','x','5y','rls','x');  -- pero marco empresa B
  REVERT;
END TRY
BEGIN CATCH
  SET @blockNum = ERROR_NUMBER();
  IF USER_NAME()='rls_test_principal' REVERT;
  PRINT 'Escritura cruzada rechazada (error ' + CAST(@blockNum AS VARCHAR) + ')';
END CATCH;
IF @blockNum = 33504 PRINT '>>> BLOCK (escritura) OK: no se puede escribir en otra empresa (error 33504)';
ELSE PRINT '>>> BLOCK no confirmado (error ' + CAST(@blockNum AS VARCHAR) + ')';

ROLLBACK TRAN;  -- no persiste NADA
PRINT 'ROLLBACK hecho — no queda ningun dato de prueba.';
GO
DROP USER IF EXISTS rls_test_principal;
GO
