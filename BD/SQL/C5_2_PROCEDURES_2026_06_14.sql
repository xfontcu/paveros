-- ============================================================================
-- FASE C5.2 — Procedimientos del motor de la cúpula (lógica pesada en SQL)
-- El worker Python será un orquestador fino que llama a estos SPs (patrón
-- igual que event_worker -> nexus.sp_process_pending_events).
-- Idempotentes (CREATE OR ALTER), reversibles (DROP PROCEDURE). Ejecutar con -I.
-- ============================================================================
USE PaverBD_STAGING;
GO
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
GO

-- ----------------------------------------------------------------------------
-- SP 1: refrescar el snapshot offline de UNA caja (regenera permisos+RLS, hash, versión)
-- ----------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE dome_core.sp_refresh_local_replica
  @box_code VARCHAR(50)
AS
BEGIN
  SET NOCOUNT ON;
  DECLARE @cid UNIQUEIDENTIFIER, @perms NVARCHAR(MAX), @rls NVARCHAR(MAX), @hash VARCHAR(64), @changed BIT = 0;

  SELECT @cid = company_id FROM nexus.boxes WHERE box_code = @box_code;
  IF @cid IS NULL BEGIN SELECT CAST(0 AS BIT) AS changed, CAST(NULL AS VARCHAR(64)) AS sync_hash, 'box_no_existe' AS nota; RETURN; END

  SET @perms = (SELECT DISTINCT p.permission_code, p.action_type, p.resource_type
                FROM dome_iam.company_roles cr
                JOIN dome_iam.role_permissions rp ON rp.role_id = cr.role_id AND rp.is_active = 1
                JOIN dome_iam.permissions p ON p.id = rp.permission_id AND p.is_active = 1
                WHERE cr.company_id = @cid FOR JSON PATH);
  SET @perms = ISNULL(@perms, '[]');

  SET @rls = (SELECT DISTINCT pol.name AS policy_name,
                     OBJECT_SCHEMA_NAME(sp.target_object_id)+'.'+OBJECT_NAME(sp.target_object_id) AS tabla
              FROM sys.security_policies pol
              JOIN sys.security_predicates sp ON sp.object_id = pol.object_id
              WHERE pol.is_enabled = 1 FOR JSON PATH);
  SET @rls = ISNULL(@rls, '[]');

  SET @hash = CONVERT(VARCHAR(64), HASHBYTES('SHA2_256', @perms + @rls), 2);

  IF EXISTS (SELECT 1 FROM dome_core.cupula_local_replica WHERE module_name = @box_code)
  BEGIN
    UPDATE dome_core.cupula_local_replica
       SET permissions_snapshot = @perms, rls_policies = @rls,
           snapshot_version = snapshot_version + 1,
           last_synced = GETUTCDATE(), sync_timestamp = GETUTCDATE(),
           is_stale = 0, replica_tamper = 0, sync_hash = @hash
     WHERE module_name = @box_code AND (sync_hash <> @hash OR is_stale = 1);
    SET @changed = @@ROWCOUNT;
    IF @changed = 0
      UPDATE dome_core.cupula_local_replica SET last_synced = GETUTCDATE(), is_stale = 0 WHERE module_name = @box_code;
  END
  ELSE
  BEGIN
    INSERT INTO dome_core.cupula_local_replica
      (replica_id, module_name, company_id, permissions_snapshot, rls_policies,
       last_synced, sync_hash, is_stale, sync_timestamp, replica_tamper, snapshot_version)
    VALUES (NEWID(), @box_code, @cid, @perms, @rls,
       GETUTCDATE(), @hash, 0, GETUTCDATE(), 0, 1);
    SET @changed = 1;
  END

  SELECT @changed AS changed, @hash AS sync_hash;
END
GO

-- ----------------------------------------------------------------------------
-- SP 2: registrar latido de UNA caja (salud) + actualizar last_hub_heartbeat_utc
-- ----------------------------------------------------------------------------
-- status permitido (CHECK): UP | DEGRADED | DOWN | SYNCING
-- mapeo estado lógico -> ONLINE=UP, DEGRADED=DEGRADED, OFFLINE=DOWN, RECONNECTING=SYNCING
CREATE OR ALTER PROCEDURE dome_core.sp_record_box_heartbeat
  @box_code VARCHAR(50),
  @status VARCHAR(20) = 'UP',
  @lag_ms INT = 0,
  @clock_skew_ms INT = NULL
AS
BEGIN
  SET NOCOUNT ON;
  DECLARE @box_id UNIQUEIDENTIFIER, @cid UNIQUEIDENTIFIER, @cupula UNIQUEIDENTIFIER;
  SELECT @box_id = id, @cid = company_id, @cupula = cupula_scope_id FROM nexus.boxes WHERE box_code = @box_code;
  IF @box_id IS NULL RETURN;

  INSERT INTO dome_core.cupula_health_log
    (health_id, cupula_id, module_name, company_id, status, lag_ms, heartbeat_timestamp, box_id, clock_skew_ms, last_check)
  VALUES (NEWID(), @cupula, @box_code, @cid, @status, @lag_ms, GETUTCDATE(), @box_id, @clock_skew_ms, GETUTCDATE());

  UPDATE nexus.boxes SET last_hub_heartbeat_utc = GETUTCDATE() WHERE id = @box_id;
END
GO

PRINT '✓ C5.2: sp_refresh_local_replica + sp_record_box_heartbeat creados';
GO

/* ROLLBACK:
   DROP PROCEDURE dome_core.sp_refresh_local_replica;
   DROP PROCEDURE dome_core.sp_record_box_heartbeat;
*/
