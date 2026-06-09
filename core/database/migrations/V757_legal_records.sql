/* ============================================================================
   V757 - Registros legales RGPD / ISO 27001 / TISAX - Ola 2 (B2)
   ----------------------------------------------------------------------------
   Crea las tablas legalmente exigibles que hoy no existen: RAT (art.30),
   brechas (art.33-34), DPIA (art.35), DPA (art.28), riesgos SI (27001 6.1),
   SoA (6.1.3, 93 controles Anexo A), inventario de activos de informacion
   (A.5.9) y clasificacion de informacion (TISAX). Schemas: compliance + security.

   Convencion: id UNIQUEIDENTIFIER PK DEFAULT NEWID(); company_id NOT NULL;
   status CHECK ('draft','approved','closed'); is_demo_data BIT DEFAULT 0.
   Linea roja: el seed de los 93 controles SoA NO se incluye aqui (se carga
   aparte con justificacion vacia a rellenar; no se fabrica evidencia).
   Idempotente. ASCII-only en comentarios. Orden: referenciadas primero.
   ============================================================================ */
SET NOCOUNT ON;
GO

/* 1. RAT - Registro de Actividades de Tratamiento (RGPD art.30) ---------- */
IF OBJECT_ID('compliance.processing_activities','U') IS NULL
BEGIN
  CREATE TABLE compliance.processing_activities (
    id                   UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_rat_id DEFAULT NEWID(),
    company_id           UNIQUEIDENTIFIER NOT NULL,
    activity_code        VARCHAR(40)      NOT NULL,
    activity_name        NVARCHAR(200)    NOT NULL,
    purpose              NVARCHAR(MAX)    NOT NULL,
    legal_basis          VARCHAR(40)      NOT NULL,
    legal_basis_detail   NVARCHAR(500)    NULL,
    data_subject_cats    NVARCHAR(MAX)    NOT NULL,
    data_categories      NVARCHAR(MAX)    NOT NULL,
    special_categories   BIT              NOT NULL CONSTRAINT DF_rat_special DEFAULT 0,
    recipients           NVARCHAR(MAX)    NULL,
    intl_transfers       BIT              NOT NULL CONSTRAINT DF_rat_intl DEFAULT 0,
    intl_transfer_detail NVARCHAR(MAX)    NULL,
    retention_period     NVARCHAR(200)    NOT NULL,
    security_measures    NVARCHAR(MAX)    NOT NULL,
    controller_name      NVARCHAR(200)    NOT NULL,
    dpo_contact          NVARCHAR(200)    NULL,
    review_date          DATE             NULL,
    status               VARCHAR(20)      NOT NULL CONSTRAINT DF_rat_status DEFAULT 'draft',
    approved_by          UNIQUEIDENTIFIER NULL,
    approved_at          DATETIME2(7)     NULL,
    is_demo_data         BIT              NOT NULL CONSTRAINT DF_rat_demo DEFAULT 0,
    created_at           DATETIME2(7)     NOT NULL CONSTRAINT DF_rat_created DEFAULT SYSUTCDATETIME(),
    created_by           UNIQUEIDENTIFIER NULL,
    modified_at          DATETIME2(7)     NULL,
    modified_by          UNIQUEIDENTIFIER NULL,
    CONSTRAINT PK_rat PRIMARY KEY CLUSTERED (id),
    CONSTRAINT UQ_rat_code UNIQUE (company_id, activity_code),
    CONSTRAINT CK_rat_status CHECK (status IN ('draft','approved','closed')),
    CONSTRAINT CK_rat_basis CHECK (legal_basis IN ('consentimiento','contrato','obligacion_legal','interes_vital','interes_publico','interes_legitimo'))
  );
  CREATE INDEX IX_rat_company ON compliance.processing_activities(company_id, status);
END
GO

