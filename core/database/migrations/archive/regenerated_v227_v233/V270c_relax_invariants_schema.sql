-- V270c: Relajar schema dbo.business_invariants para admitir realidad operativa
--   - verification_query: NULLABLE (políticas humanas sin query automática)
--   - category CHECK: ampliar con las 12 categorías reales de STAGING
-- Cierra realidad: no todas las invariantes son SQL-verificables.

SET NOCOUNT ON;
USE PaverBD;
GO

PRINT '=== V270c: Relax schema business_invariants ===';
GO

-- 1. verification_query → NULLABLE
ALTER TABLE dbo.business_invariants ALTER COLUMN verification_query NVARCHAR(MAX) NULL;
PRINT 'OK: verification_query NULLABLE';
GO

-- 2. CHECK category: drop existing + add ampliado
DECLARE @ck_name SYSNAME;
SELECT @ck_name = name FROM sys.check_constraints
 WHERE parent_object_id = OBJECT_ID('dbo.business_invariants')
   AND name LIKE 'CK_business_invariants_category';
IF @ck_name IS NOT NULL
    EXEC('ALTER TABLE dbo.business_invariants DROP CONSTRAINT [' + @ck_name + ']');

ALTER TABLE dbo.business_invariants ADD CONSTRAINT CK_business_invariants_category
    CHECK (category IN (
        -- categorías originales
        'production','quality','safety','financial','audit','rls','operations','engineering','rrhh','sustainability','security',
        -- categorías reales presentes en STAGING (V261)
        'arquitectura','calidad','compliance','financiero','gdpr','iluo','iot','mantenimiento','recambios','seguridad','tiempo','triple_check'
    ));
PRINT 'OK: CK_business_invariants_category ampliado (23 categorías)';
GO

-- 3. Ajustar SP sp_verify_all_invariants para skip invariantes sin query
CREATE OR ALTER PROCEDURE dbo.sp_verify_all_invariants
    @only_active BIT = 1,
    @severity_filter VARCHAR(20) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @results TABLE (
        invariant_code VARCHAR(20),
        invariant_name NVARCHAR(200),
        category VARCHAR(50),
        severity VARCHAR(20),
        violations INT,
        status VARCHAR(20),
        error_message NVARCHAR(2000)
    );

    DECLARE @code VARCHAR(20), @name NVARCHAR(200), @cat VARCHAR(50),
            @sev VARCHAR(20), @q NVARCHAR(MAX);
    DECLARE @violations INT;

    DECLARE cur CURSOR LOCAL FAST_FORWARD FOR
        SELECT code, name, category, violation_severity, verification_query
        FROM dbo.business_invariants
        WHERE (@only_active = 0 OR is_active = 1)
          AND (@severity_filter IS NULL OR violation_severity = @severity_filter);

    OPEN cur;
    FETCH NEXT FROM cur INTO @code, @name, @cat, @sev, @q;

    WHILE @@FETCH_STATUS = 0
    BEGIN
        IF @q IS NULL OR LTRIM(RTRIM(@q)) = ''
        BEGIN
            -- Invariante sin query automática → marcar MANUAL_POLICY
            INSERT INTO @results VALUES (@code, @name, @cat, @sev, NULL, 'MANUAL_POLICY', N'Invariante de política humana (sin query)');
        END
        ELSE
        BEGIN
            BEGIN TRY
                DECLARE @sql NVARCHAR(MAX) = N'SET @v = (' + @q + N')';
                EXEC sp_executesql @sql, N'@v INT OUTPUT', @v = @violations OUTPUT;
                INSERT INTO @results VALUES (
                    @code, @name, @cat, @sev, @violations,
                    CASE WHEN @violations = 0 THEN 'OK' ELSE 'VIOLATED' END,
                    NULL
                );
            END TRY
            BEGIN CATCH
                INSERT INTO @results VALUES (
                    @code, @name, @cat, @sev, -1, 'ERROR',
                    LEFT(ERROR_MESSAGE(), 2000)
                );
            END CATCH
        END

        FETCH NEXT FROM cur INTO @code, @name, @cat, @sev, @q;
    END

    CLOSE cur;
    DEALLOCATE cur;

    SELECT * FROM @results ORDER BY
        CASE status WHEN 'ERROR' THEN 0 WHEN 'VIOLATED' THEN 1 WHEN 'MANUAL_POLICY' THEN 3 ELSE 2 END,
        CASE severity WHEN 'critical' THEN 0 WHEN 'high' THEN 1 WHEN 'medium' THEN 2 ELSE 3 END,
        invariant_code;
END
GO

PRINT 'OK: sp_verify_all_invariants actualizado (admite MANUAL_POLICY)';
GO

PRINT '=== V270c COMPLETADA ===';
GO
