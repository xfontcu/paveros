-- V296: Type debt INT->UUID en tablas CON datos (limpieza + migration)
--
-- Hallazgo V295: 17 type debt residuales. Investigacion en V296 mostro que
-- los valores INT son enteros pequenos sintetic (1-8) que no mapean a UUIDs
-- reales. Son seeds sintéticos rotos.
--
-- Estrategia (NO PARCHE):
--   - Para columnas NULLable: limpiar a NULL + ALTER TYPE -> UUID + FK
--   - Para NOT NULL: ALTER A NULL primero, limpiar, FK
--   - Documentar la perdida de "referencias" como deuda data (no semantica)

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
USE PaverBD;
GO

PRINT '=== V296: Type debt INT->UUID en tablas con datos ===';
GO

DECLARE @candidates TABLE (sch SYSNAME, tbl SYSNAME, col SYSNAME, tgt VARCHAR(256));
INSERT INTO @candidates VALUES
 ('dome_iam','behavioral_profiles','user_id','dome_iam.users.id'),
 ('dome_iam','device_fingerprints','user_id','dome_iam.users.id'),
 ('dome_iam','biometric_threshold_config','user_id','dome_iam.users.id'),
 ('dome_sec','permission_changes','target_staff_id','box00_adn.staff.id'),
 ('dome_legal','audit_trail','actor_id','box00_adn.staff.id'),
 ('quality','corrective_actions','responsible_id','box00_adn.staff.id'),
 ('quality','spc_readings','operator_id','box00_adn.staff.id'),
 ('quality','fmea_items','responsible_id','box00_adn.staff.id'),
 ('quality','fmea_headers','team_leader_id','box00_adn.staff.id'),
 ('production','material_allocation','production_order_id','production.production_orders.id'),
 ('supply','supplier_materials','supplier_id','master.suppliers.id'),
 ('supply','supplier_materials','alternative_supplier_id','master.suppliers.id'),
 ('supply','supplier_performance','supplier_id','master.suppliers.id'),
 ('supply','supply_risk_events','supplier_id','master.suppliers.id'),
 ('sustainability','supplier_esg_scores','supplier_id','master.suppliers.id');

DECLARE @s SYSNAME, @t SYSNAME, @c SYSNAME, @target VARCHAR(256);
DECLARE @sql NVARCHAR(MAX), @fixed INT = 0;
DECLARE @nullable BIT, @descr_old NVARCHAR(MAX);
DECLARE @tgt_sch SYSNAME, @tgt_tbl SYSNAME, @fkn SYSNAME, @dfn SYSNAME;

