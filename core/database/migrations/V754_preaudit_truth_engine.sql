-- =====================================================================
-- V754 - Motor de pre-auditoria "de la verdad" (evidencia real, no demo)
-- =====================================================================
-- Contexto: la pre-auditoria estricta (2026-06-07) revelo que la infra de
-- compliance es excelente pero la evidencia operativa REAL es ~0 (todo es
-- is_demo_data=1). El motor ai.norm_rules estaba vacio (check_sql NULL) y
-- la tabla compliance.audit_reports no existia.
--
-- Esta migracion NO fabrica evidencia (eso seria mock-as-real, prohibido).
-- Construye el MOTOR que mide la realidad de forma honesta y repetible:
--   1. compliance.audit_reports  (faltaba; el worker IATF la espera)
--   2. ai.norm_rules.last_*       (columnas para guardar el resultado)
--   3. 15 reglas PA-* con check_sql que cuentan EVIDENCIA REAL (is_demo_data=0)
--      -> violations=0 => PASS (hay evidencia real) ; >0 => GAP (falta / roto)
--   4. compliance.sp_run_preaudit (ejecuta los checks y agrega por norma)
--   5. compliance.v_preaudit_real / v_preaudit_detail (declarado vs real)
--
-- Idempotente. ASCII-only (compat cp1252). Aplicar batch a batch (separador GO).
-- Backup previo obligatorio (regla del Director: copia antes de tocar BD).
-- =====================================================================

-- ---------- Batch 1: tabla compliance.audit_reports ----------
IF NOT EXISTS (SELECT 1 FROM sys.tables t JOIN sys.schemas s ON t.schema_id=s.schema_id WHERE s.name='compliance' AND t.name='audit_reports')
BEGIN
    CREATE TABLE compliance.audit_reports (
        id                INT IDENTITY(1,1) CONSTRAINT PK_audit_reports PRIMARY KEY,
        report_date       DATE NOT NULL CONSTRAINT DF_audit_reports_date DEFAULT (CAST(SYSUTCDATETIME() AS DATE)),
        report_type       VARCHAR(40) NOT NULL,                 -- 'PREAUDIT' | 'INV' | ...
        standard_id       UNIQUEIDENTIFIER NULL,
        standard_code     VARCHAR(40) NULL,
        total_checks      INT NULL,
        passed            INT NULL,
        gaps              INT NULL,
        errors            INT NULL,
        real_pct          DECIMAL(5,2) NULL,
        declared_pct      DECIMAL(5,2) NULL,
        -- columnas que espera el worker iatf_compliance_audit_worker:
        total_inv_checked INT NULL,
        violations_count  INT NULL,
        coverage_pct      DECIMAL(5,2) NULL,
        risk_score        DECIMAL(5,2) NULL,
        inv_codes_failed  NVARCHAR(MAX) NULL,
        director_notified BIT NOT NULL CONSTRAINT DF_audit_reports_notified DEFAULT (0),
        company_id        UNIQUEIDENTIFIER NULL,
        details_json      NVARCHAR(MAX) NULL,
        created_at        DATETIME2 NOT NULL CONSTRAINT DF_audit_reports_created DEFAULT (SYSUTCDATETIME()),
        created_by        NVARCHAR(128) NULL
    );
    CREATE INDEX IX_audit_reports_date ON compliance.audit_reports(report_date DESC, report_type);
END
GO

-- ---------- Batch 2: columnas de resultado en ai.norm_rules ----------
IF COL_LENGTH('ai.norm_rules','last_run_at')    IS NULL ALTER TABLE ai.norm_rules ADD last_run_at    DATETIME2 NULL;
GO
IF COL_LENGTH('ai.norm_rules','last_violations') IS NULL ALTER TABLE ai.norm_rules ADD last_violations INT NULL;
GO
IF COL_LENGTH('ai.norm_rules','last_status')     IS NULL ALTER TABLE ai.norm_rules ADD last_status    VARCHAR(20) NULL;
GO

-- ---------- Batch 3: 15 reglas de evidencia (PA-*) ----------
-- Convencion: check_sql devuelve UN escalar "violations".
--   evidencia-presente: CASE WHEN COUNT=0 THEN 1 ELSE 0  -> 1=falta evidencia real
--   violacion-directa : COUNT de filas rotas              -> >0 = problema
-- responsible_role = DE DONDE SALE EL DATO (fuente para cargar la evidencia).

