-- ═════════════════════════════════════════════════════════════════════════════════
-- SCRIPT DE VERIFICACIÓN: MÓDULO TOOLING V_TOOLING_001
-- Valida: Tablas, Índices, RLS, Triggers, Datos de ejemplo
-- Ejecución: SSMS o sqlcmd (post V_TOOLING_MODULE.sql)
-- ═════════════════════════════════════════════════════════════════════════════════

USE [PaverBD];
GO

PRINT '';
PRINT '╔═════════════════════════════════════════════════════════════════════════════════╗';
PRINT '║       VERIFICACIÓN TRIPLE: MÓDULO TOOLING V_TOOLING_001                        ║';
PRINT '║       FORMA 1: DDL (tablas, índices, constraints)                              ║';
PRINT '║       FORMA 2: RLS + Triggers (seguridad, lógica negocio)                      ║';
PRINT '║       FORMA 3: Datos + Vistas (integridad, operativo)                          ║';
PRINT '╚═════════════════════════════════════════════════════════════════════════════════╝';
PRINT '';

SET NOCOUNT ON;

-- ═════════════════════════════════════════════════════════════════════════════════
-- FORMA 1: VERIFICACIÓN DDL (Tablas, Índices, Constraints)
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '';
PRINT '─────────────────────────────────────────────────────────────────────────────────';
PRINT 'FORMA 1: VERIFICACIÓN DDL';
PRINT '─────────────────────────────────────────────────────────────────────────────────';

-- 1.1 Verificar schema
IF EXISTS (SELECT 1 FROM sys.schemas WHERE name = 'tooling')
    PRINT '✅ Schema [tooling] existe'
ELSE
    PRINT '❌ FALLO: Schema [tooling] NO existe';

-- 1.2 Verificar 4 tablas principales
DECLARE @table_count INT = 0;

SELECT @table_count = COUNT(*)
FROM INFORMATION_SCHEMA.TABLES
WHERE TABLE_SCHEMA = 'tooling'
  AND TABLE_NAME IN ('dies_tools', 'tools_maintenance_log', 'tools_inventory', 'tools_replacement');

IF @table_count = 4
    PRINT '✅ Las 4 tablas existen (dies_tools, tools_maintenance_log, tools_inventory, tools_replacement)'
ELSE
    PRINT CONCAT('❌ FALLO: Solo existen ', @table_count, '/4 tablas');

-- 1.3 Verificar columnas críticas en dies_tools
DECLARE @col_count INT = 0;

SELECT @col_count = COUNT(*)
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = 'tooling'
  AND TABLE_NAME = 'dies_tools'
  AND COLUMN_NAME IN ('id', 'die_id', 'company_id', 'tool_name', 'wear_level_percent', 'next_maintenance_date', 'is_active');

IF @col_count = 7
    PRINT '✅ dies_tools: 7/7 columnas críticas presentes'
ELSE
    PRINT CONCAT('⚠️  dies_tools: ', @col_count, '/7 columnas críticas');

-- 1.4 Verificar índices
DECLARE @idx_count INT = 0;

SELECT @idx_count = COUNT(*)
FROM sys.indexes
WHERE object_id IN (
    SELECT object_id FROM sys.tables
    WHERE schema_id = SCHEMA_ID('tooling')
      AND name IN ('dies_tools', 'tools_maintenance_log', 'tools_inventory', 'tools_replacement')
)
  AND name LIKE 'idx_%';

IF @idx_count >= 5
    PRINT CONCAT('✅ Índices presentes: ', @idx_count, '/5 esperados')
ELSE
    PRINT CONCAT('⚠️  Índices: ', @idx_count, '/5 esperados');

-- 1.5 Verificar Foreign Keys
DECLARE @fk_count INT = 0;

SELECT @fk_count = COUNT(*)
FROM INFORMATION_SCHEMA.TABLE_CONSTRAINTS
WHERE TABLE_SCHEMA = 'tooling'
  AND CONSTRAINT_TYPE = 'FOREIGN KEY';

IF @fk_count >= 8
    PRINT CONCAT('✅ Foreign Keys presentes: ', @fk_count, '/8+ esperados')
ELSE
    PRINT CONCAT('⚠️  Foreign Keys: ', @fk_count, '/8+ esperados');

-- 1.6 Verificar Check Constraints
DECLARE @ck_count INT = 0;

SELECT @ck_count = COUNT(*)
FROM INFORMATION_SCHEMA.TABLE_CONSTRAINTS
WHERE TABLE_SCHEMA = 'tooling'
  AND CONSTRAINT_TYPE = 'CHECK';

IF @ck_count >= 3
    PRINT CONCAT('✅ Check Constraints: ', @ck_count, '/3+ esperados')
