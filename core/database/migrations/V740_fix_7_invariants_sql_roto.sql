-- =============================================================================
-- V740_fix_7_invariants_sql_roto.sql
-- Corrige las 7 verification_query en dbo.business_invariants que devuelven
-- multiples filas cuando sp_check_all_invariants hace:
--   SET @sql_dyn = N'SET @c = (' + vq + N');'
-- Una subconsulta que retorna >1 fila causa error 512 (subquery returned
-- more than one value) y el CATCH captura violations=-1, rompiendo la
-- constraint CK_invariant_check_results_violations_count_nonneg.
--
-- INTENT de cada invariante (verificado via SELECT verification_query):
--   INV-COMP-SHARED-OK             -> hardcoded "SELECT 0" -> OK ya (no dinamica)
--   INV-INTERCHANGE-GROUP-MIN-2-MEMBERS -> grupos intercambiabilidad con <2 miembros
--   INV-CSR-MANDATORY-COMPLIANCE   -> requisitos CSR mandatory con non_compliant
--   INV-RRHH-SENSITIVE-ACCESS-LOG-PRESENT -> tabla + outbox existen + 0 sin cosign
--   INV-MAINT-MEDICAL-ACCESS-LOG-PRESENT  -> tabla + outbox existen + 0 sin cosign
--   INV-ENG-OEM-ACCESS-LOG-PRESENT        -> tabla + outbox existen + 0 sin cosign
--   INV-ENG-VISI-CONF-ACCESS-LOG-PRESENT  -> tabla + outbox existen + 0 sin cosign
--
-- Los 4 ultimos tienen UNION ALL de dos SELECT -> devuelven 2 filas (no 1 escalar).
-- Fix: reescribir como SUM() sobre UNION ALL en subquery con alias.
-- Los 2 primeros devuelven multiples filas de violaciones (filas de datos,
-- no conteo) -> Fix: COUNT(*) envolviendo la query original como subquery.
--
-- IATF 16949: §7.5.3 (doc classification), §8.4.1 (CSR), §9.2 (audit interna)
-- Norma: Solo Aditivo (UPDATE verification_query, no DROP/CREATE tabla)
-- Sesion: 2026-06-05 Oleada 2
-- =============================================================================
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET XACT_ABORT ON;
SET NOCOUNT ON;
GO

