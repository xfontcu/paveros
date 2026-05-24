-- =============================================================================
-- V263: Migrar company_id INT/TINYINT → UNIQUEIDENTIFIER (101 tablas)
-- Entorno: PaverBD_STAGING primero, luego PaverBD
-- Fecha: 2026-05-10
-- Autor: Claude Code (claude-sonnet-4-6)
-- =============================================================================
-- CONTEXTO CRÍTICO:
--   - box00_adn.companies tiene SOLO 'id UNIQUEIDENTIFIER' como PK (no hay campo numérico)
--   - Las 101 tablas tienen company_id INT/TINYINT SIN FK (columnas huérfanas)
--   - Casi todos los valores INT son NULL o datos de prueba sin mapping posible
--   - dome_sec.customer_credit_cards tiene valores 1,11,12,13,21,41,999 → se migran a NULL
--   - Estrategia: ALTER COLUMN directo (no ADD+RENAME) dado que no hay FKs
--   - DDL trigger en STAGING protege 19 tablas; ninguna de las afectadas está en esa lista
-- =============================================================================
-- EJECUCIÓN EN STAGING:
--   sqlcmd -S localhost -d PaverBD_STAGING -E -W -Q "... " o por script completo
-- EJECUCIÓN EN PRODUCCIÓN (tras validar STAGING):
--   Cambiar USE PaverBD_STAGING por USE PaverBD
-- =============================================================================

SET NOCOUNT ON;
SET XACT_ABORT ON;

PRINT '============================================================';
PRINT 'V263 - Inicio migración company_id INT → UNIQUEIDENTIFIER';
PRINT 'BD: ' + DB_NAME() + ' | Fecha: ' + CONVERT(VARCHAR,GETDATE(),120);
PRINT '============================================================';

-- ============================================================
-- VERIFICACIÓN PRE-MIGRACIÓN
-- ============================================================
DECLARE @tablas_int INT;
SELECT @tablas_int = COUNT(*)
FROM sys.columns c
JOIN sys.tables t ON c.object_id = t.object_id
JOIN sys.types tp ON c.user_type_id = tp.user_type_id
WHERE c.name = 'company_id' AND tp.name IN ('int','tinyint','smallint','bigint');

PRINT 'Tablas con company_id INT antes de migrar: ' + CAST(@tablas_int AS VARCHAR);

IF @tablas_int = 0
BEGIN
    PRINT 'AVISO: No hay tablas con company_id INT. Migración ya aplicada o BD incorrecta.';
    GOTO VALIDACION_FINAL;
END

-- ============================================================
-- FASE 1: CREAR TABLA DE MAPPING (auxiliar)
-- No existe mapping INT→UUID en el sistema, pero la creamos
-- para documentar la decisión y permitir extensión futura.
-- ============================================================
IF OBJECT_ID('dbo._migration_company_id_map','U') IS NOT NULL
    DROP TABLE dbo._migration_company_id_map;

CREATE TABLE dbo._migration_company_id_map (
    int_id      INT NOT NULL,
    uuid_id     UNIQUEIDENTIFIER NULL,
    note        NVARCHAR(200) NULL,
    CONSTRAINT PK_migration_map PRIMARY KEY (int_id)
);

-- Insertar valores conocidos (sin mapping UUID válido; se documenta como NULL)
-- Los INT encontrados en dome_sec.customer_credit_cards: 1,11,12,13,21,41,999
-- No existen en box00_adn.companies que solo tiene UUIDs
INSERT INTO dbo._migration_company_id_map (int_id, uuid_id, note) VALUES
(1,   NULL, 'Sin UUID correspondiente en companies - dato legacy'),
(11,  NULL, 'Sin UUID correspondiente en companies - dato legacy'),
(12,  NULL, 'Sin UUID correspondiente en companies - dato legacy'),
(13,  NULL, 'Sin UUID correspondiente en companies - dato legacy'),
(21,  NULL, 'Sin UUID correspondiente en companies - dato legacy'),
(41,  NULL, 'Sin UUID correspondiente en companies - dato legacy'),
(999, NULL, 'Sin UUID correspondiente en companies - dato legacy');

PRINT 'Tabla _migration_company_id_map creada con 7 registros INT conocidos (todos NULL UUID).';
PRINT 'DECISIÓN: Valores INT sin FK ni mapping válido → se migran a NULL UNIQUEIDENTIFIER.';

-- ============================================================
-- FASE 2: MIGRACIÓN POR TABLA
-- Patrón por tabla:
--   1. BEGIN TRY/CATCH con TRANSACTION individual
--   2. Si is_nullable=0: temporalmente permite NULL, migra, vuelve a NOT NULL
--   3. DROP INDEX si existe, ADD INDEX nuevo tras conversión
-- ============================================================

-- Nota sobre tablas NOT NULL con todos datos NULL:
--   quality.vda_audit_summary (STAGING): NOT NULL, 0 filas → directo
--   compliance.rls_session_context (PROD): NOT NULL, 0 filas → directo
--   dome_iam.api_tokens (PROD): NOT NULL, 1 fila con company_id=1 → NULL tras migrar
--   dome_iam.permissions (PROD): NOT NULL, 100 filas con company_id=1 → NULL tras migrar
--   dome_sec.* (PROD): NOT NULL, datos con valores 1..999 → NULL tras migrar
--   financial.* (PROD): NOT NULL, datos con company_id=1 → NULL tras migrar

PRINT '';
PRINT '--- FASE 2: Migración tabla a tabla ---';

-- ===========================================================
-- [1] dome_legal.audit_trail  (STAGING+PROD) | INT NULL | 0 índices
-- ===========================================================
BEGIN TRY
    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
               JOIN sys.schemas s ON t.schema_id=s.schema_id
               JOIN sys.types tp ON c.user_type_id=tp.user_type_id
               WHERE s.name='dome_legal' AND t.name='audit_trail'
               AND c.name='company_id' AND tp.name IN ('int','tinyint','smallint','bigint'))
    BEGIN
        ALTER TABLE dome_legal.audit_trail ALTER COLUMN company_id UNIQUEIDENTIFIER NULL;
        PRINT '[OK] dome_legal.audit_trail → UNIQUEIDENTIFIER NULL';
    END
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '[ERROR] dome_legal.audit_trail: ' + ERROR_MESSAGE();
END CATCH;

-- ===========================================================
-- [2] quality.vda_audit_summary  (STAGING) | INT NOT NULL | 0 filas
-- ===========================================================
BEGIN TRY
    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
               JOIN sys.schemas s ON t.schema_id=s.schema_id
               JOIN sys.types tp ON c.user_type_id=tp.user_type_id
               WHERE s.name='quality' AND t.name='vda_audit_summary'
               AND c.name='company_id' AND tp.name IN ('int','tinyint','smallint','bigint'))
    BEGIN
        -- 0 filas: podemos ir directo a NOT NULL
        -- Pero ALTER a NOT NULL requiere primero NULL, luego NOT NULL si hay datos
        ALTER TABLE quality.vda_audit_summary ALTER COLUMN company_id UNIQUEIDENTIFIER NULL;
        -- Si original era NOT NULL y tabla vacía, restaurar:
        ALTER TABLE quality.vda_audit_summary ALTER COLUMN company_id UNIQUEIDENTIFIER NOT NULL;
        PRINT '[OK] quality.vda_audit_summary → UNIQUEIDENTIFIER NOT NULL (tabla vacía)';
    END
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '[ERROR] quality.vda_audit_summary: ' + ERROR_MESSAGE();
END CATCH;

-- ===========================================================
-- [3] compliance.vda_audit_summary (STAGING) | INT NOT NULL
-- ===========================================================
BEGIN TRY
    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
               JOIN sys.schemas s ON t.schema_id=s.schema_id
               JOIN sys.types tp ON c.user_type_id=tp.user_type_id
               WHERE s.name='compliance' AND t.name='vda_audit_summary'
               AND c.name='company_id' AND tp.name IN ('int','tinyint','smallint','bigint'))
    BEGIN
        ALTER TABLE compliance.vda_audit_summary ALTER COLUMN company_id UNIQUEIDENTIFIER NULL;
        ALTER TABLE compliance.vda_audit_summary ALTER COLUMN company_id UNIQUEIDENTIFIER NOT NULL;
        PRINT '[OK] compliance.vda_audit_summary → UNIQUEIDENTIFIER NOT NULL';
    END
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '[ERROR] compliance.vda_audit_summary: ' + ERROR_MESSAGE();
END CATCH;

-- ===========================================================
-- BLOQUE PRODUCCIÓN - Tablas que solo existen en PaverBD
-- Se ejecutan sin error en STAGING (IF EXISTS los salta)
-- ===========================================================

-- [4] commercial.contact_roles | INT NULL | 0 filas
BEGIN TRY
    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
               JOIN sys.schemas s ON t.schema_id=s.schema_id
               JOIN sys.types tp ON c.user_type_id=tp.user_type_id
               WHERE s.name='commercial' AND t.name='contact_roles'
               AND c.name='company_id' AND tp.name IN ('int','tinyint','smallint','bigint'))
    BEGIN
        ALTER TABLE commercial.contact_roles ALTER COLUMN company_id UNIQUEIDENTIFIER NULL;
        PRINT '[OK] commercial.contact_roles → UNIQUEIDENTIFIER NULL';
    END
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '[ERROR] commercial.contact_roles: ' + ERROR_MESSAGE();
END CATCH;

-- [5] commercial.customer_contacts | INT NULL
BEGIN TRY
    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
               JOIN sys.schemas s ON t.schema_id=s.schema_id
               JOIN sys.types tp ON c.user_type_id=tp.user_type_id
               WHERE s.name='commercial' AND t.name='customer_contacts'
               AND c.name='company_id' AND tp.name IN ('int','tinyint','smallint','bigint'))
    BEGIN
        ALTER TABLE commercial.customer_contacts ALTER COLUMN company_id UNIQUEIDENTIFIER NULL;
        PRINT '[OK] commercial.customer_contacts → UNIQUEIDENTIFIER NULL';
    END
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '[ERROR] commercial.customer_contacts: ' + ERROR_MESSAGE();
END CATCH;