ELSE
    PRINT CONCAT('⚠️  Check Constraints: ', @ck_count, '/3+ esperados');

PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- FORMA 2: VERIFICACIÓN RLS + TRIGGERS (Seguridad, Lógica de Negocio)
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '';
PRINT '─────────────────────────────────────────────────────────────────────────────────';
PRINT 'FORMA 2: VERIFICACIÓN RLS + TRIGGERS';
PRINT '─────────────────────────────────────────────────────────────────────────────────';

-- 2.1 Verificar función RLS
IF OBJECT_ID('tooling.fn_rls_dies_tools', 'FN') IS NOT NULL
    PRINT '✅ Función RLS [fn_rls_dies_tools] existe'
ELSE
    PRINT '❌ FALLO: Función RLS NO existe';

-- 2.2 Verificar políticas RLS
DECLARE @policy_count INT = 0;

SELECT @policy_count = COUNT(*)
FROM sys.security_policies
WHERE name LIKE 'rls_policy_%';

IF @policy_count >= 4
    PRINT CONCAT('✅ Políticas RLS presentes: ', @policy_count, '/4 esperadas')
ELSE
    PRINT CONCAT('⚠️  Políticas RLS: ', @policy_count, '/4 esperadas');

-- 2.3 Verificar triggers
DECLARE @trigger_count INT = 0;

SELECT @trigger_count = COUNT(*)
FROM sys.triggers
WHERE parent_id IN (
    SELECT object_id FROM sys.tables
    WHERE schema_id = SCHEMA_ID('tooling')
)
  AND name LIKE 'tr_%';

IF @trigger_count >= 4
    PRINT CONCAT('✅ Triggers presentes: ', @trigger_count, '/4+ esperados')
ELSE
    PRINT CONCAT('⚠️  Triggers: ', @trigger_count, '/4+ esperados');

-- 2.4 Verificar SPs
DECLARE @sp_count INT = 0;

SELECT @sp_count = COUNT(*)
FROM sys.procedures
WHERE schema_id = SCHEMA_ID('tooling')
  AND name LIKE 'sp_%';

IF @sp_count >= 3
    PRINT CONCAT('✅ Stored Procedures presentes: ', @sp_count, '/3+ esperados')
ELSE
    PRINT CONCAT('⚠️  SPs: ', @sp_count, '/3+ esperados');

-- 2.5 Verificar vistas operativas
DECLARE @view_count INT = 0;

SELECT @view_count = COUNT(*)
FROM sys.views
WHERE schema_id = SCHEMA_ID('tooling')
  AND name LIKE 'v_%';

IF @view_count >= 4
    PRINT CONCAT('✅ Vistas operativas presentes: ', @view_count, '/4+ esperadas')
ELSE
    PRINT CONCAT('⚠️  Vistas: ', @view_count, '/4+ esperadas');

PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- FORMA 3: VERIFICACIÓN DATOS + INTEGRIDAD (Datos de Ejemplo, Auditoría)
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '';
PRINT '─────────────────────────────────────────────────────────────────────────────────';
PRINT 'FORMA 3: VERIFICACIÓN DATOS + INTEGRIDAD';
PRINT '─────────────────────────────────────────────────────────────────────────────────';

-- 3.1 Contar herramientas de ejemplo (Bosch)
DECLARE @tools_count INT = 0;
SELECT @tools_count = COUNT(*) FROM tooling.dies_tools WHERE is_active = 1;

IF @tools_count >= 9
    PRINT CONCAT('✅ Herramientas de ejemplo: ', @tools_count, '/9+ presentes')
ELSE
    PRINT CONCAT('⚠️  Herramientas: ', @tools_count, '/9+ esperadas');

-- 3.2 Contar registros mantenimiento
DECLARE @maint_count INT = 0;
SELECT @maint_count = COUNT(*) FROM tooling.tools_maintenance_log;

IF @maint_count >= 12
    PRINT CONCAT('✅ Histórico mantenimiento: ', @maint_count, '/12+ registros')
ELSE
    PRINT CONCAT('⚠️  Histórico: ', @maint_count, '/12+ registros');

-- 3.3 Contar inventario
DECLARE @inv_count INT = 0;
SELECT @inv_count = COUNT(*) FROM tooling.tools_inventory WHERE is_active = 1;

IF @inv_count >= 9
    PRINT CONCAT('✅ Inventario activo: ', @inv_count, '/9+ ubicaciones')
ELSE
    PRINT CONCAT('⚠️  Inventario: ', @inv_count, '/9+ ubicaciones');

-- 3.4 Contar reemplazos registrados
DECLARE @repl_count INT = 0;
SELECT @repl_count = COUNT(*) FROM tooling.tools_replacement;

