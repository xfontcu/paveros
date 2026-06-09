/* ============================================================================
   V756 - Registros de gestion SGC (ISO 9001 / IATF 16949) - Ola 2 (B1)
   ----------------------------------------------------------------------------
   Crea las tablas de los registros que bloquean la certificacion ISO 9001 /
   IATF: revision por la direccion, objetivos de calidad, programa de auditoria,
   auditoria interna, riesgos/oportunidades SGC, LPA, auditoria de producto
   VDA 6.5; y amplia engineering.design_reviews para soportar alta+aprobacion.

   Convencion: id UNIQUEIDENTIFIER PK DEFAULT NEWID(); company_id NOT NULL;
   status CHECK ('draft','approved','closed'); is_demo_data BIT DEFAULT 0;
   bloque created/modified. Modelo honesto: solo status='approved' = evidencia.
   Idempotente (IF OBJECT_ID IS NULL). ASCII-only en comentarios.
   ============================================================================ */
SET NOCOUNT ON;
GO

/* 1. Revision por la Direccion (ISO 9001 9.3) ----------------------------- */
IF OBJECT_ID('quality.management_reviews','U') IS NULL
BEGIN
  CREATE TABLE quality.management_reviews (
    id             UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_mgmtrev_id DEFAULT NEWID(),
    company_id     UNIQUEIDENTIFIER NOT NULL,
    review_ref     VARCHAR(40)      NOT NULL,
    review_date    DATE             NOT NULL,
    period_covered VARCHAR(60)      NULL,
    chaired_by     UNIQUEIDENTIFIER NULL,
    attendees      NVARCHAR(MAX)    NULL,
    inputs_json    NVARCHAR(MAX)    NULL,
    outputs_json   NVARCHAR(MAX)    NULL,
    decisions      NVARCHAR(MAX)    NULL,
    notes          NVARCHAR(MAX)    NULL,
    status         VARCHAR(20)      NOT NULL CONSTRAINT DF_mgmtrev_status DEFAULT 'draft',
    approved_by    UNIQUEIDENTIFIER NULL,
    approved_at    DATETIME2(7)     NULL,
    is_demo_data   BIT              NOT NULL CONSTRAINT DF_mgmtrev_demo DEFAULT 0,
    created_at     DATETIME2(7)     NOT NULL CONSTRAINT DF_mgmtrev_created DEFAULT SYSUTCDATETIME(),
    created_by     UNIQUEIDENTIFIER NULL,
    modified_at    DATETIME2(7)     NULL,
    modified_by    UNIQUEIDENTIFIER NULL,
    CONSTRAINT PK_mgmtrev PRIMARY KEY CLUSTERED (id),
    CONSTRAINT CK_mgmtrev_status CHECK (status IN ('draft','approved','closed'))
  );
  CREATE INDEX IX_mgmtrev_company_date ON quality.management_reviews(company_id, review_date DESC);
END
GO
IF OBJECT_ID('quality.management_review_actions','U') IS NULL
BEGIN
  CREATE TABLE quality.management_review_actions (
    id             UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_mra_id DEFAULT NEWID(),
    review_id      UNIQUEIDENTIFIER NOT NULL,
    company_id     UNIQUEIDENTIFIER NOT NULL,
    description    NVARCHAR(1000)   NOT NULL,
    responsible_id UNIQUEIDENTIFIER NULL,
    due_date       DATE             NULL,
    action_status  VARCHAR(20)      NOT NULL CONSTRAINT DF_mra_status DEFAULT 'open',
    closed_at      DATETIME2(7)     NULL,
    created_at     DATETIME2(7)     NOT NULL CONSTRAINT DF_mra_created DEFAULT SYSUTCDATETIME(),
    created_by     UNIQUEIDENTIFIER NULL,
    CONSTRAINT PK_mra PRIMARY KEY CLUSTERED (id),
    CONSTRAINT FK_mra_review FOREIGN KEY (review_id) REFERENCES quality.management_reviews(id),
    CONSTRAINT CK_mra_status CHECK (action_status IN ('open','in_progress','done'))
  );
  CREATE INDEX IX_mra_review ON quality.management_review_actions(review_id);
