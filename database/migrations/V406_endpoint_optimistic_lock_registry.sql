/*
================================================================================
  PaverOS - Migracion V406 - Registry endpoints protegidos por optimistic locking
================================================================================
  Numero:      V406
  Nombre:      endpoint_optimistic_lock_registry
  Fecha:       2026-05-22
  Autores:     Opus + Sonnet (sesion ADR-014 cobertura endpoints)
  ADR:         ADR-014 (concurrency_token TRIGGER pattern) +
               ADR-010 R1 (optimistic locking PaverOS)

  Proposito:
    INV-CONCURRENCY-COVERAGE (V402) valida que la COLUMNA existe en BD.
    NO valida que los ENDPOINTS backend que UPDATE esas tablas invoquen
    validate_if_match_for. Sin enforcement en endpoints, BD perfecta pero
    aplicacion deja LAST WRITE WINS.

  Este registry establece el catalogo de endpoints PUT/PATCH/DELETE que estan
  protegidos con validate_if_match_for. Sirve como:
    - Audit trail explicito (que esta protegido y desde cuando)
    - Base para futura INV-ENDPOINT-COVERAGE (escaner CI compara registry
      vs grep en codigo backend)
    - Documentacion auto-mantenida

  Total endpoints en V406 inicial: 24 (esta sesion 2026-05-22).
================================================================================
*/

SET XACT_ABORT ON;
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

PRINT '==> V406 inicio - endpoint_optimistic_lock_registry';
GO

-- ════════════════════════════════════════════════════════════════════════
-- 1. Tabla registry
-- ════════════════════════════════════════════════════════════════════════
IF OBJECT_ID('dbo.optimistic_locking_endpoints_registry','U') IS NOT NULL
BEGIN
    PRINT '   [SKIP] dbo.optimistic_locking_endpoints_registry ya existe';
END
ELSE
BEGIN
    CREATE TABLE dbo.optimistic_locking_endpoints_registry (
        id              UNIQUEIDENTIFIER NOT NULL DEFAULT NEWID(),
        schema_name     SYSNAME      NOT NULL,
        table_name      SYSNAME      NOT NULL,
        http_method     VARCHAR(10)  NOT NULL CHECK (http_method IN ('PUT','PATCH','DELETE')),
        endpoint_path   VARCHAR(300) NOT NULL,
        source_file     VARCHAR(300) NOT NULL,
        source_function VARCHAR(150) NOT NULL,
        registered_at   DATETIME2(3) NOT NULL DEFAULT SYSDATETIME(),
        notes           NVARCHAR(500) NULL,
        CONSTRAINT PK_optimistic_locking_endpoints_registry PRIMARY KEY (id),
        CONSTRAINT UX_optimistic_locking_endpoint UNIQUE (http_method, endpoint_path)
    );
    PRINT '   [OK] CREATE TABLE dbo.optimistic_locking_endpoints_registry';

    EXEC sys.sp_addextendedproperty
        @name = N'MS_Description',
        @value = N'Registry de endpoints backend (PUT/PATCH/DELETE) que invocan validate_if_match_for() y por tanto cumplen ADR-014. Permite auditar cobertura aplicacion vs catalogo de tablas en dbo.optimistic_locking_required_tables.',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'optimistic_locking_endpoints_registry';

    EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'PK',                                                    @level0type=N'SCHEMA', @level0name=N'dbo', @level1type=N'TABLE', @level1name=N'optimistic_locking_endpoints_registry', @level2type=N'COLUMN', @level2name=N'id';
    EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Schema BD de la tabla protegida',                       @level0type=N'SCHEMA', @level0name=N'dbo', @level1type=N'TABLE', @level1name=N'optimistic_locking_endpoints_registry', @level2type=N'COLUMN', @level2name=N'schema_name';
    EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Nombre tabla protegida',                                @level0type=N'SCHEMA', @level0name=N'dbo', @level1type=N'TABLE', @level1name=N'optimistic_locking_endpoints_registry', @level2type=N'COLUMN', @level2name=N'table_name';
    EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'HTTP method PUT|PATCH|DELETE',                          @level0type=N'SCHEMA', @level0name=N'dbo', @level1type=N'TABLE', @level1name=N'optimistic_locking_endpoints_registry', @level2type=N'COLUMN', @level2name=N'http_method';
    EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Ruta endpoint API (ej /api/v1/work-orders/{wo_id})',    @level0type=N'SCHEMA', @level0name=N'dbo', @level1type=N'TABLE', @level1name=N'optimistic_locking_endpoints_registry', @level2type=N'COLUMN', @level2name=N'endpoint_path';
    EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Path archivo backend (relativo a app/api/routes/)',     @level0type=N'SCHEMA', @level0name=N'dbo', @level1type=N'TABLE', @level1name=N'optimistic_locking_endpoints_registry', @level2type=N'COLUMN', @level2name=N'source_file';
    EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Nombre funcion Python que implementa el endpoint',     @level0type=N'SCHEMA', @level0name=N'dbo', @level1type=N'TABLE', @level1name=N'optimistic_locking_endpoints_registry', @level2type=N'COLUMN', @level2name=N'source_function';
    EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Fecha registro (auditoria)',                           @level0type=N'SCHEMA', @level0name=N'dbo', @level1type=N'TABLE', @level1name=N'optimistic_locking_endpoints_registry', @level2type=N'COLUMN', @level2name=N'registered_at';
    EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Notas (ej. razon especial, scope de proteccion)',      @level0type=N'SCHEMA', @level0name=N'dbo', @level1type=N'TABLE', @level1name=N'optimistic_locking_endpoints_registry', @level2type=N'COLUMN', @level2name=N'notes';

    PRINT '   [OK] MS_Description aplicado a 9 elementos';
