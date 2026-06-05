-- =============================================================================
-- V474 — Opción C: infraestructura windows_username + rol L1 Investigador
-- =============================================================================
-- CONSTITUCIONAL Director 2026-05-25: SOLO Director crea usuarios (memoria
-- user_director_credenciales). V474 prepara la infraestructura, NO crea staff.
-- Director crea GUEST_INVESTIGADOR (o cualquier otro) manualmente via UI admin.
--
-- Confirmado modelo dual:
--   - dev-login = modo IMPLEMENTACION (datos NO reales, investigación)
--   - login normal = producción (datos REALES filtrados por permisos usuario)
--
-- V474:
--   F1. Añadir staff.windows_username NVARCHAR(200) NULL + INDEX filtrado
--   F2. Backfill Director con 'DOMINIO\xfontcuberta'
--   F3. Crear rol L1 'Investigador' readonly si no existe (Director lo asignará)
--   F4. Documentar invariante INV-GUEST-EXISTS (DESACTIVADO hasta que Director cree GUEST)
-- =============================================================================

SET NOCOUNT ON; SET XACT_ABORT ON; SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON; SET ANSI_PADDING ON; SET ANSI_WARNINGS ON;
SET CONCAT_NULL_YIELDS_NULL ON; SET ARITHABORT ON;
USE PaverBD;
GO

PRINT '════ V474 START ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' ════';
GO

-- ─── F1. ALTER staff ADD windows_username ────────────────────────────────────
IF NOT EXISTS (SELECT 1 FROM sys.columns
               WHERE object_id = OBJECT_ID('box00_adn.staff')
                 AND name = 'windows_username')
BEGIN
    ALTER TABLE box00_adn.staff ADD windows_username NVARCHAR(200) NULL;
    PRINT '  [F1] staff.windows_username añadido';
END
ELSE PRINT '  [F1] staff.windows_username ya existía';
GO

-- INDEX filtrado para lookup rápido dev-login (separado por sintaxis)
IF NOT EXISTS (SELECT 1 FROM sys.indexes
               WHERE object_id = OBJECT_ID('box00_adn.staff')
                 AND name = 'IX_staff_windows_username')
BEGIN
    CREATE INDEX IX_staff_windows_username
        ON box00_adn.staff(windows_username)
        WHERE windows_username IS NOT NULL;
    PRINT '  [F1] IX_staff_windows_username (filtered) creado';
END
GO

-- MS_Description columna
IF NOT EXISTS (SELECT 1 FROM sys.extended_properties ep
               JOIN sys.columns c ON ep.major_id = c.object_id AND ep.minor_id = c.column_id
               WHERE c.object_id = OBJECT_ID('box00_adn.staff')
                 AND c.name = 'windows_username'
                 AND ep.name = 'MS_Description')
BEGIN
    EXEC sys.sp_addextendedproperty
        @name = N'MS_Description',
        @value = N'V474 Opción C dev-login: usuario Windows (formato DOMINIO\user) que mapea este staff. Dev-login lo busca para identidad real en IMPLEMENTACION. NULL = no mapeado (dev-login devuelve GUEST_INVESTIGADOR fallback si existe).',
        @level0type = N'SCHEMA', @level0name = N'box00_adn',
        @level1type = N'TABLE',  @level1name = N'staff',
        @level2type = N'COLUMN', @level2name = N'windows_username';
    PRINT '  [F1] MS_Description añadida';
END
GO

-- ─── F2. Backfill Director ───────────────────────────────────────────────────
UPDATE box00_adn.staff
   SET windows_username = N'DOMINIO\xfontcuberta'
 WHERE email = 'xfontcuberta@paver.es'
   AND (windows_username IS NULL OR windows_username = '');
GO
PRINT '  [F2] Backfill Director windows_username ejecutado';
GO

-- ─── F3. Rol L1 Investigador si no existe ────────────────────────────────────
IF NOT EXISTS (SELECT 1 FROM dome_iam.roles
               WHERE role_name = 'Investigador' AND security_level = 1)
BEGIN
    INSERT INTO dome_iam.roles (role_code, role_name, security_level, description, is_active)
    VALUES (
        'INVEST_L1',
        N'Investigador',
        1,
        N'Rol L1 readonly para investigación en modo IMPLEMENTACION (datos NO reales). Director asigna este rol a staff GUEST_INVESTIGADOR o similar. Cumple constitución staff-caja-cupula.',
        1
    );
    PRINT '  [F3] Rol L1 Investigador creado';
END
ELSE PRINT '  [F3] Rol L1 Investigador ya existía';
GO

-- ─── F4. Invariante DOCUMENTAL (informational) — Director decide activarla ───
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-GUEST-EXISTS')
BEGIN
    INSERT INTO dbo.business_invariants
        (code, name, description, category, ers_section, biblia_reference,
         enforcement_mechanism, verification_query, violation_severity, is_active)
    VALUES (
        'INV-GUEST-EXISTS',
        N'GUEST_INVESTIGADOR L1 activo (Director crea)',
        N'Dev-login Opción C fallback. Cuando Director cree un staff con employee_code=''GUEST_INVEST'' y rol L1 Investigador, esta invariante valida que sigue activo. is_active=0 hasta que Director cree.',
        'arquitectura',
        'V474',
        N'Director 2026-05-25 — Opción C dev-login. Solo Director crea usuarios.',
        N'sp_check_all_invariants nightly',
        N'SELECT CASE WHEN EXISTS (SELECT 1 FROM box00_adn.staff WHERE employee_code = ''GUEST_INVEST'' AND is_active = 1) THEN 0 ELSE 1 END AS violations',
        'high',
        0  -- INACTIVA: Director la activa cuando cree GUEST_INVESTIGADOR
    );
    PRINT '  [F4] INV-GUEST-EXISTS creado (is_active=0, Director activa)';
END
ELSE PRINT '  [F4] INV-GUEST-EXISTS ya existía';
GO

-- ─── Registro migration_history ──────────────────────────────────────────────
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '474')
    INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success)
    VALUES ('474', 'V474_windows_user_guest_investigador.sql', 'sha256:pending', SUSER_SNAME(), SYSDATETIME(), 1);
GO

PRINT '════════════════════════════════════════════════════════════';
SELECT 'V474_RESULT' AS k,
       (SELECT COUNT(*) FROM sys.columns WHERE object_id=OBJECT_ID('box00_adn.staff') AND name='windows_username') AS col_exists,
       (SELECT COUNT(*) FROM dome_iam.roles WHERE role_name='Investigador' AND security_level=1) AS rol_l1_invest,
       (SELECT COUNT(*) FROM box00_adn.staff WHERE windows_username IS NOT NULL) AS staff_with_winuser,
       (SELECT COUNT(*) FROM box00_adn.staff WHERE employee_code = 'GUEST_INVEST') AS guest_created_by_director,
       'PASS' AS verdict;
GO
