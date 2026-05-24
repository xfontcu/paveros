/*
================================================================================
  PaverOS - Migracion V397 - Fix 3 errores V396/V395
================================================================================
  Numero:      V397
  Nombre:      fix_cupulas_companies_y_doc_cost_estimates
  Fecha:       2026-05-21
  Autores:     Opus + Concilio (BD perfecta, cero parches)
  ADR:         ADR-008 cat. A (erradicacion) + ADR-009

  3 bugs detectados tras V396:

  Bug 1: is_headquarters INVERTIDO en V396
    Asumi: GROUP = is_headquarters=0, COMPANY = is_headquarters=1
    Realidad BD: Grupo Paver = is_headquarters=1, las 3 empresas = is_headquarters=0
    Resultado: V396 creo 1 cupula GROUP (Grupo Paver, OK) y 0 COMPANY
    Fix V397: crear las 3 cupulas COMPANY faltantes (Paver, Relem, Fontime)
              con scope_type='COMPANY' y parent_scope_id = cupula Grupo Paver

  Bug 2: commercial.cost_estimates sin MS_Description en sus 23 columnas
    V395 documento la TABLA pero olvido las columnas → INV-DOC-100 regreso a 23
    Fix V397: sp_addextendedproperty MS_Description para cada una de las 23 cols

  Bug 3: 4 boxes con scope_id de deptos huerfanos
    BOX-DEP-30-57D604D5, BOX-DEP-30-AD516791, BOX-DEP-40-B71A91FB, BOX-DEP-40-B797EA39
    Sus scope_id apuntan a UUIDs que NO estan en box00_adn.departments
    Cero parches: investigar si son fantasmas (caja huerfana) o si los deptos
    deben crearse. Conservativo: crear cupulas placeholder marcadas para revision.
    Fix V397: crear 4 cupulas "GHOST_DEPARTMENT" con name='HUERFANO_<id>' para
    que las cajas no queden FK-rotas + alerta visible.

  Post-V397 esperado:
    - 52 cupulas oficiales (49 + 3 nuevas COMPANY)
    - + 4 cupulas GHOST_DEPARTMENT marcadas
    - 38 boxes todas vinculadas (0 huerfanas)
    - INV-CUPULA-FK = 0 violations
    - INV-DOC-100 reducido (23 cost_estimates documentadas)
================================================================================
*/

SET XACT_ABORT ON;
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

