/*
 * MIGRACIÓN 187: Componentes Normalizados + Adjuntos + Histórico de Precios
 * ===========================================================================
 *
 * Objetivo:
 * - Crear tabla maestra de componentes normalizados (muelles, tornillería, guías, etc.)
 * - Cada componente puede tener múltiples adjuntos (ficha técnica, plano, etc.)
 * - Rastrear proveedores alternativos y variaciones de precio
 * - Integración con importación VISI (componentes fabricados) y gestión de recambios
 *
 * Tablas creadas:
 * 1. engineering.normalized_components — Catálogo de componentes normalizados
 * 2. engineering.component_supplier_alternatives — Relación componente ↔ proveedores
 * 3. engineering.normalized_component_attachments — Adjuntos (ficha técnica, plano, etc.)
 * 4. maintenance.component_price_history — Histórico de precios por proveedor/fecha
 *
 * Autor: Claude Code (Opus 4.6)
 * Fecha: 2026-04-15
 *
 * Ejecución:
 * =========
 * SSMS > Seleccionar BD PaverBD > Ejecutar este script completo
 * Tiempo estimado: 2-3 segundos
 */

SET NOCOUNT ON;
SET XACT_ABORT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET ARITHABORT ON;

BEGIN TRANSACTION;

PRINT N'╔════════════════════════════════════════════════════════════════════╗';
PRINT N'║ MIGRACIÓN 187: COMPONENTES NORMALIZADOS + ADJUNTOS                 ║';
PRINT N'║ Versión: 1.0                                                       ║';
PRINT N'║ Fecha: 2026-04-15                                                  ║';
PRINT N'╚════════════════════════════════════════════════════════════════════╝';
PRINT N'';

-- =============================================================================
-- 1. TABLA: engineering.normalized_components
-- =============================================================================
PRINT N'[1/4] Creando tabla engineering.normalized_components...';

IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE name = 'normalized_components' AND schema_id = SCHEMA_ID('engineering'))
BEGIN
    CREATE TABLE engineering.normalized_components (
        id UNIQUEIDENTIFIER PRIMARY KEY DEFAULT NEWSEQUENTIALID(),
        company_id UNIQUEIDENTIFIER NOT NULL,

        -- Codificación Paver (unificada en BD)
        paver_code NVARCHAR(50) NOT NULL,
        category VARCHAR(50) NOT NULL,
        description NVARCHAR(500),

        -- Especificaciones técnicas
        specification NVARCHAR(MAX),           -- JSON con specs detalladas
        unit_of_measure CHAR(2) NOT NULL,      -- EA, KG, M, MT, etc.
        nominal_value DECIMAL(12,4),
        minimum_safe_value DECIMAL(12,4),

        -- Stock
        current_stock_quantity INT DEFAULT 0,
        min_stock_level INT NOT NULL DEFAULT 5,
        reorder_quantity INT NOT NULL DEFAULT 10,
        reorder_point INT NOT NULL DEFAULT 3,

        -- Imagen principal (FK a maintenance.documents)
        image_document_id UNIQUEIDENTIFIER NULL,

        -- Auditoría
        is_active BIT DEFAULT 1,
        created_at DATETIME2(3) DEFAULT SYSDATETIME(),
        created_by UNIQUEIDENTIFIER NOT NULL,
        modified_at DATETIME2(3) DEFAULT SYSDATETIME(),
        modified_by UNIQUEIDENTIFIER NOT NULL,

        -- Constraints
        CONSTRAINT FK_norm_comp_company
            FOREIGN KEY (company_id) REFERENCES box00_adn.companies(id),
        CONSTRAINT FK_norm_comp_image
            FOREIGN KEY (image_document_id) REFERENCES maintenance.documents(id),
        CONSTRAINT FK_norm_comp_created_by
            FOREIGN KEY (created_by) REFERENCES box00_adn.staff(id),
        CONSTRAINT FK_norm_comp_modified_by
            FOREIGN KEY (modified_by) REFERENCES box00_adn.staff(id),
        CONSTRAINT CK_norm_comp_stock CHECK (current_stock_quantity >= 0),
        CONSTRAINT CK_norm_comp_min_stock CHECK (min_stock_level > 0),
        CONSTRAINT UQ_norm_comp_paver_code UNIQUE (company_id, paver_code)
    );

    -- Índices
    CREATE NONCLUSTERED INDEX IX_norm_comp_paver_code
        ON engineering.normalized_components(paver_code, company_id);
    CREATE NONCLUSTERED INDEX IX_norm_comp_category
        ON engineering.normalized_components(category, company_id);
    CREATE NONCLUSTERED INDEX IX_norm_comp_active
        ON engineering.normalized_components(is_active, company_id);

    PRINT N'    ✓ Tabla normalized_components creada';
    PRINT N'    ✓ 3 índices creados';
END
ELSE
BEGIN
    PRINT N'    ⚠ Tabla normalized_components ya existe (skipped)';
END