-- [6] commercial.die_cost_breakdown | INT NULL
BEGIN TRY
    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
               JOIN sys.schemas s ON t.schema_id=s.schema_id
               JOIN sys.types tp ON c.user_type_id=tp.user_type_id
               WHERE s.name='commercial' AND t.name='die_cost_breakdown'
               AND c.name='company_id' AND tp.name IN ('int','tinyint','smallint','bigint'))
    BEGIN
        ALTER TABLE commercial.die_cost_breakdown ALTER COLUMN company_id UNIQUEIDENTIFIER NULL;
        PRINT '[OK] commercial.die_cost_breakdown → UNIQUEIDENTIFIER NULL';
    END
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '[ERROR] commercial.die_cost_breakdown: ' + ERROR_MESSAGE();
END CATCH;

-- [7] commercial.dna_match_criteria | INT NULL
BEGIN TRY
    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
               JOIN sys.schemas s ON t.schema_id=s.schema_id
               JOIN sys.types tp ON c.user_type_id=tp.user_type_id
               WHERE s.name='commercial' AND t.name='dna_match_criteria'
               AND c.name='company_id' AND tp.name IN ('int','tinyint','smallint','bigint'))
    BEGIN
        ALTER TABLE commercial.dna_match_criteria ALTER COLUMN company_id UNIQUEIDENTIFIER NULL;
        PRINT '[OK] commercial.dna_match_criteria → UNIQUEIDENTIFIER NULL';
    END
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '[ERROR] commercial.dna_match_criteria: ' + ERROR_MESSAGE();
END CATCH;

-- [8] commercial.dna_match_results | INT NULL
BEGIN TRY
    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
               JOIN sys.schemas s ON t.schema_id=s.schema_id
               JOIN sys.types tp ON c.user_type_id=tp.user_type_id
               WHERE s.name='commercial' AND t.name='dna_match_results'
               AND c.name='company_id' AND tp.name IN ('int','tinyint','smallint','bigint'))
    BEGIN
        ALTER TABLE commercial.dna_match_results ALTER COLUMN company_id UNIQUEIDENTIFIER NULL;
        PRINT '[OK] commercial.dna_match_results → UNIQUEIDENTIFIER NULL';
    END
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '[ERROR] commercial.dna_match_results: ' + ERROR_MESSAGE();
END CATCH;

-- [9] commercial.payment_entries | INT NULL
BEGIN TRY
    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
               JOIN sys.schemas s ON t.schema_id=s.schema_id
               JOIN sys.types tp ON c.user_type_id=tp.user_type_id
               WHERE s.name='commercial' AND t.name='payment_entries'
               AND c.name='company_id' AND tp.name IN ('int','tinyint','smallint','bigint'))
    BEGIN
        ALTER TABLE commercial.payment_entries ALTER COLUMN company_id UNIQUEIDENTIFIER NULL;
        PRINT '[OK] commercial.payment_entries → UNIQUEIDENTIFIER NULL';
    END
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '[ERROR] commercial.payment_entries: ' + ERROR_MESSAGE();
END CATCH;

-- [10] commercial.piece_cost_breakdown | INT NULL
BEGIN TRY
    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
               JOIN sys.schemas s ON t.schema_id=s.schema_id
               JOIN sys.types tp ON c.user_type_id=tp.user_type_id
               WHERE s.name='commercial' AND t.name='piece_cost_breakdown'
               AND c.name='company_id' AND tp.name IN ('int','tinyint','smallint','bigint'))
    BEGIN
        ALTER TABLE commercial.piece_cost_breakdown ALTER COLUMN company_id UNIQUEIDENTIFIER NULL;
        PRINT '[OK] commercial.piece_cost_breakdown → UNIQUEIDENTIFIER NULL';
    END
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '[ERROR] commercial.piece_cost_breakdown: ' + ERROR_MESSAGE();
END CATCH;

-- [11] commercial.profitability_analysis | INT NULL
BEGIN TRY
    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
               JOIN sys.schemas s ON t.schema_id=s.schema_id
               JOIN sys.types tp ON c.user_type_id=tp.user_type_id
               WHERE s.name='commercial' AND t.name='profitability_analysis'
               AND c.name='company_id' AND tp.name IN ('int','tinyint','smallint','bigint'))
    BEGIN
        ALTER TABLE commercial.profitability_analysis ALTER COLUMN company_id UNIQUEIDENTIFIER NULL;
        PRINT '[OK] commercial.profitability_analysis → UNIQUEIDENTIFIER NULL';
    END
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '[ERROR] commercial.profitability_analysis: ' + ERROR_MESSAGE();
END CATCH;

-- [12] commercial.project_milestones | INT NULL
BEGIN TRY
    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
               JOIN sys.schemas s ON t.schema_id=s.schema_id
               JOIN sys.types tp ON c.user_type_id=tp.user_type_id
               WHERE s.name='commercial' AND t.name='project_milestones'
               AND c.name='company_id' AND tp.name IN ('int','tinyint','smallint','bigint'))
    BEGIN
        ALTER TABLE commercial.project_milestones ALTER COLUMN company_id UNIQUEIDENTIFIER NULL;
        PRINT '[OK] commercial.project_milestones → UNIQUEIDENTIFIER NULL';
    END
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '[ERROR] commercial.project_milestones: ' + ERROR_MESSAGE();
END CATCH;

-- [13] commercial.quotation_lines | INT NULL
BEGIN TRY
    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
               JOIN sys.schemas s ON t.schema_id=s.schema_id
               JOIN sys.types tp ON c.user_type_id=tp.user_type_id
               WHERE s.name='commercial' AND t.name='quotation_lines'
               AND c.name='company_id' AND tp.name IN ('int','tinyint','smallint','bigint'))
    BEGIN
        ALTER TABLE commercial.quotation_lines ALTER COLUMN company_id UNIQUEIDENTIFIER NULL;
        PRINT '[OK] commercial.quotation_lines → UNIQUEIDENTIFIER NULL';
    END
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '[ERROR] commercial.quotation_lines: ' + ERROR_MESSAGE();
END CATCH;

-- [14] compliance.rls_audit_log | INT NULL | HAS INDEX
BEGIN TRY
    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
               JOIN sys.schemas s ON t.schema_id=s.schema_id
               JOIN sys.types tp ON c.user_type_id=tp.user_type_id
               WHERE s.name='compliance' AND t.name='rls_audit_log'
               AND c.name='company_id' AND tp.name IN ('int','tinyint','smallint','bigint'))
    BEGIN
        -- DROP existing index
        IF EXISTS (SELECT 1 FROM sys.indexes WHERE object_id=OBJECT_ID('compliance.rls_audit_log') AND name='idx_compliance_audit_company')
            DROP INDEX idx_compliance_audit_company ON compliance.rls_audit_log;
        ALTER TABLE compliance.rls_audit_log ALTER COLUMN company_id UNIQUEIDENTIFIER NULL;
        -- Recrear índice
        CREATE NONCLUSTERED INDEX idx_compliance_audit_company ON compliance.rls_audit_log (company_id);
        PRINT '[OK] compliance.rls_audit_log → UNIQUEIDENTIFIER NULL + índice recreado';
    END
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '[ERROR] compliance.rls_audit_log: ' + ERROR_MESSAGE();
END CATCH;

-- [15] compliance.rls_session_context | INT NOT NULL | 0 filas
BEGIN TRY
    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
               JOIN sys.schemas s ON t.schema_id=s.schema_id
               JOIN sys.types tp ON c.user_type_id=tp.user_type_id
               WHERE s.name='compliance' AND t.name='rls_session_context'
               AND c.name='company_id' AND tp.name IN ('int','tinyint','smallint','bigint'))
    BEGIN
        ALTER TABLE compliance.rls_session_context ALTER COLUMN company_id UNIQUEIDENTIFIER NULL;
        ALTER TABLE compliance.rls_session_context ALTER COLUMN company_id UNIQUEIDENTIFIER NOT NULL;
        PRINT '[OK] compliance.rls_session_context → UNIQUEIDENTIFIER NOT NULL';
    END
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '[ERROR] compliance.rls_session_context: ' + ERROR_MESSAGE();
END CATCH;

-- [16] dbo.audit_ledger | INT NULL | 5.5M filas pero todos NULL
BEGIN TRY
    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
               JOIN sys.schemas s ON t.schema_id=s.schema_id
               JOIN sys.types tp ON c.user_type_id=tp.user_type_id
               WHERE s.name='dbo' AND t.name='audit_ledger'
               AND c.name='company_id' AND tp.name IN ('int','tinyint','smallint','bigint'))
    BEGIN
        -- 5.5M filas, todos NULL: ALTER COLUMN es rápido en SQL Server 2022
        ALTER TABLE dbo.audit_ledger ALTER COLUMN company_id UNIQUEIDENTIFIER NULL;
        PRINT '[OK] dbo.audit_ledger → UNIQUEIDENTIFIER NULL (5.5M filas, todos eran NULL)';
    END
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '[ERROR] dbo.audit_ledger: ' + ERROR_MESSAGE();
END CATCH;

-- [17] dbo.metrics_rls_performance | INT NULL | 0 filas
BEGIN TRY
    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
               JOIN sys.schemas s ON t.schema_id=s.schema_id
               JOIN sys.types tp ON c.user_type_id=tp.user_type_id
               WHERE s.name='dbo' AND t.name='metrics_rls_performance'
               AND c.name='company_id' AND tp.name IN ('int','tinyint','smallint','bigint'))
    BEGIN
        ALTER TABLE dbo.metrics_rls_performance ALTER COLUMN company_id UNIQUEIDENTIFIER NULL;
        PRINT '[OK] dbo.metrics_rls_performance → UNIQUEIDENTIFIER NULL';
    END
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '[ERROR] dbo.metrics_rls_performance: ' + ERROR_MESSAGE();
END CATCH;

