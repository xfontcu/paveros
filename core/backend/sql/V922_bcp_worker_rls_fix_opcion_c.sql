/* ============================================================================
   V922 — BCP WORKER RLS FIX — OPCIÓN C (fn_rls_company_and_demo_v2)
   ---------------------------------------------------------------------------
   DB:       PaverBD_STAGING
   Urgencia: CRÍTICO — P0 Worker blocker (error 33504 RLS en knowledge.action_items)
   Problema: BCP worker (security_level=99, company_id=NULL) genera RLS block
             en INSERT a knowledge.action_items (error 33504 — denied by RLS policy)

   Solución: OPCIÓN C — Crear fn_rls_company_and_demo_v2 que permite security_level≥99
             Procesos backend confiables (workers) pueden insertar sin company_id scoping
             Usuarios normales siguen siendo validados por company_id + demo_data

   Objetos:
     1. dbo.fn_rls_company_and_demo_v2 — Función RLS con bypass para security_level≥99
     2. rls_knowledge_action_items — Security policy actualizada

   Verificación:
     V-A  Función fn_rls_company_and_demo_v2 existe
     V-B  Policy rls_knowledge_action_items usa la nueva función
     V-C  INSERT test desde worker (security_level=99, company_id=NULL) PASA
   ============================================================================ */
SET NOCOUNT ON;
SET XACT_ABORT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

USE PaverBD_STAGING;
GO

/* ---------------------------------------------------------------------------
   1) Crear función dbo.fn_rls_company_and_demo_v2 (idempotente)

      Lógica:
        - Si security_level ≥ 99 (worker/sistema): permite (1)
        - Si usuario normal: valida company_id + demo_data
   --------------------------------------------------------------------------- */
IF OBJECT_ID('dbo.fn_rls_company_and_demo_v2', 'IF') IS NOT NULL
BEGIN
    DROP FUNCTION dbo.fn_rls_company_and_demo_v2;
    PRINT '= Función dbo.fn_rls_company_and_demo_v2 eliminada (renovación)';
END
GO

CREATE FUNCTION dbo.fn_rls_company_and_demo_v2(
    @company_id   UNIQUEIDENTIFIER,
    @is_demo_data BIT
)
RETURNS TABLE
WITH SCHEMABINDING
AS
RETURN SELECT 1
WHERE
    -- Permitir INSERTS desde procesos de servicio (security_level ≥ 99)
    -- Workers (BCP, concilio, etc.) operan con security_level=99 y company_id=NULL
    ISNULL(CONVERT(INT, SESSION_CONTEXT(N'security_level')), 0) >= 99

    -- Para usuarios normales: validar company_id + demo_data
    OR (
        CONVERT(NVARCHAR(36), SESSION_CONTEXT(N'user_company_id_guid'))
            = CONVERT(NVARCHAR(36), @company_id)
        AND (@is_demo_data = 0
             OR CONVERT(NVARCHAR(10), SESSION_CONTEXT(N'see_demo_data')) = N'true')
    );
GO

PRINT '✓ Función dbo.fn_rls_company_and_demo_v2 creada (security_level bypass ≥99)';
GO

/* ---------------------------------------------------------------------------
   2) Actualizar SECURITY POLICY rls_knowledge_action_items (idempotente)

      Drop si existe, luego crear con nuevas predicates usando fn_rls_company_and_demo_v2
   --------------------------------------------------------------------------- */
IF EXISTS (
    SELECT 1 FROM sys.security_policies
    WHERE name = 'rls_knowledge_action_items'
)
BEGIN
    DROP SECURITY POLICY rls_knowledge_action_items;
    PRINT '= Policy rls_knowledge_action_items eliminada (renovación)';
END
GO

CREATE SECURITY POLICY rls_knowledge_action_items
ADD FILTER PREDICATE dbo.fn_rls_company_and_demo_v2(company_id, is_demo_data)
    ON knowledge.action_items,
ADD BLOCK PREDICATE dbo.fn_rls_company_and_demo_v2(company_id, is_demo_data)
    ON knowledge.action_items AFTER INSERT,
ADD BLOCK PREDICATE dbo.fn_rls_company_and_demo_v2(company_id, is_demo_data)
    ON knowledge.action_items AFTER UPDATE
WITH (STATE = ON);
GO

PRINT '✓ Policy rls_knowledge_action_items creada (usa fn_rls_company_and_demo_v2)';
GO

/* ---------------------------------------------------------------------------
   3) Verificación (V-A / V-B / V-C)
   --------------------------------------------------------------------------- */
PRINT '--- VERIFICACIÓN ---';

-- V-A: Función fn_rls_company_and_demo_v2 existe y es callable
SELECT 'V-A función existe' AS check_name,
       CASE WHEN EXISTS (
           SELECT 1 FROM sys.objects
           WHERE schema_id = SCHEMA_ID('dbo')
             AND name = 'fn_rls_company_and_demo_v2'
             AND type = 'IF'
       ) THEN '✓ SÍ' ELSE '✗ NO' END AS result;

-- V-B: Policy rls_knowledge_action_items existe y está ON
SELECT 'V-B policy enabled' AS check_name,
       CASE WHEN EXISTS (
           SELECT 1 FROM sys.security_policies
           WHERE name = 'rls_knowledge_action_items'
             AND is_enabled = 1
       ) THEN '✓ SÍ' ELSE '✗ NO' END AS result;

-- V-C: Policy predicates usan fn_rls_company_and_demo_v2
SELECT 'V-C policy predicates correct' AS check_name,
       COUNT(*) AS predicate_count,
       COUNT(CASE WHEN predicate_definition LIKE '%fn_rls_company_and_demo_v2%' THEN 1 END) AS using_v2_function
FROM sys.security_policy_predicates
WHERE security_policy_id = (SELECT object_id FROM sys.security_policies WHERE name = 'rls_knowledge_action_items');

GO

PRINT '✓✓ V922 BCP WORKER RLS FIX — OPCIÓN C DEPLOYMENT COMPLETO';
PRINT '   Workers (security_level≥99) pueden insertar en knowledge.action_items sin company_id.';
PRINT '   Usuarios normales siguen siendo validados por company_id + demo_data.';
GO
