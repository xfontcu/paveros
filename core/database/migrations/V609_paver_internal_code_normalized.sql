-- =============================================================================
-- V609 — Referencia interna Páver para componentes normalizados
-- =============================================================================
-- Director 2026-05-31: "ahora solo falta identificarlo con la referencia
-- interna de Páver". Cada componente normalizado debe tener:
--   · internal_code (existente) → ref del FABRICANTE (Meusburger E1100, ...)
--   · paver_internal_code (V609) → ref INTERNA Páver, secuencial, UNIQUE
--
-- FORMATO REF INTERNA PÁVER:
--   `PAV-N-{:06d}` → PAV-N-000001, PAV-N-000002, …
--   - "PAV" = empresa Páver
--   - "N"   = componente Normalizado (futuro: "F" Fabricado, "S" Subcontratado)
--   - 6 dígitos secuenciales (capacidad 999.999)
--
-- ALCANCE V609:
--   F1. ALTER master.normalized_components ADD paver_internal_code VARCHAR(15)
--       NULL + UNIQUE filtered
--   F2. Tabla counter master.paver_internal_code_counter (concurrencia segura)
--   F3. Función engineering.fn_next_paver_internal_code('N')
--   F4. Backfill secuencial filas activas con internal_code NOT NULL
--   F5. INV-NORM-PAVER-INTERNAL-FORMAT (formato regex)
--
-- IDEMPOTENTE. SOLO ADITIVO. NO toca paver_internal_code ya asignados.
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

PRINT '════ V609 START ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' ════';
GO

-- ─── F1. ALTER master.normalized_components ─────────────────────────────────
IF NOT EXISTS (SELECT 1 FROM sys.columns
               WHERE object_id = OBJECT_ID('master.normalized_components')
                 AND name = 'paver_internal_code')
BEGIN
    ALTER TABLE master.normalized_components
        ADD paver_internal_code VARCHAR(15) NULL;
    PRINT '  [F1] master.normalized_components.paver_internal_code añadida';
END
ELSE PRINT '  [F1] master.normalized_components.paver_internal_code ya existía';
GO

-- UNIQUE filtered (permite NULL múltiples mientras se asigna)
IF NOT EXISTS (SELECT 1 FROM sys.indexes
               WHERE name = 'UX_norm_comp_paver_internal_code'
                 AND object_id = OBJECT_ID('master.normalized_components'))
BEGIN
    CREATE UNIQUE INDEX UX_norm_comp_paver_internal_code
        ON master.normalized_components(paver_internal_code)
        WHERE paver_internal_code IS NOT NULL;
    PRINT '  [F1] UX_norm_comp_paver_internal_code (filtered) creado';
END
GO

-- ─── F2. Tabla counter (concurrencia segura) ────────────────────────────────
IF OBJECT_ID('master.paver_internal_code_counter') IS NULL
BEGIN
    CREATE TABLE master.paver_internal_code_counter (
        prefix       CHAR(1)      NOT NULL PRIMARY KEY,    -- 'N' Normalizado, 'F' Fabricado, 'S' Subcontratado
        next_value   INT          NOT NULL DEFAULT 1,
        last_used_at DATETIME2(3) NULL,
        notes        NVARCHAR(200) NULL,
        CONSTRAINT CK_paver_counter_prefix CHECK (prefix IN ('N','F','S'))
    );
    -- Sembrar el counter para Normalizado
    INSERT INTO master.paver_internal_code_counter (prefix, next_value, notes)
    VALUES ('N', 1, N'Normalizado — V609 Director 2026-05-31'),
           ('F', 1, N'Fabricado — reservado uso futuro'),
           ('S', 1, N'Subcontratado — reservado uso futuro');
    PRINT '  [F2] master.paver_internal_code_counter creada + 3 prefijos sembrados';
END
ELSE PRINT '  [F2] master.paver_internal_code_counter ya existía';
GO

