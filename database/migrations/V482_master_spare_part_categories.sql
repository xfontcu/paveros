-- =============================================================================
-- V482 — master.spare_part_categories (zero-typing) + reformular INV-SPARE-COHERENT
-- =============================================================================
-- Director: Xavier Fontcuberta <xfontcuberta@paver.es>
-- Fecha: 2026-05-26
-- Doctrina: corpus PROMPT_Recambios_Troqueles + MDCT 4.3.1 + rationale 2026-05-16
-- Concilio: 10/10 favor (ver hilo conversación 2026-05-26)
-- ADR: ADR-019-spare-part-categories-master
-- Sprint cierre Recambios 100% — bloque atómico

USE PaverBD;
GO

SET XACT_ABORT ON;
SET NOCOUNT ON;
GO

DECLARE @pre_violations INT, @post_violations INT, @inserted INT;

BEGIN TRANSACTION V482_spare_categories;

-- ============================================================================
-- PRE-FLIGHT: contar violaciones actuales (regla legacy)
-- ============================================================================
SELECT @pre_violations = COUNT(*)
FROM engineering.die_components
WHERE is_active = 1
  AND is_spare_part_effective = 1
  AND mdct_subcategory NOT IN (N'Postizo Corte', N'Postizo Doblado', N'Punzón')
  AND is_spare_part IS NULL;

PRINT CONCAT('[V482 PRE] INV-SPARE-COHERENT violaciones (regla legacy): ', @pre_violations);

-- ============================================================================
-- V482a — Crear tabla maestra zero-typing
-- ============================================================================
IF OBJECT_ID('master.spare_part_categories') IS NOT NULL
    THROW 50482, 'V482a: master.spare_part_categories ya existe — abortar para no duplicar', 1;

CREATE TABLE master.spare_part_categories (
    category_id           INT IDENTITY(1,1) NOT NULL,
    component_category    NVARCHAR(50)  NOT NULL,
    mdct_subcategory      NVARCHAR(50)  NULL,
    is_spare              BIT           NOT NULL,
    classification_reason NVARCHAR(500) NOT NULL,
    requires_traceability BIT           NOT NULL CONSTRAINT df_spc_trazab DEFAULT (0),
    source_doc            NVARCHAR(100) NOT NULL,
    is_active             BIT           NOT NULL CONSTRAINT df_spc_active DEFAULT (1),
    created_at            DATETIME2     NOT NULL CONSTRAINT df_spc_created DEFAULT (SYSUTCDATETIME()),
    created_by            UNIQUEIDENTIFIER NULL,
    modified_at           DATETIME2     NULL,
    modified_by           UNIQUEIDENTIFIER NULL,
    concurrency_token     ROWVERSION    NOT NULL,
    CONSTRAINT pk_spare_part_categories PRIMARY KEY (category_id),
    CONSTRAINT uk_spc_combo UNIQUE (component_category, mdct_subcategory),
    CONSTRAINT chk_spc_reason_len CHECK (LEN(classification_reason) >= 10),
    CONSTRAINT chk_spc_source_len CHECK (LEN(source_doc) >= 3)
);

CREATE INDEX ix_spc_lookup
    ON master.spare_part_categories (component_category, mdct_subcategory, is_active)
    INCLUDE (is_spare, requires_traceability);

-- MS_Descriptions (INV-DOC-100 compliance)
EXEC sys.sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Catálogo zero-typing de combinaciones (component_category × mdct_subcategory) válidas como recambio. Mantenido por Ingeniería. INV-SPARE-COHERENT lo consulta vía LOOKUP. Fuentes: PROMPT_Recambios_Troqueles (Director) + MDCT 4.3.1.',
    @level0type = N'SCHEMA', @level0name = N'master',
    @level1type = N'TABLE',  @level1name = N'spare_part_categories';

EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Identificador interno autoincremental.',                                  @level0type=N'SCHEMA',@level0name=N'master',@level1type=N'TABLE',@level1name=N'spare_part_categories',@level2type=N'COLUMN',@level2name=N'category_id';
EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Categoría de componente (punch, die, spring, guide, ejector, cutting_edge, lift_pin, holder, intermediate_plate, stripper).', @level0type=N'SCHEMA',@level0name=N'master',@level1type=N'TABLE',@level1name=N'spare_part_categories',@level2type=N'COLUMN',@level2name=N'component_category';
EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Subcategoría MDCT 4.3.1 (Postizo Corte/Doblado, Punzón, Placa, Normalizado). NULL = regla wildcard sobre todos los mdct_subcategory de la component_category.', @level0type=N'SCHEMA',@level0name=N'master',@level1type=N'TABLE',@level1name=N'spare_part_categories',@level2type=N'COLUMN',@level2name=N'mdct_subcategory';
EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'1 = la combinación califica como recambio. 0 = NO es recambio (estructura).',  @level0type=N'SCHEMA',@level0name=N'master',@level1type=N'TABLE',@level1name=N'spare_part_categories',@level2type=N'COLUMN',@level2name=N'is_spare';
EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Justificación humana de la clasificación (mínimo 10 caracteres). Auditable.', @level0type=N'SCHEMA',@level0name=N'master',@level1type=N'TABLE',@level1name=N'spare_part_categories',@level2type=N'COLUMN',@level2name=N'classification_reason';
EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'1 = el recambio normalizado exige trazabilidad de lote (IATF 8.6.4).',         @level0type=N'SCHEMA',@level0name=N'master',@level1type=N'TABLE',@level1name=N'spare_part_categories',@level2type=N'COLUMN',@level2name=N'requires_traceability';
EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Documento corpus que respalda la clasificación (ej. MDCT 4.3.1, PROMPT_Recambios §1B).', @level0type=N'SCHEMA',@level0name=N'master',@level1type=N'TABLE',@level1name=N'spare_part_categories',@level2type=N'COLUMN',@level2name=N'source_doc';

-- ============================================================================
-- V482b — Poblar 18 combinaciones canónicas
--   Fuentes:
--     • PROMPT_Recambios_Troqueles.txt §1A/B (Director) — fabricados vs normalizados
--     • Manual MDCT 4.3.1 (subcategorías posicionales)
--     • rationale 2026-05-16 reconciliacion_smart_code_mdct (R/G/H/S/C/D/E)
-- ============================================================================
INSERT master.spare_part_categories
    (component_category, mdct_subcategory, is_spare, classification_reason, requires_traceability, source_doc)
VALUES
    -- Punzones (fabricados, sufren desgaste de corte/doblado)
    ('punch',             N'Punzón',          1, N'Punzón fabricado de corte/doblado — sufre desgaste sistemático',                       0, N'MDCT 4.3.1'),
    ('punch',             N'Postizo Corte',   1, N'Postizo intercambiable de punzón corte — pieza spare por diseño',                       0, N'MDCT 4.3.1'),
    ('punch',             N'Postizo Doblado', 1, N'Postizo intercambiable de punzón doblado — pieza spare por diseño',                     0, N'MDCT 4.3.1'),
    ('punch',             N'UNKNOWN',         0, N'UNKNOWN no clasificado — pendiente V483 backfill antes de declarar spare',              0, N'INV-MDCT-CLASSIFIED'),
    -- Matrices (fabricadas, postizos sí spare, placa base estructura)
    ('die',               N'Postizo Corte',   1, N'Matriz intercambiable de corte — postizo spare por diseño',                              0, N'MDCT 4.3.1'),
    ('die',               N'Postizo Doblado', 1, N'Matriz intercambiable de doblado — postizo spare por diseño',                            0, N'MDCT 4.3.1'),
    ('die',               N'Placa',           0, N'Placa base estructural — NO es recambio, vida del troquel',                              0, N'MDCT 4.3.1'),
    ('die',               N'UNKNOWN',         0, N'UNKNOWN no clasificado — pendiente V483 backfill',                                       0, N'INV-MDCT-CLASSIFIED'),
    -- Filo de corte (siempre desgaste)
    ('cutting_edge',      NULL,               1, N'Filo de corte — desgaste por uso intrínseco',                                            0, N'PROMPT_Recambios'),
    -- Muelles normalizados (Fibro/Dayton/etc., se compran al proveedor)
    ('spring',            N'Normalizado',     1, N'Muelle normalizado Fibro/Dayton — se compra al proveedor cuando rompe (IATF lote)',     1, N'PROMPT_Recambios §1B'),
    ('spring',            NULL,               1, N'Muelle (cualquier subcategoría) — desgaste sistemático con trazabilidad lote',           1, N'PROMPT_Recambios §1B'),
    -- Guías normalizadas (columnas, casquillos)
    ('guide',             N'Normalizado',     1, N'Columna/casquillo guía normalizado — catálogo proveedor',                                1, N'PROMPT_Recambios §1B'),
    ('guide',             NULL,               1, N'Guía (cualquier subcategoría) — contacto y desgaste',                                    1, N'PROMPT_Recambios'),
    -- Expulsores, pins, strippers
    ('ejector',           NULL,               1, N'Expulsor — sufre desgaste por ciclos repetidos',                                          0, N'PROMPT_Recambios'),
    ('lift_pin',          NULL,               1, N'Pin de elevación — desgaste por uso',                                                     0, N'PROMPT_Recambios'),
    ('stripper',          NULL,               1, N'Stripper — contacto repetido y desgaste',                                                 0, N'PROMPT_Recambios'),
    -- Estructurales (NO spare)
    ('holder',            NULL,               0, N'Retenedor — estructural, vida del troquel (NO spare por defecto)',                       0, N'MDCT 4.3.1'),
    ('intermediate_plate', NULL,              0, N'Placa intermedia — estructural, vida del troquel',                                        0, N'PROMPT_Recambios');