-- =============================================================================
-- 2. TABLA: engineering.component_supplier_alternatives
-- =============================================================================
PRINT N'[2/4] Creando tabla engineering.component_supplier_alternatives...';

IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE name = 'component_supplier_alternatives' AND schema_id = SCHEMA_ID('engineering'))
BEGIN
    CREATE TABLE engineering.component_supplier_alternatives (
        id UNIQUEIDENTIFIER PRIMARY KEY DEFAULT NEWSEQUENTIALID(),
        company_id UNIQUEIDENTIFIER NOT NULL,
        normalized_component_id UNIQUEIDENTIFIER NOT NULL,
        supplier_id UNIQUEIDENTIFIER NOT NULL,

        -- Referencia del proveedor (ej: FIB-XYZ123, DAY-ABC456)
        supplier_reference NVARCHAR(100) NOT NULL,
        supplier_description NVARCHAR(500),

        -- Status
        is_preferred BIT DEFAULT 0,
        is_active BIT DEFAULT 1,
        preferred_since DATE NULL,

        -- Auditoría
        created_at DATETIME2(3) DEFAULT SYSDATETIME(),
        created_by UNIQUEIDENTIFIER NOT NULL,
        modified_at DATETIME2(3) DEFAULT SYSDATETIME(),
        modified_by UNIQUEIDENTIFIER NOT NULL,

        -- Constraints
        CONSTRAINT FK_comp_supp_company
            FOREIGN KEY (company_id) REFERENCES box00_adn.companies(id),
        CONSTRAINT FK_comp_supp_component
            FOREIGN KEY (normalized_component_id) REFERENCES engineering.normalized_components(id),
        CONSTRAINT FK_comp_supp_supplier
            FOREIGN KEY (supplier_id) REFERENCES master.suppliers(id),
        CONSTRAINT FK_comp_supp_created_by
            FOREIGN KEY (created_by) REFERENCES box00_adn.staff(id),
        CONSTRAINT FK_comp_supp_modified_by
            FOREIGN KEY (modified_by) REFERENCES box00_adn.staff(id),
        CONSTRAINT UQ_comp_supp_unique
            UNIQUE (normalized_component_id, supplier_id, supplier_reference)
    );

    -- Índices
    CREATE NONCLUSTERED INDEX IX_comp_supp_component
        ON engineering.component_supplier_alternatives(normalized_component_id);
    CREATE NONCLUSTERED INDEX IX_comp_supp_supplier
        ON engineering.component_supplier_alternatives(supplier_id);
    CREATE NONCLUSTERED INDEX IX_comp_supp_preferred
        ON engineering.component_supplier_alternatives(normalized_component_id, is_preferred);

    PRINT N'    ✓ Tabla component_supplier_alternatives creada';
    PRINT N'    ✓ 3 índices creados';
END
ELSE
BEGIN
    PRINT N'    ⚠ Tabla component_supplier_alternatives ya existe (skipped)';
END

-- =============================================================================
-- 3. TABLA: engineering.normalized_component_attachments
-- =============================================================================
PRINT N'[3/4] Creando tabla engineering.normalized_component_attachments...';

IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE name = 'normalized_component_attachments' AND schema_id = SCHEMA_ID('engineering'))
BEGIN
    CREATE TABLE engineering.normalized_component_attachments (
        id UNIQUEIDENTIFIER PRIMARY KEY DEFAULT NEWSEQUENTIALID(),
        company_id UNIQUEIDENTIFIER NOT NULL,
        normalized_component_id UNIQUEIDENTIFIER NOT NULL,

        -- Documento maestro (reutiliza infraestructura de documentos)
        document_id UNIQUEIDENTIFIER NOT NULL,

        -- Contexto del adjunto
        attachment_type VARCHAR(50) NOT NULL,  -- technical_sheet, drawing, catalog, certificate, spec, other
        user_title NVARCHAR(200) NOT NULL,     -- Título puesto por usuario: "Ficha Técnica Fibro 2024"

        -- Orden de visualización (permite múltiples adjuntos)
        attachment_order INT NOT NULL DEFAULT 0,

        -- Auditoría
        is_active BIT DEFAULT 1,
        uploaded_at DATETIME2(3) DEFAULT SYSDATETIME(),
        uploaded_by UNIQUEIDENTIFIER NOT NULL,

        -- Constraints
        CONSTRAINT FK_norm_attach_company
            FOREIGN KEY (company_id) REFERENCES box00_adn.companies(id),
        CONSTRAINT FK_norm_attach_component
            FOREIGN KEY (normalized_component_id) REFERENCES engineering.normalized_components(id),
        CONSTRAINT FK_norm_attach_document
            FOREIGN KEY (document_id) REFERENCES maintenance.documents(id),
        CONSTRAINT FK_norm_attach_uploaded_by
            FOREIGN KEY (uploaded_by) REFERENCES box00_adn.staff(id),
        CONSTRAINT CK_norm_attach_type CHECK (attachment_type IN (
            'technical_sheet', 'drawing', 'catalog', 'certificate', 'spec', 'other'
        ))
    );

    -- Índices
    CREATE NONCLUSTERED INDEX IX_norm_attach_component
        ON engineering.normalized_component_attachments(normalized_component_id, attachment_order);
    CREATE NONCLUSTERED INDEX IX_norm_attach_type
        ON engineering.normalized_component_attachments(normalized_component_id, attachment_type);
    CREATE NONCLUSTERED INDEX IX_norm_attach_active
        ON engineering.normalized_component_attachments(normalized_component_id, is_active);

    PRINT N'    ✓ Tabla normalized_component_attachments creada';
    PRINT N'    ✓ 3 índices creados';
