-- ============================================================================
-- FASE C5.2-FIX — Correcciones del red-team adversarial (anti-error)
-- Cierra: H1 (anti-tamper real), H2 (atomicidad+UNIQUE), H3 (hash determinista),
--         H8/H9 (validación caja activa / distinción no-existe vs sin-empresa).
-- Idempotente, reversible. Ejecutar con -I.
-- ============================================================================
USE PaverBD_STAGING;
GO
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
GO

-- H2: UNIQUE en module_name (red de seguridad contra duplicados por carrera)
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='UQ_clr_module_name' AND object_id=OBJECT_ID('dome_core.cupula_local_replica'))
  CREATE UNIQUE INDEX UQ_clr_module_name ON dome_core.cupula_local_replica(module_name);
GO

-- H1+H2+H3: sp_refresh reescrito — MERGE atómico + ORDER BY determinista
CREATE OR ALTER PROCEDURE dome_core.sp_refresh_local_replica
  @box_code VARCHAR(50)
AS
BEGIN
  SET NOCOUNT ON;
  -- H9: distinguir "no existe" de "inactiva/sin empresa"
  IF NOT EXISTS (SELECT 1 FROM nexus.boxes WHERE box_code=@box_code)
  BEGIN SELECT CAST(0 AS BIT) AS changed, CAST(NULL AS VARCHAR(64)) AS sync_hash, 'box_no_existe' AS nota; RETURN; END

  DECLARE @cid UNIQUEIDENTIFIER;
  SELECT @cid = company_id FROM nexus.boxes WHERE box_code=@box_code AND is_active=1;  -- H8: solo cajas activas
  IF @cid IS NULL
  BEGIN SELECT CAST(0 AS BIT) AS changed, CAST(NULL AS VARCHAR(64)) AS sync_hash, 'box_inactiva_o_sin_empresa' AS nota; RETURN; END

  -- H3: ORDER BY determinista para que el hash sea estable
  DECLARE @perms NVARCHAR(MAX) = ISNULL((
      SELECT p.permission_code, p.action_type, p.resource_type
      FROM dome_iam.company_roles cr
      JOIN dome_iam.role_permissions rp ON rp.role_id=cr.role_id AND rp.is_active=1
      JOIN dome_iam.permissions p ON p.id=rp.permission_id AND p.is_active=1
      WHERE cr.company_id=@cid
      GROUP BY p.permission_code, p.action_type, p.resource_type
      ORDER BY p.permission_code, p.action_type, p.resource_type
      FOR JSON PATH), '[]');
  DECLARE @rls NVARCHAR(MAX) = ISNULL((
      SELECT pol.name AS policy_name,
             OBJECT_SCHEMA_NAME(sp.target_object_id)+'.'+OBJECT_NAME(sp.target_object_id) AS tabla
      FROM sys.security_policies pol
      JOIN sys.security_predicates sp ON sp.object_id=pol.object_id
      WHERE pol.is_enabled=1
      GROUP BY pol.name, OBJECT_SCHEMA_NAME(sp.target_object_id)+'.'+OBJECT_NAME(sp.target_object_id)
      ORDER BY 1, 2
      FOR JSON PATH), '[]');
  DECLARE @hash VARCHAR(64) = CONVERT(VARCHAR(64), HASHBYTES('SHA2_256', @perms + @rls), 2);

  -- H2: MERGE atómico (HOLDLOCK) en vez de IF EXISTS/ELSE no atómico
  DECLARE @changed BIT = 0;
  MERGE dome_core.cupula_local_replica WITH (HOLDLOCK) AS t
  USING (SELECT @box_code AS mn) AS s ON t.module_name = s.mn
  WHEN MATCHED AND (t.sync_hash <> @hash OR t.is_stale = 1) THEN
    UPDATE SET permissions_snapshot=@perms, rls_policies=@rls,
               snapshot_version = t.snapshot_version + 1,
               last_synced=GETUTCDATE(), sync_timestamp=GETUTCDATE(),
               is_stale=0, replica_tamper=0, sync_hash=@hash
  WHEN MATCHED THEN
    UPDATE SET last_synced=GETUTCDATE(), is_stale=0
  WHEN NOT MATCHED THEN
    INSERT (replica_id, module_name, company_id, permissions_snapshot, rls_policies,
            last_synced, sync_hash, is_stale, sync_timestamp, replica_tamper, snapshot_version)
    VALUES (NEWID(), @box_code, @cid, @perms, @rls, GETUTCDATE(), @hash, 0, GETUTCDATE(), 0, 1);
  SET @changed = CASE WHEN @@ROWCOUNT>0 THEN 1 ELSE 0 END;
  SELECT @changed AS changed, @hash AS sync_hash, 'ok' AS nota;
