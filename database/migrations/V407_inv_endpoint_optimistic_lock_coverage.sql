/*
================================================================================
  PaverOS - Migracion V407 - INV-ENDPOINT-OPTIMISTIC-LOCK-COVERAGE
================================================================================
  Numero:      V407
  Nombre:      inv_endpoint_optimistic_lock_coverage
  Fecha:       2026-05-22
  Autores:     Opus + Concilio (sesion BD perfecta continuacion)
  ADR:         ADR-014 (concurrency_token TRIGGER pattern) +
               ADR-010 R1 (optimistic locking PaverOS)

  Proposito:
    Cerrar el circulo aplicacion-BD. INV-CONCURRENCY-COVERAGE (V402) valida
    columna en tabla. V406 anadio registry de endpoints protegidos
    (auto-poblado por backend startup mediante optimistic_locking_scanner.py).
    V407 valida COBERTURA: cada tabla critica catalogada en
    dbo.optimistic_locking_required_tables DEBE tener al menos 1 endpoint
    en optimistic_locking_endpoints_registry.

  Tablas excluidas (whitelisted):
    Algunas tablas son updateables solo desde backend interno (no exponen
    UPDATE/PATCH/DELETE al cliente). Para esas, registrar en whitelist
    para evitar falsos positivos. Mantener whitelist explicita.

  Diseno:
    1. dbo.optimistic_locking_internal_only_tables: whitelist de tablas que
       NO necesitan endpoint cliente (UPDATE interno desde otros flows).
    2. dbo.sp_inv_endpoint_optimistic_lock_coverage: SP que cuenta violations
       (tablas con columna OK pero sin endpoint registrado, no en whitelist).
    3. INSERT en business_invariants con severity=CRITICAL.
================================================================================
*/

SET XACT_ABORT ON;
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

PRINT '==> V407 inicio - INV-ENDPOINT-OPTIMISTIC-LOCK-COVERAGE';
GO

-- ════════════════════════════════════════════════════════════════════════
-- 1. Tabla whitelist internal-only
-- ════════════════════════════════════════════════════════════════════════
IF OBJECT_ID('dbo.optimistic_locking_internal_only_tables', 'U') IS NOT NULL
    PRINT '   [SKIP] dbo.optimistic_locking_internal_only_tables ya existe';
ELSE
BEGIN
    CREATE TABLE dbo.optimistic_locking_internal_only_tables (
        id              UNIQUEIDENTIFIER NOT NULL DEFAULT NEWID(),
        schema_name     SYSNAME NOT NULL,
        table_name      SYSNAME NOT NULL,
        reason          NVARCHAR(500) NOT NULL,
        registered_at   DATETIME2(3) NOT NULL DEFAULT SYSDATETIME(),
        CONSTRAINT PK_optimistic_locking_internal_only_tables PRIMARY KEY (id),
        CONSTRAINT UX_optimistic_locking_internal_tbl UNIQUE (schema_name, table_name)
    );
    PRINT '   [OK] CREATE TABLE dbo.optimistic_locking_internal_only_tables';

    EXEC sys.sp_addextendedproperty
        @name = N'MS_Description',
        @value = N'Whitelist de tablas con optimistic locking que NO requieren endpoint cliente (UPDATE solo desde flows backend internos). INV-ENDPOINT-OPTIMISTIC-LOCK-COVERAGE excluye estas de la verificacion. Mantenido manualmente por Director/Opus.',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'optimistic_locking_internal_only_tables';

    EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'PK',                                                       @level0type=N'SCHEMA', @level0name=N'dbo', @level1type=N'TABLE', @level1name=N'optimistic_locking_internal_only_tables', @level2type=N'COLUMN', @level2name=N'id';
    EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Schema BD tabla',                                          @level0type=N'SCHEMA', @level0name=N'dbo', @level1type=N'TABLE', @level1name=N'optimistic_locking_internal_only_tables', @level2type=N'COLUMN', @level2name=N'schema_name';
    EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Nombre tabla',                                              @level0type=N'SCHEMA', @level0name=N'dbo', @level1type=N'TABLE', @level1name=N'optimistic_locking_internal_only_tables', @level2type=N'COLUMN', @level2name=N'table_name';
    EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Razon por la cual no expone endpoint cliente (ej: UPDATE solo desde reorder interno)', @level0type=N'SCHEMA', @level0name=N'dbo', @level1type=N'TABLE', @level1name=N'optimistic_locking_internal_only_tables', @level2type=N'COLUMN', @level2name=N'reason';
    EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Fecha registro',                                            @level0type=N'SCHEMA', @level0name=N'dbo', @level1type=N'TABLE', @level1name=N'optimistic_locking_internal_only_tables', @level2type=N'COLUMN', @level2name=N'registered_at';

    PRINT '   [OK] MS_Description aplicado a 5 elementos';
