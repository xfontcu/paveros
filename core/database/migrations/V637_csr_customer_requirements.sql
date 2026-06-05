-- =============================================================================
-- V637 — Customer Specific Requirements (CSR) — IATF 16949 Annex B
-- =============================================================================
-- Sprint H3 Concilio — Director 2026-05-31
--
-- PROBLEMA RAÍZ:
--   Gap absoluto identificado en el Concilio Bloque D: IATF 16949 Annex B
--   exige que la organización identifique, implemente y mantenga todas las
--   CSR (Customer Specific Requirements) de sus clientes OEM.
--   PaverOS no tiene ninguna estructura para registrarlas ni para vincular
--   el cumplimiento a troqueles y componentes concretos.
--
-- CONTENIDO:
--   C1. master.csr_requirements          (catálogo maestro de CSR)
--   C2. engineering.die_component_csr_links (pivot CSR ↔ troquel/componente)
--   C3. Seeds: 5 CSR de referencia (estructura — sin datos comerciales reales)
--   C4. INV-CSR-MANDATORY-COMPLIANCE
--   C5. Registro dbo.migration_history
--
-- NORMA: IATF 16949:2016 Annex B ("Customer Specific Requirements") +
--        ADR-008 BD Perfecta · PGO (Generosidad Operativa)
-- ESTILO: idempotente · solo aditivo · SYSUTCDATETIME() · XACT_ABORT ON
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

PRINT '════ V637 START ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' ════';
GO

-- ─── C1. master.csr_requirements ─────────────────────────────────────────────
-- Catálogo maestro de Customer Specific Requirements.
-- Cada fila representa un requisito específico de un cliente OEM que Pàver
-- debe cumplir para homologar/mantener el suministro.
--
-- requirement_code: clave legible, incluye el OEM y versión del documento.
--   Formato sugerido: "<OEM>-<DOC>-<AÑO>-<SEQ>" (ej. "VW-FORMEL-Q-2024-001").
-- customer_id: FK opcional a box00_adn.companies; NULL si el cliente no está
--   todavía registrado en el maestro de empresas.
-- norm_reference: referencia al documento oficial del OEM (Formel Q, VDA 6.3…).
-- requirement_type: categoría funcional del requisito.
-- severity: 'mandatory' = bloquea suministro si incumple.
-- review_frequency_days: periodicidad de revisión interna (ej. 365 = anual).
-- compliance_evidence: texto libre (o URL a documento en SharePoint/Teams)
--   que describe cómo Pàver demuestra el cumplimiento.
-- =============================================================================
IF OBJECT_ID('master.csr_requirements') IS NULL
BEGIN
    CREATE TABLE master.csr_requirements (
        -- ── Identificación ──────────────────────────────────────────────────
        id                      UNIQUEIDENTIFIER NOT NULL
                                    CONSTRAINT PK_csr_requirements PRIMARY KEY CLUSTERED
                                    DEFAULT NEWSEQUENTIALID(),
        requirement_code        VARCHAR(50)      NOT NULL,
            CONSTRAINT UQ_csr_requirements_code UNIQUE (requirement_code),

        -- ── Cliente ─────────────────────────────────────────────────────────
        customer_id             UNIQUEIDENTIFIER NULL
                                    CONSTRAINT FK_csr_customer
                                    REFERENCES box00_adn.companies (id),
        customer_name           NVARCHAR(200)    NOT NULL,          -- "Volkswagen", "BMW Group"…

        -- ── Referencia normativa ─────────────────────────────────────────────
        norm_reference          VARCHAR(100)     NULL,              -- "Formel Q Konkret 8.0", "VDA 6.3 Spec 2023"
        title                   NVARCHAR(300)    NOT NULL,
        description             NVARCHAR(MAX)    NULL,

        -- ── Clasificación ───────────────────────────────────────────────────
        requirement_type        VARCHAR(40)      NOT NULL
                                    CONSTRAINT CK_csr_req_type CHECK (requirement_type IN (
                                        'process', 'documentation', 'testing',
                                        'packaging', 'traceability', 'compliance',
                                        'sustainability', 'other'
                                    )),
        severity                VARCHAR(10)      NOT NULL
                                    CONSTRAINT CK_csr_severity CHECK (severity IN (
                                        'mandatory', 'strong', 'recommended', 'optional'
                                    )),

        -- ── Vigencia y revisión ──────────────────────────────────────────────
        effective_from          DATE             NULL,
        effective_until         DATE             NULL,
        review_frequency_days   INT              NULL,              -- 365 = revisión anual
        last_review_date        DATE             NULL,

        -- ── Evidencia de cumplimiento ────────────────────────────────────────
        compliance_evidence     NVARCHAR(MAX)    NULL,

        -- ── Estado y auditoría ───────────────────────────────────────────────
        is_active               BIT              NOT NULL
                                    CONSTRAINT DF_csr_req_active DEFAULT 1,
        created_at              DATETIME2(3)     NOT NULL
                                    CONSTRAINT DF_csr_req_created_at DEFAULT SYSUTCDATETIME(),
        modified_at             DATETIME2(3)     NOT NULL
                                    CONSTRAINT DF_csr_req_modified_at DEFAULT SYSUTCDATETIME(),
        company_id              UNIQUEIDENTIFIER NULL
                                    CONSTRAINT FK_csr_req_company
                                    REFERENCES box00_adn.companies (id),
        created_by              UNIQUEIDENTIFIER NULL
                                    CONSTRAINT FK_csr_req_created_by
                                    REFERENCES box00_adn.staff (id),
        modified_by             UNIQUEIDENTIFIER NULL
                                    CONSTRAINT FK_csr_req_modified_by
                                    REFERENCES box00_adn.staff (id),
        is_demo_data            BIT              NOT NULL
                                    CONSTRAINT DF_csr_req_demo
                                    DEFAULT dbo.fn_resolve_is_demo_from_session()
    );
    PRINT '  [C1] master.csr_requirements CREADA';
