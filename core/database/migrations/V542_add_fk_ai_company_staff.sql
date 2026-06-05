-- ============================================================================
-- V542 — ADD FK ai.* referencial (company_id + staff_id + reviewed_by)
-- ============================================================================
-- Bug 10 Sonnet BD inventario: 10 tablas ai.* aisladas sin FK referencial.
--
-- Fix Solo Aditivo seguro:
--   company_id → box00_adn.companies(id)  — 12 tablas multi-tenant
--   staff_id   → box00_adn.staff(id)      — spoken_responses
--   reviewed_by/trained_by → box00_adn.staff(id) — audit_anomalies, predictive_models
--
-- Skip: entity_id/target_entity_id/external_*/message_id — polimórficas o
-- referencias inter-sistema, requieren diseño dedicado.
--
-- Estrategia: ADD CONSTRAINT WITH NOCHECK NOT FOR REPLICATION para evitar
-- validar rows existentes (que pueden tener UUIDs huérfanos seed/test).
-- Las INSERTS nuevas SÍ validarán.
-- ============================================================================

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET NOCOUNT ON;
GO

BEGIN TRY
    BEGIN TRAN V542_fk_ai;

    DECLARE @added INT = 0, @skipped INT = 0;
    DECLARE @sch SYSNAME, @tbl SYSNAME, @col SYSNAME, @ref SYSNAME, @ref_tbl SYSNAME, @sql NVARCHAR(MAX);

    DECLARE @targets TABLE (
        target_schema SYSNAME, target_table SYSNAME, target_col SYSNAME,
        ref_schema SYSNAME, ref_table SYSNAME
    );

    INSERT INTO @targets VALUES
        -- company_id → box00_adn.companies
        ('ai', 'audit_anomalies',          'company_id',  'box00_adn', 'companies'),
        ('ai', 'concilio_expert_opinions', 'company_id',  'box00_adn', 'companies'),
        ('ai', 'concilio_review_requests', 'company_id',  'box00_adn', 'companies'),
        ('ai', 'embedding_queue',          'company_id',  'box00_adn', 'companies'),
        ('ai', 'gdpr_purge_proposals',     'company_id',  'box00_adn', 'companies'),
        ('ai', 'index_create_proposals',   'company_id',  'box00_adn', 'companies'),
        ('ai', 'nl_sql_queries',           'company_id',  'box00_adn', 'companies'),
        ('ai', 'prediction_queue',         'company_id',  'box00_adn', 'companies'),
        ('ai', 'session_capture_state',    'company_id',  'box00_adn', 'companies'),
        ('ai', 'spoken_responses',         'company_id',  'box00_adn', 'companies'),
        ('ai', 'zero_typing_violations',   'company_id',  'box00_adn', 'companies'),
        -- staff_id / reviewed_by / trained_by → box00_adn.staff
        ('ai', 'audit_anomalies',          'reviewed_by', 'box00_adn', 'staff'),
        ('ai', 'spoken_responses',         'staff_id',    'box00_adn', 'staff'),
        ('ai', 'predictive_models',        'trained_by',  'box00_adn', 'staff');

    DECLARE c CURSOR LOCAL FAST_FORWARD FOR
        SELECT target_schema, target_table, target_col, ref_schema, ref_table FROM @targets;

    OPEN c;
    FETCH NEXT FROM c INTO @sch, @tbl, @col, @ref, @ref_tbl;
    WHILE @@FETCH_STATUS = 0
    BEGIN
        -- Skip si la tabla destino o columna no existe
        IF OBJECT_ID(@sch + '.' + @tbl) IS NULL OR
           NOT EXISTS (SELECT 1 FROM sys.columns c WHERE c.object_id=OBJECT_ID(@sch+'.'+@tbl) AND c.name=@col)
        BEGIN
            SET @skipped = @skipped + 1;
            GOTO next_fk;
        END

        -- Skip si ya existe FK desde esta columna
        IF EXISTS (
            SELECT 1 FROM sys.foreign_key_columns fkc
            JOIN sys.columns c ON c.object_id=fkc.parent_object_id AND c.column_id=fkc.parent_column_id
            WHERE fkc.parent_object_id=OBJECT_ID(@sch+'.'+@tbl) AND c.name=@col
        )
        BEGIN
            SET @skipped = @skipped + 1;
            GOTO next_fk;
        END

        SET @sql = N'ALTER TABLE [' + @sch + N'].[' + @tbl + N']
                     WITH NOCHECK ADD CONSTRAINT [FK_' + @tbl + N'_' + @col + N']
                     FOREIGN KEY ([' + @col + N']) REFERENCES [' + @ref + N'].[' + @ref_tbl + N']([id])';

        BEGIN TRY
            EXEC sp_executesql @sql;
            SET @added = @added + 1;
        END TRY
        BEGIN CATCH
            PRINT '   ! SKIP ai.' + @tbl + '.' + @col + ': ' + ERROR_MESSAGE();
            SET @skipped = @skipped + 1;
        END CATCH;

        next_fk:
        FETCH NEXT FROM c INTO @sch, @tbl, @col, @ref, @ref_tbl;
    END
    CLOSE c;
    DEALLOCATE c;

    COMMIT TRAN V542_fk_ai;
    PRINT '═══════════════════════════════════════════';
    PRINT '✅ V542 — FK ai.* añadidas: ' + CAST(@added AS varchar) + ' | skipped: ' + CAST(@skipped AS varchar);
    PRINT '═══════════════════════════════════════════';

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '❌ V542 FAIL: ' + ERROR_MESSAGE();
    THROW;
END CATCH;
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='542')
INSERT INTO dbo.migration_history
       (version, script_name, checksum, applied_by, applied_at, success,
        created_at, created_by, modified_at, modified_by)
VALUES ('542', 'V542_add_fk_ai_company_staff.sql', '__V542_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1,
        SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
GO
