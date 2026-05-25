-- ============================================================================
-- MIGRATION V248: IA Vision + ISO 50001 (energia/kWh) + GeSim subcontratacion
-- Date: 2026-05-10
-- Purpose: Cubrir 3 areas finales para llegar a la BD perfecta:
--   ERS §4: Vision documental (OCR/NLP planos) + Vision inspeccion (rebabas)
--   ERS §6: Compliance ISO 50001 con consumo kWh por sesion + huella CO2
--   ERS §5: GeSim albaranes auto + tracking proveedores nacionales/extranacionales
-- ============================================================================

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

PRINT '============================================================================';
PRINT 'MIGRATION V248: Vision + ISO 50001 + GeSim';
PRINT '============================================================================';
GO

-- ============================================================================
-- BLOQUE 1: engineering.drawing_ocr_results (OCR/NLP planos PDF + GD&T)
-- ============================================================================

IF OBJECT_ID('engineering.drawing_ocr_results', 'U') IS NULL
BEGIN
    CREATE TABLE engineering.drawing_ocr_results (
        id                       UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_ocr_id DEFAULT NEWSEQUENTIALID(),
        drawing_file_path        NVARCHAR(500)    NOT NULL,
        drawing_file_checksum    CHAR(64)         NULL,
        ocr_engine               NVARCHAR(100)    NOT NULL,
        ocr_confidence_pct       DECIMAL(5,2)     NULL,
        extracted_text           NVARCHAR(MAX)    NULL,
        extracted_dimensions_json NVARCHAR(MAX)   NULL,
        extracted_tolerances_json NVARCHAR(MAX)   NULL,
        extracted_gdt_json       NVARCHAR(MAX)    NULL,
        extracted_materials_json NVARCHAR(MAX)    NULL,
        extracted_at             DATETIME2        NOT NULL CONSTRAINT DF_ocr_at DEFAULT SYSUTCDATETIME(),
        related_die_id           UNIQUEIDENTIFIER NULL,
        related_quote_id         UNIQUEIDENTIFIER NULL,
        company_id               UNIQUEIDENTIFIER NOT NULL,
        is_validated             BIT              NOT NULL CONSTRAINT DF_ocr_validated DEFAULT 0,
        validated_by             UNIQUEIDENTIFIER NULL,
        validated_at             DATETIME2        NULL,
        CONSTRAINT PK_drawing_ocr_results PRIMARY KEY (id),
        CONSTRAINT FK_ocr_company FOREIGN KEY (company_id) REFERENCES box00_adn.companies(id),
        CONSTRAINT FK_ocr_die FOREIGN KEY (related_die_id) REFERENCES engineering.dies(id),
        CONSTRAINT CK_ocr_dims CHECK (extracted_dimensions_json IS NULL OR ISJSON(extracted_dimensions_json) = 1),
        CONSTRAINT CK_ocr_tols CHECK (extracted_tolerances_json IS NULL OR ISJSON(extracted_tolerances_json) = 1)
    );
    CREATE INDEX IX_ocr_die ON engineering.drawing_ocr_results(related_die_id);
    PRINT '  [OK] engineering.drawing_ocr_results creada.';
END
ELSE PRINT '  [SKIP] drawing_ocr_results ya existe.';
GO

-- ============================================================================
-- BLOQUE 2: quality.vision_inspections (vision artificial inspeccion piezas)
-- ============================================================================

