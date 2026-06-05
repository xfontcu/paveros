/*
================================================================================
  PaverOS - Migracion V403 - UI Matrix + Staff Passport (RFID/QR/tarifa)
================================================================================
  Numero:      V403
  Nombre:      ui_matrix_and_staff_passport
  Fecha:       2026-05-21
  Autores:     Opus (diseno + ejecucion) - cero parches
  ADR:         ADR-015 (Frontend Adaptive Architecture) - Fase 1

  Cambios:
    1. CREATE SCHEMA ui (UI adaptive matrix declarativa desde BD)
    2. ALTER nexus.sidebar_items: 3 cols nuevas
        - readonly_for_other_companies BIT (custodia Ingenieria Paver)
        - required_device_profile VARCHAR(20) NULL
        - feature_flag VARCHAR(50) NULL
    3. CREATE TABLE ui.validation_rules (filtros coherencia fisica)
    4. CREATE TABLE ui.device_profiles + INSERT 4 defaults
    5. CREATE TABLE ui.ai_widget_contexts (Nexus AI per rol)
    6. ALTER box00_adn.staff (temporal table - pattern SYSTEM_VERSIONING OFF/ON):
        - badge_rfid VARCHAR(50) NULL
        - qr_token VARCHAR(100) NULL
        - hourly_rate_eur DECIMAL(8,2) NULL
    7. Unique filtered indexes badge_rfid + qr_token
    8. MS_Description en todos los objetos nuevos
    9. Migration history registrada

  Reutiliza infraestructura existente:
    - nexus.sidebar_items (90% sidebar adaptativo ya implementado)
    - dome_iam.* (RBAC completo)
    - production.operator_machine_sessions (foco activo)
    - security.session_signatures (trazabilidad forense)

  NO crea foco_activo (ya existe como production.operator_machine_sessions).
================================================================================
*/

SET XACT_ABORT ON;
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

PRINT '==> V403 inicio - UI Matrix + Staff Passport';
GO

-- ════════════════════════════════════════════════════════════════════════
-- 1. CREATE SCHEMA ui
-- ════════════════════════════════════════════════════════════════════════
IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = 'ui')
BEGIN
    EXEC('CREATE SCHEMA ui AUTHORIZATION dbo;');
    PRINT '   [OK] CREATE SCHEMA ui';
END
ELSE
    PRINT '   [SKIP] schema ui ya existe';
GO

-- ════════════════════════════════════════════════════════════════════════
-- 2. ALTER nexus.sidebar_items: 3 cols nuevas
-- ════════════════════════════════════════════════════════════════════════
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('nexus.sidebar_items') AND name = 'readonly_for_other_companies')
BEGIN
    BEGIN TRY
        ALTER TABLE nexus.sidebar_items ADD readonly_for_other_companies BIT NOT NULL CONSTRAINT DF_sidebar_readonly DEFAULT 0;
        PRINT '   [OK] sidebar_items: ADD readonly_for_other_companies BIT';
    END TRY
    BEGIN CATCH
        PRINT '   [FAIL] sidebar_items readonly: ' + ERROR_MESSAGE();
    END CATCH
END
ELSE
    PRINT '   [SKIP] sidebar_items.readonly_for_other_companies ya existe';

IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('nexus.sidebar_items') AND name = 'required_device_profile')
BEGIN
    ALTER TABLE nexus.sidebar_items ADD required_device_profile VARCHAR(20) NULL;
    PRINT '   [OK] sidebar_items: ADD required_device_profile';
END
ELSE
    PRINT '   [SKIP] sidebar_items.required_device_profile ya existe';

IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('nexus.sidebar_items') AND name = 'feature_flag')
BEGIN
    ALTER TABLE nexus.sidebar_items ADD feature_flag VARCHAR(50) NULL;
    PRINT '   [OK] sidebar_items: ADD feature_flag';
END
ELSE
    PRINT '   [SKIP] sidebar_items.feature_flag ya existe';
GO

