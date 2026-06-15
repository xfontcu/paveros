/*
================================================================================
  C5_3a_MIGRACION_INBOX.sql
  Fase C5.3 — Migración aditiva nexus.inbox + índices de soporte del drain
  Autor   : Sonnet / PaverOS
  Fecha   : 2026-06-14
  BD      : PaverBD_STAGING   Servidor : PAVER-TEC-6
  Modo    : ADITIVO · IDEMPOTENTE · REVERSIBLE · SIN DOWNTIME

  PREREQS VERIFICADOS (read-only, 2026-06-14):
    · nexus.inbox       → 1 fila existente, 24 columnas, sin source_event_id,
                          correlation_id, causation_id, source_box_id
    · nexus.dead_letter_queue → 0 filas, event_id = nvarchar(MAX) NOT NULL,
                          0 duplicados → safe para UNIQUE
    · nexus.event_bus   → 68 filas, integrity_hash = NULL en TODAS,
                          IX_event_bus_source_box_id YA EXISTE (source_box_id)
    · nexus.boxes       → 56 registros, hubs con last_hub_heartbeat_utc = NULL

  ROLLBACK (comentado al final del script):
    DROP INDEX si existen + DROP COLUMN con ALTER TABLE

  TRIPLE VERIFICACIÓN AL FINAL:
    FORMA 1 — información de columnas sys.columns
    FORMA 2 — información de índices sys.indexes
    FORMA 3 — consulta funcional sobre dato real
================================================================================
*/

SET NOCOUNT ON;
SET XACT_ABORT ON;
PRINT '========================================================';
PRINT 'C5_3a_MIGRACION_INBOX — inicio ' + CONVERT(VARCHAR,GETDATE(),120);
PRINT '========================================================';

/* ────────────────────────────────────────────────────────────────────────────
   PASO 1: Añadir 4 columnas a nexus.inbox  (idempotente con IF NOT EXISTS)
   Todas UNIQUEIDENTIFIER NULL → no rompe filas existentes, no requiere default
   ──────────────────────────────────────────────────────────────────────────*/
PRINT '';
PRINT '-- PASO 1: ALTER TABLE nexus.inbox — 4 columnas nuevas';

IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('nexus.inbox') AND name = 'source_event_id'
)
BEGIN
    ALTER TABLE nexus.inbox ADD source_event_id UNIQUEIDENTIFIER NULL;
    PRINT '  [OK] source_event_id  añadida';
END
ELSE
    PRINT '  [SKIP] source_event_id ya existe';

IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('nexus.inbox') AND name = 'correlation_id'
)
BEGIN
    ALTER TABLE nexus.inbox ADD correlation_id UNIQUEIDENTIFIER NULL;
    PRINT '  [OK] correlation_id   añadida';
END
ELSE
    PRINT '  [SKIP] correlation_id ya existe';

IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('nexus.inbox') AND name = 'causation_id'
)
BEGIN
    ALTER TABLE nexus.inbox ADD causation_id UNIQUEIDENTIFIER NULL;
    PRINT '  [OK] causation_id     añadida';
END
ELSE
    PRINT '  [SKIP] causation_id ya existe';

IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('nexus.inbox') AND name = 'source_box_id'
)
BEGIN
    ALTER TABLE nexus.inbox ADD source_box_id UNIQUEIDENTIFIER NULL;
    PRINT '  [OK] source_box_id    añadida';
END
ELSE
    PRINT '  [SKIP] source_box_id ya existe';
GO  -- separar batch: las columnas nuevas deben existir antes de referenciarlas

/* ────────────────────────────────────────────────────────────────────────────
   PASO 2: UNIQUE FILTRADO en nexus.inbox(source_event_id) — red de seguridad
           contra entregas duplicadas en el drain.
           WHERE source_event_id IS NOT NULL → no afecta mensajes manuales
           que no provienen de event_bus.
   ──────────────────────────────────────────────────────────────────────────*/
PRINT '';
PRINT '-- PASO 2: UQ_inbox_source_event_id (UNIQUE filtrado)';

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE object_id = OBJECT_ID('nexus.inbox') AND name = 'UQ_inbox_source_event_id'
)
BEGIN
    CREATE UNIQUE NONCLUSTERED INDEX UQ_inbox_source_event_id
        ON nexus.inbox (source_event_id)
        WHERE source_event_id IS NOT NULL;
    PRINT '  [OK] UQ_inbox_source_event_id creado';
END
ELSE
    PRINT '  [SKIP] UQ_inbox_source_event_id ya existe';

