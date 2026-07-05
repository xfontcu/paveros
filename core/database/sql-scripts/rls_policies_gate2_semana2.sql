-- ============================================================================
-- rls_policies_gate2_semana2.sql — SEMANA 2 / EQUIPO A / A2.5
-- Remediacion RLS para Gate 2: INV-RLS-100 debe devolver 0 violaciones
-- ("tablas con company_id SIN politica RLS" — criterio BLOQUEADOR C1).
-- BD: PaverBD_STAGING | Ejecutar: sqlcmd -I -b (db_owner)
--
-- ALCANCE (11 tablas detectadas por el invariante INV-RLS-100 el 2026-07-05):
--   * 2 de EQUIPO A (Semana 1, capa sync):
--       sync.stock_movements_inbound, sync.production_orders_inbound
--   * 9 pre-existentes de otros workstreams (creadas 2026-06-23..07-02, sin
--     politica desde su creacion): threat_log, recambios_snapshots,
--     cache_invalidation_log, dies_attachments, paveros_recambios_audit_log,
--     spare_part_{inventory,movements,reorder_drafts}_archive, triple_check_log
--
-- PATRON: FILTER PREDICATE dbo.fn_rls_filter_by_company_guid(company_id),
--   identico a las 573 politicas FILTER existentes (V554d). La fn tiene bypass
--   para db_owner/rls_admin_bypass y trata company_id NULL como dato shared:
--   * Los procs de la capa sync exigen esos roles (guard THROW 51000/51020/51030)
--     => sin impacto en la sincronizacion.
--   * FILTER no bloquea INSERT => escritores de logs/archives no afectados;
--     los lectores quedan confinados a su tenant (doctrina D1 fail-closed).
--   * Reversible: DROP SECURITY POLICY (sin cambio de datos).
--   NO se anaden BLOCK predicates: la cobertura BLOCK del sistema es parcial
--   (413 tablas sin BLOCK, INV-RLS-BLOCK-COV) y homogeneizarla es un
--   workstream aparte — fuera del alcance del criterio Gate 2.
--
-- Verificado 2026-07-05: company_id es UNIQUEIDENTIFIER en las 11 tablas.
-- ============================================================================
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
GO

DECLARE @targets TABLE (tbl SYSNAME PRIMARY KEY, pol SYSNAME NOT NULL);
INSERT INTO @targets (tbl, pol) VALUES
    ('sync.stock_movements_inbound',                 'sp_rls_sync_stock_movements_inbound'),
    ('sync.production_orders_inbound',               'sp_rls_sync_production_orders_inbound'),
    ('dbo.threat_log',                               'sp_rls_dbo_threat_log'),
    ('dome_core.recambios_snapshots',                'sp_rls_dome_core_recambios_snapshots'),
    ('dome_iam.cache_invalidation_log',              'sp_rls_dome_iam_cache_invalidation_log'),
    ('engineering.dies_attachments',                 'sp_rls_engineering_dies_attachments'),
    ('maintenance.paveros_recambios_audit_log',      'sp_rls_maintenance_paveros_recambios_audit_log'),
    ('maintenance.spare_part_inventory_archive',     'sp_rls_maintenance_spare_part_inventory_archive'),
    ('maintenance.spare_part_movements_archive',     'sp_rls_maintenance_spare_part_movements_archive'),
    ('maintenance.spare_part_reorder_drafts_archive','sp_rls_maintenance_spare_part_reorder_drafts_archive'),
    ('production.triple_check_log',                  'sp_rls_production_triple_check_log');

DECLARE @tbl SYSNAME, @pol SYSNAME, @sql NVARCHAR(MAX), @created INT = 0, @skipped INT = 0;

DECLARE cur CURSOR LOCAL FAST_FORWARD FOR SELECT tbl, pol FROM @targets ORDER BY tbl;
OPEN cur;
FETCH NEXT FROM cur INTO @tbl, @pol;
WHILE @@FETCH_STATUS = 0
BEGIN
    IF OBJECT_ID(@tbl, 'U') IS NULL
    BEGIN
        DECLARE @m1 NVARCHAR(300) = CONCAT(N'rls_policies_gate2: la tabla ', @tbl, N' no existe.');
        THROW 60500, @m1, 1;
    END

    IF EXISTS (SELECT 1 FROM sys.security_predicates sp WHERE sp.target_object_id = OBJECT_ID(@tbl))
    BEGIN
        PRINT CONCAT('SKIP (ya protegida): ', @tbl);
        SET @skipped += 1;
    END
    ELSE
    BEGIN
        SET @sql = CONCAT(N'CREATE SECURITY POLICY dbo.', QUOTENAME(@pol),
                          N' ADD FILTER PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON ',
                          @tbl, N' WITH (STATE = ON);');
        EXEC (@sql);
        PRINT CONCAT('CREATED: dbo.', @pol, ' -> ', @tbl);
        SET @created += 1;
    END

    FETCH NEXT FROM cur INTO @tbl, @pol;
END
CLOSE cur;
DEALLOCATE cur;

PRINT CONCAT('Politicas creadas: ', @created, ' | ya existentes: ', @skipped);

-- ================================ VERIFICACION: INV-RLS-100 (criterio Gate 2)
DECLARE @violations INT = (
    SELECT COUNT(*)
    FROM sys.tables t
    JOIN sys.schemas s ON s.schema_id = t.schema_id
    JOIN sys.columns c ON c.object_id = t.object_id AND c.name = 'company_id'
    WHERE t.temporal_type <> 1
      AND t.name NOT LIKE 'zt_%'
      AND t.name NOT LIKE 'v\_%' ESCAPE '\'
      AND t.create_date >= CONVERT(datetime2, '2026-05-24', 121)
      AND s.name NOT IN ('sys','INFORMATION_SCHEMA','master','box00_adn')
      AND NOT EXISTS (SELECT 1 FROM sys.security_predicates sp WHERE sp.target_object_id = t.object_id));

IF @violations <> 0
BEGIN
    DECLARE @m2 NVARCHAR(300) = CONCAT(N'INV-RLS-100 sigue con ', @violations, N' violaciones tras la remediacion.');
    THROW 60501, @m2, 1;
END
PRINT 'PASS: INV-RLS-100 = 0 violaciones (RLS audit 0 rows — criterio Gate 2 CUMPLIDO)';
GO
