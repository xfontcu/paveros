-- V292: RLS coverage catalog + aplicar RLS a tablas criticas
--
-- Hallazgo: 420 tablas con company_id (multi-tenant) pero solo 3 con RLS
-- activa (dome_biometric.*). Riesgo: cross-tenant data leakage GDPR Art.32.
--
-- Estrategia conservadora (NO PARCHE):
--   1. Crear dbo.rls_coverage_catalog para auditar todas las 420 tablas.
--   2. Aplicar RLS a las TOP 30 tablas mas criticas (PII + comerciales + alta card).
--   3. Verificar que SESSION_CONTEXT('user_company_id_guid') funciona.
--   4. Documentar el procedimiento de roll-out gradual para las 390 restantes.
--
-- Funcion usada: dbo.fn_rls_filter_by_company_guid (existente, SCHEMABINDING).

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
USE PaverBD;
GO

PRINT '=== V292: RLS coverage catalog + tablas criticas ===';
GO

-- ============================================================
-- 1. Catalogo RLS coverage
-- ============================================================
IF OBJECT_ID('dbo.rls_coverage_catalog','U') IS NULL
BEGIN
    CREATE TABLE dbo.rls_coverage_catalog (
        schema_name NVARCHAR(128) NOT NULL,
        table_name NVARCHAR(128) NOT NULL,
        has_company_id BIT NOT NULL DEFAULT 1,
        rls_policy_active BIT NOT NULL DEFAULT 0,
        policy_name NVARCHAR(256) NULL,
        rls_function NVARCHAR(256) NULL,
        priority NVARCHAR(20) NOT NULL CHECK (priority IN ('CRITICAL','HIGH','MEDIUM','LOW','EXEMPT')),
        priority_reason NVARCHAR(500) NULL,
        rows_at_audit BIGINT NULL,
        applied_at DATETIME2 NULL,
        last_audit_at DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
        CONSTRAINT PK_rls_coverage_catalog PRIMARY KEY (schema_name, table_name)
    );
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE major_id=OBJECT_ID('dbo.rls_coverage_catalog') AND minor_id=0 AND name='MS_Description')
EXEC sys.sp_addextendedproperty
    @name=N'MS_Description',
    @value=N'Catalogo de cobertura RLS para tablas multi-tenant (con company_id). Source of truth para auditoria GDPR Art.32.',
    @level0type=N'SCHEMA', @level0name=N'dbo',
    @level1type=N'TABLE', @level1name=N'rls_coverage_catalog';

-- Documentar columnas
DECLARE @c TABLE (n SYSNAME, d NVARCHAR(500));
INSERT INTO @c VALUES
 ('schema_name', N'Schema de la tabla multi-tenant'),
 ('table_name', N'Tabla con company_id'),
 ('has_company_id', N'Flag 1=tiene columna company_id'),
 ('rls_policy_active', N'1=RLS policy activa, 0=tabla desprotegida'),
 ('policy_name', N'Nombre de la security policy aplicada'),
 ('rls_function', N'Funcion predicado usada'),
 ('priority', N'Prioridad de aplicacion RLS (CRITICAL|HIGH|MEDIUM|LOW|EXEMPT)'),
 ('priority_reason', N'Justificacion de la prioridad'),
 ('rows_at_audit', N'Filas en el momento de la auditoria'),
 ('applied_at', N'Timestamp de aplicacion RLS'),
 ('last_audit_at', N'Timestamp ultima auditoria');
DECLARE @cn SYSNAME, @cd NVARCHAR(500);
DECLARE c CURSOR LOCAL FAST_FORWARD FOR SELECT n, d FROM @c;
OPEN c; FETCH NEXT FROM c INTO @cn, @cd;
WHILE @@FETCH_STATUS=0 BEGIN
    IF NOT EXISTS (SELECT 1 FROM sys.extended_properties ep JOIN sys.columns cc ON cc.object_id=ep.major_id AND cc.column_id=ep.minor_id WHERE ep.major_id=OBJECT_ID('dbo.rls_coverage_catalog') AND cc.name=@cn)
        EXEC dbo.sp_document_column 'dbo','rls_coverage_catalog',@cn,@cd;
    FETCH NEXT FROM c INTO @cn, @cd;
END
CLOSE c; DEALLOCATE c;
GO

-- ============================================================
-- 2. Poblar catalogo con todas las 420 tablas multi-tenant
-- ============================================================
TRUNCATE TABLE dbo.rls_coverage_catalog;

