-- =============================================================================
-- V445 — GDPR Purge Worker HITL: proposals + detectores + scan/apply procs + job
-- =============================================================================
-- Autor:       SONNET-V445 por instrucción Director Xavier Fontcuberta
-- Fecha:       2026-05-24
-- ADR:         (objeto nuevo — arquitectura ai.* worker)
--
-- FUENTES CANÓNICAS (inspección forense 2026-05-24):
--   compliance.data_retention_policies  — 14 políticas activas:
--       RET-BIOMETRIC (1m delete), RET-MEDICAL (60m delete),
--       RET-PERSONAL (120m anonymize), RET-RRHH-EVAL (60m anonymize),
--       RET-LOGIN (6m delete), RET-AI-QUERIES (24m archive),
--       RET-AUDIT-SYS (120m archive), RET-QUALITY (180m archive),
--       RET-FINANCIAL (72m archive), RET-AUDIT-INT (120m archive),
--       RET-OPS-TROQUEL (600m retain), RET-OPS-MAINT (600m retain),
--       RET-TELEMETRY (60m archive), RET-SUSTAINABILITY (600m retain)
--   audit.audit_ledger          — PK=id UUID, timestamp datetime2.
--                                  2 rows totales (DB dev). Schema ai es el
--                                  audit principal para objetos IA.
--   box00_adn.staff             — PK=id UUID. Columnas: hire_date, is_active,
--                                  modified_at, is_anonymized, first_name,
--                                  last_name, email, company_id.
--   quality.customer_claims     — PK=id UUID. status, closed_at, company_id.
--                                  Columna PII: description (nvarchar MAX).
--   commercial.customer_contacts — PK=id UUID. email, first_name, last_name,
--                                   phone, mobile, deleted_at, company_id.
--   rrhh.empleados              — PK=id bigint. uuid uniqueidentifier. dni_encrypted,
--                                  email_encrypted, fecha_baja, company_id.
--   ai.action_proposals         — patrón referencia HITL con approval workflow.
--   box00_adn.companies         — id = 1860BF0D-541E-F111-BD92-3CE9F7C1ABEB (Páver).
--   dbo.business_invariants     — patrón: code, name, description, category,
--                                  enforcement_mechanism, verification_query,
--                                  violation_severity, is_active, created_at.
--   SQL Agent jobs existentes   — patrón V419/V441. sp_add_job + sp_add_jobstep
--                                  + sp_add_jobschedule + sp_add_jobserver.
--
-- OBJETOS CREADOS:
--   1. ai.gdpr_purge_proposals                 — tabla HITL proposals
--   2. ai.v_gdpr_audit_ledger_old              — audit.audit_ledger > 7 años
--   3. ai.v_gdpr_staff_inactive                — staff inactivos > 5 años
--   4. ai.v_gdpr_customer_claims_resolved      — claims resueltos > 3 años
--   5. ai.sp_scan_gdpr_purge                   — genera proposals idempotente
--   6. ai.sp_apply_gdpr_purge                  — HITL apply (solo approved)
--   7. SQL Agent Job PaverBD_AI_GDPR_Scanner    — mensual día 1 04:00
--   8. INV-GDPR-OVERDUE                         — proposals >90d sin review
--   9. INV-GDPR-PURGE-OK (17c)                  — purges aplicadas auditadas
--  10. migration_history v='445'
--
-- DECISIONES FORENSES:
--   A. Las 3 vistas detectoras usan WITH SCHEMABINDING donde la consulta no
--      cruza tablas no vinculables. Para audit.audit_ledger → vista sin
--      SCHEMABINDING (evitar circular con sus propios triggers de audit).
--   B. staff detector usa is_active=0 (no last_login — columna inexistente)
--      + modified_at como proxy de última actividad + is_anonymized=0.
--   C. rrhh.empleados PK es bigint → row_id CAST(uuid AS varchar(200)).
--   D. sp_scan_gdpr_purge es idempotente: MERGE ON (schema_name+table_name
--      +action+row_id) — no duplica proposals pending para misma fila.
--   E. sp_apply_gdpr_purge: anonymize = NULL PII fields + is_anonymized=1.
--      hard_delete = DELETE físico. soft_delete = deleted_at = SYSUTCDATETIME().
--      Todas las acciones registran en audit.audit_ledger.
--   F. Vistas detector: datos dev (2 audit rows, 0 claims >3yr, 0 staff >5yr
--      inactivo realmente). Las vistas retornarán 0 proposals en dev —
--      correcto: BD perfecta refleja realidad sin ficción.
--   G. Job mensual: día 1 de cada mes 04:00 UTC. Patrón sp_add_schedule con
--      freq_type=16 (mensual), freq_interval=1 (día 1).
--
-- IDEMPOTENTE. TRY/CATCH por paso. @errcount + @log. ROLLBACK parcial por paso.
-- CABECERA: SET NOCOUNT/XACT_ABORT/QUOTED_IDENTIFIER/ANSI_NULLS/ANSI_PADDING/
--           ANSI_WARNINGS/CONCAT_NULL_YIELDS_NULL/ARITHABORT ON.
-- ROLLBACK:
--   DELETE FROM migration_history WHERE version = '445';
--   DELETE FROM dbo.business_invariants WHERE code IN ('INV-GDPR-OVERDUE','INV-GDPR-PURGE-OK');
--   DROP PROC  IF EXISTS ai.sp_apply_gdpr_purge;
--   DROP PROC  IF EXISTS ai.sp_scan_gdpr_purge;
--   DROP VIEW  IF EXISTS ai.v_gdpr_customer_claims_resolved;
--   DROP VIEW  IF EXISTS ai.v_gdpr_staff_inactive;
--   DROP VIEW  IF EXISTS ai.v_gdpr_audit_ledger_old;
--   DROP TABLE IF EXISTS ai.gdpr_purge_proposals;
--   (+ msdb job PaverBD_AI_GDPR_Scanner via sp_delete_job)
-- =============================================================================

SET NOCOUNT ON;
-- NOTA: XACT_ABORT OFF a nivel script para que TRY/CATCH por paso funcione.
-- Se activa ON dentro de transacciones explícitas (procs internos).
SET XACT_ABORT OFF;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET ARITHABORT ON;

