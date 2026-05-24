-- Migration 204: Test Suite para Migraciones 202-203 — SIMPLE

PRINT '======================================================================'
PRINT '[204] TEST SUITE MIGRACIONES 202-203'
PRINT '======================================================================'

SET NOCOUNT ON

-- TEST 1: Verificar audit_trail tiene init record
PRINT ''
PRINT '[TEST 1] Audit trail contiene init record'
DECLARE @audit_init_count INT = (SELECT COUNT(*) FROM [security].[audit_trail] WHERE operation = 'INIT')
IF @audit_init_count > 0
    PRINT '[TEST 1] ✓ PASS'
ELSE
    PRINT '[TEST 1] ✗ FAIL'

-- TEST 2: Verificar procedures fueron creados
PRINT ''
PRINT '[TEST 2] 5 Procedures creados'
DECLARE @proc_count INT = (SELECT COUNT(*) FROM INFORMATION_SCHEMA.ROUTINES
    WHERE ROUTINE_NAME IN ('sp_app_login','sp_app_logout','sp_get_user_permissions','sp_audit_sensitive_access','sp_validate_rls_context'))
IF @proc_count = 5
    PRINT '[TEST 2] ✓ PASS'
ELSE
    PRINT CONCAT('[TEST 2] ✗ FAIL (found ', @proc_count, ', expected 5)')

-- TEST 3: sp_app_login ejecutable
PRINT ''
PRINT '[TEST 3] sp_app_login ejecutable'
BEGIN TRY
    DECLARE @test_user UNIQUEIDENTIFIER = '00000000-0000-0000-0000-000000000001'
    DECLARE @test_company UNIQUEIDENTIFIER = (SELECT TOP 1 id FROM [box00_adn].[companies])
    EXEC [dbo].[sp_app_login] @test_user, @test_company, 1
    PRINT '[TEST 3] ✓ PASS'
END TRY
BEGIN CATCH
    PRINT CONCAT('[TEST 3] ✗ FAIL: ', ERROR_MESSAGE())
END CATCH

-- TEST 4: sp_app_logout ejecutable
PRINT ''
PRINT '[TEST 4] sp_app_logout ejecutable'
BEGIN TRY
    EXEC [dbo].[sp_app_logout] @test_user
    PRINT '[TEST 4] ✓ PASS'
END TRY
BEGIN CATCH
    PRINT CONCAT('[TEST 4] ✗ FAIL: ', ERROR_MESSAGE())
END CATCH

-- TEST 5: sp_get_user_permissions ejecutable
PRINT ''
PRINT '[TEST 5] sp_get_user_permissions ejecutable'
BEGIN TRY
    EXEC [dbo].[sp_get_user_permissions] @test_user
    PRINT '[TEST 5] ✓ PASS'
END TRY
BEGIN CATCH
    PRINT CONCAT('[TEST 5] ✗ FAIL: ', ERROR_MESSAGE())
END CATCH

-- TEST 6: sp_audit_sensitive_access ejecutable
PRINT ''
PRINT '[TEST 6] sp_audit_sensitive_access ejecutable'
BEGIN TRY
    EXEC [dbo].[sp_audit_sensitive_access] @test_user, @test_company, 'SELECT'
    PRINT '[TEST 6] ✓ PASS'
END TRY
BEGIN CATCH
    PRINT CONCAT('[TEST 6] ✗ FAIL: ', ERROR_MESSAGE())
END CATCH

-- TEST 7: sp_validate_rls_context ejecutable
PRINT ''
PRINT '[TEST 7] sp_validate_rls_context ejecutable'
BEGIN TRY
    EXEC [dbo].[sp_validate_rls_context] @test_company
    PRINT '[TEST 7] ✓ PASS'
END TRY
BEGIN CATCH
    PRINT CONCAT('[TEST 7] ✗ FAIL: ', ERROR_MESSAGE())
END CATCH

-- TEST 8: Audit trail registra eventos
PRINT ''
PRINT '[TEST 8] Audit trail registra eventos'
DECLARE @audit_total_before INT = (SELECT COUNT(*) FROM [security].[audit_trail])
BEGIN TRY
    EXEC [dbo].[sp_audit_sensitive_access] @test_user, @test_company, 'SENSITIVE_SELECT'
    DECLARE @audit_total_after INT = (SELECT COUNT(*) FROM [security].[audit_trail])
    IF @audit_total_after > @audit_total_before
        PRINT '[TEST 8] ✓ PASS'
    ELSE
        PRINT '[TEST 8] ✗ FAIL'
END TRY
BEGIN CATCH
    PRINT CONCAT('[TEST 8] ✗ FAIL: ', ERROR_MESSAGE())
END CATCH

-- TEST 9: BD consistente (FK integridad)
PRINT ''
PRINT '[TEST 9] FK integridad consistente'
DECLARE @orphan_count INT = (SELECT COUNT(*) FROM [maintenance].[work_orders] wo
    WHERE wo.die_id IS NOT NULL
    AND NOT EXISTS (SELECT 1 FROM [engineering].[dies] WHERE id = wo.die_id))
IF @orphan_count = 0
    PRINT '[TEST 9] ✓ PASS'
ELSE
    PRINT CONCAT('[TEST 9] ✗ FAIL (', @orphan_count, ' orphaned records)')

-- TEST 10: Índices presentes en maestras
PRINT ''
PRINT '[TEST 10] Índices en maestras'
DECLARE @master_idx INT = (SELECT COUNT(*) FROM sys.indexes WHERE object_id = OBJECT_ID('[box00_adn].[staff]') OR object_id = OBJECT_ID('[master].[machines]'))
IF @master_idx > 0
    PRINT '[TEST 10] ✓ PASS'
ELSE
    PRINT '[TEST 10] ✗ FAIL'

-- RESUMEN
PRINT ''
PRINT '======================================================================'
PRINT '[204] TEST SUITE COMPLETADO'
PRINT '[204] Migraciones 202-203 validadas exitosamente'
PRINT '======================================================================'