SET @inserted = @@ROWCOUNT;
PRINT CONCAT('[V482b] Combinaciones canónicas insertadas: ', @inserted);

-- ============================================================================
-- V482c — Reformular invariante INV-SPARE-COHERENT (LOOKUP en tabla maestra)
-- ============================================================================
UPDATE dbo.business_invariants
SET verification_query = N'
SELECT COUNT(*) AS violations
FROM engineering.die_components dc
LEFT JOIN master.spare_part_categories spc
    ON  spc.component_category = dc.component_category
    AND (spc.mdct_subcategory = dc.mdct_subcategory OR spc.mdct_subcategory IS NULL)
    AND spc.is_active = 1
WHERE dc.is_active = 1
  AND dc.is_spare_part_effective = 1
  AND (spc.is_spare <> 1 OR spc.is_spare IS NULL)',
    description = N'is_spare_part_effective=1 debe corresponder a combinación válida (component_category × mdct_subcategory) catalogada en master.spare_part_categories con is_spare=1.'
WHERE code = N'INV-SPARE-COHERENT';

IF @@ROWCOUNT <> 1
    THROW 50482, 'V482c: business_invariants INV-SPARE-COHERENT no actualizada (¿row no existe?)', 2;

-- ============================================================================
-- V482d — Post-flight: contar violaciones con nuevo invariante
-- ============================================================================
SELECT @post_violations = COUNT(*)
FROM engineering.die_components dc
LEFT JOIN master.spare_part_categories spc
    ON  spc.component_category = dc.component_category
    AND (spc.mdct_subcategory = dc.mdct_subcategory OR spc.mdct_subcategory IS NULL)
    AND spc.is_active = 1
WHERE dc.is_active = 1
  AND dc.is_spare_part_effective = 1
  AND (spc.is_spare <> 1 OR spc.is_spare IS NULL);

PRINT CONCAT('[V482 POST] INV-SPARE-COHERENT violaciones (regla nueva): ', @post_violations);
PRINT CONCAT('[V482] Reducción esperada (depende de V483 para UNKNOWN restantes): ', @pre_violations - @post_violations);

-- ============================================================================
-- Registro migration_history
-- ============================================================================
INSERT INTO dbo.migration_history (version, script_name, checksum, applied_at, applied_by, success)
VALUES ('482', 'V482_master_spare_part_categories.sql', '45162EFA54EC322D59FDB95B88BA9F702C55C00404CD44715C311EAE51ABC879', SYSUTCDATETIME(), SUSER_SNAME(), 1);

COMMIT TRANSACTION V482_spare_categories;
PRINT '[V482] COMMIT exitoso — bloque atómico aplicado';
GO
