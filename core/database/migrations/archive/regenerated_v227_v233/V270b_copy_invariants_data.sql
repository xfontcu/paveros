-- V270b: Copiar 30 invariantes desde STAGING → PRODUCTIVA
-- Idempotente: usa sp_upsert_invariant para insert-or-update por code
-- Requiere V270 aplicada previamente.

SET NOCOUNT ON;
USE PaverBD;
GO

PRINT '=== V270b: Copiando invariantes STAGING → PRODUCTIVA ===';
GO

DECLARE @inserted INT = 0, @updated INT = 0, @errors INT = 0;
DECLARE @code VARCHAR(20), @name NVARCHAR(200), @desc NVARCHAR(2000),
        @cat VARCHAR(50), @ers VARCHAR(20), @bib NVARCHAR(200),
        @enf NVARCHAR(500), @q NVARCHAR(MAX), @sev VARCHAR(20);
DECLARE @existed BIT;

DECLARE cur CURSOR LOCAL FAST_FORWARD FOR
    SELECT code, name, description, category, ers_section, biblia_reference,
           enforcement_mechanism, verification_query, violation_severity
    FROM PaverBD_STAGING.dbo.business_invariants
    WHERE is_active = 1;

OPEN cur;
FETCH NEXT FROM cur INTO @code, @name, @desc, @cat, @ers, @bib, @enf, @q, @sev;

WHILE @@FETCH_STATUS = 0
BEGIN
    SET @existed = CASE WHEN EXISTS(SELECT 1 FROM dbo.business_invariants WHERE code=@code) THEN 1 ELSE 0 END;
    BEGIN TRY
        EXEC dbo.sp_upsert_invariant
            @code = @code, @name = @name, @description = @desc,
            @category = @cat, @ers_section = @ers, @biblia_reference = @bib,
            @enforcement_mechanism = @enf, @verification_query = @q,
            @violation_severity = @sev;
        IF @existed = 1 SET @updated = @updated + 1;
        ELSE SET @inserted = @inserted + 1;
    END TRY
    BEGIN CATCH
        SET @errors = @errors + 1;
        PRINT '[ERR ' + @code + ']: ' + LEFT(ERROR_MESSAGE(), 200);
    END CATCH

    FETCH NEXT FROM cur INTO @code, @name, @desc, @cat, @ers, @bib, @enf, @q, @sev;
END
CLOSE cur;
DEALLOCATE cur;

PRINT '';
PRINT 'Insertadas: ' + CAST(@inserted AS VARCHAR);
PRINT 'Actualizadas: ' + CAST(@updated AS VARCHAR);
PRINT 'Errores: ' + CAST(@errors AS VARCHAR);
GO

PRINT '';
PRINT '=== Estado final ===';
SELECT category, COUNT(*) AS invariantes, MIN(violation_severity) AS max_severidad
FROM dbo.business_invariants
WHERE is_active = 1
GROUP BY category
ORDER BY category;

PRINT '';
PRINT '=== Verificación contra BD real (primer pase) ===';
EXEC dbo.sp_verify_all_invariants;
GO

PRINT '=== V270b COMPLETADA ===';
GO
