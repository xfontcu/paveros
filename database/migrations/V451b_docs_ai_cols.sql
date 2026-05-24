-- V451b — Docs cols ai.audit_anomalies + ai.gdpr_purge_proposals + ai.zero_typing_violations
SET NOCOUNT ON; SET XACT_ABORT ON; SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON; SET ANSI_PADDING ON; SET ANSI_WARNINGS ON;
SET CONCAT_NULL_YIELDS_NULL ON; SET ARITHABORT ON;
USE PaverBD;

DECLARE @add INT = 0, @err INT = 0;
DECLARE @docs TABLE (s SYSNAME, t SYSNAME, c SYSNAME, d NVARCHAR(2000));

INSERT @docs VALUES
-- ai.audit_anomalies (12)
('ai','audit_anomalies','id',N'PK uniqueidentifier NEWSEQUENTIALID.'),
('ai','audit_anomalies','audit_event_id',N'BIGINT del audit_ledger.id origen (no FK enforced).'),
('ai','audit_anomalies','anomaly_type',N'login_off_hours/mass_delete/privilege_escalation/high_velocity/suspicious_table/out_of_pattern CHECK.'),
('ai','audit_anomalies','severity',N'low/medium/high/critical CHECK.'),
('ai','audit_anomalies','score',N'DECIMAL 0-100 calculado por scanner (refinable por paverbd-experts:audit).'),
('ai','audit_anomalies','reason',N'Texto razón detección.'),
('ai','audit_anomalies','detected_at',N'UTC detección por scanner.'),
('ai','audit_anomalies','reviewed_by',N'FK staff que revisó (NULL si pending).'),
('ai','audit_anomalies','reviewed_at',N'UTC review.'),
('ai','audit_anomalies','verdict',N'pending/confirmed_threat/false_positive/acknowledged CHECK.'),
('ai','audit_anomalies','context_json',N'JSON con datos contextuales (user_name, table_name, op).'),
('ai','audit_anomalies','company_id',N'FK tenant. RLS filtra.'),

-- ai.gdpr_purge_proposals (13)
('ai','gdpr_purge_proposals','id',N'PK uniqueidentifier NEWSEQUENTIALID.'),
('ai','gdpr_purge_proposals','schema_name',N'Schema de la tabla objetivo purga.'),
('ai','gdpr_purge_proposals','table_name',N'Nombre tabla.'),
('ai','gdpr_purge_proposals','action',N'anonymize/soft_delete/hard_delete CHECK.'),
('ai','gdpr_purge_proposals','row_id',N'PK row a purgar (varchar soporta int/uuid).'),
('ai','gdpr_purge_proposals','retention_policy',N'Política retention que disparó (ej: RET-AUDIT-SYS 7 años).'),
('ai','gdpr_purge_proposals','days_overdue',N'Días sobre el umbral retention.'),
('ai','gdpr_purge_proposals','sample_data_json',N'Preview JSON de los datos antes de purga (Director review).'),
('ai','gdpr_purge_proposals','approval_status',N'pending/approved/rejected/applied/expired CHECK.'),
('ai','gdpr_purge_proposals','proposed_at',N'UTC propuesta del scanner.'),
('ai','gdpr_purge_proposals','approved_by',N'FK staff aprobador (Director).'),
('ai','gdpr_purge_proposals','approved_at',N'UTC aprobación.'),
('ai','gdpr_purge_proposals','applied_at',N'UTC aplicación efectiva.'),
('ai','gdpr_purge_proposals','company_id',N'FK tenant.'),

-- ai.zero_typing_violations (13)
('ai','zero_typing_violations','id',N'PK uniqueidentifier NEWSEQUENTIALID.'),
('ai','zero_typing_violations','schema_name',N'Schema columna violadora.'),
('ai','zero_typing_violations','table_name',N'Tabla columna violadora.'),
('ai','zero_typing_violations','column_name',N'Columna con texto libre (debería ser FK).'),
('ai','zero_typing_violations','candidate_master_table',N'Sugerencia IA del master donde debería FK.'),
('ai','zero_typing_violations','violation_reason',N'Razón violación (nombre semántico status/type/name detected).'),
('ai','zero_typing_violations','sample_violations',N'TOP 5 valores únicos detectados.'),
('ai','zero_typing_violations','distinct_values_count',N'Cardinality distinct values.'),
('ai','zero_typing_violations','rows_affected',N'Rows con valor (impacto operativo).'),
('ai','zero_typing_violations','severity',N'low/medium/high/critical CHECK.'),
('ai','zero_typing_violations','detected_at',N'UTC detección.'),
('ai','zero_typing_violations','status',N'pending/acknowledged/planned_fix/dismissed/fixed CHECK.'),
('ai','zero_typing_violations','company_id',N'FK tenant (NULL para scan global).');

DECLARE @s SYSNAME, @t SYSNAME, @c SYSNAME, @d NVARCHAR(2000);
DECLARE cur CURSOR LOCAL FAST_FORWARD FOR SELECT s,t,c,d FROM @docs;
OPEN cur; FETCH NEXT FROM cur INTO @s, @t, @c, @d;
WHILE @@FETCH_STATUS = 0
BEGIN
    BEGIN TRY
        DECLARE @oid INT = OBJECT_ID(QUOTENAME(@s)+'.'+QUOTENAME(@t));
        IF @oid IS NOT NULL
        BEGIN
            DECLARE @col_id INT = (SELECT column_id FROM sys.columns WHERE object_id=@oid AND name=@c);
            IF @col_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE major_id=@oid AND minor_id=@col_id AND name='MS_Description')
            BEGIN
                EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=@d,
                    @level0type=N'SCHEMA', @level0name=@s,
                    @level1type=N'TABLE', @level1name=@t,
                    @level2type=N'COLUMN', @level2name=@c;
                SET @add += 1;
            END
        END
    END TRY
    BEGIN CATCH SET @err += 1; END CATCH;
    FETCH NEXT FROM cur INTO @s, @t, @c, @d;
END
CLOSE cur; DEALLOCATE cur;

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='451b')
    INSERT INTO dbo.migration_history (version,script_name,checksum,applied_by,applied_at,success,error_message)
    VALUES ('451b','V451b_docs_ai_cols.sql','sha256:pending',SUSER_SNAME(),SYSDATETIME(),CASE WHEN @err=0 THEN 1 ELSE 0 END,NULL);

SELECT 'V451b' AS k, @add AS added, @err AS errors, CASE WHEN @err=0 THEN 'PASS' ELSE 'FAIL' END AS verdict;
GO
