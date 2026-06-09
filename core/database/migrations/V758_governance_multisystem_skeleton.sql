/* ============================================================================
   V758 - Esqueleto de gobierno multi-sistema - Ola 3A
   ----------------------------------------------------------------------------
   Cierra los P0 transversales detectados por el panel de 7 expertos (2026-06-08):
   el "esqueleto de gobierno" (politica/contexto/partes interesadas/requisitos
   legales/comunicacion/salidas no conformes/incidentes de seguridad) que hoy
   solo existia para CALIDAD. Con el campo mgmt_system se instancia el MISMO
   registro para cada sistema de gestion: CALIDAD, SGSI (ISO 27001),
   SST (ISO 45001), AMBIENTAL (ISO 14001), ENERGIA (ISO 50001).

   Crea schema governance + 7 tablas nuevas y anade mgmt_system a las 5 tablas
   SGC reutilizables (V756), por defecto 'CALIDAD' (sin regresion en datos).

   Convencion (calcada de V756): id UNIQUEIDENTIFIER PK DEFAULT NEWID();
   company_id NOT NULL; status CHECK ('draft','approved','closed');
   is_demo_data BIT DEFAULT 0; bloque created/modified. Modelo honesto: solo
   status='approved' (is_demo_data=0) = evidencia real. Idempotente. ASCII-only.
   ============================================================================ */
SET NOCOUNT ON;
GO

/* 0. Schema governance ---------------------------------------------------- */
IF SCHEMA_ID('governance') IS NULL EXEC('CREATE SCHEMA governance');
GO

/* 1. Politica del sistema de gestion (clausula 5.2) ----------------------- */
IF OBJECT_ID('governance.policies','U') IS NULL
BEGIN
  CREATE TABLE governance.policies (
    id                 UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_gpol_id DEFAULT NEWID(),
    company_id         UNIQUEIDENTIFIER NOT NULL,
    mgmt_system        VARCHAR(15)      NOT NULL CONSTRAINT DF_gpol_sys DEFAULT 'CALIDAD',
    title              NVARCHAR(200)    NOT NULL,
    policy_text        NVARCHAR(MAX)    NOT NULL,
    version            VARCHAR(20)      NULL,
    effective_date     DATE             NULL,
    review_date        DATE             NULL,
    communicated       BIT              NOT NULL CONSTRAINT DF_gpol_comm DEFAULT 0,
    communication_notes NVARCHAR(MAX)   NULL,
    status             VARCHAR(20)      NOT NULL CONSTRAINT DF_gpol_status DEFAULT 'draft',
    approved_by        UNIQUEIDENTIFIER NULL,
    approved_at        DATETIME2(7)     NULL,
    is_demo_data       BIT              NOT NULL CONSTRAINT DF_gpol_demo DEFAULT 0,
    created_at         DATETIME2(7)     NOT NULL CONSTRAINT DF_gpol_created DEFAULT SYSUTCDATETIME(),
    created_by         UNIQUEIDENTIFIER NULL,
    modified_at        DATETIME2(7)     NULL,
    modified_by        UNIQUEIDENTIFIER NULL,
    CONSTRAINT PK_gpol PRIMARY KEY CLUSTERED (id),
    CONSTRAINT CK_gpol_status CHECK (status IN ('draft','approved','closed')),
    CONSTRAINT CK_gpol_sys CHECK (mgmt_system IN ('CALIDAD','SGSI','SST','AMBIENTAL','ENERGIA'))
  );
  CREATE INDEX IX_gpol_company_sys ON governance.policies(company_id, mgmt_system);
END
GO

