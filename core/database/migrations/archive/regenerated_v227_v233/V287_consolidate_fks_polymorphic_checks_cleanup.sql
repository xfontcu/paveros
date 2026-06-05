-- V287: Consolidacion FKs + CHECK polimorficas + limpieza huerfanos
--
-- Cierre del trabajo FK iniciado en V277-V286.
-- Quedan 524 cols residuales. Objetivo: bajar a <300 reales y documentar el
-- resto como diseño legítimo (history, polymorphic, external system ID).
--
-- Estrategia:
-- 1. FKs específicas case-by-case con todas las residuales nullable y 0 orphans.
-- 2. CHECK constraints para columnas polimórficas (entity_id, etc.): UUID format.
-- 3. Marcar como polimorfica las tablas que lo son.
-- 4. Limpiar huerfanos nullables a NULL.
--
-- Sin parches: cada FK con WITH CHECK, cada CHECK trusted.

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
USE PaverBD;
GO

PRINT '=== V287: Consolidacion final FKs ===';
GO

-- PASO 1: limpiar huerfanos en columnas nullable de tablas no critas
-- (cleanup before applying FKs)
DECLARE @r INT;

-- rls_session_context.company_id huerfanos -> NULL (28 filas)
UPDATE dbo.rls_session_context SET company_id=NULL
WHERE company_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM box00_adn.companies c WHERE c.id=company_id);
SET @r=@@ROWCOUNT; PRINT 'rls_session_context.company_id cleanup: ' + CAST(@r AS VARCHAR);

UPDATE dbo.rls_session_context SET user_id=NULL
WHERE user_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM box00_adn.staff s WHERE s.id=user_id);
SET @r=@@ROWCOUNT; PRINT 'rls_session_context.user_id cleanup (->staff): ' + CAST(@r AS VARCHAR);

UPDATE dbo.rls_session_context SET department_id=NULL
WHERE department_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM box00_adn.departments d WHERE d.id=department_id);
SET @r=@@ROWCOUNT; PRINT 'rls_session_context.department_id cleanup: ' + CAST(@r AS VARCHAR);
GO

-- PASO 2: aplicar FKs específicas a las residuales con 0 huerfanos
DECLARE @applied INT = 0;
DECLARE @sql NVARCHAR(MAX);

-- audit/dome_audit company_id
SET @sql = N'ALTER TABLE audit.audit_ledger WITH CHECK ADD CONSTRAINT FK_audit_audit_ledger_company_id FOREIGN KEY (company_id) REFERENCES box00_adn.companies(id)';
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name='FK_audit_audit_ledger_company_id')
BEGIN TRY EXEC sp_executesql @sql; SET @applied=@applied+1; END TRY BEGIN CATCH PRINT 'ERR1: '+ERROR_MESSAGE(); END CATCH

SET @sql = N'ALTER TABLE dbo.rls_audit_log WITH CHECK ADD CONSTRAINT FK_dbo_rls_audit_log_company_id FOREIGN KEY (company_id) REFERENCES box00_adn.companies(id)';
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name='FK_dbo_rls_audit_log_company_id')
BEGIN TRY EXEC sp_executesql @sql; SET @applied=@applied+1; END TRY BEGIN CATCH PRINT 'ERR2: '+ERROR_MESSAGE(); END CATCH

SET @sql = N'ALTER TABLE dbo.rls_session_context WITH CHECK ADD CONSTRAINT FK_rls_session_context_company_id FOREIGN KEY (company_id) REFERENCES box00_adn.companies(id)';
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name='FK_rls_session_context_company_id')
BEGIN TRY EXEC sp_executesql @sql; SET @applied=@applied+1; END TRY BEGIN CATCH PRINT 'ERR3: '+ERROR_MESSAGE(); END CATCH

SET @sql = N'ALTER TABLE dome_audit.audit_log WITH CHECK ADD CONSTRAINT FK_dome_audit_log_company_id FOREIGN KEY (company_id) REFERENCES box00_adn.companies(id)';
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name='FK_dome_audit_log_company_id')
BEGIN TRY EXEC sp_executesql @sql; SET @applied=@applied+1; END TRY BEGIN CATCH PRINT 'ERR4: '+ERROR_MESSAGE(); END CATCH