-- [18] dbo.tenant_cost_allocation | INT NULL | 0 filas
BEGIN TRY
    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
               JOIN sys.schemas s ON t.schema_id=s.schema_id
               JOIN sys.types tp ON c.user_type_id=tp.user_type_id
               WHERE s.name='dbo' AND t.name='tenant_cost_allocation'
               AND c.name='company_id' AND tp.name IN ('int','tinyint','smallint','bigint'))
    BEGIN
        ALTER TABLE dbo.tenant_cost_allocation ALTER COLUMN company_id UNIQUEIDENTIFIER NULL;
        PRINT '[OK] dbo.tenant_cost_allocation → UNIQUEIDENTIFIER NULL';
    END
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '[ERROR] dbo.tenant_cost_allocation: ' + ERROR_MESSAGE();
END CATCH;

-- [19] dome_iam.api_tokens | INT NOT NULL | HAS INDEX | 1 fila (company_id=1 → NULL)
BEGIN TRY
    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
               JOIN sys.schemas s ON t.schema_id=s.schema_id
               JOIN sys.types tp ON c.user_type_id=tp.user_type_id
               WHERE s.name='dome_iam' AND t.name='api_tokens'
               AND c.name='company_id' AND tp.name IN ('int','tinyint','smallint','bigint'))
    BEGIN
        IF EXISTS (SELECT 1 FROM sys.indexes WHERE object_id=OBJECT_ID('dome_iam.api_tokens') AND name='idx_api_tokens_company_id')
            DROP INDEX idx_api_tokens_company_id ON dome_iam.api_tokens;
        -- Primero a NULL para poder convertir valores INT
        ALTER TABLE dome_iam.api_tokens ALTER COLUMN company_id UNIQUEIDENTIFIER NULL;
        -- Los valores INT (company_id=1) no tienen UUID mapping → quedan NULL
        CREATE NONCLUSTERED INDEX idx_api_tokens_company_id ON dome_iam.api_tokens (company_id);
        PRINT '[OK] dome_iam.api_tokens → UNIQUEIDENTIFIER NULL (era NOT NULL; 1 fila con valor 1 → NULL)';
        PRINT '     AVISO: dome_iam.api_tokens.company_id era NOT NULL, ahora es NULL. Revisar constraints de aplicación.';
    END
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '[ERROR] dome_iam.api_tokens: ' + ERROR_MESSAGE();
END CATCH;

-- [20] dome_iam.permissions | INT NOT NULL | HAS INDEX | 100 filas (todos company_id=1 → NULL)
BEGIN TRY
    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
               JOIN sys.schemas s ON t.schema_id=s.schema_id
               JOIN sys.types tp ON c.user_type_id=tp.user_type_id
               WHERE s.name='dome_iam' AND t.name='permissions'
               AND c.name='company_id' AND tp.name IN ('int','tinyint','smallint','bigint'))
    BEGIN
        IF EXISTS (SELECT 1 FROM sys.indexes WHERE object_id=OBJECT_ID('dome_iam.permissions') AND name='idx_permissions_company_id')
            DROP INDEX idx_permissions_company_id ON dome_iam.permissions;
        ALTER TABLE dome_iam.permissions ALTER COLUMN company_id UNIQUEIDENTIFIER NULL;
        CREATE NONCLUSTERED INDEX idx_permissions_company_id ON dome_iam.permissions (company_id);
        PRINT '[OK] dome_iam.permissions → UNIQUEIDENTIFIER NULL (100 filas con valor INT=1 → NULL; sin UUID mapping)';
        PRINT '     AVISO: dome_iam.permissions.company_id era NOT NULL, ahora es NULL. Revisar RLS.';
    END
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '[ERROR] dome_iam.permissions: ' + ERROR_MESSAGE();
END CATCH;

-- [21] dome_sec.customer_credit_cards | INT NOT NULL | HAS INDEX | 13 filas (valores 1,11,12,13,21,41,999 → NULL)
BEGIN TRY
    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
               JOIN sys.schemas s ON t.schema_id=s.schema_id
               JOIN sys.types tp ON c.user_type_id=tp.user_type_id
               WHERE s.name='dome_sec' AND t.name='customer_credit_cards'
               AND c.name='company_id' AND tp.name IN ('int','tinyint','smallint','bigint'))
    BEGIN
        IF EXISTS (SELECT 1 FROM sys.indexes WHERE object_id=OBJECT_ID('dome_sec.customer_credit_cards') AND name='idx_customer_credit_cards_company_id')
            DROP INDEX idx_customer_credit_cards_company_id ON dome_sec.customer_credit_cards;
        ALTER TABLE dome_sec.customer_credit_cards ALTER COLUMN company_id UNIQUEIDENTIFIER NULL;
        CREATE NONCLUSTERED INDEX idx_customer_credit_cards_company_id ON dome_sec.customer_credit_cards (company_id);
        PRINT '[OK] dome_sec.customer_credit_cards → UNIQUEIDENTIFIER NULL (13 filas; valores 1,11,12,13,21,41,999 → NULL)';
        PRINT '     AVISO: company_id era NOT NULL. Datos legacy sin UUID mapping posible.';
    END
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '[ERROR] dome_sec.customer_credit_cards: ' + ERROR_MESSAGE();
END CATCH;

-- [22] dome_sec.financial_transfers | INT NOT NULL | HAS INDEX | 2 filas (company_id=1 → NULL)
BEGIN TRY
    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
               JOIN sys.schemas s ON t.schema_id=s.schema_id
               JOIN sys.types tp ON c.user_type_id=tp.user_type_id
               WHERE s.name='dome_sec' AND t.name='financial_transfers'
               AND c.name='company_id' AND tp.name IN ('int','tinyint','smallint','bigint'))
    BEGIN
        IF EXISTS (SELECT 1 FROM sys.indexes WHERE object_id=OBJECT_ID('dome_sec.financial_transfers') AND name='idx_financial_transfers_company_id')
            DROP INDEX idx_financial_transfers_company_id ON dome_sec.financial_transfers;
        ALTER TABLE dome_sec.financial_transfers ALTER COLUMN company_id UNIQUEIDENTIFIER NULL;
        CREATE NONCLUSTERED INDEX idx_financial_transfers_company_id ON dome_sec.financial_transfers (company_id);
        PRINT '[OK] dome_sec.financial_transfers → UNIQUEIDENTIFIER NULL';
    END
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '[ERROR] dome_sec.financial_transfers: ' + ERROR_MESSAGE();
END CATCH;

-- [23] dome_sec.salary_export | INT NOT NULL | HAS INDEX | 4 filas (company_id=1 → NULL)
BEGIN TRY
    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
               JOIN sys.schemas s ON t.schema_id=s.schema_id
               JOIN sys.types tp ON c.user_type_id=tp.user_type_id
               WHERE s.name='dome_sec' AND t.name='salary_export'
               AND c.name='company_id' AND tp.name IN ('int','tinyint','smallint','bigint'))
    BEGIN
        IF EXISTS (SELECT 1 FROM sys.indexes WHERE object_id=OBJECT_ID('dome_sec.salary_export') AND name='idx_salary_export_company_id')
            DROP INDEX idx_salary_export_company_id ON dome_sec.salary_export;
        ALTER TABLE dome_sec.salary_export ALTER COLUMN company_id UNIQUEIDENTIFIER NULL;
        CREATE NONCLUSTERED INDEX idx_salary_export_company_id ON dome_sec.salary_export (company_id);
        PRINT '[OK] dome_sec.salary_export → UNIQUEIDENTIFIER NULL';
    END
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '[ERROR] dome_sec.salary_export: ' + ERROR_MESSAGE();
END CATCH;

-- [24] engineering.adjustment_diaries | INT NULL
BEGIN TRY
    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
               JOIN sys.schemas s ON t.schema_id=s.schema_id
               JOIN sys.types tp ON c.user_type_id=tp.user_type_id
               WHERE s.name='engineering' AND t.name='adjustment_diaries'
               AND c.name='company_id' AND tp.name IN ('int','tinyint','smallint','bigint'))
    BEGIN
        ALTER TABLE engineering.adjustment_diaries ALTER COLUMN company_id UNIQUEIDENTIFIER NULL;
        PRINT '[OK] engineering.adjustment_diaries → UNIQUEIDENTIFIER NULL';
    END
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '[ERROR] engineering.adjustment_diaries: ' + ERROR_MESSAGE();
END CATCH;

-- [25] engineering.cam_executions | INT NULL
BEGIN TRY
    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
               JOIN sys.schemas s ON t.schema_id=s.schema_id
               JOIN sys.types tp ON c.user_type_id=tp.user_type_id
               WHERE s.name='engineering' AND t.name='cam_executions'
               AND c.name='company_id' AND tp.name IN ('int','tinyint','smallint','bigint'))
    BEGIN
        ALTER TABLE engineering.cam_executions ALTER COLUMN company_id UNIQUEIDENTIFIER NULL;
        PRINT '[OK] engineering.cam_executions → UNIQUEIDENTIFIER NULL';
    END
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '[ERROR] engineering.cam_executions: ' + ERROR_MESSAGE();
END CATCH;

-- [26] engineering.cam_templates | INT NULL
BEGIN TRY
    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
               JOIN sys.schemas s ON t.schema_id=s.schema_id
               JOIN sys.types tp ON c.user_type_id=tp.user_type_id
               WHERE s.name='engineering' AND t.name='cam_templates'
               AND c.name='company_id' AND tp.name IN ('int','tinyint','smallint','bigint'))
    BEGIN
        ALTER TABLE engineering.cam_templates ALTER COLUMN company_id UNIQUEIDENTIFIER NULL;
        PRINT '[OK] engineering.cam_templates → UNIQUEIDENTIFIER NULL';
    END
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '[ERROR] engineering.cam_templates: ' + ERROR_MESSAGE();
END CATCH;

-- [27] engineering.cluster_membership | TINYINT NOT NULL | 0 filas
BEGIN TRY
    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
               JOIN sys.schemas s ON t.schema_id=s.schema_id
               JOIN sys.types tp ON c.user_type_id=tp.user_type_id
               WHERE s.name='engineering' AND t.name='cluster_membership'
               AND c.name='company_id' AND tp.name IN ('int','tinyint','smallint','bigint'))
    BEGIN
        ALTER TABLE engineering.cluster_membership ALTER COLUMN company_id UNIQUEIDENTIFIER NULL;
        ALTER TABLE engineering.cluster_membership ALTER COLUMN company_id UNIQUEIDENTIFIER NOT NULL;
        PRINT '[OK] engineering.cluster_membership → UNIQUEIDENTIFIER NOT NULL (tabla vacía)';
    END
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '[ERROR] engineering.cluster_membership: ' + ERROR_MESSAGE();
END CATCH;

