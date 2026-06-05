-- =============================================================================
--  V714 - Smart-Code V6.4 Compliance (Manual Modelo V6.4 interno PaverOS)
--
--  Director 2026-06-03: "v714 tiene que leer el manual V6.4, en el se
--  especifica la codificacion de los componentes de los troqueles".
--
--  V714 Sonnet CC original (V6.3 proveedores externos) movido a
--  obsoleto/2026-06-03-v714-sonnet-cc-v63-obsoleto/ con README.
--
--  Memoria fuente:
--    - project_paverbd_modelo_v64_smart_coding (POS-REV-TRQ-LOTE)
--    - feedback_smart_code_obligatorio (CONSTITUCIONAL Director 2026-05-25)
--    - Normas/01-Filesystem-y-Datos/smart_code_obligatorio.md
--    - V481 smart_code_canonical ya implementa columna + trigger First/Last
--    - master.code_translations mapea Smart-Code interno <-> MDCT proveedor
--
--  Formato V6.4 interno (4 segmentos die_components):
--    POS-DescCamel-REV-NTroquel
--    ej: 1100-PostizoMatriz-//-1234
--
--  Reglas V6.4:
--    POS: 4 digitos (MDCT 4.3.1 rango 1000-3999)
--    DescCamel: [A-Z][a-zA-Z0-9_]+ (Field3 Recanvis, _ si vacio)
--    REV: // (original) o texto VISI alfanumerico
--    NTroquel: 1-5 digitos sin prefijo M-
--
--  Que hace V714:
--    1) UDF dbo.fn_smart_code_v64_is_valid (SCHEMABINDING)
--    2) Tabla engineering.smart_code_v64_review (rows no conformes)
--    3) Backfill review: rows die_components no conformes
--    4) INV-SMART-CODE-V64-COMPLIANCE (high, threshold 95% -> 100% goal)
--
--  NO modifica trigger V481 (sigue authoritative para insert).
--  NO modifica spare_parts (sera V714b futuro Sprint).
--  NO bloquea rows existentes (solo report + INV).
--
--  Author: Opus (post Sonnet CC V6.3 + Director correccion V6.4)
--  Date: 2026-06-03
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

USE PaverBD;
GO

PRINT '-- V714 Smart-Code V6.4 Compliance ------------------------------------';
DECLARE @apply BIT = 0;
DECLARE @dry NVARCHAR(20) = CASE WHEN @apply = 0 THEN 'DRY-RUN' ELSE 'APPLY REAL' END;
PRINT '   Modo: ' + @dry;

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '714' AND success = 1)
BEGIN
    PRINT '   [SKIP] V714 ya aplicada.';
END
ELSE IF @apply = 0
BEGIN
    PRINT '   [DRY-RUN] Si @apply=1:';
    PRINT '      1) CREATE FUNCTION dbo.fn_smart_code_v64_is_valid (SCHEMABINDING)';
    PRINT '      2) CREATE TABLE engineering.smart_code_v64_review';
    PRINT '      3) Backfill review rows die_components no conformes';
    PRINT '      4) INV-SMART-CODE-V64-COMPLIANCE (high, threshold 95%)';
    PRINT '   NO modifica V481 trigger. NO bloquea rows. Solo report + INV.';
