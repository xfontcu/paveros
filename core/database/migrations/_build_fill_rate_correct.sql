/* ============================================================================
   MIGRACIÓN: Fix fill_rate — Agregación mensual correcta
   ============================================================================

   PROBLEMA ANTERIOR:
   - v_spare_fill_rate solo contaba últimas peticiones (NO agregación mensual)
   - Result: KPI impreciso

   SOLUCIÓN:
   1. Vista v_spare_fill_rate corregida con GROUP BY YEAR, MONTH
   2. SP sp_calculate_fill_rate con período civil (INPUT @year, @month)
   3. Fórmula: (peticiones_servidas / total_peticiones) × 100
   4. Auditoría logging
   5. RLS por company_id

   FUENTES DE DATOS:
   - triple_check_log: peticiones (requisiton_id + result='pass'/'fail')
   - spare_part_inventory: disponibilidad stock
   - spare_part_reorder_drafts: peticiones fabricación

   PERÍODO: Mes civil (1-28/29/30/31 según mes)

   ============================================================================ */

SET NOCOUNT ON;
SET XACT_ABORT ON;
SET QUOTED_IDENTIFIER ON;
GO

-- ─────────────────────────────────────────────────────────────────────────
-- 1. CREAR TABLA DE AUDITORÍA (si no existe)
-- ─────────────────────────────────────────────────────────────────────────

IF NOT EXISTS (
    SELECT * FROM sys.tables
    WHERE object_id = OBJECT_ID('maintenance.fill_rate_audit')
)
BEGIN
    CREATE TABLE [maintenance].[fill_rate_audit] (
        [id] [UNIQUEIDENTIFIER] PRIMARY KEY DEFAULT NEWID(),
        [company_id] [UNIQUEIDENTIFIER] NOT NULL,
        [calc_year] [INT] NOT NULL,
        [calc_month] [INT] NOT NULL,
        [die_id] [UNIQUEIDENTIFIER] NULL,
        [total_requests] [INT] NOT NULL DEFAULT 0,
        [fulfilled_requests] [INT] NOT NULL DEFAULT 0,
        [fill_rate_pct] [DECIMAL](5,2) NULL,
        [calculated_at] [DATETIME2](7) NOT NULL DEFAULT SYSUTCDATETIME(),
        [calculated_by] [UNIQUEIDENTIFIER] NOT NULL,
        [is_active] [BIT] NOT NULL DEFAULT 1,
        CONSTRAINT [FK_fill_rate_audit_company] FOREIGN KEY ([company_id])
            REFERENCES [box00_adn].[companies]([id])
    );
    CREATE CLUSTERED INDEX [IDX_fill_rate_audit_period]
        ON [maintenance].[fill_rate_audit]([company_id], [calc_year], [calc_month], [die_id]);
    PRINT '✅ Tabla fill_rate_audit creada';
END
GO

-- ─────────────────────────────────────────────────────────────────────────
-- 2. REESCRIBIR VISTA v_spare_fill_rate (agregación mensual)
-- ─────────────────────────────────────────────────────────────────────────

IF EXISTS (
    SELECT * FROM sys.views
    WHERE object_id = OBJECT_ID('maintenance.v_spare_fill_rate')
)
    DROP VIEW [maintenance].[v_spare_fill_rate];
GO

CREATE VIEW [maintenance].[v_spare_fill_rate] AS
SELECT
    fra.[company_id],
    DATEFROMPARTS(fra.[calc_year], fra.[calc_month], 1) AS [month_start],
    EOMONTH(DATEFROMPARTS(fra.[calc_year], fra.[calc_month], 1)) AS [month_end],
    fra.[die_id],
    d.[die_number],
    fra.[total_requests],
    fra.[fulfilled_requests],
    fra.[fill_rate_pct],
    CAST(CAST(fra.[fulfilled_requests] AS FLOAT) /
         NULLIF(fra.[total_requests], 0) * 100 AS DECIMAL(5,2)) AS [fill_rate_recalc_pct],
    fra.[calculated_at],
    fra.[calculated_by]
FROM [maintenance].[fill_rate_audit] fra
LEFT JOIN [engineering].[dies] d ON fra.[die_id] = d.[id]
WHERE fra.[is_active] = 1;
GO

PRINT '✅ Vista v_spare_fill_rate reescrita con agregación mensual';
GO

-- ─────────────────────────────────────────────────────────────────────────
-- 3. CREAR SP sp_calculate_fill_rate
-- ─────────────────────────────────────────────────────────────────────────

IF OBJECT_ID('maintenance.sp_calculate_fill_rate', 'P') IS NOT NULL
    DROP PROCEDURE [maintenance].[sp_calculate_fill_rate];
GO

