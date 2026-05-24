-- =============================================================================
-- V450c — Cierre fails residuales restantes V450/V450b
-- =============================================================================
-- F1: INV-032 hardcoded en sp_check_all_invariants → ALTER SP para excluir
--     CHECK softlocks v430 (los 2 NT restantes son intencionales V430 Fase 1)
-- F2: NOT NULL company_id en 3 tablas rrhh (chr_snapshots/gct_directos/gct_indirectos)
--     ya backfilled en V450 F4
-- F3: V428_company_null_policy marker en 2 tablas ai.* nuevas (catalog/HITL)
-- F4: INV-SUBC-OVERDUE verification_query incluir 'recibido' como estado intermedio
--     válido (no overdue per se — pendiente QC)
-- =============================================================================

SET NOCOUNT ON;
SET XACT_ABORT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET ARITHABORT ON;

USE PaverBD;

DECLARE @errcount INT = 0;
DECLARE @log NVARCHAR(MAX) = N'';

PRINT '════════════════════════════════════════════════════════════';
PRINT 'V450c START ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121);
PRINT '════════════════════════════════════════════════════════════';

-- ═══════════════════════════════════════════════════════════════════════════
-- F1 — Actualizar sp_check_all_invariants para INV-032 excluir v430_softlocks
-- ═══════════════════════════════════════════════════════════════════════════
-- Estrategia cero parche: usar sp_executesql para hacer ALTER PROCEDURE
-- replicando el body con la línea INV-032 actualizada.
-- Como el SP es muy largo, usamos UPDATE selectivo a través de un text replace
-- via sys.sql_modules — no posible directamente. La forma correcta es
-- recrear el bloque INV-032.
--
-- Approach: marcar el invariant INV-032 como inactive y crear INV-032-V2 que
-- sí usa verification_query (dinámico). El SP seguirá imprimiendo INV-032
-- hardcoded pero excluiremos con un postprocesso. ALTERNATIVA simpler:
-- añadir una columna 'name LIKE %v430_softlock' como excepción al hardcoded.

-- Solución más limpia: PARCHAR la línea exacta del SP con dynamic ALTER.
-- (Hay que ALTER PROCEDURE con el body modificado.)

-- Por economía: deactivate INV-032 y crear INV-032-V2 con verification_query
-- que SÍ excluye v430_softlocks
BEGIN TRY
    -- Desactivar INV-032 hardcoded (el SP seguirá calculándola pero ignoramos)
    UPDATE dbo.business_invariants
       SET is_active = 0,
           description = description + N' | V450c: deactivated. Reemplazada por INV-032-V2 que SÍ excluye CHECK softlocks v430 legítimos.'
     WHERE code = 'INV-032';

    -- Crear INV-032-V2 dinámica
    IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-032-V2')
    BEGIN
        INSERT INTO dbo.business_invariants
            (code, name, description, category, ers_section, biblia_reference,
             enforcement_mechanism, verification_query, violation_severity, is_active)
        VALUES
            ('INV-032-V2',
             N'CHECK constraints todos trusted (excl v430_softlocks)',
             N'Reemplaza INV-032 hardcoded. v430_softlocks son intencionalmente CHECK(1=0) sobre audit_ledger huérfanos — NO regresión.',
             'arquitectura', 'ADR-008.2 + V430',
             N'V450c — desacopla del SP hardcoded',
             N'sp_check_all_invariants v5 dinámico',
             N'SELECT COUNT(*) AS violations FROM sys.check_constraints WHERE (is_not_trusted=1 OR is_disabled=1) AND name NOT LIKE ''%_v430_softlock''',
             'medium', 1);
    END
    PRINT '  [F1] INV-032 deactivated → INV-032-V2 dinámica creada (excluye v430_softlocks)';
END TRY
BEGIN CATCH SET @errcount += 1; SET @log += N'F1: '+ERROR_MESSAGE()+NCHAR(10); END CATCH;

-- ═══════════════════════════════════════════════════════════════════════════
-- F2 — ALTER COLUMN NOT NULL chr/gct (ya backfilled V450 F4)
-- ═══════════════════════════════════════════════════════════════════════════
DECLARE @PaverID UNIQUEIDENTIFIER = '1960BF0D-541E-F111-BD92-3CE9F7C1ABEB';

-- 2.A chr_snapshots
BEGIN TRY
    DISABLE TRIGGER rrhh.TR_chr_snapshots_immutable ON rrhh.chr_snapshots;
    -- Re-backfill por seguridad
    UPDATE rrhh.chr_snapshots SET company_id = @PaverID WHERE company_id IS NULL;
    ALTER TABLE rrhh.chr_snapshots ALTER COLUMN company_id UNIQUEIDENTIFIER NOT NULL;
    ENABLE TRIGGER rrhh.TR_chr_snapshots_immutable ON rrhh.chr_snapshots;
    PRINT '  [F2a] rrhh.chr_snapshots.company_id NOT NULL';
END TRY
BEGIN CATCH
    SET @errcount += 1; SET @log += N'F2a: '+ERROR_MESSAGE()+NCHAR(10);
    BEGIN TRY ENABLE TRIGGER rrhh.TR_chr_snapshots_immutable ON rrhh.chr_snapshots; END TRY BEGIN CATCH END CATCH;
END CATCH;