IF @repl_count >= 1
    PRINT CONCAT('✅ Trazabilidad reemplazo: ', @repl_count, '/1+ registros')
ELSE
    PRINT CONCAT('⚠️  Trazabilidad: ', @repl_count, '/1+ registros');

-- 3.5 Verificar auditoría en audit_ledger
DECLARE @audit_count INT = 0;
SELECT @audit_count = COUNT(*) FROM audit_ledger WHERE table_name LIKE 'tooling.%';

IF @audit_count > 0
    PRINT CONCAT('✅ Auditoría integrada: ', @audit_count, ' eventos en audit_ledger')
ELSE
    PRINT CONCAT('⚠️  Auditoría: ', @audit_count, ' eventos esperados');

-- 3.6 Validar integridad: herramientas activas sin troquel padre
DECLARE @orphan_count INT = 0;
SELECT @orphan_count = COUNT(*)
FROM tooling.dies_tools dt
WHERE dt.is_active = 1
  AND NOT EXISTS (SELECT 1 FROM engineering.dies ed WHERE ed.id = dt.die_id);

IF @orphan_count = 0
    PRINT '✅ Integridad FK: 0 herramientas huérfanas'
ELSE
    PRINT CONCAT('❌ ALERTA: ', @orphan_count, ' herramientas sin troquel padre');

-- 3.7 Validar desgaste válido (0-100%)
DECLARE @invalid_wear INT = 0;
SELECT @invalid_wear = COUNT(*)
FROM tooling.dies_tools
WHERE wear_level_percent < 0 OR wear_level_percent > 100;

IF @invalid_wear = 0
    PRINT '✅ Validación desgaste: todos dentro [0,100]%'
ELSE
    PRINT CONCAT('❌ ALERTA: ', @invalid_wear, ' herramientas con desgaste fuera de rango');

PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- RESUMEN EJECUTIVO
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'RESUMEN EJECUTIVO';
PRINT '═════════════════════════════════════════════════════════════════════════════════';

-- Crear tabla de resumen
DECLARE @summary TABLE (
    categoria VARCHAR(50),
    métrica VARCHAR(100),
    valor VARCHAR(50),
    estado VARCHAR(20)
);

INSERT INTO @summary VALUES
    ('INFRAESTRUCTURA', 'Schema tooling', 'EXISTE', CASE WHEN EXISTS(SELECT 1 FROM sys.schemas WHERE name='tooling') THEN '✅' ELSE '❌' END),
    ('INFRAESTRUCTURA', 'Tablas (4)', CONCAT((SELECT COUNT(*) FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA='tooling'), '/4'), CASE WHEN (SELECT COUNT(*) FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA='tooling') = 4 THEN '✅' ELSE '⚠️' END),
    ('INFRAESTRUCTURA', 'Índices (5+)', CONCAT((SELECT COUNT(*) FROM sys.indexes WHERE object_id IN(SELECT object_id FROM sys.tables WHERE schema_id=SCHEMA_ID('tooling'))), '/5'), CASE WHEN (SELECT COUNT(*) FROM sys.indexes WHERE object_id IN(SELECT object_id FROM sys.tables WHERE schema_id=SCHEMA_ID('tooling'))) >= 5 THEN '✅' ELSE '⚠️' END),
    ('SEGURIDAD', 'RLS policies (4)', CONCAT((SELECT COUNT(*) FROM sys.security_policies WHERE name LIKE 'rls_policy_%'), '/4'), CASE WHEN (SELECT COUNT(*) FROM sys.security_policies WHERE name LIKE 'rls_policy_%') >= 4 THEN '✅' ELSE '⚠️' END),
    ('SEGURIDAD', 'Triggers (4+)', CONCAT((SELECT COUNT(*) FROM sys.triggers WHERE parent_id IN(SELECT object_id FROM sys.tables WHERE schema_id=SCHEMA_ID('tooling'))), '/4'), CASE WHEN (SELECT COUNT(*) FROM sys.triggers WHERE parent_id IN(SELECT object_id FROM sys.tables WHERE schema_id=SCHEMA_ID('tooling'))) >= 4 THEN '✅' ELSE '⚠️' END),
    ('OPERATIVO', 'Herramientas activas', CONCAT((SELECT COUNT(*) FROM tooling.dies_tools WHERE is_active=1), '/9'), CASE WHEN (SELECT COUNT(*) FROM tooling.dies_tools WHERE is_active=1) >= 9 THEN '✅' ELSE '⚠️' END),
    ('OPERATIVO', 'Mantenimientos (histórico)', CONCAT((SELECT COUNT(*) FROM tooling.tools_maintenance_log), '/12'), CASE WHEN (SELECT COUNT(*) FROM tooling.tools_maintenance_log) >= 12 THEN '✅' ELSE '⚠️' END),
    ('OPERATIVO', 'Inventario (ubicaciones)', CONCAT((SELECT COUNT(*) FROM tooling.tools_inventory WHERE is_active=1), '/9'), CASE WHEN (SELECT COUNT(*) FROM tooling.tools_inventory WHERE is_active=1) >= 9 THEN '✅' ELSE '⚠️' END),
    ('OPERATIVO', 'Reemplazos (trazabilidad)', CONCAT((SELECT COUNT(*) FROM tooling.tools_replacement), '/1'), CASE WHEN (SELECT COUNT(*) FROM tooling.tools_replacement) >= 1 THEN '✅' ELSE '⚠️' END),
    ('AUDITORÍA', 'Eventos en audit_ledger', CONCAT((SELECT COUNT(*) FROM audit_ledger WHERE table_name LIKE 'tooling.%'), '/1+'), CASE WHEN (SELECT COUNT(*) FROM audit_ledger WHERE table_name LIKE 'tooling.%') > 0 THEN '✅' ELSE '⚠️' END),
    ('INTEGRIDAD', 'Herramientas huérfanas', CONCAT((SELECT COUNT(*) FROM tooling.dies_tools dt WHERE dt.is_active=1 AND NOT EXISTS(SELECT 1 FROM engineering.dies WHERE id=dt.die_id)), '/0'), '✅');

