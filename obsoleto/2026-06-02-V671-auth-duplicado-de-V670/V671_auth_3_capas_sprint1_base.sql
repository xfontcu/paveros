-- ============================================================================
-- V671 — ADR-043 Sprint 1.A — Auth 3 capas base (función + N:N + columna roles)
-- ============================================================================
-- Director Xavier Fontcuberta · 2026-06-02 · Carta blanca BD perfecta.
--
-- Adapta el stub `V663_fn_rls_dept_company_demo.sql` (Sonnet S) corrigiendo:
--   - Renumera a V671 (V663 ya consumida por dome_config_defaults).
--   - Hallazgo H1 del stub ERRÓNEO: `dbo.fn_rls_company_and_demo` SÍ existe
--     (V554 creó `dbo.fn_demo_filter` + V544/V548 crearon company_and_demo).
--   - NO aplica ALTER FILTER PREDICATE a tablas piloto (Sprint 1.B con Director).
--   - Añade INV-AUTH-DEPT-N-N-COVERAGE.
--   - Añade backup `dome_iam.roles` pre-ALTER (tabla system-versioned).
--   - Añade MS_Description en objetos nuevos.
--   - Registra en `dbo.migration_history`.
--
-- Objetivos Sprint 1.A (cero impacto operativo — solo creación paralela):
--   1. Tabla N:N `box00_adn.staff_department_assignments`
--      + backfill desde `box00_adn.staff.department_id` legacy.
--   2. Columna `dome_iam.roles.requires_token_level` NVARCHAR(20)
--      CHECK IN ('DEPT','EMPRESA','GRUPO') DEFAULT 'DEPT'.
--   3. Función `dbo.fn_rls_dept_company_demo` SQL_INLINE_TVF (SCHEMABOUND)
--      4 dimensiones: is_demo + company + department + override security_level≥7.
--   4. INV-AUTH-DEPT-N-N-COVERAGE.
--
-- NO se toca ningún FILTER PREDICATE existente. Coexisten:
--   - dbo.fn_demo_filter (V554, 311 tablas)
--   - dbo.fn_rls_company_and_demo (V548)
--   - dbo.fn_rls_dept_company_demo (V671 — NUEVA, sin tablas aún)
--
-- Idempotente · Aditivo · Cero parches · Verificado pre-apply contra sys.* reales.
-- ============================================================================

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET NOCOUNT ON;
GO

PRINT N'==== V671 Auth 3 capas Sprint 1.A — inicio ====';
GO

-- ============================================================
-- FASE 0 — Backup pre-ALTER de dome_iam.roles
-- ============================================================
-- dome_iam.roles es system-versioned (history dome_iam.roles_History).
-- ALTER ADD COLUMN no puede romper la temporal pero hacemos snapshot por
-- doble seguridad (ROLLBACK manual disponible si Director lo pide en 24h).

IF OBJECT_ID('dome_iam.roles_backup_v671', 'U') IS NULL
BEGIN
    SELECT id, role_code, role_name, security_level, description,
           created_at, created_by, modified_at, modified_by, is_active,
           SYSDATETIME() AS backup_taken_at
    INTO dome_iam.roles_backup_v671
    FROM dome_iam.roles;
    DECLARE @bkp_n INT = (SELECT COUNT(*) FROM dome_iam.roles_backup_v671);
    PRINT N'   + dome_iam.roles_backup_v671 creada (snapshot ' +
          CAST(@bkp_n AS NVARCHAR(10)) + N' filas)';
END
ELSE PRINT N'   = dome_iam.roles_backup_v671 ya existe';
GO

-- ============================================================
-- FASE 1 — Tabla N:N box00_adn.staff_department_assignments
-- ============================================================

