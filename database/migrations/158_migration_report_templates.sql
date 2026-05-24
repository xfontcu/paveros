-- ============================================================================
-- Migration 158: Report Templates (master.report_templates)
-- Tabla de plantillas de informes parametrizables + 6 seeds iniciales.
-- ============================================================================

-- 1. Crear tabla master.report_templates
IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE object_id = OBJECT_ID('master.report_templates'))
CREATE TABLE master.report_templates (
    id              INT IDENTITY PRIMARY KEY,
    template_code   VARCHAR(50)   NOT NULL UNIQUE,
    template_name   NVARCHAR(200) NOT NULL,
    description     NVARCHAR(500),
    content_type    VARCHAR(20)   CHECK (content_type IN ('word','excel','pdf')),
    template_filename VARCHAR(200),
    parameters_schema NVARCHAR(MAX), -- JSON schema of required parameters
    category        VARCHAR(50)   CHECK (category IN ('produccion','calidad','mantenimiento','ingenieria','rrhh','comercial','general')),
    is_active       BIT DEFAULT 1,
    created_at      DATETIME2 DEFAULT SYSUTCDATETIME()
);

-- 2. Seed 6 plantillas
IF NOT EXISTS (SELECT 1 FROM master.report_templates WHERE template_code = 'ot_summary')
INSERT INTO master.report_templates (template_code, template_name, description, content_type, category, parameters_schema)
VALUES (
    'ot_summary',
    N'Resumen de Orden de Trabajo',
    N'Genera un resumen completo de una orden de trabajo: fases, tiempos, operarios, materiales consumidos.',
    'word',
    'produccion',
    N'{"required":["order_id"],"properties":{"order_id":{"type":"string","description":"ID de la orden de producción"}}}'
);

IF NOT EXISTS (SELECT 1 FROM master.report_templates WHERE template_code = 'die_lifecycle')
INSERT INTO master.report_templates (template_code, template_name, description, content_type, category, parameters_schema)
VALUES (
    'die_lifecycle',
    N'Ciclo de Vida de Troquel',
    N'Historial completo de un troquel: fabricación, mantenimientos, golpes acumulados, componentes reemplazados.',
    'word',
    'ingenieria',
    N'{"required":["die_id"],"properties":{"die_id":{"type":"string","description":"ID del troquel"}}}'
);

IF NOT EXISTS (SELECT 1 FROM master.report_templates WHERE template_code = 'oee_monthly')
INSERT INTO master.report_templates (template_code, template_name, description, content_type, category, parameters_schema)
VALUES (
    'oee_monthly',
    N'OEE Mensual por Máquina',
    N'Informe mensual de OEE: disponibilidad, rendimiento, calidad, tendencia diaria, comparativa con objetivo.',
    'word',
    'produccion',
    N'{"required":["machine_id","year","month"],"properties":{"machine_id":{"type":"string","description":"ID de la máquina"},"year":{"type":"integer","description":"Año"},"month":{"type":"integer","description":"Mes (1-12)"}}}'
);

IF NOT EXISTS (SELECT 1 FROM master.report_templates WHERE template_code = 'ncr_report')
INSERT INTO master.report_templates (template_code, template_name, description, content_type, category, parameters_schema)
VALUES (
    'ncr_report',
    N'Informe de No Conformidad',
    N'Informe detallado de no conformidad: descripción, causa raíz, acciones correctivas, verificación, coste.',
    'word',
    'calidad',
    N'{"required":["nc_id"],"properties":{"nc_id":{"type":"string","description":"ID de la no conformidad"}}}'
);

IF NOT EXISTS (SELECT 1 FROM master.report_templates WHERE template_code = 'iluo_operators')
INSERT INTO master.report_templates (template_code, template_name, description, content_type, category, parameters_schema)
VALUES (
    'iluo_operators',
    N'Cualificaciones ILUO',
    N'Matriz ILUO de operarios: cualificación por puesto, fecha de evaluación, nivel alcanzado, gap analysis.',
    'word',
    'rrhh',
    N'{"required":[],"properties":{"department_id":{"type":"string","description":"Filtrar por departamento (opcional)"},"company_id":{"type":"integer","description":"Filtrar por empresa (opcional)"}}}'
);

IF NOT EXISTS (SELECT 1 FROM master.report_templates WHERE template_code = 'maintenance_sheet')
INSERT INTO master.report_templates (template_code, template_name, description, content_type, category, parameters_schema)
VALUES (
    'maintenance_sheet',
    N'Hoja de Mantenimiento',
    N'Hoja de mantenimiento: OT, troquel/máquina, operaciones realizadas, piezas consumidas, tiempos, firma.',
    'word',
    'mantenimiento',
    N'{"required":["work_order_id"],"properties":{"work_order_id":{"type":"string","description":"ID de la orden de trabajo (GMAO)"}}}'
);

PRINT '=== Migration 158: report_templates table + 6 seeds completed ===';
