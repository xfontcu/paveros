-- =========================================================================
-- V242: CREATE RLS POLICIES FOR FASE 2 (Executable via SSMS)
-- Fecha: 2026-04-22
-- Propósito: Implementar 4 RLS policies críticas para aislamiento de datos
-- Equipo: OPUS, SONNET, HAIKU, PM + 47 Expertos BD
-- =========================================================================

USE [PaverBD];
GO

-- =======================================================================
-- PARTE 1: VALIDACIÓN PRE-EJECUCIÓN
-- =======================================================================
PRINT '=== VALIDACIÓN PRE-EJECUCIÓN ===';
PRINT 'Verificando estructura requerida...';

-- Verificar que compliance schema existe
IF NOT EXISTS (SELECT * FROM sys.schemas WHERE name = 'compliance')
BEGIN
    PRINT '❌ ERROR: Schema compliance no existe. Crear primero.';
    RAISERROR ('Schema compliance requerido', 16, 1);
END;

-- Verificar que rls_policies tabla existe
IF NOT EXISTS (SELECT * FROM sys.objects WHERE name = 'rls_policies' AND schema_id = SCHEMA_ID('compliance'))
BEGIN
    PRINT '❌ ERROR: Tabla compliance.rls_policies no existe. Crear primero.';
    RAISERROR ('Tabla rls_policies requerida', 16, 1);
END;

-- Verificar estructura de rls_policies
DECLARE @column_count INT;
SELECT @column_count = COUNT(*) FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = 'compliance' AND TABLE_NAME = 'rls_policies';

IF @column_count < 8
BEGIN
    PRINT '❌ ERROR: Tabla rls_policies tiene columnas insuficientes (' + CAST(@column_count AS VARCHAR) + '/8)';
    RAISERROR ('Estructura de rls_policies incompleta', 16, 1);
END;

PRINT '✅ Pre-validación completada. Proceeding...';
PRINT '';

-- =======================================================================
-- PARTE 2: LIMPIAR POLÍTICAS ANTIGUAS (si existen)
-- =======================================================================
PRINT '=== LIMPIEZA DE POLÍTICAS ANTIGUAS ===';

DELETE FROM compliance.rls_policies
WHERE policy_name IN (
    'rls_policy_dies_company_isolation',
    'rls_policy_staff_company_isolation',
    'rls_policy_concilio_company_isolation',
    'rls_policy_salaries_company_isolation'
);

PRINT '✅ Políticas antiguas eliminadas (si existían)';
PRINT '';

-- =======================================================================
-- PARTE 3: CREAR NUEVAS RLS POLICIES (4 CRÍTICAS)
-- =======================================================================
PRINT '=== CREANDO 4 RLS POLICIES CRÍTICAS ===';

BEGIN TRANSACTION;

-- POLICY 1: DIES (Engineering - DIE equipment & versions)
INSERT INTO compliance.rls_policies
    (table_name, policy_name, filter_predicate, enforcement_type, enabled, created_date, created_by)
VALUES (
    'engineering.dies',
    'rls_policy_dies_company_isolation',
    'company_id = CAST(SESSION_CONTEXT(N''company_id'') AS INT)',
    'ALL',
    1,
    SYSDATETIME(),
    SYSTEM_USER
);
PRINT '✅ POLICY 1 creada: dies (Engineering)';

-- POLICY 2: STAFF (HR - Salary, Medical, Biometric - CRÍTICO)
INSERT INTO compliance.rls_policies
    (table_name, policy_name, filter_predicate, enforcement_type, enabled, created_date, created_by)
VALUES (
    'box00_adn.staff',
    'rls_policy_staff_company_isolation',
    'company_id = CAST(SESSION_CONTEXT(N''company_id'') AS INT)',
    'ALL',
    1,
    SYSDATETIME(),
    SYSTEM_USER
);
PRINT '✅ POLICY 2 creada: staff (HR - PII)';

-- POLICY 3: CONCILIO (Commercial - Financial - CRÍTICO)
INSERT INTO compliance.rls_policies
    (table_name, policy_name, filter_predicate, enforcement_type, enabled, created_date, created_by)
VALUES (
    'commercial.concilio_v27',
    'rls_policy_concilio_company_isolation',
    'company_id = CAST(SESSION_CONTEXT(N''company_id'') AS INT)',
    'ALL',
    1,
    SYSDATETIME(),
    SYSTEM_USER
);
PRINT '✅ POLICY 3 creada: concilio (Commercial - Financial)';

-- POLICY 4: SALARIES (HR - Salary isolation - CRÍTICO)
INSERT INTO compliance.rls_policies
    (table_name, policy_name, filter_predicate, enforcement_type, enabled, created_date, created_by)
VALUES (
    'rrhh.salaries',
    'rls_policy_salaries_company_isolation',
    'company_id = CAST(SESSION_CONTEXT(N''company_id'') AS INT)',
    'ALL',
    1,
    SYSDATETIME(),
    SYSTEM_USER
);
PRINT '✅ POLICY 4 creada: salaries (HR - Salary/PII)';

-- =======================================================================
-- PARTE 4: VALIDACIÓN POST-INSERT
-- =======================================================================

DECLARE @inserted_count INT;
SELECT @inserted_count = COUNT(*) FROM compliance.rls_policies
WHERE policy_name IN (
    'rls_policy_dies_company_isolation',
    'rls_policy_staff_company_isolation',
    'rls_policy_concilio_company_isolation',
    'rls_policy_salaries_company_isolation'
);

IF @inserted_count = 4
BEGIN
    PRINT '';
    PRINT '✅ VALIDACIÓN: 4/4 policies insertadas correctamente';
    COMMIT TRANSACTION;
END
ELSE
BEGIN
    PRINT '';
    PRINT '❌ ERROR: Solo ' + CAST(@inserted_count AS VARCHAR) + '/4 policies fueron insertadas';
    ROLLBACK TRANSACTION;
    RAISERROR ('Insert falló - transaction rolled back', 16, 1);
END;

-- =======================================================================
-- PARTE 5: VERIFICACIÓN FINAL
-- =======================================================================
PRINT '';
PRINT '=== VERIFICACIÓN FINAL ===';

SELECT
    policy_id,
    table_name,
    policy_name,
    enforcement_type,
    enabled,
    created_date
FROM compliance.rls_policies
WHERE policy_name LIKE 'rls_policy_%'
ORDER BY policy_id DESC;

PRINT '';
PRINT '✅ V242: RLS POLICIES CREADAS EXITOSAMENTE';
PRINT '';
PRINT 'Próximo paso: V243 - Crear RLS SESSION_CONTEXT mappings';

-- =======================================================================
-- FIN V242
-- =======================================================================
GO
