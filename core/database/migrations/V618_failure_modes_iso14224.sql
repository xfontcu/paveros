-- =============================================================================
-- V618 — master.failure_modes + master.root_cause_taxonomy ISO 14224
--         + engineering.component_failures (tabla pivot)
-- =============================================================================
-- Concilio TOP #8: taxonomía de modos de fallo y causas raíz según norma
-- ISO 14224:2016 (Petroleum, petrochemical and natural gas industries —
-- Collection and exchange of reliability and maintenance data for equipment).
-- Aplicación PaverOS: troqueles industriales y sus componentes.
--
-- master.failure_modes      → catálogo canónico (Annex A ISO 14224)
-- master.root_cause_taxonomy → jerarquía causa raíz (Annex B ISO 14224)
-- engineering.component_failures → eventos de fallo por instancia/componente
--
-- 15 failure_modes canónicos + 10 root_causes sembrados
-- INV-FAILURE-MODE-VALID: todo fallo registrado apunta a modo activo
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

PRINT '════ V618 START ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' ════';
GO

-- ─── F1. Tabla master.failure_modes ──────────────────────────────────────────
IF OBJECT_ID('master.failure_modes') IS NULL
BEGIN
    CREATE TABLE master.failure_modes (
        id                    INT IDENTITY(1,1)  NOT NULL,
        code                  VARCHAR(20)        NOT NULL,   -- ISO 14224 Annex A: FTC, FTO, LOA...
        name_es               NVARCHAR(120)      NOT NULL,
        name_en               NVARCHAR(120)      NULL,
        iso_14224_category    VARCHAR(50)        NULL        -- mechanical/instrument/electrical/general
            CONSTRAINT CHK_failure_modes_category
                CHECK (iso_14224_category IN ('mechanical','instrument','electrical','general')),
        typical_severity      TINYINT            NULL
            CONSTRAINT CHK_failure_modes_severity
                CHECK (typical_severity BETWEEN 1 AND 10),
        description           NVARCHAR(500)      NULL,
        is_active             BIT                NOT NULL DEFAULT 1,
        created_at            DATETIME2(3)       NOT NULL DEFAULT SYSUTCDATETIME(),
        CONSTRAINT PK_failure_modes             PRIMARY KEY CLUSTERED (id),
        CONSTRAINT UQ_failure_modes_code        UNIQUE (code)
    );
    PRINT '  [F1] master.failure_modes creada';
END
ELSE PRINT '  [F1] master.failure_modes ya existía';
GO

-- ─── F2. Tabla master.root_cause_taxonomy ────────────────────────────────────
IF OBJECT_ID('master.root_cause_taxonomy') IS NULL
BEGIN
    CREATE TABLE master.root_cause_taxonomy (
        id           INT IDENTITY(1,1) NOT NULL,
        code         VARCHAR(20)       NOT NULL,   -- jerarquía: DES, MAN, OPE, MNT, EXT...
        parent_code  VARCHAR(20)       NULL,        -- ISO 14224 Annex B jerarquía
        name_es      NVARCHAR(120)     NOT NULL,
        description  NVARCHAR(500)     NULL,
        is_active    BIT               NOT NULL DEFAULT 1,
        CONSTRAINT PK_root_cause_taxonomy       PRIMARY KEY CLUSTERED (id),
        CONSTRAINT UQ_root_cause_taxonomy_code  UNIQUE (code),
        CONSTRAINT FK_root_cause_parent
            FOREIGN KEY (parent_code) REFERENCES master.root_cause_taxonomy(code)
    );
    PRINT '  [F2] master.root_cause_taxonomy creada';
END
ELSE PRINT '  [F2] master.root_cause_taxonomy ya existía';
GO

