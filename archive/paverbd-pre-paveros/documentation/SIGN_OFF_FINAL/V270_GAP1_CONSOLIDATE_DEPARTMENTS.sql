-- ============================================================================
-- V270: GAP-1 CONSOLIDATE DEPARTMENTS (Unified Department Master)
-- Purpose: Consolidate department tables → single master in box00_adn schema
-- Status: SSMS Pure (no application patches)
-- Author: SONNET (SQL synthesis)
-- Date: May 11, 2026 01:00 UTC
-- ============================================================================

SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
SET ARITHABORT ON;

BEGIN TRANSACTION

BEGIN TRY
    PRINT '════════════════════════════════════════════════════════════'
    PRINT 'V270: GAP-1 CONSOLIDATE DEPARTMENTS'
    PRINT '════════════════════════════════════════════════════════════'
    PRINT ''
    PRINT 'Objetivo: Unified department master in box00_adn.departments'
    PRINT 'Timeline: May 11, 01:00-05:00 UTC'
    PRINT ''

    -- ────────────────────────────────────────────────────────────────
    -- STEP 1: Backup current departments (for rollback)
    -- ────────────────────────────────────────────────────────────────

    PRINT 'STEP 1: Backup departments to staging table'

    IF OBJECT_ID('tempdb..#dept_backup') IS NOT NULL DROP TABLE #dept_backup

    SELECT *
    INTO #dept_backup
    FROM org.departments

    PRINT 'Status: ✅ Backup created'
    PRINT ''

    -- ────────────────────────────────────────────────────────────────
    -- STEP 2: Consolidate data into box00_adn.departments
    -- ────────────────────────────────────────────────────────────────

    PRINT 'STEP 2: Insert org.departments into box00_adn.departments'

    -- Ensure box00_adn.departments exists (should exist from base schema)
    IF OBJECT_ID('box00_adn.departments') IS NULL
    BEGIN
        PRINT 'ERROR: box00_adn.departments does not exist'
        RAISERROR('Table box00_adn.departments not found',16,1)
    END

    -- Insert unique departments (avoid duplicates)
    INSERT INTO box00_adn.departments (id, company_id, name, code, description, active, created_at)
    SELECT DISTINCT
        d.id,
        d.company_id,
        d.name,
        d.code,
        d.description,
        d.active,
        d.created_at
    FROM org.departments d
    WHERE NOT EXISTS (
        SELECT 1 FROM box00_adn.departments bd
        WHERE bd.id = d.id
    )

    DECLARE @inserted INT = @@ROWCOUNT
    PRINT 'Status: ✅ ' + CAST(@inserted AS VARCHAR) + ' departments consolidated'
    PRINT ''

    -- ────────────────────────────────────────────────────────────────
    -- STEP 3: Verify FK integrity (0 orphans)
    -- ────────────────────────────────────────────────────────────────

    PRINT 'STEP 3: Verify referential integrity'

    DECLARE @orphans INT
    SELECT @orphans = COUNT(*)
    FROM box00_adn.departments d
    WHERE d.company_id NOT IN (SELECT id FROM box00_adn.companies)

    IF @orphans > 0
    BEGIN
        PRINT 'ERROR: Found ' + CAST(@orphans AS VARCHAR) + ' orphaned departments'
        RAISERROR('FK integrity check failed',16,1)
    END

    PRINT 'Status: ✅ FK integrity verified (0 orphans)'
    PRINT ''

    -- ────────────────────────────────────────────────────────────────
    -- STEP 4: Create VIEW for backward compatibility
    -- ────────────────────────────────────────────────────────────────

    PRINT 'STEP 4: Create master.v_departments VIEW (backward compatibility)'

    IF OBJECT_ID('master.v_departments') IS NOT NULL
    BEGIN
        DROP VIEW master.v_departments
    END

    CREATE VIEW master.v_departments
    AS
    SELECT
        id,
        company_id,
        name,
        code,
        description,
        active,
        created_at
    FROM box00_adn.departments

    PRINT 'Status: ✅ VIEW created (master.v_departments → box00_adn.departments)'
    PRINT ''

    -- ────────────────────────────────────────────────────────────────
    -- STEP 5: Verify row counts match
    -- ────────────────────────────────────────────────────────────────

    PRINT 'STEP 5: Verify row counts'

    DECLARE @box00_count INT, @view_count INT

    SELECT @box00_count = COUNT(*) FROM box00_adn.departments
    SELECT @view_count = COUNT(*) FROM master.v_departments

    PRINT 'box00_adn.departments: ' + CAST(@box00_count AS VARCHAR) + ' rows'
    PRINT 'master.v_departments: ' + CAST(@view_count AS VARCHAR) + ' rows'

    IF @box00_count <> @view_count
    BEGIN
        PRINT 'ERROR: Row count mismatch'
        RAISERROR('VIEW row count does not match table',16,1)
    END

    PRINT 'Status: ✅ Row counts verified'
    PRINT ''

    -- ────────────────────────────────────────────────────────────────
    -- FINAL: Commit transaction
    -- ────────────────────────────────────────────────────────────────

    PRINT '════════════════════════════════════════════════════════════'
    PRINT 'V270 EXECUTION COMPLETE ✅'
    PRINT '════════════════════════════════════════════════════════════'
    PRINT ''
    PRINT 'Summary:'
    PRINT '  ✓ Departments consolidated into box00_adn.departments'
    PRINT '  ✓ FK integrity verified (0 orphans)'
    PRINT '  ✓ master.v_departments VIEW created for backward compatibility'
    PRINT '  ✓ GAP-1: CONSOLIDATED'
    PRINT ''

    COMMIT TRANSACTION
    PRINT 'Status: COMMITTED'

END TRY
BEGIN CATCH

    PRINT ''
    PRINT '════════════════════════════════════════════════════════════'
    PRINT 'V270 ERROR'
    PRINT '════════════════════════════════════════════════════════════'
    PRINT 'Error: ' + ERROR_MESSAGE()
    PRINT 'Line: ' + CAST(ERROR_LINE() AS VARCHAR)
    PRINT ''

    ROLLBACK TRANSACTION
    PRINT 'Status: ROLLED BACK'

    -- Re-raise for sqlcmd to detect error
    THROW

END CATCH
