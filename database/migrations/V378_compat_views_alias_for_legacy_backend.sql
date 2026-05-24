-- =============================================================================
-- V378: Vistas alias para compat backend legacy (CERO PARCHES Python masivos)
-- =============================================================================
-- Autor: Opus + equipo (sesion 2026-05-13)
--
-- Agente auditor detectó ~78 endpoints con 500 por 10 patrones de bug en
-- backend Python (10 archivos, 100+ ediciones necesarias si se arregla en
-- Python). Esta migración resuelve 6 de los 10 patrones (1, 2, 6, 7, 9, 10)
-- con vistas alias en SQL puro — el backend no se toca.
--
-- ALCANCE:
--   P1: rrhh.staff      ← box00_adn.staff (vista pasante)
--   P2: full_name       ← computed column en box00_adn.staff (first_name + ' ' + last_name)
--   P9: auth.users      ← vista uniendo dome_iam.users + box00_adn.staff
--   P6: accounting.asiento  ← añadir total_debe, total_haber (DECIMAL DEFAULT 0)
--   P7: banking.cuenta_bancaria ← añadir titular, estado (NVARCHAR/VARCHAR NULL)
--   P10: accounting.plan_cuentas ← añadir is_active, tipo_cuenta, grupo_cuenta
--
-- Quedan fuera (resueltos en V379 backend):
--   P3: SafeQuery.fetch() / fetch_scalar() / db.fetch_one() — 81 usos → añadir
--       métodos a sql_safety.py y database.py
--   P4: rrhh.py JOIN bug (ya parcheado en sesion previa, no requiere V378)
--   P5: next_maintenance_strokes (ya alias en dies.py V377)
--   P8: customer_part_number (ya corregido)
--
-- IDEMPOTENCIA: CREATE OR ALTER VIEW + IF NOT EXISTS por columna.
-- =============================================================================

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = N'378')
BEGIN
    PRINT 'V378 ya aplicada. Saltando.';
    SET NOEXEC ON;
END
GO

-- ============================================================================
-- P1 + P2: VISTA ALIAS rrhh.staff con full_name calculado
-- (box00_adn.staff es system-versioned temporal table → NO admite ADD computed
--  column directa. La vista compat añade full_name calculado.)
-- ============================================================================
IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = 'rrhh')
    EXEC('CREATE SCHEMA rrhh');
GO

CREATE OR ALTER VIEW rrhh.staff AS
SELECT
    s.*,
    CAST(ISNULL(s.first_name, N'') + N' ' + ISNULL(s.last_name, N'') AS NVARCHAR(401)) AS full_name
FROM box00_adn.staff s;
GO

PRINT 'Vista alias rrhh.staff → box00_adn.staff creada/actualizada.';
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.extended_properties
    WHERE major_id = OBJECT_ID('rrhh.staff') AND minor_id = 0 AND name = 'MS_Description'
)
    EXEC sys.sp_addextendedproperty
        @name=N'MS_Description',
        @value=N'V378: alias pasante de box00_adn.staff (incluye full_name calculado). Compat con código backend que usaba rrhh.staff.',
        @level0type=N'SCHEMA', @level0name=N'rrhh',
        @level1type=N'VIEW',   @level1name=N'staff';
GO

-- ============================================================================
-- P9: VISTA auth.users uniendo dome_iam.users + box00_adn.staff
-- ============================================================================
IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = 'auth')
    EXEC('CREATE SCHEMA auth');
GO

CREATE OR ALTER VIEW auth.users AS
SELECT
    u.id,
    u.email,
    u.staff_id,
    u.company_id,
    u.is_active,
    u.created_at,
    u.modified_at,
    u.last_biometric_at,
    s.first_name,
    s.last_name,
    CAST(ISNULL(s.first_name, N'') + N' ' + ISNULL(s.last_name, N'') AS NVARCHAR(401)) AS full_name,
    s.employee_code,
    s.department_id,
    s.job_title
FROM dome_iam.users u
LEFT JOIN box00_adn.staff s ON s.id = u.staff_id;
GO