/* 2. Contexto de la organizacion (clausula 4.1) --------------------------- */
IF OBJECT_ID('governance.org_context','U') IS NULL
BEGIN
  CREATE TABLE governance.org_context (
    id           UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_gctx_id DEFAULT NEWID(),
    company_id   UNIQUEIDENTIFIER NOT NULL,
    mgmt_system  VARCHAR(15)      NOT NULL CONSTRAINT DF_gctx_sys DEFAULT 'CALIDAD',
    issue_type   VARCHAR(10)      NOT NULL CONSTRAINT DF_gctx_type DEFAULT 'internal',
    category     NVARCHAR(80)     NULL,
    description  NVARCHAR(1000)   NOT NULL,
    relevance    TINYINT          NULL,
    implication  NVARCHAR(1000)   NULL,
    status       VARCHAR(20)      NOT NULL CONSTRAINT DF_gctx_status DEFAULT 'draft',
    approved_by  UNIQUEIDENTIFIER NULL,
    approved_at  DATETIME2(7)     NULL,
    is_demo_data BIT              NOT NULL CONSTRAINT DF_gctx_demo DEFAULT 0,
    created_at   DATETIME2(7)     NOT NULL CONSTRAINT DF_gctx_created DEFAULT SYSUTCDATETIME(),
    created_by   UNIQUEIDENTIFIER NULL,
    modified_at  DATETIME2(7)     NULL,
    modified_by  UNIQUEIDENTIFIER NULL,
    CONSTRAINT PK_gctx PRIMARY KEY CLUSTERED (id),
    CONSTRAINT CK_gctx_status CHECK (status IN ('draft','approved','closed')),
    CONSTRAINT CK_gctx_type CHECK (issue_type IN ('internal','external')),
    CONSTRAINT CK_gctx_sys CHECK (mgmt_system IN ('CALIDAD','SGSI','SST','AMBIENTAL','ENERGIA')),
    CONSTRAINT CK_gctx_relev CHECK (relevance IS NULL OR relevance BETWEEN 1 AND 5)
  );
  CREATE INDEX IX_gctx_company_sys ON governance.org_context(company_id, mgmt_system, issue_type);
END
GO

/* 3. Partes interesadas y sus requisitos (clausula 4.2) ------------------- */
IF OBJECT_ID('governance.interested_parties','U') IS NULL
BEGIN
  CREATE TABLE governance.interested_parties (
    id                UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_gip_id DEFAULT NEWID(),
    company_id        UNIQUEIDENTIFIER NOT NULL,
    mgmt_system       VARCHAR(15)      NOT NULL CONSTRAINT DF_gip_sys DEFAULT 'CALIDAD',
    party_name        NVARCHAR(200)    NOT NULL,
    party_type        VARCHAR(40)      NULL,
    needs_expectations NVARCHAR(MAX)   NULL,
    requirements      NVARCHAR(MAX)    NULL,
    influence         TINYINT          NULL,
    monitoring_method NVARCHAR(500)    NULL,
    status            VARCHAR(20)      NOT NULL CONSTRAINT DF_gip_status DEFAULT 'draft',
    approved_by       UNIQUEIDENTIFIER NULL,
    approved_at       DATETIME2(7)     NULL,
    is_demo_data      BIT              NOT NULL CONSTRAINT DF_gip_demo DEFAULT 0,
    created_at        DATETIME2(7)     NOT NULL CONSTRAINT DF_gip_created DEFAULT SYSUTCDATETIME(),
    created_by        UNIQUEIDENTIFIER NULL,
    modified_at       DATETIME2(7)     NULL,
    modified_by       UNIQUEIDENTIFIER NULL,
    CONSTRAINT PK_gip PRIMARY KEY CLUSTERED (id),
    CONSTRAINT CK_gip_status CHECK (status IN ('draft','approved','closed')),
    CONSTRAINT CK_gip_sys CHECK (mgmt_system IN ('CALIDAD','SGSI','SST','AMBIENTAL','ENERGIA')),
    CONSTRAINT CK_gip_infl CHECK (influence IS NULL OR influence BETWEEN 1 AND 5)
  );
  CREATE INDEX IX_gip_company_sys ON governance.interested_parties(company_id, mgmt_system);
END
GO

