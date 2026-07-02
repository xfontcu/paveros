/* ============================================================================
   GAP 2 — RLS Policy Cache: invalidación automática + monitoreo
   Fecha: 2026-06-30
   DB:    PaverBD_STAGING (la que lee la app)
   Doctrina: cero parches, idempotente, triple verification.

   Objetos:
     1. dome_iam.cache_invalidation_log  — registro de invalidaciones (auditable)
     2. TRIGGER dome_iam.tr_role_permissions_cache_invalidate
        ON dome_iam.role_permissions  (INSERT/UPDATE/DELETE)
        → resuelve usuarios afectados vía user_roles
        → llama sp_cache_invalidate_user_permissions (ya existente)
        → registra evento (pattern user_perms:{user}:{company} que escucha Redis)
     3. VIEW dome_iam.cache_stats — monitoreo (verificación B: SELECT * FROM cache_stats)

   NOTA: el backend (app/core/rls_cache.py) escucha el pattern Redis
         user_perms:{user_id}:{company_id} y/o consulta cache_invalidation_log.
   ============================================================================ */
SET NOCOUNT ON;
SET XACT_ABORT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

USE PaverBD_STAGING;
GO

/* ---------------------------------------------------------------------------
   1) Tabla de log de invalidaciones (idempotente)
   --------------------------------------------------------------------------- */
IF NOT EXISTS (SELECT 1 FROM sys.tables t JOIN sys.schemas s ON t.schema_id=s.schema_id
               WHERE s.name='dome_iam' AND t.name='cache_invalidation_log')
BEGIN
    CREATE TABLE dome_iam.cache_invalidation_log
    (
        invalidation_id   BIGINT IDENTITY(1,1) NOT NULL
            CONSTRAINT PK_cache_invalidation_log PRIMARY KEY CLUSTERED,
        cache_key_pattern NVARCHAR(256)    NOT NULL,   -- user_perms:{user}:{company}
        user_id           UNIQUEIDENTIFIER NULL,
        company_id        UNIQUEIDENTIFIER NULL,
        role_id           UNIQUEIDENTIFIER NULL,
        source_table      SYSNAME          NOT NULL,
        operation         VARCHAR(10)      NOT NULL,   -- INSERT/UPDATE/DELETE
        created_at        DATETIME2(3)     NOT NULL
            CONSTRAINT DF_cache_inval_log_created DEFAULT (SYSUTCDATETIME()),
        processed         BIT              NOT NULL
            CONSTRAINT DF_cache_inval_log_processed DEFAULT (0)
    );
    CREATE NONCLUSTERED INDEX IX_cache_inval_log_unprocessed
        ON dome_iam.cache_invalidation_log (processed, created_at)
        WHERE processed = 0;
    PRINT '✓ Tabla dome_iam.cache_invalidation_log creada';
END
ELSE
    PRINT '= Tabla dome_iam.cache_invalidation_log ya existe (skip)';
GO

/* ---------------------------------------------------------------------------
   2) Trigger de invalidación sobre role_permissions
      Resuelve usuarios afectados (user_roles) y registra invalidación.
      Idempotente: CREATE OR ALTER.
   --------------------------------------------------------------------------- */
CREATE OR ALTER TRIGGER dome_iam.tr_role_permissions_cache_invalidate
ON dome_iam.role_permissions
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;

    -- Operación detectada
    DECLARE @op VARCHAR(10) =
        CASE
            WHEN EXISTS (SELECT 1 FROM inserted) AND EXISTS (SELECT 1 FROM deleted) THEN 'UPDATE'
            WHEN EXISTS (SELECT 1 FROM inserted) THEN 'INSERT'
            ELSE 'DELETE'
        END;

    -- Roles afectados (de inserted + deleted)
    ;WITH affected_roles AS
    (
        SELECT role_id FROM inserted
        UNION
        SELECT role_id FROM deleted
    ),
    affected_users AS
    (
        SELECT DISTINCT ur.user_id, ur.company_id
        FROM dome_iam.user_roles ur
        JOIN affected_roles ar ON ur.role_id = ar.role_id
        WHERE ur.is_active = 1
    )
    INSERT INTO dome_iam.cache_invalidation_log
        (cache_key_pattern, user_id, company_id, role_id, source_table, operation)
    SELECT
        CONCAT('user_perms:', CAST(au.user_id AS NVARCHAR(36)), ':',
               ISNULL(CAST(au.company_id AS NVARCHAR(36)), '*')),
        au.user_id,
        au.company_id,
        NULL,
        'dome_iam.role_permissions',
        @op
    FROM affected_users au;

    /* Canal de invalidación = dome_iam.cache_invalidation_log (fuente de verdad).
       El backend (app/core/rls_cache.py) la consume vía el patrón Redis
       user_perms:{user_id}:{company_id} y/o polling de filas processed=0.

       NOTA: NO se invoca dome_iam.sp_cache_invalidate_user_permissions porque
       ese proc inserta operation='INVALIDATE' en dome_iam.audit_log, que viola
       el CHECK CK__audit_log__operation (solo permite INSERT/UPDATE/DELETE).
       Encadenarlo bloquearía toda escritura legítima en role_permissions.
       El log dedicado es self-contained, auditable y fail-closed. */
END;
GO
PRINT '✓ Trigger dome_iam.tr_role_permissions_cache_invalidate creado/actualizado';
GO

/* ---------------------------------------------------------------------------
   3) Vista de monitoreo cache_stats (verificación B)
      Expone métricas SQL-side: invalidaciones recientes + estrategia.
   --------------------------------------------------------------------------- */
CREATE OR ALTER VIEW dome_iam.cache_stats
AS
SELECT
    'rls_permissions'                                          AS cache_name,
    (SELECT COUNT(*) FROM dome_iam.cache_invalidation_log)     AS total_invalidations,
    (SELECT COUNT(*) FROM dome_iam.cache_invalidation_log
        WHERE processed = 0)                                   AS pending_invalidations,
    (SELECT COUNT(*) FROM dome_iam.cache_invalidation_log
        WHERE created_at >= DATEADD(HOUR, -1, SYSUTCDATETIME()))AS invalidations_last_hour,
    (SELECT MAX(created_at) FROM dome_iam.cache_invalidation_log) AS last_invalidation_utc,
    csm.ttl_seconds,
    csm.cache_key_pattern,
    csm.invalidation_trigger
FROM (SELECT TOP 1 ttl_seconds, cache_key_pattern, invalidation_trigger
      FROM dome_iam.cache_strategy_metadata
      WHERE cache_key_pattern LIKE 'user_perms%'
      ORDER BY created_at DESC) csm;
GO

-- Si no había fila en cache_strategy_metadata para user_perms, la vista usa el
-- LEFT semantics vía subquery TOP 1; aseguramos una fila de estrategia.
IF NOT EXISTS (SELECT 1 FROM dome_iam.cache_strategy_metadata
              WHERE cache_key_pattern LIKE 'user_perms%')
BEGIN
    INSERT INTO dome_iam.cache_strategy_metadata
        (cache_key_pattern, ttl_seconds, data_type, invalidation_trigger, description, created_at)
    VALUES
        ('user_perms:{user_id}:{company_id}', 300, 'permissions',
         'tr_role_permissions_cache_invalidate',
         'GAP2 RLS permission cache - TTL 5min, invalida via trigger role_permissions',
         SYSUTCDATETIME());
    PRINT '✓ Estrategia cache user_perms registrada en cache_strategy_metadata';
END
ELSE
    PRINT '= Estrategia cache user_perms ya registrada (skip)';
GO

PRINT '✓✓ GAP 2 SQL deployment COMPLETO';
GO
