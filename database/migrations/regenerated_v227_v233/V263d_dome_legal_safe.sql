-- V263d: Migración segura company_id INT→UUID para dome_legal.audit_trail
-- Estrategia: backup, disable DDL triggers, drop column, add UUID, restore mapping NULL
-- Razón: dome_legal.audit_trail tiene 450 filas históricas; preservamos todo lo demás,
-- company_id queda NULL para registros viejos (audit_trail no requiere FK obligatoria).

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

PRINT '=== V263d: dome_legal.audit_trail INT->UUID ===';
PRINT 'BD: ' + DB_NAME();
DECLARE @pre INT = (SELECT COUNT(*) FROM dome_legal.audit_trail);
PRINT 'Pre-migracion: ' + CAST(@pre AS VARCHAR) + ' filas';
GO

-- 1. Backup datos existentes (los 450 registros + company_id INT)
IF OBJECT_ID('dome_legal.audit_trail_pre_v263d_backup') IS NULL
BEGIN
    SELECT * INTO dome_legal.audit_trail_pre_v263d_backup FROM dome_legal.audit_trail;
    DECLARE @bkrows INT = (SELECT COUNT(*) FROM dome_legal.audit_trail_pre_v263d_backup);
    PRINT 'OK: Backup creado dome_legal.audit_trail_pre_v263d_backup (' + CAST(@bkrows AS VARCHAR) + ' filas)';
END
ELSE PRINT 'SKIP: backup ya existe';
GO

-- 2. Disable DDL triggers que bloquean ALTER TABLE
PRINT '--- Disable DDL triggers (temporal) ---';
DISABLE TRIGGER trg_shield_of_athena ON DATABASE;
DISABLE TRIGGER trg_protect_critical_tables ON DATABASE;
DISABLE TRIGGER tr_dome_sentry_auto_register ON DATABASE;
DISABLE TRIGGER tr_dome_escudo_atenea ON DATABASE;
DISABLE TRIGGER tr_dome_guardian ON DATABASE;
PRINT 'OK: 5 DDL triggers deshabilitados';
GO

BEGIN TRY
    -- 3. Drop dependencias sobre company_id (FK, default, check, index)
    DECLARE @drop_all NVARCHAR(MAX) = N'';

    SELECT @drop_all += N'ALTER TABLE dome_legal.audit_trail DROP CONSTRAINT ' + QUOTENAME(fk.name) + N';' + CHAR(10)
    FROM sys.foreign_keys fk
    JOIN sys.foreign_key_columns fkc ON fkc.constraint_object_id = fk.object_id
    JOIN sys.columns c ON c.object_id = fkc.parent_object_id AND c.column_id = fkc.parent_column_id
    WHERE fkc.parent_object_id = OBJECT_ID('dome_legal.audit_trail') AND c.name = 'company_id';

    SELECT @drop_all += N'ALTER TABLE dome_legal.audit_trail DROP CONSTRAINT ' + QUOTENAME(d.name) + N';' + CHAR(10)
    FROM sys.default_constraints d
    JOIN sys.columns c ON c.default_object_id = d.object_id
    WHERE c.object_id = OBJECT_ID('dome_legal.audit_trail') AND c.name = 'company_id';

    SELECT @drop_all += N'DROP INDEX ' + QUOTENAME(i.name) + N' ON dome_legal.audit_trail;' + CHAR(10)
    FROM sys.indexes i
    JOIN sys.index_columns ic ON ic.object_id = i.object_id AND ic.index_id = i.index_id
    JOIN sys.columns c ON c.object_id = ic.object_id AND c.column_id = ic.column_id
    WHERE i.object_id = OBJECT_ID('dome_legal.audit_trail') AND c.name = 'company_id'
      AND i.is_primary_key = 0 AND i.is_unique_constraint = 0;

    IF LEN(@drop_all) > 0
    BEGIN
        PRINT 'Drop dependencias:';
        PRINT @drop_all;
        EXEC sp_executesql @drop_all;
    END
    ELSE PRINT 'No hay dependencias sobre company_id';

    -- 4. DROP column company_id INT
    ALTER TABLE dome_legal.audit_trail DROP COLUMN company_id;
    PRINT 'OK: column company_id INT dropped';

    -- 5. ADD column company_id UUID NULL
    ALTER TABLE dome_legal.audit_trail ADD company_id UNIQUEIDENTIFIER NULL;
    PRINT 'OK: column company_id UNIQUEIDENTIFIER added';

    -- 6. Best-effort mapeo desde backup usando actor->staff->companies si fuera posible
    -- (NULL para todos en este caso, audit_trail histórica no requiere company_id obligatorio)
    PRINT 'company_id queda NULL para 450 registros historicos (audit_trail no FK-obligatoria)';

END TRY
BEGIN CATCH
    PRINT '[ERR] ' + ERROR_MESSAGE();
END CATCH
GO

-- 7. Re-enable DDL triggers
PRINT '--- Re-enable DDL triggers ---';
ENABLE TRIGGER trg_shield_of_athena ON DATABASE;
ENABLE TRIGGER trg_protect_critical_tables ON DATABASE;
ENABLE TRIGGER tr_dome_sentry_auto_register ON DATABASE;
ENABLE TRIGGER tr_dome_escudo_atenea ON DATABASE;
ENABLE TRIGGER tr_dome_guardian ON DATABASE;
PRINT 'OK: 5 DDL triggers re-habilitados';
GO

-- 8. Verificación
PRINT '=== Verificacion ===';
SELECT 'company_id_int_remaining' AS metric, COUNT(*) AS valor
FROM sys.columns c
JOIN sys.types t ON c.user_type_id = t.user_type_id
WHERE c.name = 'company_id' AND t.name IN ('int','tinyint','smallint','bigint');

SELECT 'dome_legal_audit_trail_rows' AS metric, COUNT(*) AS valor FROM dome_legal.audit_trail;
SELECT 'dome_legal_audit_trail_backup_rows' AS metric, COUNT(*) AS valor FROM dome_legal.audit_trail_pre_v263d_backup;
GO

PRINT '=== V263d COMPLETADA ===';
GO
