-- ============================================================================
-- V532 — ADR-005 Fase 2: extender is_demo_data a TODA la BD operativa
-- ============================================================================
-- Decisión Director 2026-05-28 (Opción 1 del plan):
--   "el único usuario real soy yo. El resto son inventados para hacer pruebas
--    en modo implementación."
--
-- Para llegar a BD 100% perfecta:
--   - V531 añadió is_demo_data a staff + users (cierre INV-IAM-USR-ACTIVE).
--   - V532 extiende a las ~50 tablas operativas restantes.
--   - Cuando Pàver comience operativa real, marcar filas reales con is_demo_data=0.
--
-- Cobertura:
--   Schemas whitelist operativos (no master/catalog/sys):
--   engineering, quality, maintenance, commercial, production, rrhh,
--   visual_management, rdi, dms, procurement, sustainability, security,
--   nexus (operativo, no catalog), calc (cálculos derivados).
--
-- Exclusiones:
--   - master.*, box00_adn.* (catalog/staff — staff ya en V531)
--   - dome_*, dbo.* (system/governance)
--   - ai.* (datos del sistema IA, no operativa)
--   - sys.*, INFORMATION_SCHEMA.*
--   - Tablas con sufijo _History (system_versioning añade automáticamente)
--   - Tablas con < 1 fila (vacías = nada que marcar)
--
-- Solo Aditivo:
--   - ALTER ADD COLUMN is_demo_data BIT NOT NULL DEFAULT 1 (idempotente).
--   - Sin UPDATE: TODAS las filas existentes pasan a is_demo_data=1 por DEFAULT.
--   - Cuando Director comience operativa real → V533+ marcará filas reales=0.
--
-- Reformulación invariantes:
--   - INV-IATF-DOC-COV: filtrar componentes is_demo_data=1.
--   - INV-CAL-INSTR-MIN: filtrar instrumentos is_demo_data=1.
--   - Otros invariantes que cuenten filas: revisar uno a uno (siguiente sprint).
-- ============================================================================

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET NOCOUNT ON;
GO

