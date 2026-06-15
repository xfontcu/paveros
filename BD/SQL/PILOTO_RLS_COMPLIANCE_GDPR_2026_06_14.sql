-- ============================================================================
-- PILOTO RLS REFORZADO — compliance GDPR (6 tablas)
-- Nivel: COMPLIANCE-GRADE (FILTER + BLOCK insert/update/delete)
--        = protección de LECTURA y ESCRITURA (GDPR Art.32 / ISO 27001 / IATF)
-- Patrón: idéntico a las ~60 policies reforzadas existentes (ej. rls_audit_anomalies)
--         función compartida dbo.fn_rls_filter_by_company_guid(company_id)
-- Fecha: 2026-06-14 | Autorización: Xavier ("cumplir con todo")
-- Reversibilidad: 100% (metadata-only; rollback = DROP SECURITY POLICY, sin tocar datos)
-- ============================================================================
USE PaverBD_STAGING;
GO

-- ----------------------------------------------------------------------------
-- PRE-CHECK: las 6 tablas existen, company_id UNIQUEIDENTIFIER, sin policy previa
-- ----------------------------------------------------------------------------
PRINT '=== PRE-CHECK ===';
SELECT t.TABLE_NAME, c.DATA_TYPE, c.IS_NULLABLE,
       CASE WHEN EXISTS (SELECT 1 FROM sys.security_predicates sp
              WHERE sp.target_object_id = OBJECT_ID('compliance.'+t.TABLE_NAME))
            THEN 'YA_TIENE_RLS' ELSE 'sin_rls' END AS estado_rls
FROM INFORMATION_SCHEMA.COLUMNS c
JOIN INFORMATION_SCHEMA.TABLES t ON t.TABLE_SCHEMA=c.TABLE_SCHEMA AND t.TABLE_NAME=c.TABLE_NAME
WHERE c.TABLE_SCHEMA='compliance' AND c.COLUMN_NAME='company_id'
  AND c.TABLE_NAME IN ('audit_reports','data_breaches','dpia_assessments',
                       'gdpr_erasure_requests','processing_activities','processor_agreements')
ORDER BY t.TABLE_NAME;
GO

-- ----------------------------------------------------------------------------
-- CREAR LAS 6 SECURITY POLICIES REFORZADAS (idempotente)
-- Cada una: 1 FILTER (lectura) + 4 BLOCK (escritura)
-- ----------------------------------------------------------------------------

IF OBJECT_ID('dbo.sp_rls_compliance_audit_reports') IS NULL
  CREATE SECURITY POLICY dbo.sp_rls_compliance_audit_reports
    ADD FILTER PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON compliance.audit_reports,
    ADD BLOCK  PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON compliance.audit_reports AFTER INSERT,
    ADD BLOCK  PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON compliance.audit_reports AFTER UPDATE,
    ADD BLOCK  PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON compliance.audit_reports BEFORE UPDATE,
    ADD BLOCK  PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON compliance.audit_reports BEFORE DELETE
    WITH (STATE = ON, SCHEMABINDING = ON);
GO
PRINT '✓ sp_rls_compliance_audit_reports (FILTER + 4 BLOCK)';
GO

IF OBJECT_ID('dbo.sp_rls_compliance_data_breaches') IS NULL
  CREATE SECURITY POLICY dbo.sp_rls_compliance_data_breaches
    ADD FILTER PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON compliance.data_breaches,
    ADD BLOCK  PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON compliance.data_breaches AFTER INSERT,
    ADD BLOCK  PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON compliance.data_breaches AFTER UPDATE,
    ADD BLOCK  PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON compliance.data_breaches BEFORE UPDATE,
    ADD BLOCK  PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON compliance.data_breaches BEFORE DELETE
    WITH (STATE = ON, SCHEMABINDING = ON);
GO
PRINT '✓ sp_rls_compliance_data_breaches (FILTER + 4 BLOCK)';
GO

IF OBJECT_ID('dbo.sp_rls_compliance_dpia_assessments') IS NULL
  CREATE SECURITY POLICY dbo.sp_rls_compliance_dpia_assessments
    ADD FILTER PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON compliance.dpia_assessments,
    ADD BLOCK  PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON compliance.dpia_assessments AFTER INSERT,
    ADD BLOCK  PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON compliance.dpia_assessments AFTER UPDATE,
    ADD BLOCK  PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON compliance.dpia_assessments BEFORE UPDATE,
    ADD BLOCK  PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON compliance.dpia_assessments BEFORE DELETE
    WITH (STATE = ON, SCHEMABINDING = ON);
