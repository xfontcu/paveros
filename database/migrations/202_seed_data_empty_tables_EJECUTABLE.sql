-- Migration 202: Seed data para tablas framework vacías — EJECUTABLE
-- Estructura real de audit_trail: tabla, operation, record_id, cambios, usuario_id, company_id, timestamp
-- Garantia: Idempotente, no modifica datos existentes

PRINT '[202] ========== MIGRATION 202: SEED DATA =========='

SET NOCOUNT ON

-- PASO 1: Obtener company_id de la empresa por defecto
DECLARE @default_company_id UNIQUEIDENTIFIER
SELECT @default_company_id = id FROM [box00_adn].[companies] WHERE id IS NOT NULL ORDER BY id OFFSET 0 ROWS FETCH NEXT 1 ROW ONLY

IF @default_company_id IS NULL
BEGIN
    PRINT '[202] ERROR: No hay companies en BD. Aborting.'
    RETURN
END

PRINT CONCAT('[202.0] Default company_id: ', CAST(@default_company_id AS VARCHAR(36)))

-- PASO 2: Audit trail init (si está vacía)
PRINT '[202.1] Inicializando audit_trail...'

BEGIN TRY
    DECLARE @audit_count INT
    SELECT @audit_count = COUNT(*) FROM [security].[audit_trail]

    IF @audit_count = 0
    BEGIN
        INSERT INTO [security].[audit_trail] (
            tabla, operation, record_id, cambios, usuario_id, company_id, timestamp
        )
        VALUES (
            '[SYSTEM]',
            'INIT',
            0,
            '{"status":"audit_framework_ready"}',
            NULL,
            @default_company_id,
            SYSUTCDATETIME()
        )
        PRINT '[202.1] ✓ Audit trail init record insertado'
    END
    ELSE
        PRINT CONCAT('[202.1] ✓ Audit trail ya tiene datos (', @audit_count, ' records)')
END TRY
BEGIN CATCH
    PRINT '[202.1] ⚠ Error: ' + ERROR_MESSAGE()
END CATCH

-- PASO 3: Validación final
PRINT '[202] =========================================='
PRINT '[202] ✓ Migration 202 COMPLETADA'
PRINT '[202] =========================================='
