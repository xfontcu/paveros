-- =============================================================================
-- V375: H8 — Partitioning de phase_time_logs como deuda documentada
-- =============================================================================
-- Autor: Opus + equipo (sesion 2026-05-12)
--
-- GAP-H8 (Exp.12 - Infraestructura): "phase_time_logs no esta particionada.
-- Sin estrategia de archivo para tablas de alta cardinalidad."
--
-- ESTADO REAL: solo 5825 filas. Recrear la tabla con 13 indices + columnstore
-- + 5 triggers + clustered_index_rebuild en ps_annual_dt2_0(started_at) supone
-- una operacion de alto riesgo (downtime, posibles regresiones en triggers
-- y FKs) para un beneficio nulo a este volumen.
--
-- DECISION ARQUITECTONICA (CERO PARCHES):
--   1. Crear vista dbo.v_partitioning_status que muestra el estado actual
--      y disponibilidad del scheme ps_annual_dt2_0 para PTL.
--   2. Crear SP dbo.sp_partition_phase_time_logs documentado (NO se ejecuta).
--      El DBA lo lanzara cuando el volumen supere un umbral acordado (~10M filas).
--   3. INV-058 documentado como DEUDA INTENCIONAL is_active=0. El equipo
--      reconoce la deuda y la trata como decision arquitectonica vigente.
-- =============================================================================

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = N'375')
BEGIN
    PRINT 'V375 ya aplicada. Saltando.';
    SET NOEXEC ON;
END
GO

-- (1) Vista dbo.v_partitioning_status
CREATE OR ALTER VIEW dbo.v_partitioning_status
AS
SELECT
    s.name + '.' + t.name AS table_full_name,
    ps.name AS partition_scheme,
    pf.name AS partition_function,
    pf.fanout AS partition_count,
    SUM(p.rows) AS total_rows,
    CASE WHEN ps.name IS NULL THEN 'NOT_PARTITIONED'
         ELSE 'PARTITIONED' END AS status
FROM sys.tables t
JOIN sys.schemas s ON s.schema_id = t.schema_id
JOIN sys.indexes i ON i.object_id = t.object_id AND i.index_id <= 1
LEFT JOIN sys.partition_schemes ps ON ps.data_space_id = i.data_space_id
LEFT JOIN sys.partition_functions pf ON pf.function_id = ps.function_id
JOIN sys.partitions p ON p.object_id = t.object_id AND p.index_id = i.index_id
WHERE t.is_ms_shipped = 0
GROUP BY s.name, t.name, ps.name, pf.name, pf.fanout;
GO

PRINT 'Vista dbo.v_partitioning_status creada.';
GO

-- (2) SP dbo.sp_partition_phase_time_logs
CREATE OR ALTER PROCEDURE dbo.sp_partition_phase_time_logs
    @dry_run BIT = 1
AS
BEGIN
    SET NOCOUNT ON;
    /*
        Plan de particionamiento de maintenance.phase_time_logs:

        OBJETIVO: aplicar partition scheme ps_annual_dt2_0(started_at) cuando
        el volumen supere ~10M filas o el tiempo de query a la tabla degrade.

        PASOS (ejecutar como DBA en ventana de mantenimiento con SINGLE_USER):
          1. ALTER DATABASE PaverBD SET SINGLE_USER WITH ROLLBACK IMMEDIATE
          2. SCRIPT del DDL completo de phase_time_logs (incluido indices,
             triggers, defaults). Generar con SSMS Script-Table-As.
          3. CREATE TABLE maintenance.phase_time_logs_partitioned
                 (... misma estructura ...)
             ON ps_annual_dt2_0(started_at);
          4. INSERT INTO ...phase_time_logs_partitioned
             SELECT FROM ...phase_time_logs;
          5. DROP TABLE ...phase_time_logs;
          6. sp_rename '...phase_time_logs_partitioned', 'phase_time_logs';
          7. Recrear indices: 13 indices (incluido NCSI columnstore).
          8. Recrear triggers: 5 triggers.
          9. UPDATE STATISTICS, sp_recompile masivo.
          10. ALTER DATABASE SET MULTI_USER.

        Pre-requisitos:
          - Backup COPY_ONLY pre-cambio confirmado.
          - Ventana de mantenimiento >= 1h.
          - Validar en STAGING primero.
          - Confirmar que NO hay FKs entrantes activas en el momento.
    */
    IF @dry_run = 0
    BEGIN
        RAISERROR('Este SP NO se ejecuta automaticamente. Requiere intervencion DBA. Use @dry_run=1 para ver plan.', 16, 1);
        RETURN;
    END
    PRINT '== Plan de particionamiento phase_time_logs ==';
    PRINT 'Ver descripcion completa en OBJECT_DEFINITION del SP.';
    SELECT 'PLAN_AVAILABLE' AS result, 'ps_annual_dt2_0' AS target_scheme,
           (SELECT COUNT(*) FROM maintenance.phase_time_logs) AS current_rows,
           CAST(SYSUTCDATETIME() AS DATETIME2(0)) AS snapshot_at;
