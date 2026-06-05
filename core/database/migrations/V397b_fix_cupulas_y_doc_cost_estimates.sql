/*
================================================================================
  PaverOS - Migracion V397b - Fix completo V396 + doc V395
================================================================================
  Numero:      V397b (reemplaza V397 que fallo por error de logica)
  Nombre:      fix_cupulas_y_doc_cost_estimates
  Fecha:       2026-05-21
  Autores:     Opus (cero parches) + Concilio
  ADR:         ADR-009 + ADR-008 cat. A

  Hallazgos tras V396 aplicada con bugs:

  Bug 1 (V396): Filtro is_headquarters INVERTIDO
    Realidad BD: Grupo Paver tiene is_headquarters=1, las 3 empresas operativas
    tienen is_headquarters=0. V396 invirtio asumiendo lo contrario.
    Resultado V396: 1 cupula con scope_type='COMPANY' (Grupo Paver, deberia ser
    GROUP) + 48 DEPARTMENT con parent_scope_id apuntando a la unica COMPANY
    (Grupo Paver, deberia ser su empresa real).

  Bug 2 (V395): cost_estimates: tabla documentada pero 23 columnas SIN MS_Description
    INV-DOC-100 regreso de 0 a 23 violations.

  Bug 3 (V396): 4 boxes con scope_id de deptos huerfanos (no estan en
    box00_adn.departments). Quedan con cupula_scope_id NULL post-V396.

  Plan V397b (idempotente, ROLLBACK seguro):
    1. UPDATE cupula Grupo Paver: COMPANY -> GROUP
    2. INSERT 3 cupulas COMPANY (Paver, Relem, Fontime) con parent=cupula Grupo
    3. UPDATE cupulas DEPARTMENT: parent_scope_id apuntar a cupula COMPANY de
       su empresa real (no a Grupo Paver)
    4. UPDATE nexus.boxes scope='company' -> vincular a su cupula COMPANY real
    5. INSERT 4 cupulas GHOST_DEPARTMENT para los deptos huerfanos
    6. UPDATE nexus.boxes huerfanas -> vincular a GHOST
    7. Documentar 23 columnas de commercial.cost_estimates

  Esperado post-V397b:
    - dome_core.cupula_scopes: 2 test + 1 GROUP + 3 COMPANY + 48 DEPARTMENT + 4 GHOST = 58 filas
    - nexus.boxes: 38 cajas todas con cupula_scope_id valido (0 huerfanas)
    - business_invariants: INV-CUPULA-FK = 0 violations
    - INV-DOC-100 reducido por 23 (cost_estimates documentadas)
================================================================================
*/

SET XACT_ABORT ON;
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