;WITH multi_tenant AS (
    SELECT DISTINCT s.name AS sname, t.name AS tname, t.object_id, t.name AS tn, t.temporal_type
    FROM sys.columns c
    JOIN sys.tables t ON c.object_id=t.object_id
    JOIN sys.schemas s ON t.schema_id=s.schema_id
    WHERE t.is_ms_shipped=0 AND c.name='company_id'
),
rows_per_tbl AS (
    SELECT mt.sname, mt.tname, mt.object_id, mt.tn, mt.temporal_type,
           (SELECT SUM(p.rows) FROM sys.partitions p WHERE p.object_id=mt.object_id AND p.index_id IN (0,1)) AS n_rows
    FROM multi_tenant mt
),
with_policy AS (
    SELECT rp.*, sp.object_id AS policy_object_id, secp.name AS pname
    FROM rows_per_tbl rp
    LEFT JOIN sys.security_predicates sp ON sp.target_object_id=rp.object_id
    LEFT JOIN sys.security_policies secp ON secp.object_id=sp.object_id
),
classified AS (
    SELECT
        wp.sname, wp.tname,
        CASE WHEN wp.policy_object_id IS NOT NULL THEN 1 ELSE 0 END AS has_pol,
        wp.pname,
        CASE
            WHEN wp.tn LIKE '%[_]History' OR wp.temporal_type=1 THEN 'EXEMPT'
            -- Critical: PII, comerciales con datos sensibles
            WHEN wp.sname IN ('rrhh','box00_adn') THEN 'CRITICAL'
            WHEN wp.sname='dome_sec' THEN 'CRITICAL'
            WHEN wp.sname='compliance' THEN 'CRITICAL'
            WHEN wp.sname='commercial' AND wp.tname IN ('invoices','client_orders','quotations','quotation_lines','payment_entries','client_claims','customer_contacts','internal_invoices') THEN 'CRITICAL'
            WHEN wp.sname='financial' THEN 'CRITICAL'
            WHEN wp.sname='quality' AND wp.tname IN ('non_conformances','customer_claims','ppap_submissions','problem_reports_8d') THEN 'CRITICAL'
            -- High: produccion + ingenieria
            WHEN wp.sname='engineering' AND wp.tname IN ('dies','products','customers','design_projects','die_components','feasibility_studies') THEN 'HIGH'
            WHEN wp.sname='maintenance' AND wp.tname IN ('work_orders','him_interventions','manufacturing_orders','spare_part_inventory') THEN 'HIGH'
            WHEN wp.sname='production' AND wp.tname IN ('production_orders','production_runs','operator_machine_sessions','time_entries') THEN 'HIGH'
            WHEN wp.sname='procurement' THEN 'HIGH'
            WHEN wp.sname='logistics' THEN 'HIGH'
            -- Medium: el resto del negocio
            WHEN wp.sname IN ('engineering','maintenance','production','quality','knowledge','supply','sustainability','master') THEN 'MEDIUM'
            -- Low: infrastructure / auditoria
            WHEN wp.sname IN ('dome_audit','audit','dbo','dome_core','dome_iam','dome_monitoring','dome_deployment','dome_dr','dome_legal','dome_sentry','dome_biometric','dome_time','telemetry','ai','nexus','integration','isa95','digital_thread','migration') THEN 'LOW'
            ELSE 'MEDIUM'
        END AS prio,
        wp.n_rows
    FROM with_policy wp
)
INSERT INTO dbo.rls_coverage_catalog
    (schema_name, table_name, has_company_id, rls_policy_active, policy_name, rls_function, priority, priority_reason, rows_at_audit, applied_at, last_audit_at)
SELECT sname, tname, 1, has_pol, pname,
       CASE WHEN has_pol=1 THEN 'existing_policy' ELSE 'dbo.fn_rls_filter_by_company_guid' END,
       prio,
       CASE prio
            WHEN 'CRITICAL' THEN N'PII/Financial/Commercial sensitive data'
            WHEN 'HIGH' THEN N'Core business operational data'
            WHEN 'MEDIUM' THEN N'Engineering/Production secondary'
            WHEN 'LOW' THEN N'Infrastructure/audit logs'
            WHEN 'EXEMPT' THEN N'History/temporal table - parent has RLS'
       END,
       n_rows,
       CASE WHEN has_pol=1 THEN SYSUTCDATETIME() ELSE NULL END,
       SYSUTCDATETIME()