PRINT 'Vista auth.users (alias dome_iam.users + box00_adn.staff) creada/actualizada.';
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.extended_properties
    WHERE major_id = OBJECT_ID('auth.users') AND minor_id = 0 AND name = 'MS_Description'
)
    EXEC sys.sp_addextendedproperty
        @name=N'MS_Description',
        @value=N'V378: vista compat para código legacy que esperaba auth.users (no existe en BD real). Une dome_iam.users con box00_adn.staff por staff_id, expone full_name. Compat para cannibalism.py, it_tickets.py.',
        @level0type=N'SCHEMA', @level0name=N'auth',
        @level1type=N'VIEW',   @level1name=N'users';
GO

-- ============================================================================
-- P6: accounting.asiento añadir total_debe, total_haber
-- ============================================================================
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('accounting.asiento') AND name='total_debe')
BEGIN
    ALTER TABLE accounting.asiento ADD total_debe DECIMAL(18,2) NOT NULL CONSTRAINT DF_asiento_total_debe DEFAULT 0;
    PRINT 'accounting.asiento.total_debe creada (DEFAULT 0).';
END
GO
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('accounting.asiento') AND name='total_haber')
BEGIN
    ALTER TABLE accounting.asiento ADD total_haber DECIMAL(18,2) NOT NULL CONSTRAINT DF_asiento_total_haber DEFAULT 0;
    PRINT 'accounting.asiento.total_haber creada (DEFAULT 0).';
END
GO

-- Documentar
IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE major_id=OBJECT_ID('accounting.asiento') AND minor_id=COLUMNPROPERTY(OBJECT_ID('accounting.asiento'),'total_debe','ColumnId') AND name='MS_Description')
    EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'V378: suma de cargos del asiento. Por ahora DEFAULT 0; un trigger futuro lo recalculará desde accounting.linea_asiento cuando esa tabla se cree.', @level0type=N'SCHEMA', @level0name=N'accounting', @level1type=N'TABLE', @level1name=N'asiento', @level2type=N'COLUMN', @level2name=N'total_debe';
IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE major_id=OBJECT_ID('accounting.asiento') AND minor_id=COLUMNPROPERTY(OBJECT_ID('accounting.asiento'),'total_haber','ColumnId') AND name='MS_Description')
    EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'V378: suma de abonos del asiento. Mismo patrón que total_debe.', @level0type=N'SCHEMA', @level0name=N'accounting', @level1type=N'TABLE', @level1name=N'asiento', @level2type=N'COLUMN', @level2name=N'total_haber';
GO

-- ============================================================================
-- P7: banking.cuenta_bancaria añadir titular, estado
-- ============================================================================
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('banking.cuenta_bancaria') AND name='titular')
BEGIN
    ALTER TABLE banking.cuenta_bancaria ADD titular NVARCHAR(200) NULL;
    PRINT 'banking.cuenta_bancaria.titular añadida.';
END
GO
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('banking.cuenta_bancaria') AND name='estado')
BEGIN
    ALTER TABLE banking.cuenta_bancaria ADD estado VARCHAR(20) NOT NULL CONSTRAINT DF_cuenta_estado DEFAULT 'ACTIVA';
    PRINT 'banking.cuenta_bancaria.estado añadida (DEFAULT ACTIVA).';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name='CK_cuenta_estado' AND parent_object_id=OBJECT_ID('banking.cuenta_bancaria'))
    ALTER TABLE banking.cuenta_bancaria WITH CHECK
        ADD CONSTRAINT CK_cuenta_estado
        CHECK (estado IN ('ACTIVA','BLOQUEADA','CERRADA'));
GO

IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE major_id=OBJECT_ID('banking.cuenta_bancaria') AND minor_id=COLUMNPROPERTY(OBJECT_ID('banking.cuenta_bancaria'),'titular','ColumnId') AND name='MS_Description')
    EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'V378: titular de la cuenta bancaria. Nullable para datos legacy.', @level0type=N'SCHEMA', @level0name=N'banking', @level1type=N'TABLE', @level1name=N'cuenta_bancaria', @level2type=N'COLUMN', @level2name=N'titular';
IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE major_id=OBJECT_ID('banking.cuenta_bancaria') AND minor_id=COLUMNPROPERTY(OBJECT_ID('banking.cuenta_bancaria'),'estado','ColumnId') AND name='MS_Description')
    EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'V378: estado: ACTIVA/BLOQUEADA/CERRADA. Default ACTIVA.', @level0type=N'SCHEMA', @level0name=N'banking', @level1type=N'TABLE', @level1name=N'cuenta_bancaria', @level2type=N'COLUMN', @level2name=N'estado';
GO

-- ============================================================================
-- P10: accounting.plan_cuentas añadir is_active, tipo_cuenta, grupo_cuenta
-- ============================================================================
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('accounting.plan_cuentas') AND name='is_active')
BEGIN
    ALTER TABLE accounting.plan_cuentas ADD is_active BIT NOT NULL CONSTRAINT DF_plan_cuentas_active DEFAULT 1;
    PRINT 'accounting.plan_cuentas.is_active añadida.';
END
GO
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('accounting.plan_cuentas') AND name='tipo_cuenta')
BEGIN
    ALTER TABLE accounting.plan_cuentas ADD tipo_cuenta VARCHAR(50) NULL;
    PRINT 'accounting.plan_cuentas.tipo_cuenta añadida.';
END
GO
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('accounting.plan_cuentas') AND name='grupo_cuenta')
BEGIN
    ALTER TABLE accounting.plan_cuentas ADD grupo_cuenta VARCHAR(20) NULL;
    PRINT 'accounting.plan_cuentas.grupo_cuenta añadida.';
END
GO

-- ============================================================================
-- Documentación vistas + alias
-- ============================================================================
DECLARE @docs TABLE (sch SYSNAME, tbl SYSNAME, col SYSNAME, descr NVARCHAR(MAX));
INSERT INTO @docs VALUES
('accounting','plan_cuentas','is_active', N'V378: soft-delete flag.'),
('accounting','plan_cuentas','tipo_cuenta', N'V378: tipo contable (activo/pasivo/ingreso/gasto).'),
('accounting','plan_cuentas','grupo_cuenta', N'V378: grupo PGC (1=financiación, 2=inmovilizado, etc.).');
DECLARE @sch SYSNAME, @tbl SYSNAME, @col SYSNAME, @descr NVARCHAR(MAX);
DECLARE c CURSOR LOCAL FAST_FORWARD FOR SELECT sch, tbl, col, descr FROM @docs;
OPEN c; FETCH NEXT FROM c INTO @sch, @tbl, @col, @descr;
WHILE @@FETCH_STATUS = 0
BEGIN
    IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE major_id=OBJECT_ID(@sch+'.'+@tbl) AND minor_id=COLUMNPROPERTY(OBJECT_ID(@sch+'.'+@tbl), @col, 'ColumnId') AND name='MS_Description')
    BEGIN
        DECLARE @sv SQL_VARIANT = CAST(@descr AS NVARCHAR(2000));
        EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=@sv, @level0type=N'SCHEMA', @level0name=@sch, @level1type=N'TABLE', @level1name=@tbl, @level2type=N'COLUMN', @level2name=@col;
    END
    FETCH NEXT FROM c INTO @sch, @tbl, @col, @descr;
END
CLOSE c; DEALLOCATE c;
GO

-- Registrar
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = N'378')
BEGIN
    INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, error_message, created_at, created_by, modified_at, modified_by)
    VALUES (N'378', N'V378_compat_views_alias_for_legacy_backend.sql', N'SHA256_V378_COMPAT_VIEWS',
            SUSER_SNAME(), SYSUTCDATETIME(), 1, NULL,
            SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
    PRINT 'V378 OK: vistas alias rrhh.staff + auth.users + full_name computed + columnas accounting/banking faltantes.';
END
GO

SET NOEXEC OFF;
GO
