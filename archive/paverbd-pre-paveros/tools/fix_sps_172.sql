SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

CREATE PROCEDURE maintenance.sp_archive_old_data
    @retention_years INT = 7,
    @batch_size INT = 10000,
    @dry_run BIT = 1
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @cutoff DATETIME2(3) = DATEADD(YEAR, -@retention_years, SYSUTCDATETIME());
    DECLARE @archived_audit INT = 0, @archived_ptl INT = 0, @archived_oee INT = 0;

    PRINT 'Archivado de datos anteriores a ' + CONVERT(VARCHAR, @cutoff, 120);

    SELECT @archived_audit = COUNT(*) FROM maintenance.audit_ledger WHERE performed_at < @cutoff;
    IF @dry_run = 0 AND @archived_audit > 0
    BEGIN
        INSERT INTO maintenance.audit_ledger_archive (row_id, id, table_name, operation, performed_by, performed_at, old_values, new_values, integrity_hash)
        SELECT TOP(@batch_size) row_id, id, table_name, action, performed_by, performed_at, old_values, new_values, integrity_hash
        FROM maintenance.audit_ledger WHERE performed_at < @cutoff ORDER BY row_id;
        DELETE TOP(@batch_size) FROM maintenance.audit_ledger WHERE performed_at < @cutoff;
    END
    PRINT '  audit_ledger: ' + CAST(@archived_audit AS VARCHAR) + ' registros';

    SELECT @archived_ptl = COUNT(*) FROM maintenance.phase_time_logs WHERE created_at < @cutoff;
    IF @dry_run = 0 AND @archived_ptl > 0
    BEGIN
        INSERT INTO maintenance.phase_time_logs_archive (row_id, id, phase_id, operator_id, start_time, end_time, duration_minutes, created_at)
        SELECT TOP(@batch_size) row_id, id, of_component_phase_id, operator_id, started_at, ended_at, duration_minutes, created_at
        FROM maintenance.phase_time_logs WHERE created_at < @cutoff ORDER BY row_id;
        DELETE TOP(@batch_size) FROM maintenance.phase_time_logs WHERE created_at < @cutoff;
    END
    PRINT '  phase_time_logs: ' + CAST(@archived_ptl AS VARCHAR) + ' registros';

    SELECT @archived_oee = COUNT(*) FROM telemetry.oee_shifts WHERE shift_date < CAST(@cutoff AS DATE);
    IF @dry_run = 0 AND @archived_oee > 0
    BEGIN
        INSERT INTO telemetry.oee_shifts_archive (id, machine_id, shift_date, shift_number, oee_pct, availability_pct, performance_pct, quality_pct, total_strokes, good_parts)
        SELECT TOP(@batch_size) id, machine_id, shift_date, shift_number, oee_pct, availability_pct, performance_pct, quality_pct, total_strokes, good_parts
        FROM telemetry.oee_shifts WHERE shift_date < CAST(@cutoff AS DATE) ORDER BY shift_date;
        DELETE TOP(@batch_size) FROM telemetry.oee_shifts WHERE shift_date < CAST(@cutoff AS DATE);
    END
    PRINT '  oee_shifts: ' + CAST(@archived_oee AS VARCHAR) + ' registros';

    PRINT 'Total: ' + CAST(@archived_audit + @archived_ptl + @archived_oee AS VARCHAR);

    IF @dry_run = 0
        INSERT INTO maintenance.MAINTENANCE_LOG (operation_type, notes, tables_affected, errors_found)
        VALUES ('archive', 'sp_archive_old_data ret=' + CAST(@retention_years AS VARCHAR), @archived_audit + @archived_ptl + @archived_oee, 0);
END;
GO

CREATE PROCEDURE maintenance.sp_extend_partitions
    @years_ahead INT = 5
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @max_year INT = YEAR(SYSUTCDATETIME()) + @years_ahead;
    DECLARE @y INT = YEAR(SYSUTCDATETIME()) + 1;

    WHILE @y <= @max_year
    BEGIN
        BEGIN TRY
            DECLARE @b7 DATETIME2(7) = DATEFROMPARTS(@y, 1, 1);
            ALTER PARTITION FUNCTION pf_annual_datetime2() SPLIT RANGE (@b7);
        END TRY
        BEGIN CATCH END CATCH

        BEGIN TRY
            DECLARE @b3 DATETIME2(3) = DATEFROMPARTS(@y, 1, 1);
            ALTER PARTITION FUNCTION pf_annual_dt2_3() SPLIT RANGE (@b3);
        END TRY
        BEGIN CATCH END CATCH

        BEGIN TRY
            DECLARE @b0 DATETIME2(0) = DATEFROMPARTS(@y, 1, 1);
            ALTER PARTITION FUNCTION pf_annual_dt2_0() SPLIT RANGE (@b0);
        END TRY
        BEGIN CATCH END CATCH

        SET @y = @y + 1;
    END

    PRINT 'Particiones extendidas hasta ' + CAST(@max_year AS VARCHAR);

    INSERT INTO maintenance.MAINTENANCE_LOG (operation_type, notes, tables_affected, errors_found)
    VALUES ('partition_extend', 'sp_extend_partitions ahead=' + CAST(@years_ahead AS VARCHAR), 0, 0);
END;
GO