-- IATF 16949 (E74DBB9C-DD23-F111-BD97-3CE9F7C1ABEB)
IF NOT EXISTS (SELECT 1 FROM ai.norm_rules WHERE rule_code='PA-IATF-CP')
INSERT INTO ai.norm_rules (standard_id, rule_code, rule_domain, rule_description, check_sql, check_frequency, friendly_message, help_suggestion, severity, responsible_role, clause_reference, is_active, created_at, created_by)
VALUES ('E74DBB9C-DD23-F111-BD97-3CE9F7C1ABEB','PA-IATF-CP','compliance', N'Plan de Control con evidencia real (no demo)', N'SELECT CASE WHEN COUNT(1)=0 THEN 1 ELSE 0 END FROM quality.control_plan_headers WHERE ISNULL(is_demo_data,1)=0', 'daily', N'No hay Plan de Control con datos reales (todo es demo).', N'Cargar el Plan de Control real del troquel piloto desde Calidad/Ingenieria.', 'important', N'Calidad', '8.5.1.1', 1, SYSUTCDATETIME(), N'V754');

IF NOT EXISTS (SELECT 1 FROM ai.norm_rules WHERE rule_code='PA-IATF-PFMEA')
INSERT INTO ai.norm_rules (standard_id, rule_code, rule_domain, rule_description, check_sql, check_frequency, friendly_message, help_suggestion, severity, responsible_role, clause_reference, is_active, created_at, created_by)
VALUES ('E74DBB9C-DD23-F111-BD97-3CE9F7C1ABEB','PA-IATF-PFMEA','compliance', N'PFMEA/AMFE con evidencia real', N'SELECT CASE WHEN COUNT(1)=0 THEN 1 ELSE 0 END FROM quality.fmea_headers WHERE ISNULL(is_demo_data,1)=0', 'daily', N'No hay PFMEA real (solo demo).', N'Cargar el AMFE de proceso real (severidad/ocurrencia/deteccion).', 'important', N'Calidad', '8.3.3.3', 1, SYSUTCDATETIME(), N'V754');

IF NOT EXISTS (SELECT 1 FROM ai.norm_rules WHERE rule_code='PA-IATF-PPAP')
INSERT INTO ai.norm_rules (standard_id, rule_code, rule_domain, rule_description, check_sql, check_frequency, friendly_message, help_suggestion, severity, responsible_role, clause_reference, is_active, created_at, created_by)
VALUES ('E74DBB9C-DD23-F111-BD97-3CE9F7C1ABEB','PA-IATF-PPAP','compliance', N'PPAP (aprobacion de pieza) con evidencia real', N'SELECT CASE WHEN COUNT(1)=0 THEN 1 ELSE 0 END FROM quality.ppap_submissions WHERE ISNULL(is_demo_data,1)=0', 'daily', N'No hay PPAP real (solo demo).', N'Cargar el expediente PPAP real (nivel 3) del troquel piloto.', 'important', N'Calidad', '8.3.4.4', 1, SYSUTCDATETIME(), N'V754');

IF NOT EXISTS (SELECT 1 FROM ai.norm_rules WHERE rule_code='PA-IATF-MSA')
INSERT INTO ai.norm_rules (standard_id, rule_code, rule_domain, rule_description, check_sql, check_frequency, friendly_message, help_suggestion, severity, responsible_role, clause_reference, is_active, created_at, created_by)
VALUES ('E74DBB9C-DD23-F111-BD97-3CE9F7C1ABEB','PA-IATF-MSA','compliance', N'MSA / estudios de capacidad con evidencia real', N'SELECT CASE WHEN COUNT(1)=0 THEN 1 ELSE 0 END FROM quality.capability_studies WHERE ISNULL(is_demo_data,1)=0', 'daily', N'No hay estudios MSA/capacidad reales (solo demo).', N'Cargar MSA (R&R) y Cpk reales desde Metrologia.', 'important', N'Metrologia', '7.1.5.1.1', 1, SYSUTCDATETIME(), N'V754');