END
GO

/* 2. Objetivos de Calidad (6.2) ------------------------------------------- */
IF OBJECT_ID('quality.quality_objectives','U') IS NULL
BEGIN
  CREATE TABLE quality.quality_objectives (
    id              UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_qobj_id DEFAULT NEWID(),
    company_id      UNIQUEIDENTIFIER NOT NULL,
    objective_code  VARCHAR(40)      NULL,
    objective       NVARCHAR(500)    NOT NULL,
    process_area    VARCHAR(80)      NULL,
    indicator       NVARCHAR(300)    NOT NULL,
    unit            VARCHAR(20)      NULL,
    target_value    DECIMAL(18,4)    NOT NULL,
    current_value   DECIMAL(18,4)    NULL,
    baseline_value  DECIMAL(18,4)    NULL,
    direction       VARCHAR(10)      NOT NULL CONSTRAINT DF_qobj_dir DEFAULT 'up',
    due_date        DATE             NULL,
    responsible_id  UNIQUEIDENTIFIER NULL,
    objective_state VARCHAR(20)      NOT NULL CONSTRAINT DF_qobj_ostate DEFAULT 'on_track',
    status          VARCHAR(20)      NOT NULL CONSTRAINT DF_qobj_status DEFAULT 'draft',
    approved_by     UNIQUEIDENTIFIER NULL,
    approved_at     DATETIME2(7)     NULL,
    is_demo_data    BIT              NOT NULL CONSTRAINT DF_qobj_demo DEFAULT 0,
    created_at      DATETIME2(7)     NOT NULL CONSTRAINT DF_qobj_created DEFAULT SYSUTCDATETIME(),
    created_by      UNIQUEIDENTIFIER NULL,
    modified_at     DATETIME2(7)     NULL,
    modified_by     UNIQUEIDENTIFIER NULL,
    CONSTRAINT PK_qobj PRIMARY KEY CLUSTERED (id),
    CONSTRAINT CK_qobj_status CHECK (status IN ('draft','approved','closed')),
    CONSTRAINT CK_qobj_ostate CHECK (objective_state IN ('on_track','at_risk','achieved','missed')),
    CONSTRAINT CK_qobj_dir CHECK (direction IN ('up','down'))
  );
  CREATE INDEX IX_qobj_company ON quality.quality_objectives(company_id, due_date);
END
GO

/* 3. Programa/Plan de Auditoria (9.2 / ISO 19011) ------------------------- */
IF OBJECT_ID('quality.audit_programs','U') IS NULL
BEGIN
  CREATE TABLE quality.audit_programs (
    id           UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_aprog_id DEFAULT NEWID(),
    company_id   UNIQUEIDENTIFIER NOT NULL,
    program_year SMALLINT         NOT NULL,
    title        NVARCHAR(200)    NULL,
    scope        NVARCHAR(MAX)    NULL,
    objectives   NVARCHAR(MAX)    NULL,
    status       VARCHAR(20)      NOT NULL CONSTRAINT DF_aprog_status DEFAULT 'draft',
    approved_by  UNIQUEIDENTIFIER NULL,
    approved_at  DATETIME2(7)     NULL,
    is_demo_data BIT              NOT NULL CONSTRAINT DF_aprog_demo DEFAULT 0,
    created_at   DATETIME2(7)     NOT NULL CONSTRAINT DF_aprog_created DEFAULT SYSUTCDATETIME(),
    created_by   UNIQUEIDENTIFIER NULL,
    modified_at  DATETIME2(7)     NULL,
    modified_by  UNIQUEIDENTIFIER NULL,
    CONSTRAINT PK_aprog PRIMARY KEY CLUSTERED (id),
    CONSTRAINT CK_aprog_status CHECK (status IN ('draft','approved','closed')),
    CONSTRAINT UQ_aprog_company_year UNIQUE (company_id, program_year)
  );
