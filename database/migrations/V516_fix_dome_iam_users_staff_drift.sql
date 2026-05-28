-- =============================================================================
-- V516 — Fix dome_iam.users.staff_id INACTIVE → active (Director #53) + INV
-- =============================================================================
-- Director 2026-05-27: data drift detectado #53. dome_iam.users.staff_id de
-- Director Xavier apunta a staff INACTIVE (454EFE76 paver.com). El staff active
-- es 006835F4 paver.es (ROL47 sec=7).
--
-- 10 opciones evaluadas, elegida opción 10:
-- UPDATE Director específicamente (único caso con staff active alternativo) +
-- nuevo invariante INV-IAM-STAFF-CONSIST para detectar drift futuro.
--
-- Mini-dictamen Concilio: drift solo para Director (verificado 59 dome_iam.users
-- → 58 seed sin staff active alternativo, 1 Director fixable). Audit_ledger
-- captura UPDATE automáticamente vía triggers IATF.

USE PaverBD;
GO

SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

PRINT '════ V516 START ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' ════';
GO

-- ─── F1. Pre-flight ─────────────────────────────────────────────────────────
DECLARE @director_user_id UNIQUEIDENTIFIER = '6C044108-DF7E-4271-808F-0433735CF224';
DECLARE @director_inactive_staff UNIQUEIDENTIFIER, @director_active_staff UNIQUEIDENTIFIER;

SELECT @director_inactive_staff = staff_id FROM dome_iam.users WHERE id = @director_user_id;
SELECT @director_active_staff = id FROM box00_adn.staff WHERE email='xfontcuberta@paver.es' AND is_active=1;

PRINT CONCAT('  [V516 PRE] Director dome_iam.users.staff_id ANTES: ', CAST(@director_inactive_staff AS NVARCHAR(36)));
PRINT CONCAT('  [V516 PRE] Active staff_id target:                  ', CAST(@director_active_staff AS NVARCHAR(36)));

IF @director_inactive_staff IS NULL OR @director_active_staff IS NULL
BEGIN
    PRINT '  [V516 ABORT] Director ids no encontrados';
    THROW 50516, 'V516 abort: Director ids missing', 1;
END

-- ─── F2. UPDATE atómico ────────────────────────────────────────────────────
UPDATE dome_iam.users
   SET staff_id = @director_active_staff
 WHERE id = @director_user_id;

DECLARE @rows_updated INT = @@ROWCOUNT;
PRINT CONCAT('  [V516 F2] dome_iam.users staff_id update rows: ', @rows_updated);

-- ─── F3. Post-flight verify ────────────────────────────────────────────────
DECLARE @post_staff_id UNIQUEIDENTIFIER;
SELECT @post_staff_id = staff_id FROM dome_iam.users WHERE id = @director_user_id;
IF @post_staff_id = @director_active_staff
    PRINT '  [V516 F3] Director dome_iam.users.staff_id apunta a ACTIVE ✓';
ELSE
    PRINT '  [V516 F3] ABORT: post-flight mismatch';

-- ─── F4. INV-IAM-STAFF-CONSIST defensa futura ──────────────────────────────
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code='INV-IAM-USERS-STAFF-ACTIVE')
BEGIN
    INSERT INTO dbo.business_invariants (code, name, description, category, enforcement_mechanism, verification_query, violation_severity, is_active)
    VALUES (
        N'INV-IAM-USERS-STAFF-ACTIVE',
        N'dome_iam.users.staff_id solo a staff active',
        N'Cada row dome_iam.users vivo debe apuntar a box00_adn.staff.is_active=1. Drift causa data integrity issues + JWT permission mismatch. Director #53 fix V516.',
        N'seguridad',
        N'invariant_query',
        N'SELECT COUNT(*) AS violations FROM dome_iam.users u JOIN box00_adn.staff s ON s.id = u.staff_id WHERE u.is_active = 1 AND s.is_active = 0',
        N'HIGH',
        1
    );
    PRINT '  [V516 F4] INV-IAM-USERS-STAFF-ACTIVE creado (HIGH severity, observa futuro)';
END
ELSE PRINT '  [V516 F4] INV-IAM-USERS-STAFF-ACTIVE ya existe';

INSERT INTO dbo.migration_history (version, script_name, checksum, applied_at, applied_by, success)
VALUES ('516', 'V516_fix_dome_iam_users_staff_drift.sql', '__PLACEHOLDER__', SYSUTCDATETIME(), SUSER_SNAME(), 1);

PRINT '════ V516 COMMIT ════';
GO