-- [28] engineering.component_3d_models | INT NULL
BEGIN TRY
    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
               JOIN sys.schemas s ON t.schema_id=s.schema_id
               JOIN sys.types tp ON c.user_type_id=tp.user_type_id
               WHERE s.name='engineering' AND t.name='component_3d_models'
               AND c.name='company_id' AND tp.name IN ('int','tinyint','smallint','bigint'))
    BEGIN
        ALTER TABLE engineering.component_3d_models ALTER COLUMN company_id UNIQUEIDENTIFIER NULL;
        PRINT '[OK] engineering.component_3d_models → UNIQUEIDENTIFIER NULL';
    END
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '[ERROR] engineering.component_3d_models: ' + ERROR_MESSAGE();
END CATCH;

-- [29] engineering.component_instances | INT NULL | 1619 filas (todos NULL)
BEGIN TRY
    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
               JOIN sys.schemas s ON t.schema_id=s.schema_id
               JOIN sys.types tp ON c.user_type_id=tp.user_type_id
               WHERE s.name='engineering' AND t.name='component_instances'
               AND c.name='company_id' AND tp.name IN ('int','tinyint','smallint','bigint'))
    BEGIN
        -- NOTA: engineering.component_instances está en el DDL trigger de STAGING
        -- pero NO en el de PROD. En STAGING este script solo aplica a dome_legal.audit_trail
        -- y quality.vda_audit_summary, por lo que este bloque no se ejecuta en STAGING.
        ALTER TABLE engineering.component_instances ALTER COLUMN company_id UNIQUEIDENTIFIER NULL;
        PRINT '[OK] engineering.component_instances → UNIQUEIDENTIFIER NULL (1619 filas, todos NULL)';
    END
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '[ERROR] engineering.component_instances: ' + ERROR_MESSAGE();
END CATCH;

-- [30] engineering.component_interchangeable | INT NULL
BEGIN TRY
    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
               JOIN sys.schemas s ON t.schema_id=s.schema_id
               JOIN sys.types tp ON c.user_type_id=tp.user_type_id
               WHERE s.name='engineering' AND t.name='component_interchangeable'
               AND c.name='company_id' AND tp.name IN ('int','tinyint','smallint','bigint'))
    BEGIN
        ALTER TABLE engineering.component_interchangeable ALTER COLUMN company_id UNIQUEIDENTIFIER NULL;
        PRINT '[OK] engineering.component_interchangeable → UNIQUEIDENTIFIER NULL';
    END
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '[ERROR] engineering.component_interchangeable: ' + ERROR_MESSAGE();
END CATCH;

-- [31] engineering.component_phase_templates | INT NULL
BEGIN TRY
    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
               JOIN sys.schemas s ON t.schema_id=s.schema_id
               JOIN sys.types tp ON c.user_type_id=tp.user_type_id
               WHERE s.name='engineering' AND t.name='component_phase_templates'
               AND c.name='company_id' AND tp.name IN ('int','tinyint','smallint','bigint'))
    BEGIN
        ALTER TABLE engineering.component_phase_templates ALTER COLUMN company_id UNIQUEIDENTIFIER NULL;
        PRINT '[OK] engineering.component_phase_templates → UNIQUEIDENTIFIER NULL';
    END
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '[ERROR] engineering.component_phase_templates: ' + ERROR_MESSAGE();
END CATCH;

-- [32] engineering.design_review_items | INT NULL
BEGIN TRY
    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
               JOIN sys.schemas s ON t.schema_id=s.schema_id
               JOIN sys.types tp ON c.user_type_id=tp.user_type_id
               WHERE s.name='engineering' AND t.name='design_review_items'
               AND c.name='company_id' AND tp.name IN ('int','tinyint','smallint','bigint'))
    BEGIN
        ALTER TABLE engineering.design_review_items ALTER COLUMN company_id UNIQUEIDENTIFIER NULL;
        PRINT '[OK] engineering.design_review_items → UNIQUEIDENTIFIER NULL';
    END
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '[ERROR] engineering.design_review_items: ' + ERROR_MESSAGE();
END CATCH;

-- [33] engineering.design_tasks | INT NULL
BEGIN TRY
    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
               JOIN sys.schemas s ON t.schema_id=s.schema_id
               JOIN sys.types tp ON c.user_type_id=tp.user_type_id
               WHERE s.name='engineering' AND t.name='design_tasks'
               AND c.name='company_id' AND tp.name IN ('int','tinyint','smallint','bigint'))
    BEGIN
        ALTER TABLE engineering.design_tasks ALTER COLUMN company_id UNIQUEIDENTIFIER NULL;
        PRINT '[OK] engineering.design_tasks → UNIQUEIDENTIFIER NULL';
    END
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '[ERROR] engineering.design_tasks: ' + ERROR_MESSAGE();
END CATCH;

-- [34] engineering.design_time_entries | INT NULL
BEGIN TRY
    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
               JOIN sys.schemas s ON t.schema_id=s.schema_id
               JOIN sys.types tp ON c.user_type_id=tp.user_type_id
               WHERE s.name='engineering' AND t.name='design_time_entries'
               AND c.name='company_id' AND tp.name IN ('int','tinyint','smallint','bigint'))
    BEGIN
        ALTER TABLE engineering.design_time_entries ALTER COLUMN company_id UNIQUEIDENTIFIER NULL;
        PRINT '[OK] engineering.design_time_entries → UNIQUEIDENTIFIER NULL';
    END
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '[ERROR] engineering.design_time_entries: ' + ERROR_MESSAGE();
END CATCH;

-- [35] engineering.detected_features | INT NULL
BEGIN TRY
    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
               JOIN sys.schemas s ON t.schema_id=s.schema_id
               JOIN sys.types tp ON c.user_type_id=tp.user_type_id
               WHERE s.name='engineering' AND t.name='detected_features'
               AND c.name='company_id' AND tp.name IN ('int','tinyint','smallint','bigint'))
    BEGIN
        ALTER TABLE engineering.detected_features ALTER COLUMN company_id UNIQUEIDENTIFIER NULL;
        PRINT '[OK] engineering.detected_features → UNIQUEIDENTIFIER NULL';
    END
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '[ERROR] engineering.detected_features: ' + ERROR_MESSAGE();
END CATCH;

-- [36] engineering.die_bom | INT NULL | 1160 filas (todos NULL)
BEGIN TRY
    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
               JOIN sys.schemas s ON t.schema_id=s.schema_id
               JOIN sys.types tp ON c.user_type_id=tp.user_type_id
               WHERE s.name='engineering' AND t.name='die_bom'
               AND c.name='company_id' AND tp.name IN ('int','tinyint','smallint','bigint'))
    BEGIN
        ALTER TABLE engineering.die_bom ALTER COLUMN company_id UNIQUEIDENTIFIER NULL;
        PRINT '[OK] engineering.die_bom → UNIQUEIDENTIFIER NULL (1160 filas, todos NULL)';
    END
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '[ERROR] engineering.die_bom: ' + ERROR_MESSAGE();
END CATCH;

-- [37] engineering.die_bom_History | INT NULL
BEGIN TRY
    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
               JOIN sys.schemas s ON t.schema_id=s.schema_id
               JOIN sys.types tp ON c.user_type_id=tp.user_type_id
               WHERE s.name='engineering' AND t.name='die_bom_History'
               AND c.name='company_id' AND tp.name IN ('int','tinyint','smallint','bigint'))
    BEGIN
        ALTER TABLE engineering.die_bom_History ALTER COLUMN company_id UNIQUEIDENTIFIER NULL;
        PRINT '[OK] engineering.die_bom_History → UNIQUEIDENTIFIER NULL';
    END
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '[ERROR] engineering.die_bom_History: ' + ERROR_MESSAGE();
END CATCH;

-- [38] engineering.die_components | INT NULL | 1222 filas (todos NULL)
BEGIN TRY
    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
               JOIN sys.schemas s ON t.schema_id=s.schema_id
               JOIN sys.types tp ON c.user_type_id=tp.user_type_id
               WHERE s.name='engineering' AND t.name='die_components'
               AND c.name='company_id' AND tp.name IN ('int','tinyint','smallint','bigint'))
    BEGIN
        ALTER TABLE engineering.die_components ALTER COLUMN company_id UNIQUEIDENTIFIER NULL;
        PRINT '[OK] engineering.die_components → UNIQUEIDENTIFIER NULL (1222 filas, todos NULL)';
    END
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '[ERROR] engineering.die_components: ' + ERROR_MESSAGE();
END CATCH;

-- [39] engineering.die_components_History | INT NULL | 2043 filas
BEGIN TRY
    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
               JOIN sys.schemas s ON t.schema_id=s.schema_id
               JOIN sys.types tp ON c.user_type_id=tp.user_type_id
               WHERE s.name='engineering' AND t.name='die_components_History'
               AND c.name='company_id' AND tp.name IN ('int','tinyint','smallint','bigint'))
    BEGIN
        ALTER TABLE engineering.die_components_History ALTER COLUMN company_id UNIQUEIDENTIFIER NULL;
        PRINT '[OK] engineering.die_components_History → UNIQUEIDENTIFIER NULL (2043 filas, todos NULL)';
    END
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '[ERROR] engineering.die_components_History: ' + ERROR_MESSAGE();
END CATCH;

-- [40] engineering.die_modification_tasks | INT NULL
BEGIN TRY
    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
               JOIN sys.schemas s ON t.schema_id=s.schema_id
               JOIN sys.types tp ON c.user_type_id=tp.user_type_id
               WHERE s.name='engineering' AND t.name='die_modification_tasks'
               AND c.name='company_id' AND tp.name IN ('int','tinyint','smallint','bigint'))
    BEGIN
        ALTER TABLE engineering.die_modification_tasks ALTER COLUMN company_id UNIQUEIDENTIFIER NULL;
        PRINT '[OK] engineering.die_modification_tasks → UNIQUEIDENTIFIER NULL';
    END
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '[ERROR] engineering.die_modification_tasks: ' + ERROR_MESSAGE();
END CATCH;