IF NOT EXISTS (SELECT 1 FROM ai.norm_rules WHERE rule_code='PA-IATF-SPC')
INSERT INTO ai.norm_rules (standard_id, rule_code, rule_domain, rule_description, check_sql, check_frequency, friendly_message, help_suggestion, severity, responsible_role, clause_reference, is_active, created_at, created_by)
VALUES ('E74DBB9C-DD23-F111-BD97-3CE9F7C1ABEB','PA-IATF-SPC','compliance', N'SPC (control estadistico) con evidencia real', N'SELECT CASE WHEN COUNT(1)=0 THEN 1 ELSE 0 END FROM quality.spc_charts WHERE ISNULL(is_demo_data,1)=0', 'daily', N'No hay graficos SPC reales (solo demo).', N'Cargar cartas de control reales de las caracteristicas especiales.', 'important', N'Calidad', '9.1.1.1', 1, SYSUTCDATETIME(), N'V754');

IF NOT EXISTS (SELECT 1 FROM ai.norm_rules WHERE rule_code='PA-IATF-DIM')
INSERT INTO ai.norm_rules (standard_id, rule_code, rule_domain, rule_description, check_sql, check_frequency, friendly_message, help_suggestion, severity, responsible_role, clause_reference, is_active, created_at, created_by)
VALUES ('E74DBB9C-DD23-F111-BD97-3CE9F7C1ABEB','PA-IATF-DIM','compliance', N'Informe dimensional con evidencia real', N'SELECT CASE WHEN COUNT(1)=0 THEN 1 ELSE 0 END FROM quality.dimensional_reports WHERE ISNULL(is_demo_data,1)=0', 'daily', N'No hay informes dimensionales reales (solo demo).', N'Cargar el informe dimensional completo del troquel piloto.', 'warning', N'Calidad', '8.6.2', 1, SYSUTCDATETIME(), N'V754');

IF NOT EXISTS (SELECT 1 FROM ai.norm_rules WHERE rule_code='PA-IATF-HOMOL')
INSERT INTO ai.norm_rules (standard_id, rule_code, rule_domain, rule_description, check_sql, check_frequency, friendly_message, help_suggestion, severity, responsible_role, clause_reference, is_active, created_at, created_by)
VALUES ('E74DBB9C-DD23-F111-BD97-3CE9F7C1ABEB','PA-IATF-HOMOL','compliance', N'Homologacion / liberacion con evidencia real', N'SELECT CASE WHEN COUNT(1)=0 THEN 1 ELSE 0 END FROM quality.homologation_checklists WHERE ISNULL(is_demo_data,1)=0', 'daily', N'No hay homologacion real (solo demo).', N'Cargar la checklist de homologacion firmada.', 'warning', N'Calidad', '8.6', 1, SYSUTCDATETIME(), N'V754');

IF NOT EXISTS (SELECT 1 FROM ai.norm_rules WHERE rule_code='PA-IATF-RAR')
INSERT INTO ai.norm_rules (standard_id, rule_code, rule_domain, rule_description, check_sql, check_frequency, friendly_message, help_suggestion, severity, responsible_role, clause_reference, is_active, created_at, created_by)
VALUES ('E74DBB9C-DD23-F111-BD97-3CE9F7C1ABEB','PA-IATF-RAR','compliance', N'Run at Rate con evidencia real', N'SELECT CASE WHEN COUNT(1)=0 THEN 1 ELSE 0 END FROM quality.run_at_rate_cards WHERE ISNULL(is_demo_data,1)=0', 'daily', N'No hay Run@Rate real (solo demo).', N'Cargar la ficha Run@Rate validada a cadencia.', 'warning', N'Produccion', '8.5.1', 1, SYSUTCDATETIME(), N'V754');

IF NOT EXISTS (SELECT 1 FROM ai.norm_rules WHERE rule_code='PA-IATF-TRACE')
INSERT INTO ai.norm_rules (standard_id, rule_code, rule_domain, rule_description, check_sql, check_frequency, friendly_message, help_suggestion, severity, responsible_role, clause_reference, is_active, created_at, created_by)
VALUES ('E74DBB9C-DD23-F111-BD97-3CE9F7C1ABEB','PA-IATF-TRACE','compliance', N'Trazabilidad de componente con evidencia real', N'SELECT CASE WHEN COUNT(1)=0 THEN 1 ELSE 0 END FROM maintenance.component_lifecycle_log WHERE ISNULL(is_demo_data,1)=0', 'daily', N'No hay trazabilidad real de componentes (solo demo).', N'Registrar el ciclo de vida real (lifecycle log) del componente.', 'important', N'Produccion', '8.5.2', 1, SYSUTCDATETIME(), N'V754');

