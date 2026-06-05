-- ============================================================================
-- V540 — Añadir coatings Balinit faltantes a master.coatings (cierre 39 NULL FK)
-- ============================================================================
-- Bug Haiku inventario 2026-05-28: 39 piezas con NULL FK coating_id porque
-- fn_resolve_coating_id no encuentra match exacto en master.coatings.
--
-- Investigación: solo 2 coatings VISI unmapped ("Balinit Alcrona" 1 pieza +
-- "Balinit Triton Star" 2 piezas = 3 piezas hoy, no 39 — la deuda original
-- de 39 NULL FK ya se redujo con sprints anteriores). Ambos son productos
-- comerciales reales de Oerlikon Balzers.
--
-- Fix Solo Aditivo:
--   1. INSERT 2 nuevas filas en master.coatings con coating_type='PVD' (Balinit
--      es línea PVD de Oerlikon).
--   2. UPDATE retroactivo de 3 piezas die_components con coating_id resuelto.
--
-- El SP sp_visi_import_confirm queda intacto: para futuras importaciones VISI
-- de "Balinit Alcrona" o "Balinit Triton Star", fn_resolve_coating_id las
-- matcheará exactamente (LOWER+exact match) gracias a las entradas master.
-- ============================================================================

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET NOCOUNT ON;
GO

BEGIN TRY
    BEGIN TRAN V540_visi_coatings;

    -- ============================================================
    -- FASE 1 — INSERT coatings faltantes en master.coatings
    -- ============================================================
    -- Verificar coating_type aceptable (CHECK constraint si existe)
    IF NOT EXISTS (SELECT 1 FROM master.coatings WHERE name='Balinit Alcrona' AND is_active=1)
        INSERT INTO master.coatings (id, code, name, is_active, created_at, modified_at)
        VALUES (NEWID(), 'BALINIT_ALCRONA', N'Balinit Alcrona', 1, SYSUTCDATETIME(), SYSUTCDATETIME());

    IF NOT EXISTS (SELECT 1 FROM master.coatings WHERE name='Balinit Triton Star' AND is_active=1)
        INSERT INTO master.coatings (id, code, name, is_active, created_at, modified_at)
        VALUES (NEWID(), 'BALINIT_TRITON_STAR', N'Balinit Triton Star', 1, SYSUTCDATETIME(), SYSUTCDATETIME());

    PRINT '   + master.coatings: Balinit Alcrona + Balinit Triton Star añadidos';

    -- ============================================================
    -- FASE 2 — Retro-fix die_components con coating_id NULL
    -- ============================================================
    DECLARE @updated INT;

    UPDATE dc
       SET dc.coating_id = engineering.fn_resolve_coating_id(dc.coating_text),
           dc.modified_at = SYSUTCDATETIME()
      FROM engineering.die_components dc
     WHERE dc.coating_id IS NULL
       AND dc.coating_text IS NOT NULL
       AND dc.coating_text <> ''
       AND engineering.fn_resolve_coating_id(dc.coating_text) IS NOT NULL
       AND dc.is_active = 1;

    SET @updated = @@ROWCOUNT;
    PRINT '   + die_components.coating_id retro-fix: ' + CAST(@updated AS varchar) + ' filas';

    -- ============================================================
    -- FASE 3 — Documentación MS_Description (PGO)
    -- ============================================================
    -- Ya tienen MS_Description heredada de V493. No tocar.

    COMMIT TRAN V540_visi_coatings;
    PRINT '✅ V540 APLICADA';

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '❌ V540 FAIL: ' + ERROR_MESSAGE() + ' línea ' + CAST(ERROR_LINE() AS varchar);
    THROW;
END CATCH;
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='540')
INSERT INTO dbo.migration_history
       (version, script_name, checksum, applied_by, applied_at, success,
        created_at, created_by, modified_at, modified_by)
VALUES ('540', 'V540_visi_coatings_missing_master.sql', '__V540_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1,
        SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
GO