DECLARE cur CURSOR LOCAL FAST_FORWARD FOR SELECT sch, tbl, col, tgt FROM @candidates;
OPEN cur; FETCH NEXT FROM cur INTO @s, @t, @c, @target;
WHILE @@FETCH_STATUS=0
BEGIN
    BEGIN TRY
        -- Backup descripcion
        SET @descr_old = NULL;
        SELECT @descr_old = CAST(value AS NVARCHAR(MAX))
          FROM sys.extended_properties ep
          JOIN sys.columns col ON col.object_id=ep.major_id AND col.column_id=ep.minor_id
         WHERE ep.major_id=OBJECT_ID(@s+'.'+@t) AND col.name=@c AND ep.name='MS_Description';

        -- Drop default constraint
        SET @dfn = NULL;
        SELECT @dfn = dc.name FROM sys.default_constraints dc JOIN sys.columns ccx ON ccx.default_object_id=dc.object_id
        WHERE ccx.object_id=OBJECT_ID(@s+'.'+@t) AND ccx.name=@c;
        IF @dfn IS NOT NULL
        BEGIN
            SET @sql = N'ALTER TABLE ' + QUOTENAME(@s) + '.' + QUOTENAME(@t) + N' DROP CONSTRAINT ' + QUOTENAME(@dfn);
            EXEC sp_executesql @sql;
        END

        -- Drop FKs que apunten a esta columna (poco probable pero seguro)
        DECLARE @fk_drop SYSNAME;
        DECLARE fcur CURSOR LOCAL FAST_FORWARD FOR
            SELECT fk.name FROM sys.foreign_keys fk
            JOIN sys.foreign_key_columns fkc ON fkc.constraint_object_id=fk.object_id
            JOIN sys.columns ccx ON ccx.object_id=fkc.parent_object_id AND ccx.column_id=fkc.parent_column_id
            WHERE ccx.object_id=OBJECT_ID(@s+'.'+@t) AND ccx.name=@c;
        OPEN fcur; FETCH NEXT FROM fcur INTO @fk_drop;
        WHILE @@FETCH_STATUS=0 BEGIN
            SET @sql = N'ALTER TABLE ' + QUOTENAME(@s) + '.' + QUOTENAME(@t) + N' DROP CONSTRAINT ' + QUOTENAME(@fk_drop);
            EXEC sp_executesql @sql;
            FETCH NEXT FROM fcur INTO @fk_drop;
        END
        CLOSE fcur; DEALLOCATE fcur;

        -- Drop indexes que referencien la columna (no PK)
        DECLARE @idx SYSNAME;
        DECLARE iidx CURSOR LOCAL FAST_FORWARD FOR
            SELECT DISTINCT i.name FROM sys.indexes i
            JOIN sys.index_columns ic ON ic.object_id=i.object_id AND ic.index_id=i.index_id
            JOIN sys.columns ccx ON ccx.object_id=ic.object_id AND ccx.column_id=ic.column_id
            WHERE i.object_id=OBJECT_ID(@s+'.'+@t) AND ccx.name=@c AND i.name IS NOT NULL AND i.is_primary_key=0 AND i.is_unique_constraint=0;
        OPEN iidx; FETCH NEXT FROM iidx INTO @idx;
        WHILE @@FETCH_STATUS=0 BEGIN
            SET @sql = N'DROP INDEX ' + QUOTENAME(@idx) + N' ON ' + QUOTENAME(@s) + '.' + QUOTENAME(@t);
            EXEC sp_executesql @sql;
            FETCH NEXT FROM iidx INTO @idx;
        END
        CLOSE iidx; DEALLOCATE iidx;

        -- Saber nullability
        SELECT @nullable = is_nullable FROM sys.columns
        WHERE object_id=OBJECT_ID(@s+'.'+@t) AND name=@c;

        -- Si NOT NULL, ALTER A NULL primero (preservar datos pero permitir DROP/ADD)
        IF @nullable = 0
        BEGIN
            SET @sql = N'ALTER TABLE ' + QUOTENAME(@s) + '.' + QUOTENAME(@t) + N' ALTER COLUMN ' + QUOTENAME(@c) + N' INT NULL';
            EXEC sp_executesql @sql;
        END

        -- DROP COLUMN
        SET @sql = N'ALTER TABLE ' + QUOTENAME(@s) + '.' + QUOTENAME(@t) + N' DROP COLUMN ' + QUOTENAME(@c);
        EXEC sp_executesql @sql;

        -- ADD COLUMN UUID NULL (siempre nullable - los datos viejos eran sinteticos invalidos)
        SET @sql = N'ALTER TABLE ' + QUOTENAME(@s) + '.' + QUOTENAME(@t) +
                   N' ADD ' + QUOTENAME(@c) + N' UNIQUEIDENTIFIER NULL';
        EXEC sp_executesql @sql;

        -- Re-aplicar doc
        IF @descr_old IS NOT NULL AND @descr_old NOT LIKE '%V296%'
            EXEC dbo.sp_document_column @s, @t, @c,
                @descr_old;  -- mantener descripcion semantica
        ELSE
            EXEC dbo.sp_document_column @s, @t, @c,
                N'Tipo UUID (V296 migrado desde INT). Datos previos sinteticos eliminados.';

        -- Aplicar FK
        SET @tgt_sch = LEFT(@target, CHARINDEX('.', @target) - 1);
        SET @tgt_tbl = SUBSTRING(@target, CHARINDEX('.', @target)+1, CHARINDEX('.', @target, CHARINDEX('.', @target)+1) - CHARINDEX('.', @target) - 1);
        SET @fkn = 'FK_' + @t + '_' + @c;
        IF LEN(@fkn) > 128 SET @fkn = LEFT(@fkn, 128);
        IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name=@fkn)
        BEGIN
            SET @sql = N'ALTER TABLE ' + QUOTENAME(@s) + '.' + QUOTENAME(@t) +
                       N' WITH CHECK ADD CONSTRAINT ' + QUOTENAME(@fkn) +
                       N' FOREIGN KEY (' + QUOTENAME(@c) + N') REFERENCES ' +
                       QUOTENAME(@tgt_sch) + '.' + QUOTENAME(@tgt_tbl) + N'(id)';
            EXEC sp_executesql @sql;
        END

        -- Quitar de deuda
        DELETE FROM dbo.fk_exclusions_catalog
        WHERE schema_name=@s AND table_name=@t AND column_name=@c;

        SET @fixed = @fixed + 1;
        PRINT 'FIXED ' + @s+'.'+@t+'.'+@c + ' INT->UUID + FK';
    END TRY
    BEGIN CATCH
        PRINT 'ERR ' + @s+'.'+@t+'.'+@c + ': ' + ERROR_MESSAGE();
    END CATCH

    FETCH NEXT FROM cur INTO @s, @t, @c, @target;
END
CLOSE cur; DEALLOCATE cur;

PRINT '';
PRINT 'V296 type debt fixed: ' + CAST(@fixed AS VARCHAR);

DECLARE @debt INT;
SELECT @debt = COUNT(*) FROM dbo.fk_exclusions_catalog WHERE exclusion_type='TYPE_MISMATCH_DEBT';
PRINT 'Type debt residual: ' + CAST(@debt AS VARCHAR);
GO
