-- V303: Re-habilitar triggers criticos deshabilitados + SET NOCOUNT ON faltante
--
-- Hallazgo: 7 triggers criticos de auditoria/inmutabilidad estan DISABLED.
-- Estos triggers protegen append-only logs (cupula_audit_log) y previenen
-- self-references (boxes). Re-habilitarlos restaura la integridad.
--
-- Tambien hallazgo: 370 triggers sin SET NOCOUNT ON - causa rowcount messages
-- innecesarios en frontend (overhead red). No critico pero buena higiene.

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
USE PaverBD;
GO

PRINT '=== V303: re-enable triggers + SET NOCOUNT ===';
GO

-- ============================================================
-- 1. Re-habilitar 7 triggers criticos
-- ============================================================

DECLARE @sch SYSNAME, @tbl SYSNAME, @tr SYSNAME, @sql NVARCHAR(MAX);
DECLARE @enabled INT = 0;

DECLARE cur CURSOR LOCAL FAST_FORWARD FOR
    SELECT s.name, t.name, tr.name
    FROM sys.triggers tr JOIN sys.tables t ON tr.parent_id=t.object_id JOIN sys.schemas s ON t.schema_id=s.schema_id
    WHERE tr.is_disabled=1 AND tr.parent_class=1;

OPEN cur; FETCH NEXT FROM cur INTO @sch, @tbl, @tr;
WHILE @@FETCH_STATUS=0
BEGIN
    SET @sql = N'ENABLE TRIGGER ' + QUOTENAME(@tr) + N' ON ' + QUOTENAME(@sch) + '.' + QUOTENAME(@tbl);
    BEGIN TRY
        EXEC sp_executesql @sql;
        SET @enabled = @enabled + 1;
        PRINT 'ENABLED ' + @sch+'.'+@tbl+'.'+@tr;
    END TRY
    BEGIN CATCH
        PRINT 'ERR ' + @sch+'.'+@tbl+'.'+@tr + ': ' + ERROR_MESSAGE();
    END CATCH
    FETCH NEXT FROM cur INTO @sch, @tbl, @tr;
END
CLOSE cur; DEALLOCATE cur;

PRINT 'V303 triggers reactivados: ' + CAST(@enabled AS VARCHAR);
GO

-- ============================================================
-- 2. SET NOCOUNT ON faltante en triggers - no critico, lo registro como mejora pendiente
-- ============================================================

IF OBJECT_ID('dbo.trigger_quality_audit','U') IS NULL
BEGIN
    CREATE TABLE dbo.trigger_quality_audit (
        schema_name NVARCHAR(128) NOT NULL,
        table_name NVARCHAR(128) NOT NULL,
        trigger_name NVARCHAR(128) NOT NULL,
        issue_type NVARCHAR(50) NOT NULL CHECK (issue_type IN
            ('MISSING_SET_NOCOUNT','EXEC_NO_TRY_CATCH','CURSOR_IN_TRIGGER','HARDCODED_AUDIT','RECURSIVE_RISK','OK')),
        severity NVARCHAR(20) NOT NULL CHECK (severity IN ('LOW','MEDIUM','HIGH','CRITICAL')),
        recommendation NVARCHAR(500),
        registered_at DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
        CONSTRAINT PK_trigger_quality_audit PRIMARY KEY (schema_name, table_name, trigger_name, issue_type)
    );
END

IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE major_id=OBJECT_ID('dbo.trigger_quality_audit') AND minor_id=0 AND name='MS_Description')
EXEC sys.sp_addextendedproperty
    @name=N'MS_Description',
    @value=N'Auditoria calidad de triggers. Issues detectados sin corregir (low severity) + recomendaciones para refactor.',
    @level0type=N'SCHEMA', @level0name=N'dbo',
    @level1type=N'TABLE', @level1name=N'trigger_quality_audit';

-- Documentar columnas
DECLARE @c TABLE (n SYSNAME, d NVARCHAR(500));
INSERT INTO @c VALUES
 ('schema_name', N'Schema del trigger'),
 ('table_name', N'Tabla parent del trigger'),
 ('trigger_name', N'Nombre del trigger'),
 ('issue_type', N'Tipo de issue detectado'),
 ('severity', N'Severidad del issue (LOW|MEDIUM|HIGH|CRITICAL)'),
 ('recommendation', N'Recomendacion para refactor'),
 ('registered_at', N'Timestamp registro');