-- ─── F3. Seed: 15 failure_modes canónicos para troqueles ─────────────────────
-- Idempotente via MERGE sobre code
MERGE master.failure_modes AS tgt
USING (VALUES
    -- code           name_es                             name_en                          category      severity  description
    ('BRK',  N'Rotura',                          N'Fracture',                      'mechanical',  9,  N'Rotura frágil o dúctil del componente. ISO 14224 Annex A §A.3'),
    ('DEG',  N'Desgaste',                        N'Wear',                          'mechanical',  6,  N'Pérdida de material por abrasión, adhesión o erosión. ISO 14224 §A.3'),
    ('FAT',  N'Fatiga',                          N'Fatigue',                       'mechanical',  8,  N'Propagación de grieta por ciclos repetidos de tensión. ISO 14224 §A.3'),
    ('CRK',  N'Grieta',                          N'Crack',                         'mechanical',  7,  N'Fisura superficial o interna sin rotura total. ISO 14224 §A.3'),
    ('PIT',  N'Pitting',                         N'Pitting Corrosion',             'mechanical',  5,  N'Corrosión localizada formando cavidades. ISO 14224 §A.3'),
    ('ADH',  N'Adhesión',                        N'Adhesive Wear',                 'mechanical',  6,  N'Transferencia de material entre superficies en contacto (galling incipiente)'),
    ('GAL',  N'Galling',                         N'Galling',                       'mechanical',  8,  N'Daño severo por adhesión y arranque de material bajo carga elevada'),
    ('CHI',  N'Chipping',                        N'Chipping / Spalling',           'mechanical',  7,  N'Desconchamientos o lascas en cantos y aristas de corte'),
    ('STK',  N'Pegado / Gripado',                N'Sticking / Seizure',            'mechanical',  8,  N'Fusión o soldadura en frío entre punzón y matrix por exceso de presión'),
    ('DEF',  N'Deformación plástica',            N'Plastic Deformation',           'mechanical',  7,  N'Cambio permanente de geometría sin rotura por superación del límite elástico'),
    ('COR',  N'Corrosión general',               N'General Corrosion',             'mechanical',  4,  N'Oxidación uniforme de la superficie por exposición ambiental o refrigerantes'),
    ('LOA',  N'Pérdida de precisión dimensional', N'Loss of Dimensional Accuracy', 'mechanical',  6,  N'Desviación dimensional fuera de tolerancia por desgaste acumulado. ISO 14224 LOA'),
    ('VIB',  N'Vibración anómala',               N'Abnormal Vibration',            'mechanical',  5,  N'Oscilación excesiva por desbalance, juego o resonancia'),
    ('FTC',  N'Fallo al cerrar',                 N'Failure To Close',              'mechanical',  8,  N'El troquel no cierra correctamente en operación. ISO 14224 FTC'),
    ('SUR',  N'Acabado superficial fuera especificación', N'Surface Finish OOT',   'mechanical',  5,  N'Ra u otros parámetros de rugosidad fuera de tolerancia de diseño')
) AS src(code, name_es, name_en, iso_14224_category, typical_severity, description)
ON tgt.code = src.code
WHEN NOT MATCHED BY TARGET THEN
    INSERT (code, name_es, name_en, iso_14224_category, typical_severity, description)
    VALUES (src.code, src.name_es, src.name_en, src.iso_14224_category, src.typical_severity, src.description)
WHEN MATCHED THEN
    UPDATE SET
        name_es            = src.name_es,
        name_en            = src.name_en,
        iso_14224_category = src.iso_14224_category,
        typical_severity   = src.typical_severity,
        description        = src.description;
PRINT '  [F3] 15 failure_modes canónicos sembrados (ISO 14224 Annex A + troqueles Pàver)';
GO

-- ─── F4. Seed: 10 root_cause_taxonomy (jerarquía ISO 14224 Annex B) ──────────
-- Primero insertar raíces (parent_code = NULL), luego hijos
MERGE master.root_cause_taxonomy AS tgt
USING (VALUES
    -- Nivel raíz (5 categorías ISO 14224 Annex B)
    ('DES',  NULL,  N'Diseño insuficiente',          N'Causa raíz en la fase de diseño: tolerancias, material seleccionado, geometría. ISO 14224 Annex B §B.1'),
    ('MAN',  NULL,  N'Fabricación defectuosa',       N'Error en manufactura: mecanizado fuera tolerancia, tratamiento térmico incorrecto, recubrimiento deficiente. ISO 14224 §B.2'),
    ('OPE',  NULL,  N'Operación incorrecta',         N'Condiciones de uso fuera del rango especificado: sobrecarga, velocidad excesiva, material inadecuado. ISO 14224 §B.3'),
    ('MNT',  NULL,  N'Mantenimiento insuficiente',   N'Fallo en las actividades de mantenimiento: intervalo excedido, procedimiento incorrecto, repuesto erróneo. ISO 14224 §B.4'),
    ('EXT',  NULL,  N'Factor externo',               N'Causa externa al componente: contaminación, corrosión ambiental, accidente, evento impredecible. ISO 14224 §B.5'),
    -- Nivel hijo (5 causas específicas de alta frecuencia en troqueles)
    ('MNT-LUB', 'MNT', N'Sin lubricación / lubricación insuficiente', N'El componente operó sin el lubricante adecuado o con frecuencia de engrase superada'),
    ('MNT-INT', 'MNT', N'Intervalo mantenimiento superado',           N'La intervención preventiva se realizó más tarde del límite de golpes o tiempo programado'),
    ('OPE-SOB', 'OPE', N'Sobrecarga operacional',                     N'Fuerza de estampado o velocidad de prensa superiores al valor de diseño del troquel'),
    ('DES-MAT', 'DES', N'Material de diseño incorrecto',              N'El grado de acero o recubrimiento especificado en diseño no es adecuado para el material estampado'),
    ('MAN-TTC', 'MAN', N'Tratamiento térmico incorrecto',             N'Dureza final fuera de rango (HRc) por error en temple, revenido o recubrimiento PVD/CVD')
) AS src(code, parent_code, name_es, description)
ON tgt.code = src.code
WHEN NOT MATCHED BY TARGET THEN
    INSERT (code, parent_code, name_es, description)
    VALUES (src.code, src.parent_code, src.name_es, src.description)
WHEN MATCHED THEN
    UPDATE SET
        parent_code = src.parent_code,
        name_es     = src.name_es,
        description = src.description;