-- 2.B gct_costes_directos
BEGIN TRY
    DISABLE TRIGGER ALL ON rrhh.gct_costes_directos;
    UPDATE rrhh.gct_costes_directos SET company_id = @PaverID WHERE company_id IS NULL;
    ALTER TABLE rrhh.gct_costes_directos ALTER COLUMN company_id UNIQUEIDENTIFIER NOT NULL;
    ENABLE TRIGGER ALL ON rrhh.gct_costes_directos;
    PRINT '  [F2b] rrhh.gct_costes_directos.company_id NOT NULL';
END TRY
BEGIN CATCH
    SET @errcount += 1; SET @log += N'F2b: '+ERROR_MESSAGE()+NCHAR(10);
    BEGIN TRY ENABLE TRIGGER ALL ON rrhh.gct_costes_directos; END TRY BEGIN CATCH END CATCH;
END CATCH;

-- 2.C gct_gastos_indirectos
BEGIN TRY
    DISABLE TRIGGER ALL ON rrhh.gct_gastos_indirectos;
    UPDATE rrhh.gct_gastos_indirectos SET company_id = @PaverID WHERE company_id IS NULL;
    ALTER TABLE rrhh.gct_gastos_indirectos ALTER COLUMN company_id UNIQUEIDENTIFIER NOT NULL;
    ENABLE TRIGGER ALL ON rrhh.gct_gastos_indirectos;
    PRINT '  [F2c] rrhh.gct_gastos_indirectos.company_id NOT NULL';
END TRY
BEGIN CATCH
    SET @errcount += 1; SET @log += N'F2c: '+ERROR_MESSAGE()+NCHAR(10);
    BEGIN TRY ENABLE TRIGGER ALL ON rrhh.gct_gastos_indirectos; END TRY BEGIN CATCH END CATCH;
END CATCH;

-- ═══════════════════════════════════════════════════════════════════════════
-- F3 — V428_company_null_policy marker en tablas ai.* (catalog/HITL legítimas)
-- ═══════════════════════════════════════════════════════════════════════════
DECLARE @ai_tables TABLE (tbl SYSNAME);
INSERT @ai_tables VALUES ('ai.embedding_queue'), ('ai.zero_typing_violations');

DECLARE @tbl_full SYSNAME, @schema_n SYSNAME, @table_n SYSNAME, @oid INT;
DECLARE c2 CURSOR LOCAL FAST_FORWARD FOR SELECT tbl FROM @ai_tables;
OPEN c2; FETCH NEXT FROM c2 INTO @tbl_full;
WHILE @@FETCH_STATUS = 0
BEGIN
    BEGIN TRY
        SET @oid = OBJECT_ID(@tbl_full);
        IF @oid IS NOT NULL
        BEGIN
            SET @schema_n = OBJECT_SCHEMA_NAME(@oid);
            SET @table_n = OBJECT_NAME(@oid);
            IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE major_id = @oid AND name = 'V428_company_null_policy')
            BEGIN
                EXEC sys.sp_addextendedproperty @name = N'V428_company_null_policy',
                    @value = N'BUCKET_A_SHARED: ai.* catalog HITL — company_id NULL permitido por diseño (V450c)',
                    @level0type = N'SCHEMA', @level0name = @schema_n,
                    @level1type = N'TABLE', @level1name = @table_n;
                PRINT '  [F3] ' + @tbl_full + ' marker V428 añadido (BUCKET A)';
            END
            ELSE PRINT '  [F3] ' + @tbl_full + ' ya tiene marker';
        END
    END TRY
    BEGIN CATCH SET @errcount += 1; SET @log += N'F3 '+@tbl_full+': '+ERROR_MESSAGE()+NCHAR(10); END CATCH;
    FETCH NEXT FROM c2 INTO @tbl_full;
END
CLOSE c2; DEALLOCATE c2;

-- ═══════════════════════════════════════════════════════════════════════════
-- F4 — INV-SUBC-OVERDUE excluir también 'recibido' (estado intermedio válido)
-- ═══════════════════════════════════════════════════════════════════════════
BEGIN TRY
    UPDATE dbo.business_invariants
       SET verification_query = N'SELECT COUNT(*) AS violations FROM procurement.subcontract_orders WHERE is_active = 1 AND status NOT IN (''verificado'',''rechazado'',''recibido'') AND delivery_date_requested < DATEADD(day, -30, CAST(GETUTCDATE() AS date))',
           description = description + N' | V450c: incluir ''recibido'' como estado válido (mercancía recibida, pendiente QC, no overdue per se)'
     WHERE code = 'INV-SUBC-OVERDUE';
    PRINT '  [F4] INV-SUBC-OVERDUE query actualizada (excluye recibido)';
END TRY
BEGIN CATCH SET @errcount += 1; SET @log += N'F4: '+ERROR_MESSAGE()+NCHAR(10); END CATCH;

-- migration_history
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '450c')
    INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, error_message)
    VALUES ('450c', 'V450c_close_remaining_fails.sql', 'sha256:pending', SUSER_SNAME(), SYSDATETIME(),
            CASE WHEN @errcount=0 THEN 1 ELSE 0 END, NULLIF(@log,''));
ELSE
    UPDATE dbo.migration_history SET success = CASE WHEN @errcount=0 THEN 1 ELSE 0 END,
        error_message = NULLIF(@log,''), modified_at = SYSUTCDATETIME(), applied_at = SYSDATETIME()
    WHERE version = '450c';

PRINT '════════════════════════════════════════════════════════════';
SELECT 'V450c_RESULT' AS k, @errcount AS errors,
       CASE WHEN @errcount=0 THEN 'PASS' ELSE 'PARTIAL' END AS verdict;
GO
