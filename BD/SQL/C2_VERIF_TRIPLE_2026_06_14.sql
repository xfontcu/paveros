SET NOCOUNT ON; SET QUOTED_IDENTIFIER ON;
-- FORMA 1: COMPLETITUD — cada caja-depto activa tiene EXACTAMENTE 1 snapshot
SELECT 'FORMA1_completitud' AS forma,
  (SELECT COUNT(*) FROM nexus.boxes b WHERE b.box_code LIKE 'BOX-DEP-%' AND b.is_active=1
     AND NOT EXISTS (SELECT 1 FROM dome_core.cupula_local_replica r WHERE r.module_name=b.box_code)) AS cajas_sin_snapshot_esp0,
  (SELECT COUNT(*) FROM (SELECT module_name FROM dome_core.cupula_local_replica
     WHERE module_name LIKE 'BOX-DEP-%' GROUP BY module_name HAVING COUNT(*)>1) d) AS duplicados_esp0;

-- FORMA 2: INTEGRIDAD — recomputar hash de las 48 y contar discrepancias
SELECT 'FORMA2_integridad' AS forma,
  SUM(CASE WHEN sync_hash = CONVERT(VARCHAR(64),HASHBYTES('SHA2_256', permissions_snapshot + rls_policies),2) THEN 0 ELSE 1 END) AS hashes_mal_esp0,
  COUNT(*) AS total_revisados
FROM dome_core.cupula_local_replica WHERE module_name LIKE 'BOX-DEP-%';

-- FORMA 3: CORRECTITUD — nº permisos del snapshot = nº permisos reales vivos, por empresa
WITH real_perms AS (
  SELECT cr.company_id, COUNT(DISTINCT p.permission_code) AS n_real
  FROM dome_iam.company_roles cr
  JOIN dome_iam.role_permissions rp ON rp.role_id=cr.role_id AND rp.is_active=1
  JOIN dome_iam.permissions p ON p.id=rp.permission_id AND p.is_active=1
  GROUP BY cr.company_id
),
snap AS (
  SELECT r.company_id, r.module_name,
         (SELECT COUNT(*) FROM OPENJSON(r.permissions_snapshot)) AS n_snapshot
  FROM dome_core.cupula_local_replica r WHERE r.module_name LIKE 'BOX-DEP-%'
)
SELECT 'FORMA3_correctitud' AS forma,
  SUM(CASE WHEN s.n_snapshot = rp.n_real THEN 0 ELSE 1 END) AS desajustes_esp0,
  COUNT(*) AS comparados
FROM snap s JOIN real_perms rp ON rp.company_id = s.company_id;
