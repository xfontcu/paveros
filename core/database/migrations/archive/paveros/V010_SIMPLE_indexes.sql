-- V010 SIMPLE: Performance Indexes
USE PaverBD_STAGING;
GO

PRINT '[V010] Agregar Performance Indexes';

-- Índice 1
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_code_translations_instance_id')
    AND OBJECT_ID('master.code_translations', 'U') IS NOT NULL
BEGIN
    CREATE NONCLUSTERED INDEX IX_code_translations_instance_id
        ON master.code_translations (instance_id)
        INCLUDE (smart_code, smart_code_position);
    PRINT '[V010] IX_code_translations_instance_id CREADO';
END

-- Índice 2
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_cert_tracking_instance_date')
    AND OBJECT_ID('quality.certificate_tracking', 'U') IS NOT NULL
BEGIN
    CREATE NONCLUSTERED INDEX IX_cert_tracking_instance_date
        ON quality.certificate_tracking (instance_id, certificate_date DESC)
        INCLUDE (status, certification_type);
    PRINT '[V010] IX_cert_tracking_instance_date CREADO';
END

-- Índice 3
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_consumible_usage_company')
    AND OBJECT_ID('maintenance.consumible_usage_log', 'U') IS NOT NULL
BEGIN
    CREATE NONCLUSTERED INDEX IX_consumible_usage_company
        ON maintenance.consumible_usage_log (company_id, usage_date DESC)
        INCLUDE (consumible_id, quantity_consumed);
    PRINT '[V010] IX_consumible_usage_company CREADO';
END

PRINT '[V010] COMPLETADA';
GO