IF OBJECT_ID('quality.vision_inspections', 'U') IS NULL
BEGIN
    CREATE TABLE quality.vision_inspections (
        id                       UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_vi_id DEFAULT NEWSEQUENTIALID(),
        inspection_code          NVARCHAR(50)     NOT NULL,
        related_session_id       UNIQUEIDENTIFIER NULL,
        related_part_id          UNIQUEIDENTIFIER NULL,
        related_die_id           UNIQUEIDENTIFIER NULL,
        machine_id               UNIQUEIDENTIFIER NULL,
        image_count              INT              NOT NULL CONSTRAINT DF_vi_imgs DEFAULT 1,
        image_paths_json         NVARCHAR(MAX)    NULL,
        ai_model                 NVARCHAR(100)    NOT NULL,
        ai_confidence_pct        DECIMAL(5,2)     NULL,
        defects_found_json       NVARCHAR(MAX)    NULL,
        defect_count             INT              NOT NULL CONSTRAINT DF_vi_defects DEFAULT 0,
        decision                 NVARCHAR(20)     NOT NULL,
        decided_at               DATETIME2        NOT NULL CONSTRAINT DF_vi_at DEFAULT SYSUTCDATETIME(),
        company_id               UNIQUEIDENTIFIER NOT NULL,
        is_validated_by_human    BIT              NOT NULL CONSTRAINT DF_vi_validated DEFAULT 0,
        validated_by             UNIQUEIDENTIFIER NULL,
        validated_at             DATETIME2        NULL,
        validation_override      BIT              NOT NULL CONSTRAINT DF_vi_override DEFAULT 0,
        CONSTRAINT PK_vision_inspections PRIMARY KEY (id),
        CONSTRAINT UQ_vi_inspection_code UNIQUE (inspection_code),
        CONSTRAINT FK_vi_session FOREIGN KEY (related_session_id) REFERENCES production.operator_machine_sessions(id),
        CONSTRAINT FK_vi_die FOREIGN KEY (related_die_id) REFERENCES engineering.dies(id),
        CONSTRAINT FK_vi_machine FOREIGN KEY (machine_id) REFERENCES master.machines(id),
        CONSTRAINT FK_vi_company FOREIGN KEY (company_id) REFERENCES box00_adn.companies(id),
        CONSTRAINT CK_vi_decision CHECK (decision IN ('passed','failed','review_required','escalated')),
        CONSTRAINT CK_vi_defects_json CHECK (defects_found_json IS NULL OR ISJSON(defects_found_json) = 1)
    );
    CREATE INDEX IX_vi_session ON quality.vision_inspections(related_session_id);
    CREATE INDEX IX_vi_failed ON quality.vision_inspections(decision) WHERE decision = 'failed';
    PRINT '  [OK] quality.vision_inspections creada.';
END
ELSE PRINT '  [SKIP] vision_inspections ya existe.';
GO

-- ============================================================================
-- BLOQUE 3: commercial.ai_quote_drafts (Vision documental → ofertas auto)
-- ============================================================================

IF OBJECT_ID('commercial.ai_quote_drafts', 'U') IS NULL
BEGIN
    CREATE TABLE commercial.ai_quote_drafts (
        id                     UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_aqd_id DEFAULT NEWSEQUENTIALID(),
        source_drawing_ocr_id  UNIQUEIDENTIFIER NULL,
        customer_request_ref   NVARCHAR(100)    NULL,
        ai_model               NVARCHAR(100)    NOT NULL,
        ai_confidence_pct      DECIMAL(5,2)     NULL,
        proposed_quote_json    NVARCHAR(MAX)    NOT NULL,
        estimated_cost_eur     DECIMAL(18,2)    NULL,
        estimated_margin_pct   DECIMAL(5,2)     NULL,
        company_id             UNIQUEIDENTIFIER NOT NULL,
        status                 NVARCHAR(20)     NOT NULL CONSTRAINT DF_aqd_status DEFAULT 'draft',
        created_at             DATETIME2        NOT NULL CONSTRAINT DF_aqd_at DEFAULT SYSUTCDATETIME(),
        approved_at            DATETIME2        NULL,
        approved_by            UNIQUEIDENTIFIER NULL,
        related_quote_id       UNIQUEIDENTIFIER NULL,
        CONSTRAINT PK_ai_quote_drafts PRIMARY KEY (id),
        CONSTRAINT FK_aqd_ocr FOREIGN KEY (source_drawing_ocr_id) REFERENCES engineering.drawing_ocr_results(id),
        CONSTRAINT FK_aqd_company FOREIGN KEY (company_id) REFERENCES box00_adn.companies(id),
        CONSTRAINT CK_aqd_status CHECK (status IN ('draft','reviewed','approved','rejected','sent','accepted','declined')),
        CONSTRAINT CK_aqd_quote_json CHECK (ISJSON(proposed_quote_json) = 1)
    );
    PRINT '  [OK] commercial.ai_quote_drafts creada.';
END
ELSE PRINT '  [SKIP] ai_quote_drafts ya existe.';
GO

-- ============================================================================
-- BLOQUE 4: ISO 50001 — energia (kWh por sesion + machine_energy_meters)
-- ============================================================================

BEGIN TRY
    IF COL_LENGTH('production.operator_machine_sessions','energy_kwh_consumed') IS NULL
        ALTER TABLE production.operator_machine_sessions
            ADD energy_kwh_consumed DECIMAL(10,3) NULL CONSTRAINT CK_oms_kwh CHECK (energy_kwh_consumed >= 0);
    IF COL_LENGTH('production.operator_machine_sessions','co2_kg_estimated') IS NULL
        ALTER TABLE production.operator_machine_sessions
            ADD co2_kg_estimated DECIMAL(10,3) NULL CONSTRAINT CK_oms_co2 CHECK (co2_kg_estimated >= 0);
    PRINT '  [OK] OMS columnas energy_kwh_consumed + co2_kg_estimated.';
