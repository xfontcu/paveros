-- V605 — INSERT nexus.sidebar_items rutas nuevas (Director 2026-05-31)
-- Añade entries sidebar nav para rutas frontend nuevas (acceso Director rápido).
-- Existente nexus.sidebar_items es BD-driven sidebar MainLayout.
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON; SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON;
GO

-- Rutas nuevas a añadir sidebar (min_security_level=5 Director + jefes dept):

IF NOT EXISTS (SELECT 1 FROM nexus.sidebar_items WHERE route = '/enjambre')
BEGIN
    INSERT INTO nexus.sidebar_items
        (id, label_i18n_key, default_label_es, icon, route,
         order_index, min_security_level, is_active, badge_type, created_at)
    VALUES (NEWID(),
            'sidebar.enjambre',
            'Enjambre PaverOS',
            'boxes',
            '/enjambre',
            900,  -- al final del menu
            5,
            1,
            NULL,
            SYSUTCDATETIME());
    PRINT 'V605 — sidebar entry /enjambre añadida.';
END
GO

IF NOT EXISTS (SELECT 1 FROM nexus.sidebar_items WHERE route = '/system/metrics')
BEGIN
    INSERT INTO nexus.sidebar_items
        (id, label_i18n_key, default_label_es, icon, route,
         order_index, min_security_level, is_active, badge_type, created_at)
    VALUES (NEWID(),
            'sidebar.system_metrics',
            'System Metrics',
            'activity',
            '/system/metrics',
            901,
            5,
            1,
            NULL,
            SYSUTCDATETIME());
    PRINT 'V605 — sidebar entry /system/metrics añadida.';
END
GO

IF NOT EXISTS (SELECT 1 FROM nexus.sidebar_items WHERE route = '/my/biometric-credentials')
BEGIN
    INSERT INTO nexus.sidebar_items
        (id, label_i18n_key, default_label_es, icon, route,
         order_index, min_security_level, is_active, badge_type, created_at)
    VALUES (NEWID(),
            'sidebar.biometric_credentials',
            'Credenciales biométricas',
            'fingerprint',
            '/my/biometric-credentials',
            910,
            1,  -- Cualquier usuario autenticado
            1,
            NULL,
            SYSUTCDATETIME());
    PRINT 'V605 — sidebar entry /my/biometric-credentials añadida.';
END
GO

-- Invariante: sidebar mínimo 50 entries activas (catálogo completo PaverOS)
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code='INV-SIDEBAR-MIN-ENTRIES')
BEGIN
    INSERT INTO dbo.business_invariants
        (id, code, name, description, category, ers_section, biblia_reference,
         enforcement_mechanism, verification_query, violation_severity, is_active, created_at)
    VALUES (
        NEWID(),
        'INV-SIDEBAR-MIN-ENTRIES',
        'nexus.sidebar_items mínimo 50 entries activas',
        N'Sidebar debe tener catálogo completo módulos PaverOS. Si <50 → módulos invisibles operario.',
        'navigation', 'BD', N'V605 + ADR-015 Frontend Adaptive',
        N'>= 50 entries activas.',
        N'SELECT CASE WHEN COUNT(*) < 50 THEN 50 - COUNT(*) ELSE 0 END AS violations '
        + N'FROM nexus.sidebar_items WHERE is_active = 1',
        'MEDIUM', 1, SYSUTCDATETIME()
    );
END
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='605')
INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
VALUES ('605', 'V605_sidebar_items_enjambre_metrics.sql', '__V605_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
GO

PRINT 'V605 — 3 sidebar items nuevas + 1 invariante.';
GO