/* 2. Inventario de Activos de Informacion (ISO 27001 A.5.9) -------------- */
IF OBJECT_ID('security.information_assets','U') IS NULL
BEGIN
  CREATE TABLE security.information_assets (
    id                  UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_iasset_id DEFAULT NEWID(),
    company_id          UNIQUEIDENTIFIER NOT NULL,
    asset_code          VARCHAR(40)      NOT NULL,
    asset_name          NVARCHAR(200)    NOT NULL,
    asset_type          VARCHAR(20)      NOT NULL,
    owner               NVARCHAR(200)    NOT NULL,
    classification      VARCHAR(20)      NOT NULL CONSTRAINT DF_iasset_class DEFAULT 'interno',
    location            NVARCHAR(200)    NULL,
    criticality         VARCHAR(20)      NOT NULL CONSTRAINT DF_iasset_crit DEFAULT 'media',
    cia_confidentiality TINYINT          NULL,
    cia_integrity       TINYINT          NULL,
    cia_availability    TINYINT          NULL,
    review_date         DATE             NULL,
    status              VARCHAR(20)      NOT NULL CONSTRAINT DF_iasset_status DEFAULT 'draft',
    approved_by         UNIQUEIDENTIFIER NULL,
    approved_at         DATETIME2(7)     NULL,
    is_demo_data        BIT              NOT NULL CONSTRAINT DF_iasset_demo DEFAULT 0,
    created_at          DATETIME2(7)     NOT NULL CONSTRAINT DF_iasset_created DEFAULT SYSUTCDATETIME(),
    created_by          UNIQUEIDENTIFIER NULL,
    modified_at         DATETIME2(7)     NULL,
    modified_by         UNIQUEIDENTIFIER NULL,
    CONSTRAINT PK_iasset PRIMARY KEY CLUSTERED (id),
    CONSTRAINT UQ_iasset_code UNIQUE (company_id, asset_code),
    CONSTRAINT CK_iasset_status CHECK (status IN ('draft','approved','closed')),
    CONSTRAINT CK_iasset_type CHECK (asset_type IN ('dato','sistema','software','hardware','servicio','soporte_fisico','personas')),
    CONSTRAINT CK_iasset_class CHECK (classification IN ('publico','interno','confidencial','secreto')),
    CONSTRAINT CK_iasset_crit CHECK (criticality IN ('baja','media','alta','critica')),
    CONSTRAINT CK_iasset_cia_c CHECK (cia_confidentiality IS NULL OR cia_confidentiality BETWEEN 1 AND 3),
    CONSTRAINT CK_iasset_cia_i CHECK (cia_integrity IS NULL OR cia_integrity BETWEEN 1 AND 3),
    CONSTRAINT CK_iasset_cia_a CHECK (cia_availability IS NULL OR cia_availability BETWEEN 1 AND 3)
  );
  CREATE INDEX IX_iasset_company ON security.information_assets(company_id, asset_type, classification, criticality);
END
GO

/* 3. SoA - Declaracion de Aplicabilidad (ISO 27001 6.1.3 / Anexo A) ------ */
IF OBJECT_ID('security.soa_controls','U') IS NULL
BEGIN
  CREATE TABLE security.soa_controls (
    id                   UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_soa_id DEFAULT NEWID(),
    company_id           UNIQUEIDENTIFIER NOT NULL,
    control_code         VARCHAR(15)      NOT NULL,
    control_name         NVARCHAR(300)    NOT NULL,
    control_category     VARCHAR(30)      NOT NULL,
    applicable           BIT              NOT NULL CONSTRAINT DF_soa_applicable DEFAULT 1,
    justification        NVARCHAR(MAX)    NULL,
    implementation_state VARCHAR(25)      NOT NULL CONSTRAINT DF_soa_impl DEFAULT 'no_implementado',
    evidence             NVARCHAR(MAX)    NULL,
    responsible_owner    NVARCHAR(200)    NULL,
    review_date          DATE             NULL,
    status               VARCHAR(20)      NOT NULL CONSTRAINT DF_soa_status DEFAULT 'draft',
    approved_by          UNIQUEIDENTIFIER NULL,
    approved_at          DATETIME2(7)     NULL,
    is_demo_data         BIT              NOT NULL CONSTRAINT DF_soa_demo DEFAULT 0,
    created_at           DATETIME2(7)     NOT NULL CONSTRAINT DF_soa_created DEFAULT SYSUTCDATETIME(),
    created_by           UNIQUEIDENTIFIER NULL,
    modified_at          DATETIME2(7)     NULL,
    modified_by          UNIQUEIDENTIFIER NULL,
    CONSTRAINT PK_soa PRIMARY KEY CLUSTERED (id),
    CONSTRAINT UQ_soa_control UNIQUE (company_id, control_code),
    CONSTRAINT CK_soa_status CHECK (status IN ('draft','approved','closed')),
    CONSTRAINT CK_soa_cat CHECK (control_category IN ('organizativo','personas','fisico','tecnologico')),
    CONSTRAINT CK_soa_impl CHECK (implementation_state IN ('no_implementado','planificado','parcial','implementado','no_aplica'))
  );
  CREATE INDEX IX_soa_company ON security.soa_controls(company_id, applicable, implementation_state);