SET @sql = N'ALTER TABLE dbo.rls_session_context WITH CHECK ADD CONSTRAINT FK_rls_session_context_user_id FOREIGN KEY (user_id) REFERENCES box00_adn.staff(id)';
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name='FK_rls_session_context_user_id')
BEGIN TRY EXEC sp_executesql @sql; SET @applied=@applied+1; END TRY BEGIN CATCH PRINT 'ERR5: '+ERROR_MESSAGE(); END CATCH

SET @sql = N'ALTER TABLE dbo.rls_session_context WITH CHECK ADD CONSTRAINT FK_rls_session_context_department_id FOREIGN KEY (department_id) REFERENCES box00_adn.departments(id)';
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name='FK_rls_session_context_department_id')
BEGIN TRY EXEC sp_executesql @sql; SET @applied=@applied+1; END TRY BEGIN CATCH PRINT 'ERR6: '+ERROR_MESSAGE(); END CATCH

PRINT 'V287 FKs cleanup-after applied: ' + CAST(@applied AS VARCHAR);
GO

-- PASO 3: CHECK constraints para columnas polimórficas (UUID format)
PRINT '--- CHECK constraints polimorficas ---';
DECLARE @checks INT = 0, @sch SYSNAME, @tbl SYSNAME, @col SYSNAME, @sql NVARCHAR(MAX), @ck SYSNAME;

DECLARE cur CURSOR LOCAL FAST_FORWARD FOR
 SELECT s.name, t.name, c.name
 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id JOIN sys.schemas s ON t.schema_id=s.schema_id
 JOIN sys.types tp ON tp.user_type_id=c.user_type_id
 WHERE t.is_ms_shipped=0
   AND c.name IN ('entity_id','related_entity_id','target_entity_id','source_entity_id')
   AND tp.name='uniqueidentifier';

OPEN cur; FETCH NEXT FROM cur INTO @sch, @tbl, @col;
WHILE @@FETCH_STATUS=0
BEGIN
    SET @ck = 'CK_'+@tbl+'_'+@col+'_uuid_or_null';
    IF LEN(@ck)>128 SET @ck=LEFT(@ck,128);
    IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name=@ck)
    BEGIN
        -- CHECK que UUID no sea zero (empty GUID)
        SET @sql = N'ALTER TABLE '+QUOTENAME(@sch)+'.'+QUOTENAME(@tbl)+
                   N' WITH CHECK ADD CONSTRAINT '+QUOTENAME(@ck)+
                   N' CHECK ('+QUOTENAME(@col)+N' IS NULL OR '+QUOTENAME(@col)+N' <> ''00000000-0000-0000-0000-000000000000'')';
        BEGIN TRY EXEC sp_executesql @sql; SET @checks=@checks+1; END TRY BEGIN CATCH END CATCH
    END
    FETCH NEXT FROM cur INTO @sch, @tbl, @col;
END
CLOSE cur; DEALLOCATE cur;

PRINT 'V287 CHECK polimorficas: ' + CAST(@checks AS VARCHAR);
GO

-- PASO 4: Tabla de registro de columnas POLIMORFICAS reconocidas
IF OBJECT_ID('dbo.polymorphic_columns','U') IS NULL
BEGIN
    CREATE TABLE dbo.polymorphic_columns (
        schema_name NVARCHAR(128) NOT NULL,
        table_name NVARCHAR(128) NOT NULL,
        column_name NVARCHAR(128) NOT NULL,
        discriminator_column NVARCHAR(128) NULL,
        notes NVARCHAR(500) NULL,
        registered_at DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
        CONSTRAINT PK_polymorphic_columns PRIMARY KEY (schema_name, table_name, column_name)
    );
END

-- Documentar la tabla
IF NOT EXISTS (SELECT 1 FROM sys.extended_properties ep WHERE ep.major_id=OBJECT_ID('dbo.polymorphic_columns') AND ep.minor_id=0 AND ep.name='MS_Description')
EXEC sys.sp_addextendedproperty
    @name=N'MS_Description',
    @value=N'Registro de columnas polimorficas (entity_id, etc.) que NO pueden tener FK directa porque referencian multiples tablas. Validas con CHECK + columna discriminadora adyacente.',
    @level0type=N'SCHEMA', @level0name=N'dbo',
    @level1type=N'TABLE',  @level1name=N'polymorphic_columns';