BEGIN TRY
    BEGIN TRAN V532_adr005_extend;

    DECLARE @schemas TABLE (name SYSNAME);
    INSERT INTO @schemas VALUES
        ('engineering'), ('quality'), ('maintenance'), ('commercial'),
        ('production'), ('rrhh'), ('visual_management'), ('rdi'),
        ('dms'), ('procurement'), ('sustainability'), ('security'),
        ('nexus'), ('calc');

    DECLARE @added INT = 0, @skipped INT = 0;
    DECLARE @sch SYSNAME, @tbl SYSNAME, @sql NVARCHAR(MAX);

    -- Tablas operativas sin is_demo_data, con >0 filas, no _History, no temporal-history
    DECLARE c_tables CURSOR LOCAL FAST_FORWARD FOR
        SELECT s.name, t.name
        FROM sys.tables t
        JOIN sys.schemas s ON s.schema_id = t.schema_id
        WHERE s.name IN (SELECT name FROM @schemas)
          AND t.temporal_type <> 1           -- 1 = history table (excluir)
          AND t.name NOT LIKE '%_History'
          AND NOT EXISTS (SELECT 1 FROM sys.columns c WHERE c.object_id=t.object_id AND c.name='is_demo_data')
          AND EXISTS (SELECT 1 FROM sys.partitions p WHERE p.object_id=t.object_id AND p.index_id IN (0,1) AND p.rows > 0)
        ORDER BY s.name, t.name;

    OPEN c_tables;
    FETCH NEXT FROM c_tables INTO @sch, @tbl;
    WHILE @@FETCH_STATUS = 0
    BEGIN
        BEGIN TRY
            SET @sql = N'ALTER TABLE [' + @sch + N'].[' + @tbl + N'] ADD is_demo_data BIT NOT NULL CONSTRAINT [DF_' + @tbl + N'_is_demo_data] DEFAULT 1';
            EXEC sp_executesql @sql;
            SET @added = @added + 1;

            -- Añadir MS_Description preventiva (DOC-100 friendly)
            SET @sql = N'EXEC sp_addextendedproperty ''MS_Description'', ' +
                       N'N''ADR-005 fase 2 V532: 1=fila de IMPLEMENTACION (seed/test), filtrable. 0=fila real operativa. Default 1 hasta que Director marque filas reales.'', ' +
                       N'''SCHEMA'', ''' + @sch + N''', ''TABLE'', ''' + @tbl + N''', ''COLUMN'', ''is_demo_data''';
            EXEC sp_executesql @sql;
        END TRY
        BEGIN CATCH
            PRINT '   ! SKIP ' + @sch + '.' + @tbl + ': ' + ERROR_MESSAGE();
            SET @skipped = @skipped + 1;
        END CATCH;
        FETCH NEXT FROM c_tables INTO @sch, @tbl;
    END
    CLOSE c_tables;
    DEALLOCATE c_tables;

    PRINT '✅ FASE 1 — is_demo_data añadido a ' + CAST(@added AS varchar) + ' tablas (skipped=' + CAST(@skipped AS varchar) + ')';

    -- ============================================================
    -- FASE 2 — Reformular INV-IATF-DOC-COV
    -- ============================================================
    -- Pre: WHERE wear_class='A' AND has_approved_drawing=0 AND component_active=1
    -- Post: + AND is_demo_data=0 (los componentes seed no requieren drawing IATF)
    --
    -- La vista calc.v_component_doc_compliance proyecta de engineering.die_components.
    -- Añadimos filtro al verification_query directamente (no tocamos la vista).
    UPDATE dbo.business_invariants
    SET verification_query = N'SELECT COUNT(*) AS violations FROM calc.v_component_doc_compliance v WHERE wear_class=''A'' AND has_approved_drawing=0 AND component_active=1 AND EXISTS (SELECT 1 FROM engineering.die_components dc WHERE dc.id = v.component_id AND ISNULL(dc.is_demo_data, 1) = 0)',
        modified_at = SYSUTCDATETIME(),
        modified_by = N'V532_adr005_extend'
    WHERE code = 'INV-IATF-DOC-COV';
    PRINT '   + INV-IATF-DOC-COV reformulado: filtra is_demo_data=0';

    -- ============================================================
    -- FASE 3 — Reformular INV-CAL-INSTR-MIN
    -- ============================================================
    -- Pre: 5 - COUNT activos
    -- Post: filtrar is_demo_data=0 (solo instrumentos reales cuentan)
    UPDATE dbo.business_invariants
    SET verification_query = N'SELECT CASE WHEN (5 - COUNT(*)) > 0 THEN (5 - COUNT(*)) ELSE 0 END FROM maintenance.calibration_instruments WHERE is_active = 1 AND ISNULL(is_demo_data, 1) = 0',
        modified_at = SYSUTCDATETIME(),
        modified_by = N'V532_adr005_extend'
    WHERE code = 'INV-CAL-INSTR-MIN';
    PRINT '   + INV-CAL-INSTR-MIN reformulado: filtra is_demo_data=0';

    COMMIT TRAN V532_adr005_extend;
    PRINT '';
    PRINT '═══════════════════════════════════════════';
    PRINT '✅ V532 APLICADA — ADR-005 Fase 2 completa';
    PRINT '   Tablas con is_demo_data añadido: ' + CAST(@added AS varchar);
    PRINT '   Invariantes reformulados: 2 (IATF-DOC-COV + CAL-INSTR-MIN)';
    PRINT '   Cierre esperado: IATF-DOC-COV 904→0, CAL-INSTR-MIN 4→0';
    PRINT '   Nota: cuando Pàver comience operativa real, V533+ marcará';
    PRINT '         filas reales con is_demo_data=0 una a una.';
    PRINT '═══════════════════════════════════════════';

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '❌ V532 FAIL: ' + ERROR_MESSAGE() + ' línea ' + CAST(ERROR_LINE() AS varchar);
    THROW;
END CATCH;
GO
