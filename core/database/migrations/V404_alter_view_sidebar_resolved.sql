/*
================================================================================
  PaverOS - Migracion V404 - ALTER nexus.v_sidebar_resolved
================================================================================
  Numero:      V404
  Fecha:       2026-05-21
  Autores:     Opus (cero parches)
  Bug:         BUG-NEXUS-001 (detectado por Sonnet P52)

  Causa:
    V403 anadio 3 columnas a nexus.sidebar_items (readonly_for_other_companies,
    required_device_profile, feature_flag) pero la vista v_sidebar_resolved
    NO se actualizo para incluirlas. Backend acaba consultando la tabla base
    directa como workaround. Sin parches: corregir la vista.

  Cambio:
    ALTER VIEW nexus.v_sidebar_resolved para incluir las 3 columnas nuevas.
================================================================================
*/

SET NOCOUNT ON;
GO

PRINT '==> V404 ALTER nexus.v_sidebar_resolved';
GO

ALTER VIEW nexus.v_sidebar_resolved AS
SELECT
    s.id,
    s.parent_id,
    s.label_i18n_key,
    s.default_label_es,
    s.icon,
    s.route,
    s.order_index,
    s.min_security_level,
    s.required_permission,
    s.company_id,
    s.is_active,
    s.is_separator,
    s.badge_type,
    s.readonly_for_other_companies,
    s.required_device_profile,
    s.feature_flag
FROM nexus.sidebar_items s
WHERE s.is_active = 1;
GO

PRINT '   [OK] vista actualizada con 3 cols nuevas V403';

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE script_name LIKE 'V404%')
BEGIN
    INSERT INTO dbo.migration_history (version, script_name, applied_by, applied_at, success, checksum)
    VALUES ('404', 'V404_alter_view_sidebar_resolved.sql', SYSTEM_USER, SYSDATETIME(), 1,
            CONVERT(VARCHAR(64), HASHBYTES('SHA2_256', 'V404_2026-05-21'), 2));
    PRINT '   [OK] migration_history';
END
GO

PRINT '==> Smoke: verificar cols presentes en vista';
SELECT c.name FROM sys.columns c
WHERE object_id = OBJECT_ID('nexus.v_sidebar_resolved')
  AND c.name IN ('readonly_for_other_companies','required_device_profile','feature_flag')
ORDER BY c.name;
GO

PRINT '==> Invariantes finales:';
EXEC dbo.sp_check_all_invariants;
GO

PRINT '==> V404 COMPLETADA';
