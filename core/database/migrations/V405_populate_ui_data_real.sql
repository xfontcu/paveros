/*
================================================================================
  PaverOS - Migracion V405 - Poblar datos reales UI matrix
================================================================================
  Numero:      V405
  Fecha:       2026-05-21
  Autores:     Opus (cero parches)
  ADR:         ADR-015 Fase F2

  Poblado inicial datos reales:
    A) ui.validation_rules: reglas dies + work_orders + product_versions
    B) ui.ai_widget_contexts: 4 widgets per rol ejemplo
    C) nexus.sidebar_items: Ingenieria readonly_for_other_companies=1
    D) box00_adn.staff: hourly_rate_eur Director desde costing config

  Companies reales:
    Pàver:          1960BF0D-541E-F111-BD92-3CE9F7C1ABEB (sede Ingenieria custodia)
    Fontime:        1B60BF0D-541E-F111-BD92-3CE9F7C1ABEB
    Relem:          1A60BF0D-541E-F111-BD92-3CE9F7C1ABEB
    Grupo Pàver:    1860BF0D-541E-F111-BD92-3CE9F7C1ABEB (headquarters)

  Director Pàver: xfontcuberta@paver.es
================================================================================
*/

SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

PRINT '==> V405 inicio - Poblar datos reales UI matrix';
GO

-- ════════════════════════════════════════════════════════════════════════
-- A) ui.validation_rules: reglas reales
-- ════════════════════════════════════════════════════════════════════════
PRINT '--- A) validation_rules ---';

-- engineering.dies.shut_height_mm: rango fisico (10mm - 500mm)
IF NOT EXISTS (SELECT 1 FROM ui.validation_rules WHERE target_schema='engineering' AND target_table='dies' AND field_name='shut_height_mm' AND rule_type='range' AND company_id IS NULL)
BEGIN
    INSERT INTO ui.validation_rules (target_schema, target_table, field_name, rule_type, rule_payload, error_message_i18n_key, severity, company_id)
    VALUES ('engineering','dies','shut_height_mm','range',
            N'{"min":10,"max":500}',
            'validation.dies.shut_height_mm_range',
            'red', NULL);
    PRINT '   [OK] dies.shut_height_mm range 10-500 (red)';
END

-- engineering.dies.strip_width_mm: rango fisico (5mm - 2000mm)
IF NOT EXISTS (SELECT 1 FROM ui.validation_rules WHERE target_schema='engineering' AND target_table='dies' AND field_name='strip_width_mm' AND rule_type='range' AND company_id IS NULL)
BEGIN
    INSERT INTO ui.validation_rules (target_schema, target_table, field_name, rule_type, rule_payload, error_message_i18n_key, severity, company_id)
    VALUES ('engineering','dies','strip_width_mm','range',
            N'{"min":5,"max":2000}',
            'validation.dies.strip_width_mm_range',
            'red', NULL);
    PRINT '   [OK] dies.strip_width_mm range 5-2000 (red)';
END

-- engineering.dies.die_number: formato MDCT TR-NNNN o M-NNNN
IF NOT EXISTS (SELECT 1 FROM ui.validation_rules WHERE target_schema='engineering' AND target_table='dies' AND field_name='die_number' AND rule_type='regex' AND company_id IS NULL)
BEGIN
    INSERT INTO ui.validation_rules (target_schema, target_table, field_name, rule_type, rule_payload, error_message_i18n_key, severity, company_id)
    VALUES ('engineering','dies','die_number','regex',
            N'{"pattern":"^(TR|M)-\\d{3,5}$"}',
            'validation.dies.die_number_format',
            'red', NULL);
    PRINT '   [OK] dies.die_number regex (red)';
END

-- maintenance.work_orders.qty: warning si > 10000 (poco habitual)
IF NOT EXISTS (SELECT 1 FROM ui.validation_rules WHERE target_schema='maintenance' AND target_table='work_orders' AND field_name='qty' AND rule_type='range' AND company_id IS NULL)
BEGIN
    INSERT INTO ui.validation_rules (target_schema, target_table, field_name, rule_type, rule_payload, error_message_i18n_key, severity, company_id)
    VALUES ('maintenance','work_orders','qty','range',
            N'{"min":1,"max":10000}',
            'validation.work_orders.qty_range',
            'amber', NULL);
    PRINT '   [OK] work_orders.qty range 1-10000 (amber)';
END