END
GO

/* 4. Evaluacion de Riesgos SI + tratamiento (ISO 27001 6.1) -------------- */
IF OBJECT_ID('security.risk_assessments','U') IS NULL
BEGIN
  CREATE TABLE security.risk_assessments (
    id                  UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_sirisk_id DEFAULT NEWID(),
    company_id          UNIQUEIDENTIFIER NOT NULL,
    risk_ref            VARCHAR(40)      NOT NULL,
    asset_id            UNIQUEIDENTIFIER NULL,
    asset_description   NVARCHAR(200)    NOT NULL,
    threat              NVARCHAR(MAX)    NOT NULL,
    vulnerability       NVARCHAR(MAX)    NOT NULL,
    likelihood          TINYINT          NOT NULL,
    impact              TINYINT          NOT NULL,
    risk_score          AS (CAST(likelihood AS INT) * CAST(impact AS INT)) PERSISTED,
    risk_level          VARCHAR(20)      NOT NULL CONSTRAINT DF_sirisk_level DEFAULT 'medio',
    treatment           VARCHAR(20)      NOT NULL,
    control_applied     NVARCHAR(MAX)    NULL,
    soa_control_id      UNIQUEIDENTIFIER NULL,
    responsible_owner   NVARCHAR(200)    NOT NULL,
    residual_likelihood TINYINT          NULL,
    residual_impact     TINYINT          NULL,
    treatment_state     VARCHAR(20)      NOT NULL CONSTRAINT DF_sirisk_tstate DEFAULT 'abierto',
    review_date         DATE             NULL,
    status              VARCHAR(20)      NOT NULL CONSTRAINT DF_sirisk_status DEFAULT 'draft',
    approved_by         UNIQUEIDENTIFIER NULL,
    approved_at         DATETIME2(7)     NULL,
    is_demo_data        BIT              NOT NULL CONSTRAINT DF_sirisk_demo DEFAULT 0,
    created_at          DATETIME2(7)     NOT NULL CONSTRAINT DF_sirisk_created DEFAULT SYSUTCDATETIME(),
    created_by          UNIQUEIDENTIFIER NULL,
    modified_at         DATETIME2(7)     NULL,
    modified_by         UNIQUEIDENTIFIER NULL,
    CONSTRAINT PK_sirisk PRIMARY KEY CLUSTERED (id),
    CONSTRAINT UQ_sirisk_ref UNIQUE (company_id, risk_ref),
    CONSTRAINT FK_sirisk_asset FOREIGN KEY (asset_id) REFERENCES security.information_assets(id),
    CONSTRAINT FK_sirisk_soa FOREIGN KEY (soa_control_id) REFERENCES security.soa_controls(id),
    CONSTRAINT CK_sirisk_status CHECK (status IN ('draft','approved','closed')),
    CONSTRAINT CK_sirisk_level CHECK (risk_level IN ('bajo','medio','alto','critico')),
    CONSTRAINT CK_sirisk_treat CHECK (treatment IN ('mitigar','aceptar','transferir','eliminar')),
    CONSTRAINT CK_sirisk_tstate CHECK (treatment_state IN ('abierto','en_curso','tratado','aceptado')),
    CONSTRAINT CK_sirisk_like CHECK (likelihood BETWEEN 1 AND 5),
    CONSTRAINT CK_sirisk_imp CHECK (impact BETWEEN 1 AND 5),
    CONSTRAINT CK_sirisk_rlike CHECK (residual_likelihood IS NULL OR residual_likelihood BETWEEN 1 AND 5),
    CONSTRAINT CK_sirisk_rimp CHECK (residual_impact IS NULL OR residual_impact BETWEEN 1 AND 5)
  );
  CREATE INDEX IX_sirisk_company ON security.risk_assessments(company_id, treatment_state, risk_level);
