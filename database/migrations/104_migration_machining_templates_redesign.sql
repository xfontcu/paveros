/*
 * Migration 104: Machining Templates REDESIGN
 * PaverBD - 2026-03-26
 *
 * REDESIGN: Previous mig 097 used a flat table (1 row per phase).
 * New design: 2-table structure (header + phases) by component CATEGORY.
 * 17 templates: 12 fabrication + 5 repair/sharpening.
 * Metrology always is_mandatory=1, is_non_deletable=1.
 * TT/recubrimiento always is_subcontracted=1.
 */

-- ═══════════════════════════════════════════════════════
-- 1. DROP old view
-- ═══════════════════════════════════════════════════════
IF OBJECT_ID('engineering.v_machining_templates_summary', 'V') IS NOT NULL
    DROP VIEW engineering.v_machining_templates_summary;
GO

-- ═══════════════════════════════════════════════════════
-- 2. DROP old flat table (FK first)
-- ═══════════════════════════════════════════════════════
IF EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_mach_tmpl_phase')
    ALTER TABLE engineering.machining_templates DROP CONSTRAINT FK_mach_tmpl_phase;
GO

IF OBJECT_ID('engineering.machining_templates', 'U') IS NOT NULL
    DROP TABLE engineering.machining_templates;
GO

-- ═══════════════════════════════════════════════════════
-- 3. CREATE header table: engineering.machining_templates
-- ═══════════════════════════════════════════════════════
CREATE TABLE engineering.machining_templates (
    id UNIQUEIDENTIFIER DEFAULT NEWSEQUENTIALID() PRIMARY KEY,
    company_id TINYINT NOT NULL DEFAULT 1,
    template_code VARCHAR(30) NOT NULL UNIQUE,
    template_name NVARCHAR(200) NOT NULL,
    component_category VARCHAR(50) NOT NULL,
    description NVARCHAR(500) NULL,
    is_active BIT NOT NULL DEFAULT 1,
    created_at DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
    modified_at DATETIME2 NULL
);
GO

CREATE INDEX IX_machining_templates_category ON engineering.machining_templates(component_category);
GO

-- ═══════════════════════════════════════════════════════
-- 4. CREATE phases table: engineering.machining_template_phases
-- ═══════════════════════════════════════════════════════
CREATE TABLE engineering.machining_template_phases (
    id UNIQUEIDENTIFIER DEFAULT NEWSEQUENTIALID() PRIMARY KEY,
    template_id UNIQUEIDENTIFIER NOT NULL,
    phase_order INT NOT NULL,
    phase_name NVARCHAR(200) NOT NULL,
    phase_type VARCHAR(30) NOT NULL,
    machine_category VARCHAR(50) NULL,
    estimated_minutes INT NOT NULL,
    is_subcontracted BIT NOT NULL DEFAULT 0,
    is_mandatory BIT NOT NULL DEFAULT 0,
    is_non_deletable BIT NOT NULL DEFAULT 0,
    notes NVARCHAR(500) NULL,
    is_active BIT NOT NULL DEFAULT 1,

    CONSTRAINT FK_mtp_template FOREIGN KEY (template_id) REFERENCES engineering.machining_templates(id),
    CONSTRAINT CK_mtp_phase_type CHECK (phase_type IN (
        'corte_material','desbaste_cnc','acabado_cnc','edm_penetracion','edm_hilo',
        'rectificado_plano','rectificado_perfil','rectificado_cilindrico',
        'tratamiento_termico','recubrimiento','ajuste_manual','pulido',
        'taladrado','fresado','torneado','soldadura','montaje','metrologia',
        'desmontaje','evaluacion'
    ))
);
GO

CREATE INDEX IX_mtp_template_id ON engineering.machining_template_phases(template_id);
GO

-- ═══════════════════════════════════════════════════════
-- 5. SEED 17 templates
-- ═══════════════════════════════════════════════════════