-- engineering.product_versions.version_number: regex semver light V1.0, V2.3, etc
IF NOT EXISTS (SELECT 1 FROM ui.validation_rules WHERE target_schema='engineering' AND target_table='product_versions' AND field_name='version_number' AND rule_type='regex' AND company_id IS NULL)
BEGIN
    INSERT INTO ui.validation_rules (target_schema, target_table, field_name, rule_type, rule_payload, error_message_i18n_key, severity, company_id)
    VALUES ('engineering','product_versions','version_number','regex',
            N'{"pattern":"^V\\d+(\\.\\d+)?$"}',
            'validation.product_versions.format',
            'red', NULL);
    PRINT '   [OK] product_versions.version_number regex (red)';
END
GO

-- ════════════════════════════════════════════════════════════════════════
-- B) ui.ai_widget_contexts: widgets per rol
-- ════════════════════════════════════════════════════════════════════════
PRINT '--- B) ai_widget_contexts ---';

-- OPERATOR_PRESS: progress_bar golpes restantes
IF NOT EXISTS (SELECT 1 FROM ui.ai_widget_contexts WHERE role_key='OPERATOR_PRESS' AND data_source='production.v_machine_strokes_remaining')
BEGIN
    INSERT INTO ui.ai_widget_contexts (role_key, widget_type, data_source, refresh_seconds, color_threshold_amber, color_threshold_red, title_i18n_key, sort_order)
    VALUES ('OPERATOR_PRESS','progress_bar','production.v_machine_strokes_remaining',
            10, 'value < 1000', 'value < 100',
            'nexus_widget.strokes_remaining', 10);
    PRINT '   [OK] OPERATOR_PRESS progress_bar strokes_remaining';
END

-- ENGINEER_DESIGN: alert_list BOM incompat
IF NOT EXISTS (SELECT 1 FROM ui.ai_widget_contexts WHERE role_key='ENGINEER_DESIGN' AND data_source='engineering.v_bom_incompat_alerts')
BEGIN
    INSERT INTO ui.ai_widget_contexts (role_key, widget_type, data_source, refresh_seconds, color_threshold_amber, color_threshold_red, title_i18n_key, sort_order)
    VALUES ('ENGINEER_DESIGN','alert_list','engineering.v_bom_incompat_alerts',
            30, 'count > 0', 'count > 5',
            'nexus_widget.bom_incompat', 10);
    PRINT '   [OK] ENGINEER_DESIGN alert_list bom_incompat';
END

-- COMMERCIAL: predictive deriva ETA maritima
IF NOT EXISTS (SELECT 1 FROM ui.ai_widget_contexts WHERE role_key='COMMERCIAL' AND data_source='commercial.v_deriva_predictiva_eta')
BEGIN
    INSERT INTO ui.ai_widget_contexts (role_key, widget_type, data_source, refresh_seconds, color_threshold_amber, color_threshold_red, title_i18n_key, sort_order)
    VALUES ('COMMERCIAL','predictive','commercial.v_deriva_predictiva_eta',
            120, 'delay_days > 3', 'delay_days > 7',
            'nexus_widget.deriva_eta', 10);
    PRINT '   [OK] COMMERCIAL predictive deriva_eta';
END

-- DIRECTOR: metric OEE diario consolidado
IF NOT EXISTS (SELECT 1 FROM ui.ai_widget_contexts WHERE role_key='DIRECTOR' AND data_source='telemetry.v_oee_today_avg')
BEGIN
    INSERT INTO ui.ai_widget_contexts (role_key, widget_type, data_source, refresh_seconds, color_threshold_amber, color_threshold_red, title_i18n_key, sort_order)
    VALUES ('DIRECTOR','metric','telemetry.v_oee_today_avg',
            60, 'value < 75', 'value < 60',
            'nexus_widget.oee_today', 10);
    PRINT '   [OK] DIRECTOR metric oee_today';
END

-- DIRECTOR: alert_list cumulado todos los roles (visión global)
IF NOT EXISTS (SELECT 1 FROM ui.ai_widget_contexts WHERE role_key='DIRECTOR' AND data_source='nexus.v_global_alerts_active')
BEGIN
    INSERT INTO ui.ai_widget_contexts (role_key, widget_type, data_source, refresh_seconds, color_threshold_amber, color_threshold_red, title_i18n_key, sort_order)
    VALUES ('DIRECTOR','alert_list','nexus.v_global_alerts_active',
            60, 'count > 5', 'count > 20',
            'nexus_widget.global_alerts', 20);
    PRINT '   [OK] DIRECTOR alert_list global_alerts';