END
ELSE
    PRINT '  [C1] master.csr_requirements ya existía — omitido';
GO

-- Índice secundario para consultas por cliente (frecuente en panel CSR)
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE object_id = OBJECT_ID('master.csr_requirements')
      AND name = 'IX_csr_requirements_customer'
)
BEGIN
    CREATE INDEX IX_csr_requirements_customer
        ON master.csr_requirements (customer_id, is_active)
        INCLUDE (requirement_code, severity, requirement_type);
    PRINT '  [C1] IX_csr_requirements_customer CREADO';
END
ELSE
    PRINT '  [C1] IX_csr_requirements_customer ya existía — omitido';
GO

-- Índice por severity+tipo (panel de compliance: filtros más frecuentes)
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE object_id = OBJECT_ID('master.csr_requirements')
      AND name = 'IX_csr_requirements_severity_type'
)
BEGIN
    CREATE INDEX IX_csr_requirements_severity_type
        ON master.csr_requirements (severity, requirement_type, is_active)
        INCLUDE (requirement_code, customer_name, title);
    PRINT '  [C1] IX_csr_requirements_severity_type CREADO';
END
ELSE
    PRINT '  [C1] IX_csr_requirements_severity_type ya existía — omitido';
GO

-- ─── C2. engineering.die_component_csr_links ─────────────────────────────────
-- Pivot que vincula cada CSR con el/los troquel(es) y/o componente(s)
-- a los que aplica. Modela los dos niveles:
--   - Nivel COMPONENTE: die_component_id NOT NULL, die_id NULL
--     (p.ej. este punzón específico debe cumplir FAI 100%)
--   - Nivel TROQUEL: die_id NOT NULL, die_component_id NULL
--     (p.ej. el troquel M-2395 completo debe tener PPAP documentado en alemán)
--
-- CK_csr_target garantiza que al menos uno de los dos FK tenga valor.
-- compliance_status: estado actual de cumplimiento para este enlace concreto.
-- evidence_document_id: enlace futuro a tabla de documentos (nexus.digital_asset_lifecycle).
-- =============================================================================
IF OBJECT_ID('engineering.die_component_csr_links') IS NULL
BEGIN
    CREATE TABLE engineering.die_component_csr_links (
        -- ── Identificación ──────────────────────────────────────────────────
        id                      UNIQUEIDENTIFIER NOT NULL
                                    CONSTRAINT PK_die_component_csr_links PRIMARY KEY CLUSTERED
                                    DEFAULT NEWSEQUENTIALID(),

        -- ── Relaciones (al menos una NOT NULL — ver CK_csr_target) ──────────
        csr_requirement_id      UNIQUEIDENTIFIER NOT NULL
                                    CONSTRAINT FK_dcsl_csr
                                    REFERENCES master.csr_requirements (id),
        die_component_id        UNIQUEIDENTIFIER NULL
                                    CONSTRAINT FK_dcsl_die_component
                                    REFERENCES engineering.die_components (id),
        die_id                  UNIQUEIDENTIFIER NULL
                                    CONSTRAINT FK_dcsl_die
                                    REFERENCES engineering.dies (id),

        -- ── Cumplimiento ────────────────────────────────────────────────────
        compliance_status       VARCHAR(20)      NOT NULL
                                    CONSTRAINT DF_dcsl_compliance DEFAULT 'pending_review'
                                    CONSTRAINT CK_dcsl_compliance CHECK (compliance_status IN (
                                        'compliant', 'non_compliant', 'pending_review', 'exempt'
                                    )),

        -- ── Verificación ────────────────────────────────────────────────────
        verified_by             UNIQUEIDENTIFIER NULL
                                    CONSTRAINT FK_dcsl_verified_by
                                    REFERENCES box00_adn.staff (id),
        verified_at             DATETIME2(3)     NULL,

        -- ── Evidencia documental ─────────────────────────────────────────────
        -- Enlace a nexus.digital_asset_lifecycle (sin FK formal aún; se
        -- formalizará cuando se consolide la tabla de documentos en ADR futuro)
        evidence_document_id    UNIQUEIDENTIFIER NULL,

        -- ── Estado y auditoría ───────────────────────────────────────────────
        is_active               BIT              NOT NULL
                                    CONSTRAINT DF_dcsl_active DEFAULT 1,
        created_at              DATETIME2(3)     NOT NULL
                                    CONSTRAINT DF_dcsl_created_at DEFAULT SYSUTCDATETIME(),

        -- ── Invariante de integridad: al menos un objetivo asignado ─────────
        CONSTRAINT CK_csr_target CHECK (
            die_component_id IS NOT NULL OR die_id IS NOT NULL
        )
    );
    PRINT '  [C2] engineering.die_component_csr_links CREADA';
