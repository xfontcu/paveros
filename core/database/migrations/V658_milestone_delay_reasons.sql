-- =============================================================================
--  V658 - master.milestone_delay_reasons
--  2026-06-01
--
--  Objetivo: tabla maestra de motivos de retraso de hitos (Zero-Typing).
--  Sustituye window.prompt en ExternalProjectDetail.tsx por dropdown
--  driven-by-API, alineado con CONSTITUCION §Zero-Typing (feedback_zero_typing_constitutional).
--
--  Esquema: master
--  Objetos creados:
--    1. master.milestone_delay_reasons (tabla + 12 seeds)
--    2. dbo.migration_history entry v658
--
--  Para aplicar:
--    sqlcmd -S PAVER-TEC-6 -d PaverBD -E -i V658_milestone_delay_reasons.sql
-- =============================================================================

SET NOCOUNT ON;
SET XACT_ABORT ON;
BEGIN TRANSACTION;

-- Guard: idempotencia
IF NOT EXISTS (
    SELECT 1 FROM INFORMATION_SCHEMA.TABLES
    WHERE TABLE_SCHEMA = 'master' AND TABLE_NAME = 'milestone_delay_reasons'
)
BEGIN
    CREATE TABLE master.milestone_delay_reasons (
        id           INT IDENTITY(1,1) PRIMARY KEY,
        code         VARCHAR(40)    NOT NULL CONSTRAINT UQ_mdr_code UNIQUE,
        name_es      NVARCHAR(120)  NOT NULL,
        name_ca      NVARCHAR(120)  NOT NULL,
        name_en      NVARCHAR(120)  NOT NULL,
        name_pt      NVARCHAR(120)  NOT NULL,
        category     VARCHAR(40)    NOT NULL,
        is_active    BIT            NOT NULL CONSTRAINT DF_mdr_is_active    DEFAULT 1,
        is_demo_data BIT            NOT NULL CONSTRAINT DF_mdr_is_demo_data DEFAULT 0,
        created_at   DATETIME2      NOT NULL CONSTRAINT DF_mdr_created_at   DEFAULT SYSUTCDATETIME()
    );

    -- Seeds: 12 motivos standard proyectos externos
    INSERT INTO master.milestone_delay_reasons (code, name_es, name_ca, name_en, name_pt, category) VALUES
    ('CLIENTE',         N'Aprobacion pendiente del cliente',          N'Aprovacio pendent del client',             N'Pending client approval',             N'Aprovacao pendente do cliente',         'cliente'),
    ('PROVEEDOR',       N'Retraso en entrega de proveedor',           N'Retard en lliurament de proveidor',        N'Supplier delivery delay',             N'Atraso na entrega do fornecedor',       'proveedor'),
    ('TECNICO',         N'Problema tecnico o de diseno',              N'Problema tecnic o de disseny',             N'Technical or design issue',           N'Problema tecnico ou de design',         'tecnico'),
    ('RECURSOS',        N'Falta de recursos internos',                N'Falta de recursos interns',                N'Lack of internal resources',          N'Falta de recursos internos',            'recursos'),
    ('DOCUMENTACION',   N'Documentacion incompleta o pendiente',      N'Documentacio incompleta o pendent',        N'Incomplete or pending documentation', N'Documentacao incompleta ou pendente',   'documentacion'),
    ('CALIDAD',         N'No conformidad o rechazo de calidad',       N'No conformitat o rebuig de qualitat',      N'Quality non-conformity or rejection', N'Nao conformidade ou rejeicao de qualidade', 'calidad'),
    ('NORMATIVO',       N'Cambio normativo o requisito regulatorio',  N'Canvi normatiu o requisit regulatori',     N'Regulatory change or requirement',    N'Alteracao normativa ou requisito regulatorio', 'normativo'),
    ('FUERZA_MAYOR',    N'Causa de fuerza mayor',                     N'Causa de forca major',                     N'Force majeure',                       N'Forca maior',                           'fuerza_mayor'),
    ('ALCANCE',         N'Cambio de alcance acordado',                N'Canvi d''abast acordat',                   N'Agreed scope change',                 N'Mudanca de escopo acordado',            'alcance'),
    ('DEPENDENCIAS',    N'Dependencia bloqueante de otro hito',       N'Dependencia bloquejant d''un altre fita',  N'Blocking dependency from another milestone', N'Dependencia bloqueante de outro marco', 'dependencias'),
    ('PRESUPUESTO',     N'Limitacion o revision presupuestaria',      N'Limitacio o revisio pressupostaria',       N'Budget limitation or revision',       N'Limitacao ou revisao orcamentaria',     'presupuesto'),
    ('OTRO',            N'Otro motivo (especificar en comentarios)',   N'Altre motiu (especificar en comentaris)',  N'Other reason (specify in comments)',  N'Outro motivo (especificar nos comentarios)', 'otro');

    PRINT 'V658: tabla master.milestone_delay_reasons creada con 12 seeds.';
END
ELSE
BEGIN
    PRINT 'V658: tabla master.milestone_delay_reasons ya existe - omitida.';
END

-- migration_history
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '658')
BEGIN
    INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
    VALUES ('658', 'V658_milestone_delay_reasons.sql', '__V658_AUTO__', SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
    PRINT 'V658: entry migration_history insertado.';
END

COMMIT TRANSACTION;
PRINT 'V658 OK.';
GO