/* ────────────────────────────────────────────────────────────────────────────
   PASO 3: UNIQUE en nexus.dead_letter_queue(event_id)
           Previene que el mismo evento se meta en dead-letter 2×.
           PRECONDICIÓN VERIFICADA: 0 filas = 0 duplicados → safe.

           NOTA DISEÑO: event_id en dlq es nvarchar(MAX) — SQL Server
           no permite UNIQUE directamente sobre MAX. Usamos una columna
           computada persistida de 200 chars (suficiente para GUID como string)
           o un índice sobre una expresión LEFT(event_id,200).

           SOLUCIÓN ELEGIDA: columna computada persistida event_id_key
           varchar(200) para soportar el UNIQUE sin cambiar el tipo original.
   ──────────────────────────────────────────────────────────────────────────*/
PRINT '';
PRINT '-- PASO 3: UQ_dlq_event_id (UNIQUE en dead_letter_queue)';

-- Añadir columna computada persistida si no existe
IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('nexus.dead_letter_queue') AND name = 'event_id_key'
)
BEGIN
    -- Truncamos a 200 chars: un GUID como nvarchar tiene 36 chars;
    -- 200 es suficiente para cualquier event_id de PaverOS y permite índice
    ALTER TABLE nexus.dead_letter_queue
        ADD event_id_key AS CAST(LEFT(event_id, 200) AS NVARCHAR(200)) PERSISTED;
    PRINT '  [OK] columna computada event_id_key añadida a dead_letter_queue';
END
ELSE
    PRINT '  [SKIP] event_id_key ya existe';
GO  -- separar batch: event_id_key debe existir antes del índice que la usa

-- Crear UNIQUE sobre la columna computada
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE object_id = OBJECT_ID('nexus.dead_letter_queue') AND name = 'UQ_dlq_event_id'
)
BEGIN
    -- Verificar 0 duplicados antes de crear (doble seguridad)
    DECLARE @dlq_dups INT;
    SELECT @dlq_dups = COUNT(*) FROM (
        SELECT event_id_key FROM nexus.dead_letter_queue
        GROUP BY event_id_key HAVING COUNT(*) > 1
    ) AS dups;

    IF @dlq_dups > 0
    BEGIN
        PRINT '  [ERROR] Se detectaron ' + CAST(@dlq_dups AS VARCHAR)
              + ' event_ids duplicados en dead_letter_queue — índice NO creado.';
        PRINT '          Resolver duplicados manualmente antes de reintentar.';
    END
    ELSE
    BEGIN
        CREATE UNIQUE NONCLUSTERED INDEX UQ_dlq_event_id
            ON nexus.dead_letter_queue (event_id_key);
        PRINT '  [OK] UQ_dlq_event_id creado (0 duplicados verificados)';
    END
END
ELSE
    PRINT '  [SKIP] UQ_dlq_event_id ya existe';

/* ────────────────────────────────────────────────────────────────────────────
   PASO 4: Índice compuesto de rendimiento para el drain en nexus.event_bus

   El drain hace: WHERE source_box_id = @box_id AND status IN ('pending','failed')
   ordenado por (correlation_id, causation_id, emitted_at, id)

   Ya existe IX_event_bus_source_box_id ON (source_box_id) — sin filtro,
   y IX_event_bus_pending_fifo ON (status, emitted_at) WHERE status IN (...)

   Creamos un índice COMPUESTO específico del drain que combine ambas
   dimensiones en un solo seek, evitando dos index scans:
   ──────────────────────────────────────────────────────────────────────────*/
PRINT '';
PRINT '-- PASO 4: IX_event_bus_drain_seek (índice compuesto del drain)';

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE object_id = OBJECT_ID('nexus.event_bus') AND name = 'IX_event_bus_drain_seek'
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_event_bus_drain_seek
        ON nexus.event_bus (source_box_id, status, emitted_at, id)
        INCLUDE (correlation_id, causation_id, event_type, payload_json,
                 retry_count, integrity_hash)
        WHERE status IN ('pending', 'failed');

    PRINT '  [OK] IX_event_bus_drain_seek creado';
END
ELSE
    PRINT '  [SKIP] IX_event_bus_drain_seek ya existe';
GO  -- separar batch: verificaciones FORMA 1/2/3 referencian las columnas nuevas

/* ────────────────────────────────────────────────────────────────────────────
   TRIPLE VERIFICACIÓN — FORMA 1: columnas en sys.columns
   ──────────────────────────────────────────────────────────────────────────*/
PRINT '';
PRINT '══════════════════════════════════════════════════════════';
PRINT 'VERIFICACIÓN FORMA 1 — sys.columns (nexus.inbox nuevas cols)';
PRINT '══════════════════════════════════════════════════════════';
SELECT
    c.name          AS columna,
    t.name          AS tipo,
    c.is_nullable   AS nullable,
    c.column_id
