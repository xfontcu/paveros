SET NOCOUNT ON; SET QUOTED_IDENTIFIER ON;
-- company_roles por empresa + snapshots y su tamaño de permisos por empresa
SELECT c.box_name AS empresa, c.company_id,
  (SELECT COUNT(*) FROM dome_iam.company_roles cr WHERE cr.company_id=c.company_id) AS company_roles,
  (SELECT COUNT(*) FROM dome_core.cupula_local_replica r WHERE r.company_id=c.company_id AND r.module_name LIKE 'BOX-DEP-%') AS snapshots_dept,
  (SELECT MIN(LEN(r.permissions_snapshot)) FROM dome_core.cupula_local_replica r WHERE r.company_id=c.company_id AND r.module_name LIKE 'BOX-DEP-%') AS min_len_perms,
  (SELECT MAX(LEN(r.permissions_snapshot)) FROM dome_core.cupula_local_replica r WHERE r.company_id=c.company_id AND r.module_name LIKE 'BOX-DEP-%') AS max_len_perms
FROM nexus.boxes c
WHERE c.box_code IN ('BOX-COM-20','BOX-COM-30','BOX-COM-40')
ORDER BY c.box_name;