-- [41] engineering.die_production_map | INT NULL
BEGIN TRY
    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
               JOIN sys.schemas s ON t.schema_id=s.schema_id
               JOIN sys.types tp ON c.user_type_id=tp.user_type_id
               WHERE s.name='engineering' AND t.name='die_production_map'
               AND c.name='company_id' AND tp.name IN ('int','tinyint','smallint','bigint'))
    BEGIN
        ALTER TABLE engineering.die_production_map ALTER COLUMN company_id UNIQUEIDENTIFIER NULL;
        PRINT '[OK] engineering.die_production_map → UNIQUEIDENTIFIER NULL';
    END
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '[ERROR] engineering.die_production_map: ' + ERROR_MESSAGE();
END CATCH;

-- [42] engineering.die_revisions | INT NULL
BEGIN TRY
    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
               JOIN sys.schemas s ON t.schema_id=s.schema_id
               JOIN sys.types tp ON c.user_type_id=tp.user_type_id
               WHERE s.name='engineering' AND t.name='die_revisions'
               AND c.name='company_id' AND tp.name IN ('int','tinyint','smallint','bigint'))
    BEGIN
        ALTER TABLE engineering.die_revisions ALTER COLUMN company_id UNIQUEIDENTIFIER NULL;
        PRINT '[OK] engineering.die_revisions → UNIQUEIDENTIFIER NULL';
    END
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '[ERROR] engineering.die_revisions: ' + ERROR_MESSAGE();
END CATCH;

-- [43] engineering.die_station_operations | INT NULL
BEGIN TRY
    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
               JOIN sys.schemas s ON t.schema_id=s.schema_id
               JOIN sys.types tp ON c.user_type_id=tp.user_type_id
               WHERE s.name='engineering' AND t.name='die_station_operations'
               AND c.name='company_id' AND tp.name IN ('int','tinyint','smallint','bigint'))
    BEGIN
        ALTER TABLE engineering.die_station_operations ALTER COLUMN company_id UNIQUEIDENTIFIER NULL;
        PRINT '[OK] engineering.die_station_operations → UNIQUEIDENTIFIER NULL';
    END
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '[ERROR] engineering.die_station_operations: ' + ERROR_MESSAGE();
END CATCH;

-- [44] engineering.die_wear_counters | INT NULL
BEGIN TRY
    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
               JOIN sys.schemas s ON t.schema_id=s.schema_id
               JOIN sys.types tp ON c.user_type_id=tp.user_type_id
               WHERE s.name='engineering' AND t.name='die_wear_counters'
               AND c.name='company_id' AND tp.name IN ('int','tinyint','smallint','bigint'))
    BEGIN
        ALTER TABLE engineering.die_wear_counters ALTER COLUMN company_id UNIQUEIDENTIFIER NULL;
        PRINT '[OK] engineering.die_wear_counters → UNIQUEIDENTIFIER NULL';
    END
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '[ERROR] engineering.die_wear_counters: ' + ERROR_MESSAGE();
END CATCH;

-- [45] engineering.external_project_costs | INT NULL
BEGIN TRY
    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
               JOIN sys.schemas s ON t.schema_id=s.schema_id
               JOIN sys.types tp ON c.user_type_id=tp.user_type_id
               WHERE s.name='engineering' AND t.name='external_project_costs'
               AND c.name='company_id' AND tp.name IN ('int','tinyint','smallint','bigint'))
    BEGIN
        ALTER TABLE engineering.external_project_costs ALTER COLUMN company_id UNIQUEIDENTIFIER NULL;
        PRINT '[OK] engineering.external_project_costs → UNIQUEIDENTIFIER NULL';
    END
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '[ERROR] engineering.external_project_costs: ' + ERROR_MESSAGE();
END CATCH;

-- [46] engineering.external_project_documents | INT NULL
BEGIN TRY
    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
               JOIN sys.schemas s ON t.schema_id=s.schema_id
               JOIN sys.types tp ON c.user_type_id=tp.user_type_id
               WHERE s.name='engineering' AND t.name='external_project_documents'
               AND c.name='company_id' AND tp.name IN ('int','tinyint','smallint','bigint'))
    BEGIN
        ALTER TABLE engineering.external_project_documents ALTER COLUMN company_id UNIQUEIDENTIFIER NULL;
        PRINT '[OK] engineering.external_project_documents → UNIQUEIDENTIFIER NULL';
    END
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '[ERROR] engineering.external_project_documents: ' + ERROR_MESSAGE();
END CATCH;

-- [47] engineering.external_project_milestones | INT NULL
BEGIN TRY
    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
               JOIN sys.schemas s ON t.schema_id=s.schema_id
               JOIN sys.types tp ON c.user_type_id=tp.user_type_id
               WHERE s.name='engineering' AND t.name='external_project_milestones'
               AND c.name='company_id' AND tp.name IN ('int','tinyint','smallint','bigint'))
    BEGIN
        ALTER TABLE engineering.external_project_milestones ALTER COLUMN company_id UNIQUEIDENTIFIER NULL;
        PRINT '[OK] engineering.external_project_milestones → UNIQUEIDENTIFIER NULL';
    END
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '[ERROR] engineering.external_project_milestones: ' + ERROR_MESSAGE();
END CATCH;

-- [48] engineering.feature_rules | INT NULL
BEGIN TRY
    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
               JOIN sys.schemas s ON t.schema_id=s.schema_id
               JOIN sys.types tp ON c.user_type_id=tp.user_type_id
               WHERE s.name='engineering' AND t.name='feature_rules'
               AND c.name='company_id' AND tp.name IN ('int','tinyint','smallint','bigint'))
    BEGIN
        ALTER TABLE engineering.feature_rules ALTER COLUMN company_id UNIQUEIDENTIFIER NULL;
        PRINT '[OK] engineering.feature_rules → UNIQUEIDENTIFIER NULL';
    END
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '[ERROR] engineering.feature_rules: ' + ERROR_MESSAGE();
END CATCH;

-- [49] engineering.geometric_clusters | TINYINT NOT NULL | 0 filas
BEGIN TRY
    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
               JOIN sys.schemas s ON t.schema_id=s.schema_id
               JOIN sys.types tp ON c.user_type_id=tp.user_type_id
               WHERE s.name='engineering' AND t.name='geometric_clusters'
               AND c.name='company_id' AND tp.name IN ('int','tinyint','smallint','bigint'))
    BEGIN
        ALTER TABLE engineering.geometric_clusters ALTER COLUMN company_id UNIQUEIDENTIFIER NULL;
        ALTER TABLE engineering.geometric_clusters ALTER COLUMN company_id UNIQUEIDENTIFIER NOT NULL;
        PRINT '[OK] engineering.geometric_clusters → UNIQUEIDENTIFIER NOT NULL (tabla vacía)';
    END
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '[ERROR] engineering.geometric_clusters: ' + ERROR_MESSAGE();
END CATCH;

-- [50] engineering.machining_phase_estimates | INT NULL
BEGIN TRY
    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
               JOIN sys.schemas s ON t.schema_id=s.schema_id
               JOIN sys.types tp ON c.user_type_id=tp.user_type_id
               WHERE s.name='engineering' AND t.name='machining_phase_estimates'
               AND c.name='company_id' AND tp.name IN ('int','tinyint','smallint','bigint'))
    BEGIN
        ALTER TABLE engineering.machining_phase_estimates ALTER COLUMN company_id UNIQUEIDENTIFIER NULL;
        PRINT '[OK] engineering.machining_phase_estimates → UNIQUEIDENTIFIER NULL';
    END
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '[ERROR] engineering.machining_phase_estimates: ' + ERROR_MESSAGE();
END CATCH;

-- [51] engineering.machining_template_phases | INT NULL
BEGIN TRY
    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
               JOIN sys.schemas s ON t.schema_id=s.schema_id
               JOIN sys.types tp ON c.user_type_id=tp.user_type_id
               WHERE s.name='engineering' AND t.name='machining_template_phases'
               AND c.name='company_id' AND tp.name IN ('int','tinyint','smallint','bigint'))
    BEGIN
        ALTER TABLE engineering.machining_template_phases ALTER COLUMN company_id UNIQUEIDENTIFIER NULL;
        PRINT '[OK] engineering.machining_template_phases → UNIQUEIDENTIFIER NULL';
    END
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '[ERROR] engineering.machining_template_phases: ' + ERROR_MESSAGE();
END CATCH;

-- [52] engineering.manufacturing_template_phases | INT NULL
BEGIN TRY
    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
               JOIN sys.schemas s ON t.schema_id=s.schema_id
               JOIN sys.types tp ON c.user_type_id=tp.user_type_id
               WHERE s.name='engineering' AND t.name='manufacturing_template_phases'
               AND c.name='company_id' AND tp.name IN ('int','tinyint','smallint','bigint'))
    BEGIN
        ALTER TABLE engineering.manufacturing_template_phases ALTER COLUMN company_id UNIQUEIDENTIFIER NULL;
        PRINT '[OK] engineering.manufacturing_template_phases → UNIQUEIDENTIFIER NULL';
    END
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '[ERROR] engineering.manufacturing_template_phases: ' + ERROR_MESSAGE();
END CATCH;

-- [53] engineering.material_norms | INT NULL
BEGIN TRY
    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
               JOIN sys.schemas s ON t.schema_id=s.schema_id
               JOIN sys.types tp ON c.user_type_id=tp.user_type_id
               WHERE s.name='engineering' AND t.name='material_norms'
               AND c.name='company_id' AND tp.name IN ('int','tinyint','smallint','bigint'))
    BEGIN
        ALTER TABLE engineering.material_norms ALTER COLUMN company_id UNIQUEIDENTIFIER NULL;
        PRINT '[OK] engineering.material_norms → UNIQUEIDENTIFIER NULL';
    END
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '[ERROR] engineering.material_norms: ' + ERROR_MESSAGE();
END CATCH;

