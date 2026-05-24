-- V298: Dynamic Data Masking (DDM) para columnas PII
--
-- DDM = capa de defensa profunda. Usuario sin permiso UNMASK ve valores enmascarados.
-- Complementa RLS (que filtra filas) y encryption (que protege at-rest).
--
-- Aplicar a:
--   email -> EMAIL() built-in mask
--   phone/mobile -> DEFAULT() o partial
--   dni -> partial (mostrar X***Y)
--   iban -> partial
--   card_number_last4 -> NO mask (ya es PCI-compliant truncation)

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
USE PaverBD;
GO

PRINT '=== V298: Dynamic Data Masking PII ===';
GO

DECLARE @mask_def TABLE (sch SYSNAME, tbl SYSNAME, col SYSNAME, mask_fn NVARCHAR(200));
INSERT INTO @mask_def VALUES
 -- emails: usar built-in email() mask
 ('rrhh','empleados','email','email()'),
 ('commercial','customer_contacts','email','email()'),
 ('engineering','customers','contact_email','email()'),
 ('engineering','external_projects','supplier_email','email()'),
 ('compliance','auditors','external_email','email()'),
 ('compliance','data_rights_requests','requester_email','email()'),
 ('master','suppliers','contact_email','email()'),
 ('rdi','collaborations','contact_email','email()'),
 ('commercial','opportunities','contact_email','email()'),
 -- box00_adn.staff.email: NO masking (usado para auth lookup, debe ser visible para login)
 -- dome_iam.users.email: NO masking (idem auth)
 -- phones: partial(1,"XXXX",2)
 ('rrhh','empleados','telefono','partial(2,"****",2)'),
 ('commercial','customer_contacts','phone','partial(2,"****",2)'),
 ('commercial','customer_contacts','mobile','partial(2,"****",2)'),
 ('engineering','customers','contact_phone','partial(2,"****",2)'),
 ('master','suppliers','contact_phone','partial(2,"****",2)'),
 ('logistics','shipments_v2','carrier_phone','partial(2,"****",2)'),
 ('commercial','opportunities','contact_phone','partial(2,"****",2)'),
 -- DNI
 ('rrhh','empleados','dni','partial(1,"*******",1)'),
 -- IBAN: mostrar solo primeros 4 y ultimos 4
 ('master','suppliers','iban','partial(4,"************",4)'),
 ('dome_sec','salary_export','bank_iban','partial(4,"************",4)'),
 ('commercial','payment_entries','iban','partial(4,"************",4)');

DECLARE @s SYSNAME, @t SYSNAME, @c SYSNAME, @mfn NVARCHAR(200), @sql NVARCHAR(MAX);
DECLARE @applied INT = 0, @errs INT = 0, @already INT = 0;

DECLARE cur CURSOR LOCAL FAST_FORWARD FOR SELECT sch, tbl, col, mask_fn FROM @mask_def;
OPEN cur; FETCH NEXT FROM cur INTO @s, @t, @c, @mfn;
WHILE @@FETCH_STATUS=0
BEGIN
    -- Verificar columna existe y NO esta masked ya
    IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID(@s+'.'+@t) AND name=@c)
    BEGIN
        PRINT 'SKIP missing column ' + @s+'.'+@t+'.'+@c;
        GOTO nxt;
    END

    IF EXISTS (SELECT 1 FROM sys.masked_columns WHERE object_id=OBJECT_ID(@s+'.'+@t) AND name=@c)
    BEGIN
        SET @already = @already + 1;
        GOTO nxt;
    END

    SET @sql = N'ALTER TABLE ' + QUOTENAME(@s) + '.' + QUOTENAME(@t) +
               N' ALTER COLUMN ' + QUOTENAME(@c) + N' ADD MASKED WITH (FUNCTION = ''' + @mfn + N''')';

    BEGIN TRY
        EXEC sp_executesql @sql;
        SET @applied = @applied + 1;
    END TRY
    BEGIN CATCH
        PRINT 'ERR ' + @s+'.'+@t+'.'+@c + ': ' + ERROR_MESSAGE();
        SET @errs = @errs + 1;
    END CATCH

    nxt:
    FETCH NEXT FROM cur INTO @s, @t, @c, @mfn;
END
CLOSE cur; DEALLOCATE cur;

PRINT 'V298 DDM applied: ' + CAST(@applied AS VARCHAR);
PRINT 'V298 ya tenian DDM: ' + CAST(@already AS VARCHAR);
PRINT 'V298 errors: ' + CAST(@errs AS VARCHAR);

DECLARE @total INT; SELECT @total=COUNT(*) FROM sys.masked_columns;
PRINT 'Total columnas con DDM: ' + CAST(@total AS VARCHAR);
GO

-- Crear role pii_reader para conceder UNMASK granular
IF NOT EXISTS (SELECT 1 FROM sys.database_principals WHERE name='pii_reader' AND type='R')
BEGIN
    CREATE ROLE pii_reader;
    PRINT 'Role pii_reader creado.';

    -- Conceder UNMASK (descifrar datos enmascarados)
    GRANT UNMASK TO pii_reader;
    PRINT 'GRANT UNMASK a pii_reader.';
END
ELSE PRINT 'pii_reader ya existe.';
GO

-- Documentar role en doc
IF NOT EXISTS (SELECT 1 FROM dbo.fk_exclusions_catalog WHERE schema_name='dome_iam' AND table_name='role_pii_reader')
INSERT INTO dbo.fk_exclusions_catalog (schema_name, table_name, column_name, exclusion_type, justification)
VALUES ('dome_iam','role_pii_reader','marker','LEGITIMATE_OTHER',
        N'Role DB pii_reader concede UNMASK para revelar PII enmascarada. Aplicar a usuarios autorizados GDPR.');

PRINT '=== V298 completado ===';
GO