END
GO

-- ════════════════════════════════════════════════════════════════════════
-- 2. Whitelist inicial: stock_reservations + consumable_batches + tool_instances
--    Estas 3 tablas aparecen en V406 view como GAP pero son intencionales.
-- ════════════════════════════════════════════════════════════════════════
IF NOT EXISTS (SELECT 1 FROM dbo.optimistic_locking_internal_only_tables)
BEGIN
    INSERT INTO dbo.optimistic_locking_internal_only_tables (schema_name, table_name, reason)
    VALUES
        ('maintenance', 'stock_reservations',
            N'UPDATE solo desde work_orders.py:866 flow interno (reserva/liberacion automatica al cerrar OT). No editable directamente desde cliente.'),
        ('master',      'consumable_batches',
            N'Read-only desde frontend (paveros/consumable_batches.py expone solo LIST + GET-by-id). Mutaciones via flows admin batch.'),
        ('master',      'tool_instances',
            N'Read-only desde frontend (paveros/tools_inventory.py expone solo LIST + GET-by-id). Mutaciones via flows admin batch.');

    PRINT '   [OK] Whitelist poblada (3 tablas internas)';
END
ELSE
    PRINT '   [SKIP] Whitelist ya poblada';
GO

-- ════════════════════════════════════════════════════════════════════════
-- 3. SP verificacion INV-ENDPOINT-OPTIMISTIC-LOCK-COVERAGE
-- ════════════════════════════════════════════════════════════════════════
IF OBJECT_ID('dbo.sp_inv_endpoint_optimistic_lock_coverage','P') IS NOT NULL
    DROP PROCEDURE dbo.sp_inv_endpoint_optimistic_lock_coverage;
GO

CREATE PROCEDURE dbo.sp_inv_endpoint_optimistic_lock_coverage
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @violations_count INT = 0;
    DECLARE @expected_count   INT = 0;

    -- Tablas que requieren endpoint = required - whitelisted
    WITH required_with_endpoint AS (
        SELECT r.schema_name, r.table_name
        FROM dbo.optimistic_locking_required_tables r
        WHERE NOT EXISTS (
            SELECT 1 FROM dbo.optimistic_locking_internal_only_tables w
            WHERE w.schema_name = r.schema_name AND w.table_name = r.table_name
        )
    )
    SELECT @expected_count = COUNT(*) FROM required_with_endpoint;

    -- Violations: tablas required (no whitelisted) sin endpoint registrado
    WITH required_with_endpoint AS (
        SELECT r.schema_name, r.table_name
        FROM dbo.optimistic_locking_required_tables r
        WHERE NOT EXISTS (
            SELECT 1 FROM dbo.optimistic_locking_internal_only_tables w
            WHERE w.schema_name = r.schema_name AND w.table_name = r.table_name
        )
    )
    SELECT @violations_count = COUNT(*)
    FROM required_with_endpoint req
    WHERE NOT EXISTS (
        SELECT 1 FROM dbo.optimistic_locking_endpoints_registry e
        WHERE e.schema_name = req.schema_name AND e.table_name = req.table_name
    );

    SELECT
        CAST(@violations_count AS INT) AS violations_count,
        CAST(@expected_count   AS INT) AS expected_count,
        CAST(NULL AS NVARCHAR(MAX))     AS details;

    -- Detalle violaciones (informativo)
    IF @violations_count > 0
    BEGIN
        WITH required_with_endpoint AS (
            SELECT r.schema_name, r.table_name
            FROM dbo.optimistic_locking_required_tables r
            WHERE NOT EXISTS (
                SELECT 1 FROM dbo.optimistic_locking_internal_only_tables w
                WHERE w.schema_name = r.schema_name AND w.table_name = r.table_name
            )
        )
        SELECT
            req.schema_name + '.' + req.table_name AS missing_table,
            'NO ENDPOINT REGISTERED' AS issue,
            'Anadir endpoint PUT/PATCH/DELETE con validate_if_match_for, o registrar tabla en optimistic_locking_internal_only_tables' AS remediation
        FROM required_with_endpoint req
        WHERE NOT EXISTS (
            SELECT 1 FROM dbo.optimistic_locking_endpoints_registry e
            WHERE e.schema_name = req.schema_name AND e.table_name = req.table_name
        );
    END