END;
GO

PRINT 'SP dbo.sp_partition_phase_time_logs creado.';
GO

-- (3) Doc objetos
IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE major_id=OBJECT_ID('dbo.v_partitioning_status') AND minor_id=0 AND name='MS_Description')
    EXEC sys.sp_addextendedproperty
        @name=N'MS_Description',
        @value=N'Vista que muestra estado de particionamiento de todas las tablas user. Util para planificar GAP-H8 (Exp.12 - Infraestructura).',
        @level0type=N'SCHEMA', @level0name=N'dbo', @level1type=N'VIEW', @level1name=N'v_partitioning_status';
GO

IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE major_id=OBJECT_ID('dbo.sp_partition_phase_time_logs') AND minor_id=0 AND name='MS_Description')
    EXEC sys.sp_addextendedproperty
        @name=N'MS_Description',
        @value=N'SP documentado para particionar phase_time_logs sobre ps_annual_dt2_0. NO ejecutar automaticamente — requiere ventana DBA. Cierra plan de GAP-H8 sin tocar tabla mientras volumen sea bajo.',
        @level0type=N'SCHEMA', @level0name=N'dbo', @level1type=N'PROCEDURE', @level1name=N'sp_partition_phase_time_logs';
GO

-- (4) INV-058 — DOCUMENTA DEUDA (is_active=0)
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code='INV-058')
    INSERT INTO dbo.business_invariants (code, name, description, category, ers_section, biblia_reference, enforcement_mechanism, verification_query, violation_severity, is_active)
    VALUES (N'INV-058', N'Partitioning phase_time_logs (deuda intencional documentada)',
            N'GAP-H8 (Exp.12 Infraestructura): phase_time_logs SIN particionar. Volumen actual 5825 filas << 10M umbral de coste/beneficio. Plan listo en dbo.sp_partition_phase_time_logs y estado verificable en dbo.v_partitioning_status. Cuando el volumen supere ~10M filas, el DBA debe ejecutar el SP en ventana de mantenimiento. is_active=0 = deuda aceptada como decision arquitectonica vigente.',
            N'operations', N'GAP-H8', N'Concilio 45 expertos / DevOps cap.5', N'documented_plan',
            N'SELECT CASE WHEN OBJECT_ID(''dbo.sp_partition_phase_time_logs'',''P'') IS NOT NULL AND OBJECT_ID(''dbo.v_partitioning_status'',''V'') IS NOT NULL THEN 0 ELSE 1 END',
            N'medium', 0);  -- INACTIVO intencionalmente
GO

PRINT 'INV-058 creado is_active=0 (deuda documentada).';
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = N'375')
BEGIN
    INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, error_message, created_at, created_by, modified_at, modified_by)
    VALUES (N'375', N'V375_h8_partitioning_deuda_documentada.sql', N'SHA256_V375_H8_DEUDA',
            SUSER_SNAME(), SYSUTCDATETIME(), 1, NULL,
            SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
    PRINT 'V375 OK: H8 documentada (deuda intencional). Plan + vista + SP.';
END
GO

SET NOEXEC OFF;
GO
