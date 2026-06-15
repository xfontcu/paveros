-- ============================================================================
-- FASE C1 — Activación cúpula/cajas: jerarquía (parent_box_id) + hubs
-- Determinista (deriva del box_code), idempotente, reversible. Solo metadatos de cajas.
-- STAGING. Nada de datos de negocio.
-- ============================================================================
USE PaverBD_STAGING;
GO
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;   -- necesario: nexus.boxes tiene trigger de auditoría
SET ANSI_NULLS ON;
GO

-- 0. BACKUP previo (rollback exacto)
IF OBJECT_ID('dbo.boxes_activation_backup') IS NULL
  SELECT id, parent_box_id, is_hub, ready_for_reads, GETUTCDATE() AS backed_up_at
  INTO dbo.boxes_activation_backup
  FROM nexus.boxes;
PRINT 'Backup previo en dbo.boxes_activation_backup: ' + CAST((SELECT COUNT(*) FROM dbo.boxes_activation_backup) AS VARCHAR) + ' filas';
GO

-- Ejecución (UNA sola tanda; ejecutar con sqlcmd -I o SSMS). IDs por SET, no subconsulta.
DECLARE @grupo UNIQUEIDENTIFIER, @com20 UNIQUEIDENTIFIER, @com30 UNIQUEIDENTIFIER, @com40 UNIQUEIDENTIFIER;
SELECT @grupo = id FROM nexus.boxes WHERE box_code='BOX-GRO-10';
SELECT @com20 = id FROM nexus.boxes WHERE box_code='BOX-COM-20';
SELECT @com30 = id FROM nexus.boxes WHERE box_code='BOX-COM-30';
SELECT @com40 = id FROM nexus.boxes WHERE box_code='BOX-COM-40';
-- 1. Grupo = raíz + hub
UPDATE nexus.boxes SET parent_box_id = NULL, is_hub = 1 WHERE id = @grupo;
-- 2. Empresas → padre = grupo, hub de su Factory
UPDATE nexus.boxes SET parent_box_id = @grupo, is_hub = 1 WHERE box_code IN ('BOX-COM-20','BOX-COM-30','BOX-COM-40');
-- 3. Departamentos → padre = su empresa, hoja (no hub)
UPDATE nexus.boxes SET parent_box_id = @com20, is_hub = 0 WHERE box_code LIKE 'BOX-DEP-20-%';
UPDATE nexus.boxes SET parent_box_id = @com30, is_hub = 0 WHERE box_code LIKE 'BOX-DEP-30-%';
UPDATE nexus.boxes SET parent_box_id = @com40, is_hub = 0 WHERE box_code LIKE 'BOX-DEP-40-%';
-- 4. ready_for_reads = 1 en cajas activas
UPDATE nexus.boxes SET ready_for_reads = 1 WHERE is_active = 1;
-- 5. VERIFICACIÓN (FORMA real)
SELECT
  (SELECT COUNT(*) FROM nexus.boxes WHERE parent_box_id IS NULL)                     AS raices_esperado_1,
  (SELECT COUNT(*) FROM nexus.boxes WHERE is_hub=1)                                  AS hubs_esperado_4,
  (SELECT COUNT(*) FROM nexus.boxes WHERE box_code LIKE 'BOX-DEP-%' AND parent_box_id IS NULL) AS deptos_sin_padre_esperado_0,
  (SELECT COUNT(*) FROM nexus.boxes WHERE ready_for_reads=1)                         AS ready_reads,
  (SELECT COUNT(*) FROM nexus.boxes)                                                 AS total;
-- Detalle jerarquía
SELECT b.box_code, b.box_name, b.is_hub, p.box_code AS padre
FROM nexus.boxes b LEFT JOIN nexus.boxes p ON p.id=b.parent_box_id
ORDER BY b.scope_type, b.box_code;
GO

PRINT '=== C1 FIN (revisar que raices=1, hubs=4, deptos_sin_padre=0) ===';
GO

/* ROLLBACK exacto:
   UPDATE b SET b.parent_box_id=k.parent_box_id, b.is_hub=k.is_hub, b.ready_for_reads=k.ready_for_reads
   FROM nexus.boxes b JOIN dbo.boxes_activation_backup k ON k.id=b.id;
   DROP TABLE dbo.boxes_activation_backup;
*/