-- Helper: insert template headers
INSERT INTO engineering.machining_templates (template_code, template_name, component_category, description) VALUES
('TPL-PUNZON-CORTE',     N'Punzón de corte',               'punzon_corte',       N'Fabricación completa de punzón de corte con EDM y rectificado'),
('TPL-MATRIZ-CORTE',     N'Matriz de corte',               'matriz_corte',       N'Fabricación completa de matriz de corte con EDM hilo'),
('TPL-PUNZON-FORMA',     N'Punzón de forma',               'punzon_forma',       N'Fabricación de punzón de forma con rectificado perfil y pulido'),
('TPL-MATRIZ-FORMA',     N'Matriz de forma',               'matriz_forma',       N'Fabricación de matriz de forma con EDM penetración'),
('TPL-PLACA-BASE',       N'Placa base',                    'placa_base',         N'Mecanizado de placa base con fresado y taladrado'),
('TPL-PLACA-GUIA',       N'Placa guía',                    'placa_guia',         N'Mecanizado de placa guía con EDM hilo'),
('TPL-PLACA-PISADORA',   N'Placa pisadora / sufridera',    'placa_pisadora',     N'Mecanizado de placa pisadora con tratamiento térmico'),
('TPL-COLUMNA-GUIA',     N'Columna / Casquillo guía',      'columna_guia',       N'Torneado y rectificado cilíndrico de columnas guía'),
('TPL-INSERTO',          N'Inserto / Postizo',             'inserto',            N'Fabricación de inserto con EDM y pulido'),
('TPL-CUCHILLA',         N'Cuchilla / Útil de corte',      'cuchilla',           N'Fabricación de cuchilla con rectificado perfil'),
('TPL-PIEZA-GENERICA',   N'Pieza genérica CNC',            'pieza_generica',     N'Mecanizado genérico CNC básico'),
('TPL-COMPRADO-MOD',     N'Componente comprado/modificado', 'comprado_modificado', N'Modificación de componente comprado'),
('TPL-AFILADO-PUNZON',   N'Afilado punzones',              'afilado_punzon',     N'Afilado y reacondicionamiento de punzones'),
('TPL-AFILADO-MATRIZ',   N'Afilado matrices',              'afilado_matriz',     N'Afilado y reacondicionamiento de matrices'),
('TPL-REPARACION',       N'Reparación componente',         'reparacion',         N'Reparación general con soldadura y re-mecanizado'),
('TPL-RECAMBIO-URGENTE', N'Recambio urgente',              'recambio_urgente',   N'Fabricación urgente de recambio'),
('TPL-AJUSTE-TROQUEL',   N'Ajuste de troquel',             'ajuste_troquel',     N'Ajuste fino y pulido de troquel completo');
GO

-- ═══════════════════════════════════════════════════════
-- 5.1 Punzón de corte (10 phases)
-- ═══════════════════════════════════════════════════════
DECLARE @tid UNIQUEIDENTIFIER;
SELECT @tid = id FROM engineering.machining_templates WHERE template_code = 'TPL-PUNZON-CORTE';
INSERT INTO engineering.machining_template_phases (template_id, phase_order, phase_name, phase_type, machine_category, estimated_minutes, is_subcontracted, is_mandatory, is_non_deletable) VALUES
(@tid, 1, N'Corte material',        'corte_material',      'saw',       15, 0, 0, 0),
(@tid, 2, N'Desbaste CNC',          'desbaste_cnc',        'cnc_mill',  120, 0, 0, 0),
(@tid, 3, N'Acabado CNC',           'acabado_cnc',         'cnc_mill',  90, 0, 0, 0),
(@tid, 4, N'EDM penetración',       'edm_penetracion',     'edm_sink',  60, 0, 0, 0),
(@tid, 5, N'Rectificado plano',     'rectificado_plano',   'grinder',   45, 0, 0, 0),
(@tid, 6, N'Tratamiento térmico',   'tratamiento_termico',  NULL,        0, 1, 0, 0),
(@tid, 7, N'Rectificado fino',      'rectificado_plano',   'grinder',   30, 0, 0, 0),
(@tid, 8, N'EDM hilo',              'edm_hilo',            'edm_wire',  80, 0, 0, 0),
(@tid, 9, N'Ajuste / pulido',       'ajuste_manual',       'bench',     40, 0, 0, 0),
(@tid,10, N'Metrología',            'metrologia',          'cmm',       30, 0, 1, 1);
GO