IF OBJECT_ID('box00_adn.staff_department_assignments', 'U') IS NULL
BEGIN
    CREATE TABLE box00_adn.staff_department_assignments (
        id              UNIQUEIDENTIFIER NOT NULL
            CONSTRAINT DF_sda_id DEFAULT NEWSEQUENTIALID(),
        staff_id        UNIQUEIDENTIFIER NOT NULL,
        department_id   UNIQUEIDENTIFIER NOT NULL,
        company_id      UNIQUEIDENTIFIER NOT NULL,  -- desnormalizado para RLS perf
        is_primary      BIT NOT NULL
            CONSTRAINT DF_sda_is_primary DEFAULT 0,
        is_active       BIT NOT NULL
            CONSTRAINT DF_sda_is_active DEFAULT 1,
        valid_from      DATE NOT NULL
            CONSTRAINT DF_sda_valid_from DEFAULT CAST(SYSDATETIME() AS DATE),
        valid_to        DATE NULL,
        is_demo_data    BIT NOT NULL
            CONSTRAINT DF_sda_is_demo DEFAULT 1,
        created_at      DATETIME2(3) NOT NULL
            CONSTRAINT DF_sda_created_at DEFAULT SYSDATETIME(),
        created_by      UNIQUEIDENTIFIER NULL,
        modified_at     DATETIME2(3) NULL,
        modified_by     UNIQUEIDENTIFIER NULL,
        CONSTRAINT PK_staff_department_assignments PRIMARY KEY CLUSTERED (id),
        CONSTRAINT FK_sda_staff
            FOREIGN KEY (staff_id) REFERENCES box00_adn.staff(id),
        CONSTRAINT FK_sda_department
            FOREIGN KEY (department_id) REFERENCES box00_adn.departments(id),
        CONSTRAINT FK_sda_company
            FOREIGN KEY (company_id) REFERENCES box00_adn.companies(id),
        CONSTRAINT UQ_sda_staff_dept_validfrom
            UNIQUE (staff_id, department_id, valid_from),
        CONSTRAINT CK_sda_valid_range
            CHECK (valid_to IS NULL OR valid_to >= valid_from)
    );

    CREATE NONCLUSTERED INDEX IX_sda_staff_active
        ON box00_adn.staff_department_assignments(staff_id, is_active)
        INCLUDE (department_id, company_id, is_primary);

    CREATE NONCLUSTERED INDEX IX_sda_dept_active
        ON box00_adn.staff_department_assignments(department_id, is_active)
        INCLUDE (staff_id, company_id);

    CREATE NONCLUSTERED INDEX IX_sda_company_active
        ON box00_adn.staff_department_assignments(company_id, is_active);

    EXEC sys.sp_addextendedproperty
        @name = N'MS_Description',
        @value = N'V671 ADR-043 Sprint 1.A — N:N staff <-> department (sustituye staff.department_id single-tenant). is_primary=1 = depto default. company_id desnormalizado para RLS.',
        @level0type = N'SCHEMA', @level0name = N'box00_adn',
        @level1type = N'TABLE',  @level1name = N'staff_department_assignments';

    PRINT N'   + box00_adn.staff_department_assignments creada (3 índices + 5 FK/UQ/CK)';
END
ELSE PRINT N'   = box00_adn.staff_department_assignments ya existe';
GO

-- Backfill atómico desde staff.department_id legacy
DECLARE @backfilled INT = 0;
BEGIN TRY
    BEGIN TRAN tx_backfill;

    ;WITH legacy AS (
        SELECT s.id AS staff_id, s.department_id, s.company_id,
               COALESCE(s.is_demo_data, 1) AS is_demo_data
        FROM box00_adn.staff s
        WHERE s.department_id IS NOT NULL
          AND s.is_active = 1
    )
    INSERT INTO box00_adn.staff_department_assignments
        (staff_id, department_id, company_id, is_primary, is_active, is_demo_data)
    SELECT l.staff_id, l.department_id, l.company_id, 1, 1, l.is_demo_data
    FROM legacy l
    WHERE NOT EXISTS (
        SELECT 1 FROM box00_adn.staff_department_assignments sda
        WHERE sda.staff_id = l.staff_id
          AND sda.department_id = l.department_id
    );

    SET @backfilled = @@ROWCOUNT;
    COMMIT TRAN tx_backfill;
    PRINT N'   + Backfill staff.department_id legacy: ' +
          CAST(@backfilled AS NVARCHAR(10)) + N' filas insertadas';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRAN tx_backfill;
    PRINT N'   ! Backfill FALLÓ: ' + ERROR_MESSAGE();
    THROW;
END CATCH
GO

-- ============================================================
-- FASE 2 — Columna dome_iam.roles.requires_token_level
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
    PRINT N'   + dome_iam.roles.requires_token_level añadida (DEFAULT DEPT)';

    EXEC sys.sp_addextendedproperty
        @name = N'MS_Description',
        @value = N'V671 ADR-043 — token level mínimo requerido: DEPT (default), EMPRESA (gerencia), GRUPO (cross-empresa Director/Compliance).',
        @level0type = N'SCHEMA', @level0name = N'dome_iam',
        @level1type = N'TABLE',  @level1name = N'roles',
        @level2type = N'COLUMN', @level2name = N'requires_token_level';