DECLARE @cn SYSNAME, @cd NVARCHAR(500);
DECLARE c CURSOR LOCAL FAST_FORWARD FOR SELECT n, d FROM @c;
OPEN c; FETCH NEXT FROM c INTO @cn, @cd;
WHILE @@FETCH_STATUS=0 BEGIN
    IF NOT EXISTS (SELECT 1 FROM sys.extended_properties ep JOIN sys.columns cc ON cc.object_id=ep.major_id AND cc.column_id=ep.minor_id WHERE ep.major_id=OBJECT_ID('dbo.trigger_quality_audit') AND cc.name=@cn)
        EXEC dbo.sp_document_column 'dbo','trigger_quality_audit',@cn,@cd;
    FETCH NEXT FROM c INTO @cn, @cd;
END
CLOSE c; DEALLOCATE c;
GO

-- Poblar con MISSING_SET_NOCOUNT
;WITH missing_no_count AS (
    SELECT s.name AS sname, t.name AS tname, tr.name AS trname
    FROM sys.triggers tr JOIN sys.tables t ON tr.parent_id=t.object_id JOIN sys.schemas s ON t.schema_id=s.schema_id
    JOIN sys.sql_modules sm ON sm.object_id=tr.object_id
    WHERE sm.definition NOT LIKE '%SET NOCOUNT ON%' AND tr.parent_class=1 AND tr.is_disabled=0
)
INSERT INTO dbo.trigger_quality_audit (schema_name, table_name, trigger_name, issue_type, severity, recommendation)
SELECT m.sname, m.tname, m.trname, 'MISSING_SET_NOCOUNT', 'LOW',
       N'Anadir SET NOCOUNT ON al inicio del trigger para evitar enviar rowcount al cliente (overhead red).'
FROM missing_no_count m
WHERE NOT EXISTS (SELECT 1 FROM dbo.trigger_quality_audit q WHERE q.schema_name=m.sname AND q.table_name=m.tname AND q.trigger_name=m.trname AND q.issue_type='MISSING_SET_NOCOUNT');

DECLARE @nm INT; SELECT @nm=COUNT(*) FROM dbo.trigger_quality_audit WHERE issue_type='MISSING_SET_NOCOUNT';
PRINT 'Registrados MISSING_SET_NOCOUNT: ' + CAST(@nm AS VARCHAR);
GO

-- Poblar EXEC_NO_TRY_CATCH
;WITH exec_no_try AS (
    SELECT s.name AS sname, t.name AS tname, tr.name AS trname
    FROM sys.triggers tr JOIN sys.tables t ON tr.parent_id=t.object_id JOIN sys.schemas s ON t.schema_id=s.schema_id
    JOIN sys.sql_modules sm ON sm.object_id=tr.object_id
    WHERE sm.definition LIKE '%EXEC %sp_%' AND sm.definition NOT LIKE '%BEGIN TRY%' AND tr.parent_class=1
)
INSERT INTO dbo.trigger_quality_audit (schema_name, table_name, trigger_name, issue_type, severity, recommendation)
SELECT e.sname, e.tname, e.trname, 'EXEC_NO_TRY_CATCH', 'MEDIUM',
       N'EXEC de SP sin BEGIN TRY/CATCH - errores no controlados rompen el INSERT/UPDATE/DELETE.'
FROM exec_no_try e
WHERE NOT EXISTS (SELECT 1 FROM dbo.trigger_quality_audit q WHERE q.schema_name=e.sname AND q.table_name=e.tname AND q.trigger_name=e.trname AND q.issue_type='EXEC_NO_TRY_CATCH');

DECLARE @ne INT; SELECT @ne=COUNT(*) FROM dbo.trigger_quality_audit WHERE issue_type='EXEC_NO_TRY_CATCH';
PRINT 'Registrados EXEC_NO_TRY_CATCH: ' + CAST(@ne AS VARCHAR);
GO

-- Resumen
DECLARE @disabled INT, @audited INT, @low INT, @med INT;
SELECT @disabled=COUNT(*) FROM sys.triggers WHERE is_disabled=1 AND parent_class=1;
SELECT @audited=COUNT(*) FROM dbo.trigger_quality_audit;
SELECT @low=COUNT(*) FROM dbo.trigger_quality_audit WHERE severity='LOW';
SELECT @med=COUNT(*) FROM dbo.trigger_quality_audit WHERE severity='MEDIUM';
PRINT '';
PRINT '=== V303 estado ===';
PRINT '  Triggers disabled (deben 0): ' + CAST(@disabled AS VARCHAR);
PRINT '  Issues registrados: ' + CAST(@audited AS VARCHAR);
PRINT '    LOW: ' + CAST(@low AS VARCHAR) + ' (cosmetic, mejora pendiente)';
PRINT '    MEDIUM: ' + CAST(@med AS VARCHAR) + ' (refactor recomendado)';
GO