END
GO

/* 5. DPIA - Evaluacion de Impacto (RGPD art.35) ------------------------- */
IF OBJECT_ID('compliance.dpia_assessments','U') IS NULL
BEGIN
  CREATE TABLE compliance.dpia_assessments (
    id                     UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_dpia_id DEFAULT NEWID(),
    company_id             UNIQUEIDENTIFIER NOT NULL,
    dpia_ref               VARCHAR(40)      NOT NULL,
    processing_activity_id UNIQUEIDENTIFIER NULL,
    title                  NVARCHAR(200)    NOT NULL,
    necessity_assessment   NVARCHAR(MAX)    NOT NULL,
    risks_identified       NVARCHAR(MAX)    NOT NULL,
    mitigation_measures    NVARCHAR(MAX)    NOT NULL,
    residual_risk          VARCHAR(20)      NOT NULL CONSTRAINT DF_dpia_residual DEFAULT 'medio',
    prior_consultation     BIT              NOT NULL CONSTRAINT DF_dpia_prior DEFAULT 0,
    prior_consultation_at  DATETIME2(7)     NULL,
    dpo_opinion            NVARCHAR(MAX)    NULL,
    dpo_approved_by        UNIQUEIDENTIFIER NULL,
    dpo_approved_at        DATETIME2(7)     NULL,
    review_date            DATE             NULL,
    status                 VARCHAR(20)      NOT NULL CONSTRAINT DF_dpia_status DEFAULT 'draft',
    approved_by            UNIQUEIDENTIFIER NULL,
    approved_at            DATETIME2(7)     NULL,
    is_demo_data           BIT              NOT NULL CONSTRAINT DF_dpia_demo DEFAULT 0,
    created_at             DATETIME2(7)     NOT NULL CONSTRAINT DF_dpia_created DEFAULT SYSUTCDATETIME(),
    created_by             UNIQUEIDENTIFIER NULL,
    modified_at            DATETIME2(7)     NULL,
    modified_by            UNIQUEIDENTIFIER NULL,
    CONSTRAINT PK_dpia PRIMARY KEY CLUSTERED (id),
    CONSTRAINT UQ_dpia_ref UNIQUE (company_id, dpia_ref),
    CONSTRAINT FK_dpia_activity FOREIGN KEY (processing_activity_id) REFERENCES compliance.processing_activities(id),
    CONSTRAINT CK_dpia_status CHECK (status IN ('draft','approved','closed')),
    CONSTRAINT CK_dpia_residual CHECK (residual_risk IN ('bajo','medio','alto'))
  );
  CREATE INDEX IX_dpia_company ON compliance.dpia_assessments(company_id, status, residual_risk);
END
GO