END
ELSE
    PRINT '  [C2] engineering.die_component_csr_links ya existía — omitido';
GO

-- Índice para consulta "¿qué CSR aplican a este componente?"
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE object_id = OBJECT_ID('engineering.die_component_csr_links')
      AND name = 'IX_dcsl_component_csr'
)
BEGIN
    CREATE INDEX IX_dcsl_component_csr
        ON engineering.die_component_csr_links (die_component_id, is_active)
        INCLUDE (csr_requirement_id, compliance_status);
    PRINT '  [C2] IX_dcsl_component_csr CREADO';
END
ELSE
    PRINT '  [C2] IX_dcsl_component_csr ya existía — omitido';
GO

-- Índice para consulta "¿qué CSR aplican a este troquel?"
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE object_id = OBJECT_ID('engineering.die_component_csr_links')
      AND name = 'IX_dcsl_die_csr'
)
BEGIN
    CREATE INDEX IX_dcsl_die_csr
        ON engineering.die_component_csr_links (die_id, is_active)
        INCLUDE (csr_requirement_id, compliance_status);
    PRINT '  [C2] IX_dcsl_die_csr CREADO';
END
ELSE
    PRINT '  [C2] IX_dcsl_die_csr ya existía — omitido';
GO

-- Índice para panel de compliance: filtrar por estado
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE object_id = OBJECT_ID('engineering.die_component_csr_links')
      AND name = 'IX_dcsl_compliance_status'
)
BEGIN
    CREATE INDEX IX_dcsl_compliance_status
        ON engineering.die_component_csr_links (compliance_status, is_active)
        INCLUDE (csr_requirement_id, die_component_id, die_id);
    PRINT '  [C2] IX_dcsl_compliance_status CREADO';