/* 4. Requisitos legales y evaluacion de cumplimiento ---------------------- */
/*    (ISO 14001 6.1.3 / ISO 45001 6.1.3,9.1.2 / ISO 27001 / RGPD)          */
IF OBJECT_ID('governance.legal_requirements','U') IS NULL
BEGIN
  CREATE TABLE governance.legal_requirements (
    id                UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_glr_id DEFAULT NEWID(),
    company_id        UNIQUEIDENTIFIER NOT NULL,
    mgmt_system       VARCHAR(15)      NOT NULL CONSTRAINT DF_glr_sys DEFAULT 'CALIDAD',
    requirement_ref   VARCHAR(40)      NULL,
    title             NVARCHAR(300)    NOT NULL,
    legal_source      NVARCHAR(500)    NULL,
    scope_area        NVARCHAR(150)    NULL,
    applicability     NVARCHAR(1000)   NULL,
    compliance_status VARCHAR(20)      NOT NULL CONSTRAINT DF_glr_cstatus DEFAULT 'pending',
    last_evaluation_date DATE          NULL,
    evidence          NVARCHAR(1000)   NULL,
    gap_action        NVARCHAR(1000)   NULL,
    responsible_id    UNIQUEIDENTIFIER NULL,
    next_review_date  DATE             NULL,
    status            VARCHAR(20)      NOT NULL CONSTRAINT DF_glr_status DEFAULT 'draft',
    approved_by       UNIQUEIDENTIFIER NULL,
    approved_at       DATETIME2(7)     NULL,
    is_demo_data      BIT              NOT NULL CONSTRAINT DF_glr_demo DEFAULT 0,
    created_at        DATETIME2(7)     NOT NULL CONSTRAINT DF_glr_created DEFAULT SYSUTCDATETIME(),
    created_by        UNIQUEIDENTIFIER NULL,
    modified_at       DATETIME2(7)     NULL,
    modified_by       UNIQUEIDENTIFIER NULL,
    CONSTRAINT PK_glr PRIMARY KEY CLUSTERED (id),
    CONSTRAINT CK_glr_status CHECK (status IN ('draft','approved','closed')),
    CONSTRAINT CK_glr_sys CHECK (mgmt_system IN ('CALIDAD','SGSI','SST','AMBIENTAL','ENERGIA')),
    CONSTRAINT CK_glr_cstatus CHECK (compliance_status IN ('compliant','partial','non_compliant','pending'))
  );
  CREATE INDEX IX_glr_company_sys ON governance.legal_requirements(company_id, mgmt_system, compliance_status);
END
GO

/* 5. Plan de comunicacion (clausula 7.4) ---------------------------------- */
IF OBJECT_ID('governance.communication_plan','U') IS NULL
BEGIN
  CREATE TABLE governance.communication_plan (
    id             UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_gcom_id DEFAULT NEWID(),
    company_id     UNIQUEIDENTIFIER NOT NULL,
    mgmt_system    VARCHAR(15)      NOT NULL CONSTRAINT DF_gcom_sys DEFAULT 'CALIDAD',
    topic          NVARCHAR(200)    NOT NULL,
    what_content   NVARCHAR(1000)   NULL,
    audience       NVARCHAR(500)    NULL,
    channel        NVARCHAR(200)    NULL,
    frequency      VARCHAR(60)      NULL,
    direction      VARCHAR(10)      NOT NULL CONSTRAINT DF_gcom_dir DEFAULT 'internal',
    responsible_id UNIQUEIDENTIFIER NULL,
    status         VARCHAR(20)      NOT NULL CONSTRAINT DF_gcom_status DEFAULT 'draft',
    approved_by    UNIQUEIDENTIFIER NULL,
    approved_at    DATETIME2(7)     NULL,
    is_demo_data   BIT              NOT NULL CONSTRAINT DF_gcom_demo DEFAULT 0,
    created_at     DATETIME2(7)     NOT NULL CONSTRAINT DF_gcom_created DEFAULT SYSUTCDATETIME(),
    created_by     UNIQUEIDENTIFIER NULL,
    modified_at    DATETIME2(7)     NULL,
    modified_by    UNIQUEIDENTIFIER NULL,
    CONSTRAINT PK_gcom PRIMARY KEY CLUSTERED (id),
    CONSTRAINT CK_gcom_status CHECK (status IN ('draft','approved','closed')),
    CONSTRAINT CK_gcom_sys CHECK (mgmt_system IN ('CALIDAD','SGSI','SST','AMBIENTAL','ENERGIA')),
    CONSTRAINT CK_gcom_dir CHECK (direction IN ('internal','external','both'))
  );
  CREATE INDEX IX_gcom_company_sys ON governance.communication_plan(company_id, mgmt_system);