END TRY BEGIN CATCH
    PRINT '  [WARN] OMS energy ALTER fallo: ' + ERROR_MESSAGE();
END CATCH
GO

IF OBJECT_ID('master.machine_energy_meters', 'U') IS NULL
BEGIN
    CREATE TABLE master.machine_energy_meters (
        id                  UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_mem_id DEFAULT NEWSEQUENTIALID(),
        machine_id          UNIQUEIDENTIFIER NOT NULL,
        meter_serial        NVARCHAR(100)    NOT NULL,
        meter_type          NVARCHAR(40)     NOT NULL,
        installed_at        DATETIME2        NOT NULL CONSTRAINT DF_mem_at DEFAULT SYSUTCDATETIME(),
        is_active           BIT              NOT NULL CONSTRAINT DF_mem_active DEFAULT 1,
        last_reading_kwh    DECIMAL(18,3)    NULL,
        last_reading_at     DATETIME2        NULL,
        co2_factor_kg_per_kwh DECIMAL(8,4)   NULL,
        company_id          UNIQUEIDENTIFIER NOT NULL,
        CONSTRAINT PK_machine_energy_meters PRIMARY KEY (id),
        CONSTRAINT FK_mem_machine FOREIGN KEY (machine_id) REFERENCES master.machines(id),
        CONSTRAINT FK_mem_company FOREIGN KEY (company_id) REFERENCES box00_adn.companies(id),
        CONSTRAINT CK_mem_type CHECK (meter_type IN ('main','spindle','auxiliary','total','partial')),
        CONSTRAINT UQ_mem_serial UNIQUE (meter_serial)
    );
    PRINT '  [OK] master.machine_energy_meters creada (ISO 50001).';
END
ELSE PRINT '  [SKIP] machine_energy_meters ya existe.';
GO

-- ============================================================================
-- BLOQUE 5: Vista v_iso50001_consumption — KPIs de energia por empresa
-- ============================================================================

CREATE OR ALTER VIEW dbo.v_iso50001_consumption
AS
SELECT
    c.id                           AS company_id,
    c.name                         AS empresa,
    COUNT(DISTINCT m.id)           AS maquinas_con_meter,
    SUM(ISNULL(s.energy_kwh_consumed, 0)) AS kwh_totales_30d,
    SUM(ISNULL(s.co2_kg_estimated, 0))    AS co2_kg_totales_30d,
    CASE WHEN SUM(ISNULL(s.parts_produced_count, 0)) > 0 THEN
        CAST(SUM(ISNULL(s.energy_kwh_consumed, 0)) /
             NULLIF(SUM(ISNULL(s.parts_produced_count, 0)), 0) AS DECIMAL(10,4))
    ELSE NULL END                  AS kwh_por_pieza,
    SUM(ISNULL(s.productive_seconds, 0)) AS productive_seconds_30d,
    SUM(ISNULL(s.idle_seconds, 0))       AS idle_seconds_30d
FROM box00_adn.companies c
LEFT JOIN master.machines m ON m.company_id = c.id AND m.is_active = 1
LEFT JOIN master.machine_energy_meters mem ON mem.machine_id = m.id AND mem.is_active = 1
LEFT JOIN production.operator_machine_sessions s ON s.machine_id = m.id
   AND s.started_at >= DATEADD(DAY, -30, SYSUTCDATETIME())
   AND s.is_training_session = 0
WHERE c.is_active = 1
GROUP BY c.id, c.name;
GO

PRINT '  [OK] v_iso50001_consumption creada.';
GO

-- ============================================================================
-- BLOQUE 6: GeSim — commercial.subcontract_delivery_notes (albaranes auto)
-- ============================================================================

IF SCHEMA_ID('commercial') IS NULL
    EXEC('CREATE SCHEMA commercial AUTHORIZATION dbo');
GO