USE PaverBD;

DECLARE @start    DATETIME2     = SYSUTCDATETIME();
DECLARE @errcount INT           = 0;
DECLARE @log      NVARCHAR(MAX) = N'';
DECLARE @rows     INT           = 0;

PRINT N'════════════════════════════════════════════════════════════════';
PRINT N'V445 START ' + CONVERT(VARCHAR(30), @start, 121);
PRINT N'Objetivo: GDPR Purge Worker HITL — proposals + scan + apply + job';
PRINT N'════════════════════════════════════════════════════════════════';

-- =============================================================================
-- PASO 1: CREATE TABLE ai.gdpr_purge_proposals
-- =============================================================================
PRINT N'';
PRINT N'── PASO 1: ai.gdpr_purge_proposals ─────────────────────────────';
BEGIN TRY
    IF OBJECT_ID('ai.gdpr_purge_proposals', 'U') IS NULL
    BEGIN
        CREATE TABLE ai.gdpr_purge_proposals (
            id                  UNIQUEIDENTIFIER    NOT NULL
                                CONSTRAINT PK_ai_gdpr_purge_proposals PRIMARY KEY
                                DEFAULT NEWSEQUENTIALID(),
            schema_name         NVARCHAR(128)       NOT NULL,
            table_name          NVARCHAR(128)       NOT NULL,
            action              VARCHAR(30)         NOT NULL
                                CONSTRAINT CK_gdpr_pp_action CHECK (action IN ('anonymize','soft_delete','hard_delete')),
            row_id              VARCHAR(200)        NOT NULL,
            retention_policy    NVARCHAR(200)       NULL,
            days_overdue        INT                 NOT NULL
                                CONSTRAINT DF_gdpr_pp_days_overdue DEFAULT 0,
            sample_data_json    NVARCHAR(2000)      NULL,
            approval_status     VARCHAR(20)         NOT NULL
                                CONSTRAINT DF_gdpr_pp_status DEFAULT 'pending'
                                CONSTRAINT CK_gdpr_pp_status CHECK (approval_status IN ('pending','approved','rejected','applied','expired')),
            proposed_at         DATETIME2           NOT NULL
                                CONSTRAINT DF_gdpr_pp_proposed_at DEFAULT SYSUTCDATETIME(),
            approved_by         UNIQUEIDENTIFIER    NULL
                                CONSTRAINT FK_gdpr_pp_approved_by FOREIGN KEY
                                REFERENCES box00_adn.staff (id),
            approved_at         DATETIME2           NULL,
            applied_at          DATETIME2           NULL,
            company_id          UNIQUEIDENTIFIER    NOT NULL,

            -- UQ para idempotencia del scanner: una sola proposal activa por fila+acción
            CONSTRAINT UQ_gdpr_pp_row_action UNIQUE (schema_name, table_name, row_id, action),

            -- Índice operativo: Director Dashboard filtra por status + urgencia
            INDEX IX_gdpr_pp_status_days (approval_status, days_overdue DESC)
        );
        PRINT N'  [OK] ai.gdpr_purge_proposals CREADA';
    END
    ELSE
        PRINT N'  [~]  ai.gdpr_purge_proposals ya existía (skip)';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'PASO1 gdpr_purge_proposals: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] PASO1: ' + ERROR_MESSAGE();
END CATCH;

-- =============================================================================
-- PASO 2: VISTA ai.v_gdpr_audit_ledger_old
-- audit.audit_ledger rows con timestamp > 7 años (2555 días)
-- Retención legal audit: RET-AUDIT-SYS = 120 meses (10 años), pero GDPR art.5
-- data minimization: audit PII rows > 7 años = candidatos anonymize.
-- NO SCHEMABINDING: audit_ledger tiene triggers propios que referencian otras tablas.
-- =============================================================================
PRINT N'';
PRINT N'── PASO 2: ai.v_gdpr_audit_ledger_old ──────────────────────────';
BEGIN TRY
    IF OBJECT_ID('ai.v_gdpr_audit_ledger_old', 'V') IS NOT NULL
        DROP VIEW ai.v_gdpr_audit_ledger_old;
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'PASO2 DROP view: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] PASO2 DROP: ' + ERROR_MESSAGE();
END CATCH;

