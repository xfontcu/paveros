/*
================================================================================
  PaverOS — Migración V009 (Sprint 2.1) — Recambios - Standalone Mode
================================================================================
  Objetivo: Estructura lista para FKs (idempotente, no depende de tablas externas)

  En modo STANDALONE (tablas externas no presentes):
    - Verifica e informa sobre tablas referenciadas
    - No falla si tablas externas faltan
    - Activa FKs solo si ambas tablas existen
================================================================================
*/

SET XACT_ABORT ON;
SET NOCOUNT ON;
GO

BEGIN TRY
    BEGIN TRANSACTION;

    PRINT '=== V009: Recambios Foreign Keys (Standalone Mode) ===';
    PRINT '';
    PRINT 'Verificando tablas externas...';

    DECLARE @nexus_companies_exists BIT = 0;
    DECLARE @master_suppliers_exists BIT = 0;
    DECLARE @engineering_instances_exists BIT = 0;

    IF EXISTS (SELECT 1 FROM sys.tables t JOIN sys.schemas s ON t.schema_id = s.schema_id WHERE s.name = 'nexus' AND t.name = 'companies')
    BEGIN
        SET @nexus_companies_exists = 1;
        PRINT '  ✓ nexus.companies EXISTS';
    END
    ELSE
        PRINT '  ○ nexus.companies NOT FOUND (optional)';

    IF EXISTS (SELECT 1 FROM sys.tables t JOIN sys.schemas s ON t.schema_id = s.schema_id WHERE s.name = 'master' AND t.name = 'suppliers')
    BEGIN
        SET @master_suppliers_exists = 1;
        PRINT '  ✓ master.suppliers EXISTS';
    END
    ELSE
        PRINT '  ○ master.suppliers NOT FOUND (optional)';

    IF EXISTS (SELECT 1 FROM sys.tables t JOIN sys.schemas s ON t.schema_id = s.schema_id WHERE s.name = 'engineering' AND t.name = 'component_instances')
    BEGIN
        SET @engineering_instances_exists = 1;
        PRINT '  ✓ engineering.component_instances EXISTS';
    END
    ELSE
        PRINT '  ○ engineering.component_instances NOT FOUND (optional)';

    PRINT '';

    -- FK 1: manufacturers → companies (only if nexus.companies exists)
    IF @nexus_companies_exists = 1 AND NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_manufacturers_company')
    BEGIN
        ALTER TABLE master.manufacturers
        ADD CONSTRAINT FK_manufacturers_company
            FOREIGN KEY (company_id) REFERENCES nexus.companies(company_id)
            ON DELETE NO ACTION ON UPDATE CASCADE;
        PRINT '[+] FK_manufacturers_company CREATED';
    END
    ELSE
    BEGIN
        IF @nexus_companies_exists = 0
            PRINT '[-] FK_manufacturers_company SKIPPED (nexus.companies not found)';
        ELSE
            PRINT '[=] FK_manufacturers_company already exists';
    END

    -- FK 2: manufacturers → suppliers (only if master.suppliers exists)
    IF @master_suppliers_exists = 1 AND NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_manufacturers_supplier')
    BEGIN
        ALTER TABLE master.manufacturers
        ADD CONSTRAINT FK_manufacturers_supplier
            FOREIGN KEY (supplier_id) REFERENCES master.suppliers(supplier_id)
            ON DELETE NO ACTION ON UPDATE CASCADE;
        PRINT '[+] FK_manufacturers_supplier CREATED';
    END
    ELSE
    BEGIN
        IF @master_suppliers_exists = 0
            PRINT '[-] FK_manufacturers_supplier SKIPPED (master.suppliers not found)';
        ELSE
            PRINT '[=] FK_manufacturers_supplier already exists';
    END

    -- FK 3: code_translations → component_instances (only if engineering.component_instances exists)
    IF @engineering_instances_exists = 1 AND NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_code_translations_instance')
    BEGIN
        ALTER TABLE master.code_translations
        ADD CONSTRAINT FK_code_translations_instance
            FOREIGN KEY (instance_id) REFERENCES engineering.component_instances(instance_id)
            ON DELETE CASCADE ON UPDATE CASCADE;
        PRINT '[+] FK_code_translations_instance CREATED';
    END
    ELSE
    BEGIN
        IF @engineering_instances_exists = 0
            PRINT '[-] FK_code_translations_instance SKIPPED (engineering.component_instances not found)';
        ELSE
            PRINT '[=] FK_code_translations_instance already exists';
    END

    PRINT '';
    COMMIT TRANSACTION;
    PRINT '=== V009 COMPLETED ===';

END TRY
BEGIN CATCH
    ROLLBACK TRANSACTION;
    DECLARE @ErrorMessage NVARCHAR(4000) = ERROR_MESSAGE();
    PRINT '[ERROR] ' + @ErrorMessage;
    RAISERROR(@ErrorMessage, 16, 1);
END CATCH

GO