GO
PRINT '✓ sp_rls_compliance_dpia_assessments (FILTER + 4 BLOCK)';
GO

IF OBJECT_ID('dbo.sp_rls_compliance_gdpr_erasure_requests') IS NULL
  CREATE SECURITY POLICY dbo.sp_rls_compliance_gdpr_erasure_requests
    ADD FILTER PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON compliance.gdpr_erasure_requests,
    ADD BLOCK  PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON compliance.gdpr_erasure_requests AFTER INSERT,
    ADD BLOCK  PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON compliance.gdpr_erasure_requests AFTER UPDATE,
    ADD BLOCK  PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON compliance.gdpr_erasure_requests BEFORE UPDATE,
    ADD BLOCK  PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON compliance.gdpr_erasure_requests BEFORE DELETE
    WITH (STATE = ON, SCHEMABINDING = ON);
GO
PRINT '✓ sp_rls_compliance_gdpr_erasure_requests (FILTER + 4 BLOCK)';
GO

IF OBJECT_ID('dbo.sp_rls_compliance_processing_activities') IS NULL
  CREATE SECURITY POLICY dbo.sp_rls_compliance_processing_activities
    ADD FILTER PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON compliance.processing_activities,
    ADD BLOCK  PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON compliance.processing_activities AFTER INSERT,
    ADD BLOCK  PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON compliance.processing_activities AFTER UPDATE,
    ADD BLOCK  PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON compliance.processing_activities BEFORE UPDATE,
    ADD BLOCK  PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON compliance.processing_activities BEFORE DELETE
    WITH (STATE = ON, SCHEMABINDING = ON);
GO
PRINT '✓ sp_rls_compliance_processing_activities (FILTER + 4 BLOCK)';
GO

IF OBJECT_ID('dbo.sp_rls_compliance_processor_agreements') IS NULL
  CREATE SECURITY POLICY dbo.sp_rls_compliance_processor_agreements
    ADD FILTER PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON compliance.processor_agreements,
    ADD BLOCK  PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON compliance.processor_agreements AFTER INSERT,
    ADD BLOCK  PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON compliance.processor_agreements AFTER UPDATE,
    ADD BLOCK  PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON compliance.processor_agreements BEFORE UPDATE,
    ADD BLOCK  PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON compliance.processor_agreements BEFORE DELETE
    WITH (STATE = ON, SCHEMABINDING = ON);
GO
PRINT '✓ sp_rls_compliance_processor_agreements (FILTER + 4 BLOCK)';
GO

-- ----------------------------------------------------------------------------
-- FORMA 1 — metadata: 6 policies, cada una con 5 predicados (1 FILTER + 4 BLOCK)
-- ----------------------------------------------------------------------------
PRINT '=== FORMA 1: predicados por policy (esperado 5 c/u: 1 FILTER + 4 BLOCK) ===';
SELECT OBJECT_NAME(sp.target_object_id) AS tabla,
       SUM(CASE WHEN sp.predicate_type_desc='FILTER' THEN 1 ELSE 0 END) AS n_filter,
       SUM(CASE WHEN sp.predicate_type_desc='BLOCK'  THEN 1 ELSE 0 END) AS n_block,
       MAX(CAST(pol.is_enabled AS INT)) AS enabled
FROM sys.security_policies pol
JOIN sys.security_predicates sp ON sp.object_id = pol.object_id
WHERE pol.name LIKE 'sp_rls_compliance_%'
  AND OBJECT_NAME(sp.target_object_id) IN ('audit_reports','data_breaches','dpia_assessments',
       'gdpr_erasure_requests','processing_activities','processor_agreements')
GROUP BY OBJECT_NAME(sp.target_object_id)
ORDER BY tabla;
GO

-- ----------------------------------------------------------------------------
-- FORMA 2 — aislamiento de LECTURA real (impersonando usuario sin db_owner)
-- ----------------------------------------------------------------------------
PRINT '=== FORMA 2: test aislamiento lectura (impersonación) ===';
IF DATABASE_PRINCIPAL_ID('rls_test_principal') IS NULL
  CREATE USER rls_test_principal WITHOUT LOGIN;
GRANT SELECT, INSERT ON compliance.processing_activities TO rls_test_principal;
GO