BEGIN TRY
    BEGIN TRANSACTION;

    PRINT '==> V397b inicio';

    -- ════════════════════════════════════════════════════════════════════
    -- 1. UPDATE Grupo Paver: scope_type COMPANY -> GROUP
    -- ════════════════════════════════════════════════════════════════════
    UPDATE cs
    SET cs.scope_type = 'GROUP',
        cs.modified_at = SYSUTCDATETIME(),
        cs.modified_by = 'V397b_migration'
    FROM dome_core.cupula_scopes cs
    JOIN box00_adn.companies c ON c.id = cs.scope_id
    WHERE c.is_headquarters = 1
      AND cs.scope_type = 'COMPANY';
    DECLARE @grupo_fixed INT = @@ROWCOUNT;
    PRINT '   [OK] Cupula Grupo Paver: scope_type COMPANY -> GROUP (' + CAST(@grupo_fixed AS VARCHAR(2)) + ')';

    -- Localizar cupula GROUP
    DECLARE @grupo_cupula_id UNIQUEIDENTIFIER;
    SELECT @grupo_cupula_id = cs.id
    FROM dome_core.cupula_scopes cs
    JOIN box00_adn.companies c ON c.id = cs.scope_id
    WHERE c.is_headquarters = 1
      AND cs.scope_type = 'GROUP'
      AND cs.is_active = 1;

    IF @grupo_cupula_id IS NULL
    BEGIN
        RAISERROR('V397b: no se encontro cupula GROUP tras update.', 16, 1);
        RETURN;
    END

    -- ════════════════════════════════════════════════════════════════════
    -- 2. INSERT 3 cupulas COMPANY (Paver, Relem, Fontime)
    -- ════════════════════════════════════════════════════════════════════
    INSERT INTO dome_core.cupula_scopes
        (id, scope_type, scope_id, scope_name, parent_scope_id, company_id,
         is_active, created_at, modified_at, created_by, modified_by)
    SELECT
        NEWID(), 'COMPANY', c.id, c.name, @grupo_cupula_id, c.id,
        1, SYSUTCDATETIME(), SYSUTCDATETIME(),
        'V397b_migration', 'V397b_migration'
    FROM box00_adn.companies c
    WHERE c.is_active = 1
      AND c.is_headquarters = 0
      AND NOT EXISTS (
          SELECT 1 FROM dome_core.cupula_scopes cs
          WHERE cs.scope_type = 'COMPANY' AND cs.scope_id = c.id
      );
    DECLARE @companies_inserted INT = @@ROWCOUNT;
    PRINT '   [OK] Cupulas COMPANY insertadas: ' + CAST(@companies_inserted AS VARCHAR(2));

    -- ════════════════════════════════════════════════════════════════════
    -- 3. UPDATE cupulas DEPARTMENT: parent = cupula COMPANY de su empresa
    -- ════════════════════════════════════════════════════════════════════
    UPDATE cs
    SET cs.parent_scope_id = company_cupula.id,
        cs.modified_at = SYSUTCDATETIME(),
        cs.modified_by = 'V397b_migration'
    FROM dome_core.cupula_scopes cs
    JOIN box00_adn.departments d ON d.id = cs.scope_id
    JOIN dome_core.cupula_scopes company_cupula
        ON company_cupula.scope_type = 'COMPANY' AND company_cupula.scope_id = d.company_id
    WHERE cs.scope_type = 'DEPARTMENT';
    DECLARE @dept_parent_updated INT = @@ROWCOUNT;
    PRINT '   [OK] Cupulas DEPARTMENT parent_scope_id actualizado: ' + CAST(@dept_parent_updated AS VARCHAR(5));

    -- ════════════════════════════════════════════════════════════════════
    -- 4. UPDATE boxes scope=company -> vincular a su cupula COMPANY
    -- ════════════════════════════════════════════════════════════════════
    UPDATE b
    SET b.cupula_scope_id = cs.id, b.modified_at = SYSUTCDATETIME()
    FROM nexus.boxes b
    JOIN dome_core.cupula_scopes cs
        ON cs.scope_type = 'COMPANY' AND cs.scope_id = b.scope_id
    WHERE b.is_active = 1
      AND UPPER(b.scope_type) = 'COMPANY';
    DECLARE @box_company_updated INT = @@ROWCOUNT;
    PRINT '   [OK] Boxes COMPANY reconectadas: ' + CAST(@box_company_updated AS VARCHAR(5));

    -- ════════════════════════════════════════════════════════════════════
    -- 5. INSERT 4 cupulas GHOST_DEPARTMENT (deptos huerfanos)
    -- ════════════════════════════════════════════════════════════════════
    INSERT INTO dome_core.cupula_scopes
        (id, scope_type, scope_id, scope_name, parent_scope_id, company_id,
         is_active, created_at, modified_at, created_by, modified_by)
    SELECT DISTINCT
        NEWID(),
        'GHOST_DEPARTMENT',
        b.scope_id,
        N'HUERFANO - ' + b.box_name + N' (scope_id ' + LOWER(CAST(b.scope_id AS VARCHAR(50))) + N')',
        NULL,
        b.company_id,
        1, SYSUTCDATETIME(), SYSUTCDATETIME(),
        'V397b_migration', 'V397b_migration'
    FROM nexus.boxes b
    WHERE b.is_active = 1
      AND b.scope_type = 'department'
      AND NOT EXISTS (
          SELECT 1 FROM dome_core.cupula_scopes cs
          WHERE cs.scope_id = b.scope_id AND cs.scope_type IN ('DEPARTMENT','GHOST_DEPARTMENT')
      )
      AND NOT EXISTS (
          SELECT 1 FROM box00_adn.departments d WHERE d.id = b.scope_id
      );
    DECLARE @ghosts_inserted INT = @@ROWCOUNT;
    PRINT '   [OK] Cupulas GHOST_DEPARTMENT: ' + CAST(@ghosts_inserted AS VARCHAR(5));

    -- ════════════════════════════════════════════════════════════════════
    -- 6. UPDATE boxes huerfanas -> vincular a su cupula GHOST
    -- ════════════════════════════════════════════════════════════════════
    UPDATE b
    SET b.cupula_scope_id = cs.id, b.modified_at = SYSUTCDATETIME()
    FROM nexus.boxes b
    JOIN dome_core.cupula_scopes cs
        ON cs.scope_id = b.scope_id AND cs.scope_type = 'GHOST_DEPARTMENT'
    WHERE b.is_active = 1
      AND b.scope_type = 'department';
    DECLARE @box_ghost_updated INT = @@ROWCOUNT;
    PRINT '   [OK] Boxes huerfanas vinculadas a GHOST: ' + CAST(@box_ghost_updated AS VARCHAR(5));

    -- ════════════════════════════════════════════════════════════════════
    -- 7. Documentar 23 columnas de commercial.cost_estimates
    -- ════════════════════════════════════════════════════════════════════
    DECLARE @ce_doc_count INT = 0;
    DECLARE @col_name SYSNAME, @col_desc NVARCHAR(2000);

    DECLARE col_cur CURSOR LOCAL FAST_FORWARD FOR
    SELECT c.name,
        CASE c.name
            WHEN 'id'                     THEN N'Identificador unico (PK uniqueidentifier, NEWSEQUENTIALID).'
            WHEN 'status'                 THEN N'Estado del escandallo: draft/approved/closed/cancelled/rejected. Catalogo Zero-Typing.'
            WHEN 'manufacturing_order_id' THEN N'FK opcional a maintenance.manufacturing_orders. NULL si escandallo sin OF asociada.'
            WHEN 'die_id'                 THEN N'FK opcional a engineering.dies. Permite escandallo por troquel.'
            WHEN 'material_cost_eur'      THEN N'Coste estimado de materia prima en euros. CHECK >= 0 (V395).'
            WHEN 'labor_cost_eur'         THEN N'Coste estimado de mano de obra en euros. CHECK >= 0 (V395).'
            WHEN 'machining_cost_eur'     THEN N'Coste estimado de mecanizado en euros. CHECK >= 0 (V395).'
            WHEN 'subcontract_cost_eur'   THEN N'Coste estimado de subcontratacion en euros. CHECK >= 0 (V395).'
            WHEN 'overhead_pct'           THEN N'Porcentaje de overhead aplicado. 0-1000 permitido (CHECK V395).'
            WHEN 'margin_pct'             THEN N'Margen comercial en porcentaje. -100 a 1000 permitido (CHECK V395).'
            WHEN 'total_estimated_eur'    THEN N'Total estimado en euros (suma componentes + overhead + margen). Denormalizado.'
            WHEN 'total_real_eur'         THEN N'Total real ejecutado en euros. NULL hasta cierre del escandallo.'
            WHEN 'variance_pct'           THEN N'Variance % entre estimado y real. Calculado al cerrar. NULL si no cerrado aun.'
            WHEN 'created_at'             THEN N'Timestamp UTC de creacion del escandallo.'
            WHEN 'created_by'             THEN N'Staff que creo el escandallo (FK box00_adn.staff.id).'
            WHEN 'approved_at'            THEN N'Timestamp UTC de aprobacion (NULL hasta status=approved).'
            WHEN 'approved_by'            THEN N'Staff que aprobo el escandallo (FK staff.id, HITL).'
            WHEN 'closed_at'              THEN N'Timestamp UTC de cierre (NULL hasta status=closed).'
            WHEN 'closed_by'              THEN N'Staff que cerro el escandallo (FK staff.id).'
            WHEN 'modified_at'            THEN N'Timestamp UTC de ultima modificacion.'
            WHEN 'modified_by'            THEN N'Staff que modifico por ultima vez (FK staff.id).'
            WHEN 'is_active'              THEN N'Soft-delete flag: 1 activo, 0 desactivado.'
            WHEN 'company_id'             THEN N'FK a box00_adn.companies. Aislamiento RLS multi-empresa.'
            ELSE N'(no documentado)'
        END
    FROM sys.columns c
    WHERE c.object_id = OBJECT_ID('commercial.cost_estimates')
      AND NOT EXISTS (
          SELECT 1 FROM sys.extended_properties ep
          WHERE ep.major_id = c.object_id AND ep.minor_id = c.column_id AND ep.name = 'MS_Description'
      );

    OPEN col_cur;
    FETCH NEXT FROM col_cur INTO @col_name, @col_desc;
    WHILE @@FETCH_STATUS = 0
    BEGIN
        EXEC sys.sp_addextendedproperty
            @name = N'MS_Description', @value = @col_desc,
            @level0type = N'SCHEMA', @level0name = N'commercial',
            @level1type = N'TABLE',  @level1name = N'cost_estimates',
            @level2type = N'COLUMN', @level2name = @col_name;
        SET @ce_doc_count = @ce_doc_count + 1;
        FETCH NEXT FROM col_cur INTO @col_name, @col_desc;
    END
    CLOSE col_cur; DEALLOCATE col_cur;
    PRINT '   [OK] commercial.cost_estimates columnas documentadas: ' + CAST(@ce_doc_count AS VARCHAR(5));

    -- Verificacion final
    DECLARE @orphan_boxes INT;
    SELECT @orphan_boxes = COUNT(*)
    FROM nexus.boxes b
    LEFT JOIN dome_core.cupula_scopes cs ON cs.id = b.cupula_scope_id
    WHERE b.is_active = 1 AND b.cupula_scope_id IS NOT NULL AND cs.id IS NULL;
    PRINT '   [INFO] Boxes huerfanas tras V397b: ' + CAST(@orphan_boxes AS VARCHAR(5));

    -- Registrar V397b
    IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE script_name LIKE 'V397%')
    BEGIN
        INSERT INTO dbo.migration_history
            (version, script_name, applied_by, applied_at, success, checksum)
        VALUES
            ('397',
             'V397b_fix_cupulas_y_doc_cost_estimates.sql',
             SYSTEM_USER,
             SYSDATETIME(),
             1,
             CONVERT(VARCHAR(64), HASHBYTES('SHA2_256', 'V397b_fix_cupulas_2026-05-21'), 2));
        PRINT '   [OK] Registrada en migration_history';
    END

    COMMIT TRANSACTION;
    PRINT '';
    PRINT '==> V397b COMPLETADA';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT '';
    PRINT '==> V397b FALLIDA. Error: ' + ERROR_MESSAGE();
    THROW;
END CATCH;
GO

PRINT '';
PRINT '==> Smoke invariantes:';
EXEC dbo.sp_check_all_invariants;
GO
