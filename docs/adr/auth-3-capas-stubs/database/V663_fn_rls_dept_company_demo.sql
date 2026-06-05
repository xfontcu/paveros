-- ============================================================================
-- V663 (PROPUESTA — NO APLICAR) — ADR-043 implementación auth 3 capas
-- ============================================================================
-- Crea:
--   1. Tabla box00_adn.staff_department_assignments (N:N staff ↔ dept)
--   2. Función dbo.fn_rls_dept_company_demo (RLS 4-dimensional)
--   3. Columna dome_iam.roles.requires_token_level (DEPT|EMPRESA|GRUPO)
--   4. ALTER FILTER PREDICATE en 6 tablas piloto
--
-- Hallazgo H1 (ADR-043 implementación §2): la función real V554 se llama
-- `dbo.fn_demo_filter` (sólo demo). Esta migración crea la unificada 4-dim.
-- Coexisten: fn_demo_filter (legacy) + fn_rls_dept_company_demo (nueva).
-- Sprint 4 rollout: migrar todas las tablas a la nueva, deprecar fn_demo_filter.
--
-- Patrón heredado de V554: dynamic SQL + TRY/CATCH por iteración + idempotente.
-- ============================================================================

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET NOCOUNT ON;
GO

-- ============================================================
-- FASE 1 — Tabla box00_adn.staff_department_assignments
-- ============================================================

IF OBJECT_ID('box00_adn.staff_department_assignments', 'U') IS NULL
BEGIN
    CREATE TABLE box00_adn.staff_department_assignments (
        id              UNIQUEIDENTIFIER NOT NULL DEFAULT NEWSEQUENTIALID(),
        staff_id        UNIQUEIDENTIFIER NOT NULL,
        department_id   UNIQUEIDENTIFIER NOT NULL,
        company_id      UNIQUEIDENTIFIER NOT NULL,  -- desnormalizado para RLS
        is_primary      BIT NOT NULL DEFAULT 0,     -- 1 = depto default si N filas
        is_active       BIT NOT NULL DEFAULT 1,
        valid_from      DATE NOT NULL DEFAULT CAST(SYSDATETIME() AS DATE),
        valid_to        DATE NULL,
        is_demo_data    BIT NOT NULL DEFAULT 1,
        created_at      DATETIME2(3) NOT NULL DEFAULT SYSDATETIME(),
        created_by      UNIQUEIDENTIFIER NULL,
        CONSTRAINT PK_staff_dept_assignments PRIMARY KEY (id),
        CONSTRAINT FK_sda_staff
            FOREIGN KEY (staff_id) REFERENCES box00_adn.staff(id),
        CONSTRAINT FK_sda_dept
            FOREIGN KEY (department_id) REFERENCES box00_adn.departments(id),
        CONSTRAINT FK_sda_company
            FOREIGN KEY (company_id) REFERENCES box00_adn.companies(id),
        CONSTRAINT UQ_sda_staff_dept
            UNIQUE (staff_id, department_id, valid_from)
    );
    PRINT '   + box00_adn.staff_department_assignments creada';

    -- Índices soporte RLS
    CREATE NONCLUSTERED INDEX IX_sda_staff_active
        ON box00_adn.staff_department_assignments(staff_id, is_active)
        INCLUDE (department_id, company_id, is_primary);
    CREATE NONCLUSTERED INDEX IX_sda_dept_active
        ON box00_adn.staff_department_assignments(department_id, is_active);

    -- Backfill: copiar staff.department_id legacy (1 fila por staff con dept)
    INSERT INTO box00_adn.staff_department_assignments
        (staff_id, department_id, company_id, is_primary, is_active, is_demo_data)
    SELECT s.id, s.department_id, s.company_id, 1, 1,
           COALESCE(s.is_demo_data, 1)
    FROM box00_adn.staff s
    WHERE s.department_id IS NOT NULL AND s.is_active = 1;

    PRINT '   + Backfill desde staff.department_id legacy completado';
END
ELSE PRINT '   = box00_adn.staff_department_assignments ya existe';
GO

-- ============================================================
-- FASE 2 — Función dbo.fn_rls_dept_company_demo (4-dim INLINE)
-- ============================================================

IF OBJECT_ID('dbo.fn_rls_dept_company_demo', 'IF') IS NOT NULL
    DROP FUNCTION dbo.fn_rls_dept_company_demo;
