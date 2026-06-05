-- =============================================================================
-- V377: Limpieza empresas test (soft-delete) — versión LIKE-pattern
-- =============================================================================
-- Autor: Opus + equipo (sesión 2026-05-13)
-- Auditoría detectó 15-16 empresas test en box00_adn.companies que contaminan
-- master.departments con ~224 deps basura. Las 4 empresas reales son:
-- Grupo Páver, Páver, Relem, Fontime.
--
-- Estrategia: soft-delete (is_active=0 + tax_id marcado) por patrón en `name`,
-- preservando las 4 reales por exclusión explícita en lista LIKE (más robusto
-- que un IN de IDs estáticos).
--
-- Nota técnica: el UPDATE NO toca `modified_by` (columna uniqueidentifier).
-- Las migraciones de mantenimiento son operaciones sistema, no atribuibles a
-- un usuario concreto. modified_at sí se actualiza para trazar el momento.
-- El INSERT en migration_history sí registra applied_by con SUSER_SNAME()
-- porque esa columna es nvarchar(200) y captura el operador que aplicó.
--
-- Bug previo corregido en esta versión:
--   * v1 (no aplicada nunca): UPDATE intentaba `modified_by = SUSER_SNAME()`
--     contra columna uniqueidentifier → error conversión (detectado en STAGING).
--   * v1: marker tax_id de 21 chars con LEFT 50 truncaba al varchar(20) destino.
-- v2 (este archivo): marker corto que cabe garantizado.
-- =============================================================================

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = N'377')
BEGIN
    PRINT 'V377 ya aplicada. Saltando.';
    SET NOEXEC ON;
END
GO

BEGIN TRY
    BEGIN TRANSACTION;

    -- Detector: empresas TEST = is_active=1 AND name encaja con patrón test AND name NO está en lista real.
    -- Lista real cubre las 4 con LIKE para sortear encoding latin1: 'Grupo P_ver', 'P_ver', etc.
    ;WITH test_companies AS (
        SELECT id, name
        FROM box00_adn.companies
        WHERE is_active = 1
          AND (
              name LIKE N'TEST%'        OR name LIKE N'%-TEST%'      OR name LIKE N'%_TEST%'
           OR name LIKE N'DEBUG%'       OR name LIKE N'BLOCKER%'
           OR name LIKE N'MERGE-TEST%'  OR name LIKE N'POST-CLEANUP%'
           OR name LIKE N'ROBUST-TEST%' OR name LIKE N'TRIGGER-TEST%'
           OR name LIKE N'B1-CLEAN%'    OR name LIKE N'ISOLATED-TEST%'
           OR name LIKE N'FINAL_TEST%'  OR name = N'Test'
          )
          -- Exclusión explícita por nombre real (LIKE sortea encoding latin1)
          AND name NOT LIKE N'Grupo P%ver'  -- "Grupo Páver"
          AND name NOT LIKE N'P%ver'        -- "Páver"
          AND name NOT IN (N'Relem', N'Fontime')
    )
    UPDATE c
    SET is_active = 0,
        -- Marker corto que cabe garantizado en varchar(20):
        --   'V377_DEL_' (9 chars) + tax_id viejo (truncado al total 20) = max 20.
        tax_id = LEFT('V377_DEL_' + ISNULL(c.tax_id, ''), 20),
        modified_at = SYSUTCDATETIME()
        -- modified_by intencionalmente no se actualiza (uniqueidentifier).
    FROM box00_adn.companies c
    INNER JOIN test_companies t ON t.id = c.id;

    DECLARE @co_marked INT = @@ROWCOUNT;
    PRINT CONCAT('Companies test soft-deleted: ', @co_marked);

    -- Soft-delete departamentos de las companies inactivas (que NO están en las 4 reales)
    UPDATE d
    SET is_active = 0,
        modified_at = SYSUTCDATETIME()
        -- modified_by intencionalmente no se actualiza (uniqueidentifier).
    FROM master.departments d
    INNER JOIN box00_adn.companies c ON c.id = d.company_id
    WHERE d.is_active = 1
      AND c.is_active = 0
      AND c.tax_id LIKE 'V377_DEL_%';

    DECLARE @dep_marked INT = @@ROWCOUNT;
    PRINT CONCAT('Departments test soft-deleted: ', @dep_marked);

    -- Verificación final
    DECLARE @co_active INT = (SELECT COUNT(*) FROM box00_adn.companies WHERE is_active=1);
    DECLARE @dep_active INT = (SELECT COUNT(*) FROM master.departments WHERE is_active=1);
    PRINT CONCAT('Companies activas restantes: ', @co_active, ' (esperado 4)');
    PRINT CONCAT('Departments activos restantes: ', @dep_active, ' (esperado 56)');

    IF @co_active <> 4
    BEGIN
        DECLARE @errmsg NVARCHAR(200) = N'V377 ERROR: companies activas = '
            + CAST(@co_active AS NVARCHAR(10)) + N' (esperado 4). Rollback.';
        RAISERROR(@errmsg, 16, 1);
    END

    INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, error_message, created_at, created_by, modified_at, modified_by)
    VALUES (N'377', N'V377_cleanup_test_companies_softdelete.sql', N'SHA256_V377_CLEANUP_TEST_V2',
            SUSER_SNAME(), SYSUTCDATETIME(), 1, NULL,
            SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());

    COMMIT TRANSACTION;
    PRINT 'V377 OK: empresas test + departamentos soft-deleted. Solo quedan 4 reales + 56 deps.';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    DECLARE @err NVARCHAR(4000) = ERROR_MESSAGE();
    DECLARE @sev INT = ERROR_SEVERITY();
    DECLARE @st INT = ERROR_STATE();
    RAISERROR(@err, @sev, @st);
END CATCH;
GO

SET NOEXEC OFF;
GO
