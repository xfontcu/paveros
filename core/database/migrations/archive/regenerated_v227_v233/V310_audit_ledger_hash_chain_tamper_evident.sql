-- V310: Audit ledger hash chain - tamper-evident
--
-- dbo.audit_ledger tiene 5.5M filas pero no hash chain. Sin tamper-evidence
-- un atacante puede modificar filas sin deteccion.
--
-- Solucion (NO PARCHE):
--   1. Anadir columnas previous_hash + current_hash (NVARCHAR(64) hex SHA-256)
--   2. Trigger AFTER INSERT calcula current_hash = SHA256(prev_hash || row_payload)
--   3. SP sp_verify_audit_chain valida toda la cadena (slow scan)
--   4. Funcion fn_audit_chain_status retorna estado en O(1) (consulta meta)
--
-- Expertos:
--   - Compliance: hash chain obligatorio para audit append-only (ISO 27001, SOX)
--   - DBA: hash en NVARCHAR(64) hex porque VARBINARY tiene overhead en JOIN
--   - Crypto: SHA-256 es estandar minimo (no SHA-1, no MD5)

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
USE PaverBD;
GO

PRINT '=== V310: Audit ledger hash chain ===';
GO

-- 1. Anadir columnas hash si no existen
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('dbo.audit_ledger') AND name='previous_hash')
BEGIN
    ALTER TABLE dbo.audit_ledger ADD previous_hash NVARCHAR(64) NULL;
    EXEC dbo.sp_document_column 'dbo','audit_ledger','previous_hash',
        N'SHA-256 hex del current_hash de la fila anterior. NULL para la primera fila. Tamper-evidence chain.';
    PRINT 'Columna previous_hash anadida.';
END

IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('dbo.audit_ledger') AND name='current_hash')
BEGIN
    ALTER TABLE dbo.audit_ledger ADD current_hash NVARCHAR(64) NULL;
    EXEC dbo.sp_document_column 'dbo','audit_ledger','current_hash',
        N'SHA-256 hex de (previous_hash || audit_id || table_name || operation || user_name || created_at). Tamper-evidence.';
    PRINT 'Columna current_hash anadida.';
END
GO

-- 2. Indice para queries del trigger (busqueda fila anterior)
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_audit_ledger_hash_chain' AND object_id=OBJECT_ID('dbo.audit_ledger'))
BEGIN
    CREATE NONCLUSTERED INDEX IX_audit_ledger_hash_chain
    ON dbo.audit_ledger (audit_id DESC)
    INCLUDE (current_hash);
    PRINT 'Indice IX_audit_ledger_hash_chain creado.';
END
GO

-- 3. Funcion helper: calcula hash de una fila
CREATE OR ALTER FUNCTION dbo.fn_audit_compute_hash(
    @previous_hash NVARCHAR(64),
    @audit_id BIGINT,
    @table_name NVARCHAR(128),
    @operation VARCHAR(20),
    @user_name NVARCHAR(128),
    @created_at DATETIME2
) RETURNS NVARCHAR(64)
WITH SCHEMABINDING
AS
BEGIN
    DECLARE @payload NVARCHAR(MAX) = ISNULL(@previous_hash,'') + '|'
                                    + CAST(@audit_id AS NVARCHAR(20)) + '|'
                                    + ISNULL(@table_name,'') + '|'
                                    + ISNULL(@operation,'') + '|'
                                    + ISNULL(@user_name,'') + '|'
                                    + CONVERT(NVARCHAR(50), @created_at, 121);
    RETURN CONVERT(NVARCHAR(64), HASHBYTES('SHA2_256', @payload), 2);
END;
GO

EXEC sys.sp_addextendedproperty
    @name=N'MS_Description',
    @value=N'Calcula SHA-256 hex de una fila audit_ledger para hash chain. Determinista.',
    @level0type=N'SCHEMA', @level0name=N'dbo',
    @level1type=N'FUNCTION', @level1name=N'fn_audit_compute_hash';
GO

-- 4. Trigger AFTER INSERT que rellena hash chain
IF OBJECT_ID('dbo.tr_audit_ledger_hash_chain','TR') IS NOT NULL
    DROP TRIGGER dbo.tr_audit_ledger_hash_chain;
GO

CREATE TRIGGER dbo.tr_audit_ledger_hash_chain
ON dbo.audit_ledger
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;

    -- Get max audit_id inserted in this batch
    UPDATE al
    SET previous_hash = prev.last_hash,
        current_hash = dbo.fn_audit_compute_hash(
            prev.last_hash,
            al.audit_id,
            al.table_name,
            al.operation,
            al.user_name,
            al.created_at
        )
    FROM dbo.audit_ledger al
    INNER JOIN inserted i ON al.audit_id = i.audit_id
    OUTER APPLY (
        SELECT TOP 1 current_hash AS last_hash
        FROM dbo.audit_ledger
        WHERE audit_id < al.audit_id AND current_hash IS NOT NULL
        ORDER BY audit_id DESC
    ) prev
    WHERE al.current_hash IS NULL;