GO

CREATE FUNCTION dbo.fn_rls_dept_company_demo(
    @department_id UNIQUEIDENTIFIER,
    @company_id    UNIQUEIDENTIFIER,
    @is_demo_data  BIT
)
RETURNS TABLE
WITH SCHEMABINDING
AS
RETURN
    SELECT 1 AS allow
    WHERE
        -- ─── Capa demo (heredada ADR-005 / V554) ────────────────────────────
        (@is_demo_data = 0
         OR CONVERT(NVARCHAR(10), SESSION_CONTEXT(N'see_demo_data')) = N'true')
    AND
        -- ─── Capa company (heredada ADR-005) ─────────────────────────────────
        -- Acceso permitido si:
        --   a) coincide user_company_id_guid del SESSION_CONTEXT, O
        --   b) effective_token_level=GRUPO (visión cross-empresa)
        (CONVERT(NVARCHAR(36), SESSION_CONTEXT(N'user_company_id_guid'))
            = CONVERT(NVARCHAR(36), @company_id)
         OR CONVERT(NVARCHAR(10), SESSION_CONTEXT(N'effective_token_level')) = N'GRUPO')
    AND
        -- ─── Capa department (NUEVA — ADR-043) ──────────────────────────────
        -- Acceso permitido si:
        --   a) @department_id IS NULL (la tabla no tiene dimensión dept), O
        --   b) coincide user_department_id_guid del SESSION_CONTEXT, O
        --   c) effective_token_level ≥ EMPRESA (ve cross-dept misma empresa), O
        --   d) security_level ≥ 7 (Director ROL47 override ADR-042 patrón-6)
        (@department_id IS NULL
         OR CONVERT(NVARCHAR(36), SESSION_CONTEXT(N'user_department_id_guid'))
            = CONVERT(NVARCHAR(36), @department_id)
         OR CONVERT(NVARCHAR(10), SESSION_CONTEXT(N'effective_token_level'))
            IN (N'EMPRESA', N'GRUPO')
         OR ISNULL(CONVERT(INT, SESSION_CONTEXT(N'user_security_level')), 0) >= 7);
GO

PRINT '   + dbo.fn_rls_dept_company_demo creada (SCHEMABOUND, INLINE)';
GO

-- ============================================================
-- FASE 3 — Columna dome_iam.roles.requires_token_level
-- ============================================================

IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('dome_iam.roles')
      AND name = 'requires_token_level'
)
BEGIN
    ALTER TABLE dome_iam.roles
        ADD requires_token_level NVARCHAR(20) NOT NULL
            CONSTRAINT DF_roles_requires_token_level DEFAULT N'DEPT'
            CONSTRAINT CK_roles_requires_token_level CHECK (
                requires_token_level IN (N'DEPT', N'EMPRESA', N'GRUPO')
            );
    PRINT '   + dome_iam.roles.requires_token_level añadida';

    -- Asignar valores explícitos según el rol (ejemplos — refinar Sprint 1)
    UPDATE dome_iam.roles SET requires_token_level = N'GRUPO'
        WHERE role_code IN (N'ROL47', N'ROL24');  -- Director, Compliance
    UPDATE dome_iam.roles SET requires_token_level = N'EMPRESA'
        WHERE security_level >= 4
          AND requires_token_level = N'DEPT';
END
ELSE PRINT '   = dome_iam.roles.requires_token_level ya existe';
GO

-- ============================================================
-- FASE 4 — Apply FILTER PREDICATE en 6 tablas piloto
-- ============================================================
-- IMPORTANTE: este bloque sólo afecta a tablas que tengan TODAS las columnas
--   department_id + company_id + is_demo_data.
-- Patrón heredado de V554 (TRY/CATCH por iteración, idempotente).

DECLARE @target_tables TABLE (schema_name SYSNAME, table_name SYSNAME);
INSERT @target_tables VALUES
    (N'engineering', N'die_components'),
    (N'maintenance', N'work_orders'),
    (N'maintenance', N'equipment_logs'),
    (N'quality',     N'spc_charts'),
    (N'production',  N'shifts'),
    (N'box00_adn',   N'staff_department_assignments');

DECLARE @schema SYSNAME, @table SYSNAME, @policy_name SYSNAME, @sql NVARCHAR(MAX);
DECLARE @added INT = 0, @skipped INT = 0, @failed INT = 0;
DECLARE @errors TABLE (target NVARCHAR(256), reason NVARCHAR(MAX));

