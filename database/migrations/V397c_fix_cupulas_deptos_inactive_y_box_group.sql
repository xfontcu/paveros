/*
================================================================================
  PaverOS - Migracion V397c - Fix 5 boxes huerfanas restantes
================================================================================
  Numero:      V397c
  Nombre:      fix_cupulas_deptos_inactive_y_box_group
  Fecha:       2026-05-21
  Autores:     Opus (cero parches)
  ADR:         ADR-009 + ADR-008

  Tras V397b quedaron 5 boxes huerfanas:

  4 boxes scope='department' apuntan a deptos REALES pero con is_active=0
  (Ingenieria y Mantenimiento de Relem y Fontime — son compartidos con Paver
  segun memoria [[project-paveros-estructura-organizativa]]).
  Mi V397b solo proceso departments is_active=1, salto estos 4.

  1 box scope='group' (BOX-GRO-10) apunta al Grupo Paver. Tras cambio
  scope_type GROUP del V397b, no se reconecto porque el UPDATE de V397b
  solo procesaba scope='company'.

  Plan V397c:
  1. Insertar cupulas DEPARTMENT para los 4 deptos inactive (asociadas
     a su empresa real Relem/Fontime). Marcadas como cupulas operativas
     aunque el depto este is_active=0: la caja sigue activa y necesita scope.
  2. Reconectar las 4 boxes a sus nuevas cupulas.
  3. Reconectar BOX-GRO-10 a la cupula GROUP (Grupo Paver).

  Esperado post-V397c:
    - nexus.boxes 38/38 con cupula valida (0 huerfanas)
    - INV-CUPULA-FK = 0 violations
    - dome_core.cupula_scopes: +4 cupulas DEPARTMENT = 56 totales
================================================================================
*/

SET XACT_ABORT ON;
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

BEGIN TRY
    BEGIN TRANSACTION;

    PRINT '==> V397c inicio';

    -- 1. INSERT cupulas DEPARTMENT para deptos inactive con caja activa
    INSERT INTO dome_core.cupula_scopes
        (id, scope_type, scope_id, scope_name, parent_scope_id, company_id,
         is_active, created_at, modified_at, created_by, modified_by,
         simulation_reason)
    SELECT
        NEWID(), 'DEPARTMENT', d.id,
        d.name + N' (depto inactive, caja activa)',
        company_cupula.id,
        d.company_id,
        1, SYSUTCDATETIME(), SYSUTCDATETIME(),
        'V397c_migration', 'V397c_migration',
        N'Depto is_active=0 pero su caja Nexus sigue activa (probable depto compartido entre empresas). V397c.'
    FROM box00_adn.departments d
    JOIN nexus.boxes b
        ON b.scope_id = d.id AND b.scope_type = 'department' AND b.is_active = 1
    JOIN dome_core.cupula_scopes company_cupula
        ON company_cupula.scope_type = 'COMPANY' AND company_cupula.scope_id = d.company_id
    WHERE d.is_active = 0
      AND NOT EXISTS (
          SELECT 1 FROM dome_core.cupula_scopes cs
          WHERE cs.scope_id = d.id AND cs.scope_type = 'DEPARTMENT'
      );
    DECLARE @inserted INT = @@ROWCOUNT;
    PRINT '   [OK] Cupulas DEPARTMENT (deptos inactive) insertadas: ' + CAST(@inserted AS VARCHAR(5));

    -- 2. Reconectar las 4 boxes department a sus nuevas cupulas
    UPDATE b
    SET b.cupula_scope_id = cs.id, b.modified_at = SYSUTCDATETIME()
    FROM nexus.boxes b
    JOIN dome_core.cupula_scopes cs
        ON cs.scope_type = 'DEPARTMENT' AND cs.scope_id = b.scope_id
    WHERE b.is_active = 1
      AND b.scope_type = 'department'
      AND EXISTS (
          SELECT 1 FROM dome_core.cupula_scopes existing
          LEFT JOIN dome_core.cupula_scopes cs2 ON cs2.id = b.cupula_scope_id
          WHERE cs2.id IS NULL  -- la cupula actual de la box NO existe (huerfana)
            AND existing.id = cs.id
      );
    DECLARE @box_dept_updated INT = @@ROWCOUNT;
    PRINT '   [OK] Boxes department reconectadas: ' + CAST(@box_dept_updated AS VARCHAR(5));

    -- 3. Reconectar BOX-GRO-10 (scope=group) a cupula GROUP Grupo Paver
    UPDATE b
    SET b.cupula_scope_id = cs.id, b.modified_at = SYSUTCDATETIME()
    FROM nexus.boxes b
    JOIN dome_core.cupula_scopes cs
        ON cs.scope_type = 'GROUP' AND cs.scope_id = b.scope_id
    WHERE b.is_active = 1
      AND b.scope_type = 'group';
    DECLARE @box_group_updated INT = @@ROWCOUNT;
    PRINT '   [OK] Boxes group reconectadas: ' + CAST(@box_group_updated AS VARCHAR(5));

    -- Verificacion: boxes huerfanas tras V397c
    DECLARE @orphan_boxes INT;
    SELECT @orphan_boxes = COUNT(*)
    FROM nexus.boxes b
    LEFT JOIN dome_core.cupula_scopes cs ON cs.id = b.cupula_scope_id
    WHERE b.is_active = 1 AND b.cupula_scope_id IS NOT NULL AND cs.id IS NULL;
    PRINT '';
    PRINT '   [INFO] Boxes huerfanas tras V397c: ' + CAST(@orphan_boxes AS VARCHAR(5));

    IF @orphan_boxes > 0
    BEGIN
        DECLARE @orphan_warn NVARCHAR(200) = N'V397c WARN: quedan ' + CAST(@orphan_boxes AS NVARCHAR(5)) + N' boxes huerfanas. Investigar.';
        RAISERROR(@orphan_warn, 10, 1);  -- severity 10 = warning, no aborta
    END

    -- Registrar V397c
    IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE script_name LIKE 'V397c%')
    BEGIN
        INSERT INTO dbo.migration_history
            (version, script_name, applied_by, applied_at, success, checksum)
        VALUES
            ('397.3',
             'V397c_fix_cupulas_deptos_inactive_y_box_group.sql',
             SYSTEM_USER,
             SYSDATETIME(),
             1,
             CONVERT(VARCHAR(64), HASHBYTES('SHA2_256', 'V397c_2026-05-21'), 2));
        PRINT '   [OK] Registrada en migration_history';
    END

    COMMIT TRANSACTION;
    PRINT '';
    PRINT '==> V397c COMPLETADA';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT '';
    PRINT '==> V397c FALLIDA. Error: ' + ERROR_MESSAGE();
    THROW;
END CATCH;
GO

PRINT '';
PRINT '==> Smoke INV-CUPULA-FK:';
EXEC dbo.sp_check_all_invariants;
GO