END
GO

-- ════════════════════════════════════════════════════════════════════════
-- 2. Poblado inicial con endpoints protegidos en sesion 2026-05-22
-- ════════════════════════════════════════════════════════════════════════
IF NOT EXISTS (SELECT 1 FROM dbo.optimistic_locking_endpoints_registry)
BEGIN
    INSERT INTO dbo.optimistic_locking_endpoints_registry
        (schema_name, table_name, http_method, endpoint_path, source_file, source_function, notes)
    VALUES
        -- Sesion 2026-05-21 (precedente, registrado retroactivamente)
        ('maintenance', 'work_orders',            'PUT', '/api/v1/work-orders/{wo_id}',                            'work_orders.py',         'update_work_order',           N'Aplicado 2026-05-21'),
        ('engineering', 'dies',                   'PUT', '/api/v1/dies/{die_id}',                                  'dies.py',                'update_die',                  N'Aplicado 2026-05-21'),
        ('engineering', 'product_versions',       'PUT', '/api/v1/product-versions/{version_id}',                  'product_versions.py',    'update_product_version',      N'Aplicado 2026-05-21'),
        ('maintenance', 'maintenance_schedules',  'PUT', '/api/v1/gmao/schedules/{schedule_id}',                   'gmao.py',                'update_schedule',             N'Aplicado 2026-05-21'),
        ('rrhh',        'empleados',              'PUT', '/api/v1/rrhh/empleados/{id}',                            'rrhh_empleados.py',      'update_employee',             N'Aplicado 2026-05-21'),

        -- Sesion 2026-05-22 commercial v2 + legacy (cost_estimates)
        ('commercial',  'cost_estimates',         'PUT', '/api/v1/commercial/v2/cost-estimates/{estimate_id}',         'commercial_v2.py',      'update_cost_estimate_v1',  N'Sesion 2026-05-22'),
        ('commercial',  'cost_estimates',         'PUT', '/api/v1/commercial/v2/cost-estimates/{estimate_id}/approve', 'commercial_v2.py',      'approve_cost_estimate_v1', N'Sesion 2026-05-22'),
        ('commercial',  'cost_estimates',         'PUT', '/api/v1/commercial/v2/cost-estimates/{estimate_id}/close',   'commercial_v2.py',      'close_cost_estimate_v1',   N'Sesion 2026-05-22'),
        ('commercial',  'cost_estimates',         'PUT', '/api/v1/commercial/cost-estimates/{estimate_id}',         'commercial_legacy.py',  'update_cost_estimate',       N'Sesion 2026-05-22 (legacy)'),
        ('commercial',  'cost_estimates',         'PUT', '/api/v1/commercial/cost-estimates/{estimate_id}/approve', 'commercial_legacy.py',  'approve_cost_estimate',      N'Sesion 2026-05-22 (legacy)'),
        ('commercial',  'cost_estimates',         'PUT', '/api/v1/commercial/cost-estimates/{estimate_id}/close',   'commercial_legacy.py',  'close_cost_estimate',        N'Sesion 2026-05-22 (legacy)'),

        -- Sesion 2026-05-22 staff/staff_assignments
        ('box00_adn',   'staff',                  'PUT', '/api/v1/users/staff/{staff_id}',                         'users.py',              'update_staff',                N'Sesion 2026-05-22'),
        ('box00_adn',   'staff',                  'PUT', '/api/v1/users/staff/{staff_id}/deactivate',              'users.py',              'deactivate_staff',            N'Sesion 2026-05-22'),
        ('box00_adn',   'staff',                  'PUT', '/api/v1/users/staff/{staff_id}/activate',                'users.py',              'activate_staff',              N'Sesion 2026-05-22'),
        ('box00_adn',   'staff',                  'PUT', '/api/v1/users/staff/{staff_id}/roles',                   'users.py',              'assign_role',                 N'Sesion 2026-05-22'),
        ('box00_adn',   'staff',                  'PUT', '/api/v1/staff/{staff_id}/data-retention',                'staff_management.py',   'update_retention',            N'Sesion 2026-05-22'),
        ('box00_adn',   'staff',                  'PUT', '/api/v1/rrhh/staff/{staff_id}/salary-group',             'rrhh.py',               'assign_staff_salary_group',   N'Sesion 2026-05-22'),
        ('box00_adn',   'staff',                  'PUT', '/api/v1/convenio/staff/{staff_id}/salary-group',         'convenio.py',           'assign_salary_group',         N'Sesion 2026-05-22'),
        ('box00_adn',   'staff_assignments',      'PUT', '/api/v1/rrhh/assignments/{assignment_id}/end',           'rrhh_assignments.py',   'end_staff_assignment',        N'Sesion 2026-05-22'),
        ('box00_adn',   'staff_assignments',      'PUT', '/api/v1/rrhh/assignments/{assignment_id}/deactivate',    'rrhh_assignments.py',   'deactivate_staff_assignment', N'Sesion 2026-05-22'),

        -- Sesion 2026-05-22 endpoints V399 GAP tables nuevos
        ('maintenance', 'work_order_spare_parts',     'PUT',    '/api/v1/work-orders/spare-parts/{id}',        'work_orders.py',  'update_work_order_spare_part',   N'Sesion 2026-05-22 V399'),
        ('maintenance', 'work_order_spare_parts',     'DELETE', '/api/v1/work-orders/spare-parts/{id}',        'work_orders.py',  'delete_work_order_spare_part',   N'Sesion 2026-05-22 V399'),
        ('maintenance', 'work_order_cost_summary',    'PUT',    '/api/v1/work-orders/{wo_id}/cost-summary',    'work_orders.py',  'update_work_order_cost_summary', N'Sesion 2026-05-22 V399'),
        ('maintenance', 'component_regrind_log',      'PUT',    '/api/v1/component-regrinds/{id}',             'components.py',   'update_component_regrind',       N'Sesion 2026-05-22 V399'),
        ('maintenance', 'component_regrind_log',      'DELETE', '/api/v1/component-regrinds/{id}',             'components.py',   'delete_component_regrind',       N'Sesion 2026-05-22 V399'),
        ('engineering', 'component_treatment_log',    'PUT',    '/api/v1/component-treatments/{id}',           'engineering.py',  'update_component_treatment',     N'Sesion 2026-05-22 V399'),
        ('engineering', 'component_treatment_log',    'DELETE', '/api/v1/component-treatments/{id}',           'engineering.py',  'delete_component_treatment',     N'Sesion 2026-05-22 V399');

    PRINT '   [OK] 27 endpoints registrados en sesion 2026-05-22';