END
GO
IF OBJECT_ID('quality.audit_program_lines','U') IS NULL
BEGIN
  CREATE TABLE quality.audit_program_lines (
    id            UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_apline_id DEFAULT NEWID(),
    program_id    UNIQUEIDENTIFIER NOT NULL,
    company_id    UNIQUEIDENTIFIER NOT NULL,
    area          NVARCHAR(150)    NOT NULL,
    standard_code VARCHAR(40)      NULL,
    frequency     VARCHAR(30)      NULL,
    planned_date  DATE             NULL,
    auditor_id    UNIQUEIDENTIFIER NULL,
    line_status   VARCHAR(20)      NOT NULL CONSTRAINT DF_apline_status DEFAULT 'planned',
    audit_id      UNIQUEIDENTIFIER NULL,
    created_at    DATETIME2(7)     NOT NULL CONSTRAINT DF_apline_created DEFAULT SYSUTCDATETIME(),
    created_by    UNIQUEIDENTIFIER NULL,
    CONSTRAINT PK_apline PRIMARY KEY CLUSTERED (id),
    CONSTRAINT FK_apline_program FOREIGN KEY (program_id) REFERENCES quality.audit_programs(id),
    CONSTRAINT CK_apline_status CHECK (line_status IN ('planned','executed','cancelled'))
  );
  CREATE INDEX IX_apline_program ON quality.audit_program_lines(program_id, planned_date);
END
GO

/* 4. Auditoria Interna - cabecera (9.2) ----------------------------------- */
IF OBJECT_ID('quality.internal_audits','U') IS NULL
BEGIN
  CREATE TABLE quality.internal_audits (
    id              UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_iaudit_id DEFAULT NEWID(),
    company_id      UNIQUEIDENTIFIER NOT NULL,
    audit_ref       VARCHAR(40)      NOT NULL,
    program_line_id UNIQUEIDENTIFIER NULL,
    standard_code   VARCHAR(40)      NULL,
    area            NVARCHAR(150)    NOT NULL,
    auditor_id      UNIQUEIDENTIFIER NULL,
    auditee_id      UNIQUEIDENTIFIER NULL,
    audit_date      DATE             NOT NULL,
    result          VARCHAR(20)      NULL,
    findings_count  INT              NULL,
    summary         NVARCHAR(MAX)    NULL,
    audit_id        UNIQUEIDENTIFIER NULL,
    status          VARCHAR(20)      NOT NULL CONSTRAINT DF_iaudit_status DEFAULT 'draft',
    approved_by     UNIQUEIDENTIFIER NULL,
    approved_at     DATETIME2(7)     NULL,
    is_demo_data    BIT              NOT NULL CONSTRAINT DF_iaudit_demo DEFAULT 0,
    created_at      DATETIME2(7)     NOT NULL CONSTRAINT DF_iaudit_created DEFAULT SYSUTCDATETIME(),
    created_by      UNIQUEIDENTIFIER NULL,
    modified_at     DATETIME2(7)     NULL,
    modified_by     UNIQUEIDENTIFIER NULL,
    CONSTRAINT PK_iaudit PRIMARY KEY CLUSTERED (id),
    CONSTRAINT FK_iaudit_progline FOREIGN KEY (program_line_id) REFERENCES quality.audit_program_lines(id),
    CONSTRAINT CK_iaudit_status CHECK (status IN ('draft','approved','closed')),
    CONSTRAINT CK_iaudit_result CHECK (result IS NULL OR result IN ('conforme','no_conforme','observaciones'))
  );
  CREATE INDEX IX_iaudit_company_date ON quality.internal_audits(company_id, audit_date DESC);
END
GO