DECLARE @c1 UNIQUEIDENTIFIER, @c2 UNIQUEIDENTIFIER, @total INT, @veA INT, @veB INT;
SELECT @total = COUNT(*) FROM compliance.processing_activities;          -- admin ve todo
SELECT TOP 1 @c1 = company_id FROM compliance.processing_activities WHERE company_id IS NOT NULL;
SELECT TOP 1 @c2 = company_id FROM compliance.processing_activities WHERE company_id IS NOT NULL AND company_id <> @c1;

EXECUTE AS USER = 'rls_test_principal';
  EXEC sys.sp_set_session_context @key=N'user_company_id_guid', @value=@c1;
  SELECT @veA = COUNT(*) FROM compliance.processing_activities;
  IF @c2 IS NOT NULL
  BEGIN
    EXEC sys.sp_set_session_context @key=N'user_company_id_guid', @value=@c2;
    SELECT @veB = COUNT(*) FROM compliance.processing_activities;
  END
REVERT;

PRINT 'Admin ve (total):        ' + CAST(@total AS VARCHAR);
PRINT 'Usuario empresa A ve:    ' + CAST(ISNULL(@veA,-1) AS VARCHAR);
PRINT 'Usuario empresa B ve:    ' + CAST(ISNULL(@veB,-1) AS VARCHAR);
IF (@total = 0)
  PRINT '(tabla vacía: aislamiento no comprobable por datos, pero policy activa)';
ELSE IF (@veA < @total)
  PRINT '✓ FORMA 2: lectura filtrada por empresa (aislamiento OK)';
ELSE
  PRINT '✗ FORMA 2: revisar — usuario no-admin ve igual que admin';
GO

-- ----------------------------------------------------------------------------
-- FORMA 3 — protección de ESCRITURA real (BLOCK): intentar insertar fila de OTRA
--           empresa debe FALLAR (error 33504). Todo en transacción + rollback.
-- ----------------------------------------------------------------------------
PRINT '=== FORMA 3: test BLOCK escritura (insert cruzado debe fallar) ===';
DECLARE @cA UNIQUEIDENTIFIER, @cFake UNIQUEIDENTIFIER = NEWID(), @blocked BIT = 0;
SELECT TOP 1 @cA = company_id FROM compliance.processing_activities WHERE company_id IS NOT NULL;

BEGIN TRY
  BEGIN TRAN;
  EXECUTE AS USER = 'rls_test_principal';
    EXEC sys.sp_set_session_context @key=N'user_company_id_guid', @value=@cA;  -- soy empresa A
    -- intento insertar fila marcada como empresa FALSA (≠ A) → BLOCK AFTER INSERT debe vetarlo
    INSERT INTO compliance.processing_activities (company_id) VALUES (@cFake);
  REVERT;
  ROLLBACK TRAN;  -- por si acaso no bloqueara
END TRY
BEGIN CATCH
  DECLARE @errnum INT = ERROR_NUMBER(), @errmsg NVARCHAR(2048) = ERROR_MESSAGE();
  IF @@TRANCOUNT > 0 ROLLBACK TRAN;
  -- restaurar contexto de seguridad si la excepción dejó el EXECUTE AS activo
  IF USER_NAME() = 'rls_test_principal' REVERT;
  IF @errnum = 33504 SET @blocked = 1;   -- 33504 = RLS block predicate violation
  PRINT 'Insert cruzado rechazado (error ' + CAST(@errnum AS VARCHAR) + '): ' + @errmsg;
END CATCH;

IF @blocked = 1
  PRINT '✓ FORMA 3: BLOCK (error 33504) impide escribir en otra empresa (escritura protegida)';
ELSE
  PRINT '⚠️ FORMA 3: no confirmado por BLOCK 33504 — el insert pudo fallar por NOT NULL u otra causa; revisar mensaje arriba';
GO

-- limpieza del principal de test
DROP USER IF EXISTS rls_test_principal;
GO

PRINT '=== PILOTO RLS COMPLIANCE GDPR (REFORZADO): FIN ===';
GO

/* ============================================================================
   ROLLBACK total (instantáneo, sin tocar datos):
     DROP SECURITY POLICY dbo.sp_rls_compliance_audit_reports;
     DROP SECURITY POLICY dbo.sp_rls_compliance_data_breaches;
     DROP SECURITY POLICY dbo.sp_rls_compliance_dpia_assessments;
     DROP SECURITY POLICY dbo.sp_rls_compliance_gdpr_erasure_requests;
     DROP SECURITY POLICY dbo.sp_rls_compliance_processing_activities;
     DROP SECURITY POLICY dbo.sp_rls_compliance_processor_agreements;
   ============================================================================ */
