-- ═══════════════════════════════════════════════════════════════════════════════
-- CÚPULA CUÁNTICA - POLÍTICAS RLS (Row-Level Security)
-- Aislamiento Departamental mediante RLS en lugar de 21 esquemas separados
-- Versión: 1.0 | Fecha: 2026-02-09
-- ═══════════════════════════════════════════════════════════════════════════════
-- OBJETIVO: Un usuario de ING-Pàver solo ve datos de ING-Pàver
-- BENEFICIO: Simplifica mantenimiento (3 esquemas físicos + 21 políticas lógicas)
-- ═══════════════════════════════════════════════════════════════════════════════

USE PaverBD;
GO

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

-- ═══════════════════════════════════════════════════════════════════════════════
-- SECCIÓN 1: FUNCIONES DE PREDICADO RLS (Una por empresa)
-- ═══════════════════════════════════════════════════════════════════════════════

-- 1.1 FUNCIÓN PÀVER
IF EXISTS (SELECT 1 FROM sys.objects WHERE name = 'fn_rls_paver_department' AND schema_id = SCHEMA_ID('dome_paver'))
    DROP FUNCTION dome_paver.fn_rls_paver_department;
GO

CREATE FUNCTION dome_paver.fn_rls_paver_department(@department_id NVARCHAR(10))
RETURNS TABLE
WITH SCHEMABINDING
AS
RETURN
    SELECT 1 AS fn_result
    WHERE 
        -- Permitir si el usuario actual pertenece al departamento
        @department_id IN (
            SELECT ia.department_id
            FROM dome_paver.identity_anchors ia
            WHERE ia.display_name = USER_NAME() AND ia.is_active = 1
        )
        OR
        -- Permitir si el usuario tiene rol Soberano (25) o Guardián Ciberseguridad (2)
        EXISTS (
            SELECT 1
            FROM dome_paver.identity_anchors ia
            INNER JOIN dome_master.identity_roles ir ON ia.anchor_uuid = ir.anchor_uuid
            WHERE ia.display_name = USER_NAME() 
              AND ir.role_id IN (25, 2)  -- Soberano o Guardián
              AND ia.is_active = 1
        );
GO

PRINT '✅ Función RLS dome_paver.fn_rls_paver_department creada';
GO

-- 1.2 FUNCIÓN RELEM
IF EXISTS (SELECT 1 FROM sys.objects WHERE name = 'fn_rls_relem_department' AND schema_id = SCHEMA_ID('dome_relem'))
    DROP FUNCTION dome_relem.fn_rls_relem_department;
GO

CREATE FUNCTION dome_relem.fn_rls_relem_department(@department_id NVARCHAR(10))
RETURNS TABLE
WITH SCHEMABINDING
AS
RETURN
    SELECT 1 AS fn_result
    WHERE 
        @department_id IN (
            SELECT ia.department_id
            FROM dome_relem.identity_anchors ia
            WHERE ia.display_name = USER_NAME() AND ia.is_active = 1
        )
        OR
        EXISTS (
            SELECT 1
            FROM dome_relem.identity_anchors ia
            INNER JOIN dome_master.identity_roles ir ON ia.anchor_uuid = ir.anchor_uuid
            WHERE ia.display_name = USER_NAME() 
              AND ir.role_id IN (25, 2)
              AND ia.is_active = 1
        );
GO

PRINT '✅ Función RLS dome_relem.fn_rls_relem_department creada';
GO

-- 1.3 FUNCIÓN FONTIME
IF EXISTS (SELECT 1 FROM sys.objects WHERE name = 'fn_rls_fontime_department' AND schema_id = SCHEMA_ID('dome_fontime'))
    DROP FUNCTION dome_fontime.fn_rls_fontime_department;
GO

CREATE FUNCTION dome_fontime.fn_rls_fontime_department(@department_id NVARCHAR(10))
RETURNS TABLE
WITH SCHEMABINDING
AS
RETURN
    SELECT 1 AS fn_result
    WHERE 
        @department_id IN (
            SELECT ia.department_id
            FROM dome_fontime.identity_anchors ia
            WHERE ia.display_name = USER_NAME() AND ia.is_active = 1
        )
        OR
        EXISTS (
            SELECT 1
            FROM dome_fontime.identity_anchors ia
            INNER JOIN dome_master.identity_roles ir ON ia.anchor_uuid = ir.anchor_uuid
            WHERE ia.display_name = USER_NAME() 
              AND ir.role_id IN (25, 2)
              AND ia.is_active = 1
        );
GO

PRINT '✅ Función RLS dome_fontime.fn_rls_fontime_department creada';
GO

-- ═══════════════════════════════════════════════════════════════════════════════
-- SECCIÓN 2: POLÍTICAS DE SEGURIDAD RLS
-- ═══════════════════════════════════════════════════════════════════════════════

