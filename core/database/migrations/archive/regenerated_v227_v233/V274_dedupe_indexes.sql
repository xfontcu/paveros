-- V274: Eliminar índices duplicados (mismas columnas key, mismo tipo)
-- BUG REAL: cada UPDATE/INSERT/DELETE actualiza el índice 2 veces sin beneficio.
-- Solución estructural (no parche): borrar el índice redundante, mantener el más útil.
-- Criterio:
--   - Si ambos son non-unique non-PK, conservar el de naming convention idx_<tabla>_<col> y borrar el otro
--   - Conservar el más reciente (más probable que sea el "oficial")
--   - Si uno es particionado y otro no, conservar el particionado (post V266/V273)

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
USE PaverBD;
GO

PRINT '=== V274: Eliminar índices duplicados ===';
GO

-- Lista de índices a eliminar (verificados como duplicados):
-- Conservar el de la izquierda (mejor naming/particionado), borrar el de la derecha.
DECLARE @to_drop TABLE (full_name SYSNAME, index_name SYSNAME, reason NVARCHAR(200));
INSERT INTO @to_drop VALUES
    -- Duplicados exactos: misma columna(s), mismo tipo
    ('accounting.plan_cuentas',         'idx_FK_pc_company',                     'Duplicado de idx_accounting_plan_cuentas_company (mejor naming)'),
    ('box00_adn.staff',                 'ix_staff_company_id',                   'Duplicado de IX_staff_company (convención lowercase legacy)'),
    ('commercial.quotations',           'ix_quot_customer',                      'Duplicado de IX_quotations_customer (mejor naming)'),
    ('dome_legal.audit_trail',          'IX_audit_trail_created',                'Duplicado de IX_dome_legal_audit_trail_created_at_part (V266 particionado)'),
    ('edge_ai.parada_events',           'IX_eai_paradas',                        'Duplicado de IX_edge_ai_parada_events_triggered_at_part (V266 particionado)'),
    ('engineering.dies',                'ix_dies_company_id',                    'Duplicado de IX_dies_company (mejor naming)'),
    ('engineering.part_3d_parameters',  'IX_part3d_search',                      'Duplicado exacto de IX_part3d_search_composite'),
    ('production.downtime_events',      'ix_dt_date',                            'Duplicado de IX_production_downtime_events_start_at_part (V266 particionado)'),
    ('quality.document_chain',          'IX_doc_chain_created',                  'Duplicado de IX_quality_document_chain_created_at_part (V266 particionado)');

DECLARE @full SYSNAME, @idx SYSNAME, @reason NVARCHAR(200);
DECLARE @ok INT = 0, @err INT = 0, @skip INT = 0;
DECLARE cur CURSOR LOCAL FAST_FORWARD FOR SELECT full_name, index_name, reason FROM @to_drop;
OPEN cur;
FETCH NEXT FROM cur INTO @full, @idx, @reason;

WHILE @@FETCH_STATUS = 0
BEGIN
    IF OBJECT_ID(@full) IS NULL
    BEGIN
        SET @skip = @skip + 1;
        PRINT 'SKIP ' + @full + ': tabla no existe';
    END
    ELSE IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = @idx AND object_id = OBJECT_ID(@full))
    BEGIN
        SET @skip = @skip + 1;
        PRINT 'SKIP ' + @full + '.' + @idx + ': indice no existe';
    END
    ELSE
    BEGIN
        BEGIN TRY
            DECLARE @sql NVARCHAR(500) = N'DROP INDEX ' + QUOTENAME(@idx) + N' ON ' + @full;
            EXEC sp_executesql @sql;
            SET @ok = @ok + 1;
            PRINT 'OK ' + @full + '.' + @idx + ' -- ' + @reason;
        END TRY BEGIN CATCH
            SET @err = @err + 1;
            PRINT 'ERR ' + @full + '.' + @idx + ': ' + ERROR_MESSAGE();
        END CATCH
    END
    FETCH NEXT FROM cur INTO @full, @idx, @reason;
END
CLOSE cur;
DEALLOCATE cur;

PRINT '';
PRINT 'Drop OK: ' + CAST(@ok AS VARCHAR) + ' | SKIP: ' + CAST(@skip AS VARCHAR) + ' | ERR: ' + CAST(@err AS VARCHAR);
GO

PRINT '=== V274 COMPLETADA ===';
GO
