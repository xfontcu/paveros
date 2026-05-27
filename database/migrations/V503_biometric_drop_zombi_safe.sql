-- =============================================================================
-- V503 — Sub-V503 segura: DROP 4 tablas biométricas zombi + INV-BIO-NO-FIXTURES
-- =============================================================================
-- Director 2026-05-27: "aplica la versión sub-V503 segura" tras pre-flight
-- exhaustivo #44. Solo DROPs sin riesgo (0 código vivo, test fixtures o vacías).
--
-- NO toca (decisión arquitectónica futura):
--   • security.biometric_signatures (0 filas, código vivo webauthn_real.py)
--   • auth.webauthn_challenges (0 filas, código vivo webauthn_real.py)
--   • dome_sec.fido2_credentials (NO existe, endpoint auth.py /fido2/login ROTO)
--   • box00_adn.staff_biometrics (3 filas activas, Sistema A planta)
--   • dbo.biometric_audit_log (5.5M audit blockchain immutable)
--
-- Verificaciones pre-flight (todas pasadas):
--   ✅ public_key = 0x48656C6C6F ("Hello") en 56 dome_iam test fixtures
--   ✅ 0 código vivo referencia las 4 tablas a borrar
--   ✅ 0 vistas dependientes
--   ✅ FK dbo.biometric_audit_log → dome_iam: mal diseñada (audit immutable
--      NO debe tener FK enforced — sobrevivir a borrado origen)

USE PaverBD;
GO

SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

PRINT '════ V503 START ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' ════';
GO

-- ─── F1. Pre-flight counts ──────────────────────────────────────────────────
DECLARE @pre_dome_iam INT, @pre_dome_biom_fido2 INT, @pre_dome_biom_keys INT, @pre_dome_biom_enroll INT;
SELECT @pre_dome_iam = COUNT(*) FROM dome_iam.biometric_credentials;
SELECT @pre_dome_biom_fido2 = COUNT(*) FROM dome_biometric.fido2_credentials;
SELECT @pre_dome_biom_keys = COUNT(*) FROM dome_biometric.webauthn_keys;
SELECT @pre_dome_biom_enroll = COUNT(*) FROM dome_biometric.biometric_enrollments;
PRINT CONCAT('  [V503 PRE] dome_iam.biometric_credentials: ', @pre_dome_iam, ' (test fixtures Hello)');
PRINT CONCAT('  [V503 PRE] dome_biometric.fido2_credentials: ', @pre_dome_biom_fido2, ' (zombi)');
PRINT CONCAT('  [V503 PRE] dome_biometric.webauthn_keys: ', @pre_dome_biom_keys, ' (zombi)');
PRINT CONCAT('  [V503 PRE] dome_biometric.biometric_enrollments: ', @pre_dome_biom_enroll, ' (test)');

-- ─── F2. DROP FK desde biometric_audit_log (audit immutable no debe FK) ────
IF EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name='FK__biometric__crede__46FFC601')
BEGIN
    ALTER TABLE dbo.biometric_audit_log DROP CONSTRAINT FK__biometric__crede__46FFC601;
    PRINT '  [V503 F2] FK biometric_audit_log → dome_iam dropeada (audit immutable principle)';
END
ELSE PRINT '  [V503 F2] FK ya no existe, skip';

-- ─── F3. DROP 4 tablas zombi ────────────────────────────────────────────────
DROP TABLE IF EXISTS dome_iam.biometric_credentials;
PRINT '  [V503 F3.1] dome_iam.biometric_credentials DROP (56 test Hello)';

DROP TABLE IF EXISTS dome_biometric.fido2_credentials;
PRINT '  [V503 F3.2] dome_biometric.fido2_credentials DROP (zombi 0)';

DROP TABLE IF EXISTS dome_biometric.webauthn_keys;
PRINT '  [V503 F3.3] dome_biometric.webauthn_keys DROP (zombi 0)';

DROP TABLE IF EXISTS dome_biometric.biometric_enrollments;
PRINT '  [V503 F3.4] dome_biometric.biometric_enrollments DROP (test 2)';

-- ─── F4. INV-BIO-NO-FIXTURES (prevenir test fixtures futuros) ──────────────
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code='INV-BIO-NO-FIXTURE')
BEGIN
    INSERT INTO dbo.business_invariants (code, name, description, category, enforcement_mechanism, verification_query, violation_severity, is_active)
    VALUES (
        N'INV-BIO-NO-FIXTURE',
        N'Sin test fixtures biométricos en BD',
        N'Cualquier credential_id con public_key/public_key_cose conocido como test (Hello, 0x4869, etc.) es violation. Director #44 Biometría 2026-05-27.',
        N'seguridad',
        N'invariant_query',
        N'SELECT COUNT(*) AS violations FROM security.biometric_signatures WHERE public_key_cose IN (CAST(''Hello'' AS varbinary(MAX)), CAST(''test'' AS varbinary(MAX)), 0x4869)',
        N'HIGH',
        1
    );
    PRINT '  [V503 F4] INV-BIO-NO-FIXTURE creado';
END
ELSE PRINT '  [V503 F4] INV-BIO-NO-FIXTURE ya existe, skip';

-- ─── F5. Post-flight verificación ───────────────────────────────────────────
DECLARE @post INT;
SELECT @post = COUNT(*) FROM sys.tables WHERE name IN ('biometric_credentials','fido2_credentials','webauthn_keys','biometric_enrollments')
  AND schema_id IN (SCHEMA_ID('dome_iam'), SCHEMA_ID('dome_biometric'));
PRINT CONCAT('  [V503 POST] Tablas restantes (esperado 0): ', @post);

-- Migration history
INSERT INTO dbo.migration_history (version, script_name, checksum, applied_at, applied_by, success)
VALUES ('503', 'V503_biometric_drop_zombi_safe.sql', '415805F0C55E89C8F2EA5E88A866CF702C6E7FA3D2D465ABBC085321C98A823E', SYSUTCDATETIME(), SUSER_SNAME(), 1);

PRINT '════ V503 COMMIT ════';
GO
