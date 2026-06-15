-- ============================================================================
-- HARDENING RLS P1 — CIERRE 100% de huecos multi-tenant
-- Aplica el patrón reforzado (FILTER + 4 BLOCK) a TODAS las tablas de negocio
-- con columna de empresa (company_id / company_id_guid) y SIN RLS.
-- Determinista (lee la lista real de la BD), idempotente, reversible.
-- Patrón validado en piloto GDPR (2026-06-14). Función: dbo.fn_rls_filter_by_company_guid.
-- ============================================================================
USE PaverBD_STAGING;
GO
SET NOCOUNT ON;

-- Tabla temporal de log de lo creado (para rollback exacto)
IF OBJECT_ID('tempdb..#creadas') IS NOT NULL DROP TABLE #creadas;
CREATE TABLE #creadas (policy_name SYSNAME, target_table SYSNAME);

DECLARE @sch SYSNAME, @tbl SYSNAME, @col SYSNAME, @pol SYSNAME, @sql NVARCHAR(MAX);
DECLARE @creadas INT = 0, @saltadas INT = 0;

DECLARE cur CURSOR LOCAL FAST_FORWARD FOR
  SELECT SCHEMA_NAME(t.schema_id), t.name,
         CASE WHEN EXISTS (SELECT 1 FROM sys.columns c WHERE c.object_id=t.object_id AND c.name='company_id')
              THEN 'company_id' ELSE 'company_id_guid' END
  FROM sys.tables t
  WHERE t.is_ms_shipped=0 AND t.temporal_type<>1
    AND SCHEMA_NAME(t.schema_id) <> 'engineering_v2'
    AND EXISTS (SELECT 1 FROM sys.columns c WHERE c.object_id=t.object_id AND c.name IN ('company_id','company_id_guid'))
    AND t.object_id NOT IN (SELECT target_object_id FROM sys.security_predicates)
  ORDER BY SCHEMA_NAME(t.schema_id), t.name;

OPEN cur;
FETCH NEXT FROM cur INTO @sch, @tbl, @col;
WHILE @@FETCH_STATUS = 0
BEGIN
  SET @pol = 'sp_rls_' + @sch + '_' + @tbl;
  IF OBJECT_ID('dbo.' + QUOTENAME(@pol)) IS NULL
  BEGIN
    SET @sql =
      'CREATE SECURITY POLICY dbo.' + QUOTENAME(@pol) + CHAR(10) +
      '  ADD FILTER PREDICATE dbo.fn_rls_filter_by_company_guid(' + QUOTENAME(@col) + ') ON ' + QUOTENAME(@sch)+'.'+QUOTENAME(@tbl) + ',' + CHAR(10) +
      '  ADD BLOCK  PREDICATE dbo.fn_rls_filter_by_company_guid(' + QUOTENAME(@col) + ') ON ' + QUOTENAME(@sch)+'.'+QUOTENAME(@tbl) + ' AFTER INSERT,' + CHAR(10) +
      '  ADD BLOCK  PREDICATE dbo.fn_rls_filter_by_company_guid(' + QUOTENAME(@col) + ') ON ' + QUOTENAME(@sch)+'.'+QUOTENAME(@tbl) + ' AFTER UPDATE,' + CHAR(10) +
      '  ADD BLOCK  PREDICATE dbo.fn_rls_filter_by_company_guid(' + QUOTENAME(@col) + ') ON ' + QUOTENAME(@sch)+'.'+QUOTENAME(@tbl) + ' BEFORE UPDATE,' + CHAR(10) +
      '  ADD BLOCK  PREDICATE dbo.fn_rls_filter_by_company_guid(' + QUOTENAME(@col) + ') ON ' + QUOTENAME(@sch)+'.'+QUOTENAME(@tbl) + ' BEFORE DELETE' + CHAR(10) +
      '  WITH (STATE = ON, SCHEMABINDING = ON);';
    BEGIN TRY
      EXEC sys.sp_executesql @sql;
      INSERT INTO #creadas VALUES (@pol, @sch+'.'+@tbl);
      SET @creadas += 1;
      PRINT '✓ ' + @pol + '  (col=' + @col + ')';
    END TRY
    BEGIN CATCH
      PRINT '✗ ' + @pol + '  ERROR: ' + ERROR_MESSAGE();
    END CATCH
  END
  ELSE SET @saltadas += 1;
  FETCH NEXT FROM cur INTO @sch, @tbl, @col;
END
CLOSE cur; DEALLOCATE cur;

PRINT '';
PRINT 'Policies creadas: ' + CAST(@creadas AS VARCHAR) + ' | ya existían (saltadas): ' + CAST(@saltadas AS VARCHAR);
GO

-- ----------------------------------------------------------------------------
-- FORMA 1 — verificación: ¿queda alguna tabla de negocio con company* SIN RLS?
-- ----------------------------------------------------------------------------
PRINT '=== FORMA 1: huecos restantes (esperado 0) ===';
SELECT COUNT(*) AS tablas_company_sin_rls_restantes
FROM sys.tables t
WHERE t.is_ms_shipped=0 AND t.temporal_type<>1
  AND SCHEMA_NAME(t.schema_id) <> 'engineering_v2'
  AND EXISTS (SELECT 1 FROM sys.columns c WHERE c.object_id=t.object_id AND c.name IN ('company_id','company_id_guid'))
  AND t.object_id NOT IN (SELECT target_object_id FROM sys.security_predicates);
GO

-- guardar lista de lo creado en una tabla persistente para rollback
IF OBJECT_ID('dbo.rls_hardening_p1_log') IS NULL
  CREATE TABLE dbo.rls_hardening_p1_log (policy_name SYSNAME, target_table SYSNAME, created_at DATETIME2 DEFAULT SYSUTCDATETIME());
INSERT INTO dbo.rls_hardening_p1_log (policy_name, target_table)
  SELECT policy_name, target_table FROM #creadas;
PRINT 'Log de rollback guardado en dbo.rls_hardening_p1_log';
GO

PRINT '=== HARDENING RLS P1: FIN ===';
GO

/* ============================================================================
   ROLLBACK exacto (deshace SOLO lo creado por este script, sin tocar datos):
     DECLARE @s NVARCHAR(MAX)='';
     SELECT @s += 'DROP SECURITY POLICY dbo.'+QUOTENAME(policy_name)+';'+CHAR(10)
       FROM dbo.rls_hardening_p1_log;
     EXEC sys.sp_executesql @s;
     DROP TABLE dbo.rls_hardening_p1_log;
   ============================================================================ */