-- ISO 9001 (81FA00FE-DA3A-4345-8C3D-E3DF53D9A75F)
IF NOT EXISTS (SELECT 1 FROM ai.norm_rules WHERE rule_code='PA-ISO9-NC')
INSERT INTO ai.norm_rules (standard_id, rule_code, rule_domain, rule_description, check_sql, check_frequency, friendly_message, help_suggestion, severity, responsible_role, clause_reference, is_active, created_at, created_by)
VALUES ('81FA00FE-DA3A-4345-8C3D-E3DF53D9A75F','PA-ISO9-NC','compliance', N'No conformidades reales registradas', N'SELECT CASE WHEN COUNT(1)=0 THEN 1 ELSE 0 END FROM quality.non_conformances WHERE ISNULL(is_demo_data,1)=0', 'daily', N'No hay no-conformidades reales (solo demo).', N'Registrar las NC reales en el flujo de calidad.', 'important', N'Calidad', '10.2', 1, SYSUTCDATETIME(), N'V754');

IF NOT EXISTS (SELECT 1 FROM ai.norm_rules WHERE rule_code='PA-ISO9-8D')
INSERT INTO ai.norm_rules (standard_id, rule_code, rule_domain, rule_description, check_sql, check_frequency, friendly_message, help_suggestion, severity, responsible_role, clause_reference, is_active, created_at, created_by)
VALUES ('81FA00FE-DA3A-4345-8C3D-E3DF53D9A75F','PA-ISO9-8D','compliance', N'Accion correctiva 8D real', N'SELECT CASE WHEN COUNT(1)=0 THEN 1 ELSE 0 END FROM quality.eight_d_workflow WHERE ISNULL(is_demo_data,1)=0', 'daily', N'No hay 8D reales (solo demo).', N'Documentar las acciones correctivas 8D reales.', 'warning', N'Calidad', '10.2.3', 1, SYSUTCDATETIME(), N'V754');

IF NOT EXISTS (SELECT 1 FROM ai.norm_rules WHERE rule_code='PA-ISO9-CLAIM')
INSERT INTO ai.norm_rules (standard_id, rule_code, rule_domain, rule_description, check_sql, check_frequency, friendly_message, help_suggestion, severity, responsible_role, clause_reference, is_active, created_at, created_by)
VALUES ('81FA00FE-DA3A-4345-8C3D-E3DF53D9A75F','PA-ISO9-CLAIM','compliance', N'Reclamaciones de cliente reales', N'SELECT CASE WHEN COUNT(1)=0 THEN 1 ELSE 0 END FROM quality.customer_claims WHERE ISNULL(is_demo_data,1)=0', 'daily', N'No hay reclamaciones reales registradas (solo demo).', N'Registrar reclamaciones y satisfaccion de cliente reales.', 'warning', N'Calidad', '9.1.2', 1, SYSUTCDATETIME(), N'V754');

IF NOT EXISTS (SELECT 1 FROM ai.norm_rules WHERE rule_code='PA-ISO9-DESIGN')
INSERT INTO ai.norm_rules (standard_id, rule_code, rule_domain, rule_description, check_sql, check_frequency, friendly_message, help_suggestion, severity, responsible_role, clause_reference, is_active, created_at, created_by)
VALUES ('81FA00FE-DA3A-4345-8C3D-E3DF53D9A75F','PA-ISO9-DESIGN','compliance', N'Revisiones de diseno reales', N'SELECT CASE WHEN COUNT(1)=0 THEN 1 ELSE 0 END FROM engineering.design_reviews WHERE ISNULL(is_demo_data,1)=0', 'daily', N'No hay revisiones de diseno reales (solo demo).', N'Registrar las design reviews reales del troquel.', 'warning', N'Ingenieria', '8.3', 1, SYSUTCDATETIME(), N'V754');