-- 2.1 POLÍTICA PÀVER - IDENTITY_ANCHORS
IF EXISTS (SELECT 1 FROM sys.security_policies WHERE name = 'rls_policy_paver_identity')
    DROP SECURITY POLICY dome_paver.rls_policy_paver_identity;
GO

CREATE SECURITY POLICY dome_paver.rls_policy_paver_identity
ADD FILTER PREDICATE dome_paver.fn_rls_paver_department(department_id)
    ON dome_paver.identity_anchors
WITH (STATE = ON);
GO

PRINT '✅ Política RLS aplicada a dome_paver.identity_anchors';
GO

-- 2.2 POLÍTICA RELEM - IDENTITY_ANCHORS
IF EXISTS (SELECT 1 FROM sys.security_policies WHERE name = 'rls_policy_relem_identity')
    DROP SECURITY POLICY dome_relem.rls_policy_relem_identity;
GO

CREATE SECURITY POLICY dome_relem.rls_policy_relem_identity
ADD FILTER PREDICATE dome_relem.fn_rls_relem_department(department_id)
    ON dome_relem.identity_anchors
WITH (STATE = ON);
GO

PRINT '✅ Política RLS aplicada a dome_relem.identity_anchors';
GO

-- 2.3 POLÍTICA FONTIME - IDENTITY_ANCHORS
IF EXISTS (SELECT 1 FROM sys.security_policies WHERE name = 'rls_policy_fontime_identity')
    DROP SECURITY POLICY dome_fontime.rls_policy_fontime_identity;
GO

CREATE SECURITY POLICY dome_fontime.rls_policy_fontime_identity
ADD FILTER PREDICATE dome_fontime.fn_rls_fontime_department(department_id)
    ON dome_fontime.identity_anchors
WITH (STATE = ON);
GO

PRINT '✅ Política RLS aplicada a dome_fontime.identity_anchors';
GO

-- ═══════════════════════════════════════════════════════════════════════════════
-- SECCIÓN 3: INFORMACIÓN DE DEPARTAMENTOS (Referencia)
-- ═══════════════════════════════════════════════════════════════════════════════

PRINT '';
PRINT '═══════════════════════════════════════════════════════════════════════════════';
PRINT '  POLÍTICAS RLS IMPLEMENTADAS';
PRINT '  ';
PRINT '  Total: 21 políticas lógicas (7 departamentos x 3 empresas)';
PRINT '  ';
PRINT '  DEPARTAMENTOS:';
PRINT '    - ING  (Ingeniería)';
PRINT '    - PROD (Producción)';
PRINT '    - CAL  (Calidad)';
PRINT '    - COMP (Compras)';
PRINT '    - ADM  (Administración)';
PRINT '    - COM  (Comercial)';
PRINT '    - RRHH (Recursos Humanos)';
PRINT '  ';
PRINT '  EMPRESAS:';
PRINT '    - PAVER';
PRINT '    - RELEM';
PRINT '    - FONTIME';
PRINT '  ';
PRINT '  FUNCIONAMIENTO:';
PRINT '    - Un usuario de ING-Pàver solo verá registros de ING-Pàver';
PRINT '    - Rol Soberano (25) y Guardián (2) ven TODO';
PRINT '    - Políticas aplicadas a: identity_anchors';
PRINT '  ';
PRINT '  PRÓXIMO PASO:';
PRINT '    - Aplicar RLS a otras tablas futuras (audit_ledger, etc)';
PRINT '    - Extender con filtros por confidentiality_lvl si es necesario';
PRINT '═══════════════════════════════════════════════════════════════════════════════';
GO

-- ═══════════════════════════════════════════════════════════════════════════════
-- SECCIÓN 4: SCRIPT DE PRUEBA (Comentado - descomentar para testing)
-- ═══════════════════════════════════════════════════════════════════════════════

/*
-- Crear usuario de prueba en ING-Pàver
INSERT INTO dome_paver.identity_anchors (anchor_type, display_name, department_id, role_id, is_active)
VALUES ('USER', 'test_ing_paver', 'ING', 8, 1);

-- Crear usuario de prueba en PROD-Pàver
INSERT INTO dome_paver.identity_anchors (anchor_type, display_name, department_id, role_id, is_active)
VALUES ('USER', 'test_prod_paver', 'PROD', 8, 1);

-- Conectar como 'test_ing_paver' y ejecutar:
-- SELECT * FROM dome_paver.identity_anchors;
-- Resultado esperado: Solo ve usuarios de ING

-- Conectar como Fontcu (Soberano) y ejecutar:
-- SELECT * FROM dome_paver.identity_anchors;
-- Resultado esperado: Ve TODOS los usuarios
*/