END

-- ADMIN: metric pool health
IF NOT EXISTS (SELECT 1 FROM ui.ai_widget_contexts WHERE role_key='ADMIN' AND data_source='dbo.v_pool_health_metrics')
BEGIN
    INSERT INTO ui.ai_widget_contexts (role_key, widget_type, data_source, refresh_seconds, color_threshold_amber, color_threshold_red, title_i18n_key, sort_order)
    VALUES ('ADMIN','metric','dbo.v_pool_health_metrics',
            30, 'zombies > 0', 'zombies > 3',
            'nexus_widget.pool_health', 10);
    PRINT '   [OK] ADMIN metric pool_health';
END
GO

-- ════════════════════════════════════════════════════════════════════════
-- C) nexus.sidebar_items: Ingenieria readonly_for_other_companies
-- ════════════════════════════════════════════════════════════════════════
PRINT '--- C) sidebar_items Ingenieria custodia Paver ---';

DECLARE @paver_id UNIQUEIDENTIFIER = '1960BF0D-541E-F111-BD92-3CE9F7C1ABEB';

-- Marcar TODOS los items engineering como readonly_for_other_companies = 1
-- y company_id = Paver (custodia)
UPDATE nexus.sidebar_items
SET readonly_for_other_companies = 1,
    company_id = @paver_id
WHERE (label_i18n_key LIKE 'sections.engineering%'
       OR label_i18n_key LIKE 'sub.engineering%'
       OR label_i18n_key = 'sections.engineering'
       OR default_label_es LIKE '%ngenier%')
  AND is_active = 1;

DECLARE @sidebar_rows INT = @@ROWCOUNT;
PRINT '   [OK] Updated ' + CAST(@sidebar_rows AS VARCHAR) + ' sidebar items engineering -> readonly_for_other=1, company=Paver';
GO

-- ════════════════════════════════════════════════════════════════════════
-- D) staff hourly_rate_eur Director
-- ════════════════════════════════════════════════════════════════════════
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

PRINT '--- D) staff hourly_rate_eur Director ---';

-- Director Paver: tarifa CHR Paver 2026 = 47.54 EUR/h (de costing.hourly_rate_config)
DECLARE @director_id UNIQUEIDENTIFIER;
SELECT @director_id = id FROM box00_adn.staff WHERE email = 'xfontcuberta@paver.es';

DECLARE @paver_rate DECIMAL(8,2);
SELECT @paver_rate = calculated_hourly_rate
FROM costing.hourly_rate_config
WHERE company_id = '1960BF0D-541E-F111-BD92-3CE9F7C1ABEB' AND fiscal_year = 2026 AND is_active = 1;

IF @director_id IS NOT NULL AND @paver_rate IS NOT NULL
BEGIN
    UPDATE box00_adn.staff
    SET hourly_rate_eur = @paver_rate
    WHERE id = @director_id;
    PRINT '   [OK] Director hourly_rate_eur = ' + CAST(@paver_rate AS VARCHAR);
END
ELSE
    PRINT '   [SKIP] Director o tarifa Paver no encontrados';
GO

-- ════════════════════════════════════════════════════════════════════════
-- Verificacion + migration_history
-- ════════════════════════════════════════════════════════════════════════
PRINT '';
PRINT '==> Verificacion:';
SELECT COUNT(*) AS validation_rules_total FROM ui.validation_rules;
SELECT COUNT(*) AS ai_widgets_total FROM ui.ai_widget_contexts;
SELECT COUNT(*) AS sidebar_engineering_readonly
FROM nexus.sidebar_items
WHERE readonly_for_other_companies = 1;
SELECT TOP 1 first_name+' '+last_name AS director, hourly_rate_eur
FROM box00_adn.staff WHERE email='xfontcuberta@paver.es';

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE script_name LIKE 'V405%')
BEGIN
    INSERT INTO dbo.migration_history (version, script_name, applied_by, applied_at, success, checksum)
    VALUES ('405','V405_populate_ui_data_real.sql', SYSTEM_USER, SYSDATETIME(), 1,
            CONVERT(VARCHAR(64), HASHBYTES('SHA2_256', 'V405_2026-05-21'), 2));
    PRINT '   [OK] migration_history V405';
END

PRINT '';
PRINT '==> Invariantes finales:';
EXEC dbo.sp_check_all_invariants;

PRINT '';
PRINT '==> V405 COMPLETADA';
GO