END
GO

/* 6. Salidas no conformes (ISO 9001 8.7) ---------------------------------- */
IF OBJECT_ID('governance.nonconforming_outputs','U') IS NULL
BEGIN
  CREATE TABLE governance.nonconforming_outputs (
    id            UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_gnco_id DEFAULT NEWID(),
    company_id    UNIQUEIDENTIFIER NOT NULL,
    nc_ref        VARCHAR(40)      NOT NULL,
    detected_date DATE             NOT NULL,
    source        VARCHAR(20)      NULL,
    product_ref   NVARCHAR(200)    NULL,
    lot_ref       VARCHAR(60)      NULL,
    quantity      DECIMAL(18,4)    NULL,
    description   NVARCHAR(MAX)    NOT NULL,
    disposition   VARCHAR(20)      NULL,
    disposition_justification NVARCHAR(1000) NULL,
    authorized_by UNIQUEIDENTIFIER NULL,
    concession_ref VARCHAR(60)     NULL,
    linked_ncr_id UNIQUEIDENTIFIER NULL,
    status        VARCHAR(20)      NOT NULL CONSTRAINT DF_gnco_status DEFAULT 'draft',
    approved_by   UNIQUEIDENTIFIER NULL,
    approved_at   DATETIME2(7)     NULL,
    is_demo_data  BIT              NOT NULL CONSTRAINT DF_gnco_demo DEFAULT 0,
    created_at    DATETIME2(7)     NOT NULL CONSTRAINT DF_gnco_created DEFAULT SYSUTCDATETIME(),
    created_by    UNIQUEIDENTIFIER NULL,
    modified_at   DATETIME2(7)     NULL,
    modified_by   UNIQUEIDENTIFIER NULL,
    CONSTRAINT PK_gnco PRIMARY KEY CLUSTERED (id),
    CONSTRAINT CK_gnco_status CHECK (status IN ('draft','approved','closed')),
    CONSTRAINT CK_gnco_source CHECK (source IS NULL OR source IN ('recepcion','proceso','final','cliente')),
    CONSTRAINT CK_gnco_disp CHECK (disposition IS NULL OR disposition IN ('scrap','retrabajo','concesion','reclasificacion','devolucion','uso_como_esta'))
  );
  CREATE INDEX IX_gnco_company_date ON governance.nonconforming_outputs(company_id, detected_date DESC);
END
GO

/* 7. Incidentes de seguridad de la informacion (ISO 27001 A.5.24-27) ------ */
IF OBJECT_ID('governance.security_incidents','U') IS NULL
BEGIN
  CREATE TABLE governance.security_incidents (
    id                  UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_gsi_id DEFAULT NEWID(),
    company_id          UNIQUEIDENTIFIER NOT NULL,
    incident_ref        VARCHAR(40)      NOT NULL,
    detected_at         DATETIME2(7)     NOT NULL,
    category            VARCHAR(30)      NULL,
    severity            VARCHAR(10)      NOT NULL CONSTRAINT DF_gsi_sev DEFAULT 'medium',
    affected_assets     NVARCHAR(1000)   NULL,
    description         NVARCHAR(MAX)    NOT NULL,
    impact              NVARCHAR(1000)   NULL,
    detection_source    NVARCHAR(200)    NULL,
    containment_actions NVARCHAR(MAX)    NULL,
    eradication_actions NVARCHAR(MAX)    NULL,
    recovery_actions    NVARCHAR(MAX)    NULL,
    root_cause          NVARCHAR(1000)   NULL,
    lessons_learned     NVARCHAR(MAX)    NULL,
    reported_to_authority BIT            NOT NULL CONSTRAINT DF_gsi_rep DEFAULT 0,
    is_data_breach      BIT              NOT NULL CONSTRAINT DF_gsi_breach DEFAULT 0,
    linked_breach_id    UNIQUEIDENTIFIER NULL,
    responsible_id      UNIQUEIDENTIFIER NULL,
    incident_status     VARCHAR(20)      NOT NULL CONSTRAINT DF_gsi_istatus DEFAULT 'open',
    status              VARCHAR(20)      NOT NULL CONSTRAINT DF_gsi_status DEFAULT 'draft',
    approved_by         UNIQUEIDENTIFIER NULL,
    approved_at         DATETIME2(7)     NULL,
    is_demo_data        BIT              NOT NULL CONSTRAINT DF_gsi_demo DEFAULT 0,
    created_at          DATETIME2(7)     NOT NULL CONSTRAINT DF_gsi_created DEFAULT SYSUTCDATETIME(),
    created_by          UNIQUEIDENTIFIER NULL,
    modified_at         DATETIME2(7)     NULL,
    modified_by         UNIQUEIDENTIFIER NULL,
    CONSTRAINT PK_gsi PRIMARY KEY CLUSTERED (id),
    CONSTRAINT CK_gsi_status CHECK (status IN ('draft','approved','closed')),
    CONSTRAINT CK_gsi_sev CHECK (severity IN ('low','medium','high','critical')),
    CONSTRAINT CK_gsi_istatus CHECK (incident_status IN ('open','contained','resolved','closed'))
  );
  CREATE INDEX IX_gsi_company_date ON governance.security_incidents(company_id, detected_at DESC);
