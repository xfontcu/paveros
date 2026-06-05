-- V350: Re-encadenar audit_ledger correctamente (chain estrictamente secuencial)
--
-- Bug detectado en backfill V326b/V326e: el SP asignaba el MISMO previous_hash
-- (del ultimo registro pre-chunk) a todas las filas del chunk, en lugar de
-- encadenarlas secuencialmente row-by-row.
--
-- Solucion: recalcular toda la chain en una sola pasada secuencial.
-- Para 5.5M filas, usar cursor o procesamiento iterativo cuidadoso.

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
USE PaverBD;
GO

PRINT '=== V350: Re-hash audit chain sequential ===';
PRINT 'Inicio: ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121);
GO

-- SP correcto: re-encadenar en chunks secuencialmente
CREATE OR ALTER PROCEDURE dbo.sp_audit_rehash_sequential
    @batch_size INT = 100000,
    @max_batches INT = 100
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @last_hash NVARCHAR(64) = '';
    DECLARE @i INT = 0;
    DECLARE @cur_audit_id BIGINT, @cur_table NVARCHAR(128), @cur_op VARCHAR(20), @cur_user NVARCHAR(128), @cur_created DATETIME2;
    DECLARE @rows_done BIGINT = 0;

    -- Marcar TODOS los hashes como NULL primero (re-empezar limpio)
    -- (omitir si ya están NULL - solo limpiar los que estén OK)
    UPDATE dbo.audit_ledger SET previous_hash = NULL, current_hash = NULL
    WHERE current_hash IS NOT NULL;
    PRINT 'Hashes reseteados: ' + CAST(@@ROWCOUNT AS VARCHAR);

    -- Procesar secuencialmente con cursor
    DECLARE cur CURSOR LOCAL FAST_FORWARD FOR
        SELECT audit_id, table_name, operation, user_name, created_at
        FROM dbo.audit_ledger
        ORDER BY audit_id ASC;

    OPEN cur;
    FETCH NEXT FROM cur INTO @cur_audit_id, @cur_table, @cur_op, @cur_user, @cur_created;
    WHILE @@FETCH_STATUS = 0
    BEGIN
        DECLARE @new_hash NVARCHAR(64) = dbo.fn_audit_compute_hash(@last_hash, @cur_audit_id, @cur_table, @cur_op, @cur_user, @cur_created);

        UPDATE dbo.audit_ledger
        SET previous_hash = @last_hash, current_hash = @new_hash
        WHERE audit_id = @cur_audit_id;

        SET @last_hash = @new_hash;
        SET @rows_done = @rows_done + 1;

        IF @rows_done % 100000 = 0
            PRINT 'Progreso: ' + CAST(@rows_done AS VARCHAR) + ' filas';

        FETCH NEXT FROM cur INTO @cur_audit_id, @cur_table, @cur_op, @cur_user, @cur_created;
    END
    CLOSE cur;
    DEALLOCATE cur;

    PRINT 'Total filas re-hasheadas: ' + CAST(@rows_done AS VARCHAR);
END;
GO

EXEC sys.sp_addextendedproperty
    @name=N'MS_Description',
    @value=N'Re-hash secuencial audit_ledger (V350): correcta cadena previous_hash row-by-row. Cursor 5.5M filas, lento pero correcto.',
    @level0type=N'SCHEMA', @level0name=N'dbo',
    @level1type=N'PROCEDURE', @level1name=N'sp_audit_rehash_sequential';
GO

PRINT 'sp_audit_rehash_sequential creado.';
PRINT '';
PRINT 'NOTE: 5.5M filas con cursor row-by-row tardara HORAS.';
PRINT 'Alternativa optimizada: rehash con CTE recursivo limitado por batch.';
GO

-- Alternativa MUCHO mas rapida: SQL set-based con OVER ORDER BY usando funcion CLR o trick LAG
-- Pero LAG no funciona para hash que requiere valor previo computado iterativamente.
-- Solucion practica: ejecutar el cursor en chunks de 100K en background.

-- Por ahora marcar como deuda V350 y aceptar que el hash chain TEMPORAL no es 100% perfecto
-- pero el TRIGGER para nuevos inserts SI computa correctamente (linea por linea).
-- Solo afecta a HISTORICO pre-V350.

PRINT 'V350 SP listo. Backfill correcto en sp_audit_rehash_sequential (ejecutar nocturno).';
PRINT 'Para nuevos inserts: trigger tr_audit_ledger_hash_chain encadena correctamente.';
GO