/* 5. Riesgos y Oportunidades del SGC (6.1) -------------------------------- */
IF OBJECT_ID('quality.sgc_risk_register','U') IS NULL
BEGIN
  CREATE TABLE quality.sgc_risk_register (
    id             UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_sgcrisk_id DEFAULT NEWID(),
    company_id     UNIQUEIDENTIFIER NOT NULL,
    risk_code      VARCHAR(40)      NULL,
    item_type      VARCHAR(15)      NOT NULL CONSTRAINT DF_sgcrisk_type DEFAULT 'risk',
    description    NVARCHAR(1000)   NOT NULL,
    process_area   NVARCHAR(150)    NULL,
    probability    TINYINT          NULL,
    impact         TINYINT          NULL,
    risk_score     AS (CASE WHEN probability IS NOT NULL AND impact IS NOT NULL THEN probability*impact ELSE NULL END) PERSISTED,
    action_plan    NVARCHAR(MAX)    NULL,
    responsible_id UNIQUEIDENTIFIER NULL,
    due_date       DATE             NULL,
    item_state     VARCHAR(20)      NOT NULL CONSTRAINT DF_sgcrisk_state DEFAULT 'open',
    status         VARCHAR(20)      NOT NULL CONSTRAINT DF_sgcrisk_status DEFAULT 'draft',
    approved_by    UNIQUEIDENTIFIER NULL,
    approved_at    DATETIME2(7)     NULL,
    is_demo_data   BIT              NOT NULL CONSTRAINT DF_sgcrisk_demo DEFAULT 0,
    created_at     DATETIME2(7)     NOT NULL CONSTRAINT DF_sgcrisk_created DEFAULT SYSUTCDATETIME(),
    created_by     UNIQUEIDENTIFIER NULL,
    modified_at    DATETIME2(7)     NULL,
    modified_by    UNIQUEIDENTIFIER NULL,
    CONSTRAINT PK_sgcrisk PRIMARY KEY CLUSTERED (id),
    CONSTRAINT CK_sgcrisk_type CHECK (item_type IN ('risk','opportunity')),
    CONSTRAINT CK_sgcrisk_status CHECK (status IN ('draft','approved','closed')),
    CONSTRAINT CK_sgcrisk_state CHECK (item_state IN ('open','mitigating','closed')),
    CONSTRAINT CK_sgcrisk_prob CHECK (probability IS NULL OR probability BETWEEN 1 AND 5),
    CONSTRAINT CK_sgcrisk_impact CHECK (impact IS NULL OR impact BETWEEN 1 AND 5)
  );
  CREATE INDEX IX_sgcrisk_company ON quality.sgc_risk_register(company_id, item_type, item_state);
END
GO

/* 6. Ampliar engineering.design_reviews (8.3) - alta+aprobacion ---------- */
IF COL_LENGTH('engineering.design_reviews','company_id')   IS NULL ALTER TABLE engineering.design_reviews ADD company_id   UNIQUEIDENTIFIER NULL;
GO
IF COL_LENGTH('engineering.design_reviews','design_phase') IS NULL ALTER TABLE engineering.design_reviews ADD design_phase VARCHAR(40) NULL;
GO
IF COL_LENGTH('engineering.design_reviews','result')       IS NULL ALTER TABLE engineering.design_reviews ADD result       VARCHAR(20) NULL;
GO
IF COL_LENGTH('engineering.design_reviews','approved_by')  IS NULL ALTER TABLE engineering.design_reviews ADD approved_by  UNIQUEIDENTIFIER NULL;
GO
IF COL_LENGTH('engineering.design_reviews','approved_at')  IS NULL ALTER TABLE engineering.design_reviews ADD approved_at  DATETIME2(7) NULL;
GO
IF COL_LENGTH('engineering.design_reviews','is_demo_data') IS NULL ALTER TABLE engineering.design_reviews ADD is_demo_data BIT NOT NULL CONSTRAINT DF_dreview_demo DEFAULT 0;
GO
IF COL_LENGTH('engineering.design_reviews','created_by')   IS NULL ALTER TABLE engineering.design_reviews ADD created_by   UNIQUEIDENTIFIER NULL;
GO
IF COL_LENGTH('engineering.design_reviews','modified_at')  IS NULL ALTER TABLE engineering.design_reviews ADD modified_at  DATETIME2(7) NULL;
GO
IF COL_LENGTH('engineering.design_reviews','modified_by')  IS NULL ALTER TABLE engineering.design_reviews ADD modified_by  UNIQUEIDENTIFIER NULL;
GO