END
ELSE
    PRINT '   [SKIP] Registry ya poblado';
GO

-- ════════════════════════════════════════════════════════════════════════
-- 3. Vista derivada: cobertura por tabla
-- ════════════════════════════════════════════════════════════════════════
IF OBJECT_ID('analytics.v_optimistic_lock_endpoint_coverage','V') IS NOT NULL
    DROP VIEW analytics.v_optimistic_lock_endpoint_coverage;
GO

CREATE VIEW analytics.v_optimistic_lock_endpoint_coverage AS
SELECT
    r.schema_name,
    r.table_name,
    r.column_name,
    r.lock_type,
    (SELECT COUNT(*) FROM dbo.optimistic_locking_endpoints_registry e
     WHERE e.schema_name = r.schema_name AND e.table_name = r.table_name) AS endpoints_protected,
    CASE
        WHEN (SELECT COUNT(*) FROM dbo.optimistic_locking_endpoints_registry e
              WHERE e.schema_name = r.schema_name AND e.table_name = r.table_name) >= 1
        THEN 'COVERED'
        ELSE 'GAP'
    END AS coverage_status
FROM dbo.optimistic_locking_required_tables r;
GO

PRINT '   [OK] CREATE VIEW analytics.v_optimistic_lock_endpoint_coverage';
GO

EXEC sys.sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Cobertura endpoint optimistic locking. Para cada tabla critica catalogada en optimistic_locking_required_tables, cuenta endpoints registrados en optimistic_locking_endpoints_registry. coverage_status=GAP si tabla sin endpoint protegido.',
    @level0type = N'SCHEMA', @level0name = N'analytics',
    @level1type = N'VIEW',   @level1name = N'v_optimistic_lock_endpoint_coverage';
GO

-- ════════════════════════════════════════════════════════════════════════
-- 4. Reporte estado tras V406
-- ════════════════════════════════════════════════════════════════════════
PRINT '';
PRINT '==> Cobertura optimistic locking endpoints:';
SELECT * FROM analytics.v_optimistic_lock_endpoint_coverage ORDER BY coverage_status, schema_name, table_name;
GO

-- ════════════════════════════════════════════════════════════════════════
-- 5. Migration history
-- ════════════════════════════════════════════════════════════════════════
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE script_name LIKE 'V406%')
BEGIN
    INSERT INTO dbo.migration_history
        (version, script_name, applied_by, applied_at, success, checksum)
    VALUES
        ('406',
         'V406_endpoint_optimistic_lock_registry.sql',
         SYSTEM_USER,
         SYSDATETIME(),
         1,
         CONVERT(VARCHAR(64), HASHBYTES('SHA2_256', 'V406_2026-05-22'), 2));
    PRINT '   [OK] Registrada en migration_history';
END
GO

PRINT '';
PRINT '==> V406 COMPLETADA';
GO