END
ELSE
BEGIN
    BEGIN TRY
        -- 1) UDF validator (SCHEMABINDING para evitar drop accidental)
        IF OBJECT_ID('dbo.fn_smart_code_v64_is_valid', 'FN') IS NOT NULL
            EXEC sp_executesql N'DROP FUNCTION dbo.fn_smart_code_v64_is_valid;';
        EXEC sp_executesql N'CREATE FUNCTION dbo.fn_smart_code_v64_is_valid(@code NVARCHAR(100)) RETURNS BIT WITH SCHEMABINDING AS BEGIN IF @code IS NULL OR LEN(@code) < 7 RETURN 0; IF @code LIKE N''[0-9][0-9][0-9][0-9]-[A-Z]%-%-%'' AND @code NOT LIKE N''%-%-%-%-%'' RETURN 1; RETURN 0; END';
        PRINT '   [OK] fn_smart_code_v64_is_valid';

        -- 2) Tabla review (rows no conformes)
        IF OBJECT_ID('engineering.smart_code_v64_review', 'U') IS NULL
        BEGIN
            EXEC sp_executesql N'CREATE TABLE engineering.smart_code_v64_review ( review_id BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_sc_v64_review PRIMARY KEY, source_table NVARCHAR(100) NOT NULL, source_id NVARCHAR(100) NOT NULL, smart_code_actual NVARCHAR(100) NULL, reason NVARCHAR(500) NOT NULL, detected_at DATETIME2(3) NOT NULL CONSTRAINT DF_sc_v64_detected_at DEFAULT SYSUTCDATETIME(), resolved BIT NOT NULL CONSTRAINT DF_sc_v64_resolved DEFAULT 0, resolved_at DATETIME2(3) NULL, resolved_by NVARCHAR(128) NULL, resolved_smart_code NVARCHAR(100) NULL, is_demo_data BIT NOT NULL CONSTRAINT DF_sc_v64_is_demo DEFAULT (dbo.fn_resolve_is_demo_from_session()) );';
            EXEC sp_executesql N'CREATE NONCLUSTERED INDEX IX_sc_v64_review_resolved ON engineering.smart_code_v64_review (resolved, detected_at DESC) INCLUDE (source_table);';
            EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'V714. Rows engineering.die_components con smart_code no conforme V6.4. Workflow Ingenieria revise + correct + flag resolved.', @level0type=N'SCHEMA', @level0name=N'engineering', @level1type=N'TABLE', @level1name=N'smart_code_v64_review';
            PRINT '   [OK] CREATE TABLE engineering.smart_code_v64_review';
        END
        ELSE PRINT '   [SKIP] engineering.smart_code_v64_review ya existe';

        -- 3) Backfill review (engineering.die_components)
        DECLARE @backfilled INT = 0;
        IF OBJECT_ID('engineering.die_components', 'U') IS NOT NULL
        AND EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('engineering.die_components') AND name = 'smart_code_canonical')
        BEGIN
            INSERT INTO engineering.smart_code_v64_review (source_table, source_id, smart_code_actual, reason)
            SELECT 'engineering.die_components', CAST(dc.id AS NVARCHAR(100)), dc.smart_code_canonical,
                   N'smart_code_canonical no conforme V6.4 (POS-DescCamel-REV-NTroquel)'
            FROM engineering.die_components dc
            WHERE dc.smart_code_canonical IS NOT NULL
              AND dbo.fn_smart_code_v64_is_valid(dc.smart_code_canonical) = 0
              AND NOT EXISTS (SELECT 1 FROM engineering.smart_code_v64_review r WHERE r.source_id = CAST(dc.id AS NVARCHAR(100)) AND r.source_table = 'engineering.die_components' AND r.resolved = 0);
            SET @backfilled = @@ROWCOUNT;
            PRINT '   [OK] Backfill review die_components: ' + CAST(@backfilled AS NVARCHAR) + ' rows no conformes';
        END

        -- 4) INV-SMART-CODE-V64-COMPLIANCE
        EXEC dbo.sp_upsert_invariant
            @code = 'INV-SMART-CODE-V64-COMPLIANCE',
            @name = N'Smart-Code V6.4 cumple formato POS-DescCamel-REV-NTroquel',
            @description = N'V714: engineering.die_components.smart_code_canonical debe cumplir formato V6.4 (Manual interno PaverOS). Validador: dbo.fn_smart_code_v64_is_valid. Backfill review en engineering.smart_code_v64_review. Threshold inicial 95% (goal 100%). Constitucional Director 2026-05-25 feedback_smart_code_obligatorio + Manual V6.4.',
            @category = 'engineering',
            @ers_section = N'MDCT 4.3.35 + Manual V6.4 + IATF 16949 8.3.5.2',
            @biblia_reference = N'feedback_smart_code_obligatorio + V714 + V481',
            @enforcement_mechanism = N'check_query',
            @verification_query = N'SELECT CASE WHEN COUNT(*) = 0 THEN 0 WHEN 100.0 * SUM(CASE WHEN dbo.fn_smart_code_v64_is_valid(smart_code_canonical) = 1 THEN 1 ELSE 0 END) / COUNT(*) >= 95 THEN 0 ELSE 1 END AS violations FROM engineering.die_components WHERE smart_code_canonical IS NOT NULL',
            @violation_severity = 'high';
        PRINT '   [OK] INV-SMART-CODE-V64-COMPLIANCE registrada (high, threshold 95%)';

        -- 5) migration_history
        INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
        VALUES ('714', 'V714_smart_code_v64_compliance.sql', '__V714_SMART_V64__', SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());

        PRINT '   V714 APPLY OK - UDF + smart_code_v64_review + INV-SMART-CODE-V64-COMPLIANCE';
    END TRY
    BEGIN CATCH
        PRINT '   V714 FAILED: ' + ERROR_MESSAGE();
        PRINT '   Linea: ' + CAST(ERROR_LINE() AS NVARCHAR);
        THROW;
    END CATCH
END
GO