END
ELSE
    PRINT '  [C2] IX_dcsl_compliance_status ya existía — omitido';
GO

-- ─── C3. Seeds: 5 CSR de referencia (is_demo_data = 1) ───────────────────────
-- Ejemplos estructurales que ilustran los patrones de uso habituales.
-- No representan el texto oficial real de los OEM; son datos de demostración
-- que permiten a ingeniería entender la estructura antes de cargar las CSR reales.
-- Protegidos por is_demo_data = 1 → invisibles en SYSTEM_MODE = NORMAL.
-- =============================================================================

-- VW-FORMEL-Q-001: Documentación PPAP en alemán (mandatory · process)
IF NOT EXISTS (SELECT 1 FROM master.csr_requirements WHERE requirement_code = 'VW-FORMEL-Q-001')
BEGIN
    INSERT INTO master.csr_requirements (
        requirement_code, customer_name, norm_reference,
        title, description,
        requirement_type, severity,
        effective_from, review_frequency_days,
        compliance_evidence, is_active, is_demo_data
    ) VALUES (
        'VW-FORMEL-Q-001',
        'Volkswagen Group',
        'Formel Q Konkret 8.0 — Capítulo 3.2',
        'Documentación PPAP obligatoria en idioma alemán',
        'Todo proveedor de nivel 1 debe entregar la documentación de producción '
            + '(PPAP, control plan, PFMEA) en idioma alemán o en bilingüe DE/EN. '
            + 'Documentación solo en castellano o inglés no es aceptable para '
            + 'auditorías Formel Q realizadas desde Wolfsburg.',
        'documentation',
        'mandatory',
        '2024-01-01',
        365,
        'Pendiente de definir proceso interno de traducción DE; actualmente solo EN/ES.',
        1, 1
    );
    PRINT '  [C3] Seed VW-FORMEL-Q-001 INSERTADO';
END
ELSE
    PRINT '  [C3] Seed VW-FORMEL-Q-001 ya existía — omitido';

-- BMW-QMA-001: Trazabilidad 15 años post-EOP (mandatory · traceability)
IF NOT EXISTS (SELECT 1 FROM master.csr_requirements WHERE requirement_code = 'BMW-QMA-001')
BEGIN
    INSERT INTO master.csr_requirements (
        requirement_code, customer_name, norm_reference,
        title, description,
        requirement_type, severity,
        effective_from, review_frequency_days,
        compliance_evidence, is_active, is_demo_data
    ) VALUES (
        'BMW-QMA-001',
        'BMW Group',
        'BMW QM-Anforderungen an Lieferanten (QMA) Rev. 2023',
        'Trazabilidad de lote y utillaje durante 15 años post-EOP',
        'BMW exige que el proveedor conserve y pueda recuperar registros de '
            + 'trazabilidad de lote (material, tratamiento térmico, metrología) '
            + 'y del utillaje productivo (troqueles, moldes) durante 15 años '
            + 'después del End Of Production (EOP) del vehículo afectado. '
            + 'Los registros deben estar disponibles en un máximo de 48h desde la '
            + 'solicitud de BMW Group Purchasing Quality.',
        'traceability',
        'mandatory',
        '2023-07-01',
        365,
        'PaverOS audit_ledger + engineering.die_components histories. '
            + 'Pendiente verificar política de retención backup > 15 años (ADR-007).',
        1, 1
    );
    PRINT '  [C3] Seed BMW-QMA-001 INSERTADO';