DECLARE c CURSOR LOCAL FAST_FORWARD FOR
    SELECT schema_name, table_name FROM @target_tables;
OPEN c;
FETCH NEXT FROM c INTO @schema, @table;
WHILE @@FETCH_STATUS = 0
BEGIN
    SET @policy_name = 'sp_rls_4dim_' + @schema + '_' + @table;

    BEGIN TRY
        BEGIN TRAN tx_one;

        -- Verificar que las 3 columnas existen
        IF NOT EXISTS (
            SELECT 1 FROM sys.columns c
            WHERE c.object_id = OBJECT_ID(@schema + '.' + @table)
              AND c.name IN ('department_id','company_id','is_demo_data')
            HAVING COUNT(*) = 3
        )
        BEGIN
            INSERT @errors VALUES (@schema + '.' + @table,
                'Faltan columnas department_id/company_id/is_demo_data');
            SET @skipped = @skipped + 1;
            COMMIT TRAN tx_one;
            FETCH NEXT FROM c INTO @schema, @table;
            CONTINUE;
        END;

        -- Skip si ya existe policy
        IF EXISTS (SELECT 1 FROM sys.security_policies WHERE name = @policy_name)
        BEGIN
            SET @skipped = @skipped + 1;
            COMMIT TRAN tx_one;
            FETCH NEXT FROM c INTO @schema, @table;
            CONTINUE;
        END;

        SET @sql = N'CREATE SECURITY POLICY ' + QUOTENAME(@policy_name) +
                   N' ADD FILTER PREDICATE dbo.fn_rls_dept_company_demo(' +
                   N'department_id, company_id, is_demo_data) ON ' +
                   QUOTENAME(@schema) + N'.' + QUOTENAME(@table) +
                   N' WITH (STATE = ON, SCHEMABINDING = ON);';
        EXEC sp_executesql @sql;
        SET @added = @added + 1;

        COMMIT TRAN tx_one;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRAN tx_one;
        SET @failed = @failed + 1;
        INSERT @errors VALUES (@schema + '.' + @table, ERROR_MESSAGE());
    END CATCH

    FETCH NEXT FROM c INTO @schema, @table;
END
CLOSE c; DEALLOCATE c;

PRINT '─── V663 resumen ───';
PRINT '  Added:   ' + CAST(@added AS NVARCHAR(10));
PRINT '  Skipped: ' + CAST(@skipped AS NVARCHAR(10));
PRINT '  Failed:  ' + CAST(@failed AS NVARCHAR(10));
IF @failed > 0
    SELECT target, reason FROM @errors;
GO

-- ============================================================
-- FASE 5 — Smoke verificación post-apply
-- ============================================================
-- Sprint 1 ejecutar manualmente tras apply:
--
-- -- 1. Verificar función creada
-- SELECT * FROM sys.objects WHERE name = 'fn_rls_dept_company_demo';
--
-- -- 2. Verificar columna requires_token_level
-- SELECT role_code, security_level, requires_token_level FROM dome_iam.roles
--   ORDER BY security_level DESC;
--
-- -- 3. Verificar 6 security policies creadas
-- SELECT name FROM sys.security_policies WHERE name LIKE 'sp_rls_4dim_%';
--
-- -- 4. Test funcional: setear SESSION_CONTEXT y verificar filtrado
-- EXEC sp_set_session_context @key=N'user_company_id_guid', @value=N'<paver-uuid>';
-- EXEC sp_set_session_context @key=N'user_department_id_guid', @value=N'<calidad-uuid>';
-- EXEC sp_set_session_context @key=N'effective_token_level', @value=N'DEPT';
-- EXEC sp_set_session_context @key=N'see_demo_data', @value=N'false';
-- EXEC sp_set_session_context @key=N'user_security_level', @value=N'2';
-- SELECT COUNT(*) AS visible_rows FROM engineering.die_components;
-- -- Resultado esperado: sólo filas con department_id=<calidad-uuid> AND company_id=<paver-uuid> AND is_demo_data=0
GO

PRINT '════════════════════════════════════════════════════════════════════════';
PRINT '   V663 PROPUESTA APLICADA (smoke pendiente — ejecutar bloque FASE 5)';
PRINT '════════════════════════════════════════════════════════════════════════';
GO