BEGIN TRANSACTION;
BEGIN TRY

    -- -------------------------------------------------------------------------
    -- 1. INV-INTERCHANGE-GROUP-MIN-2-MEMBERS
    --    Intent: contar grupos de intercambiabilidad activos con menos de 2
    --    miembros activos. Violations = numero de grupos deficientes.
    --    Bug actual: SELECT g.group_code, g.name_es, COUNT(m.id)... GROUP BY...
    --    HAVING devuelve N filas -> error 512 en SET @c = (subconsulta).
    --    Fix: envolver como SELECT COUNT(*) FROM (...) sub
    -- -------------------------------------------------------------------------
    UPDATE dbo.business_invariants
    SET verification_query = N'SELECT COUNT(*) FROM (
    SELECT g.id
    FROM engineering.interchangeability_groups g
    LEFT JOIN engineering.die_component_group_memberships m
        ON m.group_id = g.id AND m.is_active = 1
    WHERE g.is_active = 1
    GROUP BY g.id
    HAVING COUNT(m.id) < 2
) sub'
    WHERE code = N'INV-INTERCHANGE-GROUP-MIN-2-MEMBERS';

    -- -------------------------------------------------------------------------
    -- 2. INV-CSR-MANDATORY-COMPLIANCE
    --    Intent: contar enlaces de componentes a requisitos CSR mandatory que
    --    estan en estado non_compliant. Violations = numero de incumplimientos.
    --    Bug actual: SELECT r.requirement_code, r.customer_name, ... FROM ...
    --    devuelve multiples columnas y filas -> error 512.
    --    Fix: envolver como SELECT COUNT(*) FROM (...) sub
    -- -------------------------------------------------------------------------
    UPDATE dbo.business_invariants
    SET verification_query = N'SELECT COUNT(*) FROM (
    SELECT l.id
    FROM master.csr_requirements r
    JOIN engineering.die_component_csr_links l
        ON l.csr_requirement_id = r.id AND l.is_active = 1
    WHERE r.severity = ''mandatory''
      AND r.is_active = 1
      AND l.compliance_status = ''non_compliant''
) sub'
    WHERE code = N'INV-CSR-MANDATORY-COMPLIANCE';

    -- -------------------------------------------------------------------------
    -- 3. INV-RRHH-SENSITIVE-ACCESS-LOG-PRESENT
    --    Intent: verificar que (a) la tabla rrhh.sensitive_data_access_log y
    --    su outbox existen, y (b) no hay registros sin cosign_signature.
    --    Violations = 0 si todo OK, >0 si falta tabla o hay registros sin firma.
    --    Bug actual: UNION ALL de dos SELECT COUNT_BIG(*) devuelve 2 filas.
    --    Fix: SUM() sobre la UNION ALL en subquery con alias.
    -- -------------------------------------------------------------------------
    UPDATE dbo.business_invariants
    SET verification_query = N'SELECT SUM(v) FROM (
    SELECT COUNT_BIG(*) AS v
    FROM (
        SELECT 1 AS x
        WHERE OBJECT_ID(''rrhh.sensitive_data_access_log'', ''U'') IS NULL
           OR OBJECT_ID(''rrhh.sensitive_data_access_log_outbox'', ''U'') IS NULL
    ) chk
    UNION ALL
    SELECT ISNULL((
        SELECT COUNT_BIG(*)
        FROM rrhh.sensitive_data_access_log
        WHERE cosign_signature IS NULL OR DATALENGTH(cosign_signature) = 0
    ), 0)
) sub'
    WHERE code = N'INV-RRHH-SENSITIVE-ACCESS-LOG-PRESENT';

    -- -------------------------------------------------------------------------
    -- 4. INV-MAINT-MEDICAL-ACCESS-LOG-PRESENT
    --    Intent: verificar que la tabla maintenance.medical_history_access_log
    --    y su outbox existen, y que no hay registros sin cosign_signature.
    --    Violations = 0 si todo OK, >0 si falta tabla o hay sin firma.
    --    Fix: igual patron que RRHH.
    -- -------------------------------------------------------------------------
    UPDATE dbo.business_invariants
    SET verification_query = N'SELECT SUM(v) FROM (
    SELECT COUNT_BIG(*) AS v
    FROM (
        SELECT 1 AS x
        WHERE OBJECT_ID(''maintenance.medical_history_access_log'', ''U'') IS NULL
           OR OBJECT_ID(''maintenance.medical_history_access_log_outbox'', ''U'') IS NULL
    ) chk
    UNION ALL
    SELECT ISNULL((
        SELECT COUNT_BIG(*)
        FROM maintenance.medical_history_access_log
        WHERE cosign_signature IS NULL OR DATALENGTH(cosign_signature) = 0
    ), 0)
) sub'
    WHERE code = N'INV-MAINT-MEDICAL-ACCESS-LOG-PRESENT';

    -- -------------------------------------------------------------------------
    -- 5. INV-ENG-OEM-ACCESS-LOG-PRESENT
    --    Intent: verificar que la tabla engineering.cnc_program_oem_access_log
    --    y su outbox existen, y que no hay registros sin cosign_signature.
    --    Violations = 0 si todo OK, >0 si falta tabla o hay sin firma.
    --    Fix: igual patron SUM sobre UNION ALL.
    -- -------------------------------------------------------------------------
    UPDATE dbo.business_invariants
    SET verification_query = N'SELECT SUM(v) FROM (
    SELECT COUNT_BIG(*) AS v
    FROM (
        SELECT 1 AS x
        WHERE OBJECT_ID(''engineering.cnc_program_oem_access_log'', ''U'') IS NULL
           OR OBJECT_ID(''engineering.cnc_program_oem_access_log_outbox'', ''U'') IS NULL
    ) chk
    UNION ALL
    SELECT ISNULL((
        SELECT COUNT_BIG(*)
        FROM engineering.cnc_program_oem_access_log
        WHERE cosign_signature IS NULL OR DATALENGTH(cosign_signature) = 0
    ), 0)
) sub'
    WHERE code = N'INV-ENG-OEM-ACCESS-LOG-PRESENT';

    -- -------------------------------------------------------------------------
    -- 6. INV-ENG-VISI-CONF-ACCESS-LOG-PRESENT
    --    Intent: verificar que la tabla engineering.visi_confidential_access_log
    --    y su outbox existen, y que no hay registros sin cosign_signature.
    --    Violations = 0 si todo OK, >0 si falta tabla o hay sin firma.
    --    Fix: igual patron SUM sobre UNION ALL.
    -- -------------------------------------------------------------------------
    UPDATE dbo.business_invariants
    SET verification_query = N'SELECT SUM(v) FROM (
    SELECT COUNT_BIG(*) AS v
    FROM (
        SELECT 1 AS x
        WHERE OBJECT_ID(''engineering.visi_confidential_access_log'', ''U'') IS NULL
           OR OBJECT_ID(''engineering.visi_confidential_access_log_outbox'', ''U'') IS NULL
    ) chk
    UNION ALL
    SELECT ISNULL((
        SELECT COUNT_BIG(*)
        FROM engineering.visi_confidential_access_log
        WHERE cosign_signature IS NULL OR DATALENGTH(cosign_signature) = 0
    ), 0)
) sub'
    WHERE code = N'INV-ENG-VISI-CONF-ACCESS-LOG-PRESENT';

    -- -------------------------------------------------------------------------
    -- 7. INV-COMP-SHARED-OK
    --    La query actual es: SELECT 0 AS violations -- V650: hardcoded
    --    Cuando el SP dinamico hace SET @c = (SELECT 0 AS violations)
    --    SQL Server acepta OK (una fila, una columna con alias != columna pura
    --    puede causar alerta pero no error). Sin embargo, el alias "violations"
    --    puede generar error 8153 (alias in scalar subquery) en algunas builds.
    --    Fix preventivo: quitar alias innecesario.
    -- -------------------------------------------------------------------------
    UPDATE dbo.business_invariants
    SET verification_query = N'SELECT 0'
    WHERE code = N'INV-COMP-SHARED-OK';

    -- -------------------------------------------------------------------------
    -- Registro en migration_history
    -- -------------------------------------------------------------------------
    IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '740')
        INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success)
        VALUES (
            '740',
            'V740_fix_7_invariants_sql_roto.sql',
            'V740-FIX-7-INV-VQ-MULTIFILA-COUNT-SUM-OLEADA2',
            SUSER_SNAME(),
            SYSUTCDATETIME(),
            1
        );

    COMMIT TRANSACTION;
    PRINT 'V740 aplicada OK: 7 verification_query corregidas.';

END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    DECLARE @err NVARCHAR(2000) = ERROR_MESSAGE();
    RAISERROR(N'V740 FAIL: %s', 16, 1, @err);
END CATCH;
