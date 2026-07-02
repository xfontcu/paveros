-- V009 SIMPLE: Foreign Keys (Solo si tablas existen)
USE PaverBD_STAGING;
GO

PRINT '[V009] Activar Foreign Keys (modo standalone)';

-- Solo crear FK si master.suppliers existe
IF OBJECT_ID('master.suppliers', 'U') IS NOT NULL
    AND NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_manufacturers_supplier')
BEGIN
    ALTER TABLE master.manufacturers
    ADD CONSTRAINT FK_manufacturers_supplier
        FOREIGN KEY (supplier_id) REFERENCES master.suppliers(supplier_id);
    PRINT '[V009] FK_manufacturers_supplier CREADA';
END
ELSE
BEGIN
    PRINT '[V009] FK_manufacturers_supplier: skipped (tabla no existe o FK ya existe)';
END

-- Solo crear FK si engineering.component_instances existe
IF OBJECT_ID('engineering.component_instances', 'U') IS NOT NULL
    AND NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_code_translations_instance')
BEGIN
    ALTER TABLE master.code_translations
    ADD CONSTRAINT FK_code_translations_instance
        FOREIGN KEY (instance_id) REFERENCES engineering.component_instances(instance_id);
    PRINT '[V009] FK_code_translations_instance CREADA';
END
ELSE
BEGIN
    PRINT '[V009] FK_code_translations_instance: skipped (tabla no existe o FK ya existe)';
END

PRINT '[V009] COMPLETADA';
GO
