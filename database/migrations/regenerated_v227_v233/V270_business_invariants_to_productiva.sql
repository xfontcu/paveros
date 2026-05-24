-- V270: Migrar dbo.business_invariants + sp_verify_all_invariants de STAGING a PRODUCTIVA
-- Cierra obsesiones de los expertos:
--   #1  Arquitecto BD — Normalización (BD documentada con sus invariantes)
--   #2  Científico de Datos — Calidad del Dato de Entrada
--   #38 ISO 25010 Calidad SW — Mantenibilidad a Largo Plazo
--   #19 QA Tester Forense — Escenario de Fallo (invariantes son tests in-prod)

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

PRINT '=== V270: business_invariants → PRODUCTIVA ===';
PRINT 'BD: ' + DB_NAME();
GO

-- 1. Tabla business_invariants
IF OBJECT_ID('dbo.business_invariants') IS NULL
BEGIN
    CREATE TABLE dbo.business_invariants (
        id                      UNIQUEIDENTIFIER NOT NULL DEFAULT NEWSEQUENTIALID(),
        code                    VARCHAR(20) NOT NULL,
        name                    NVARCHAR(200) NOT NULL,
        description             NVARCHAR(2000) NULL,
        category                VARCHAR(50) NOT NULL,        -- production | quality | safety | financial | audit | rls
        ers_section             VARCHAR(20) NULL,            -- referencia ERS Nexus-Stamping 4.0
        biblia_reference        NVARCHAR(200) NULL,          -- referencia a Biblia Páver Omega
        enforcement_mechanism   NVARCHAR(500) NOT NULL,      -- 'CHECK constraint' | 'Trigger X.Y' | 'SP Z' | 'App-level'
        verification_query      NVARCHAR(MAX) NOT NULL,      -- Query SELECT que devuelve COUNT de violaciones (0 = OK)
        violation_severity      VARCHAR(20) NOT NULL DEFAULT 'critical',  -- critical | high | medium | low
        is_active               BIT NOT NULL DEFAULT 1,
        created_at              DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
        CONSTRAINT PK_business_invariants PRIMARY KEY CLUSTERED (id),
        CONSTRAINT UQ_business_invariants_code UNIQUE (code),
        CONSTRAINT CK_business_invariants_category CHECK (category IN ('production','quality','safety','financial','audit','rls','operations','engineering','rrhh','sustainability','security')),
        CONSTRAINT CK_business_invariants_severity CHECK (violation_severity IN ('critical','high','medium','low'))
    );
    PRINT 'OK: dbo.business_invariants creada';
END
ELSE PRINT 'SKIP: dbo.business_invariants ya existe';
GO

-- 2. SP genérico para verificar todos los invariantes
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
        status VARCHAR(10),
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

        FETCH NEXT FROM cur INTO @code, @name, @cat, @sev, @q;
    END

    CLOSE cur;
    DEALLOCATE cur;

    SELECT * FROM @results ORDER BY
        CASE status WHEN 'ERROR' THEN 0 WHEN 'VIOLATED' THEN 1 ELSE 2 END,
        CASE severity WHEN 'critical' THEN 0 WHEN 'high' THEN 1 WHEN 'medium' THEN 2 ELSE 3 END,
        invariant_code;
END
GO

PRINT 'OK: dbo.sp_verify_all_invariants';
GO

-- 3. SP para insertar/actualizar invariantes desde STAGING (sync helper)
CREATE OR ALTER PROCEDURE dbo.sp_upsert_invariant
    @code VARCHAR(20),
    @name NVARCHAR(200),
    @description NVARCHAR(2000),
    @category VARCHAR(50),
    @ers_section VARCHAR(20) = NULL,
    @biblia_reference NVARCHAR(200) = NULL,
    @enforcement_mechanism NVARCHAR(500),
    @verification_query NVARCHAR(MAX),
    @violation_severity VARCHAR(20) = 'critical'
AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = @code)
        UPDATE dbo.business_invariants
           SET name = @name, description = @description, category = @category,
               ers_section = @ers_section, biblia_reference = @biblia_reference,
               enforcement_mechanism = @enforcement_mechanism,
               verification_query = @verification_query,
               violation_severity = @violation_severity
         WHERE code = @code;
    ELSE
        INSERT INTO dbo.business_invariants
            (code, name, description, category, ers_section, biblia_reference,
             enforcement_mechanism, verification_query, violation_severity)
        VALUES
            (@code, @name, @description, @category, @ers_section, @biblia_reference,
             @enforcement_mechanism, @verification_query, @violation_severity);
END
GO

PRINT 'OK: dbo.sp_upsert_invariant';
PRINT '';
PRINT '=== Siguiente paso: copiar las 30 invariantes desde STAGING ===';
PRINT 'Comando: ver V270b_copy_invariants_data.sql';
GO