END
GO

-- H1: NUEVO SP de verificación de integridad REAL (read-only, compara sin sobrescribir)
CREATE OR ALTER PROCEDURE dome_core.sp_verify_local_replica
  @box_code VARCHAR(50)
AS
BEGIN
  SET NOCOUNT ON;
  DECLARE @stored VARCHAR(64), @content VARCHAR(64), @cid UNIQUEIDENTIFIER, @cupula UNIQUEIDENTIFIER, @box_id UNIQUEIDENTIFIER;
  SELECT @stored = r.sync_hash,
         @content = CONVERT(VARCHAR(64), HASHBYTES('SHA2_256', r.permissions_snapshot + r.rls_policies), 2),
         @cid = r.company_id
  FROM dome_core.cupula_local_replica r WHERE r.module_name=@box_code;
  IF @stored IS NULL BEGIN SELECT 'no_replica' AS resultado; RETURN; END

  SELECT @box_id=id, @cupula=cupula_scope_id FROM nexus.boxes WHERE box_code=@box_code;

  IF @stored = @content
  BEGIN
    SELECT 'OK' AS resultado, @stored AS hash;  -- íntegro
  END
  ELSE
  BEGIN
    -- MANIPULACIÓN detectada: marcar y registrar (NO sobrescribir el hash)
    UPDATE dome_core.cupula_local_replica SET replica_tamper=1, is_stale=1 WHERE module_name=@box_code;
    INSERT INTO dome_core.cupula_failover_log (cupula_id, trigger_level, root_cause, is_resolved, box_id)
    VALUES (@cupula, 'CRITICAL', 'SNAPSHOT_TAMPER', 0, @box_id);
    SELECT 'TAMPER' AS resultado, @stored AS hash_guardado, @content AS hash_real;
  END
END
GO

-- H8: heartbeat valida que la caja esté activa
CREATE OR ALTER PROCEDURE dome_core.sp_record_box_heartbeat
  @box_code VARCHAR(50),
  @status VARCHAR(20) = 'UP',     -- CHECK: UP|DEGRADED|DOWN|SYNCING
  @lag_ms INT = 0,
  @clock_skew_ms INT = NULL
AS
BEGIN
  SET NOCOUNT ON;
  DECLARE @box_id UNIQUEIDENTIFIER, @cid UNIQUEIDENTIFIER, @cupula UNIQUEIDENTIFIER;
  SELECT @box_id=id, @cid=company_id, @cupula=cupula_scope_id
  FROM nexus.boxes WHERE box_code=@box_code AND is_active=1;  -- H8
  IF @box_id IS NULL RETURN;
  INSERT INTO dome_core.cupula_health_log
    (health_id, cupula_id, module_name, company_id, status, lag_ms, heartbeat_timestamp, box_id, clock_skew_ms, last_check)
  VALUES (NEWID(), @cupula, @box_code, @cid, @status, @lag_ms, GETUTCDATE(), @box_id, @clock_skew_ms, GETUTCDATE());
  UPDATE nexus.boxes SET last_hub_heartbeat_utc=GETUTCDATE() WHERE id=@box_id;
END
GO

PRINT '✓ C5.2-FIX aplicado (H1,H2,H3,H8,H9)';
GO

/* ROLLBACK: DROP INDEX UQ_clr_module_name ON dome_core.cupula_local_replica;
   DROP PROCEDURE dome_core.sp_verify_local_replica; (refresh/heartbeat: CREATE OR ALTER previo) */