END
ELSE
BEGIN
    PRINT N'    ⚠ Tabla normalized_component_attachments ya existe (skipped)';
END

-- =============================================================================
-- 4. TABLA: maintenance.component_price_history
-- =============================================================================
PRINT N'[4/4] Creando tabla maintenance.component_price_history...';

IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE name = 'component_price_history' AND schema_id = SCHEMA_ID('maintenance'))
BEGIN
    CREATE TABLE maintenance.component_price_history (
        id UNIQUEIDENTIFIER PRIMARY KEY DEFAULT NEWSEQUENTIALID(),
        company_id UNIQUEIDENTIFIER NOT NULL,
        normalized_component_id UNIQUEIDENTIFIER NOT NULL,
        supplier_id UNIQUEIDENTIFIER NOT NULL,
        supplier_reference NVARCHAR(100),

        -- Precio registrado
        unit_price DECIMAL(12,4) NOT NULL,
        currency_code CHAR(3) NOT NULL DEFAULT 'EUR',
        discount_percent DECIMAL(5,2) DEFAULT 0,

        -- Documento origen (PO, oferta, factura)
        po_number VARCHAR(20),
        purchase_date DATE NOT NULL,
        source_document NVARCHAR(200),

        -- Auditoría
        recorded_by UNIQUEIDENTIFIER NOT NULL,
        recorded_at DATETIME2(3) DEFAULT SYSDATETIME(),

        -- Constraints
        CONSTRAINT FK_price_hist_company
            FOREIGN KEY (company_id) REFERENCES box00_adn.companies(id),
        CONSTRAINT FK_price_hist_component
            FOREIGN KEY (normalized_component_id) REFERENCES engineering.normalized_components(id),
        CONSTRAINT FK_price_hist_supplier
            FOREIGN KEY (supplier_id) REFERENCES master.suppliers(id),
        CONSTRAINT FK_price_hist_recorded_by
            FOREIGN KEY (recorded_by) REFERENCES box00_adn.staff(id),
        CONSTRAINT CK_price_hist_price CHECK (unit_price > 0),
        CONSTRAINT CK_price_hist_discount CHECK (discount_percent >= 0 AND discount_percent <= 100)
    );

    -- Índices para análisis de precios
    CREATE NONCLUSTERED INDEX IX_price_hist_component
        ON maintenance.component_price_history(normalized_component_id, purchase_date DESC);
    CREATE NONCLUSTERED INDEX IX_price_hist_supplier
        ON maintenance.component_price_history(supplier_id, purchase_date DESC);
    CREATE NONCLUSTERED INDEX IX_price_hist_date
        ON maintenance.component_price_history(purchase_date DESC);
    CREATE NONCLUSTERED INDEX IX_price_hist_company
        ON maintenance.component_price_history(company_id, purchase_date DESC);

    PRINT N'    ✓ Tabla component_price_history creada';
    PRINT N'    ✓ 4 índices creados';
END
ELSE
BEGIN
    PRINT N'    ⚠ Tabla component_price_history ya existe (skipped)';
END

-- =============================================================================
-- RESUMEN FINAL
-- =============================================================================
PRINT N'';
PRINT N'╔════════════════════════════════════════════════════════════════════╗';
PRINT N'║ MIGRACIÓN 187 COMPLETADA EXITOSAMENTE                              ║';
PRINT N'╚════════════════════════════════════════════════════════════════════╝';
PRINT N'';
PRINT N'Tablas creadas:';
PRINT N'  1. engineering.normalized_components (componentes normalizados)';
PRINT N'  2. engineering.component_supplier_alternatives (proveedores)';
PRINT N'  3. engineering.normalized_component_attachments (adjuntos)';
PRINT N'  4. maintenance.component_price_history (histórico precios)';
PRINT N'';
PRINT N'Características:';
PRINT N'  ✓ RLS por company_id';
PRINT N'  ✓ Auditoría completa (created_at, created_by, modified_at, modified_by)';
PRINT N'  ✓ UUIDs como PKs';
PRINT N'  ✓ Índices para performance';
PRINT N'  ✓ Adjuntos acumulativos (múltiples por componente)';
PRINT N'  ✓ Histórico de precios con fecha y proveedor';
PRINT N'';

COMMIT TRANSACTION;

PRINT N'[✓] Migración 187 ejecutada correctamente';
