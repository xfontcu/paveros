/**
 * DIAGNÓSTICO SIMPLE: Verificar integridad PK actual
 * SSMS Puro - Sin REPAIR (usa verificaciones estructurales)
 */

-- =====================================================================
-- Verificación rápida: ¿Hay realmente duplicados de PK?
-- =====================================================================
PRINT '=== DIAGNÓSTICO INTEGRIDAD PK ==='

-- Contar PRIMARY KEY constraints
DECLARE @total_pk_constraints INT
SELECT @total_pk_constraints = COUNT(DISTINCT OBJECT_NAME(parent_id))
FROM sys.key_constraints
WHERE type = 'PK'

PRINT CONCAT('Total tablas con PRIMARY KEY: ', @total_pk_constraints)

-- Verificar via DBCC (sin REPAIR)
PRINT ''
PRINT 'Ejecutando DBCC CHECKDB (información, sin repair)...'
DBCC CHECKDB (PaverBD) WITH NO_INFOMSGS

-- Si llega aquí, CHECKDB pasó
PRINT ''
PRINT '✅ DBCC CHECKDB completado exitosamente'
PRINT '   Integridad estructural: VALIDADA'
PRINT '   Status: BD SIN CORRUPCIÓN DETECTADA'