IF NOT EXISTS (SELECT 1 FROM ai.norm_rules WHERE rule_code='PA-ISO9-ECN')
INSERT INTO ai.norm_rules (standard_id, rule_code, rule_domain, rule_description, check_sql, check_frequency, friendly_message, help_suggestion, severity, responsible_role, clause_reference, is_active, created_at, created_by)
VALUES ('81FA00FE-DA3A-4345-8C3D-E3DF53D9A75F','PA-ISO9-ECN','compliance', N'Control de cambios de ingenieria real', N'SELECT CASE WHEN COUNT(1)=0 THEN 1 ELSE 0 END FROM engineering.die_modifications WHERE ISNULL(is_demo_data,1)=0', 'daily', N'No hay cambios de ingenieria reales (solo demo).', N'Registrar los ECN/modificaciones reales.', 'warning', N'Ingenieria', '8.5.6', 1, SYSUTCDATETIME(), N'V754');

-- ISO 27001 (EA4DBB9C-DD23-F111-BD97-3CE9F7C1ABEB) - violacion directa
IF NOT EXISTS (SELECT 1 FROM ai.norm_rules WHERE rule_code='PA-ISO27-HASH')
INSERT INTO ai.norm_rules (standard_id, rule_code, rule_domain, rule_description, check_sql, check_frequency, friendly_message, help_suggestion, severity, responsible_role, clause_reference, is_active, created_at, created_by)
VALUES ('EA4DBB9C-DD23-F111-BD97-3CE9F7C1ABEB','PA-ISO27-HASH','security', N'Integridad de la cadena hash del audit ledger', N'SELECT COUNT(1) FROM dbo.audit_ledger WHERE current_hash IS NULL OR previous_hash IS NULL', 'daily', N'La cadena de integridad del audit ledger tiene huecos (hash NULL).', N'Reparar/recomputar la cadena hash; investigar el bug AP-005 de exenciones.', 'important', N'Seguridad', 'A.8.15', 1, SYSUTCDATETIME(), N'V754');
GO

-- ---------- Batch 4: vistas declarado vs real ----------
CREATE OR ALTER VIEW compliance.v_preaudit_real AS
SELECT
    s.id                AS standard_id,
    s.standard_code,
    s.standard_name,
    s.certificate_number,
    s.next_certification_date,
    (SELECT CAST(AVG(CASE WHEN cm.compliance_level='conforme' THEN 100.0 WHEN cm.compliance_level='parcial' THEN 50.0 ELSE 0 END) AS DECIMAL(5,2))
       FROM compliance.compliance_matrix cm WHERE cm.standard_id=s.id AND ISNULL(cm.is_active,1)=1) AS declared_pct,
    (SELECT COUNT(1) FROM compliance.compliance_matrix cm WHERE cm.standard_id=s.id AND ISNULL(cm.is_active,1)=1) AS declared_clauses,
    COUNT(r.id)                                                          AS checks_total,
    SUM(CASE WHEN r.last_status='PASS'  THEN 1 ELSE 0 END)              AS checks_pass,
    SUM(CASE WHEN r.last_status='GAP'   THEN 1 ELSE 0 END)              AS checks_gap,
    SUM(CASE WHEN r.last_status='ERROR' THEN 1 ELSE 0 END)             AS checks_error,
    CAST(100.0*SUM(CASE WHEN r.last_status='PASS' THEN 1 ELSE 0 END)/NULLIF(COUNT(r.id),0) AS DECIMAL(5,2)) AS real_pct,
    MAX(r.last_run_at)                                                  AS last_run_at
FROM compliance.standards s
LEFT JOIN ai.norm_rules r ON r.standard_id=s.id AND r.rule_code LIKE 'PA-%' AND r.is_active=1
WHERE ISNULL(s.is_active,1)=1
GROUP BY s.id, s.standard_code, s.standard_name, s.certificate_number, s.next_certification_date;
GO

CREATE OR ALTER VIEW compliance.v_preaudit_detail AS
SELECT
    s.standard_code,
    r.rule_code,
    r.clause_reference,
    r.rule_description,
    r.last_status,
    r.last_violations,
    r.last_run_at,
    r.severity,
    r.responsible_role AS data_source,
    r.friendly_message,
    r.help_suggestion