IF OBJECT_ID('commercial.subcontract_delivery_notes', 'U') IS NULL
BEGIN
    CREATE TABLE commercial.subcontract_delivery_notes (
        id                       UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_sdn_id DEFAULT NEWSEQUENTIALID(),
        delivery_note_code       NVARCHAR(50)     NOT NULL,
        supplier_id              UNIQUEIDENTIFIER NOT NULL,
        from_company_id          UNIQUEIDENTIFIER NOT NULL,
        process_type             NVARCHAR(40)     NOT NULL,
        related_wo_id            UNIQUEIDENTIFIER NULL,
        related_die_id           UNIQUEIDENTIFIER NULL,
        sent_at                  DATETIME2        NULL,
        expected_return_at       DATETIME2        NULL,
        actual_return_at         DATETIME2        NULL,
        status                   NVARCHAR(30)     NOT NULL CONSTRAINT DF_sdn_status DEFAULT 'created',
        items_json               NVARCHAR(MAX)    NULL,
        cost_estimated_eur       DECIMAL(18,2)    NULL,
        cost_actual_eur          DECIMAL(18,2)    NULL,
        is_international         BIT              NOT NULL CONSTRAINT DF_sdn_intl DEFAULT 0,
        country_code             CHAR(2)          NULL,
        tracking_number          NVARCHAR(100)    NULL,
        carrier_name             NVARCHAR(200)    NULL,
        created_at               DATETIME2        NOT NULL CONSTRAINT DF_sdn_at DEFAULT SYSUTCDATETIME(),
        CONSTRAINT PK_subcontract_delivery_notes PRIMARY KEY (id),
        CONSTRAINT UQ_sdn_code UNIQUE (delivery_note_code),
        CONSTRAINT FK_sdn_supplier FOREIGN KEY (supplier_id) REFERENCES master.suppliers(id),
        CONSTRAINT FK_sdn_company  FOREIGN KEY (from_company_id) REFERENCES box00_adn.companies(id),
        CONSTRAINT FK_sdn_die      FOREIGN KEY (related_die_id) REFERENCES engineering.dies(id),
        CONSTRAINT CK_sdn_process CHECK (process_type IN
            ('heat_treatment','coating','sharpening','machining_external','painting','assembly','testing','other')),
        CONSTRAINT CK_sdn_status CHECK (status IN
            ('created','sent','at_supplier','in_process','returning','delivered','accepted','rejected','closed')),
        CONSTRAINT CK_sdn_json CHECK (items_json IS NULL OR ISJSON(items_json) = 1)
    );
    CREATE INDEX IX_sdn_supplier_status ON commercial.subcontract_delivery_notes(supplier_id, status);
    CREATE INDEX IX_sdn_overdue ON commercial.subcontract_delivery_notes(expected_return_at)
        WHERE status IN ('sent','at_supplier','in_process','returning') AND actual_return_at IS NULL;
    PRINT '  [OK] commercial.subcontract_delivery_notes creada.';
END
ELSE PRINT '  [SKIP] subcontract_delivery_notes ya existe.';
GO

-- ============================================================================
-- BLOQUE 7: GeSim — commercial.supplier_milestone_events
-- ============================================================================

IF OBJECT_ID('commercial.supplier_milestone_events', 'U') IS NULL
BEGIN
    CREATE TABLE commercial.supplier_milestone_events (
        id                  UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_sme_id DEFAULT NEWSEQUENTIALID(),
        delivery_note_id    UNIQUEIDENTIFIER NULL,
        supplier_id         UNIQUEIDENTIFIER NOT NULL,
        milestone_type      NVARCHAR(40)     NOT NULL,
        milestone_at        DATETIME2        NOT NULL CONSTRAINT DF_sme_at DEFAULT SYSUTCDATETIME(),
        location            NVARCHAR(200)    NULL,
        notes               NVARCHAR(500)    NULL,
        evidence_url        NVARCHAR(500)    NULL,
        ingested_from       NVARCHAR(40)     NULL,
        company_id          UNIQUEIDENTIFIER NOT NULL,
        CONSTRAINT PK_supplier_milestone_events PRIMARY KEY (id),
        CONSTRAINT FK_sme_dn FOREIGN KEY (delivery_note_id) REFERENCES commercial.subcontract_delivery_notes(id),
        CONSTRAINT FK_sme_supplier FOREIGN KEY (supplier_id) REFERENCES master.suppliers(id),
        CONSTRAINT FK_sme_company FOREIGN KEY (company_id) REFERENCES box00_adn.companies(id),
        CONSTRAINT CK_sme_type CHECK (milestone_type IN
            ('shipped','customs_in','customs_out','arrived_supplier','process_started',
             'process_completed','quality_passed','quality_failed','shipped_back',
             'arrived_destination','delivered_to_paver','closed'))
    );
    CREATE INDEX IX_sme_dn ON commercial.supplier_milestone_events(delivery_note_id, milestone_at DESC);
    PRINT '  [OK] commercial.supplier_milestone_events creada.';
END
ELSE PRINT '  [SKIP] supplier_milestone_events ya existe.';
GO

PRINT '============================================================================';
PRINT 'V248 COMPLETADA';
PRINT '  Vision IA:    drawing_ocr_results, vision_inspections, ai_quote_drafts';
PRINT '  ISO 50001:    OMS+kwh+co2 + machine_energy_meters + v_iso50001_consumption';
PRINT '  GeSim:        subcontract_delivery_notes + supplier_milestone_events';
PRINT '============================================================================';
GO