END
ELSE PRINT N'   = dome_iam.roles.requires_token_level ya existe';
GO

-- Asignar niveles iniciales (idempotente — solo cambia si DEFAULT actual='DEPT')
UPDATE dome_iam.roles
   SET requires_token_level = N'GRUPO'
 WHERE role_code IN ('ROL47', 'ROL24')           -- Director, Admin Sistema
   AND requires_token_level <> N'GRUPO';
DECLARE @upd_grupo INT = @@ROWCOUNT;

UPDATE dome_iam.roles
   SET requires_token_level = N'EMPRESA'
 WHERE security_level >= 4
   AND requires_token_level = N'DEPT'
   AND role_code NOT IN ('ROL47', 'ROL24');
DECLARE @upd_empresa INT = @@ROWCOUNT;

PRINT N'   + roles update: GRUPO=' + CAST(@upd_grupo AS NVARCHAR(10)) +
      N' · EMPRESA=' + CAST(@upd_empresa AS NVARCHAR(10)) +
      N' · resto=DEPT';
GO

-- ============================================================
-- FASE 3 — Función dbo.fn_rls_dept_company_demo (4-dim INLINE)
-- ============================================================
-- Paralela a fn_rls_company_and_demo (V548) y fn_demo_filter (V554).
-- Sprint 1.B aplicará FILTER PREDICATE a tablas piloto con Director presente.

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
        -- Capa demo (heredada ADR-005 / V554) ------------------------------
        (@is_demo_data = 0
         OR CONVERT(NVARCHAR(10), SESSION_CONTEXT(N'see_demo_data')) = N'true'
         OR SESSION_CONTEXT(N'see_demo_data') IS NULL)
    AND
        -- Capa company (heredada ADR-005) ----------------------------------
        --   a) coincide user_company_id_guid SESSION_CONTEXT, O
        --   b) effective_token_level=GRUPO (visión cross-empresa), O
        --   c) SESSION_CONTEXT no seteado (sandbox/dev — ve todo)
        (CONVERT(NVARCHAR(36), SESSION_CONTEXT(N'user_company_id_guid'))
            = CONVERT(NVARCHAR(36), @company_id)
         OR CONVERT(NVARCHAR(10), SESSION_CONTEXT(N'effective_token_level')) = N'GRUPO'
         OR SESSION_CONTEXT(N'user_company_id_guid') IS NULL)
    AND
        -- Capa department (NUEVA — ADR-043) --------------------------------
        --   a) @department_id IS NULL (tabla sin dimensión dept), O
        --   b) coincide user_department_id_guid SESSION_CONTEXT, O
        --   c) effective_token_level IN (EMPRESA, GRUPO), O
        --   d) security_level >= 7 (Director ROL47 override patrón ADR-042), O
        --   e) SESSION_CONTEXT no seteado (sandbox/dev)
        (@department_id IS NULL
         OR CONVERT(NVARCHAR(36), SESSION_CONTEXT(N'user_department_id_guid'))
            = CONVERT(NVARCHAR(36), @department_id)
         OR CONVERT(NVARCHAR(10), SESSION_CONTEXT(N'effective_token_level'))
            IN (N'EMPRESA', N'GRUPO')
         OR ISNULL(CONVERT(INT, SESSION_CONTEXT(N'user_security_level')), 0) >= 7
         OR SESSION_CONTEXT(N'user_department_id_guid') IS NULL);
GO

EXEC sys.sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'V671 ADR-043 — RLS 4 dim: demo + company + department + override security_level>=7 (Director ROL47). Paralela a fn_rls_company_and_demo. Sprint 1.B aplicará FILTER PREDICATE a tablas piloto.',
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'FUNCTION', @level1name = N'fn_rls_dept_company_demo';
GO

PRINT N'   + dbo.fn_rls_dept_company_demo creada (SCHEMABOUND, INLINE)';
GO

-- ============================================================
-- FASE 4 — INV-AUTH-DEPT-N-N-COVERAGE
-- ============================================================

