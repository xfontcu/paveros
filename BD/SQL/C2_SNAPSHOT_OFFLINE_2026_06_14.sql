-- ============================================================================
-- FASE C2 — Poblar cupula_local_replica: snapshot OFFLINE por caja-departamento
-- Granularidad v1: por departamento de empresa (52 cajas). Grano fino (rol/puesto) después.
-- Cada snapshot = permisos efectivos de su empresa + políticas RLS vigentes + hash.
-- Idempotente (regenera), reversible (es CACHÉ: DELETE). Ejecutar con sqlcmd -I o SSMS.
-- ============================================================================
USE PaverBD_STAGING;
GO
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;

-- 0. Limpiar snapshots de departamento previos (idempotencia) — solo los que gestiona C2
DELETE FROM dome_core.cupula_local_replica WHERE module_name LIKE 'BOX-DEP-%';

-- 1. RLS vigente (global, igual para todas las cajas): lista de políticas activas + tabla
DECLARE @rls NVARCHAR(MAX) = (
  SELECT DISTINCT pol.name AS policy_name,
         OBJECT_SCHEMA_NAME(sp.target_object_id)+'.'+OBJECT_NAME(sp.target_object_id) AS tabla
  FROM sys.security_policies pol
  JOIN sys.security_predicates sp ON sp.object_id = pol.object_id
  WHERE pol.is_enabled = 1
  FOR JSON PATH
);

-- 2. Por cada caja-departamento: snapshot con permisos de SU empresa
DECLARE @box_code VARCHAR(50), @cid UNIQUEIDENTIFIER, @perms NVARCHAR(MAX), @hash VARCHAR(64);
DECLARE cur CURSOR LOCAL FAST_FORWARD FOR
  SELECT box_code, company_id FROM nexus.boxes WHERE box_code LIKE 'BOX-DEP-%' AND is_active = 1;
OPEN cur;
FETCH NEXT FROM cur INTO @box_code, @cid;
WHILE @@FETCH_STATUS = 0
BEGIN
  -- permisos efectivos de la empresa (company_roles -> role_permissions -> permissions)
  SET @perms = (
    SELECT DISTINCT p.permission_code, p.action_type, p.resource_type
    FROM dome_iam.company_roles cr
    JOIN dome_iam.role_permissions rp ON rp.role_id = cr.role_id AND rp.is_active = 1
    JOIN dome_iam.permissions p ON p.id = rp.permission_id AND p.is_active = 1
    WHERE cr.company_id = @cid
    FOR JSON PATH
  );
  SET @perms = ISNULL(@perms, '[]');
  SET @hash = CONVERT(VARCHAR(64), HASHBYTES('SHA2_256', @perms + ISNULL(@rls,'[]')), 2);

  INSERT INTO dome_core.cupula_local_replica
    (replica_id, module_name, company_id, permissions_snapshot, rls_policies, last_synced, sync_hash, is_stale, sync_timestamp)
  VALUES
    (NEWID(), @box_code, @cid, @perms, ISNULL(@rls,'[]'), GETUTCDATE(), @hash, 0, GETUTCDATE());

  FETCH NEXT FROM cur INTO @box_code, @cid;
END
CLOSE cur; DEALLOCATE cur;

-- 3. VERIFICACIÓN (FORMA real)
SELECT
  (SELECT COUNT(*) FROM dome_core.cupula_local_replica WHERE module_name LIKE 'BOX-DEP-%') AS snapshots_dept,
  (SELECT COUNT(*) FROM nexus.boxes WHERE box_code LIKE 'BOX-DEP-%' AND is_active=1)         AS deptos_activos,
  (SELECT COUNT(*) FROM dome_core.cupula_local_replica WHERE module_name LIKE 'BOX-DEP-%' AND is_stale=0) AS no_stale,
  (SELECT COUNT(*) FROM dome_core.cupula_local_replica WHERE module_name LIKE 'BOX-DEP-%' AND (sync_hash IS NULL OR LEN(sync_hash)<>64)) AS hash_malos_esp0;

-- 4. Verificación de integridad del hash en 1 muestra (recomputa y compara)
SELECT TOP 1 module_name,
  CASE WHEN sync_hash = CONVERT(VARCHAR(64), HASHBYTES('SHA2_256', permissions_snapshot + rls_policies), 2)
       THEN 'HASH OK' ELSE 'HASH MISMATCH' END AS verif_hash,
  LEFT(permissions_snapshot, 200) AS muestra_permisos
FROM dome_core.cupula_local_replica WHERE module_name LIKE 'BOX-DEP-%' ORDER BY module_name;
GO

/* ROLLBACK (es caché regenerable):
   DELETE FROM dome_core.cupula_local_replica WHERE module_name LIKE 'BOX-DEP-%';
*/