PRINT '  [F4] 10 root_cause_taxonomy sembrados (ISO 14224 Annex B + causas típicas troqueles)';
GO

-- ─── F5. Tabla pivot engineering.component_failures ──────────────────────────
IF OBJECT_ID('engineering.component_failures') IS NULL
BEGIN
    CREATE TABLE engineering.component_failures (
        id                    UNIQUEIDENTIFIER NOT NULL DEFAULT NEWSEQUENTIALID(),
        die_component_id      UNIQUEIDENTIFIER NOT NULL,
        component_instance_id UNIQUEIDENTIFIER NULL,
        failure_mode_id       INT              NOT NULL,
        root_cause_code       VARCHAR(20)      NULL,
        detected_at           DATETIME2(3)     NOT NULL DEFAULT SYSUTCDATETIME(),
        detected_by_staff_id  UNIQUEIDENTIFIER NULL,
        strokes_at_failure    INT              NULL
            CONSTRAINT CHK_component_failures_strokes
                CHECK (strokes_at_failure IS NULL OR strokes_at_failure >= 0),
        notes                 NVARCHAR(MAX)    NULL,
        is_active             BIT              NOT NULL DEFAULT 1,
        created_at            DATETIME2(3)     NOT NULL DEFAULT SYSUTCDATETIME(),
        CONSTRAINT PK_component_failures PRIMARY KEY CLUSTERED (id),
        CONSTRAINT FK_component_failures_die_component
            FOREIGN KEY (die_component_id)
            REFERENCES engineering.die_components(id),
        CONSTRAINT FK_component_failures_instance
            FOREIGN KEY (component_instance_id)
            REFERENCES engineering.component_instances(id),
        CONSTRAINT FK_component_failures_failure_mode
            FOREIGN KEY (failure_mode_id)
            REFERENCES master.failure_modes(id),
        CONSTRAINT FK_component_failures_root_cause
            FOREIGN KEY (root_cause_code)
            REFERENCES master.root_cause_taxonomy(code),
        CONSTRAINT FK_component_failures_staff
            FOREIGN KEY (detected_by_staff_id)
            REFERENCES box00_adn.staff(id)
    );
    PRINT '  [F5] engineering.component_failures creada';
END
ELSE PRINT '  [F5] engineering.component_failures ya existía';
GO

-- ─── F6. Índices en component_failures ───────────────────────────────────────
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = 'IX_component_failures_die_component'
      AND object_id = OBJECT_ID('engineering.component_failures')
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_component_failures_die_component
        ON engineering.component_failures(die_component_id, detected_at DESC);
    PRINT '  [F6a] IX_component_failures_die_component creado';
END

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = 'IX_component_failures_failure_mode'
      AND object_id = OBJECT_ID('engineering.component_failures')
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_component_failures_failure_mode
        ON engineering.component_failures(failure_mode_id)
        INCLUDE (die_component_id, root_cause_code, detected_at);
    PRINT '  [F6b] IX_component_failures_failure_mode creado';
END
GO

-- ─── F7. Invariante: todo fallo apunta a modo activo ─────────────────────────
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-FAILURE-MODE-VALID')
BEGIN
    INSERT INTO dbo.business_invariants
        (id, code, name, description, category,
         ers_section, biblia_reference,
         enforcement_mechanism, verification_query,
         violation_severity, is_active, created_at)
    VALUES (
        NEWID(),
        'INV-FAILURE-MODE-VALID',
        N'Todo fallo de componente apunta a modo de fallo activo ISO 14224',
        N'engineering.component_failures.failure_mode_id debe referenciar '
        + N'siempre a master.failure_modes.is_active=1. Un modo de fallo '
        + N'desactivado no debe aceptar nuevos registros (dato histórico preservado).',
        'mantenimiento',
        'ISO 14224 §A.3', N'V618 Director 2026-05-31 Concilio TOP#8 ISO 14224',
        N'FK + Query nightly · Informe averías IATF §10.2',
        N'SELECT COUNT(*) AS violations '
        + N'FROM engineering.component_failures cf '
        + N'INNER JOIN master.failure_modes fm ON fm.id = cf.failure_mode_id '
        + N'WHERE fm.is_active = 0 '
        + N'  AND cf.created_at >= DATEADD(DAY, -30, SYSUTCDATETIME())',
        'HIGH', 1, SYSUTCDATETIME()
    );
    PRINT '  [F7] INV-FAILURE-MODE-VALID registrado';
END
ELSE PRINT '  [F7] INV-FAILURE-MODE-VALID ya existía';
GO

-- ─── migration_history ────────────────────────────────────────────────────────
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '618')
    INSERT INTO dbo.migration_history
        (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
    VALUES
        ('618', 'V618_failure_modes_iso14224.sql', '__V618_AUTO__',
         SUSER_SNAME(), SYSUTCDATETIME(), 1,
         SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
GO

PRINT '════ V618 DONE — failure_modes + root_cause_taxonomy ISO 14224 + component_failures + INV ════';
GO