-- ═══════════════════════════════════════════════════════
-- 5.2 Matriz de corte (10 phases)
-- ═══════════════════════════════════════════════════════
DECLARE @tid UNIQUEIDENTIFIER;
SELECT @tid = id FROM engineering.machining_templates WHERE template_code = 'TPL-MATRIZ-CORTE';
INSERT INTO engineering.machining_template_phases (template_id, phase_order, phase_name, phase_type, machine_category, estimated_minutes, is_subcontracted, is_mandatory, is_non_deletable) VALUES
(@tid, 1, N'Corte material',        'corte_material',      'saw',       20, 0, 0, 0),
(@tid, 2, N'Desbaste CNC',          'desbaste_cnc',        'cnc_mill',  150, 0, 0, 0),
(@tid, 3, N'Acabado CNC',           'acabado_cnc',         'cnc_mill',  120, 0, 0, 0),
(@tid, 4, N'EDM penetración',       'edm_penetracion',     'edm_sink',  90, 0, 0, 0),
(@tid, 5, N'Rectificado plano',     'rectificado_plano',   'grinder',   60, 0, 0, 0),
(@tid, 6, N'Tratamiento térmico',   'tratamiento_termico',  NULL,        0, 1, 0, 0),
(@tid, 7, N'Rectificado fino',      'rectificado_plano',   'grinder',   45, 0, 0, 0),
(@tid, 8, N'EDM hilo',              'edm_hilo',            'edm_wire',  120, 0, 0, 0),
(@tid, 9, N'Ajuste',                'ajuste_manual',       'bench',     60, 0, 0, 0),
(@tid,10, N'Metrología',            'metrologia',          'cmm',       45, 0, 1, 1);
GO

-- ═══════════════════════════════════════════════════════
-- 5.3 Punzón de forma (8 phases)
-- ═══════════════════════════════════════════════════════
DECLARE @tid UNIQUEIDENTIFIER;
SELECT @tid = id FROM engineering.machining_templates WHERE template_code = 'TPL-PUNZON-FORMA';
INSERT INTO engineering.machining_template_phases (template_id, phase_order, phase_name, phase_type, machine_category, estimated_minutes, is_subcontracted, is_mandatory, is_non_deletable) VALUES
(@tid, 1, N'Corte material',        'corte_material',      'saw',       15, 0, 0, 0),
(@tid, 2, N'Desbaste CNC',          'desbaste_cnc',        'cnc_mill',  90, 0, 0, 0),
(@tid, 3, N'Acabado CNC',           'acabado_cnc',         'cnc_mill',  75, 0, 0, 0),
(@tid, 4, N'Rectificado perfil',    'rectificado_perfil',  'grinder',   60, 0, 0, 0),
(@tid, 5, N'Tratamiento térmico',   'tratamiento_termico',  NULL,        0, 1, 0, 0),
(@tid, 6, N'Rectificado fino',      'rectificado_plano',   'grinder',   30, 0, 0, 0),
(@tid, 7, N'Pulido',                'pulido',              'bench',     45, 0, 0, 0),
(@tid, 8, N'Metrología',            'metrologia',          'cmm',       30, 0, 1, 1);
GO

-- ═══════════════════════════════════════════════════════
-- 5.4 Matriz de forma (9 phases)
-- ═══════════════════════════════════════════════════════
DECLARE @tid UNIQUEIDENTIFIER;
SELECT @tid = id FROM engineering.machining_templates WHERE template_code = 'TPL-MATRIZ-FORMA';
INSERT INTO engineering.machining_template_phases (template_id, phase_order, phase_name, phase_type, machine_category, estimated_minutes, is_subcontracted, is_mandatory, is_non_deletable) VALUES
(@tid, 1, N'Corte material',        'corte_material',      'saw',       20, 0, 0, 0),
(@tid, 2, N'Desbaste CNC',          'desbaste_cnc',        'cnc_mill',  120, 0, 0, 0),
(@tid, 3, N'Acabado CNC',           'acabado_cnc',         'cnc_mill',  100, 0, 0, 0),
(@tid, 4, N'EDM penetración',       'edm_penetracion',     'edm_sink',  120, 0, 0, 0),
(@tid, 5, N'Rectificado plano',     'rectificado_plano',   'grinder',   45, 0, 0, 0),
(@tid, 6, N'Tratamiento térmico',   'tratamiento_termico',  NULL,        0, 1, 0, 0),
(@tid, 7, N'Rectificado fino',      'rectificado_plano',   'grinder',   40, 0, 0, 0),
(@tid, 8, N'Pulido',                'pulido',              'bench',     30, 0, 0, 0),
(@tid, 9, N'Metrología',            'metrologia',          'cmm',       45, 0, 1, 1);
GO

