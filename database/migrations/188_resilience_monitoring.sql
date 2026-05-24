/*
═══════════════════════════════════════════════════════════════════════════════
  Migración 188: Resilencia y Monitoreo

  Objetivo:
    - Crear tabla nexus.dead_letter_queue para eventos problemáticos
    - Crear tabla master.performance_metrics para métricas de BD
    - Crear vistas de monitoreo en tiempo real

  Cambios:
    + 2 tablas nuevas (dead_letter_queue, performance_metrics)
    + 2 índices para acceso rápido
    + 1 vista de monitoreo en vivo
    + 1 SP para limpiar dead-letter (retention)

═══════════════════════════════════════════════════════════════════════════════
*/

USE PaverBD;
GO

SET QUOTED_IDENTIFIER ON;
GO

-- ╔═══════════════════════════════════════════════════════════════════════════╗
-- ║ TABLA 1: nexus.dead_letter_queue (Eventos fallidos)                      ║
-- ╚═══════════════════════════════════════════════════════════════════════════╝

IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES
              WHERE TABLE_SCHEMA = 'nexus' AND TABLE_NAME = 'dead_letter_queue')
BEGIN
    CREATE TABLE nexus.dead_letter_queue (
        id BIGINT PRIMARY KEY IDENTITY(1,1),
        event_id NVARCHAR(MAX) NOT NULL,
        event_type NVARCHAR(100) NOT NULL,
        error_message NVARCHAR(MAX),
        retry_count INT DEFAULT 0,
        recorded_at DATETIME2 DEFAULT GETDATE(),
        first_occurrence DATETIME2 DEFAULT GETDATE(),

        -- Auditoría
        created_by NVARCHAR(100) DEFAULT 'system',
        is_resolved BIT DEFAULT 0,
        resolved_at DATETIME2 NULL,

        -- Índices para búsqueda
        INDEX IX_dlq_type (event_type),
        INDEX IX_dlq_date (recorded_at DESC),
        INDEX IX_dlq_unresolved (is_resolved) WHERE is_resolved = 0
    );

    PRINT '[OK] Tabla nexus.dead_letter_queue creada';
END
ELSE
BEGIN
    -- Verificar que las columnas existen (para migraciones)
    IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
                   WHERE TABLE_SCHEMA = 'nexus'
                     AND TABLE_NAME = 'dead_letter_queue'
                     AND COLUMN_NAME = 'is_resolved')
    BEGIN
        ALTER TABLE nexus.dead_letter_queue ADD is_resolved BIT DEFAULT 0;
        ALTER TABLE nexus.dead_letter_queue ADD resolved_at DATETIME2 NULL;
        PRINT '[OK] Columnas de resolución agregadas a dead_letter_queue';
    END
    ELSE
    BEGIN
        PRINT '[INFO] Tabla nexus.dead_letter_queue ya existe';
    END
END
GO

-- ╔═══════════════════════════════════════════════════════════════════════════╗
-- ║ TABLA 2: master.performance_metrics (Métricas de sistema)                ║
-- ╚═══════════════════════════════════════════════════════════════════════════╝

IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES
              WHERE TABLE_SCHEMA = 'master' AND TABLE_NAME = 'performance_metrics')
BEGIN
    CREATE TABLE master.performance_metrics (
        id BIGINT PRIMARY KEY IDENTITY(1,1),
        metric_date DATETIME2 DEFAULT GETDATE(),
        metric_name NVARCHAR(100) NOT NULL,
        metric_value DECIMAL(15, 3),
        metric_unit NVARCHAR(20),

        -- Alertas
        is_critical BIT DEFAULT 0,
        notes NVARCHAR(500),

        INDEX IX_metrics_date (metric_date DESC),
        INDEX IX_metrics_name (metric_name),
        INDEX IX_metrics_critical (is_critical) WHERE is_critical = 1
    );

    PRINT '[OK] Tabla master.performance_metrics creada';
END
ELSE
BEGIN
    PRINT '[INFO] Tabla master.performance_metrics ya existe';
END
GO

-- ╔═══════════════════════════════════════════════════════════════════════════╗
-- ║ VISTA 1: Monitoreo en vivo de dead-letter events                         ║
-- ╚═══════════════════════════════════════════════════════════════════════════╝

IF OBJECT_ID('nexus.v_dead_letter_summary', 'V') IS NOT NULL
    DROP VIEW nexus.v_dead_letter_summary;
GO

CREATE VIEW nexus.v_dead_letter_summary AS
SELECT
    event_type,
    COUNT(*) AS total_events,
    SUM(CASE WHEN is_resolved = 0 THEN 1 ELSE 0 END) AS unresolved_count,
    MAX(retry_count) AS max_retries,
    MAX(recorded_at) AS latest_event,
    DATEDIFF(HOUR, MAX(recorded_at), GETDATE()) AS hours_since_latest