/* 6. Brechas de Datos (RGPD art.33-34) ---------------------------------- */
IF OBJECT_ID('compliance.data_breaches','U') IS NULL
BEGIN
  CREATE TABLE compliance.data_breaches (
    id                   UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_breach_id DEFAULT NEWID(),
    company_id           UNIQUEIDENTIFIER NOT NULL,
    breach_ref           VARCHAR(40)      NOT NULL,
    detected_at          DATETIME2(7)     NOT NULL,
    occurred_at          DATETIME2(7)     NULL,
    description          NVARCHAR(MAX)    NOT NULL,
    breach_type          VARCHAR(30)      NOT NULL,
    affected_data        NVARCHAR(MAX)    NOT NULL,
    affected_count       INT              NULL,
    risk_level           VARCHAR(20)      NOT NULL CONSTRAINT DF_breach_risk DEFAULT 'medio',
    notified_aepd        BIT              NOT NULL CONSTRAINT DF_breach_naepd DEFAULT 0,
    notified_aepd_at     DATETIME2(7)     NULL,
    aepd_reference       NVARCHAR(100)    NULL,
    notified_subjects    BIT              NOT NULL CONSTRAINT DF_breach_nsubj DEFAULT 0,
    notified_subjects_at DATETIME2(7)     NULL,
    within_72h           AS (CASE WHEN notified_aepd_at IS NOT NULL AND DATEDIFF(HOUR, detected_at, notified_aepd_at) <= 72 THEN 1 ELSE 0 END) PERSISTED,
    containment_measures NVARCHAR(MAX)    NULL,
    breach_state         VARCHAR(20)      NOT NULL CONSTRAINT DF_breach_state DEFAULT 'abierta',
    status               VARCHAR(20)      NOT NULL CONSTRAINT DF_breach_status DEFAULT 'draft',
    approved_by          UNIQUEIDENTIFIER NULL,
    approved_at          DATETIME2(7)     NULL,
    is_demo_data         BIT              NOT NULL CONSTRAINT DF_breach_demo DEFAULT 0,
    created_at           DATETIME2(7)     NOT NULL CONSTRAINT DF_breach_created DEFAULT SYSUTCDATETIME(),
    created_by           UNIQUEIDENTIFIER NULL,
    modified_at          DATETIME2(7)     NULL,
    modified_by          UNIQUEIDENTIFIER NULL,
    CONSTRAINT PK_breach PRIMARY KEY CLUSTERED (id),
    CONSTRAINT UQ_breach_ref UNIQUE (company_id, breach_ref),
    CONSTRAINT CK_breach_status CHECK (status IN ('draft','approved','closed')),
    CONSTRAINT CK_breach_type CHECK (breach_type IN ('confidencialidad','integridad','disponibilidad','mixta')),
    CONSTRAINT CK_breach_risk CHECK (risk_level IN ('bajo','medio','alto')),
    CONSTRAINT CK_breach_state CHECK (breach_state IN ('abierta','contenida','cerrada'))
  );
  CREATE INDEX IX_breach_company ON compliance.data_breaches(company_id, breach_state, detected_at DESC);
END
GO

/* 7. Contratos de Encargado / DPA (RGPD art.28) ------------------------- */
IF OBJECT_ID('compliance.processor_agreements','U') IS NULL
BEGIN
  CREATE TABLE compliance.processor_agreements (
    id                  UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_dpa_id DEFAULT NEWID(),
    company_id          UNIQUEIDENTIFIER NOT NULL,
    dpa_ref             VARCHAR(40)      NOT NULL,
    processor_name      NVARCHAR(200)    NOT NULL,
    processor_country   NVARCHAR(100)    NULL,
    subject_matter      NVARCHAR(MAX)    NOT NULL,
    data_processed      NVARCHAR(MAX)    NOT NULL,
    processing_duration NVARCHAR(200)    NOT NULL,
    subprocessors       NVARCHAR(MAX)    NULL,
    guarantees          NVARCHAR(MAX)    NOT NULL,
    intl_transfer       BIT              NOT NULL CONSTRAINT DF_dpa_intl DEFAULT 0,
    transfer_safeguard  NVARCHAR(200)    NULL,
    signed_date         DATE             NULL,
    expiry_date         DATE             NULL,
    status              VARCHAR(20)      NOT NULL CONSTRAINT DF_dpa_status DEFAULT 'draft',
    approved_by         UNIQUEIDENTIFIER NULL,
    approved_at         DATETIME2(7)     NULL,
    is_demo_data        BIT              NOT NULL CONSTRAINT DF_dpa_demo DEFAULT 0,
    created_at          DATETIME2(7)     NOT NULL CONSTRAINT DF_dpa_created DEFAULT SYSUTCDATETIME(),
    created_by          UNIQUEIDENTIFIER NULL,
    modified_at         DATETIME2(7)     NULL,
    modified_by         UNIQUEIDENTIFIER NULL,
    CONSTRAINT PK_dpa PRIMARY KEY CLUSTERED (id),
    CONSTRAINT UQ_dpa_ref UNIQUE (company_id, dpa_ref),
    CONSTRAINT CK_dpa_status CHECK (status IN ('draft','approved','closed'))
  );
  CREATE INDEX IX_dpa_company ON compliance.processor_agreements(company_id, status, expiry_date);