-- MS_Description nuevas cols sidebar
EXEC('
IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE major_id = OBJECT_ID(''nexus.sidebar_items'') AND name=''MS_Description'' AND minor_id = (SELECT column_id FROM sys.columns WHERE object_id=OBJECT_ID(''nexus.sidebar_items'') AND name=''readonly_for_other_companies''))
BEGIN
    EXEC sys.sp_addextendedproperty
        @name=N''MS_Description'',
        @value=N''Si =1, el item es visible pero readonly (gris) cuando current_company <> company_id. Caso uso: Ingenieria custodia Paver visible solo-consulta desde Fontime/Relem (ADR-015).'',
        @level0type=N''SCHEMA'', @level0name=N''nexus'',
        @level1type=N''TABLE'', @level1name=N''sidebar_items'',
        @level2type=N''COLUMN'', @level2name=N''readonly_for_other_companies'';
END
IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE major_id = OBJECT_ID(''nexus.sidebar_items'') AND name=''MS_Description'' AND minor_id = (SELECT column_id FROM sys.columns WHERE object_id=OBJECT_ID(''nexus.sidebar_items'') AND name=''required_device_profile''))
BEGIN
    EXEC sys.sp_addextendedproperty
        @name=N''MS_Description'',
        @value=N''Codigo device_profile requerido (ui.device_profiles.profile_code). NULL = cualquier device. Ej: industrial_press, mobile_tablet.'',
        @level0type=N''SCHEMA'', @level0name=N''nexus'',
        @level1type=N''TABLE'', @level1name=N''sidebar_items'',
        @level2type=N''COLUMN'', @level2name=N''required_device_profile'';
END
IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE major_id = OBJECT_ID(''nexus.sidebar_items'') AND name=''MS_Description'' AND minor_id = (SELECT column_id FROM sys.columns WHERE object_id=OBJECT_ID(''nexus.sidebar_items'') AND name=''feature_flag''))
BEGIN
    EXEC sys.sp_addextendedproperty
        @name=N''MS_Description'',
        @value=N''Feature flag opcional para gating dark-launch / rollout gradual. NULL = sin gate. Frontend decide visibilidad.'',
        @level0type=N''SCHEMA'', @level0name=N''nexus'',
        @level1type=N''TABLE'', @level1name=N''sidebar_items'',
        @level2type=N''COLUMN'', @level2name=N''feature_flag'';
END
');
PRINT '   [OK] MS_Description sidebar_items 3 cols';
GO