FROM nexus.dead_letter_queue
GROUP BY event_type;
GO

PRINT '[OK] Vista nexus.v_dead_letter_summary creada';

-- ╔═══════════════════════════════════════════════════════════════════════════╗
-- ║ SP 1: Limpiar dead-letter queue (retention)                              ║
-- ╚═══════════════════════════════════════════════════════════════════════════╝

IF OBJECT_ID('nexus.sp_cleanup_dead_letter', 'P') IS NOT NULL
    DROP PROCEDURE nexus.sp_cleanup_dead_letter;
GO

CREATE PROCEDURE nexus.sp_cleanup_dead_letter
    @retention_days INT = 30,
    @deleted_count INT OUTPUT
AS
BEGIN
    SET NOCOUNT ON;

    -- Eliminar eventos resueltos mayores a retention_days
    DELETE FROM nexus.dead_letter_queue
    WHERE is_resolved = 1
      AND resolved_at < DATEADD(DAY, -@retention_days, GETDATE());

    SET @deleted_count = @@ROWCOUNT;

    RETURN 0;
END
GO

PRINT '[OK] SP nexus.sp_cleanup_dead_letter creada';

-- ╔═══════════════════════════════════════════════════════════════════════════╗
-- ║ JOB: Limpieza automática de dead-letter (diaria)                         ║
-- ╚═══════════════════════════════════════════════════════════════════════════╝

-- (Este job se crea desde setup_alerts.sql vía SQL Server Agent)
-- Por ahora, solo registramos que debería existir

PRINT '[INFO] Job de limpieza de dead-letter será creado desde setup_alerts.sql';
GO

-- ╔═══════════════════════════════════════════════════════════════════════════╗
-- ║ Auditoría de migración (opcional - si nexus.change_log existe)            ║
-- ╚═══════════════════════════════════════════════════════════════════════════╝

-- Solo registrar si la tabla existe (no es crítico para la migración)
IF OBJECT_ID('nexus.change_log', 'U') IS NOT NULL
BEGIN
    INSERT INTO nexus.change_log (
        [change_type], [table_name], [column_name], [old_value], [new_value],
        [description], [created_by], [created_at], [company_id]
    )
    SELECT
        'MIGRATION', 'dead_letter_queue', 'TABLE_CREATED', NULL, 'v188',
        'Create resilience monitoring tables for circuit breaker pattern',
        'system', GETDATE(), 1
    UNION ALL
    SELECT
        'MIGRATION', 'performance_metrics', 'TABLE_CREATED', NULL, 'v188',
        'Create performance metrics tracking for proactive monitoring',
        'system', GETDATE(), 1;
END
ELSE
BEGIN
    PRINT '[INFO] nexus.change_log no existe - auditoría de migración omitida';
END
GO

PRINT '';
PRINT '╔═════════════════════════════════════════════════════════════════════════════╗';
PRINT '║  Migración 188: Resilencia y Monitoreo                                     ║';
PRINT '╠═════════════════════════════════════════════════════════════════════════════╣';
PRINT '║  ✓ Tabla nexus.dead_letter_queue       (eventos fallidos)                 ║';
PRINT '║  ✓ Tabla master.performance_metrics    (métricas de sistema)               ║';
PRINT '║  ✓ Vista nexus.v_dead_letter_summary   (resumen en vivo)                  ║';
PRINT '║  ✓ SP nexus.sp_cleanup_dead_letter     (limpieza por retención)            ║';
PRINT '╠═════════════════════════════════════════════════════════════════════════════╣';
PRINT '║  CAMBIOS OPERACIONALES:                                                    ║';
PRINT '║                                                                             ║';
PRINT '║  1. Backend ahora usa Circuit Breaker para SQL Server                       ║';
PRINT '║  2. Eventos problemáticos van a dead-letter queue                          ║';
PRINT '║  3. Health checks disponibles en /health/live, /health/ready               ║';
PRINT '║  4. Event worker registra errores para análisis post-mortem                ║';
PRINT '║                                                                             ║';
PRINT '║  PRÓXIMOS PASOS:                                                           ║';
PRINT '║  1. Ejecutar setup_alerts.sql en SSMS para alertas de SQL Agent            ║';
PRINT '║  2. Reiniciar backend (puerto 8002)                                        ║';
PRINT '║  3. Verificar /health/ready retorna status=ready                           ║';
PRINT '║                                                                             ║';
PRINT '╚═════════════════════════════════════════════════════════════════════════════╝';