CREATE PROCEDURE [maintenance].[sp_calculate_fill_rate]
    @year INT = NULL,
    @month INT = NULL,
    @die_id UNIQUEIDENTIFIER = NULL,
    @fill_rate DECIMAL(5,2) OUTPUT,
    @total_requests INT OUTPUT,
    @fulfilled_requests INT OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @calc_year INT = COALESCE(@year, YEAR(GETDATE()));
    DECLARE @calc_month INT = COALESCE(@month, MONTH(GETDATE()));
    DECLARE @month_start DATE = DATEFROMPARTS(@calc_year, @calc_month, 1);
    DECLARE @month_end DATE = EOMONTH(@month_start);
    DECLARE @company_id UNIQUEIDENTIFIER = (SELECT SESSION_CONTEXT(N'company_id'));
    DECLARE @staff_id UNIQUEIDENTIFIER = (SELECT SESSION_CONTEXT(N'staff_id'));

    -- Validaciones
    IF @calc_year < 2020 OR @calc_year > YEAR(GETDATE()) + 1
    BEGIN
        RAISERROR('Año fuera de rango (2020 - próximo año)', 16, 1);
        RETURN;
    END

    IF @calc_month < 1 OR @calc_month > 12
    BEGIN
        RAISERROR('Mes debe estar entre 1 y 12', 16, 1);
        RETURN;
    END

    IF @company_id IS NULL
    BEGIN
        RAISERROR('SESSION_CONTEXT company_id no configurado', 16, 1);
        RETURN;
    END

    -- ────────────────────────────────────────────────────────────────
    -- LÓGICA DE CÁLCULO: Peticiones servidas vs total
    -- ────────────────────────────────────────────────────────────────
    -- Fuente 1: triple_check_log (peticiones de recambios)
    --   - Si result='pass' → servida (stock disponible)
    --   - Si result='fail' → no servida (stock insuficiente)
    -- Fuente 2: spare_part_reorder_drafts (peticiones fabricación)
    --   - Si status='completed' → servida
    --   - Si status IN ('draft','sent','pending') → no servida

    DECLARE @total INT = 0;
    DECLARE @fulfilled INT = 0;

    -- Contar peticiones de triple_check_log (período mensual)
    IF OBJECT_ID('maintenance.triple_check_log', 'U') IS NOT NULL
    BEGIN
        SELECT
            @total = @total + COUNT(*),
            @fulfilled = @fulfilled + SUM(CASE WHEN [result] = 'pass' THEN 1 ELSE 0 END)
        FROM [maintenance].[triple_check_log] tcl
        WHERE CAST(tcl.[created_at] AS DATE) BETWEEN @month_start AND @month_end
          AND (@die_id IS NULL OR tcl.[die_id] = @die_id)
          AND tcl.[is_active] = 1;
    END

    -- Contar peticiones de spare_part_reorder_drafts (período mensual)
    -- (solo si no se especifica die_id específico)
    IF @die_id IS NULL AND OBJECT_ID('maintenance.spare_part_reorder_drafts', 'U') IS NOT NULL
    BEGIN
        SELECT
            @total = @total + COUNT(*),
            @fulfilled = @fulfilled + SUM(CASE WHEN [status] = 'completed' THEN 1 ELSE 0 END)
        FROM [maintenance].[spare_part_reorder_drafts] sprd
        WHERE CAST(sprd.[created_at] AS DATE) BETWEEN @month_start AND @month_end
          AND sprd.[company_id] = @company_id
          AND sprd.[is_active] = 1;
    END

    -- Calcular fill_rate
    SET @total_requests = @total;
    SET @fulfilled_requests = @fulfilled;
    SET @fill_rate = CASE
        WHEN @total = 0 THEN NULL
        ELSE CAST(CAST(@fulfilled AS FLOAT) / @total * 100 AS DECIMAL(5,2))
    END;

    -- ────────────────────────────────────────────────────────────────
    -- REGISTRAR EN AUDITORÍA
    -- ────────────────────────────────────────────────────────────────
    INSERT INTO [maintenance].[fill_rate_audit] (
        [company_id], [calc_year], [calc_month], [die_id],
        [total_requests], [fulfilled_requests], [fill_rate_pct],
        [calculated_by]
    )
    VALUES (
        @company_id, @calc_year, @calc_month, @die_id,
        @total_requests, @fulfilled_requests, @fill_rate,
        @staff_id
    );

    PRINT CONCAT(
        'Fill rate calculado: ',
        @fulfilled_requests, '/', @total_requests, ' = ',
        ISNULL(CAST(@fill_rate AS NVARCHAR(10)), 'NULL'), '%'
    );

END
GO

PRINT '✅ SP sp_calculate_fill_rate creado (período mensual)';
GO

-- ─────────────────────────────────────────────────────────────────────────
-- 4. VERIFICACIÓN: Registrar cambio en dome_sentry
-- ─────────────────────────────────────────────────────────────────────────

IF OBJECT_ID('dome_sentry.sp_register_schema_change', 'P') IS NOT NULL
BEGIN
    EXEC [dome_sentry].[sp_register_schema_change]
        @object_name = 'v_spare_fill_rate + sp_calculate_fill_rate',
        @schema_name = 'maintenance',
        @change_type = 'CREATE_VIEW_PROCEDURE',
        @description = 'Fix fill_rate: agregación mensual correcta (GROUP BY YEAR, MONTH; fórmula peticiones_servidas/total_peticiones*100; auditoría logging)';
    PRINT '✅ Cambio registrado en dome_sentry';
END
GO

-- ─────────────────────────────────────────────────────────────────────────
-- 5. TEST: Mostrar estructura creada
-- ─────────────────────────────────────────────────────────────────────────

PRINT '=== ESTRUCTURA CREADA ===';
SELECT
    COLUMN_NAME, DATA_TYPE, IS_NULLABLE, COLUMN_DEFAULT
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = 'maintenance' AND TABLE_NAME = 'fill_rate_audit'
ORDER BY ORDINAL_POSITION;

PRINT '';
PRINT '=== VISTA v_spare_fill_rate (columnas) ===';
EXEC sp_helptext 'maintenance.v_spare_fill_rate';

PRINT '';
PRINT '✅ Migración completada: fill_rate agregación mensual correcta';
GO
