-- Migration 202: Seed data para tablas útiles vacías
-- Objetivo: Preparar framework tables con estructura inicial para modules
-- Garantía: Inserts seguros, no afectan datos existentes, idempotentes

PRINT '[202] Preparando seed data para tablas framework vacías'

-- ============================================================================
-- CATEGORIA 1: ACCOUNTING/FISCAL (journal entries)
-- ============================================================================

PRINT '[202.1] Inicializando accounting.asiento framework...'

BEGIN TRY
    IF (SELECT COUNT(*) FROM [accounting].[asiento]) = 0
    BEGIN
        -- Crear asiento tipo 0 (plantilla) - código PGC 2007
        INSERT INTO [accounting].[asiento] (
            company_id, codigo_asiento, fecha_asiento, descripcion, documento_referencia,
            estado, creado_por, creado_fecha
        )
        VALUES (
            (SELECT TOP 1 id FROM [box00_adn].[companies]),
            '00000',
            CAST(SYSUTCDATETIME() AS DATE),
            '[TEMPLATE] Plantilla de asientos contables - PGC 2007',
            'SETUP',
            'draft',
            SUSER_NAME(),
            SYSUTCDATETIME()
        )
        PRINT '[202.1] Asiento template creado'
    END
    ELSE
        PRINT '[202.1] asiento ya tiene datos'
END TRY
BEGIN CATCH
    PRINT '[202.1] No se pudo inicializar asiento (tabla no existe o error permiso)'
END CATCH

-- ============================================================================
-- CATEGORIA 2: COMPLIANCE (audit frameworks)
-- ============================================================================

PRINT '[202.2] Inicializando compliance framework...'

BEGIN TRY
    IF (SELECT COUNT(*) FROM [compliance].[supplier_is_checklist]) = 0
    BEGIN
        INSERT INTO [compliance].[supplier_is_checklist] (
            checklist_name, checklist_version, is_standard, created_by, created_at
        )
        VALUES (
            'ISO 9001:2015 Supplier Audit Checklist',
            '1.0',
            'ISO_9001',
            SUSER_NAME(),
            SYSUTCDATETIME()
        )
        PRINT '[202.2] Compliance checklist template creado'
    END
END TRY
BEGIN CATCH
    PRINT '[202.2] No se pudo inicializar compliance checklist'
END CATCH

-- ============================================================================
-- CATEGORIA 3: AI/ML (prediction framework)
-- ============================================================================

PRINT '[202.3] Inicializando AI framework...'

BEGIN TRY
    IF (SELECT COUNT(*) FROM [ai].[predictions]) = 0
    BEGIN
        INSERT INTO [ai].[predictions] (
            model_id, input_features, predicted_value, confidence_score,
            model_version, created_at, status
        )
        VALUES (
            'MODEL_INIT_001',
            '{"status":"framework_initialized"}',
            0.0,
            0.0,
            '1.0',
            SYSUTCDATETIME(),
            'initialized'
        )
        PRINT '[202.3] AI predictions framework initialized'
    END
END TRY
BEGIN CATCH
    PRINT '[202.3] No se pudo inicializar AI predictions'
END CATCH

-- ============================================================================
-- CATEGORIA 4: AUDIT/TELEMETRY (audit trail header)
-- ============================================================================

PRINT '[202.4] Inicializando audit trail...'

BEGIN TRY
    IF (SELECT COUNT(*) FROM [security].[audit_trail]) = 0
    BEGIN
        INSERT INTO [security].[audit_trail] (
            table_name, operation, record_id, old_values, new_values,
            changed_by, changed_at
        )
        VALUES (
            '[SYSTEM]',
            'INIT',
            0,
            '{"status":"pre_audit"}',
            '{"status":"audit_framework_ready"}',
            'SYSTEM',
            SYSUTCDATETIME()
        )
        PRINT '[202.4] Audit trail initialized'
    END
END TRY
BEGIN CATCH
    PRINT '[202.4] No se pudo inicializar audit trail'
END CATCH

-- ============================================================================
-- CATEGORIA 5: ENGINEERING (component specs framework)
-- ============================================================================

PRINT '[202.5] Inicializando engineering specs framework...'

BEGIN TRY
    IF (SELECT COUNT(*) FROM [engineering].[tolerance_feedback]) = 0
    BEGIN
        INSERT INTO [engineering].[tolerance_feedback] (
            die_component_id, feedback_type, tolerance_value, created_by, created_at
        )
        VALUES (
            (SELECT TOP 1 id FROM [engineering].[die_components] WHERE id IS NOT NULL),
            'SETUP',
            0.0,
            SUSER_NAME(),
            SYSUTCDATETIME()
        )
        PRINT '[202.5] Tolerance feedback framework initialized'
    END
END TRY
BEGIN CATCH
    PRINT '[202.5] No se pudo inicializar tolerance feedback (normal si no hay die_components)'
END CATCH

-- ============================================================================
-- VALIDACION
-- ============================================================================

PRINT '[202] Validando seed data initialization...'

DECLARE @audit_count INT = (SELECT COUNT(*) FROM [security].[audit_trail])
DECLARE @accounting_count INT = (SELECT COUNT(*) FROM [accounting].[asiento])

PRINT CONCAT('[202] Audit trail records: ', @audit_count)
PRINT CONCAT('[202] Accounting asientos: ', @accounting_count)

PRINT '[202] Migration 202 COMPLETADA'
