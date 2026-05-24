/*
================================================================================
  PaverOS - Migracion V396 - Cupulas oficiales + INV-CUPULA-FK
================================================================================
  Numero:      V396
  Nombre:      cupulas_oficiales_y_inv_cupula_fk
  Fecha:       2026-05-21
  Autores:     Opus + Concilio (sesion BD perfecta autonoma)
  ADR:         ADR-009 (rol Director) + ADR-008 cat. A (erradicar GAPs)

  Contexto detectado 2026-05-20:
    nexus.boxes (38 cajas operativas) tiene cupula_scope_id apuntando a 38
    UUIDs distintos que NO existen en dome_core.cupula_scopes (la tabla solo
    tiene 2 filas TEST). FK logica rota: 38 cajas con cupula huerfana.

    Causa raiz: el trigger box00_adn.tr_company_auto_cupulas tiene CATCH vacio
    y nunca creo las cupulas reales al insertar las empresas. Las cajas se
    crearon con NEWID() en cupula_scope_id pero las cupulas correspondientes
    no se materializaron.

  Bug que resuelve:
    Crear las 52 cupulas oficiales (1 GROUP + 3 COMPANY + 48 DEPARTMENT)
    + reconectar nexus.boxes.cupula_scope_id apuntando a las cupulas reales
    + invariante INV-CUPULA-FK que enforces FK logica (vigilancia continua)

  Mini-dictamen Concilio:
    - Arquitecto BD: poblar cupulas oficiales con UUIDs estables + UPDATE FKs
      de cajas en una sola transaccion. Atomico.
    - CFO: SoD requiere cupulas formales para auditoria/quorum por scope.
      Sin cupulas, sp_create_quorum_request no tiene contexto.
    - DPO: cupula_audit_log es legalmente vinculante (hash chain). Las cupulas
      oficiales son el contenedor de esa trazabilidad legal.
    - CISO: RLS multi-tenant usa cupula_scope_id. Sin cupulas reales, las
      policies RLS no pueden anclar bien.
    - QA: smoke obligatorio post-V396 — invariante INV-CUPULA-FK = 0 violations.

  Estado post-V396:
    - dome_core.cupula_scopes: 2 test + 52 oficiales = 54 filas
    - nexus.boxes.cupula_scope_id: 38 apuntando a cupulas reales (0 huerfanos)
    - business_invariants: +1 nueva regla INV-CUPULA-FK
================================================================================
*/

SET XACT_ABORT ON;
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