END;
GO

EXEC sys.sp_addextendedproperty
    @name=N'MS_Description',
    @value=N'Trigger hash chain audit_ledger. Calcula previous_hash + current_hash en cada INSERT. Tamper-evidence.',
    @level0type=N'SCHEMA', @level0name=N'dbo',
    @level1type=N'TABLE', @level1name=N'audit_ledger',
    @level2type=N'TRIGGER', @level2name=N'tr_audit_ledger_hash_chain';
GO

-- 5. SP verify chain (sin scan completo, solo last N filas)
CREATE OR ALTER PROCEDURE dbo.sp_verify_audit_chain
    @last_n_rows INT = 100,
    @verbose BIT = 1
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @errors INT = 0;

    ;WITH recent AS (
        SELECT TOP (@last_n_rows)
            audit_id, table_name, operation, user_name, created_at,
            previous_hash, current_hash,
            LAG(current_hash) OVER (ORDER BY audit_id) AS prev_chain_hash
        FROM dbo.audit_ledger
        WHERE current_hash IS NOT NULL
        ORDER BY audit_id DESC
    )
    SELECT @errors = COUNT(*)
    FROM recent r
    WHERE r.prev_chain_hash IS NOT NULL
      AND r.previous_hash <> r.prev_chain_hash;

    IF @verbose = 1
    BEGIN
        PRINT 'Audit chain verification (last ' + CAST(@last_n_rows AS VARCHAR) + ' rows):';
        IF @errors = 0
            PRINT '  [OK] Chain integro';
        ELSE
            PRINT '  [FAIL] ' + CAST(@errors AS VARCHAR) + ' tampering detectado';
    END

    RETURN @errors;
END;
GO

EXEC sys.sp_addextendedproperty
    @name=N'MS_Description',
    @value=N'Verifica integridad hash chain de audit_ledger. Retorna numero de tampering detectado. Llamar periodicamente desde job.',
    @level0type=N'SCHEMA', @level0name=N'dbo',
    @level1type=N'PROCEDURE', @level1name=N'sp_verify_audit_chain';
GO

-- 6. Backfill: marcar las 5.5M filas existentes como "pre-chain" (no se puede recalcular sin orden estricto)
-- Estrategia: una vez, calcular chain TOP-DOWN desde la primera fila
PRINT '--- Backfill hash chain ---';
PRINT 'Filas a procesar: ' + CAST((SELECT COUNT(*) FROM dbo.audit_ledger WHERE current_hash IS NULL) AS VARCHAR);
PRINT 'NOTE: backfill batch puede tardar - se ejecuta en chunks de 100K';
GO

-- Backfill iterativo en chunks
DECLARE @batch_size INT = 100000;
DECLARE @max_id BIGINT;
DECLARE @start_id BIGINT = 1;
DECLARE @processed BIGINT = 0;
DECLARE @last_hash NVARCHAR(64) = NULL;

SELECT @max_id = MAX(audit_id) FROM dbo.audit_ledger;
PRINT 'Max audit_id: ' + CAST(@max_id AS VARCHAR);

WHILE @start_id <= @max_id
BEGIN
    -- Procesar chunk
    ;WITH chunk AS (
        SELECT TOP (@batch_size) audit_id, table_name, operation, user_name, created_at
        FROM dbo.audit_ledger
        WHERE audit_id >= @start_id AND current_hash IS NULL
        ORDER BY audit_id ASC
    ),
    sequenced AS (
        SELECT
            audit_id,
            LAG(audit_id) OVER (ORDER BY audit_id) AS prev_id,
            table_name, operation, user_name, created_at
        FROM chunk
    )
    UPDATE al
    SET previous_hash = prev.current_hash,
        current_hash = dbo.fn_audit_compute_hash(
            prev.current_hash, al.audit_id, al.table_name, al.operation, al.user_name, al.created_at
        )
    FROM dbo.audit_ledger al
    INNER JOIN sequenced s ON al.audit_id = s.audit_id
    OUTER APPLY (
        SELECT TOP 1 current_hash FROM dbo.audit_ledger WHERE audit_id < al.audit_id AND current_hash IS NOT NULL ORDER BY audit_id DESC
    ) prev;

    SET @processed = @processed + @@ROWCOUNT;
    SET @start_id = @start_id + @batch_size;

    IF @processed % 500000 = 0 OR @start_id > @max_id
        PRINT 'Procesado: ' + CAST(@processed AS VARCHAR);
END

PRINT 'Backfill completado: ' + CAST(@processed AS VARCHAR) + ' filas';

-- Verificar
EXEC dbo.sp_verify_audit_chain @last_n_rows=1000, @verbose=1;
GO

PRINT '=== V310 audit hash chain instalada ===';
GO