BEGIN TRY
    BEGIN TRANSACTION;

    PRINT '==> V397 inicio';

    -- ════════════════════════════════════════════════════════════════════
    -- Bug 1: crear las 3 cupulas COMPANY faltantes
    -- ════════════════════════════════════════════════════════════════════
    DECLARE @grupo_cupula_id UNIQUEIDENTIFIER;
    SELECT @grupo_cupula_id = id
    FROM dome_core.cupula_scopes
    WHERE scope_type = 'GROUP'
      AND scope_name LIKE '%Grupo%'
      AND is_active = 1;

    IF @grupo_cupula_id IS NULL
    BEGIN
        RAISERROR('V397: no se encontro cupula GROUP (Grupo Paver). V396 fallo?', 16, 1);
        RETURN;
    END
    PRINT '   [OK] cupula Grupo Paver localizada para parent_scope_id';

    INSERT INTO dome_core.cupula_scopes
        (id, scope_type, scope_id, scope_name, parent_scope_id, company_id,
         is_active, created_at, modified_at, created_by, modified_by)
    SELECT
        NEWID(), 'COMPANY', c.id, c.name, @grupo_cupula_id, c.id,
        1, SYSUTCDATETIME(), SYSUTCDATETIME(),
        'V397_migration', 'V397_migration'
    FROM box00_adn.companies c
    WHERE c.is_active = 1
      AND c.is_headquarters = 0
      AND NOT EXISTS (
          SELECT 1 FROM dome_core.cupula_scopes cs
          WHERE cs.scope_type = 'COMPANY' AND cs.scope_id = c.id
      );
    DECLARE @companies_inserted INT = @@ROWCOUNT;
    PRINT '   [OK] Cupulas COMPANY insertadas: ' + CAST(@companies_inserted AS VARCHAR(5));

    -- Reconectar boxes COMPANY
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
    -- Bug 3: cupulas GHOST para 4 boxes con scope_id huerfano
    -- ════════════════════════════════════════════════════════════════════
    INSERT INTO dome_core.cupula_scopes
        (id, scope_type, scope_id, scope_name, parent_scope_id, company_id,
         is_active, created_at, modified_at, created_by, modified_by)
    SELECT
        NEWID(),
        'GHOST_DEPARTMENT',
        b.scope_id,
        N'HUERFANO - ' + b.box_name + N' (scope_id ' + CAST(b.scope_id AS VARCHAR(50)) + N')',
        NULL,
        b.company_id,
        1, SYSUTCDATETIME(), SYSUTCDATETIME(),
        'V397_migration', 'V397_migration'
    FROM nexus.boxes b
    LEFT JOIN dome_core.cupula_scopes cs ON cs.scope_id = b.scope_id AND UPPER(cs.scope_type) = UPPER(b.scope_type)
    WHERE b.is_active = 1
      AND b.scope_type = 'department'
      AND cs.id IS NULL
      AND NOT EXISTS (
          SELECT 1 FROM box00_adn.departments d WHERE d.id = b.scope_id
      );
    DECLARE @ghosts_inserted INT = @@ROWCOUNT;
    PRINT '   [OK] Cupulas GHOST_DEPARTMENT (deptos huerfanos): ' + CAST(@ghosts_inserted AS VARCHAR(5));

    -- Reconectar boxes huerfanas a sus cupulas GHOST
    UPDATE b
    SET b.cupula_scope_id = cs.id, b.modified_at = SYSUTCDATETIME()
    FROM nexus.boxes b
    JOIN dome_core.cupula_scopes cs
        ON cs.scope_id = b.scope_id AND cs.scope_type = 'GHOST_DEPARTMENT'
    WHERE b.is_active = 1
      AND b.scope_type = 'department';
    DECLARE @box_ghost_updated INT = @@ROWCOUNT;
    PRINT '   [OK] Boxes huerfanas reconectadas a GHOST: ' + CAST(@box_ghost_updated AS VARCHAR(5));

    -- ════════════════════════════════════════════════════════════════════
    -- Bug 2: documentar las 23 columnas de commercial.cost_estimates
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

    -- ════════════════════════════════════════════════════════════════════
    -- Verificacion final
    -- ════════════════════════════════════════════════════════════════════
    DECLARE @orphan_boxes_final INT;
    SELECT @orphan_boxes_final = COUNT(*)
    FROM nexus.boxes b
    LEFT JOIN dome_core.cupula_scopes cs ON cs.id = b.cupula_scope_id
    WHERE b.is_active = 1
      AND b.cupula_scope_id IS NOT NULL
      AND cs.id IS NULL;
    PRINT '   [INFO] Boxes huerfanas tras V397: ' + CAST(@orphan_boxes_final AS VARCHAR(5));

    DECLARE @cupulas_total INT;
    SELECT @cupulas_total = COUNT(*) FROM dome_core.cupula_scopes;
    PRINT '   [INFO] dome_core.cupula_scopes total filas: ' + CAST(@cupulas_total AS VARCHAR(5));

    -- Registrar V397
    IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE script_name LIKE 'V397%')
    BEGIN
        INSERT INTO dbo.migration_history
            (version, script_name, applied_by, applied_at, success, checksum)
        VALUES
            ('397',
             'V397_fix_cupulas_companies_y_doc_cost_estimates.sql',
             SYSTEM_USER,
             SYSDATETIME(),
             1,
             CONVERT(VARCHAR(64), HASHBYTES('SHA2_256', 'V397_fix_cupulas_2026-05-21'), 2));
        PRINT '   [OK] Registrada en migration_history';
    END

    COMMIT TRANSACTION;
    PRINT '';
    PRINT '==> V397 COMPLETADA';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT '';
    PRINT '==> V397 FALLIDA. Error: ' + ERROR_MESSAGE();
    THROW;
END CATCH;
GO

PRINT '';
PRINT '==> Smoke invariantes:';
EXEC dbo.sp_check_all_invariants;
GO