FROM ai.norm_rules r
JOIN compliance.standards s ON r.standard_id=s.id
WHERE r.rule_code LIKE 'PA-%' AND r.is_active=1;
GO

-- ---------- Batch 5: proc de ejecucion ----------
CREATE OR ALTER PROCEDURE compliance.sp_run_preaudit
    @run_by NVARCHAR(128) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    -- contexto: ver todo (sl=7, see_demo=true); cada check filtra is_demo_data=0 para REAL
    EXEC sys.sp_set_session_context @key=N'security_level',      @value=7;
    EXEC sys.sp_set_session_context @key=N'user_security_level', @value=7;
    EXEC sys.sp_set_session_context @key=N'see_demo_data',       @value=N'true';

    DECLARE @id INT, @sql NVARCHAR(MAX), @viol INT, @status VARCHAR(20), @wrapped NVARCHAR(MAX);
    DECLARE cur CURSOR LOCAL FAST_FORWARD FOR
        SELECT id, check_sql FROM ai.norm_rules
        WHERE is_active=1 AND check_sql IS NOT NULL AND rule_code LIKE 'PA-%';
    OPEN cur; FETCH NEXT FROM cur INTO @id, @sql;
    WHILE @@FETCH_STATUS=0
    BEGIN
        BEGIN TRY
            SET @viol = NULL;
            SET @wrapped = N'SET @o = ISNULL((' + @sql + N'), 0)';
            EXEC sys.sp_executesql @wrapped, N'@o INT OUTPUT', @o=@viol OUTPUT;
            SET @status = CASE WHEN ISNULL(@viol,0)=0 THEN 'PASS' ELSE 'GAP' END;
        END TRY
        BEGIN CATCH
            SET @viol = -1; SET @status = 'ERROR';
        END CATCH
        UPDATE ai.norm_rules
           SET last_run_at=SYSUTCDATETIME(), last_violations=@viol, last_status=@status,
               modified_at=SYSUTCDATETIME(), modified_by=N'sp_run_preaudit'
         WHERE id=@id;
        FETCH NEXT FROM cur INTO @id, @sql;
    END
    CLOSE cur; DEALLOCATE cur;

    INSERT INTO compliance.audit_reports
        (report_date, report_type, standard_id, standard_code, total_checks, passed, gaps, errors,
         real_pct, declared_pct, violations_count, coverage_pct, created_at, created_by)
    SELECT CAST(SYSUTCDATETIME() AS DATE), 'PREAUDIT', s.id, s.standard_code,
        COUNT(r.id),
        SUM(CASE WHEN r.last_status='PASS'  THEN 1 ELSE 0 END),
        SUM(CASE WHEN r.last_status='GAP'   THEN 1 ELSE 0 END),
        SUM(CASE WHEN r.last_status='ERROR' THEN 1 ELSE 0 END),
        CAST(100.0*SUM(CASE WHEN r.last_status='PASS' THEN 1 ELSE 0 END)/NULLIF(COUNT(r.id),0) AS DECIMAL(5,2)),
        (SELECT CAST(AVG(CASE WHEN cm.compliance_level='conforme' THEN 100.0 WHEN cm.compliance_level='parcial' THEN 50.0 ELSE 0 END) AS DECIMAL(5,2))
           FROM compliance.compliance_matrix cm WHERE cm.standard_id=s.id AND ISNULL(cm.is_active,1)=1),
        SUM(CASE WHEN r.last_status='GAP' THEN 1 ELSE 0 END),
        CAST(100.0*SUM(CASE WHEN r.last_status='PASS' THEN 1 ELSE 0 END)/NULLIF(COUNT(r.id),0) AS DECIMAL(5,2)),
        SYSUTCDATETIME(), ISNULL(@run_by, SUSER_SNAME())
    FROM ai.norm_rules r
    JOIN compliance.standards s ON r.standard_id=s.id
    WHERE r.rule_code LIKE 'PA-%' AND r.is_active=1
    GROUP BY s.id, s.standard_code;

    SELECT standard_code, declared_pct, real_pct, checks_total, checks_pass, checks_gap, checks_error
    FROM compliance.v_preaudit_real WHERE checks_total > 0 ORDER BY real_pct, standard_code;
END
GO
