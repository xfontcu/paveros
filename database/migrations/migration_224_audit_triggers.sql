-- Migration 224: Audit Triggers para 6 tablas críticas
-- Fecha: 2026-05-05
-- Propósito: Crear triggers INSERT/UPDATE/DELETE en tablas sin auditoría

SET NOCOUNT ON;
GO

-- ============================================================================
-- TRIGGER 1: dome_core.system_state
-- ============================================================================
CREATE TRIGGER TR_system_state_audit
ON dome_core.system_state
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;
    INSERT INTO dome_core.audit_log (entity_type, entity_id, action, old_value, new_value, changed_by, changed_at, reason)
    SELECT
        'system_state',
        ISNULL(d.id, i.id),
        CASE WHEN d.id IS NOT NULL THEN 'DELETE'
             WHEN i.id IS NOT NULL AND d.id IS NULL THEN 'INSERT'
             ELSE 'UPDATE' END,
        CONCAT('state_mode=', d.state_mode, '|is_active=', d.is_active),
        CONCAT('state_mode=', i.state_mode, '|is_active=', i.is_active),
        SYSTEM_USER,
        SYSDATETIME(),
        'system_state_change_audit'
    FROM inserted i
    FULL OUTER JOIN deleted d ON i.id = d.id;
END;
GO

-- ============================================================================
-- TRIGGER 2: dome_iam.audit_log (auditar a sí misma)
-- ============================================================================
CREATE TRIGGER TR_audit_log_self_audit
ON dome_iam.audit_log
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;
    -- Auditar cambios en auditoría (meta-auditoría)
    IF EXISTS (SELECT 1 FROM deleted)
        INSERT INTO dome_core.audit_log (entity_type, entity_id, action, changed_by, changed_at, reason)
        SELECT 'audit_log_meta', id, 'AUDIT_MODIFIED', SYSTEM_USER, SYSDATETIME(), 'Self-audit of audit_log table'
        FROM deleted;
END;
GO

-- ============================================================================
-- TRIGGER 3: dome_iam.company_permissions
-- ============================================================================
CREATE TRIGGER TR_company_permissions_audit
ON dome_iam.company_permissions
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;
    INSERT INTO dome_core.audit_log (entity_type, entity_id, action, old_value, new_value, changed_by, changed_at, reason)
    SELECT
        'company_permissions',
        ISNULL(d.id, i.id),
        CASE WHEN d.id IS NOT NULL THEN 'DELETE'
             WHEN i.id IS NOT NULL AND d.id IS NULL THEN 'INSERT'
             ELSE 'UPDATE' END,
        CONCAT('company_id=', d.company_id, '|permission_id=', d.permission_id),
        CONCAT('company_id=', i.company_id, '|permission_id=', i.permission_id),
        SYSTEM_USER,
        SYSDATETIME(),
        'company_permissions_change_audit'
    FROM inserted i
    FULL OUTER JOIN deleted d ON i.id = d.id;
END;
GO

-- ============================================================================
-- TRIGGER 4: dome_sentry.object_registry
-- ============================================================================
CREATE TRIGGER TR_object_registry_audit
ON dome_sentry.object_registry
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;
    INSERT INTO dome_core.audit_log (entity_type, entity_id, action, old_value, new_value, changed_by, changed_at, reason)
    SELECT
        'object_registry',
        ISNULL(d.id, i.id),
        CASE WHEN d.id IS NOT NULL THEN 'DELETE'
             WHEN i.id IS NOT NULL AND d.id IS NULL THEN 'INSERT'
             ELSE 'UPDATE' END,
        CONCAT('object_type=', d.object_type, '|checksum=', d.checksum),
        CONCAT('object_type=', i.object_type, '|checksum=', i.checksum),
        SYSTEM_USER,
        SYSDATETIME(),
        'object_registry_integrity_audit'
    FROM inserted i
    FULL OUTER JOIN deleted d ON i.id = d.id;
END;
GO

-- ============================================================================
-- TRIGGER 5: dome_core.cupula_scopes
-- ============================================================================
CREATE TRIGGER TR_cupula_scopes_audit
ON dome_core.cupula_scopes
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;
    INSERT INTO dome_core.audit_log (entity_type, entity_id, action, changed_by, changed_at, reason)
    SELECT 'cupula_scopes', ISNULL(d.id, i.id),
        CASE WHEN d.id IS NULL THEN 'INSERT' WHEN i.id IS NULL THEN 'DELETE' ELSE 'UPDATE' END,
        SYSTEM_USER, SYSDATETIME(), 'cupula_scope_change'
    FROM inserted i FULL OUTER JOIN deleted d ON i.id = d.id;
END;
GO

-- ============================================================================
-- TRIGGER 6: dome_core.survival_journal
-- ============================================================================
CREATE TRIGGER TR_survival_journal_audit
ON dome_core.survival_journal
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;
    INSERT INTO dome_core.audit_log (entity_type, entity_id, action, changed_by, changed_at, reason)
    SELECT 'survival_journal', ISNULL(d.id, i.id),
        CASE WHEN d.id IS NULL THEN 'INSERT' WHEN i.id IS NULL THEN 'DELETE' ELSE 'UPDATE' END,
        SYSTEM_USER, SYSDATETIME(), 'survival_journal_entry_audit'
    FROM inserted i FULL OUTER JOIN deleted d ON i.id = d.id;
END;
GO

PRINT '[OK] 6 audit triggers creados exitosamente';
PRINT '[OK] Sistema_state, audit_log, company_permissions, object_registry, cupula_scopes, survival_journal';
PRINT '[OK] Migration 224: Audit Triggers - COMPLETADA';
GO