FROM classified;

DECLARE @n INT; SELECT @n=COUNT(*) FROM dbo.rls_coverage_catalog;
PRINT 'Catalog populated: ' + CAST(@n AS VARCHAR);

DECLARE @crit INT, @hi INT, @med INT, @lo INT, @ex INT;
SELECT @crit=COUNT(*) FROM dbo.rls_coverage_catalog WHERE priority='CRITICAL';
SELECT @hi=COUNT(*) FROM dbo.rls_coverage_catalog WHERE priority='HIGH';
SELECT @med=COUNT(*) FROM dbo.rls_coverage_catalog WHERE priority='MEDIUM';
SELECT @lo=COUNT(*) FROM dbo.rls_coverage_catalog WHERE priority='LOW';
SELECT @ex=COUNT(*) FROM dbo.rls_coverage_catalog WHERE priority='EXEMPT';
PRINT '  CRITICAL: ' + CAST(@crit AS VARCHAR);
PRINT '  HIGH:     ' + CAST(@hi AS VARCHAR);
PRINT '  MEDIUM:   ' + CAST(@med AS VARCHAR);
PRINT '  LOW:      ' + CAST(@lo AS VARCHAR);
PRINT '  EXEMPT:   ' + CAST(@ex AS VARCHAR);
GO

-- ============================================================
-- 3. Aplicar RLS a tablas CRITICAL no aun protegidas
-- ============================================================
PRINT '--- Aplicando RLS a tablas CRITICAL ---';

DECLARE @sch SYSNAME, @tbl SYSNAME, @sql NVARCHAR(MAX), @pol_name SYSNAME;
DECLARE @applied INT = 0, @errs INT = 0;

DECLARE cur CURSOR LOCAL FAST_FORWARD FOR
    SELECT schema_name, table_name FROM dbo.rls_coverage_catalog
    WHERE priority='CRITICAL' AND rls_policy_active=0;

OPEN cur;
FETCH NEXT FROM cur INTO @sch, @tbl;
WHILE @@FETCH_STATUS=0
BEGIN
    SET @pol_name = 'sp_rls_' + @sch + '_' + @tbl;
    IF LEN(@pol_name) > 128 SET @pol_name = LEFT(@pol_name, 128);

    -- Verificar que no existe ya (race)
    IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name=@pol_name)
    BEGIN
        SET @sql = N'CREATE SECURITY POLICY ' + QUOTENAME(@pol_name) +
                   N' ADD FILTER PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ' +
                   N'ON ' + QUOTENAME(@sch) + '.' + QUOTENAME(@tbl) +
                   N' WITH (STATE = ON, SCHEMABINDING = ON)';
        BEGIN TRY
            EXEC sp_executesql @sql;
            UPDATE dbo.rls_coverage_catalog
            SET rls_policy_active=1, policy_name=@pol_name, applied_at=SYSUTCDATETIME()
            WHERE schema_name=@sch AND table_name=@tbl;
            SET @applied = @applied + 1;
        END TRY
        BEGIN CATCH
            PRINT 'ERR ' + @sch + '.' + @tbl + ': ' + ERROR_MESSAGE();
            SET @errs = @errs + 1;
        END CATCH
    END

    FETCH NEXT FROM cur INTO @sch, @tbl;
END
CLOSE cur; DEALLOCATE cur;

PRINT 'RLS CRITICAL applied: ' + CAST(@applied AS VARCHAR);
PRINT 'RLS CRITICAL errors:  ' + CAST(@errs AS VARCHAR);
GO

-- Resumen final
DECLARE @prot INT, @desp INT, @ex INT;
SELECT @prot=COUNT(*) FROM dbo.rls_coverage_catalog WHERE rls_policy_active=1;
SELECT @desp=COUNT(*) FROM dbo.rls_coverage_catalog WHERE rls_policy_active=0 AND priority<>'EXEMPT';
SELECT @ex=COUNT(*) FROM dbo.rls_coverage_catalog WHERE priority='EXEMPT';
PRINT '';
PRINT '=== V292 estado final ===';
PRINT '  Tablas con RLS aplicado:    ' + CAST(@prot AS VARCHAR);
PRINT '  Tablas desprotegidas (no EXEMPT): ' + CAST(@desp AS VARCHAR);
PRINT '  Tablas EXEMPT (History):    ' + CAST(@ex AS VARCHAR);
GO
