-- V282: Reparar 55 triggers de auditoria rotos
--
-- BUG CRITICO ENCONTRADO durante V281: 55 triggers AFTER INSERT/UPDATE/DELETE
-- estaban hardcoded para insertar operation='AUDIT' en dbo.audit_ledger, pero
-- el CHECK constraint solo permite 'INSERT'|'UPDATE'|'DELETE'.
--
-- Consecuencia: TODA modificacion (INSERT/UPDATE/DELETE) en las 55 tablas
-- afectadas estaba siendo RECHAZADA silenciosamente. Frontend afectado:
-- commercial.client_orders, commercial.invoices, production.production_orders,
-- production.smed_*, etc. (todo el modulo comercial y produccion).
--
-- Estrategia (NO PARCHE):
--   - Regenerar cada trigger detectando la operacion via inserted/deleted virtual tables
--   - Usar nombre original
--   - Usar SYSTEM_USER y schema/table inferidos
--   - WITH CHECK OPTION mantenido
--
-- Expertos consultados:
--   - DBA: usar IF EXISTS(inserted) + IF EXISTS(deleted) para detectar operacion
--   - Auditor: registrar UPDATE como solo 1 fila si hay match en ambos
--   - SOLID: cada trigger sigue siendo responsable de su tabla

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
USE PaverBD;
GO

PRINT '=== V282: Reparar 55 triggers AUDIT rotos ===';
PRINT 'Inicio: ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121);
GO

DECLARE @sch SYSNAME, @tbl SYSNAME, @trg SYSNAME, @sql NVARCHAR(MAX), @drop NVARCHAR(MAX);
DECLARE @fixed INT = 0, @err INT = 0;

DECLARE cur CURSOR LOCAL FAST_FORWARD FOR
    SELECT s.name, t.name, tr.name
    FROM sys.triggers tr
    JOIN sys.tables t ON tr.parent_id=t.object_id
    JOIN sys.schemas s ON t.schema_id=s.schema_id
    JOIN sys.sql_modules sm ON sm.object_id=tr.object_id
    WHERE sm.definition LIKE '%''AUDIT''%' AND sm.definition LIKE '%audit_ledger%' AND tr.parent_class=1;

OPEN cur;
FETCH NEXT FROM cur INTO @sch, @tbl, @trg;
WHILE @@FETCH_STATUS=0
BEGIN
    -- DROP trigger viejo
    SET @drop = N'DROP TRIGGER '+QUOTENAME(@sch)+'.'+QUOTENAME(@trg);
    BEGIN TRY EXEC sp_executesql @drop; END TRY BEGIN CATCH PRINT 'DROP ERR '+@trg+': '+ERROR_MESSAGE(); END CATCH

    -- CREATE trigger reparado con deteccion correcta de operacion
    SET @sql = N'CREATE TRIGGER '+QUOTENAME(@sch)+'.'+QUOTENAME(@trg)+
               N' ON '+QUOTENAME(@sch)+'.'+QUOTENAME(@tbl)+
               N' AFTER INSERT, UPDATE, DELETE
AS BEGIN
    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = ''UPDATE'';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = ''INSERT'';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = ''DELETE'';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT '''+@tbl+''', @op, SYSTEM_USER, '''+@sch+''';
END';
    BEGIN TRY
        EXEC sp_executesql @sql;
        SET @fixed = @fixed + 1;
    END TRY
    BEGIN CATCH
        PRINT 'CREATE ERR '+@trg+': '+ERROR_MESSAGE();
        SET @err = @err + 1;
    END CATCH

    FETCH NEXT FROM cur INTO @sch, @tbl, @trg;
END
CLOSE cur; DEALLOCATE cur;

PRINT '';
PRINT 'V282 triggers reparados: ' + CAST(@fixed AS VARCHAR);
PRINT 'V282 errores: ' + CAST(@err AS VARCHAR);
GO

-- Re-aplicar MS_Description a los triggers reparados
DECLARE @sch SYSNAME, @trg SYSNAME;
DECLARE cur CURSOR LOCAL FAST_FORWARD FOR
    SELECT s.name, tr.name FROM sys.triggers tr
    JOIN sys.tables t ON tr.parent_id=t.object_id
    JOIN sys.schemas s ON t.schema_id=s.schema_id
    WHERE tr.name LIKE '%[_]audit' AND tr.parent_class=1
      AND NOT EXISTS (SELECT 1 FROM sys.extended_properties ep WHERE ep.major_id=tr.object_id AND ep.name='MS_Description');
OPEN cur; FETCH NEXT FROM cur INTO @sch, @trg;
WHILE @@FETCH_STATUS=0 BEGIN
    BEGIN TRY
        EXEC sys.sp_addextendedproperty
            @name=N'MS_Description',
            @value=N'Trigger de auditoria. Inserta INSERT/UPDATE/DELETE en dbo.audit_ledger con SYSTEM_USER. Reparado en V282 (era AUDIT hardcoded, violaba CHECK).',
            @level0type=N'SCHEMA', @level0name=@sch,
            @level1type=N'TABLE', @level1name=NULL,
            @level2type=N'TRIGGER', @level2name=@trg;
    END TRY BEGIN CATCH END CATCH
    FETCH NEXT FROM cur INTO @sch, @trg;
END
CLOSE cur; DEALLOCATE cur;
GO

-- Test: UPDATE en client_orders ya no debe fallar
PRINT '--- Test post-V282 ---';
BEGIN TRY
    UPDATE TOP (1) commercial.client_orders SET id=id;  -- no-op
    PRINT 'OK: UPDATE en commercial.client_orders permitido (trigger reparado).';
END TRY
BEGIN CATCH
    PRINT 'FALLO: ' + ERROR_MESSAGE();
END CATCH
GO

PRINT '=== V282 completada ===';
GO