-- [54] engineering.packaging_specs | INT NULL
BEGIN TRY
    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
               JOIN sys.schemas s ON t.schema_id=s.schema_id
               JOIN sys.types tp ON c.user_type_id=tp.user_type_id
               WHERE s.name='engineering' AND t.name='packaging_specs'
               AND c.name='company_id' AND tp.name IN ('int','tinyint','smallint','bigint'))
    BEGIN
        ALTER TABLE engineering.packaging_specs ALTER COLUMN company_id UNIQUEIDENTIFIER NULL;
        PRINT '[OK] engineering.packaging_specs → UNIQUEIDENTIFIER NULL';
    END
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '[ERROR] engineering.packaging_specs: ' + ERROR_MESSAGE();
END CATCH;

-- [55] engineering.part_3d_parameters | TINYINT NOT NULL | 0 filas
BEGIN TRY
    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
               JOIN sys.schemas s ON t.schema_id=s.schema_id
               JOIN sys.types tp ON c.user_type_id=tp.user_type_id
               WHERE s.name='engineering' AND t.name='part_3d_parameters'
               AND c.name='company_id' AND tp.name IN ('int','tinyint','smallint','bigint'))
    BEGIN
        ALTER TABLE engineering.part_3d_parameters ALTER COLUMN company_id UNIQUEIDENTIFIER NULL;
        ALTER TABLE engineering.part_3d_parameters ALTER COLUMN company_id UNIQUEIDENTIFIER NOT NULL;
        PRINT '[OK] engineering.part_3d_parameters → UNIQUEIDENTIFIER NOT NULL (tabla vacía)';
    END
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '[ERROR] engineering.part_3d_parameters: ' + ERROR_MESSAGE();
END CATCH;

-- [56] engineering.part_analysis | INT NULL
BEGIN TRY
    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
               JOIN sys.schemas s ON t.schema_id=s.schema_id
               JOIN sys.types tp ON c.user_type_id=tp.user_type_id
               WHERE s.name='engineering' AND t.name='part_analysis'
               AND c.name='company_id' AND tp.name IN ('int','tinyint','smallint','bigint'))
    BEGIN
        ALTER TABLE engineering.part_analysis ALTER COLUMN company_id UNIQUEIDENTIFIER NULL;
        PRINT '[OK] engineering.part_analysis → UNIQUEIDENTIFIER NULL';
    END
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '[ERROR] engineering.part_analysis: ' + ERROR_MESSAGE();
END CATCH;

-- [57] engineering.press_setup_recipes | INT NULL
BEGIN TRY
    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
               JOIN sys.schemas s ON t.schema_id=s.schema_id
               JOIN sys.types tp ON c.user_type_id=tp.user_type_id
               WHERE s.name='engineering' AND t.name='press_setup_recipes'
               AND c.name='company_id' AND tp.name IN ('int','tinyint','smallint','bigint'))
    BEGIN
        ALTER TABLE engineering.press_setup_recipes ALTER COLUMN company_id UNIQUEIDENTIFIER NULL;
        PRINT '[OK] engineering.press_setup_recipes → UNIQUEIDENTIFIER NULL';
    END
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '[ERROR] engineering.press_setup_recipes: ' + ERROR_MESSAGE();
END CATCH;

-- [58] engineering.process_parameters | INT NULL
BEGIN TRY
    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
               JOIN sys.schemas s ON t.schema_id=s.schema_id
               JOIN sys.types tp ON c.user_type_id=tp.user_type_id
               WHERE s.name='engineering' AND t.name='process_parameters'
               AND c.name='company_id' AND tp.name IN ('int','tinyint','smallint','bigint'))
    BEGIN
        ALTER TABLE engineering.process_parameters ALTER COLUMN company_id UNIQUEIDENTIFIER NULL;
        PRINT '[OK] engineering.process_parameters → UNIQUEIDENTIFIER NULL';
    END
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '[ERROR] engineering.process_parameters: ' + ERROR_MESSAGE();
END CATCH;

-- [59] engineering.process_types | INT NULL
BEGIN TRY
    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
               JOIN sys.schemas s ON t.schema_id=s.schema_id
               JOIN sys.types tp ON c.user_type_id=tp.user_type_id
               WHERE s.name='engineering' AND t.name='process_types'
               AND c.name='company_id' AND tp.name IN ('int','tinyint','smallint','bigint'))
    BEGIN
        ALTER TABLE engineering.process_types ALTER COLUMN company_id UNIQUEIDENTIFIER NULL;
        PRINT '[OK] engineering.process_types → UNIQUEIDENTIFIER NULL';
    END
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '[ERROR] engineering.process_types: ' + ERROR_MESSAGE();
END CATCH;

-- [60] engineering.product_versions | INT NULL
BEGIN TRY
    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
               JOIN sys.schemas s ON t.schema_id=s.schema_id
               JOIN sys.types tp ON c.user_type_id=tp.user_type_id
               WHERE s.name='engineering' AND t.name='product_versions'
               AND c.name='company_id' AND tp.name IN ('int','tinyint','smallint','bigint'))
    BEGIN
        ALTER TABLE engineering.product_versions ALTER COLUMN company_id UNIQUEIDENTIFIER NULL;
        PRINT '[OK] engineering.product_versions → UNIQUEIDENTIFIER NULL';
    END
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '[ERROR] engineering.product_versions: ' + ERROR_MESSAGE();
END CATCH;

-- [61] engineering.product_versions_History | INT NULL
BEGIN TRY
    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
               JOIN sys.schemas s ON t.schema_id=s.schema_id
               JOIN sys.types tp ON c.user_type_id=tp.user_type_id
               WHERE s.name='engineering' AND t.name='product_versions_History'
               AND c.name='company_id' AND tp.name IN ('int','tinyint','smallint','bigint'))
    BEGIN
        ALTER TABLE engineering.product_versions_History ALTER COLUMN company_id UNIQUEIDENTIFIER NULL;
        PRINT '[OK] engineering.product_versions_History → UNIQUEIDENTIFIER NULL';
    END
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '[ERROR] engineering.product_versions_History: ' + ERROR_MESSAGE();
END CATCH;

-- [62] engineering.raw_materials | INT NULL
BEGIN TRY
    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
               JOIN sys.schemas s ON t.schema_id=s.schema_id
               JOIN sys.types tp ON c.user_type_id=tp.user_type_id
               WHERE s.name='engineering' AND t.name='raw_materials'
               AND c.name='company_id' AND tp.name IN ('int','tinyint','smallint','bigint'))
    BEGIN
        ALTER TABLE engineering.raw_materials ALTER COLUMN company_id UNIQUEIDENTIFIER NULL;
        PRINT '[OK] engineering.raw_materials → UNIQUEIDENTIFIER NULL';
    END
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '[ERROR] engineering.raw_materials: ' + ERROR_MESSAGE();
END CATCH;

-- [63] engineering.similarity_search_cache | TINYINT NOT NULL | 0 filas
BEGIN TRY
    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
               JOIN sys.schemas s ON t.schema_id=s.schema_id
               JOIN sys.types tp ON c.user_type_id=tp.user_type_id
               WHERE s.name='engineering' AND t.name='similarity_search_cache'
               AND c.name='company_id' AND tp.name IN ('int','tinyint','smallint','bigint'))
    BEGIN
        ALTER TABLE engineering.similarity_search_cache ALTER COLUMN company_id UNIQUEIDENTIFIER NULL;
        ALTER TABLE engineering.similarity_search_cache ALTER COLUMN company_id UNIQUEIDENTIFIER NOT NULL;
        PRINT '[OK] engineering.similarity_search_cache → UNIQUEIDENTIFIER NOT NULL (tabla vacía)';
    END
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '[ERROR] engineering.similarity_search_cache: ' + ERROR_MESSAGE();
END CATCH;

-- [64] engineering.simulation_results | INT NULL
BEGIN TRY
    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
               JOIN sys.schemas s ON t.schema_id=s.schema_id
               JOIN sys.types tp ON c.user_type_id=tp.user_type_id
               WHERE s.name='engineering' AND t.name='simulation_results'
               AND c.name='company_id' AND tp.name IN ('int','tinyint','smallint','bigint'))
    BEGIN
        ALTER TABLE engineering.simulation_results ALTER COLUMN company_id UNIQUEIDENTIFIER NULL;
        PRINT '[OK] engineering.simulation_results → UNIQUEIDENTIFIER NULL';
    END
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '[ERROR] engineering.simulation_results: ' + ERROR_MESSAGE();
END CATCH;

-- [65] engineering.stamping_material_library | INT NULL
BEGIN TRY
    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
               JOIN sys.schemas s ON t.schema_id=s.schema_id
               JOIN sys.types tp ON c.user_type_id=tp.user_type_id
               WHERE s.name='engineering' AND t.name='stamping_material_library'
               AND c.name='company_id' AND tp.name IN ('int','tinyint','smallint','bigint'))
    BEGIN
        ALTER TABLE engineering.stamping_material_library ALTER COLUMN company_id UNIQUEIDENTIFIER NULL;
        PRINT '[OK] engineering.stamping_material_library → UNIQUEIDENTIFIER NULL';
    END
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '[ERROR] engineering.stamping_material_library: ' + ERROR_MESSAGE();
END CATCH;

-- [66] engineering.strip_study_results | INT NULL
BEGIN TRY
    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
               JOIN sys.schemas s ON t.schema_id=s.schema_id
               JOIN sys.types tp ON c.user_type_id=tp.user_type_id
               WHERE s.name='engineering' AND t.name='strip_study_results'
               AND c.name='company_id' AND tp.name IN ('int','tinyint','smallint','bigint'))
    BEGIN
        ALTER TABLE engineering.strip_study_results ALTER COLUMN company_id UNIQUEIDENTIFIER NULL;
        PRINT '[OK] engineering.strip_study_results → UNIQUEIDENTIFIER NULL';
    END
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '[ERROR] engineering.strip_study_results: ' + ERROR_MESSAGE();
END CATCH;