FROM sys.columns c
JOIN sys.types t ON c.user_type_id = t.user_type_id
WHERE c.object_id = OBJECT_ID('nexus.inbox')
  AND c.name IN ('source_event_id','correlation_id','causation_id','source_box_id')
ORDER BY c.column_id;

/* ────────────────────────────────────────────────────────────────────────────
   TRIPLE VERIFICACIÓN — FORMA 2: índices en sys.indexes
   ──────────────────────────────────────────────────────────────────────────*/
PRINT '';
PRINT '══════════════════════════════════════════════════════════';
PRINT 'VERIFICACIÓN FORMA 2 — sys.indexes (3 índices nuevos)';
PRINT '══════════════════════════════════════════════════════════';
SELECT
    OBJECT_NAME(i.object_id)   AS tabla,
    i.name                     AS indice,
    i.type_desc,
    i.is_unique,
    i.filter_definition
FROM sys.indexes i
WHERE i.name IN (
    'UQ_inbox_source_event_id',
    'UQ_dlq_event_id',
    'IX_event_bus_drain_seek'
)
ORDER BY tabla, indice;

/* ────────────────────────────────────────────────────────────────────────────
   TRIPLE VERIFICACIÓN — FORMA 3: funcional con dato real
   ──────────────────────────────────────────────────────────────────────────*/
PRINT '';
PRINT '══════════════════════════════════════════════════════════';
PRINT 'VERIFICACIÓN FORMA 3 — consulta funcional (dato real)';
PRINT '══════════════════════════════════════════════════════════';

-- La única fila existente en inbox debe sobrevivir intacta,
-- con las nuevas columnas en NULL (no se tocaron filas existentes)
SELECT
    id,
    status,
    recipient_type,
    source_event_id,    -- debe ser NULL (recién añadida)
    correlation_id,     -- debe ser NULL (recién añadida)
    causation_id,       -- debe ser NULL (recién añadida)
    source_box_id       -- debe ser NULL (recién añadida)
FROM nexus.inbox;

-- El event_bus con el índice drain seek debe resolver sin error
-- (simulamos el WHERE del drain sobre dato real)
SELECT TOP 1
    eb.id, eb.status, eb.source_box_id, eb.emitted_at
FROM nexus.event_bus eb WITH (INDEX(IX_event_bus_drain_seek))
WHERE eb.status IN ('pending','failed')
ORDER BY eb.emitted_at, eb.id;

PRINT '';
PRINT '========================================================';
PRINT 'C5_3a_MIGRACION_INBOX — FIN ' + CONVERT(VARCHAR,GETDATE(),120);
PRINT 'RESULTADO ESPERADO:';
PRINT '  FORMA 1 → 4 filas (source_event_id, correlation_id, causation_id, source_box_id)';
PRINT '  FORMA 2 → 3 filas (UQ_inbox_source_event_id, UQ_dlq_event_id, IX_event_bus_drain_seek)';
PRINT '  FORMA 3 → fila inbox sin cambios, event_bus devuelve fila o 0 sin error';
PRINT '========================================================';


/*
================================================================================
  BLOQUE ROLLBACK (NO EJECUTAR salvo regresión — comentado)
================================================================================

-- Quitar índices primero (dependen de las columnas)
IF EXISTS (SELECT 1 FROM sys.indexes WHERE object_id = OBJECT_ID('nexus.inbox')
           AND name = 'UQ_inbox_source_event_id')
    DROP INDEX UQ_inbox_source_event_id ON nexus.inbox;

IF EXISTS (SELECT 1 FROM sys.indexes WHERE object_id = OBJECT_ID('nexus.dead_letter_queue')
           AND name = 'UQ_dlq_event_id')
    DROP INDEX UQ_dlq_event_id ON nexus.dead_letter_queue;

IF EXISTS (SELECT 1 FROM sys.indexes WHERE object_id = OBJECT_ID('nexus.event_bus')
           AND name = 'IX_event_bus_drain_seek')
    DROP INDEX IX_event_bus_drain_seek ON nexus.event_bus;

-- Quitar columna computada (después del índice)
IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('nexus.dead_letter_queue')
           AND name = 'event_id_key')
    ALTER TABLE nexus.dead_letter_queue DROP COLUMN event_id_key;

-- Quitar columnas de inbox
IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('nexus.inbox')
           AND name = 'source_box_id')
    ALTER TABLE nexus.inbox DROP COLUMN source_box_id;
IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('nexus.inbox')
           AND name = 'causation_id')
    ALTER TABLE nexus.inbox DROP COLUMN causation_id;
IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('nexus.inbox')
           AND name = 'correlation_id')
    ALTER TABLE nexus.inbox DROP COLUMN correlation_id;
IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('nexus.inbox')
           AND name = 'source_event_id')
    ALTER TABLE nexus.inbox DROP COLUMN source_event_id;

================================================================================
*/