-- ═══════════════════════════════════════════════════════
-- 5.5 Placa base (5 phases)
-- ═══════════════════════════════════════════════════════
DECLARE @tid UNIQUEIDENTIFIER;
SELECT @tid = id FROM engineering.machining_templates WHERE template_code = 'TPL-PLACA-BASE';
INSERT INTO engineering.machining_template_phases (template_id, phase_order, phase_name, phase_type, machine_category, estimated_minutes, is_subcontracted, is_mandatory, is_non_deletable) VALUES
(@tid, 1, N'Corte material',        'corte_material',      'saw',       30, 0, 0, 0),
(@tid, 2, N'Fresado CNC',           'fresado',             'cnc_mill',  180, 0, 0, 0),
(@tid, 3, N'Taladrado',             'taladrado',           'cnc_mill',  60, 0, 0, 0),
(@tid, 4, N'Rectificado plano',     'rectificado_plano',   'grinder',   90, 0, 0, 0),
(@tid, 5, N'Metrología',            'metrologia',          'cmm',       30, 0, 1, 1);
GO

-- ═══════════════════════════════════════════════════════
-- 5.6 Placa guía (6 phases)
-- ═══════════════════════════════════════════════════════
DECLARE @tid UNIQUEIDENTIFIER;
SELECT @tid = id FROM engineering.machining_templates WHERE template_code = 'TPL-PLACA-GUIA';
INSERT INTO engineering.machining_template_phases (template_id, phase_order, phase_name, phase_type, machine_category, estimated_minutes, is_subcontracted, is_mandatory, is_non_deletable) VALUES
(@tid, 1, N'Corte material',        'corte_material',      'saw',       25, 0, 0, 0),
(@tid, 2, N'Fresado CNC',           'fresado',             'cnc_mill',  150, 0, 0, 0),
(@tid, 3, N'Taladrado',             'taladrado',           'cnc_mill',  45, 0, 0, 0),
(@tid, 4, N'Rectificado plano',     'rectificado_plano',   'grinder',   75, 0, 0, 0),
(@tid, 5, N'EDM hilo',              'edm_hilo',            'edm_wire',  60, 0, 0, 0),
(@tid, 6, N'Metrología',            'metrologia',          'cmm',       30, 0, 1, 1);
GO

-- ═══════════════════════════════════════════════════════
-- 5.7 Placa pisadora / sufridera (7 phases)
-- ═══════════════════════════════════════════════════════
DECLARE @tid UNIQUEIDENTIFIER;
SELECT @tid = id FROM engineering.machining_templates WHERE template_code = 'TPL-PLACA-PISADORA';
INSERT INTO engineering.machining_template_phases (template_id, phase_order, phase_name, phase_type, machine_category, estimated_minutes, is_subcontracted, is_mandatory, is_non_deletable) VALUES
(@tid, 1, N'Corte material',        'corte_material',      'saw',       25, 0, 0, 0),
(@tid, 2, N'Fresado CNC',           'fresado',             'cnc_mill',  120, 0, 0, 0),
(@tid, 3, N'Taladrado',             'taladrado',           'cnc_mill',  40, 0, 0, 0),
(@tid, 4, N'Rectificado plano',     'rectificado_plano',   'grinder',   60, 0, 0, 0),
(@tid, 5, N'Tratamiento térmico',   'tratamiento_termico',  NULL,        0, 1, 0, 0),
(@tid, 6, N'Rectificado fino',      'rectificado_plano',   'grinder',   30, 0, 0, 0),
(@tid, 7, N'Metrología',            'metrologia',          'cmm',       25, 0, 1, 1);
GO

-- ═══════════════════════════════════════════════════════
-- 5.8 Columna / Casquillo guía (4 phases)
-- ═══════════════════════════════════════════════════════
DECLARE @tid UNIQUEIDENTIFIER;
SELECT @tid = id FROM engineering.machining_templates WHERE template_code = 'TPL-COLUMNA-GUIA';
INSERT INTO engineering.machining_template_phases (template_id, phase_order, phase_name, phase_type, machine_category, estimated_minutes, is_subcontracted, is_mandatory, is_non_deletable) VALUES
(@tid, 1, N'Corte material',        'corte_material',      'saw',       10, 0, 0, 0),
(@tid, 2, N'Torneado CNC',          'torneado',            'cnc_lathe', 45, 0, 0, 0),
(@tid, 3, N'Rectificado cilíndrico','rectificado_cilindrico','grinder', 30, 0, 0, 0),
(@tid, 4, N'Metrología',            'metrologia',          'cmm',       15, 0, 1, 1);
GO

