-- ============================================================================
-- V670: FASE 1 Minor Hardening & Cleanup
-- ============================================================================
-- Cambios menores de seguridad y cleanup para FASE 1 completo
--
-- Duración estimada: 5 min
-- Downtime: NO
-- Reversible: SÍ
-- ============================================================================

USE [PaverBD]
GO

PRINT '=========================================='
PRINT 'V670: FASE 1 Minor Hardening'
PRINT 'Timestamp: ' + CONVERT(VARCHAR, GETUTCDATE(), 121)
PRINT '=========================================='
GO

-- ============================================================================
-- Ajuste: Extensión columna escalation_chain para JSON más largo
-- ============================================================================
IF EXISTS (SELECT * FROM sys.columns
    WHERE object_id = OBJECT_ID('dome_iam.token_claims_audit')
    AND name = 'escalation_chain'
    AND max_length = -1)
BEGIN
    PRINT 'escalation_chain ya es MAX'
END
ELSE
BEGIN
    ALTER TABLE dome_iam.token_claims_audit
    ALTER COLUMN escalation_chain NVARCHAR(MAX)
    PRINT 'Extended escalation_chain to MAX'
END
GO

-- ============================================================================
-- Índice adicional: token_level para queries rápidas
-- ============================================================================
IF NOT EXISTS (SELECT * FROM sys.indexes
    WHERE object_id = OBJECT_ID('dome_iam.token_claims_audit')
    AND name = 'IX_token_claims_audit_level')
BEGIN
    CREATE NONCLUSTERED INDEX IX_token_claims_audit_level
        ON dome_iam.token_claims_audit(token_level, staff_id)
    PRINT 'Created index IX_token_claims_audit_level'
END
GO

-- ============================================================================
-- View: v_escalation_audit
-- Auditoría de escalaciones realizadas
-- ============================================================================
IF EXISTS (SELECT * FROM sys.views
    WHERE SCHEMA_NAME(schema_id) = 'dome_iam' AND name = 'v_escalation_audit')
BEGIN
    DROP VIEW dome_iam.v_escalation_audit
END
GO

CREATE VIEW dome_iam.v_escalation_audit AS
SELECT
    tca.staff_id,
    tca.email,
    tca.token_level,
    tca.delegated_from,
    tca.company_id,
    tca.security_level,
    tca.role_code,
    tca.iat,
    tca.exp,
    DATEDIFF(HOUR, tca.iat, tca.exp) AS duration_hours,
    CASE WHEN tca.revoked_at IS NULL THEN 'ACTIVE' ELSE 'REVOKED' END AS status,
    tca.revoke_reason,
    tca.created_at
FROM dome_iam.token_claims_audit tca
GO

PRINT 'Created view dome_iam.v_escalation_audit'
GO

-- ============================================================================
-- Trigger: TR_token_claims_audit_revoke_delegation
-- Si un token se revoca, revocar también su delegación asociada
-- ============================================================================
IF EXISTS (SELECT * FROM sys.triggers
    WHERE object_id = OBJECT_ID('dome_iam.TR_token_claims_audit_revoke_delegation'))
BEGIN
    DROP TRIGGER dome_iam.TR_token_claims_audit_revoke_delegation
END
GO

CREATE TRIGGER dome_iam.TR_token_claims_audit_revoke_delegation
ON dome_iam.token_claims_audit
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON

    -- Si revoked_at pasa de NULL a algún valor, revocar delegations
    UPDATE d
    SET d.is_active = 0, d.modified_at = GETUTCDATE()
    FROM dome_iam_holding.delegations d
    JOIN inserted i ON (d.delegatee_user_id = (SELECT id FROM dome_iam_holding.users WHERE staff_id = i.staff_id))
    JOIN deleted dld ON dld.staff_id = i.staff_id
    WHERE dld.revoked_at IS NULL
      AND i.revoked_at IS NOT NULL
      AND d.is_active = 1
END
GO

PRINT 'Created trigger TR_token_claims_audit_revoke_delegation'
GO

-- ============================================================================
-- Ajuste: Validar que todas las tablas de delegations tienen índices
-- ============================================================================
IF NOT EXISTS (SELECT * FROM sys.indexes
    WHERE object_id = OBJECT_ID('dome_iam_holding.delegations')
    AND name = 'IX_delegations_valid')
BEGIN
    CREATE NONCLUSTERED INDEX IX_delegations_valid
        ON dome_iam_holding.delegations(is_active, valid_from, valid_until)
    PRINT 'Created index IX_delegations_valid'
END
GO

PRINT ''
PRINT '=========================================='
PRINT 'V670: FASE 1 Hardening Complete'
PRINT '=========================================='
GO
