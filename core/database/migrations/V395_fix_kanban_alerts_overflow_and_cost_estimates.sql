/*
================================================================================
  PaverOS - Migracion V395 - Fix P20 (overflow vista alerts) + P21 (tabla cost_estimates)
================================================================================
  Numero:      V395
  Nombre:      fix_kanban_alerts_overflow_and_cost_estimates
  Fecha:       2026-05-20
  Autores:     Opus (analisis logs Director navegando) + Concilio
  ADR:         ADR-008 cat. A (bugs erradicar)

  Bugs que resuelve:

  P20 — maintenance.v_maintenance_schedule_alerts overflow numeric
    Sintoma: DataError 22003 "Error de desbordamiento aritmetico al convertir
             numeric al tipo de datos numeric. (8115)"
    Causa: CAST(... AS DECIMAL(8,2)) en pct_used. Cuando last_executed_at IS
           NULL, ISNULL(DATEDIFF(...), 999999) * 100.0 / freq_value puede dar
           99,999,900+ → desborda DECIMAL(8,2) (max 999,999.99).
    Fix: ampliar precision a DECIMAL(18,4). Sin perder semantica.

  P21 — commercial.cost_estimates no existe
    Sintoma: ProgrammingError 42S02 "El nombre de objeto 'commercial.cost_estimates' no es valido"
    Causa: endpoint list_cost_estimates espera tabla con esquema concreto
           (material_cost_eur, labor_cost_eur, machining_cost_eur, etc.)
           pero la tabla nunca se creo en BD.
    Fix: CREATE TABLE commercial.cost_estimates con el esquema esperado.
         Tabla vacia → endpoint devolvera lista vacia (no 500).

  Mini-dictamen Concilio:
    - Arquitecto BD: ampliar DECIMAL no rompe queries; INSERT/UPDATE pueden
      seguir con menor precision. Compatible. NULL-safe.
    - CFO: cost_estimates es entidad financiera real. Hay que crearla con
      todos los campos contables del endpoint.
    - QA: smoke test post-V395 — endpoint kanban_alerts y list_cost_estimates
      ambos deben devolver 200.
================================================================================
*/

SET XACT_ABORT ON;
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