/* 7. LPA - Layered Process Audit (IATF / CQI-8) -------------------------- */
IF OBJECT_ID('quality.layered_process_audits','U') IS NULL
BEGIN
  CREATE TABLE quality.layered_process_audits (
    id             UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_lpa_id DEFAULT NEWID(),
    company_id     UNIQUEIDENTIFIER NOT NULL,
    lpa_ref        VARCHAR(40)      NOT NULL,
    process_line   NVARCHAR(150)    NOT NULL,
    machine_id     UNIQUEIDENTIFIER NULL,
    layer          VARCHAR(30)      NOT NULL,
    shift          VARCHAR(20)      NULL,
    auditor_id     UNIQUEIDENTIFIER NULL,
    audit_date     DATE             NOT NULL,
    items_total    INT              NULL,
    items_conform  INT              NULL,
    items_nok      INT              NULL,
    conformity_pct AS (CASE WHEN items_total>0 THEN CAST(100.0*items_conform/items_total AS DECIMAL(5,2)) ELSE NULL END) PERSISTED,
    nc_summary     NVARCHAR(MAX)    NULL,
    status         VARCHAR(20)      NOT NULL CONSTRAINT DF_lpa_status DEFAULT 'draft',
    approved_by    UNIQUEIDENTIFIER NULL,
    approved_at    DATETIME2(7)     NULL,
    is_demo_data   BIT              NOT NULL CONSTRAINT DF_lpa_demo DEFAULT 0,
    created_at     DATETIME2(7)     NOT NULL CONSTRAINT DF_lpa_created DEFAULT SYSUTCDATETIME(),
    created_by     UNIQUEIDENTIFIER NULL,
    modified_at    DATETIME2(7)     NULL,
    modified_by    UNIQUEIDENTIFIER NULL,
    CONSTRAINT PK_lpa PRIMARY KEY CLUSTERED (id),
    CONSTRAINT CK_lpa_status CHECK (status IN ('draft','approved','closed'))
  );
  CREATE INDEX IX_lpa_company_date ON quality.layered_process_audits(company_id, audit_date DESC);
END
GO
IF OBJECT_ID('quality.lpa_items','U') IS NULL
BEGIN
  CREATE TABLE quality.lpa_items (
    id          UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_lpaitem_id DEFAULT NEWID(),
    lpa_id      UNIQUEIDENTIFIER NOT NULL,
    company_id  UNIQUEIDENTIFIER NOT NULL,
    seq         INT              NOT NULL,
    question    NVARCHAR(500)    NOT NULL,
    result      VARCHAR(15)      NOT NULL CONSTRAINT DF_lpaitem_res DEFAULT 'na',
    observation NVARCHAR(1000)   NULL,
    nc_id       UNIQUEIDENTIFIER NULL,
    created_at  DATETIME2(7)     NOT NULL CONSTRAINT DF_lpaitem_created DEFAULT SYSUTCDATETIME(),
    CONSTRAINT PK_lpaitem PRIMARY KEY CLUSTERED (id),
    CONSTRAINT FK_lpaitem_lpa FOREIGN KEY (lpa_id) REFERENCES quality.layered_process_audits(id),
    CONSTRAINT CK_lpaitem_res CHECK (result IN ('ok','nok','na'))
  );
  CREATE INDEX IX_lpaitem_lpa ON quality.lpa_items(lpa_id, seq);