-- ─── F3. Función SQL atómica next code ──────────────────────────────────────
IF OBJECT_ID('engineering.fn_next_paver_internal_code') IS NOT NULL
    DROP PROCEDURE engineering.fn_next_paver_internal_code;
GO

CREATE PROCEDURE engineering.fn_next_paver_internal_code
    @prefix CHAR(1),
    @new_code VARCHAR(15) OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @n INT;
    -- UPDATE atómico con UPDLOCK + HOLDLOCK (anti-race condition)
    UPDATE master.paver_internal_code_counter
       SET @n = next_value,
           next_value = next_value + 1,
           last_used_at = SYSUTCDATETIME()
     WHERE prefix = @prefix;

    IF @n IS NULL
        THROW 50609, 'V609: prefix counter no encontrado. Verificar tabla paver_internal_code_counter.', 1;

    SET @new_code = 'PAV-' + @prefix + '-' + RIGHT('000000' + CAST(@n AS VARCHAR(6)), 6);
END
GO
PRINT '  [F3] sp engineering.fn_next_paver_internal_code creado';
GO

-- ─── F4. Backfill secuencial (filas internal_code NOT NULL sin paver code) ──
DECLARE @id UNIQUEIDENTIFIER, @new_code VARCHAR(15);
DECLARE backfill_cursor CURSOR FAST_FORWARD FOR
    SELECT id FROM master.normalized_components
    WHERE is_active = 1
      AND internal_code IS NOT NULL
      AND paver_internal_code IS NULL
    ORDER BY created_at;  -- determinista para idempotencia retrospectiva

OPEN backfill_cursor;
FETCH NEXT FROM backfill_cursor INTO @id;
DECLARE @count INT = 0;
WHILE @@FETCH_STATUS = 0
BEGIN
    EXEC engineering.fn_next_paver_internal_code @prefix = 'N', @new_code = @new_code OUTPUT;
    UPDATE master.normalized_components
       SET paver_internal_code = @new_code
     WHERE id = @id AND paver_internal_code IS NULL;
    SET @count = @count + 1;
    FETCH NEXT FROM backfill_cursor INTO @id;
END
CLOSE backfill_cursor;
DEALLOCATE backfill_cursor;
PRINT '  [F4] Backfill: ' + CAST(@count AS VARCHAR(10)) + ' filas asignadas PAV-N-NNNNNN';
GO

-- ─── F5. Invariante: formato regex paver_internal_code ──────────────────────
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code='INV-NORM-PAVER-INTERNAL-FORMAT')
BEGIN
    INSERT INTO dbo.business_invariants
        (id, code, name, description, category, ers_section, biblia_reference,
         enforcement_mechanism, verification_query, violation_severity, is_active, created_at)
    VALUES (
        NEWID(),
        'INV-NORM-PAVER-INTERNAL-FORMAT',
        'master.normalized_components.paver_internal_code formato PAV-{N|F|S}-{6digits}',
        N'Referencia interna Páver debe seguir formato PAV-{N|F|S}-NNNNNN.
          Director 2026-05-31: cada componente normalizado activo debería tener
          ref interna Páver asignada (UNIQUE).',
        'data_quality', 'BD', N'V609 Director 2026-05-31 ref interna Páver',
        N'Todas las filas activas con internal_code tienen formato válido o NULL.',
        N'SELECT COUNT(*) AS violations FROM master.normalized_components '
        + N'WHERE is_active = 1 AND paver_internal_code IS NOT NULL '
        + N'AND paver_internal_code NOT LIKE ''PAV-[NFS]-[0-9][0-9][0-9][0-9][0-9][0-9]''',
        'HIGH', 1, SYSUTCDATETIME()
    );
    PRINT '  [F5] INV-NORM-PAVER-INTERNAL-FORMAT registrado';
END
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='609')
INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
VALUES ('609', 'V609_paver_internal_code_normalized.sql', '__V609_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
GO

PRINT '════ V609 DONE — paver_internal_code activo (formato PAV-N-NNNNNN) ════';
GO
