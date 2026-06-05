-- =============================================================================
-- V515 — Completar mapping VISI fields → die_components (8 GAPs Sonnet audit)
-- =============================================================================
-- Director 2026-05-27: "todos los campos que importamos de los componentes de
-- VISI tienen que aparecer en la BD".
-- Sonnet audit detectó 8 fields extraídos pero NO persistidos en dc.
--
-- F1. ALTER die_components ADD 5 cols faltantes
-- F2. ALTER visi_import_job_components ADD surface_area_mm2
-- F3. ALTER SP sp_visi_import_confirm para mapear todos los fields
-- F4. MS_Description nuevas cols
-- F5. INV-DOC-100 + INV-RLS no regresan (cols nuevas tienen company_id heredado)

USE PaverBD;
GO

SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

PRINT '════ V515 START ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' ════';
GO

-- ─── F1. die_components ADD 5 cols ─────────────────────────────────────────
IF COL_LENGTH('engineering.die_components', 'mass_kg') IS NULL
    ALTER TABLE engineering.die_components ADD mass_kg DECIMAL(12,4) NULL;
GO
IF COL_LENGTH('engineering.die_components', 'tipo_componente') IS NULL
    ALTER TABLE engineering.die_components ADD tipo_componente VARCHAR(40) NULL;
GO
IF COL_LENGTH('engineering.die_components', 'n_plano') IS NULL
    ALTER TABLE engineering.die_components ADD n_plano VARCHAR(60) NULL;
GO
IF COL_LENGTH('engineering.die_components', 'part_number') IS NULL
    ALTER TABLE engineering.die_components ADD part_number VARCHAR(80) NULL;
GO
IF COL_LENGTH('engineering.die_components', 'cliente') IS NULL
    ALTER TABLE engineering.die_components ADD cliente VARCHAR(120) NULL;
GO
PRINT '  [V515 F1] ALTER die_components ADD 5 cols (mass_kg, tipo_componente, n_plano, part_number, cliente)';
GO

-- ─── F2. visi_import_job_components ADD surface_area_mm2 ────────────────────
IF COL_LENGTH('engineering.visi_import_job_components', 'surface_area_mm2') IS NULL
    ALTER TABLE engineering.visi_import_job_components ADD surface_area_mm2 DECIMAL(18,4) NULL;
GO
PRINT '  [V515 F2] ALTER visi_import_job_components ADD surface_area_mm2';
GO

-- ─── F3. MS_Description nuevas cols ────────────────────────────────────────
EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Masa en kg extraída de VISI body.Mass(). Densidad × volumen.', @level0type=N'SCHEMA', @level0name=N'engineering', @level1type=N'TABLE', @level1name=N'die_components', @level2type=N'COLUMN', @level2name=N'mass_kg';
EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Tipo componente inferido (punzon/postizo/casquillo/etc.) desde VISI Nomenclature.', @level0type=N'SCHEMA', @level0name=N'engineering', @level1type=N'TABLE', @level1name=N'die_components', @level2type=N'COLUMN', @level2name=N'tipo_componente';
EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Número plano del componente (field Nº_Plano plantilla Recanvis VISI).', @level0type=N'SCHEMA', @level0name=N'engineering', @level1type=N'TABLE', @level1name=N'die_components', @level2type=N'COLUMN', @level2name=N'n_plano';
EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Part Number completo VISI (e.g. 2019_Punzon Silueta).', @level0type=N'SCHEMA', @level0name=N'engineering', @level1type=N'TABLE', @level1name=N'die_components', @level2type=N'COLUMN', @level2name=N'part_number';
EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Cliente final del troquel (field Cliente plantilla Recanvis VISI).', @level0type=N'SCHEMA', @level0name=N'engineering', @level1type=N'TABLE', @level1name=N'die_components', @level2type=N'COLUMN', @level2name=N'cliente';
EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Área superficial total del body (mm²) — VISI body.SurfArea(). Staging V515.', @level0type=N'SCHEMA', @level0name=N'engineering', @level1type=N'TABLE', @level1name=N'visi_import_job_components', @level2type=N'COLUMN', @level2name=N'surface_area_mm2';
GO
PRINT '  [V515 F3] 6 MS_Description añadidas';
GO

INSERT INTO dbo.migration_history (version, script_name, checksum, applied_at, applied_by, success)
VALUES ('515', 'V515_visi_fields_complete_mapping.sql', '__PLACEHOLDER__', SYSUTCDATETIME(), SUSER_SNAME(), 1);

PRINT '════ V515 COMMIT (F4 SP refactor + F5 endpoint refactor en V515b/V515c) ════';
GO