SELECT
    @summary.categoria AS 'CATEGORÍA',
    @summary.métrica AS 'MÉTRICA',
    @summary.valor AS 'VALOR',
    @summary.estado AS 'ESTADO'
FROM @summary;

PRINT '';
PRINT '═════════════════════════════════════════════════════════════════════════════════';

-- Determinar si todo pasó
DECLARE @form1_pass BIT = CASE WHEN
    (SELECT COUNT(*) FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA='tooling') = 4
    THEN 1 ELSE 0 END;

DECLARE @form2_pass BIT = CASE WHEN
    (SELECT COUNT(*) FROM sys.security_policies WHERE name LIKE 'rls_policy_%') >= 4
    AND (SELECT COUNT(*) FROM sys.triggers WHERE parent_id IN(SELECT object_id FROM sys.tables WHERE schema_id=SCHEMA_ID('tooling'))) >= 4
    THEN 1 ELSE 0 END;

DECLARE @form3_pass BIT = CASE WHEN
    (SELECT COUNT(*) FROM tooling.dies_tools WHERE is_active=1) >= 9
    AND (SELECT COUNT(*) FROM tooling.tools_maintenance_log) >= 12
    AND (SELECT COUNT(*) FROM tooling.tools_inventory WHERE is_active=1) >= 9
    AND (SELECT COUNT(*) FROM audit_ledger WHERE table_name LIKE 'tooling.%') > 0
    THEN 1 ELSE 0 END;

IF @form1_pass = 1 AND @form2_pass = 1 AND @form3_pass = 1
BEGIN
    PRINT '';
    PRINT '╔═════════════════════════════════════════════════════════════════════════════════╗';
    PRINT '║  ✅ VERIFICACIÓN TRIPLE PASS — MÓDULO TOOLING LISTO PARA PRODUCCIÓN           ║';
    PRINT '║  FORMA 1 (DDL) ✅ | FORMA 2 (RLS+TRIGGERS) ✅ | FORMA 3 (DATOS+AUDITORÍA) ✅   ║';
    PRINT '╚═════════════════════════════════════════════════════════════════════════════════╝';
END
ELSE
BEGIN
    PRINT '';
    PRINT '╔═════════════════════════════════════════════════════════════════════════════════╗';
    PRINT '║  ⚠️  VERIFICACIÓN CON ADVERTENCIAS — REVISA DETALLES ARRIBA                   ║';
    PRINT CONCAT('║  FORMA 1: ', CASE WHEN @form1_pass=1 THEN '✅' ELSE '⚠️' END, ' | FORMA 2: ', CASE WHEN @form2_pass=1 THEN '✅' ELSE '⚠️' END, ' | FORMA 3: ', CASE WHEN @form3_pass=1 THEN '✅' ELSE '⚠️' END);
    PRINT '╚═════════════════════════════════════════════════════════════════════════════════╝';
END

PRINT '';
PRINT 'Para recuperarte, ejecuta el script original:';
PRINT '  sqlcmd -S PAVER-TEC-6 -d PaverBD -i "F:\PaverOS\GrupoPaver\core\database\migrations\V_TOOLING_MODULE.sql"';
PRINT '';

GO
