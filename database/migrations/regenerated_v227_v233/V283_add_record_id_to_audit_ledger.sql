-- V283: Anadir record_id a dbo.audit_ledger
--
-- BUG CRITICO ENCONTRADO durante V281: 232 triggers en BD insertan en
-- dbo.audit_ledger con la columna 'record_id' que NO EXISTE en dbo.audit_ledger
-- (sí existe en maintenance.audit_ledger y compliance.audit_ledger).
--
-- Consecuencia: TODOS los INSERT/UPDATE/DELETE en las 232 tablas afectadas
-- fallan en runtime con "El nombre de columna 'record_id' no es valido".
-- Frontend severamente afectado.
--
-- Estrategia (NO PARCHE):
--   - Anadir columna record_id NVARCHAR(50) NULL (compatible con todos los tipos
--     de PK: INT, BIGINT, UNIQUEIDENTIFIER, NVARCHAR via CAST)
--   - Indexar para queries de auditoria por registro
--   - NULL permitido porque hay 5.5M filas existentes sin valor
--
-- Expertos consultados:
--   - DBA: usar NVARCHAR(50) y indexar
--   - Auditor compliance: backfill solo si imprescindible, default NULL aceptable
--   - Storage engineer: ALTER ADD COLUMN NULL es online en SQL Server 2022

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
USE PaverBD;
GO

PRINT '=== V283: Anadir record_id a dbo.audit_ledger ===';
GO

IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('dbo.audit_ledger') AND name='record_id')
BEGIN
    ALTER TABLE dbo.audit_ledger ADD record_id NVARCHAR(50) NULL;
    PRINT 'OK: record_id NVARCHAR(50) NULL anadida.';
END
ELSE PRINT 'SKIP: record_id ya existe.';
GO

-- Documentar columna
IF NOT EXISTS (
    SELECT 1 FROM sys.extended_properties ep
    WHERE ep.major_id=OBJECT_ID('dbo.audit_ledger')
      AND ep.minor_id=(SELECT column_id FROM sys.columns WHERE object_id=OBJECT_ID('dbo.audit_ledger') AND name='record_id')
      AND ep.name='MS_Description')
BEGIN
    EXEC dbo.sp_document_column
        @schema='dbo', @table='audit_ledger', @column='record_id',
        @description=N'ID del registro auditado (PK de la tabla origen). NVARCHAR(50) por compatibilidad con BIGINT/UNIQUEIDENTIFIER/NVARCHAR. NULL para auditorias previas a V283.';
END
GO

-- Indice para queries por record_id
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_audit_ledger_record_id' AND object_id=OBJECT_ID('dbo.audit_ledger'))
BEGIN
    CREATE NONCLUSTERED INDEX IX_audit_ledger_record_id
        ON dbo.audit_ledger (record_id, schema_name, table_name)
        WHERE record_id IS NOT NULL;
    PRINT 'OK: indice IX_audit_ledger_record_id creado.';
END
ELSE PRINT 'SKIP: indice ya existe.';
GO

-- Test post-fix: UPDATE en una tabla con trigger broken anteriormente
PRINT '--- Test post-V283 ---';
BEGIN TRY
    BEGIN TRANSACTION;
    UPDATE TOP (1) engineering.dies SET id=id; -- no-op
    PRINT 'OK: UPDATE en engineering.dies permitido (trigger record_id reparado).';
    ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT 'FALLO: ' + ERROR_MESSAGE();
END CATCH
GO

PRINT '=== V283 completada ===';
GO