END
GO

/* 8. Anadir mgmt_system a las 5 tablas SGC reutilizables (V756) ----------- */
/*    Por defecto 'CALIDAD' => sin regresion: los registros existentes siguen */
/*    siendo de calidad. SGSI/SST/AMBIENTAL/ENERGIA se crean tageados.        */
IF COL_LENGTH('quality.management_reviews','mgmt_system') IS NULL
  ALTER TABLE quality.management_reviews ADD mgmt_system VARCHAR(15) NOT NULL
    CONSTRAINT DF_mgmtrev_sys DEFAULT 'CALIDAD'
    CONSTRAINT CK_mgmtrev_sys CHECK (mgmt_system IN ('CALIDAD','SGSI','SST','AMBIENTAL','ENERGIA'));
GO
IF COL_LENGTH('quality.audit_programs','mgmt_system') IS NULL
  ALTER TABLE quality.audit_programs ADD mgmt_system VARCHAR(15) NOT NULL
    CONSTRAINT DF_aprog_sys DEFAULT 'CALIDAD'
    CONSTRAINT CK_aprog_sys CHECK (mgmt_system IN ('CALIDAD','SGSI','SST','AMBIENTAL','ENERGIA'));
GO
IF COL_LENGTH('quality.internal_audits','mgmt_system') IS NULL
  ALTER TABLE quality.internal_audits ADD mgmt_system VARCHAR(15) NOT NULL
    CONSTRAINT DF_iaudit_sys DEFAULT 'CALIDAD'
    CONSTRAINT CK_iaudit_sys CHECK (mgmt_system IN ('CALIDAD','SGSI','SST','AMBIENTAL','ENERGIA'));
GO
IF COL_LENGTH('quality.quality_objectives','mgmt_system') IS NULL
  ALTER TABLE quality.quality_objectives ADD mgmt_system VARCHAR(15) NOT NULL
    CONSTRAINT DF_qobj_sys DEFAULT 'CALIDAD'
    CONSTRAINT CK_qobj_sys CHECK (mgmt_system IN ('CALIDAD','SGSI','SST','AMBIENTAL','ENERGIA'));
GO
IF COL_LENGTH('quality.sgc_risk_register','mgmt_system') IS NULL
  ALTER TABLE quality.sgc_risk_register ADD mgmt_system VARCHAR(15) NOT NULL
    CONSTRAINT DF_sgcrisk_sys DEFAULT 'CALIDAD'
    CONSTRAINT CK_sgcrisk_sys CHECK (mgmt_system IN ('CALIDAD','SGSI','SST','AMBIENTAL','ENERGIA'));
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='758')
  INSERT INTO dbo.migration_history (version, script_name, checksum)
  VALUES ('758','V758_governance_multisystem_skeleton.sql','V758-GOVERNANCE-MULTISYSTEM-OLA3A');
GO