END
ELSE
    PRINT '  [C3] Seed BMW-QMA-001 ya existía — omitido';

-- STELLANTIS-Q-PAC-001: Packaging VCI anti-corrosión (strong · packaging)
IF NOT EXISTS (SELECT 1 FROM master.csr_requirements WHERE requirement_code = 'STELLANTIS-Q-PAC-001')
BEGIN
    INSERT INTO master.csr_requirements (
        requirement_code, customer_name, norm_reference,
        title, description,
        requirement_type, severity,
        effective_from, review_frequency_days,
        compliance_evidence, is_active, is_demo_data
    ) VALUES (
        'STELLANTIS-Q-PAC-001',
        'Stellantis',
        'Stellantis Supplier Quality Requirements — Packaging Spec Q-PAC 2022',
        'Packaging anti-corrosión con film VCI para envíos en periodo de invierno',
        'Para envíos con destino a plantas de Europa del Norte y Central '
            + 'entre el 1 de octubre y el 31 de marzo, Stellantis exige el '
            + 'embalaje de componentes metálicos mecanizados con film VCI '
            + '(Vapour Corrosion Inhibitor) de al menos 50 micras. '
            + 'La omisión puede generar reclamación 8D y penalización económica.',
        'packaging',
        'strong',
        '2022-10-01',
        365,
        'Pendiente validar con Logística (Caja 18) procedimiento embalaje invierno.',
        1, 1
    );
    PRINT '  [C3] Seed STELLANTIS-Q-PAC-001 INSERTADO';
END
ELSE
    PRINT '  [C3] Seed STELLANTIS-Q-PAC-001 ya existía — omitido';

-- FORD-Q1-001: FAI 100% características críticas (mandatory · testing)
IF NOT EXISTS (SELECT 1 FROM master.csr_requirements WHERE requirement_code = 'FORD-Q1-001')
BEGIN
    INSERT INTO master.csr_requirements (
        requirement_code, customer_name, norm_reference,
        title, description,
        requirement_type, severity,
        effective_from, review_frequency_days,
        compliance_evidence, is_active, is_demo_data
    ) VALUES (
        'FORD-Q1-001',
        'Ford Motor Company',
        'Ford Q1 Manufacturing Site Certification — FAIR Requirements 2023',
        'First Article Inspection al 100% de características críticas (CC)',
        'Para piezas o utillajes destinados a programas Ford con características '
            + 'críticas (CC) o significativas (SC) designadas, el proveedor debe '
            + 'realizar un First Article Inspection (FAI) completo al 100% de las '
            + 'características CC antes de la primera entrega. '
            + 'El informe FAI debe presentarse en formato Ford FAIR v2.1 y '
            + 'estar firmado digitalmente por el responsable de calidad del proveedor.',
        'testing',
        'mandatory',
        '2023-01-01',
        180,
        'Metrología (F27) realiza FAI. Pendiente integrar formulario FAIR v2.1 en PaverOS.',
        1, 1
    );
    PRINT '  [C3] Seed FORD-Q1-001 INSERTADO';
END
ELSE
    PRINT '  [C3] Seed FORD-Q1-001 ya existía — omitido';