IF NOT EXISTS (
    SELECT 1 FROM dbo.business_invariants
    WHERE code = 'INV-AUTH-DEPT-N-N-COVERAGE'
)
BEGIN
    INSERT INTO dbo.business_invariants (
        id, code, name, description, category, ers_section,
        biblia_reference, enforcement_mechanism, verification_query,
        violation_severity, is_active, created_at
    ) VALUES (
        NEWID(),
        'INV-AUTH-DEPT-N-N-COVERAGE',
        N'Cobertura backfill staff_department_assignments',
        N'Todo staff con department_id legacy (no NULL) y is_active=1 debe tener al menos 1 fila en box00_adn.staff_department_assignments (is_active=1). Garantiza que el switch RLS dept-level no deja staff legacy huérfano.',
        'security',  -- CK_business_invariants_category no acepta 'AUTH'; usamos 'security' (Sprint 4 ampliará categorías)
        N'ADR-043',
        N'docs/adr/ADR-043-auth-3-capas.md',
        N'Backfill V671 + ALTER FILTER PREDICATE Sprint 1.B requieren cobertura 100% pre-switch.',
        N'SELECT COUNT(*) AS violations FROM box00_adn.staff s
WHERE s.department_id IS NOT NULL
  AND s.is_active = 1
  AND NOT EXISTS (
      SELECT 1 FROM box00_adn.staff_department_assignments sda
      WHERE sda.staff_id = s.id AND sda.is_active = 1
  );',
        'HIGH',
        1,
        SYSDATETIME()
    );
    PRINT N'   + INV-AUTH-DEPT-N-N-COVERAGE registrado (HIGH)';
END
ELSE PRINT N'   = INV-AUTH-DEPT-N-N-COVERAGE ya existe';
GO

-- ============================================================
-- FASE 5 — Registro en migration_history
-- ============================================================

IF NOT EXISTS (
    SELECT 1 FROM dbo.migration_history WHERE version = 'V671'
)
BEGIN
    INSERT INTO dbo.migration_history (
        version, script_name, checksum, applied_by, applied_at,
        success, created_at, created_by
    ) VALUES (
        'V671',
        'V671_auth_3_capas_sprint1_base.sql',
        'sha256-pending-postapply',
        SUSER_SNAME(),
        SYSDATETIME(),
        1,
        SYSDATETIME(),
        SUSER_SNAME()
    );
    PRINT N'   + migration_history V671 registrado';
END
ELSE PRINT N'   = migration_history V671 ya registrado';
GO

-- ============================================================
-- FASE 6 — Verificaciones post-apply (resumen)
-- ============================================================

PRINT N'──── V671 verificaciones post-apply ────';

DECLARE @v_staff_legacy INT = (
    SELECT COUNT(*) FROM box00_adn.staff
    WHERE department_id IS NOT NULL AND is_active = 1
);
DECLARE @v_sda_rows INT = (
    SELECT COUNT(*) FROM box00_adn.staff_department_assignments WHERE is_active = 1
);
DECLARE @v_inv_violations INT = (
    SELECT COUNT(*) FROM box00_adn.staff s
    WHERE s.department_id IS NOT NULL
      AND s.is_active = 1
      AND NOT EXISTS (
          SELECT 1 FROM box00_adn.staff_department_assignments sda
          WHERE sda.staff_id = s.id AND sda.is_active = 1
      )
);
DECLARE @v_fn_oid INT = OBJECT_ID('dbo.fn_rls_dept_company_demo');
DECLARE @v_col_exists INT = (
    SELECT COUNT(*) FROM sys.columns
    WHERE object_id = OBJECT_ID('dome_iam.roles') AND name = 'requires_token_level'
);

PRINT N'  staff legacy con dept:                ' + CAST(@v_staff_legacy AS NVARCHAR(10));
PRINT N'  staff_department_assignments active:  ' + CAST(@v_sda_rows AS NVARCHAR(10));
PRINT N'  INV-AUTH-DEPT-N-N-COVERAGE violations:' + CAST(@v_inv_violations AS NVARCHAR(10));
PRINT N'  fn_rls_dept_company_demo OBJECT_ID:   ' + ISNULL(CAST(@v_fn_oid AS NVARCHAR(20)), N'NULL');
PRINT N'  dome_iam.roles.requires_token_level:  ' + CAST(@v_col_exists AS NVARCHAR(10));

IF @v_inv_violations > 0
    PRINT N'  !! INV violations >0 — REVISAR antes de Sprint 1.B';
ELSE
    PRINT N'  OK INV-AUTH-DEPT-N-N-COVERAGE = 0 violaciones';

PRINT N'==== V671 fin ====';
GO