END;
GO

PRINT '   [OK] CREATE PROCEDURE dbo.sp_inv_endpoint_optimistic_lock_coverage';
GO

-- Test SP
PRINT '';
PRINT '==> Test sp_inv_endpoint_optimistic_lock_coverage:';
EXEC dbo.sp_inv_endpoint_optimistic_lock_coverage;
GO

-- ════════════════════════════════════════════════════════════════════════
-- 4. Registrar INV en business_invariants
-- ════════════════════════════════════════════════════════════════════════
-- NOTA: business_invariants.code es VARCHAR(20). Usar code corto INV-EP-OL-COV.
-- Schema real columnas: code, name, description, category, ers_section,
--   biblia_reference, enforcement_mechanism, verification_query,
--   violation_severity, is_active, created_at.
--
-- verification_query DEBE ser scalar query (SELECT COUNT(*) ...) NO `EXEC sp...`.
-- El wrapper sp_check_all_invariants V351 envuelve en `SET @c = (...)` y EXEC
-- no es valido en ese contexto. El SP sp_inv_endpoint_optimistic_lock_coverage
-- existe para diagnostico manual (devuelve detalle violaciones), pero el INV
-- usa scalar inline.
IF EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-EP-OL-COV')
    PRINT '   [SKIP] INV-EP-OL-COV ya registrado';
ELSE
BEGIN
    INSERT INTO dbo.business_invariants
        (code, name, description, category, enforcement_mechanism, verification_query, violation_severity, is_active, created_at)
    VALUES (
        'INV-EP-OL-COV',
        'Endpoint coverage optimistic locking',
        'Toda tabla en optimistic_locking_required_tables (excluida whitelist) DEBE tener al menos 1 endpoint en optimistic_locking_endpoints_registry. Cierra circulo aplicacion-BD ADR-014.',
        'compliance',
        'scalar_query',
        N'SELECT COUNT(*) FROM dbo.optimistic_locking_required_tables r WHERE NOT EXISTS (SELECT 1 FROM dbo.optimistic_locking_internal_only_tables w WHERE w.schema_name = r.schema_name AND w.table_name = r.table_name) AND NOT EXISTS (SELECT 1 FROM dbo.optimistic_locking_endpoints_registry e WHERE e.schema_name = r.schema_name AND e.table_name = r.table_name)',
        'CRITICAL',
        1,
        SYSDATETIME()
    );
    PRINT '   [OK] INV-EP-OL-COV registrado en business_invariants';
END
GO

-- ════════════════════════════════════════════════════════════════════════
-- 5. Migration history
-- ════════════════════════════════════════════════════════════════════════
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE script_name LIKE 'V407%')
BEGIN
    INSERT INTO dbo.migration_history (version, script_name, applied_by, applied_at, success, checksum)
    VALUES ('407', 'V407_inv_endpoint_optimistic_lock_coverage.sql', SYSTEM_USER, SYSDATETIME(), 1,
            CONVERT(VARCHAR(64), HASHBYTES('SHA2_256', 'V407_2026-05-22'), 2));
    PRINT '   [OK] Registrada en migration_history';
END
GO

PRINT '';
PRINT '==> V407 COMPLETADA';
GO