END
GO

/* 8. Clasificacion de Informacion (TISAX / A.5.12-13) ------------------- */
IF OBJECT_ID('security.classification_levels','U') IS NULL
BEGIN
  CREATE TABLE security.classification_levels (
    id             UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_clvl_id DEFAULT NEWID(),
    company_id     UNIQUEIDENTIFIER NOT NULL,
    level_code     VARCHAR(20)      NOT NULL,
    level_order    TINYINT          NOT NULL,
    level_name     NVARCHAR(100)    NOT NULL,
    handling_rules NVARCHAR(MAX)    NOT NULL,
    color_hex      VARCHAR(7)       NULL,
    status         VARCHAR(20)      NOT NULL CONSTRAINT DF_clvl_status DEFAULT 'draft',
    approved_by    UNIQUEIDENTIFIER NULL,
    approved_at    DATETIME2(7)     NULL,
    is_demo_data   BIT              NOT NULL CONSTRAINT DF_clvl_demo DEFAULT 0,
    created_at     DATETIME2(7)     NOT NULL CONSTRAINT DF_clvl_created DEFAULT SYSUTCDATETIME(),
    created_by     UNIQUEIDENTIFIER NULL,
    modified_at    DATETIME2(7)     NULL,
    modified_by    UNIQUEIDENTIFIER NULL,
    CONSTRAINT PK_clvl PRIMARY KEY CLUSTERED (id),
    CONSTRAINT UQ_clvl_code UNIQUE (company_id, level_code),
    CONSTRAINT CK_clvl_status CHECK (status IN ('draft','approved','closed')),
    CONSTRAINT CK_clvl_code CHECK (level_code IN ('publico','interno','confidencial','secreto'))
  );
END
GO
IF OBJECT_ID('security.classification_assignments','U') IS NULL
BEGIN
  CREATE TABLE security.classification_assignments (
    id                UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_cassign_id DEFAULT NEWID(),
    company_id        UNIQUEIDENTIFIER NOT NULL,
    object_type       VARCHAR(20)      NOT NULL,
    object_ref        NVARCHAR(300)    NOT NULL,
    level_code        VARCHAR(20)      NOT NULL,
    classified_reason NVARCHAR(MAX)    NULL,
    status            VARCHAR(20)      NOT NULL CONSTRAINT DF_cassign_status DEFAULT 'draft',
    approved_by       UNIQUEIDENTIFIER NULL,
    approved_at       DATETIME2(7)     NULL,
    is_demo_data      BIT              NOT NULL CONSTRAINT DF_cassign_demo DEFAULT 0,
    created_at        DATETIME2(7)     NOT NULL CONSTRAINT DF_cassign_created DEFAULT SYSUTCDATETIME(),
    created_by        UNIQUEIDENTIFIER NULL,
    modified_at       DATETIME2(7)     NULL,
    modified_by       UNIQUEIDENTIFIER NULL,
    CONSTRAINT PK_cassign PRIMARY KEY CLUSTERED (id),
    CONSTRAINT CK_cassign_status CHECK (status IN ('draft','approved','closed')),
    CONSTRAINT CK_cassign_otype CHECK (object_type IN ('documento','activo','tabla','dato','otro')),
    CONSTRAINT CK_cassign_level CHECK (level_code IN ('publico','interno','confidencial','secreto'))
  );
  CREATE INDEX IX_cassign ON security.classification_assignments(company_id, object_type, level_code);
END
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='757')
  INSERT INTO dbo.migration_history (version, script_name, checksum)
  VALUES ('757','V757_legal_records.sql','V757-LEGAL-RECORDS-RGPD-ISO27001-OLA2-B2');
GO