-- TOYOTA-MMOG-001: Auditoría logística MMOG/LE anual (mandatory · process)
IF NOT EXISTS (SELECT 1 FROM master.csr_requirements WHERE requirement_code = 'TOYOTA-MMOG-001')
BEGIN
    INSERT INTO master.csr_requirements (
        requirement_code, customer_name, norm_reference,
        title, description,
        requirement_type, severity,
        effective_from, review_frequency_days,
        compliance_evidence, is_active, is_demo_data
    ) VALUES (
        'TOYOTA-MMOG-001',
        'Toyota Motor Corporation',
        'MMOG/LE v5 — Material Management Operations Guidelines / Logistics Evaluation',
        'Auditoría logística MMOG/LE anual con puntuación mínima A',
        'Toyota exige que todos los proveedores de nivel 1 completen '
            + 'anualmente la autoevaluación MMOG/LE (Material Management '
            + 'Operations Guidelines / Logistics Evaluation) versión 5. '
            + 'El resultado debe ser Grado A (sin deficiencias críticas). '
            + 'La herramienta oficial es la plataforma Odette/Aiag MMOG-LE online. '
            + 'Puntuaciones B o C requieren plan de acción correctiva en 30 días.',
        'process',
        'mandatory',
        '2024-01-01',
        365,
        'Pendiente: Logística (Caja 18) debe registrar autoevaluación MMOG/LE 2025.',
        1, 1
    );
    PRINT '  [C3] Seed TOYOTA-MMOG-001 INSERTADO';
END
ELSE
    PRINT '  [C3] Seed TOYOTA-MMOG-001 ya existía — omitido';
GO

-- ─── C4. INV-CSR-MANDATORY-COMPLIANCE ────────────────────────────────────────
-- Invariante de compliance (IATF Annex B):
-- Si una CSR es 'mandatory' y existe un enlace activo con compliance_status
-- 'non_compliant', PaverOS debe generar una ALARMA visible en el panel de
-- calidad. Esta query devuelve 0 filas si todo está en orden.
-- =============================================================================
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-CSR-MANDATORY-COMPLIANCE')
BEGIN
    INSERT INTO dbo.business_invariants
        (code, name, description, category, enforcement_mechanism, verification_query, violation_severity, is_active, created_at)
    VALUES (
        'INV-CSR-MANDATORY-COMPLIANCE',
        'CSR obligatorio sin cumplimiento activo detectado',
        'Ninguna CSR con severity=''mandatory'' puede tener un enlace activo '
            + '(die_component_csr_links.is_active=1) en estado non_compliant '
            + 'sin generar una alarma en el panel de calidad. '
            + 'Esta condición bloquea homologaciones y puede comprometer '
            + 'la certificación IATF 16949 (Annex B §1.1).',
        'compliance',
        'nightly_check',
        -- Devuelve filas problemáticas; 0 filas = todo correcto
        'SELECT r.requirement_code, r.customer_name, r.title, '
            + '    l.die_component_id, l.die_id, l.compliance_status '
            + 'FROM master.csr_requirements r '
            + 'JOIN engineering.die_component_csr_links l '
            + '    ON l.csr_requirement_id = r.id AND l.is_active = 1 '
            + 'WHERE r.severity = ''mandatory'' '
            + '  AND r.is_active = 1 '
            + '  AND l.compliance_status = ''non_compliant''',
        'CRITICAL',
        1,
        SYSUTCDATETIME()
    );
    PRINT '  [C4] INV-CSR-MANDATORY-COMPLIANCE REGISTRADO';
END
ELSE
    PRINT '  [C4] INV-CSR-MANDATORY-COMPLIANCE ya existía — omitido';
GO

-- ─── C5. Registro dbo.migration_history ──────────────────────────────────────
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '637')
BEGIN
    INSERT INTO dbo.migration_history
        (version, script_name, applied_by, applied_at, success)
    VALUES (
        '637',
        'V637_csr_customer_requirements.sql',
        SUSER_SNAME(),
        SYSUTCDATETIME(),
        1
    );
    PRINT '  [C5] migration_history V637 REGISTRADO';
END
ELSE
    PRINT '  [C5] migration_history V637 ya existía — omitido';
GO

PRINT '════ V637 END ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' ════';
GO