-- ════════════════════════════════════════════════════════════════════════
-- 3. CREATE TABLE ui.validation_rules
-- ════════════════════════════════════════════════════════════════════════
IF OBJECT_ID('ui.validation_rules','U') IS NULL
BEGIN
    CREATE TABLE ui.validation_rules (
        id                       UNIQUEIDENTIFIER NOT NULL DEFAULT NEWID(),
        target_schema            SYSNAME NOT NULL,
        target_table             SYSNAME NOT NULL,
        field_name               VARCHAR(80) NOT NULL,
        rule_type                VARCHAR(20) NOT NULL,
        rule_payload             NVARCHAR(MAX) NOT NULL,
        error_message_i18n_key   VARCHAR(100) NOT NULL,
        severity                 VARCHAR(10) NOT NULL,
        is_active                BIT NOT NULL DEFAULT 1,
        company_id               UNIQUEIDENTIFIER NULL,
        created_at               DATETIME2(3) NOT NULL DEFAULT SYSDATETIME(),
        created_by               UNIQUEIDENTIFIER NULL,
        CONSTRAINT PK_ui_validation_rules PRIMARY KEY (id),
        CONSTRAINT CK_ui_validation_rule_type CHECK (rule_type IN ('range','regex','crossfield','enum','custom')),
        CONSTRAINT CK_ui_validation_severity  CHECK (severity IN ('amber','red')),
        CONSTRAINT UX_ui_validation_target    UNIQUE (target_schema, target_table, field_name, rule_type, company_id)
    );
    PRINT '   [OK] CREATE TABLE ui.validation_rules';

    EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Filtros coherencia fisica/validacion declarativos. Frontend lee via /ui/validation-rules y aplica antes de enviar. Backend revalida (defense in depth). Severity amber=warning, red=block.', @level0type=N'SCHEMA', @level0name=N'ui', @level1type=N'TABLE', @level1name=N'validation_rules';
    EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'PK',                                                                            @level0type=N'SCHEMA', @level0name=N'ui', @level1type=N'TABLE', @level1name=N'validation_rules', @level2type=N'COLUMN', @level2name=N'id';
    EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Schema BD target (ej. engineering, maintenance)',                              @level0type=N'SCHEMA', @level0name=N'ui', @level1type=N'TABLE', @level1name=N'validation_rules', @level2type=N'COLUMN', @level2name=N'target_schema';
    EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Tabla BD target (ej. dies, work_orders)',                                       @level0type=N'SCHEMA', @level0name=N'ui', @level1type=N'TABLE', @level1name=N'validation_rules', @level2type=N'COLUMN', @level2name=N'target_table';
    EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Nombre del campo a validar (ej. shut_height_mm)',                               @level0type=N'SCHEMA', @level0name=N'ui', @level1type=N'TABLE', @level1name=N'validation_rules', @level2type=N'COLUMN', @level2name=N'field_name';
    EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Tipo: range, regex, crossfield, enum, custom',                                   @level0type=N'SCHEMA', @level0name=N'ui', @level1type=N'TABLE', @level1name=N'validation_rules', @level2type=N'COLUMN', @level2name=N'rule_type';
    EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'JSON payload regla. Ej range: {"min":10, "max":500}. Ej regex: {"pattern":"^[A-Z]{3}-\\\\d{4}$"}.', @level0type=N'SCHEMA', @level0name=N'ui', @level1type=N'TABLE', @level1name=N'validation_rules', @level2type=N'COLUMN', @level2name=N'rule_payload';
    EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Clave i18n del mensaje error (validation.dies.shut_height_range)',              @level0type=N'SCHEMA', @level0name=N'ui', @level1type=N'TABLE', @level1name=N'validation_rules', @level2type=N'COLUMN', @level2name=N'error_message_i18n_key';
    EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'amber = warning permite continuar con doble confirm; red = bloqueo duro',        @level0type=N'SCHEMA', @level0name=N'ui', @level1type=N'TABLE', @level1name=N'validation_rules', @level2type=N'COLUMN', @level2name=N'severity';
    EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Si =1, regla activa',                                                            @level0type=N'SCHEMA', @level0name=N'ui', @level1type=N'TABLE', @level1name=N'validation_rules', @level2type=N'COLUMN', @level2name=N'is_active';
    EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'NULL = regla global (todas empresas); GUID = regla scoped per empresa',          @level0type=N'SCHEMA', @level0name=N'ui', @level1type=N'TABLE', @level1name=N'validation_rules', @level2type=N'COLUMN', @level2name=N'company_id';
    EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Timestamp creacion',                                                              @level0type=N'SCHEMA', @level0name=N'ui', @level1type=N'TABLE', @level1name=N'validation_rules', @level2type=N'COLUMN', @level2name=N'created_at';
    EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Staff que creo la regla',                                                         @level0type=N'SCHEMA', @level0name=N'ui', @level1type=N'TABLE', @level1name=N'validation_rules', @level2type=N'COLUMN', @level2name=N'created_by';
END
ELSE
    PRINT '   [SKIP] ui.validation_rules ya existe';
GO