-- ═══════════════════════════════════════════════════════
-- 5.9 Inserto / Postizo (8 phases)
-- ═══════════════════════════════════════════════════════
DECLARE @tid UNIQUEIDENTIFIER;
SELECT @tid = id FROM engineering.machining_templates WHERE template_code = 'TPL-INSERTO';
INSERT INTO engineering.machining_template_phases (template_id, phase_order, phase_name, phase_type, machine_category, estimated_minutes, is_subcontracted, is_mandatory, is_non_deletable) VALUES
(@tid, 1, N'Corte material',        'corte_material',      'saw',       10, 0, 0, 0),
(@tid, 2, N'Desbaste CNC',          'desbaste_cnc',        'cnc_mill',  60, 0, 0, 0),
(@tid, 3, N'Acabado CNC',           'acabado_cnc',         'cnc_mill',  45, 0, 0, 0),
(@tid, 4, N'EDM penetración',       'edm_penetracion',     'edm_sink',  40, 0, 0, 0),
(@tid, 5, N'Tratamiento térmico',   'tratamiento_termico',  NULL,        0, 1, 0, 0),
(@tid, 6, N'Rectificado fino',      'rectificado_plano',   'grinder',   20, 0, 0, 0),
(@tid, 7, N'Pulido',                'pulido',              'bench',     25, 0, 0, 0),
(@tid, 8, N'Metrología',            'metrologia',          'cmm',       20, 0, 1, 1);
GO

-- ═══════════════════════════════════════════════════════
-- 5.10 Cuchilla / Útil de corte (7 phases)
-- ═══════════════════════════════════════════════════════
DECLARE @tid UNIQUEIDENTIFIER;
SELECT @tid = id FROM engineering.machining_templates WHERE template_code = 'TPL-CUCHILLA';
INSERT INTO engineering.machining_template_phases (template_id, phase_order, phase_name, phase_type, machine_category, estimated_minutes, is_subcontracted, is_mandatory, is_non_deletable) VALUES
(@tid, 1, N'Corte material',        'corte_material',      'saw',       10, 0, 0, 0),
(@tid, 2, N'Fresado CNC',           'fresado',             'cnc_mill',  60, 0, 0, 0),
(@tid, 3, N'Rectificado plano',     'rectificado_plano',   'grinder',   40, 0, 0, 0),
(@tid, 4, N'Rectificado perfil',    'rectificado_perfil',  'grinder',   50, 0, 0, 0),
(@tid, 5, N'Tratamiento térmico',   'tratamiento_termico',  NULL,        0, 1, 0, 0),
(@tid, 6, N'Rectificado fino',      'rectificado_plano',   'grinder',   25, 0, 0, 0),
(@tid, 7, N'Metrología',            'metrologia',          'cmm',       20, 0, 1, 1);
GO

-- ═══════════════════════════════════════════════════════
-- 5.11 Pieza genérica CNC (4 phases)
-- ═══════════════════════════════════════════════════════
DECLARE @tid UNIQUEIDENTIFIER;
SELECT @tid = id FROM engineering.machining_templates WHERE template_code = 'TPL-PIEZA-GENERICA';
INSERT INTO engineering.machining_template_phases (template_id, phase_order, phase_name, phase_type, machine_category, estimated_minutes, is_subcontracted, is_mandatory, is_non_deletable) VALUES
(@tid, 1, N'Corte material',        'corte_material',      'saw',       15, 0, 0, 0),
(@tid, 2, N'Desbaste CNC',          'desbaste_cnc',        'cnc_mill',  90, 0, 0, 0),
(@tid, 3, N'Acabado CNC',           'acabado_cnc',         'cnc_mill',  60, 0, 0, 0),
(@tid, 4, N'Metrología',            'metrologia',          'cmm',       25, 0, 1, 1);
GO