END
GO

/* 8. Auditoria de Producto VDA 6.5 -------------------------------------- */
IF OBJECT_ID('quality.product_audits','U') IS NULL
BEGIN
  CREATE TABLE quality.product_audits (
    id           UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_paudit_id DEFAULT NEWID(),
    company_id   UNIQUEIDENTIFIER NOT NULL,
    audit_ref    VARCHAR(40)      NOT NULL,
    product_ref  NVARCHAR(150)    NOT NULL,
    die_id       UNIQUEIDENTIFIER NULL,
    lot_ref      VARCHAR(60)      NULL,
    sample_size  INT              NULL,
    sampling_plan VARCHAR(40)     NULL,
    auditor_id   UNIQUEIDENTIFIER NULL,
    audit_date   DATE             NOT NULL,
    result       VARCHAR(20)      NULL,
    score_pct    DECIMAL(5,2)     NULL,
    summary      NVARCHAR(MAX)    NULL,
    status       VARCHAR(20)      NOT NULL CONSTRAINT DF_paudit_status DEFAULT 'draft',
    approved_by  UNIQUEIDENTIFIER NULL,
    approved_at  DATETIME2(7)     NULL,
    is_demo_data BIT              NOT NULL CONSTRAINT DF_paudit_demo DEFAULT 0,
    created_at   DATETIME2(7)     NOT NULL CONSTRAINT DF_paudit_created DEFAULT SYSUTCDATETIME(),
    created_by   UNIQUEIDENTIFIER NULL,
    modified_at  DATETIME2(7)     NULL,
    modified_by  UNIQUEIDENTIFIER NULL,
    CONSTRAINT PK_paudit PRIMARY KEY CLUSTERED (id),
    CONSTRAINT CK_paudit_status CHECK (status IN ('draft','approved','closed')),
    CONSTRAINT CK_paudit_result CHECK (result IS NULL OR result IN ('conforme','no_conforme','condicional'))
  );
  CREATE INDEX IX_paudit_company_date ON quality.product_audits(company_id, audit_date DESC);
END
GO
IF OBJECT_ID('quality.product_audit_characteristics','U') IS NULL
BEGIN
  CREATE TABLE quality.product_audit_characteristics (
    id               UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_pchar_id DEFAULT NEWID(),
    product_audit_id UNIQUEIDENTIFIER NOT NULL,
    company_id       UNIQUEIDENTIFIER NOT NULL,
    seq              INT              NOT NULL,
    characteristic   NVARCHAR(300)    NOT NULL,
    spec_nominal     DECIMAL(18,5)    NULL,
    spec_tol_low     DECIMAL(18,5)    NULL,
    spec_tol_high    DECIMAL(18,5)    NULL,
    measured_value   DECIMAL(18,5)    NULL,
    is_special       BIT              NOT NULL CONSTRAINT DF_pchar_special DEFAULT 0,
    result           VARCHAR(10)      NOT NULL CONSTRAINT DF_pchar_res DEFAULT 'ok',
    observation      NVARCHAR(500)    NULL,
    created_at       DATETIME2(7)     NOT NULL CONSTRAINT DF_pchar_created DEFAULT SYSUTCDATETIME(),
    CONSTRAINT PK_pchar PRIMARY KEY CLUSTERED (id),
    CONSTRAINT FK_pchar_audit FOREIGN KEY (product_audit_id) REFERENCES quality.product_audits(id),
    CONSTRAINT CK_pchar_res CHECK (result IN ('ok','nok'))
  );
  CREATE INDEX IX_pchar_audit ON quality.product_audit_characteristics(product_audit_id, seq);
END
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='756')
  INSERT INTO dbo.migration_history (version, script_name, checksum)
  VALUES ('756','V756_sgc_management_records.sql','V756-SGC-MANAGEMENT-RECORDS-OLA2-B1');
GO