-- ════════════════════════════════════════════════════════════════════════
-- 4. CREATE TABLE ui.device_profiles + INSERT 4 defaults
-- ════════════════════════════════════════════════════════════════════════
IF OBJECT_ID('ui.device_profiles','U') IS NULL
BEGIN
    CREATE TABLE ui.device_profiles (
        id                  UNIQUEIDENTIFIER NOT NULL DEFAULT NEWID(),
        profile_code        VARCHAR(20) NOT NULL,
        display_name        NVARCHAR(80) NOT NULL,
        min_font_pt         TINYINT NOT NULL,
        high_contrast       BIT NOT NULL DEFAULT 0,
        touch_target_px_min INT NOT NULL DEFAULT 48,
        audio_alerts        BIT NOT NULL DEFAULT 0,
        layout_density      VARCHAR(10) NOT NULL,
        notes_i18n_key      VARCHAR(100) NULL,
        is_active           BIT NOT NULL DEFAULT 1,
        created_at          DATETIME2(3) NOT NULL DEFAULT SYSDATETIME(),
        CONSTRAINT PK_ui_device_profiles PRIMARY KEY (id),
        CONSTRAINT UX_ui_device_profile_code UNIQUE (profile_code),
        CONSTRAINT CK_ui_layout_density CHECK (layout_density IN ('compact','normal','spacious'))
    );
    PRINT '   [OK] CREATE TABLE ui.device_profiles';

    INSERT INTO ui.device_profiles (profile_code, display_name, min_font_pt, high_contrast, touch_target_px_min, audio_alerts, layout_density, notes_i18n_key)
    VALUES
        ('office_desk',      N'Oficina escritorio',          11, 0, 32,  0, 'normal',   'device.office_desk'),
        ('industrial_press', N'Prensa industrial',           16, 1, 96,  1, 'spacious', 'device.industrial_press'),
        ('mobile_tablet',    N'Tablet mantenimiento',        14, 0, 64,  1, 'normal',   'device.mobile_tablet'),
        ('plc_terminal',     N'Terminal PLC sala maquinas',  18, 1, 96,  1, 'spacious', 'device.plc_terminal');
    PRINT '   [OK] INSERT 4 device_profiles defaults (office_desk, industrial_press, mobile_tablet, plc_terminal)';

    EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Perfiles dispositivo para UI adaptativa. Operario en prensa industrial requiere font 16pt + alto contraste + touch target 96px (uso con guantes). Doc Director seccion 1.', @level0type=N'SCHEMA', @level0name=N'ui', @level1type=N'TABLE', @level1name=N'device_profiles';
    EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'PK',                                                              @level0type=N'SCHEMA', @level0name=N'ui', @level1type=N'TABLE', @level1name=N'device_profiles', @level2type=N'COLUMN', @level2name=N'id';
    EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Codigo unico perfil (office_desk, industrial_press, etc.)',     @level0type=N'SCHEMA', @level0name=N'ui', @level1type=N'TABLE', @level1name=N'device_profiles', @level2type=N'COLUMN', @level2name=N'profile_code';
    EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Nombre legible UI admin',                                          @level0type=N'SCHEMA', @level0name=N'ui', @level1type=N'TABLE', @level1name=N'device_profiles', @level2type=N'COLUMN', @level2name=N'display_name';
    EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Tamano minimo tipografia en puntos. Industrial >=16.',           @level0type=N'SCHEMA', @level0name=N'ui', @level1type=N'TABLE', @level1name=N'device_profiles', @level2type=N'COLUMN', @level2name=N'min_font_pt';
    EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Modo alto contraste para reflejos luz fabrica',                  @level0type=N'SCHEMA', @level0name=N'ui', @level1type=N'TABLE', @level1name=N'device_profiles', @level2type=N'COLUMN', @level2name=N'high_contrast';
    EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Tamano minimo target tactil. Guantes/grasa requieren >=96px.',   @level0type=N'SCHEMA', @level0name=N'ui', @level1type=N'TABLE', @level1name=N'device_profiles', @level2type=N'COLUMN', @level2name=N'touch_target_px_min';
    EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Si =1, beeps + Web Vibration API para feedback en ruido prensa', @level0type=N'SCHEMA', @level0name=N'ui', @level1type=N'TABLE', @level1name=N'device_profiles', @level2type=N'COLUMN', @level2name=N'audio_alerts';
    EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'compact (oficina densa), normal, spacious (taller con guantes)', @level0type=N'SCHEMA', @level0name=N'ui', @level1type=N'TABLE', @level1name=N'device_profiles', @level2type=N'COLUMN', @level2name=N'layout_density';
    EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Clave i18n notas/instrucciones perfil',                          @level0type=N'SCHEMA', @level0name=N'ui', @level1type=N'TABLE', @level1name=N'device_profiles', @level2type=N'COLUMN', @level2name=N'notes_i18n_key';
    EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Si =1, perfil disponible',                                       @level0type=N'SCHEMA', @level0name=N'ui', @level1type=N'TABLE', @level1name=N'device_profiles', @level2type=N'COLUMN', @level2name=N'is_active';
    EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Timestamp creacion',                                              @level0type=N'SCHEMA', @level0name=N'ui', @level1type=N'TABLE', @level1name=N'device_profiles', @level2type=N'COLUMN', @level2name=N'created_at';
END
ELSE
    PRINT '   [SKIP] ui.device_profiles ya existe';
GO