-- ═══════════════════════════════════════════════════════
-- 5.12 Componente comprado/modificado (3 phases)
-- ═══════════════════════════════════════════════════════
DECLARE @tid UNIQUEIDENTIFIER;
SELECT @tid = id FROM engineering.machining_templates WHERE template_code = 'TPL-COMPRADO-MOD';
INSERT INTO engineering.machining_template_phases (template_id, phase_order, phase_name, phase_type, machine_category, estimated_minutes, is_subcontracted, is_mandatory, is_non_deletable) VALUES
(@tid, 1, N'Fresado CNC',           'fresado',             'cnc_mill',  30, 0, 0, 0),
(@tid, 2, N'Taladrado',             'taladrado',           'cnc_mill',  20, 0, 0, 0),
(@tid, 3, N'Metrología',            'metrologia',          'cmm',       15, 0, 1, 1);
GO

-- ═══════════════════════════════════════════════════════
-- 5.13 Afilado punzones (6 phases)
-- ═══════════════════════════════════════════════════════
DECLARE @tid UNIQUEIDENTIFIER;
SELECT @tid = id FROM engineering.machining_templates WHERE template_code = 'TPL-AFILADO-PUNZON';
INSERT INTO engineering.machining_template_phases (template_id, phase_order, phase_name, phase_type, machine_category, estimated_minutes, is_subcontracted, is_mandatory, is_non_deletable) VALUES
(@tid, 1, N'Desmontaje',            'desmontaje',          'bench',     20, 0, 0, 0),
(@tid, 2, N'Rectificado plano',     'rectificado_plano',   'grinder',   25, 0, 0, 0),
(@tid, 3, N'Rectificado perfil',    'rectificado_perfil',  'grinder',   30, 0, 0, 0),
(@tid, 4, N'Pulido',                'pulido',              'bench',     15, 0, 0, 0),
(@tid, 5, N'Metrología',            'metrologia',          'cmm',       20, 0, 1, 1),
(@tid, 6, N'Montaje',               'montaje',             'bench',     20, 0, 0, 0);
GO

-- ═══════════════════════════════════════════════════════
-- 5.14 Afilado matrices (6 phases)
-- ═══════════════════════════════════════════════════════
DECLARE @tid UNIQUEIDENTIFIER;
SELECT @tid = id FROM engineering.machining_templates WHERE template_code = 'TPL-AFILADO-MATRIZ';
INSERT INTO engineering.machining_template_phases (template_id, phase_order, phase_name, phase_type, machine_category, estimated_minutes, is_subcontracted, is_mandatory, is_non_deletable) VALUES
(@tid, 1, N'Desmontaje',            'desmontaje',          'bench',     25, 0, 0, 0),
(@tid, 2, N'Rectificado plano',     'rectificado_plano',   'grinder',   30, 0, 0, 0),
(@tid, 3, N'Rectificado perfil',    'rectificado_perfil',  'grinder',   40, 0, 0, 0),
(@tid, 4, N'Pulido',                'pulido',              'bench',     20, 0, 0, 0),
(@tid, 5, N'Metrología',            'metrologia',          'cmm',       25, 0, 1, 1),
(@tid, 6, N'Montaje',               'montaje',             'bench',     25, 0, 0, 0);
GO

-- ═══════════════════════════════════════════════════════
-- 5.15 Reparación componente (7 phases)
-- ═══════════════════════════════════════════════════════
DECLARE @tid UNIQUEIDENTIFIER;
SELECT @tid = id FROM engineering.machining_templates WHERE template_code = 'TPL-REPARACION';
INSERT INTO engineering.machining_template_phases (template_id, phase_order, phase_name, phase_type, machine_category, estimated_minutes, is_subcontracted, is_mandatory, is_non_deletable) VALUES
(@tid, 1, N'Desmontaje',            'desmontaje',          'bench',     20, 0, 0, 0),
(@tid, 2, N'Evaluación daño',       'evaluacion',          'bench',     30, 0, 0, 0),
(@tid, 3, N'Soldadura',             'soldadura',           'welder',    60, 0, 0, 0),
(@tid, 4, N'Fresado CNC',           'fresado',             'cnc_mill',  45, 0, 0, 0),
(@tid, 5, N'Rectificado',           'rectificado_plano',   'grinder',   30, 0, 0, 0),
(@tid, 6, N'Metrología',            'metrologia',          'cmm',       25, 0, 1, 1),
(@tid, 7, N'Montaje',               'montaje',             'bench',     20, 0, 0, 0);
GO