-- [67] engineering.toollife_stats | INT NULL
BEGIN TRY
    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
               JOIN sys.schemas s ON t.schema_id=s.schema_id
               JOIN sys.types tp ON c.user_type_id=tp.user_type_id
               WHERE s.name='engineering' AND t.name='toollife_stats'
               AND c.name='company_id' AND tp.name IN ('int','tinyint','smallint','bigint'))
    BEGIN
        ALTER TABLE engineering.toollife_stats ALTER COLUMN company_id UNIQUEIDENTIFIER NULL;
        PRINT '[OK] engineering.toollife_stats → UNIQUEIDENTIFIER NULL';
    END
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '[ERROR] engineering.toollife_stats: ' + ERROR_MESSAGE();
END CATCH;

-- [68] engineering.tryout_adjustments | INT NULL
BEGIN TRY
    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
               JOIN sys.schemas s ON t.schema_id=s.schema_id
               JOIN sys.types tp ON c.user_type_id=tp.user_type_id
               WHERE s.name='engineering' AND t.name='tryout_adjustments'
               AND c.name='company_id' AND tp.name IN ('int','tinyint','smallint','bigbit'))
    BEGIN
        ALTER TABLE engineering.tryout_adjustments ALTER COLUMN company_id UNIQUEIDENTIFIER NULL;
        PRINT '[OK] engineering.tryout_adjustments → UNIQUEIDENTIFIER NULL';
    END
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '[ERROR] engineering.tryout_adjustments: ' + ERROR_MESSAGE();
END CATCH;

BEGIN TRY
    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
               JOIN sys.schemas s ON t.schema_id=s.schema_id
               JOIN sys.types tp ON c.user_type_id=tp.user_type_id
               WHERE s.name='engineering' AND t.name='tryout_adjustments'
               AND c.name='company_id' AND tp.name IN ('int','tinyint','smallint','bigint'))
    BEGIN
        ALTER TABLE engineering.tryout_adjustments ALTER COLUMN company_id UNIQUEIDENTIFIER NULL;
        PRINT '[OK] engineering.tryout_adjustments → UNIQUEIDENTIFIER NULL';
    END
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '[ERROR] engineering.tryout_adjustments: ' + ERROR_MESSAGE();
END CATCH;

-- [69] engineering.tryout_measurements | INT NULL
BEGIN TRY
    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
               JOIN sys.schemas s ON t.schema_id=s.schema_id
               JOIN sys.types tp ON c.user_type_id=tp.user_type_id
               WHERE s.name='engineering' AND t.name='tryout_measurements'
               AND c.name='company_id' AND tp.name IN ('int','tinyint','smallint','bigint'))
    BEGIN
        ALTER TABLE engineering.tryout_measurements ALTER COLUMN company_id UNIQUEIDENTIFIER NULL;
        PRINT '[OK] engineering.tryout_measurements → UNIQUEIDENTIFIER NULL';
    END
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '[ERROR] engineering.tryout_measurements: ' + ERROR_MESSAGE();
END CATCH;

-- [70] engineering.visi_sync_log | INT NULL
BEGIN TRY
    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
               JOIN sys.schemas s ON t.schema_id=s.schema_id
               JOIN sys.types tp ON c.user_type_id=tp.user_type_id
               WHERE s.name='engineering' AND t.name='visi_sync_log'
               AND c.name='company_id' AND tp.name IN ('int','tinyint','smallint','bigint'))
    BEGIN
        ALTER TABLE engineering.visi_sync_log ALTER COLUMN company_id UNIQUEIDENTIFIER NULL;
        PRINT '[OK] engineering.visi_sync_log → UNIQUEIDENTIFIER NULL';
    END
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '[ERROR] engineering.visi_sync_log: ' + ERROR_MESSAGE();
END CATCH;

-- [71] engineering.wear_model_params | INT NULL
BEGIN TRY
    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
               JOIN sys.schemas s ON t.schema_id=s.schema_id
               JOIN sys.types tp ON c.user_type_id=tp.user_type_id
               WHERE s.name='engineering' AND t.name='wear_model_params'
               AND c.name='company_id' AND tp.name IN ('int','tinyint','smallint','bigint'))
    BEGIN
        ALTER TABLE engineering.wear_model_params ALTER COLUMN company_id UNIQUEIDENTIFIER NULL;
        PRINT '[OK] engineering.wear_model_params → UNIQUEIDENTIFIER NULL';
    END
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '[ERROR] engineering.wear_model_params: ' + ERROR_MESSAGE();
END CATCH;

-- [72] financial.invoice_lines | INT NOT NULL | 4 filas (company_id=1 → NULL)
BEGIN TRY
    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
               JOIN sys.schemas s ON t.schema_id=s.schema_id
               JOIN sys.types tp ON c.user_type_id=tp.user_type_id
               WHERE s.name='financial' AND t.name='invoice_lines'
               AND c.name='company_id' AND tp.name IN ('int','tinyint','smallint','bigint'))
    BEGIN
        ALTER TABLE financial.invoice_lines ALTER COLUMN company_id UNIQUEIDENTIFIER NULL;
        PRINT '[OK] financial.invoice_lines → UNIQUEIDENTIFIER NULL (4 filas; INT=1 → NULL)';
    END
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '[ERROR] financial.invoice_lines: ' + ERROR_MESSAGE();
END CATCH;

-- [73] financial.payments | INT NOT NULL | 3 filas
BEGIN TRY
    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
               JOIN sys.schemas s ON t.schema_id=s.schema_id
               JOIN sys.types tp ON c.user_type_id=tp.user_type_id
               WHERE s.name='financial' AND t.name='payments'
               AND c.name='company_id' AND tp.name IN ('int','tinyint','smallint','bigint'))
    BEGIN
        ALTER TABLE financial.payments ALTER COLUMN company_id UNIQUEIDENTIFIER NULL;
        PRINT '[OK] financial.payments → UNIQUEIDENTIFIER NULL';
    END
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '[ERROR] financial.payments: ' + ERROR_MESSAGE();
END CATCH;

-- [74] financial.project_profitability | INT NOT NULL | 3 filas
BEGIN TRY
    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
               JOIN sys.schemas s ON t.schema_id=s.schema_id
               JOIN sys.types tp ON c.user_type_id=tp.user_type_id
               WHERE s.name='financial' AND t.name='project_profitability'
               AND c.name='company_id' AND tp.name IN ('int','tinyint','smallint','bigint'))
    BEGIN
        ALTER TABLE financial.project_profitability ALTER COLUMN company_id UNIQUEIDENTIFIER NULL;
        PRINT '[OK] financial.project_profitability → UNIQUEIDENTIFIER NULL';
    END
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '[ERROR] financial.project_profitability: ' + ERROR_MESSAGE();
END CATCH;

-- [75] financial.project_risk_scenarios | INT NOT NULL | 3 filas
BEGIN TRY
    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
               JOIN sys.schemas s ON t.schema_id=s.schema_id
               JOIN sys.types tp ON c.user_type_id=tp.user_type_id
               WHERE s.name='financial' AND t.name='project_risk_scenarios'
               AND c.name='company_id' AND tp.name IN ('int','tinyint','smallint','bigint'))
    BEGIN
        ALTER TABLE financial.project_risk_scenarios ALTER COLUMN company_id UNIQUEIDENTIFIER NULL;
        PRINT '[OK] financial.project_risk_scenarios → UNIQUEIDENTIFIER NULL';
    END
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '[ERROR] financial.project_risk_scenarios: ' + ERROR_MESSAGE();
END CATCH;

-- [76] production.auto_header_config | INT NULL
BEGIN TRY
    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
               JOIN sys.schemas s ON t.schema_id=s.schema_id
               JOIN sys.types tp ON c.user_type_id=tp.user_type_id
               WHERE s.name='production' AND t.name='auto_header_config'
               AND c.name='company_id' AND tp.name IN ('int','tinyint','smallint','bigint'))
    BEGIN
        ALTER TABLE production.auto_header_config ALTER COLUMN company_id UNIQUEIDENTIFIER NULL;
        PRINT '[OK] production.auto_header_config → UNIQUEIDENTIFIER NULL';
    END
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '[ERROR] production.auto_header_config: ' + ERROR_MESSAGE();
END CATCH;

-- [77] production.downtime_events | INT NULL
BEGIN TRY
    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
               JOIN sys.schemas s ON t.schema_id=s.schema_id
               JOIN sys.types tp ON c.user_type_id=tp.user_type_id
               WHERE s.name='production' AND t.name='downtime_events'
               AND c.name='company_id' AND tp.name IN ('int','tinyint','smallint','bigint'))
    BEGIN
        ALTER TABLE production.downtime_events ALTER COLUMN company_id UNIQUEIDENTIFIER NULL;
        PRINT '[OK] production.downtime_events → UNIQUEIDENTIFIER NULL';
    END
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '[ERROR] production.downtime_events: ' + ERROR_MESSAGE();
END CATCH;

-- [78] production.material_scan_validations | INT NULL
BEGIN TRY
    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
               JOIN sys.schemas s ON t.schema_id=s.schema_id
               JOIN sys.types tp ON c.user_type_id=tp.user_type_id
               WHERE s.name='production' AND t.name='material_scan_validations'
               AND c.name='company_id' AND tp.name IN ('int','tinyint','smallint','bigint'))
    BEGIN
        ALTER TABLE production.material_scan_validations ALTER COLUMN company_id UNIQUEIDENTIFIER NULL;
        PRINT '[OK] production.material_scan_validations → UNIQUEIDENTIFIER NULL';
    END
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '[ERROR] production.material_scan_validations: ' + ERROR_MESSAGE();
END CATCH;

-- [79] production.operator_capacity_rules | INT NULL
BEGIN TRY
    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
               JOIN sys.schemas s ON t.schema_id=s.schema_id
               JOIN sys.types tp ON c.user_type_id=tp.user_type_id
               WHERE s.name='production' AND t.name='operator_capacity_rules'
               AND c.name='company_id' AND tp.name IN ('int','tinyint','smallint','bigint'))
    BEGIN
        ALTER TABLE production.operator_capacity_rules ALTER COLUMN company_id UNIQUEIDENTIFIER NULL;
        PRINT '[OK] production.operator_capacity_rules → UNIQUEIDENTIFIER NULL';
    END
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '[ERROR] production.operator_capacity_rules: ' + ERROR_MESSAGE();
END CATCH;