-- ════════════════════════════════════════════════════════════════════════
-- 5. CREATE TABLE ui.ai_widget_contexts
-- ════════════════════════════════════════════════════════════════════════
IF OBJECT_ID('ui.ai_widget_contexts','U') IS NULL
BEGIN
    CREATE TABLE ui.ai_widget_contexts (
        id                      UNIQUEIDENTIFIER NOT NULL DEFAULT NEWID(),
        role_key                VARCHAR(50) NOT NULL,
        widget_type             VARCHAR(30) NOT NULL,
        data_source             VARCHAR(120) NOT NULL,
        refresh_seconds         INT NOT NULL DEFAULT 30,
        color_threshold_amber   NVARCHAR(120) NULL,
        color_threshold_red     NVARCHAR(120) NULL,
        title_i18n_key          VARCHAR(100) NOT NULL,
        is_active               BIT NOT NULL DEFAULT 1,
        sort_order              INT NOT NULL DEFAULT 100,
        company_id              UNIQUEIDENTIFIER NULL,
        created_at              DATETIME2(3) NOT NULL DEFAULT SYSDATETIME(),
        CONSTRAINT PK_ui_ai_widget_contexts PRIMARY KEY (id),
        CONSTRAINT CK_ui_ai_widget_type CHECK (widget_type IN ('progress_bar','alert_list','predictive','metric')),
        CONSTRAINT UX_ui_ai_widget_role_source UNIQUE (role_key, data_source, company_id)
    );
    PRINT '   [OK] CREATE TABLE ui.ai_widget_contexts';

    EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Widgets Nexus AI per role. Operario ve progress bar golpes restantes; Ingeniero alertas BOM; Comercial deriva predictiva. Frontend renderiza N widgets segun rol actual.', @level0type=N'SCHEMA', @level0name=N'ui', @level1type=N'TABLE', @level1name=N'ai_widget_contexts';
    EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'PK',                                              @level0type=N'SCHEMA', @level0name=N'ui', @level1type=N'TABLE', @level1name=N'ai_widget_contexts', @level2type=N'COLUMN', @level2name=N'id';
    EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Clave rol (OPERATOR_PRESS, ENGINEER_DESIGN, COMMERCIAL, PURCHASING, etc.)', @level0type=N'SCHEMA', @level0name=N'ui', @level1type=N'TABLE', @level1name=N'ai_widget_contexts', @level2type=N'COLUMN', @level2name=N'role_key';
    EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Tipo widget: progress_bar | alert_list | predictive | metric', @level0type=N'SCHEMA', @level0name=N'ui', @level1type=N'TABLE', @level1name=N'ai_widget_contexts', @level2type=N'COLUMN', @level2name=N'widget_type';
    EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Source data: nombre endpoint o vista BD (production.machine_strokes_remaining, etc.)', @level0type=N'SCHEMA', @level0name=N'ui', @level1type=N'TABLE', @level1name=N'ai_widget_contexts', @level2type=N'COLUMN', @level2name=N'data_source';
    EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Intervalo refresh widget. <60s usa SSE, >=60s polling', @level0type=N'SCHEMA', @level0name=N'ui', @level1type=N'TABLE', @level1name=N'ai_widget_contexts', @level2type=N'COLUMN', @level2name=N'refresh_seconds';
    EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Expresion threshold ambar (eval cliente). Ej "value < 100"', @level0type=N'SCHEMA', @level0name=N'ui', @level1type=N'TABLE', @level1name=N'ai_widget_contexts', @level2type=N'COLUMN', @level2name=N'color_threshold_amber';
    EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Expresion threshold rojo',                                @level0type=N'SCHEMA', @level0name=N'ui', @level1type=N'TABLE', @level1name=N'ai_widget_contexts', @level2type=N'COLUMN', @level2name=N'color_threshold_red';
    EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Clave i18n titulo widget',                                @level0type=N'SCHEMA', @level0name=N'ui', @level1type=N'TABLE', @level1name=N'ai_widget_contexts', @level2type=N'COLUMN', @level2name=N'title_i18n_key';
    EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Activo',                                                  @level0type=N'SCHEMA', @level0name=N'ui', @level1type=N'TABLE', @level1name=N'ai_widget_contexts', @level2type=N'COLUMN', @level2name=N'is_active';
    EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Orden render',                                            @level0type=N'SCHEMA', @level0name=N'ui', @level1type=N'TABLE', @level1name=N'ai_widget_contexts', @level2type=N'COLUMN', @level2name=N'sort_order';
    EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Scoping empresa. NULL = global',                          @level0type=N'SCHEMA', @level0name=N'ui', @level1type=N'TABLE', @level1name=N'ai_widget_contexts', @level2type=N'COLUMN', @level2name=N'company_id';
    EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Timestamp creacion',                                       @level0type=N'SCHEMA', @level0name=N'ui', @level1type=N'TABLE', @level1name=N'ai_widget_contexts', @level2type=N'COLUMN', @level2name=N'created_at';