BEGIN TRY
    EXEC(N'
CREATE VIEW ai.v_gdpr_audit_ledger_old
AS
-- Detector GDPR Art.5: entradas audit.audit_ledger con PII potencial
-- que superan 7 años. Action = anonymize (nullificar changed_by + details PII).
-- Retención real es 10 años (RET-AUDIT-SYS), pero GDPR minimiza PII desde año 7.
SELECT
    al.id                                                   AS row_uuid,
    CAST(al.id AS VARCHAR(200))                             AS row_id_varchar,
    al.entity_type,
    al.entity_id,
    al.action,
    al.changed_by,
    al.timestamp,
    al.company_id,
    DATEDIFF(DAY, al.timestamp, SYSUTCDATETIME())           AS age_days,
    DATEDIFF(DAY, al.timestamp, SYSUTCDATETIME()) - 2555    AS days_overdue,
    N''RET-AUDIT-SYS''                                      AS retention_policy_code,
    N''{"audit_id":"'' + CAST(al.id AS NVARCHAR(50))
    + N''","entity_type":"'' + ISNULL(al.entity_type, N''?'')
    + N''"}''                                                 AS sample_preview
FROM audit.audit_ledger al
WHERE DATEDIFF(DAY, al.timestamp, SYSUTCDATETIME()) > 2555  -- > 7 años
  AND al.changed_by IS NOT NULL                             -- solo rows con PII real
;
');
    PRINT N'  [OK] ai.v_gdpr_audit_ledger_old CREADA';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'PASO2 CREATE view: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] PASO2 CREATE: ' + ERROR_MESSAGE();
END CATCH;

-- =============================================================================
-- PASO 3: VISTA ai.v_gdpr_staff_inactive
-- box00_adn.staff inactivos (is_active=0) con modified_at > 5 años
-- y no anonimizados aún. Política RET-PERSONAL: 120m laborales → acción anonymize.
-- Proxy 5 años (1825 días) = control intermedio antes del hard limit de 10 años.
-- WITH SCHEMABINDING: posible porque solo referencia box00_adn.staff.
-- =============================================================================
PRINT N'';
PRINT N'── PASO 3: ai.v_gdpr_staff_inactive ────────────────────────────';
BEGIN TRY
    IF OBJECT_ID('ai.v_gdpr_staff_inactive', 'V') IS NOT NULL
        DROP VIEW ai.v_gdpr_staff_inactive;
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'PASO3 DROP view: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] PASO3 DROP: ' + ERROR_MESSAGE();
END CATCH;

BEGIN TRY
    EXEC(N'
CREATE VIEW ai.v_gdpr_staff_inactive
WITH SCHEMABINDING
AS
-- Detector GDPR Art.17 (right to be forgotten) + Art.5 (data minimization):
-- Empleados inactivos cuya última modificación supera 5 años y no fueron
-- anonimizados. Action = anonymize: nullificar first_name, last_name, email,
-- password_hash, badge_rfid, qr_token + set is_anonymized=1.
SELECT
    s.id                                                    AS row_uuid,
    CAST(s.id AS VARCHAR(200))                              AS row_id_varchar,
    s.employee_code,
    s.first_name,
    s.last_name,
    s.email,
    s.hire_date,
    s.is_active,
    s.is_anonymized,
    s.modified_at,
    s.company_id,
    DATEDIFF(DAY, s.modified_at, SYSUTCDATETIME())          AS days_since_modified,
    DATEDIFF(DAY, s.modified_at, SYSUTCDATETIME()) - 1825   AS days_overdue,
    N''RET-PERSONAL''                                       AS retention_policy_code
FROM box00_adn.staff s
WHERE s.is_active     = 0
  AND s.is_anonymized = 0
  AND DATEDIFF(DAY, s.modified_at, SYSUTCDATETIME()) > 1825  -- > 5 años
;
');
    PRINT N'  [OK] ai.v_gdpr_staff_inactive CREADA';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'PASO3 CREATE view: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] PASO3 CREATE: ' + ERROR_MESSAGE();
END CATCH;

-- =============================================================================
-- PASO 4: VISTA ai.v_gdpr_customer_claims_resolved
-- quality.customer_claims cerrados > 3 años. Acción = anonymize description.
-- Política RET-QUALITY: 180m IATF → archive. Pero GDPR Art.5 minimiza PII
-- (description puede contener datos personales cliente) desde año 3.
-- WITH SCHEMABINDING: solo referencia quality.customer_claims.
-- =============================================================================
PRINT N'';
PRINT N'── PASO 4: ai.v_gdpr_customer_claims_resolved ───────────────────';
BEGIN TRY
    IF OBJECT_ID('ai.v_gdpr_customer_claims_resolved', 'V') IS NOT NULL
        DROP VIEW ai.v_gdpr_customer_claims_resolved;
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'PASO4 DROP view: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] PASO4 DROP: ' + ERROR_MESSAGE();
END CATCH;

BEGIN TRY
    EXEC(N'
CREATE VIEW ai.v_gdpr_customer_claims_resolved
WITH SCHEMABINDING
AS
-- Detector GDPR Art.5: reclamaciones cerradas cuya descripción libre puede
-- contener datos personales del cliente y superan 3 años desde cierre.
-- Action = anonymize: truncar description a ''[ANONIMIZADO GDPR Art.5]''.
SELECT
    cc.id                                                   AS row_uuid,
    CAST(cc.id AS VARCHAR(200))                             AS row_id_varchar,
    cc.claim_number,
    cc.status,
    cc.closed_at,
    cc.company_id,
    DATEDIFF(DAY, cc.closed_at, SYSUTCDATETIME())           AS days_since_closed,
    DATEDIFF(DAY, cc.closed_at, SYSUTCDATETIME()) - 1095    AS days_overdue,
    N''RET-QUALITY''                                        AS retention_policy_code
FROM quality.customer_claims cc
WHERE cc.status    = ''closed''
  AND cc.closed_at IS NOT NULL
  AND DATEDIFF(DAY, cc.closed_at, SYSUTCDATETIME()) > 1095  -- > 3 años
;
');
    PRINT N'  [OK] ai.v_gdpr_customer_claims_resolved CREADA';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'PASO4 CREATE view: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] PASO4 CREATE: ' + ERROR_MESSAGE();
END CATCH;

-- =============================================================================
-- PASO 5: PROC ai.sp_scan_gdpr_purge
-- Recorre las 3 vistas detector e inserta proposals idempotente.
-- Idempotencia: MERGE ON (schema_name, table_name, row_id, action).
-- Si la proposal existe en estado 'applied' o 'rejected', NO regenera.
-- Si existe 'pending' o 'approved', actualiza days_overdue y sample_data_json.
-- =============================================================================
PRINT N'';
PRINT N'── PASO 5: ai.sp_scan_gdpr_purge ───────────────────────────────';
BEGIN TRY
    IF OBJECT_ID('ai.sp_scan_gdpr_purge', 'P') IS NOT NULL
        DROP PROCEDURE ai.sp_scan_gdpr_purge;
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'PASO5 DROP proc: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] PASO5 DROP: ' + ERROR_MESSAGE();
END CATCH;

BEGIN TRY
    EXEC(N'
CREATE PROCEDURE ai.sp_scan_gdpr_purge
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET QUOTED_IDENTIFIER ON;
    SET ANSI_NULLS ON;
    SET ANSI_WARNINGS ON;
    SET CONCAT_NULL_YIELDS_NULL ON;
    SET ARITHABORT ON;

    -- -----------------------------------------------------------------------
    -- Declaraciones
    -- -----------------------------------------------------------------------
    DECLARE @default_company_id UNIQUEIDENTIFIER;
    DECLARE @inserted_total     INT = 0;
    DECLARE @updated_total      INT = 0;
    DECLARE @scan_ts            DATETIME2 = SYSUTCDATETIME();

    -- Company por defecto Páver (primera empresa activa del sistema)
    SELECT TOP 1 @default_company_id = id
    FROM box00_adn.companies
    WHERE is_active = 1
    ORDER BY created_at ASC;

    PRINT N''  GDPR Scan START '' + CONVERT(VARCHAR(30), @scan_ts, 121);
    PRINT N''  company_id default: '' + ISNULL(CAST(@default_company_id AS VARCHAR(50)), ''NULL'');

    -- -----------------------------------------------------------------------
    -- SCAN 1: audit.audit_ledger rows > 7 años → anonymize
    -- -----------------------------------------------------------------------
    MERGE ai.gdpr_purge_proposals AS tgt
    USING (
        SELECT
            N''audit''                                               AS schema_name,
            N''audit_ledger''                                        AS table_name,
            ''anonymize''                                            AS action,
            v.row_id_varchar                                        AS row_id,
            N''RET-AUDIT-SYS: audit PII > 7 años (GDPR Art.5)''    AS retention_policy,
            v.days_overdue                                          AS days_overdue,
            (N''{"audit_id":"'' + v.row_id_varchar
             + N''","entity_type":"'' + ISNULL(v.entity_type, N''?'')
             + N''","age_days":'' + CAST(v.age_days AS NVARCHAR(10))
             + N''}'')                                              AS sample_data_json,
            ISNULL(v.company_id, @default_company_id)               AS company_id
        FROM ai.v_gdpr_audit_ledger_old v
        WHERE v.days_overdue > 0
    ) AS src
    ON  tgt.schema_name = src.schema_name
    AND tgt.table_name  = src.table_name
    AND tgt.row_id      = src.row_id
    AND tgt.action      = src.action
    -- No regenerar proposals ya cerradas
    WHEN NOT MATCHED BY TARGET THEN
        INSERT (schema_name, table_name, action, row_id, retention_policy,
                days_overdue, sample_data_json, approval_status, company_id)
        VALUES (src.schema_name, src.table_name, src.action, src.row_id,
                src.retention_policy, src.days_overdue, src.sample_data_json,
                ''pending'', src.company_id)
    WHEN MATCHED AND tgt.approval_status IN (''pending'', ''approved'') THEN
        UPDATE SET
            tgt.days_overdue     = src.days_overdue,
            tgt.sample_data_json = src.sample_data_json;

    SET @inserted_total += @@ROWCOUNT;

    -- -----------------------------------------------------------------------
    -- SCAN 2: box00_adn.staff inactivos > 5 años → anonymize
    -- -----------------------------------------------------------------------
    MERGE ai.gdpr_purge_proposals AS tgt
    USING (
        SELECT
            N''box00_adn''                                           AS schema_name,
            N''staff''                                               AS table_name,
            ''anonymize''                                            AS action,
            v.row_id_varchar                                        AS row_id,
            N''RET-PERSONAL: staff inactivo > 5 años (GDPR Art.17)'' AS retention_policy,
            v.days_overdue                                          AS days_overdue,
            (N''{"staff_id":"'' + v.row_id_varchar
             + N''","employee_code":"'' + ISNULL(v.employee_code, N''?'')
             + N''","days_since_modified":'' + CAST(v.days_since_modified AS NVARCHAR(10))
             + N''}'')                                              AS sample_data_json,
            ISNULL(v.company_id, @default_company_id)               AS company_id
        FROM ai.v_gdpr_staff_inactive v
        WHERE v.days_overdue > 0
    ) AS src
    ON  tgt.schema_name = src.schema_name
    AND tgt.table_name  = src.table_name
    AND tgt.row_id      = src.row_id
    AND tgt.action      = src.action
    WHEN NOT MATCHED BY TARGET THEN
        INSERT (schema_name, table_name, action, row_id, retention_policy,
                days_overdue, sample_data_json, approval_status, company_id)
        VALUES (src.schema_name, src.table_name, src.action, src.row_id,
                src.retention_policy, src.days_overdue, src.sample_data_json,
                ''pending'', src.company_id)
    WHEN MATCHED AND tgt.approval_status IN (''pending'', ''approved'') THEN
        UPDATE SET
            tgt.days_overdue     = src.days_overdue,
            tgt.sample_data_json = src.sample_data_json;

    SET @inserted_total += @@ROWCOUNT;

    -- -----------------------------------------------------------------------
    -- SCAN 3: quality.customer_claims cerrados > 3 años → anonymize
    -- -----------------------------------------------------------------------
    MERGE ai.gdpr_purge_proposals AS tgt
    USING (
        SELECT
            N''quality''                                                       AS schema_name,
            N''customer_claims''                                                AS table_name,
            ''anonymize''                                                       AS action,
            v.row_id_varchar                                                   AS row_id,
            N''RET-QUALITY: reclamación cerrada > 3 años (GDPR Art.5)''       AS retention_policy,
            v.days_overdue                                                     AS days_overdue,
            (N''{"claim_id":"'' + v.row_id_varchar
             + N''","claim_number":"'' + ISNULL(v.claim_number, N''?'')
             + N''","days_since_closed":'' + CAST(v.days_since_closed AS NVARCHAR(10))
             + N''}'')                                                         AS sample_data_json,
            ISNULL(v.company_id, @default_company_id)                          AS company_id
        FROM ai.v_gdpr_customer_claims_resolved v
        WHERE v.days_overdue > 0
    ) AS src
    ON  tgt.schema_name = src.schema_name
    AND tgt.table_name  = src.table_name
    AND tgt.row_id      = src.row_id
    AND tgt.action      = src.action
    WHEN NOT MATCHED BY TARGET THEN
        INSERT (schema_name, table_name, action, row_id, retention_policy,
                days_overdue, sample_data_json, approval_status, company_id)
        VALUES (src.schema_name, src.table_name, src.action, src.row_id,
                src.retention_policy, src.days_overdue, src.sample_data_json,
                ''pending'', src.company_id)
    WHEN MATCHED AND tgt.approval_status IN (''pending'', ''approved'') THEN
        UPDATE SET
            tgt.days_overdue     = src.days_overdue,
            tgt.sample_data_json = src.sample_data_json;

    SET @inserted_total += @@ROWCOUNT;

    PRINT N''  GDPR Scan FIN. Rows afectados (inserted+updated): '' + CAST(@inserted_total AS NVARCHAR(10));
    PRINT N''  GDPR Scan completado en ''
        + CAST(DATEDIFF(MILLISECOND, @scan_ts, SYSUTCDATETIME()) AS NVARCHAR(10)) + N''ms'';
END;
');
    PRINT N'  [OK] ai.sp_scan_gdpr_purge CREADA';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'PASO5 CREATE proc: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] PASO5 CREATE: ' + ERROR_MESSAGE();
END CATCH;

-- =============================================================================
-- PASO 6: PROC ai.sp_apply_gdpr_purge(@proposal_id, @approved_by)
-- HITL: solo ejecuta si approval_status = 'approved'.
-- Acciones:
--   anonymize     → NULL PII + set is_anonymized=1 (staff) / truncar text (claims/audit)
--   soft_delete   → deleted_at = SYSUTCDATETIME() (para tablas que lo soporten)
--   hard_delete   → DELETE físico
-- Tras apply: status='applied', applied_at=now + registro en audit.audit_ledger.
-- =============================================================================
PRINT N'';
PRINT N'── PASO 6: ai.sp_apply_gdpr_purge ──────────────────────────────';
BEGIN TRY
    IF OBJECT_ID('ai.sp_apply_gdpr_purge', 'P') IS NOT NULL
        DROP PROCEDURE ai.sp_apply_gdpr_purge;
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'PASO6 DROP proc: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] PASO6 DROP: ' + ERROR_MESSAGE();
END CATCH;

BEGIN TRY
    EXEC(N'
CREATE PROCEDURE ai.sp_apply_gdpr_purge
    @proposal_id    UNIQUEIDENTIFIER,
    @approved_by    UNIQUEIDENTIFIER
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET QUOTED_IDENTIFIER ON;
    SET ANSI_NULLS ON;
    SET ANSI_WARNINGS ON;
    SET CONCAT_NULL_YIELDS_NULL ON;
    SET ARITHABORT ON;

    -- -----------------------------------------------------------------------
    -- Variables
    -- -----------------------------------------------------------------------
    DECLARE @schema_name        NVARCHAR(128);
    DECLARE @table_name         NVARCHAR(128);
    DECLARE @action             VARCHAR(30);
    DECLARE @row_id             VARCHAR(200);
    DECLARE @approval_status    VARCHAR(20);
    DECLARE @retention_policy   NVARCHAR(200);
    DECLARE @apply_ts           DATETIME2 = SYSUTCDATETIME();
    DECLARE @audit_id           UNIQUEIDENTIFIER = NEWID();
    DECLARE @sql                NVARCHAR(MAX);
    DECLARE @rows_affected      INT = 0;

    -- -----------------------------------------------------------------------
    -- Validar que la proposal existe y está aprobada
    -- -----------------------------------------------------------------------
    SELECT
        @schema_name     = schema_name,
        @table_name      = table_name,
        @action          = action,
        @row_id          = row_id,
        @approval_status = approval_status,
        @retention_policy = retention_policy
    FROM ai.gdpr_purge_proposals
    WHERE id = @proposal_id;

    IF @schema_name IS NULL
    BEGIN
        RAISERROR(N''GDPR Apply: proposal_id no encontrada.'', 16, 1);
        RETURN;
    END

    IF @approval_status <> ''approved''
    BEGIN
        RAISERROR(N''GDPR Apply: proposal no está en estado approved. HITL requerido. Estado actual: %s.'',
                  16, 1, @approval_status);
        RETURN;
    END

    -- Marcar approved_by si aún NULL (retrocompatibilidad)
    UPDATE ai.gdpr_purge_proposals
    SET approved_by = ISNULL(approved_by, @approved_by),
        approved_at = ISNULL(approved_at, @apply_ts)
    WHERE id = @proposal_id;

    -- -----------------------------------------------------------------------
    -- Ejecutar acción según schema/tabla
    -- -----------------------------------------------------------------------
    BEGIN TRANSACTION;

    BEGIN TRY

        -- -------------------------------------------------------------------
        -- Acción sobre box00_adn.staff
        -- -------------------------------------------------------------------
        IF @schema_name = N''box00_adn'' AND @table_name = N''staff''
        BEGIN
            IF @action = ''anonymize''
            BEGIN
                UPDATE box00_adn.staff
                SET
                    first_name      = N''[ANONIMIZADO]'',
                    last_name       = N''[ANONIMIZADO]'',
                    email           = NULL,
                    password_hash   = NULL,
                    badge_rfid      = NULL,
                    qr_token        = NULL,
                    is_anonymized   = 1,
                    anonymized_at   = @apply_ts,
                    anonymized_by   = @approved_by,
                    modified_at     = @apply_ts,
                    modified_by     = @approved_by
                WHERE id = CAST(@row_id AS UNIQUEIDENTIFIER);
                SET @rows_affected = @@ROWCOUNT;
            END
            ELSE IF @action = ''soft_delete''
            BEGIN
                UPDATE box00_adn.staff
                SET is_active = 0,
                    modified_at = @apply_ts,
                    modified_by = @approved_by
                WHERE id = CAST(@row_id AS UNIQUEIDENTIFIER);
                SET @rows_affected = @@ROWCOUNT;
            END
            ELSE IF @action = ''hard_delete''
            BEGIN
                DELETE FROM box00_adn.staff
                WHERE id = CAST(@row_id AS UNIQUEIDENTIFIER);
                SET @rows_affected = @@ROWCOUNT;
            END
        END

        -- -------------------------------------------------------------------
        -- Acción sobre quality.customer_claims
        -- -------------------------------------------------------------------
        ELSE IF @schema_name = N''quality'' AND @table_name = N''customer_claims''
        BEGIN
            IF @action = ''anonymize''
            BEGIN
                UPDATE quality.customer_claims
                SET
                    description       = N''[ANONIMIZADO GDPR Art.5]'',
                    root_cause        = CASE WHEN root_cause IS NOT NULL
                                            THEN N''[ANONIMIZADO GDPR Art.5]''
                                            ELSE NULL END,
                    corrective_action = CASE WHEN corrective_action IS NOT NULL
                                            THEN N''[ANONIMIZADO GDPR Art.5]''
                                            ELSE NULL END,
                    modified_at       = @apply_ts,
                    modified_by       = CAST(@approved_by AS NVARCHAR(256))
                WHERE id = CAST(@row_id AS UNIQUEIDENTIFIER);
                SET @rows_affected = @@ROWCOUNT;
            END
            ELSE IF @action = ''soft_delete''
            BEGIN
                UPDATE quality.customer_claims
                SET is_active   = 0,
                    modified_at = @apply_ts,
                    modified_by = CAST(@approved_by AS NVARCHAR(256))
                WHERE id = CAST(@row_id AS UNIQUEIDENTIFIER);
                SET @rows_affected = @@ROWCOUNT;
            END
            ELSE IF @action = ''hard_delete''
            BEGIN
                DELETE FROM quality.customer_claims
                WHERE id = CAST(@row_id AS UNIQUEIDENTIFIER);
                SET @rows_affected = @@ROWCOUNT;
            END
        END

        -- -------------------------------------------------------------------
        -- Acción sobre audit.audit_ledger
        -- -------------------------------------------------------------------
        ELSE IF @schema_name = N''audit'' AND @table_name = N''audit_ledger''
        BEGIN
            IF @action = ''anonymize''
            BEGIN
                UPDATE audit.audit_ledger
                SET
                    changed_by  = NULL,
                    details     = N''[ANONIMIZADO GDPR Art.5 - '' + CONVERT(VARCHAR(10), @apply_ts, 23) + N'']'',
                    modified_at = @apply_ts,
                    modified_by = CAST(@approved_by AS NVARCHAR(256))
                WHERE id = CAST(@row_id AS UNIQUEIDENTIFIER);
                SET @rows_affected = @@ROWCOUNT;
            END
            ELSE IF @action = ''hard_delete''
            BEGIN
                DELETE FROM audit.audit_ledger
                WHERE id = CAST(@row_id AS UNIQUEIDENTIFIER);
                SET @rows_affected = @@ROWCOUNT;
            END
        END

        -- -------------------------------------------------------------------
        -- Tabla no gestionada explícitamente
        -- -------------------------------------------------------------------
        ELSE
        BEGIN
            ROLLBACK TRANSACTION;
            DECLARE @no_handler_msg NVARCHAR(400) =
                N''GDPR Apply: tabla '' + @schema_name + N''.'' + @table_name
                + N'' no tiene handler implementado. Añadir case en sp_apply_gdpr_purge.'';
            RAISERROR(@no_handler_msg, 16, 1);
            RETURN;
        END

        -- -------------------------------------------------------------------
        -- Marcar proposal como aplicada
        -- -------------------------------------------------------------------
        UPDATE ai.gdpr_purge_proposals
        SET approval_status = ''applied'',
            applied_at      = @apply_ts
        WHERE id = @proposal_id;

        -- -------------------------------------------------------------------
        -- Registrar en audit.audit_ledger (trail GDPR apply)
        -- -------------------------------------------------------------------
        INSERT INTO audit.audit_ledger
            (id, entity_type, entity_id, action, changed_by, timestamp, details, company_id, is_active, created_at)
        SELECT
            @audit_id,
            N''GDPR_PURGE'',
            @proposal_id,
            N''GDPR_'' + UPPER(@action),
            @approved_by,
            @apply_ts,
            (N''{"schema":"'' + @schema_name
             + N''","table":"'' + @table_name
             + N''","row_id":"'' + @row_id
             + N''","action":"'' + @action
             + N''","rows_affected":'' + CAST(@rows_affected AS NVARCHAR(10))
             + N'',"policy":"'' + ISNULL(@retention_policy, N''?'')
             + N''"}''
            ),
            p.company_id,
            1,
            @apply_ts
        FROM ai.gdpr_purge_proposals p
        WHERE p.id = @proposal_id;

        COMMIT TRANSACTION;

        PRINT N''  GDPR Apply OK: '' + CAST(@proposal_id AS VARCHAR(50))
            + N'' / '' + @schema_name + N''.'' + @table_name
            + N'' / '' + @action
            + N'' / rows_affected='' + CAST(@rows_affected AS NVARCHAR(5));

    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        DECLARE @err NVARCHAR(2000) = ERROR_MESSAGE();
        UPDATE ai.gdpr_purge_proposals
        SET approval_status = ''pending''   -- restaurar si falla apply
        WHERE id = @proposal_id
          AND approval_status = ''approved'';
        DECLARE @fail_msg NVARCHAR(2200) = N''GDPR Apply FAILED: '' + ISNULL(@err, N''unknown'');
        RAISERROR(@fail_msg, 16, 1);
    END CATCH;
END;
');
    PRINT N'  [OK] ai.sp_apply_gdpr_purge CREADA';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'PASO6 CREATE proc: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] PASO6 CREATE: ' + ERROR_MESSAGE();
END CATCH;

-- =============================================================================
-- PASO 7: SQL Agent Job PaverBD_AI_GDPR_Scanner
-- Mensual: día 1 de cada mes a las 04:00 UTC.
-- freq_type=16 (mensual), freq_interval=1 (día 1), freq_subday_type=1 (una vez).
-- =============================================================================
PRINT N'';
PRINT N'── PASO 7: SQL Agent Job PaverBD_AI_GDPR_Scanner ────────────────';
BEGIN TRY
    -- Borrar job si existe (idempotente)
    IF EXISTS (SELECT 1 FROM msdb.dbo.sysjobs WHERE name = N'PaverBD_AI_GDPR_Scanner')
    BEGIN
        EXEC msdb.dbo.sp_delete_job
            @job_name = N'PaverBD_AI_GDPR_Scanner',
            @delete_unused_schedule = 1;
        PRINT N'  [~]  Job existente eliminado (re-create idempotente)';
    END

    -- Crear job
    DECLARE @job_id UNIQUEIDENTIFIER;
    EXEC msdb.dbo.sp_add_job
        @job_name        = N'PaverBD_AI_GDPR_Scanner',
        @enabled         = 1,
        @description     = N'[V445] GDPR Purge Worker — escanea tablas PII y genera proposals HITL en ai.gdpr_purge_proposals. Mensual día 1 04:00 UTC. Sin auto-delete: requiere aprobación Director (HITL).',
        @category_name   = N'[Uncategorized (Local)]',
        @owner_login_name = N'sa',
        @job_id          = @job_id OUTPUT;

    -- Paso único: ejecuta sp_scan_gdpr_purge
    EXEC msdb.dbo.sp_add_jobstep
        @job_name         = N'PaverBD_AI_GDPR_Scanner',
        @step_name        = N'Scan GDPR Purge Proposals',
        @step_id          = 1,
        @subsystem        = N'TSQL',
        @database_name    = N'PaverBD',
        @command          = N'
-- Bypass RLS para worker de sistema
EXEC sp_set_session_context @key = N''company_id'',
    @value = (SELECT TOP 1 CAST(id AS SQL_VARIANT) FROM box00_adn.companies WHERE is_active=1 ORDER BY created_at ASC),
    @read_only = 0;
EXEC ai.sp_scan_gdpr_purge;
',
        @on_success_action = 1,  -- Quit with success
        @on_fail_action    = 2;  -- Quit with failure

    -- Schedule: mensual, día 1, 04:00 UTC
    -- freq_type=16 (mensual relativo), freq_interval=1 (día 1),
    -- freq_recurrence_factor=1 (cada 1 mes), freq_subday_type=1 (una vez al día)
    EXEC msdb.dbo.sp_add_jobschedule
        @job_name                = N'PaverBD_AI_GDPR_Scanner',
        @name                    = N'GDPR_Scanner_Monthly_Day1_0400',
        @enabled                 = 1,
        @freq_type               = 16,    -- Mensual
        @freq_interval           = 1,     -- Día 1 del mes
        @freq_subday_type        = 1,     -- Una vez al día
        @freq_subday_interval    = 0,
        @freq_recurrence_factor  = 1,     -- Cada 1 mes (OBLIGATORIO para freq_type=16)
        @active_start_time       = 40000; -- 04:00:00

    EXEC msdb.dbo.sp_add_jobserver
        @job_name   = N'PaverBD_AI_GDPR_Scanner',
        @server_name = N'(local)';

    PRINT N'  [OK] Job PaverBD_AI_GDPR_Scanner CREADO (mensual día 1 04:00)';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'PASO7 Job: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] PASO7 Job: ' + ERROR_MESSAGE();
END CATCH;

-- =============================================================================
-- PASO 8: INVARIANTES
-- INV-GDPR-OVERDUE : proposals pending > 90 días sin review = violation HIGH
-- INV-GDPR-PURGE-APPLIED : purges applied deben tener audit_ledger entry
-- =============================================================================
PRINT N'';
PRINT N'── PASO 8: Invariantes GDPR ─────────────────────────────────────';
BEGIN TRY
    -- INV-GDPR-OVERDUE (16 chars — dentro del varchar(20) limit)
    IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-GDPR-OVERDUE')
    BEGIN
        INSERT INTO dbo.business_invariants
            (id, code, name, description, category, enforcement_mechanism,
             verification_query, violation_severity, is_active, created_at)
        VALUES
        (
            NEWID(),
            'INV-GDPR-OVERDUE',
            'GDPR proposals sin revisar >90 días',
            N'Ninguna proposal en ai.gdpr_purge_proposals debe permanecer en estado '
            + N'''pending'' más de 90 días sin acción del Director. '
            + N'Viola GDPR Art.17 (right to be forgotten) y Art.5 (data minimization). '
            + N'Si el scan mensual detecta candidatos y el Director no actúa en 90 días, '
            + N'es un incumplimiento HIGH del marco LOPDGDD/RGPD.',
            'gdpr',
            N'Scanner mensual + invariante nightly. Director recibe proposals via '
            + N'ai.gdpr_purge_proposals (approval_status=pending). '
            + N'La BD no actúa sola — HITL estricto.',
            N'SELECT COUNT(*) AS violations '
            + N'FROM ai.gdpr_purge_proposals '
            + N'WHERE approval_status = ''pending'' '
            + N'  AND DATEDIFF(DAY, proposed_at, SYSUTCDATETIME()) > 90',
            'high',
            1,
            SYSUTCDATETIME()
        );
        PRINT N'  [OK] INV-GDPR-OVERDUE insertado';
    END
    ELSE
        PRINT N'  [~]  INV-GDPR-OVERDUE ya existía (skip)';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'PASO8 INV-GDPR-OVERDUE: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] PASO8 INV-GDPR-OVERDUE: ' + ERROR_MESSAGE();
END CATCH;

BEGIN TRY
    -- INV-GDPR-PURGE-OK (17 chars — dentro del varchar(20) limit)
    -- Nombre corto: INV-GDPR-PURGE-OK. "OK" = cada applied tiene audit trail.
    IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-GDPR-PURGE-OK')
    BEGIN
        INSERT INTO dbo.business_invariants
            (id, code, name, description, category, enforcement_mechanism,
             verification_query, violation_severity, is_active, created_at)
        VALUES
        (
            NEWID(),
            'INV-GDPR-PURGE-OK',
            'GDPR purges aplicadas auditadas',
            N'Cada row en ai.gdpr_purge_proposals con approval_status=''applied'' '
            + N'debe tener exactamente una entrada correspondiente en audit.audit_ledger '
            + N'con entity_type=''GDPR_PURGE'' y entity_id=proposal.id. '
            + N'Sin trail de auditoría, la purga no es demostrable ante autoridad AEPD.',
            'gdpr',
            N'sp_apply_gdpr_purge inserta en audit.audit_ledger dentro de la misma '
            + N'transacción. ROLLBACK si falla → proposal queda pending.',
            N'SELECT COUNT(*) AS violations '
            + N'FROM ai.gdpr_purge_proposals p '
            + N'WHERE p.approval_status = ''applied'' '
            + N'  AND NOT EXISTS ('
            + N'      SELECT 1 FROM audit.audit_ledger al '
            + N'      WHERE al.entity_type = ''GDPR_PURGE'' '
            + N'        AND al.entity_id   = p.id'
            + N'  )',
            'critical',
            1,
            SYSUTCDATETIME()
        );
        PRINT N'  [OK] INV-GDPR-PURGE-OK insertado';
    END
    ELSE
        PRINT N'  [~]  INV-GDPR-PURGE-OK ya existía (skip)';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'PASO8 INV-GDPR-PURGE-APPLIED: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] PASO8 INV-GDPR-PURGE-APPLIED: ' + ERROR_MESSAGE();
END CATCH;

-- =============================================================================
-- PASO 9: migration_history v='445'
-- =============================================================================
PRINT N'';
PRINT N'── PASO 9: migration_history v=445 ─────────────────────────────';
BEGIN TRY
    IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '445')
    BEGIN
        INSERT INTO dbo.migration_history
            (version, script_name, checksum, applied_by, applied_at, success, created_at)
        VALUES
        (
            '445',
            'V445_ai_gdpr_purge_worker.sql',
            'sha256:pending',
            SUSER_SNAME(),
            SYSUTCDATETIME(),
            1,
            SYSUTCDATETIME()
        );
        PRINT N'  [OK] migration_history v=445 registrada';
    END
    ELSE
        PRINT N'  [~]  migration_history v=445 ya existía (skip)';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'PASO9 migration_history: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] PASO9: ' + ERROR_MESSAGE();
END CATCH;

-- =============================================================================
-- POST-FLIGHT 8 CAPAS
-- =============================================================================
PRINT N'';
PRINT N'── POST-FLIGHT ──────────────────────────────────────────────────';

-- Capa 1: Objetos creados
DECLARE @obj_count INT;
SELECT @obj_count = COUNT(*) FROM sys.objects o
JOIN sys.schemas s ON o.schema_id = s.schema_id
WHERE s.name = 'ai'
  AND o.name IN ('gdpr_purge_proposals','v_gdpr_audit_ledger_old',
                 'v_gdpr_staff_inactive','v_gdpr_customer_claims_resolved',
                 'sp_scan_gdpr_purge','sp_apply_gdpr_purge');
PRINT N'  [1] Objetos ai.* V445: ' + CAST(@obj_count AS VARCHAR(5)) + ' / 6 esperados';

-- Capa 2: Constraints CHECK
DECLARE @ck_count INT;
SELECT @ck_count = COUNT(*) FROM sys.check_constraints
WHERE parent_object_id = OBJECT_ID('ai.gdpr_purge_proposals');
PRINT N'  [2] CHECK constraints en gdpr_purge_proposals: ' + CAST(@ck_count AS VARCHAR(5)) + ' (esperado >=2)';

-- Capa 3: Índice operativo
DECLARE @ix_count INT;
SELECT @ix_count = COUNT(*) FROM sys.indexes
WHERE object_id = OBJECT_ID('ai.gdpr_purge_proposals')
  AND name = 'IX_gdpr_pp_status_days';
PRINT N'  [3] Índice IX_gdpr_pp_status_days: ' + CAST(@ix_count AS VARCHAR(5)) + ' (esperado 1)';

-- Capa 4: Job SQL Agent
DECLARE @job_exists BIT = 0;
IF EXISTS (SELECT 1 FROM msdb.dbo.sysjobs WHERE name = N'PaverBD_AI_GDPR_Scanner')
    SET @job_exists = 1;
PRINT N'  [4] Job PaverBD_AI_GDPR_Scanner exists: ' + CAST(@job_exists AS VARCHAR(5)) + ' (esperado 1)';

-- Capa 5: Invariantes
DECLARE @inv_count INT;
SELECT @inv_count = COUNT(*) FROM dbo.business_invariants
WHERE code IN ('INV-GDPR-OVERDUE','INV-GDPR-PURGE-OK') AND is_active = 1;
PRINT N'  [5] Invariantes GDPR activos: ' + CAST(@inv_count AS VARCHAR(5)) + ' / 2 esperados';

-- Capa 6: Total invariantes en BD (debe ser 128 + 2 = 130)
DECLARE @total_inv INT;
SELECT @total_inv = COUNT(*) FROM dbo.business_invariants WHERE is_active = 1;
PRINT N'  [6] Total invariantes activos en BD: ' + CAST(@total_inv AS VARCHAR(5)) + ' (base 128 + 2 nuevos)';

-- Capa 7: migration_history v=445
DECLARE @mig_ok INT;
SELECT @mig_ok = COUNT(*) FROM dbo.migration_history WHERE version = '445' AND success = 1;
PRINT N'  [7] migration_history v=445 success: ' + CAST(@mig_ok AS VARCHAR(5)) + ' (esperado 1)';

-- Capa 8: Scan de prueba (debe retornar 0 proposals en dev — DB joven)
DECLARE @proposals_before INT;
SELECT @proposals_before = COUNT(*) FROM ai.gdpr_purge_proposals;
EXEC ai.sp_scan_gdpr_purge;
DECLARE @proposals_after INT;
SELECT @proposals_after = COUNT(*) FROM ai.gdpr_purge_proposals;
PRINT N'  [8] Proposals antes scan: ' + CAST(@proposals_before AS VARCHAR(5))
    + N' / después: ' + CAST(@proposals_after AS VARCHAR(5))
    + N' (0 en BD dev = correcto, sin datos históricos reales)';

-- =============================================================================
-- RESUMEN FINAL
-- =============================================================================
PRINT N'';
PRINT N'════════════════════════════════════════════════════════════════';
IF @errcount = 0
BEGIN
    PRINT N'V445 COMPLETADA SIN ERRORES.';
    PRINT N'  Objetos creados : ' + CAST(@obj_count AS VARCHAR(5)) + '/6';
    PRINT N'  Invariantes     : ' + CAST(@inv_count AS VARCHAR(5)) + '/2 nuevos | Total: ' + CAST(@total_inv AS VARCHAR(5));
    PRINT N'  Job GDPR Scanner: mensual día 1 04:00 UTC (HITL — sin auto-delete)';
    PRINT N'  Proposals en dev: ' + CAST(@proposals_after AS VARCHAR(5)) + ' (correcto — BD joven)';
    PRINT N'  Retention policies activas: 14 (compliance.data_retention_policies)';
END
ELSE
BEGIN
    PRINT N'V445 COMPLETADA CON ' + CAST(@errcount AS VARCHAR(5)) + ' ERRORES:';
    PRINT @log;
END
PRINT N'  Duración: ' + CAST(DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()) AS NVARCHAR(10)) + 'ms';
PRINT N'════════════════════════════════════════════════════════════════';
