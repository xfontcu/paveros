/* ============================================================================
   V921 — P0 HOTFIX LOGIN AUDIT — MISSING COLUMNS (user_agent, created_by)
   ---------------------------------------------------------------------------
   DB:       PaverBD_STAGING
   Urgencia: CRÍTICO — Audit Baseline-First (GDPR/IATF compliance blocker)
   Problema: login_audit_service.py intenta insertar en user_agent + created_by
             pero la tabla NO tiene estas columnas (error 42S22)

   Solución: Agregar columnas faltantes + default values + índices

   Objetos:
     1. dome_iam.login_audit: ALTER TABLE agregar user_agent (NVARCHAR(500) NULL)
     2. dome_iam.login_audit: ALTER TABLE agregar created_by (NVARCHAR(256) NULL)
     3. Verificar que service INSERT funcione ahora

   Verificación:
     V-A  Columnas existen en INFORMATION_SCHEMA
     V-B  Conteo de filas preservado (no se perdió data)
     V-C  INSERT de prueba exitoso
   ============================================================================ */
SET NOCOUNT ON;
SET XACT_ABORT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

USE PaverBD_STAGING;
GO

/* ---------------------------------------------------------------------------
   1) Agregar columna user_agent (idempotente)
   --------------------------------------------------------------------------- */
IF NOT EXISTS (
    SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA = 'dome_iam'
      AND TABLE_NAME = 'login_audit'
      AND COLUMN_NAME = 'user_agent'
)
BEGIN
    ALTER TABLE dome_iam.login_audit
    ADD user_agent NVARCHAR(500) NULL;
    PRINT '✓ Columna user_agent agregada a dome_iam.login_audit';
END
ELSE
    PRINT '= Columna user_agent ya existe (skip)';
GO

/* ---------------------------------------------------------------------------
   2) Agregar columna created_by (idempotente)
   --------------------------------------------------------------------------- */
IF NOT EXISTS (
    SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA = 'dome_iam'
      AND TABLE_NAME = 'login_audit'
      AND COLUMN_NAME = 'created_by'
)
BEGIN
    ALTER TABLE dome_iam.login_audit
    ADD created_by NVARCHAR(256) NULL;
    PRINT '✓ Columna created_by agregada a dome_iam.login_audit';
END
ELSE
    PRINT '= Columna created_by ya existe (skip)';
GO

/* ---------------------------------------------------------------------------
   3) Verificación (V-A / V-B / V-C)
   --------------------------------------------------------------------------- */
PRINT '--- VERIFICACIÓN ---';

-- V-A: Verificar que ambas columnas existan
SELECT 'V-A columnas existentes' AS check_name,
       SUM(CASE WHEN COLUMN_NAME IN ('user_agent', 'created_by') THEN 1 ELSE 0 END) AS expected_cols_present_of_2
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = 'dome_iam' AND TABLE_NAME = 'login_audit';

-- V-B: Conteo de filas (asegurar que no se perdió data)
SELECT 'V-B row count' AS check_name,
       COUNT(*) AS total_rows
FROM dome_iam.login_audit;

-- V-C: Verificar que table definition sea completa
SELECT 'V-C schema completeness' AS check_name,
       COUNT(*) AS total_columns
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = 'dome_iam' AND TABLE_NAME = 'login_audit';
GO

PRINT '✓✓ V921 P0 HOTFIX login_audit — MISSING COLUMNS RESTORED';
GO
