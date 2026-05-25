-- V330: Marcar email en tablas de login/usuarios como PII legitimo en plain
-- ============================================================
-- ARCHIVO RECONSTRUIDO por ingenieria inversa (2026-05-12)
-- Script original PERDIDO. Este archivo reproduce el estado observable
-- a partir de dbo.pii_encryption_status (tabla creada en V289).
-- NO re-ejecutar en produccion: es solo para documentacion/reproducibilidad.
-- ============================================================
--
-- Proposito original deducido:
--   dbo.pii_encryption_status cataloga columnas con datos sensibles.
--   V289 habia catalogado dome_iam.users.email y dome_iam.login_attempts.email
--   como PLAIN_DEBT (deuda: deberian cifrarse).
--   V330 actualiza el campo 'notes' de esas dos filas para documentar
--   que el email en LOGIN es PLAIN LEGITIMO porque:
--     - Cifrar el email de login romperia la autenticacion (no se puede
--       hacer lookup con indice sobre valor cifrado sin funcion deterministica)
--     - Masking (DDM) tampoco es viable en columnas usadas en WHERE de auth
--   Compliance acepta esta excepcion con documentacion explicita.
--
-- EVIDENCIA DIRECTA en BD:
--   SELECT schema_name, table_name, column_name, encryption_status, notes
--   FROM dbo.pii_encryption_status
--   WHERE notes LIKE 'V330%'
--   -> dome_iam.login_attempts.email: "V330: Email login - PLAIN legitimo..."
--   -> dome_iam.users.email:          "V330: Email login - PLAIN legitimo..."
--
-- Objetos tocados:
--   dbo.pii_encryption_status (UPDATE en 2 filas)
--   Posiblemente: propiedad extendida en dome_iam.users y dome_iam.login_attempts

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
USE PaverBD;
GO

PRINT '=== V330: Documentar email login como PII legitimo en plain ===';
GO

-- Actualizar notas de compliance para las columnas de email de autenticacion.
-- Justificacion tecnica: el email es la clave de busqueda en el flujo de login.
-- No se puede cifrar con AES simetrico sin romper el WHERE email = @input.
-- Alternativas (hash + lookup separado) requieren refactor de toda la capa auth.
-- Decision: aceptado por compliance como excepcion documentada.

UPDATE dbo.pii_encryption_status
SET notes = N'V330: Email login - PLAIN legitimo. Masking rompe login lookup. Aceptado por compliance.'
WHERE schema_name = 'dome_iam'
  AND table_name  = 'login_attempts'
  AND column_name = 'email';

UPDATE dbo.pii_encryption_status
SET notes = N'V330: Email login - PLAIN legitimo. Masking rompe auth. Aceptado.'
WHERE schema_name = 'dome_iam'
  AND table_name  = 'users'
  AND column_name = 'email';

DECLARE @updated INT = @@ROWCOUNT;
PRINT 'V330 filas pii_encryption_status actualizadas: ' + CAST(@updated AS VARCHAR);
GO

-- Documentar decision en extended properties de las tablas afectadas
IF NOT EXISTS (
    SELECT 1 FROM sys.extended_properties
    WHERE major_id = OBJECT_ID('dome_iam.users')
      AND name = 'PII_EMAIL_LOGIN_EXCEPTION'
)
BEGIN
    EXEC sys.sp_addextendedproperty
        @name  = N'PII_EMAIL_LOGIN_EXCEPTION',
        @value = N'V330: email en columna [email] es PII PLAIN LEGITIMO. Auth flow requiere lookup exacto. No cifrar.',
        @level0type = N'SCHEMA', @level0name = N'dome_iam',
        @level1type = N'TABLE',  @level1name = N'users';
END
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.extended_properties
    WHERE major_id = OBJECT_ID('dome_iam.login_attempts')
      AND name = 'PII_EMAIL_LOGIN_EXCEPTION'
)
BEGIN
    EXEC sys.sp_addextendedproperty
        @name  = N'PII_EMAIL_LOGIN_EXCEPTION',
        @value = N'V330: email en columna [email] es PII PLAIN LEGITIMO. Registro de intentos login requiere email visible para alertas y bloqueos. No cifrar.',
        @level0type = N'SCHEMA', @level0name = N'dome_iam',
        @level1type = N'TABLE',  @level1name = N'login_attempts';
END
GO

-- Verificacion
SELECT schema_name, table_name, column_name, encryption_status, notes
FROM dbo.pii_encryption_status
WHERE schema_name = 'dome_iam'
ORDER BY table_name, column_name;

PRINT 'V330 OK.';
GO
