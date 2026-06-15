-- ============================================================================
-- CIERRE RLS 100% — schema 'obsoleto' (4 tablas con datos reales sin RLS)
-- Lleva el aislamiento multi-tenant de 99.2% a 100%. Mismo patrón reforzado
-- (FILTER + 4 BLOCK, dbo.fn_rls_filter_by_company_guid). Idempotente, reversible.
-- ============================================================================
USE PaverBD_STAGING;
GO
SET NOCOUNT ON; SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;

DECLARE @sch SYSNAME, @tbl SYSNAME, @col SYSNAME, @pol SYSNAME, @sql NVARCHAR(MAX);
DECLARE @creadas INT = 0;

DECLARE cur CURSOR LOCAL FAST_FORWARD FOR
  SELECT SCHEMA_NAME(t.schema_id), t.name,
         CASE WHEN EXISTS (SELECT 1 FROM sys.columns c WHERE c.object_id=t.object_id AND c.name='company_id')
              THEN 'company_id' ELSE 'company_id_guid' END
  FROM sys.tables t
  WHERE SCHEMA_NAME(t.schema_id) = 'obsoleto'
    AND t.temporal_type <> 1
    AND EXISTS (SELECT 1 FROM sys.columns c WHERE c.object_id=t.object_id AND c.name IN ('company_id','company_id_guid'))
    AND t.object_id NOT IN (SELECT target_object_id FROM sys.security_predicates)
  ORDER BY t.name;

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
    EXEC sys.sp_executesql @sql;
    INSERT INTO dbo.rls_hardening_p1_log (policy_name, target_table) VALUES (@pol, @sch+'.'+@tbl);
    SET @creadas += 1;
    PRINT '✓ ' + @pol + '  (col=' + @col + ')';
  END
  FETCH NEXT FROM cur INTO @sch, @tbl, @col;
END
CLOSE cur; DEALLOCATE cur;

PRINT 'Policies creadas en obsoleto: ' + CAST(@creadas AS VARCHAR);
GO

-- VERIFICACIÓN: ¿queda ALGUNA tabla de negocio con company_id sin RLS? (esperado 0)
SELECT COUNT(*) AS huecos_aislamiento_totales_esp0
FROM sys.tables t
WHERE t.is_ms_shipped=0 AND t.temporal_type<>1
  AND SCHEMA_NAME(t.schema_id) NOT IN ('dbo')
  AND EXISTS (SELECT 1 FROM sys.columns c WHERE c.object_id=t.object_id AND c.name IN ('company_id','company_id_guid'))
  AND t.object_id NOT IN (SELECT target_object_id FROM sys.security_predicates);
GO

/* ROLLBACK: las policies de obsoleto estan en dbo.rls_hardening_p1_log (target_table LIKE 'obsoleto.%') -> DROP SECURITY POLICY por cada una. */