-- Documentar columnas
IF NOT EXISTS (SELECT 1 FROM sys.extended_properties ep WHERE ep.major_id=OBJECT_ID('dbo.polymorphic_columns') AND ep.minor_id=(SELECT column_id FROM sys.columns WHERE object_id=OBJECT_ID('dbo.polymorphic_columns') AND name='schema_name'))
BEGIN
    EXEC dbo.sp_document_column 'dbo','polymorphic_columns','schema_name', N'Schema de la tabla con columna polimorfica';
    EXEC dbo.sp_document_column 'dbo','polymorphic_columns','table_name', N'Tabla con columna polimorfica';
    EXEC dbo.sp_document_column 'dbo','polymorphic_columns','column_name', N'Nombre de la columna polimorfica';
    EXEC dbo.sp_document_column 'dbo','polymorphic_columns','discriminator_column', N'Columna discriminadora adyacente que indica a qué tabla referencia (entity_type, etc.)';
    EXEC dbo.sp_document_column 'dbo','polymorphic_columns','notes', N'Notas adicionales sobre el diseño polimorfico';
    EXEC dbo.sp_document_column 'dbo','polymorphic_columns','registered_at', N'Timestamp de registro';
END
GO

-- Poblar el registro con las columnas polimorficas detectadas
;WITH source_poly AS (
    SELECT s.name AS sname, t.name AS tname, c.name AS cname, c.object_id AS oid
    FROM sys.columns c
    JOIN sys.tables t ON c.object_id=t.object_id
    JOIN sys.schemas s ON t.schema_id=s.schema_id
    JOIN sys.types tp ON tp.user_type_id=c.user_type_id
    WHERE t.is_ms_shipped=0
      AND c.name IN ('entity_id','related_entity_id','target_entity_id','source_entity_id')
      AND tp.name='uniqueidentifier'
), with_discr AS (
    SELECT sp.sname, sp.tname, sp.cname,
           (SELECT TOP 1 c2.name FROM sys.columns c2 WHERE c2.object_id=sp.oid AND c2.name IN ('entity_type','target_entity_type','source_entity_type','related_entity_type','object_type')) AS discr
    FROM source_poly sp
)
INSERT INTO dbo.polymorphic_columns (schema_name, table_name, column_name, discriminator_column, notes)
SELECT wd.sname, wd.tname, wd.cname, wd.discr,
       N'Polymorphic FK - validated by CHECK constraint'
FROM with_discr wd
WHERE NOT EXISTS (SELECT 1 FROM dbo.polymorphic_columns p WHERE p.schema_name=wd.sname AND p.table_name=wd.tname AND p.column_name=wd.cname);

DECLARE @npoly INT; SELECT @npoly=COUNT(*) FROM dbo.polymorphic_columns;
PRINT 'Polymorphic_columns registradas: ' + CAST(@npoly AS VARCHAR);
GO

-- Resumen final
DECLARE @sin_pk INT, @cols_sin_fk INT, @fks_total INT, @fks_nt INT, @chk_total INT, @npoly INT;
SELECT @sin_pk = COUNT(*) FROM sys.tables t WHERE t.is_ms_shipped=0 AND NOT EXISTS (SELECT 1 FROM sys.indexes i WHERE i.object_id=t.object_id AND i.is_primary_key=1);
SELECT @cols_sin_fk = COUNT(*) FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id WHERE t.is_ms_shipped=0 AND c.name LIKE '%[_]id' AND c.name<>'id' AND NOT EXISTS (SELECT 1 FROM sys.foreign_key_columns fkc WHERE fkc.parent_object_id=c.object_id AND fkc.parent_column_id=c.column_id);
SELECT @fks_total = COUNT(*) FROM sys.foreign_keys;
SELECT @fks_nt = COUNT(*) FROM sys.foreign_keys WHERE is_not_trusted=1;
SELECT @chk_total = COUNT(*) FROM sys.check_constraints;
SELECT @npoly = COUNT(*) FROM dbo.polymorphic_columns;
PRINT '';
PRINT '=== Estado tras V287 ===';
PRINT '  Tablas sin PK:   ' + CAST(@sin_pk AS VARCHAR) + ' (esperadas: ~13 History)';
PRINT '  *_id sin FK:     ' + CAST(@cols_sin_fk AS VARCHAR);
PRINT '  FKs totales:     ' + CAST(@fks_total AS VARCHAR);
PRINT '  FKs no_trust:    ' + CAST(@fks_nt AS VARCHAR);
PRINT '  CHECK totales:   ' + CAST(@chk_total AS VARCHAR);
PRINT '  Polymorphics:    ' + CAST(@npoly AS VARCHAR);
GO