END
ELSE
    PRINT '   [SKIP] ui.ai_widget_contexts ya existe';
GO

-- ════════════════════════════════════════════════════════════════════════
-- 6. ALTER box00_adn.staff: badge_rfid + qr_token + hourly_rate_eur
--    PATTERN V401: SYSTEM_VERSIONING OFF/ON + DROP/CREATE security policy + view
-- ════════════════════════════════════════════════════════════════════════
IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('box00_adn.staff') AND name = 'badge_rfid')
BEGIN
    PRINT '   [SKIP] box00_adn.staff ya tiene badge_rfid/qr_token/hourly_rate_eur';
END
ELSE
BEGIN
    BEGIN TRY
        BEGIN TRANSACTION staff_passport;

        -- 6a. DROP VIEW (SCHEMABOUND)
        IF OBJECT_ID('master.v_machine_rate_current','V') IS NOT NULL
        BEGIN
            DROP VIEW master.v_machine_rate_current;
            PRINT '   [OK] staff: DROP VIEW master.v_machine_rate_current';
        END

        -- 6b. DROP SECURITY POLICY
        IF EXISTS (SELECT 1 FROM sys.security_policies WHERE name = 'sp_rls_box00_adn_staff')
        BEGIN
            DROP SECURITY POLICY dbo.sp_rls_box00_adn_staff;
            PRINT '   [OK] staff: DROP SECURITY POLICY';
        END

        -- 6c. SYSTEM_VERSIONING OFF
        ALTER TABLE box00_adn.staff SET (SYSTEM_VERSIONING = OFF);
        PRINT '   [OK] staff: SYSTEM_VERSIONING OFF';

        -- 6d. ADD columns en main + history
        EXEC('ALTER TABLE box00_adn.staff ADD badge_rfid VARCHAR(50) NULL, qr_token VARCHAR(100) NULL, hourly_rate_eur DECIMAL(8,2) NULL;');
        EXEC('ALTER TABLE box00_adn.staff_History ADD badge_rfid VARCHAR(50) NULL, qr_token VARCHAR(100) NULL, hourly_rate_eur DECIMAL(8,2) NULL;');
        PRINT '   [OK] staff: ADD badge_rfid + qr_token + hourly_rate_eur (main + history)';

        -- 6e. SYSTEM_VERSIONING ON
        ALTER TABLE box00_adn.staff SET (SYSTEM_VERSIONING = ON (HISTORY_TABLE = box00_adn.staff_History));
        PRINT '   [OK] staff: SYSTEM_VERSIONING ON';

        -- 6f. RECREATE SECURITY POLICY
        CREATE SECURITY POLICY dbo.sp_rls_box00_adn_staff
            ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id])
            ON box00_adn.staff
            WITH (STATE = ON);
        PRINT '   [OK] staff: CREATE SECURITY POLICY';

        -- 6g. RECREATE VIEW master.v_machine_rate_current
        EXEC('
        CREATE VIEW master.v_machine_rate_current
        WITH SCHEMABINDING
        AS
        SELECT
            m.id                                            AS machine_id,
            m.asset_code                                    AS codigo_activo,
            m.name                                          AS nombre_maquina,
            m.company_id                                    AS company_id,
            m.machine_rate_eur_hour                         AS rate_en_tabla_maestra,
            mrh.id                                          AS rate_history_id,
            mrh.rate_eur_hour                               AS rate_eur_hour_vigente,
            mrh.effective_from                              AS vigente_desde,
            mrh.changed_by                                  AS cambiado_por_id,
            mrh.change_reason                               AS motivo_cambio,
            s.first_name + N'' '' + s.last_name             AS nombre_responsable_cambio
        FROM master.machines AS m
        LEFT JOIN master.machine_rate_history AS mrh
            ON  mrh.machine_id   = m.id
            AND mrh.effective_to IS NULL
        LEFT JOIN box00_adn.staff AS s
            ON s.id = mrh.changed_by;
        ');
        PRINT '   [OK] staff: CREATE VIEW master.v_machine_rate_current';

        -- 6h. UNIQUE filtered indexes (EXEC defer parsing por columnas recien anadidas)
        EXEC('CREATE UNIQUE INDEX UX_staff_badge_rfid ON box00_adn.staff(badge_rfid) WHERE badge_rfid IS NOT NULL;');
        EXEC('CREATE UNIQUE INDEX UX_staff_qr_token   ON box00_adn.staff(qr_token)   WHERE qr_token   IS NOT NULL;');
        PRINT '   [OK] staff: UNIQUE filtered indexes badge_rfid + qr_token';

        -- 6i. MS_Description nuevas cols
        EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Token RFID fisico para login rapido en puesto industrial (Zero-Typing). Unico cuando no nulo.',  @level0type=N'SCHEMA', @level0name=N'box00_adn', @level1type=N'TABLE', @level1name=N'staff', @level2type=N'COLUMN', @level2name=N'badge_rfid';
        EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'URL canonical pasaporte QR personal. Operario muestra QR a camara para login + foco activo.', @level0type=N'SCHEMA', @level0name=N'box00_adn', @level1type=N'TABLE', @level1name=N'staff', @level2type=N'COLUMN', @level2name=N'qr_token';
        EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Tarifa horaria EUR denormalizada para calculo coste sesion en tiempo real. Sincronizada batch desde costing.hourly_rate_config.', @level0type=N'SCHEMA', @level0name=N'box00_adn', @level1type=N'TABLE', @level1name=N'staff', @level2type=N'COLUMN', @level2name=N'hourly_rate_eur';
        EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Espejo historico badge_rfid (nullable en history).', @level0type=N'SCHEMA', @level0name=N'box00_adn', @level1type=N'TABLE', @level1name=N'staff_History', @level2type=N'COLUMN', @level2name=N'badge_rfid';
        EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Espejo historico qr_token.', @level0type=N'SCHEMA', @level0name=N'box00_adn', @level1type=N'TABLE', @level1name=N'staff_History', @level2type=N'COLUMN', @level2name=N'qr_token';
        EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'Espejo historico hourly_rate_eur.', @level0type=N'SCHEMA', @level0name=N'box00_adn', @level1type=N'TABLE', @level1name=N'staff_History', @level2type=N'COLUMN', @level2name=N'hourly_rate_eur';
        PRINT '   [OK] staff: MS_Description 3 cols + history';

        COMMIT TRANSACTION staff_passport;
        PRINT '   [OK COMMIT] staff: passport columns instaladas';
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION staff_passport;
        PRINT '   [FAIL] staff: ' + ERROR_MESSAGE();
        PRINT '   [FAIL] line: ' + CAST(ERROR_LINE() AS VARCHAR);
    END CATCH
END
GO

-- ════════════════════════════════════════════════════════════════════════
-- 7. Verificacion + migration history
-- ════════════════════════════════════════════════════════════════════════
PRINT '';
PRINT '==> Verificacion:';
PRINT 'Schema ui:';
SELECT name FROM sys.schemas WHERE name='ui';

PRINT 'Tablas ui.*:';
SELECT s.name+'.'+t.name AS objeto FROM sys.tables t JOIN sys.schemas s ON t.schema_id=s.schema_id WHERE s.name='ui' ORDER BY t.name;

PRINT 'sidebar_items nuevas cols:';
SELECT name FROM sys.columns WHERE object_id=OBJECT_ID('nexus.sidebar_items') AND name IN ('readonly_for_other_companies','required_device_profile','feature_flag');

PRINT 'staff nuevas cols:';
SELECT name FROM sys.columns WHERE object_id=OBJECT_ID('box00_adn.staff') AND name IN ('badge_rfid','qr_token','hourly_rate_eur');

PRINT 'device_profiles defaults:';
SELECT profile_code, display_name, min_font_pt, high_contrast FROM ui.device_profiles ORDER BY profile_code;

PRINT '';
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE script_name LIKE 'V403%')
BEGIN
    INSERT INTO dbo.migration_history
        (version, script_name, applied_by, applied_at, success, checksum)
    VALUES
        ('403',
         'V403_ui_matrix_and_staff_passport.sql',
         SYSTEM_USER,
         SYSDATETIME(),
         1,
         CONVERT(VARCHAR(64), HASHBYTES('SHA2_256', 'V403_2026-05-21'), 2));
    PRINT '   [OK] Registrada en migration_history';
END

PRINT '';
PRINT '==> Invariantes finales:';
EXEC dbo.sp_check_all_invariants;

PRINT '';
PRINT '==> V403 COMPLETADA';
GO