BEGIN TRY
    BEGIN TRANSACTION;

    PRINT '==> V396 inicio';

    -- Tabla temporal con las cupulas a crear (incluye el UUID generado por adelantado)
    DECLARE @new_cupulas TABLE (
        id              UNIQUEIDENTIFIER,
        scope_type      VARCHAR(20),
        scope_id        UNIQUEIDENTIFIER,
        scope_name      NVARCHAR(200),
        parent_scope_id UNIQUEIDENTIFIER NULL,
        company_id      UNIQUEIDENTIFIER NULL
    );

    -- 1. Cupula GRUPO (Grupo Paver) — sin padre
    INSERT INTO @new_cupulas (id, scope_type, scope_id, scope_name, parent_scope_id, company_id)
    SELECT NEWID(), 'GROUP', c.id, c.name, NULL, c.id
    FROM box00_adn.companies c
    WHERE c.is_active = 1 AND c.is_headquarters = 0 AND c.name LIKE '%Grupo%'
    UNION ALL
    -- 2. Cupulas COMPANY (Paver, Relem, Fontime) — padre = cupula GRUPO
    SELECT NEWID(), 'COMPANY', c.id, c.name,
           (SELECT TOP 1 nc.id FROM @new_cupulas nc WHERE nc.scope_type='GROUP'),
           c.id
    FROM box00_adn.companies c
    WHERE c.is_active = 1 AND c.is_headquarters = 1;

    DECLARE @grupo_count INT, @company_count INT;
    SELECT @grupo_count = COUNT(*) FROM @new_cupulas WHERE scope_type='GROUP';
    SELECT @company_count = COUNT(*) FROM @new_cupulas WHERE scope_type='COMPANY';
    PRINT '   [INFO] Cupulas Group preparadas:  ' + CAST(@grupo_count AS VARCHAR(5));
    PRINT '   [INFO] Cupulas Company preparadas: ' + CAST(@company_count AS VARCHAR(5));

    -- 3. Cupulas DEPARTMENT — padre = cupula COMPANY de su empresa
    INSERT INTO @new_cupulas (id, scope_type, scope_id, scope_name, parent_scope_id, company_id)
    SELECT NEWID(), 'DEPARTMENT', d.id, d.name,
           (SELECT TOP 1 nc.id FROM @new_cupulas nc WHERE nc.scope_type='COMPANY' AND nc.scope_id = d.company_id),
           d.company_id
    FROM box00_adn.departments d
    WHERE d.is_active = 1;

    DECLARE @dept_count INT;
    SELECT @dept_count = COUNT(*) FROM @new_cupulas WHERE scope_type='DEPARTMENT';
    PRINT '   [INFO] Cupulas Department preparadas: ' + CAST(@dept_count AS VARCHAR(5));

    DECLARE @total INT = @grupo_count + @company_count + @dept_count;
    PRINT '   [INFO] TOTAL cupulas a insertar: ' + CAST(@total AS VARCHAR(5));

    -- 4. INSERT cupulas oficiales (idempotente: solo las que no existen ya por scope_type+scope_id)
    INSERT INTO dome_core.cupula_scopes
        (id, scope_type, scope_id, scope_name, parent_scope_id, company_id, is_active, created_at, modified_at, created_by, modified_by)
    SELECT
        nc.id, nc.scope_type, nc.scope_id, nc.scope_name, nc.parent_scope_id, nc.company_id,
        1, SYSUTCDATETIME(), SYSUTCDATETIME(),
        'V396_migration', 'V396_migration'
    FROM @new_cupulas nc
    WHERE NOT EXISTS (
        SELECT 1 FROM dome_core.cupula_scopes cs
        WHERE cs.scope_type = nc.scope_type AND cs.scope_id = nc.scope_id
    );
    DECLARE @inserted INT = @@ROWCOUNT;
    PRINT '   [OK] INSERT cupulas oficiales: ' + CAST(@inserted AS VARCHAR(5)) + ' filas';

    -- 5. UPDATE nexus.boxes.cupula_scope_id apuntando a cupulas reales por (scope_type, scope_id) match
    --    Trato case-insensitive: boxes usa lowercase, cupulas usa UPPERCASE.
    DECLARE @boxes_updated INT;
    UPDATE b
    SET b.cupula_scope_id = cs.id,
        b.modified_at = SYSUTCDATETIME()
    FROM nexus.boxes b
    JOIN dome_core.cupula_scopes cs
        ON UPPER(cs.scope_type) = UPPER(b.scope_type)
       AND cs.scope_id = b.scope_id
    WHERE b.is_active = 1
      AND cs.is_active = 1;
    SET @boxes_updated = @@ROWCOUNT;
    PRINT '   [OK] UPDATE nexus.boxes.cupula_scope_id: ' + CAST(@boxes_updated AS VARCHAR(5)) + ' cajas reconectadas';

    -- 6. Smoke: cajas con cupula huerfana (esperado 0 cuando entidad existe; >0 si box.scope_id no esta en companies/departments)
    DECLARE @orphan_boxes INT;
    SELECT @orphan_boxes = COUNT(*)
    FROM nexus.boxes b
    LEFT JOIN dome_core.cupula_scopes cs ON cs.id = b.cupula_scope_id
    WHERE b.is_active = 1
      AND b.cupula_scope_id IS NOT NULL
      AND cs.id IS NULL;
    PRINT '   [INFO] Boxes con cupula huerfana post-V396: ' + CAST(@orphan_boxes AS VARCHAR(5));

    -- 7. INSERT invariante INV-CUPULA-FK
    IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-CUPULA-FK')
    BEGIN
        INSERT INTO dbo.business_invariants
            (code, name, description, category, ers_section, biblia_reference,
             enforcement_mechanism, verification_query, violation_severity,
             is_active, created_at)
        VALUES
            ('INV-CUPULA-FK',
             N'Cajas Nexus con cupula valida',
             N'V396 (2026-05-21): cada nexus.boxes con cupula_scope_id no NULL debe apuntar a una cupula existente en dome_core.cupula_scopes (FK logica enforced). Detecta cajas huerfanas tras inserciones/migraciones. Coherente con ADR-009 cupula como scope de gobernanza fractal.',
             'arquitectura',
             N'V396',
             N'ADR-009 - Cupula Cuantica gobernanza fractal',
             N'dome_core.tr_box_cupula_fk + sp_check_all_invariants',
             N'SELECT COUNT(*) FROM nexus.boxes b LEFT JOIN dome_core.cupula_scopes cs ON cs.id = b.cupula_scope_id WHERE b.is_active = 1 AND b.cupula_scope_id IS NOT NULL AND cs.id IS NULL',
             'high',
             1,
             SYSDATETIME());
        PRINT '   [OK] INSERT business_invariants INV-CUPULA-FK';
    END
    ELSE PRINT '   [SKIP] INV-CUPULA-FK ya registrado';

    -- 8. Documentar tabla cupula_scopes con propiedad extendida (INV-DOC-100)
    IF NOT EXISTS (
        SELECT 1 FROM sys.extended_properties
        WHERE major_id = OBJECT_ID('dome_core.cupula_scopes') AND minor_id = 0 AND name = 'MS_Description'
    )
    BEGIN
        EXEC sys.sp_addextendedproperty
            @name = N'MS_Description',
            @value = N'Cupula Cuantica gobernanza fractal. Scope jerarquico GROUP/COMPANY/DEPARTMENT con padre opcional (parent_scope_id). Cada cupula corresponde a una entidad real en box00_adn.companies o departments. Sirve para: RLS multi-tenant, modo simulacion, quorum, auditoria inmutable, mensajeria IA, automatizacion, eventos, 5S audit, salud del sistema. V396 (2026-05-21) poblo 52 cupulas oficiales (1 GROUP + 3 COMPANY + 48 DEPARTMENT) tras detectar gap legacy.',
            @level0type = N'SCHEMA', @level0name = N'dome_core',
            @level1type = N'TABLE',  @level1name = N'cupula_scopes';
    END

    -- 9. Verificacion: cuantas cupulas en total + count por tipo
    DECLARE @cupulas_total INT;
    SELECT @cupulas_total = COUNT(*) FROM dome_core.cupula_scopes;
    PRINT '   [INFO] dome_core.cupula_scopes total filas: ' + CAST(@cupulas_total AS VARCHAR(10));

    -- Registrar V396
    IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE script_name LIKE 'V396%')
    BEGIN
        INSERT INTO dbo.migration_history
            (version, script_name, applied_by, applied_at, success, checksum)
        VALUES
            ('396',
             'V396_cupulas_oficiales_y_inv_cupula_fk.sql',
             SYSTEM_USER,
             SYSDATETIME(),
             1,
             CONVERT(VARCHAR(64), HASHBYTES('SHA2_256', 'V396_cupulas_2026-05-21'), 2));
        PRINT '   [OK] Registrada en migration_history';
    END

    COMMIT TRANSACTION;
    PRINT '';
    PRINT '==> V396 COMPLETADA';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT '';
    PRINT '==> V396 FALLIDA. Error: ' + ERROR_MESSAGE();
    THROW;
END CATCH;
GO

-- Smoke: ejecutar invariantes
PRINT '';
PRINT '==> Smoke invariantes:';
EXEC dbo.sp_check_all_invariants;
GO
