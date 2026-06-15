-- ============================================================================
-- AUDITORÍA IATF P2 — triggers de trazabilidad en tablas de negocio sin auditoría
-- Patrón canónico de la casa: trg_audit_<sch>_<tbl> -> dome_audit.audit_log
-- Determinista (lee lista real), idempotente, reversible (DROP TRIGGER).
-- Excluye: temporales (ya auditadas por histórico), dome_audit, obsoleto.
-- ============================================================================
USE PaverBD_STAGING;
GO
SET NOCOUNT ON;

IF OBJECT_ID('dbo.audit_triggers_p2_log') IS NULL
  CREATE TABLE dbo.audit_triggers_p2_log (trigger_name SYSNAME, target_table SYSNAME, schema_name SYSNAME, created_at DATETIME2 DEFAULT SYSUTCDATETIME());

DECLARE @sch SYSNAME, @tbl SYSNAME, @trg SYSNAME, @full NVARCHAR(260), @sql NVARCHAR(MAX);
DECLARE @ok INT=0, @skip INT=0, @err INT=0;

DECLARE cur CURSOR LOCAL FAST_FORWARD FOR
  SELECT SCHEMA_NAME(t.schema_id), t.name
  FROM sys.tables t
  WHERE t.is_ms_shipped=0 AND t.temporal_type=0
    AND SCHEMA_NAME(t.schema_id) NOT IN ('dome_audit','obsoleto')
    AND EXISTS (SELECT 1 FROM sys.columns c WHERE c.object_id=t.object_id AND c.name IN ('company_id','company_id_guid'))
    AND NOT EXISTS (SELECT 1 FROM sys.triggers tr WHERE tr.parent_id=t.object_id AND tr.name LIKE '%audit%')
  ORDER BY SCHEMA_NAME(t.schema_id), t.name;

OPEN cur;
FETCH NEXT FROM cur INTO @sch, @tbl;
WHILE @@FETCH_STATUS=0
BEGIN
  SET @trg = 'trg_audit_' + @sch + '_' + @tbl;
  SET @full = @sch + '.' + @tbl;
  IF OBJECT_ID(QUOTENAME(@sch)+'.'+QUOTENAME(@trg)) IS NULL
  BEGIN
    SET @sql =
      'CREATE TRIGGER ' + QUOTENAME(@sch)+'.'+QUOTENAME(@trg) + ' ON ' + QUOTENAME(@sch)+'.'+QUOTENAME(@tbl) + CHAR(10) +
      'AFTER INSERT, UPDATE, DELETE AS' + CHAR(10) +
      'BEGIN' + CHAR(10) +
      '  IF @@ROWCOUNT=0 RETURN;' + CHAR(10) +
      '  SET NOCOUNT ON;' + CHAR(10) +
      '  DECLARE @op NVARCHAR(10);' + CHAR(10) +
      '  IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op=''UPDATE'';' + CHAR(10) +
      '  ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op=''INSERT'';' + CHAR(10) +
      '  ELSE SET @op=''DELETE'';' + CHAR(10) +
      '  INSERT INTO dome_audit.audit_log (table_name, operation, operation_timestamp, affected_row_count, audit_user)' + CHAR(10) +
      '  SELECT ' + QUOTENAME(@full,'''') + ', @op, GETUTCDATE(), @@ROWCOUNT, SYSTEM_USER;' + CHAR(10) +
      'END';
    BEGIN TRY
      EXEC sys.sp_executesql @sql;
      INSERT INTO dbo.audit_triggers_p2_log(trigger_name,target_table,schema_name) VALUES(@trg,@full,@sch);
      SET @ok += 1;
    END TRY
    BEGIN CATCH
      SET @err += 1;
      PRINT '✗ ' + @full + ' -> ' + ERROR_MESSAGE();
    END CATCH
  END
  ELSE SET @skip += 1;
  FETCH NEXT FROM cur INTO @sch, @tbl;
END
CLOSE cur; DEALLOCATE cur;

PRINT 'Triggers creados: ' + CAST(@ok AS VARCHAR) + ' | saltados (ya existían): ' + CAST(@skip AS VARCHAR) + ' | errores: ' + CAST(@err AS VARCHAR);
GO

-- VERIFICACIÓN: ¿quedan tablas de negocio (no temporales) sin auditoría?
PRINT '=== FORMA 1: tablas con company* SIN auditoría restantes (esperado 0) ===';
SELECT COUNT(*) AS sin_auditoria_restantes
FROM sys.tables t
WHERE t.is_ms_shipped=0 AND t.temporal_type=0
  AND SCHEMA_NAME(t.schema_id) NOT IN ('dome_audit','obsoleto')
  AND EXISTS (SELECT 1 FROM sys.columns c WHERE c.object_id=t.object_id AND c.name IN ('company_id','company_id_guid'))
  AND NOT EXISTS (SELECT 1 FROM sys.triggers tr WHERE tr.parent_id=t.object_id AND tr.name LIKE '%audit%');
GO
PRINT '=== AUDIT TRIGGERS P2: FIN ===';
GO

/* ROLLBACK exacto:
   DECLARE @s NVARCHAR(MAX)='';
   SELECT @s += 'DROP TRIGGER '+QUOTENAME(schema_name)+'.'+QUOTENAME(trigger_name)+';'+CHAR(10) FROM dbo.audit_triggers_p2_log;
   EXEC sys.sp_executesql @s; DROP TABLE dbo.audit_triggers_p2_log;
*/