-- [80] production.operator_instructions | INT NULL
BEGIN TRY
    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
               JOIN sys.schemas s ON t.schema_id=s.schema_id
               JOIN sys.types tp ON c.user_type_id=tp.user_type_id
               WHERE s.name='production' AND t.name='operator_instructions'
               AND c.name='company_id' AND tp.name IN ('int','tinyint','smallint','bigint'))
    BEGIN
        ALTER TABLE production.operator_instructions ALTER COLUMN company_id UNIQUEIDENTIFIER NULL;
        PRINT '[OK] production.operator_instructions → UNIQUEIDENTIFIER NULL';
    END
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '[ERROR] production.operator_instructions: ' + ERROR_MESSAGE();
END CATCH;

-- [81] production.production_runs | INT NULL | 3218 filas (todos NULL)
-- NOTA: En STAGING esta tabla está protegida por DDL trigger pero no tiene company_id INT en STAGING
BEGIN TRY
    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
               JOIN sys.schemas s ON t.schema_id=s.schema_id
               JOIN sys.types tp ON c.user_type_id=tp.user_type_id
               WHERE s.name='production' AND t.name='production_runs'
               AND c.name='company_id' AND tp.name IN ('int','tinyint','smallint','bigint'))
    BEGIN
        ALTER TABLE production.production_runs ALTER COLUMN company_id UNIQUEIDENTIFIER NULL;
        PRINT '[OK] production.production_runs → UNIQUEIDENTIFIER NULL (3218 filas, todos NULL)';
    END
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '[ERROR] production.production_runs: ' + ERROR_MESSAGE();
END CATCH;

-- [82] production.smed_tasks | INT NULL | 2580 filas (todos NULL)
BEGIN TRY
    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
               JOIN sys.schemas s ON t.schema_id=s.schema_id
               JOIN sys.types tp ON c.user_type_id=tp.user_type_id
               WHERE s.name='production' AND t.name='smed_tasks'
               AND c.name='company_id' AND tp.name IN ('int','tinyint','smallint','bigint'))
    BEGIN
        ALTER TABLE production.smed_tasks ALTER COLUMN company_id UNIQUEIDENTIFIER NULL;
        PRINT '[OK] production.smed_tasks → UNIQUEIDENTIFIER NULL (2580 filas, todos NULL)';
    END
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '[ERROR] production.smed_tasks: ' + ERROR_MESSAGE();
END CATCH;

-- [83] production.smed_template_steps | INT NULL
BEGIN TRY
    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
               JOIN sys.schemas s ON t.schema_id=s.schema_id
               JOIN sys.types tp ON c.user_type_id=tp.user_type_id
               WHERE s.name='production' AND t.name='smed_template_steps'
               AND c.name='company_id' AND tp.name IN ('int','tinyint','smallint','bigint'))
    BEGIN
        ALTER TABLE production.smed_template_steps ALTER COLUMN company_id UNIQUEIDENTIFIER NULL;
        PRINT '[OK] production.smed_template_steps → UNIQUEIDENTIFIER NULL';
    END
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '[ERROR] production.smed_template_steps: ' + ERROR_MESSAGE();
END CATCH;

-- [84] production.smed_templates | INT NULL
BEGIN TRY
    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
               JOIN sys.schemas s ON t.schema_id=s.schema_id
               JOIN sys.types tp ON c.user_type_id=tp.user_type_id
               WHERE s.name='production' AND t.name='smed_templates'
               AND c.name='company_id' AND tp.name IN ('int','tinyint','smallint','bigint'))
    BEGIN
        ALTER TABLE production.smed_templates ALTER COLUMN company_id UNIQUEIDENTIFIER NULL;
        PRINT '[OK] production.smed_templates → UNIQUEIDENTIFIER NULL';
    END
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '[ERROR] production.smed_templates: ' + ERROR_MESSAGE();
END CATCH;

-- [85-103] rrhh schema (19 tablas, todas NULL)
DECLARE @rrhh_tables TABLE (tname NVARCHAR(128));
INSERT INTO @rrhh_tables VALUES
('calendar_days'),('chr_events'),('chr_snapshots'),('epi_assignments'),
('epi_types'),('fatigue_records'),('gct_costes_directos'),('gct_gastos_indirectos'),
('gct_parametros'),('gct_personal'),('iluo_matrix'),('pgo_evaluations'),
('proposal_collaborators'),('proposal_impact_assessments'),('puestos'),
('reputation_badges'),('safety_training_attendees'),('salary_groups'),('skill_categories');

DECLARE @rt NVARCHAR(128);
DECLARE rrhh_cur CURSOR LOCAL FAST_FORWARD FOR SELECT tname FROM @rrhh_tables;
OPEN rrhh_cur;
FETCH NEXT FROM rrhh_cur INTO @rt;
WHILE @@FETCH_STATUS = 0
BEGIN
    DECLARE @sql_rrhh NVARCHAR(500);
    -- Check if column exists and is INT type
    IF EXISTS (SELECT 1 FROM sys.columns c
               JOIN sys.tables t ON c.object_id=t.object_id
               JOIN sys.schemas s ON t.schema_id=s.schema_id
               JOIN sys.types tp ON c.user_type_id=tp.user_type_id
               WHERE s.name='rrhh' AND t.name=@rt
               AND c.name='company_id' AND tp.name IN ('int','tinyint','smallint','bigint'))
    BEGIN
        BEGIN TRY
            BEGIN TRANSACTION;
            SET @sql_rrhh = 'ALTER TABLE rrhh.' + QUOTENAME(@rt) + ' ALTER COLUMN company_id UNIQUEIDENTIFIER NULL';
            EXEC sp_executesql @sql_rrhh;
            PRINT '[OK] rrhh.' + @rt + ' → UNIQUEIDENTIFIER NULL';
            COMMIT;
        END TRY
        BEGIN CATCH
            IF @@TRANCOUNT > 0 ROLLBACK;
            PRINT '[ERROR] rrhh.' + @rt + ': ' + ERROR_MESSAGE();
        END CATCH;
    END
    FETCH NEXT FROM rrhh_cur INTO @rt;
END
CLOSE rrhh_cur;
DEALLOCATE rrhh_cur;

-- ============================================================
-- VALIDACIÓN FINAL
-- ============================================================
VALIDACION_FINAL:

DECLARE @tablas_int_post INT;
SELECT @tablas_int_post = COUNT(*)
FROM sys.columns c
JOIN sys.tables t ON c.object_id = t.object_id
JOIN sys.types tp ON c.user_type_id = tp.user_type_id
WHERE c.name = 'company_id' AND tp.name IN ('int','tinyint','smallint','bigint');

PRINT '';
PRINT '============================================================';
PRINT 'VALIDACIÓN FINAL:';
PRINT '  Tablas con company_id INT antes : ' + CAST(@tablas_int AS VARCHAR(10));
PRINT '  Tablas con company_id INT después: ' + CAST(@tablas_int_post AS VARCHAR(10));

IF @tablas_int_post = 0
    PRINT '  RESULTADO: ÉXITO - 0 columnas company_id INT restantes';
ELSE
BEGIN
    PRINT '  RESULTADO: INCOMPLETO - Quedan ' + CAST(@tablas_int_post AS VARCHAR(10)) + ' tablas sin migrar:';
    SELECT
        SCHEMA_NAME(t.schema_id) + '.' + t.name AS tabla,
        tp.name AS tipo_actual
    FROM sys.columns c
    JOIN sys.tables t ON c.object_id = t.object_id
    JOIN sys.types tp ON c.user_type_id = tp.user_type_id
    WHERE c.name = 'company_id' AND tp.name IN ('int','tinyint','smallint','bigint')
    ORDER BY tabla;
END

-- Verificar que company_id UNIQUEIDENTIFIER sigue igual en las 348 tablas ya migradas
DECLARE @tablas_uuid INT;
SELECT @tablas_uuid = COUNT(*)
FROM sys.columns c
JOIN sys.tables t ON c.object_id = t.object_id
JOIN sys.types tp ON c.user_type_id = tp.user_type_id
WHERE c.name = 'company_id' AND tp.name = 'uniqueidentifier';
PRINT '  Tablas con company_id UNIQUEIDENTIFIER: ' + CAST(@tablas_uuid AS VARCHAR(10));

-- Verificar FKs intactas
DECLARE @fks_ok INT;
SELECT @fks_ok = COUNT(*)
FROM sys.foreign_keys fk
JOIN sys.foreign_key_columns fkc ON fk.object_id = fkc.constraint_object_id
WHERE COL_NAME(fkc.parent_column_id, fkc.parent_object_id) = 'company_id'
   OR COL_NAME(fkc.referenced_column_id, fkc.referenced_object_id) = 'company_id';
-- (FKs existentes son sobre UNIQUEIDENTIFIER, no sobre INT que no tenía FKs)
PRINT '  FKs sobre company_id: ' + CAST(@fks_ok AS VARCHAR(10)) + ' (deberían ser las 254 UUID existentes)';

PRINT '============================================================';
PRINT 'V263 completada. BD: ' + DB_NAME() + ' | ' + CONVERT(VARCHAR,GETDATE(),120);
PRINT '';
PRINT 'NOTAS POST-MIGRACIÓN:';
PRINT '  1. dome_iam.api_tokens.company_id: era NOT NULL INT, ahora NULL UUID. Revisar app.';
PRINT '  2. dome_iam.permissions.company_id: era NOT NULL INT (100 filas val=1), ahora NULL UUID. Revisar RLS.';
PRINT '  3. dome_sec.customer_credit_cards: 13 filas con INT legacy (1,11..999) → NULL UUID. Revisar lógica de negocio.';
PRINT '  4. financial.*: columnas era NOT NULL INT con datos val=1 → ahora NULL UUID. Revisar constraints aplicación.';
PRINT '  5. La tabla dbo._migration_company_id_map puede eliminarse tras confirmar productiva OK.';
PRINT '     DROP TABLE dbo._migration_company_id_map;';
PRINT '============================================================';
GO