-- ═══════════════════════════════════════════════════════
-- 5.16 Recambio urgente (6 phases)
-- ═══════════════════════════════════════════════════════
DECLARE @tid UNIQUEIDENTIFIER;
SELECT @tid = id FROM engineering.machining_templates WHERE template_code = 'TPL-RECAMBIO-URGENTE';
INSERT INTO engineering.machining_template_phases (template_id, phase_order, phase_name, phase_type, machine_category, estimated_minutes, is_subcontracted, is_mandatory, is_non_deletable) VALUES
(@tid, 1, N'Corte material',        'corte_material',      'saw',       15, 0, 0, 0),
(@tid, 2, N'Desbaste CNC',          'desbaste_cnc',        'cnc_mill',  90, 0, 0, 0),
(@tid, 3, N'Acabado CNC',           'acabado_cnc',         'cnc_mill',  60, 0, 0, 0),
(@tid, 4, N'Tratamiento térmico',   'tratamiento_termico',  NULL,        0, 1, 0, 0),
(@tid, 5, N'Rectificado fino',      'rectificado_plano',   'grinder',   30, 0, 0, 0),
(@tid, 6, N'Metrología',            'metrologia',          'cmm',       25, 0, 1, 1);
GO

-- ═══════════════════════════════════════════════════════
-- 5.17 Ajuste de troquel (5 phases)
-- ═══════════════════════════════════════════════════════
DECLARE @tid UNIQUEIDENTIFIER;
SELECT @tid = id FROM engineering.machining_templates WHERE template_code = 'TPL-AJUSTE-TROQUEL';
INSERT INTO engineering.machining_template_phases (template_id, phase_order, phase_name, phase_type, machine_category, estimated_minutes, is_subcontracted, is_mandatory, is_non_deletable) VALUES
(@tid, 1, N'Desmontaje parcial',    'desmontaje',          'bench',     15, 0, 0, 0),
(@tid, 2, N'Ajuste manual',         'ajuste_manual',       'bench',     45, 0, 0, 0),
(@tid, 3, N'Pulido',                'pulido',              'bench',     20, 0, 0, 0),
(@tid, 4, N'Metrología',            'metrologia',          'cmm',       20, 0, 1, 1),
(@tid, 5, N'Montaje',               'montaje',             'bench',     15, 0, 0, 0);
GO

-- ═══════════════════════════════════════════════════════
-- 6. Recreate summary view
-- ═══════════════════════════════════════════════════════
CREATE VIEW engineering.v_machining_templates_summary AS
SELECT
    t.id AS template_id,
    t.template_code,
    t.template_name,
    t.component_category,
    t.description,
    t.is_active,
    COUNT(p.id) AS total_phases,
    SUM(p.estimated_minutes) AS total_minutes,
    SUM(CASE WHEN p.is_mandatory = 1 THEN 1 ELSE 0 END) AS mandatory_phases,
    SUM(CASE WHEN p.is_subcontracted = 1 THEN 1 ELSE 0 END) AS subcontracted_phases,
    STRING_AGG(p.phase_name, N' → ') WITHIN GROUP (ORDER BY p.phase_order) AS phase_sequence
FROM engineering.machining_templates t
LEFT JOIN engineering.machining_template_phases p ON p.template_id = t.id AND p.is_active = 1
GROUP BY t.id, t.template_code, t.template_name, t.component_category, t.description, t.is_active;
GO

-- ═══════════════════════════════════════════════════════
-- 7. Register in object_index
-- ═══════════════════════════════════════════════════════
IF EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA = 'nexus' AND TABLE_NAME = 'object_index')
BEGIN
    IF NOT EXISTS (SELECT 1 FROM nexus.object_index WHERE object_name = 'engineering.machining_templates')
        INSERT INTO nexus.object_index (object_type, schema_name, object_name, description, department)
        VALUES ('table', 'engineering', 'engineering.machining_templates', N'Plantillas de mecanizado por categoría de componente', N'Ingeniería');

    IF NOT EXISTS (SELECT 1 FROM nexus.object_index WHERE object_name = 'engineering.machining_template_phases')
        INSERT INTO nexus.object_index (object_type, schema_name, object_name, description, department)
        VALUES ('table', 'engineering', 'engineering.machining_template_phases', N'Fases de plantillas de mecanizado', N'Ingeniería');
END
GO

PRINT '=== Migration 104: Machining Templates REDESIGN completed ===';
GO