BEGIN TRY
    BEGIN TRANSACTION;

    PRINT '==> V395 inicio';

    -- ════════════════════════════════════════════════════════════════════
    -- P20: ALTER VIEW maintenance.v_maintenance_schedule_alerts
    --      Cambia DECIMAL(8,2) → DECIMAL(18,4) en pct_used
    -- ════════════════════════════════════════════════════════════════════
    EXEC('
    ALTER VIEW maintenance.v_maintenance_schedule_alerts AS
    SELECT
        ms.id                   AS schedule_id,
        ms.schedule_code,
        ms.description,
        ms.maintenance_section  AS section,
        COALESCE(m.asset_code, d.die_number, ci.instrument_code, ''General'') AS target_name,
        ms.frequency_type,
        ms.frequency_value,
        CASE ms.frequency_type
            WHEN ''dias''   THEN ISNULL(DATEDIFF(DAY, ms.last_executed_at, SYSUTCDATETIME()), 999999)
            WHEN ''golpes'' THEN ms.accumulated_strokes_since_last
            WHEN ''horas''  THEN ISNULL(DATEDIFF(HOUR, ms.last_executed_at, SYSUTCDATETIME()), 999999)
            ELSE 0
        END                     AS current_value,
        CASE
            WHEN ms.frequency_value IS NULL OR ms.frequency_value = 0 THEN CAST(0.0 AS DECIMAL(18,4))
            ELSE CAST(
                CASE ms.frequency_type
                    WHEN ''dias''   THEN ISNULL(DATEDIFF(DAY, ms.last_executed_at, SYSUTCDATETIME()), 999999)
                    WHEN ''golpes'' THEN ms.accumulated_strokes_since_last
                    WHEN ''horas''  THEN ISNULL(DATEDIFF(HOUR, ms.last_executed_at, SYSUTCDATETIME()), 999999)
                    ELSE 0
                END * 100.0 / ms.frequency_value AS DECIMAL(18,4)
            )
        END                     AS pct_used,
        CASE
            WHEN ms.frequency_value IS NULL OR ms.frequency_value = 0 THEN ''normal''
            WHEN (
                CASE ms.frequency_type
                    WHEN ''dias''   THEN ISNULL(DATEDIFF(DAY, ms.last_executed_at, SYSUTCDATETIME()), 999999)
                    WHEN ''golpes'' THEN ms.accumulated_strokes_since_last
                    WHEN ''horas''  THEN ISNULL(DATEDIFF(HOUR, ms.last_executed_at, SYSUTCDATETIME()), 999999)
                    ELSE 0
                END
            ) >= ms.frequency_value THEN ''overdue''
            WHEN (
                CASE ms.frequency_type
                    WHEN ''dias''   THEN ISNULL(DATEDIFF(DAY, ms.last_executed_at, SYSUTCDATETIME()), 999999)
                    WHEN ''golpes'' THEN ms.accumulated_strokes_since_last
                    WHEN ''horas''  THEN ISNULL(DATEDIFF(HOUR, ms.last_executed_at, SYSUTCDATETIME()), 999999)
                    ELSE 0
                END
            ) >= ms.frequency_value * 0.90 THEN ''critical''
            WHEN (
                CASE ms.frequency_type
                    WHEN ''dias''   THEN ISNULL(DATEDIFF(DAY, ms.last_executed_at, SYSUTCDATETIME()), 999999)
                    WHEN ''golpes'' THEN ms.accumulated_strokes_since_last
                    WHEN ''horas''  THEN ISNULL(DATEDIFF(HOUR, ms.last_executed_at, SYSUTCDATETIME()), 999999)
                    ELSE 0
                END
            ) >= ms.frequency_value * ms.warning_threshold_pct / 100.0 THEN ''warning''
            ELSE ''normal''
        END                     AS urgency_level,
        ms.estimated_minutes,
        ms.priority,
        ms.task_type,
        ms.last_executed_at,
        ms.next_due_at
    FROM maintenance.maintenance_schedules ms
    LEFT JOIN master.machines m ON ms.target_machine_id = m.id
    LEFT JOIN engineering.dies d ON ms.target_die_id = d.id
    LEFT JOIN maintenance.calibration_instruments ci ON ms.target_instrument_id = ci.id
    WHERE ms.is_active = 1;
    ');
    PRINT '   [OK] ALTER VIEW v_maintenance_schedule_alerts (pct_used DECIMAL(8,2) -> DECIMAL(18,4))';

    -- Smoke test P20: SELECT debe ejecutar sin overflow
    DECLARE @kanban_rows INT;
    SELECT @kanban_rows = COUNT(*) FROM maintenance.v_maintenance_schedule_alerts;
    PRINT '   [OK] Smoke P20: v_maintenance_schedule_alerts retorna ' + CAST(@kanban_rows AS VARCHAR(10)) + ' fila(s) sin overflow';

    -- ════════════════════════════════════════════════════════════════════
    -- P21: CREATE TABLE commercial.cost_estimates
    --      Esquema basado en columnas que el endpoint list_cost_estimates espera
    -- ════════════════════════════════════════════════════════════════════
    IF SCHEMA_ID('commercial') IS NULL
    BEGIN
        EXEC('CREATE SCHEMA commercial AUTHORIZATION dbo');
        PRINT '   [OK] CREATE SCHEMA commercial';
    END

    IF OBJECT_ID('commercial.cost_estimates','U') IS NULL
    BEGIN
        CREATE TABLE commercial.cost_estimates (
            id                        UNIQUEIDENTIFIER NOT NULL DEFAULT NEWSEQUENTIALID() PRIMARY KEY,
            status                    VARCHAR(20)      NOT NULL DEFAULT 'draft'
                CONSTRAINT CK_cost_estimates_status CHECK (status IN ('draft','approved','closed','cancelled','rejected')),
            manufacturing_order_id    UNIQUEIDENTIFIER NULL,
            die_id                    UNIQUEIDENTIFIER NULL,
            -- Componentes de coste (todos EUR, no negativos)
            material_cost_eur         DECIMAL(18,4)    NULL CONSTRAINT CK_cost_estimates_material_nonneg CHECK (material_cost_eur IS NULL OR material_cost_eur >= 0),
            labor_cost_eur            DECIMAL(18,4)    NULL CONSTRAINT CK_cost_estimates_labor_nonneg CHECK (labor_cost_eur IS NULL OR labor_cost_eur >= 0),
            machining_cost_eur        DECIMAL(18,4)    NULL CONSTRAINT CK_cost_estimates_machining_nonneg CHECK (machining_cost_eur IS NULL OR machining_cost_eur >= 0),
            subcontract_cost_eur      DECIMAL(18,4)    NULL CONSTRAINT CK_cost_estimates_subcontract_nonneg CHECK (subcontract_cost_eur IS NULL OR subcontract_cost_eur >= 0),
            -- Porcentajes (overhead y margen)
            overhead_pct              DECIMAL(8,4)     NULL CONSTRAINT CK_cost_estimates_overhead_pct CHECK (overhead_pct IS NULL OR (overhead_pct >= 0 AND overhead_pct <= 1000)),
            margin_pct                DECIMAL(8,4)     NULL CONSTRAINT CK_cost_estimates_margin_pct CHECK (margin_pct IS NULL OR (margin_pct >= -100 AND margin_pct <= 1000)),
            -- Totales (calculables pero almacenados como denormalizacion)
            total_estimated_eur       DECIMAL(18,4)    NULL,
            total_real_eur            DECIMAL(18,4)    NULL,
            variance_pct              DECIMAL(8,4)     NULL,
            -- Audit
            created_at                DATETIME2        NOT NULL DEFAULT SYSUTCDATETIME(),
            created_by                UNIQUEIDENTIFIER NULL,
            approved_at               DATETIME2        NULL,
            approved_by               UNIQUEIDENTIFIER NULL,
            closed_at                 DATETIME2        NULL,
            closed_by                 UNIQUEIDENTIFIER NULL,
            modified_at               DATETIME2        NOT NULL DEFAULT SYSUTCDATETIME(),
            modified_by               UNIQUEIDENTIFIER NULL,
            is_active                 BIT              NOT NULL DEFAULT 1,
            company_id                UNIQUEIDENTIFIER NULL
        );

        -- Indices basicos
        CREATE INDEX IX_cost_estimates_status ON commercial.cost_estimates(status) WHERE is_active = 1;
        CREATE INDEX IX_cost_estimates_mfg_order ON commercial.cost_estimates(manufacturing_order_id) WHERE is_active = 1;
        CREATE INDEX IX_cost_estimates_die ON commercial.cost_estimates(die_id) WHERE is_active = 1;
        CREATE INDEX IX_cost_estimates_created_at ON commercial.cost_estimates(created_at DESC) WHERE is_active = 1;

        -- Documentacion (MS_Description para INV-DOC-100)
        EXEC sys.sp_addextendedproperty
            @name = N'MS_Description',
            @value = N'Escandallos (cost estimates) por orden de fabricacion o troquel. Componentes material/labor/machining/subcontract + overhead/margen + variance vs real. Status workflow: draft -> approved -> closed/cancelled.',
            @level0type = N'SCHEMA', @level0name = N'commercial',
            @level1type = N'TABLE',  @level1name = N'cost_estimates';

        PRINT '   [OK] CREATE TABLE commercial.cost_estimates (esquema + 4 indices + docs)';
    END
    ELSE
    BEGIN
        PRINT '   [SKIP] commercial.cost_estimates ya existe';
    END

    -- Smoke P21: SELECT debe ejecutar sin error
    DECLARE @ce_rows INT;
    SELECT @ce_rows = COUNT(*) FROM commercial.cost_estimates;
    PRINT '   [OK] Smoke P21: commercial.cost_estimates retorna ' + CAST(@ce_rows AS VARCHAR(10)) + ' fila(s) (esperado: 0)';

    -- Registrar V395
    IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE script_name LIKE 'V395%')
    BEGIN
        INSERT INTO dbo.migration_history
            (version, script_name, applied_by, applied_at, success, checksum)
        VALUES
            ('395',
             'V395_fix_kanban_alerts_overflow_and_cost_estimates.sql',
             SYSTEM_USER,
             SYSDATETIME(),
             1,
             CONVERT(VARCHAR(64), HASHBYTES('SHA2_256', 'V395_fix_kanban_cost_estimates_2026-05-20'), 2));
        PRINT '   [OK] Registrada en migration_history';
    END

    COMMIT TRANSACTION;
    PRINT '';
    PRINT '==> V395 COMPLETADA (P20 + P21 erradicados)';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT '';
    PRINT '==> V395 FALLIDA. Error: ' + ERROR_MESSAGE();
    THROW;
END CATCH;
GO
