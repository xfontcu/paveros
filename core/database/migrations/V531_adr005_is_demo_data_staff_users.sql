-- ============================================================================
-- V531 — ADR-005 implementación inicial: is_demo_data en staff + users
-- ============================================================================
-- Director 2026-05-28 confirmó: "el único usuario real que existe en la BD soy
-- yo. El resto son inventados para hacer pruebas en modo implementación."
--
-- Verdad operativa:
--   - 78 staff total / 31 activos / 19 con email @paver.es
--   - Solo Xavier Fontcuberta es real:
--       staff_id = 006835F4-C0B3-4E04-A417-35DF295F1F5C (EMP-B9FA2192, active=1)
--       user.id  = 6C044108-DF7E-4271-808F-0433735CF224 (xfontcuberta@paver.es, active=1)
--   - El resto (77 staff + N users) son seeds creados durante IMPLEMENTACION.
--   - SYSTEM_MODE pasó a NORMAL (2026-05-24) pero el Protocolo Génesis no se
--     ejecutó completo: data de implementación sigue en BD.
--
-- ADR-005 (project_paveros_two_mark_seeds.md):
--   - is_catalog_seed (siempre visible — catálogo permanente)
--   - is_demo_data    (filtrable — data de implementación/test)
--   Matriz de visibilidad 4 estados (auth × system_mode).
--
-- Esta migración implementa SOLO is_demo_data en staff + users (los dos
-- tocados por INV-IAM-USR-ACTIVE). Otras tablas con seed/demo data se
-- migrarán en futuras Vxxx siguiendo el mismo patrón.
--
-- Cierre invariante:
--   INV-IAM-USR-ACTIVE reformulado: añade filtro AND u.is_demo_data=0 AND
--   s.is_demo_data=0. Solo Xavier (los 2 reales) pasan el filtro.
--   Esperado: 28 → 0 violations.
--
-- Solo Aditivo:
--   - ALTER ADD COLUMN con DEFAULT 1 (no modifica filas existentes a is_demo_data=0).
--   - UPDATE de las 2 filas de Xavier para marcar is_demo_data=0.
--   - UPDATE de la verification_query en business_invariants.
-- ============================================================================

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET NOCOUNT ON;
GO

BEGIN TRY
    BEGIN TRAN V531_adr005_demo_flag;

    DECLARE @xavier_staff_id UNIQUEIDENTIFIER = '006835F4-C0B3-4E04-A417-35DF295F1F5C';
    DECLARE @xavier_user_id  UNIQUEIDENTIFIER = '6C044108-DF7E-4271-808F-0433735CF224';

    -- ============================================================
    -- FASE 1 — Añadir is_demo_data a box00_adn.staff
    -- ============================================================
    IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('box00_adn.staff') AND name='is_demo_data')
    BEGIN
        ALTER TABLE box00_adn.staff ADD is_demo_data BIT NOT NULL CONSTRAINT DF_staff_is_demo_data DEFAULT 1;
        PRINT '   + box00_adn.staff.is_demo_data añadida (DEFAULT 1)';
    END
    ELSE PRINT '   = box00_adn.staff.is_demo_data ya existe';

    -- ============================================================
    -- FASE 2 — Marcar Xavier real (is_demo_data=0)
    -- ============================================================
    -- Dynamic SQL para evitar parse-error si la columna recién añadida
    -- no existía cuando SQL Server parseó el batch.
    IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('box00_adn.staff') AND name='is_demo_data')
       AND EXISTS (SELECT 1 FROM box00_adn.staff WHERE id=@xavier_staff_id)
    BEGIN
        DECLARE @upd_staff NVARCHAR(MAX) = N'UPDATE box00_adn.staff SET is_demo_data = 0 WHERE id = @sid';
        EXEC sp_executesql @upd_staff, N'@sid uniqueidentifier', @sid=@xavier_staff_id;
        PRINT '   + Xavier staff (EMP-B9FA2192) marcado is_demo_data=0';
    END
    ELSE PRINT '   ! AVISO: staff Xavier (006835F4-...) no encontrado o columna no existe';

    -- ============================================================
    -- FASE 3 — Añadir is_demo_data a dome_iam.users
    -- ============================================================
    IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('dome_iam.users') AND name='is_demo_data')
    BEGIN
        ALTER TABLE dome_iam.users ADD is_demo_data BIT NOT NULL CONSTRAINT DF_users_is_demo_data DEFAULT 1;
        PRINT '   + dome_iam.users.is_demo_data añadida (DEFAULT 1)';
    END
    ELSE PRINT '   = dome_iam.users.is_demo_data ya existe';

    -- ============================================================
    -- FASE 4 — Marcar Xavier real user (is_demo_data=0)
    -- ============================================================
    IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('dome_iam.users') AND name='is_demo_data')
       AND EXISTS (SELECT 1 FROM dome_iam.users WHERE id=@xavier_user_id)
    BEGIN
        DECLARE @upd_user NVARCHAR(MAX) = N'UPDATE dome_iam.users SET is_demo_data = 0 WHERE id = @uid';
        EXEC sp_executesql @upd_user, N'@uid uniqueidentifier', @uid=@xavier_user_id;
        PRINT '   + Xavier user (xfontcuberta@paver.es) marcado is_demo_data=0';
    END
    ELSE PRINT '   ! AVISO: user Xavier (6C044108-...) no encontrado o columna no existe';

    -- ============================================================
    -- FASE 5 — Reformular verification_query de INV-IAM-USR-ACTIVE
    -- ============================================================
    -- Pre: SELECT COUNT(*) AS violations FROM dome_iam.users u JOIN box00_adn.staff s
    --      ON s.id = u.staff_id WHERE u.is_active = 1 AND s.is_active = 0
    -- Post: + AND u.is_demo_data=0 AND s.is_demo_data=0
    UPDATE dbo.business_invariants
    SET verification_query = N'SELECT COUNT(*) AS violations FROM dome_iam.users u JOIN box00_adn.staff s ON s.id = u.staff_id WHERE u.is_active = 1 AND s.is_active = 0 AND u.is_demo_data = 0 AND s.is_demo_data = 0'
    WHERE code = 'INV-IAM-USR-ACTIVE';
    PRINT '   + INV-IAM-USR-ACTIVE verification_query reformulada con filtro is_demo_data';

    -- ============================================================
    -- FASE 6 — Documentar columnas con MS_Description (DOC-100 preventivo)
    -- ============================================================
    IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE major_id=OBJECT_ID('box00_adn.staff') AND minor_id=(SELECT column_id FROM sys.columns WHERE object_id=OBJECT_ID('box00_adn.staff') AND name='is_demo_data') AND name='MS_Description')
        EXEC sp_addextendedproperty 'MS_Description',
            N'ADR-005: 1=fila creada en IMPLEMENTACION (seed/test), filtrable. 0=fila real producción. Solo Xavier Fontcuberta marcado 0 actualmente.',
            'SCHEMA', 'box00_adn', 'TABLE', 'staff', 'COLUMN', 'is_demo_data';

    IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE major_id=OBJECT_ID('dome_iam.users') AND minor_id=(SELECT column_id FROM sys.columns WHERE object_id=OBJECT_ID('dome_iam.users') AND name='is_demo_data') AND name='MS_Description')
        EXEC sp_addextendedproperty 'MS_Description',
            N'ADR-005: 1=user creado en IMPLEMENTACION (seed/test), filtrable. 0=user real producción. Solo xfontcuberta@paver.es marcado 0 actualmente.',
            'SCHEMA', 'dome_iam', 'TABLE', 'users', 'COLUMN', 'is_demo_data';

    COMMIT TRAN V531_adr005_demo_flag;
    PRINT '';
    PRINT '═══════════════════════════════════════════';
    PRINT '✅ V531 APLICADA — ADR-005 implementación inicial';
    PRINT '   Cierre esperado: INV-IAM-USR-ACTIVE 28→0';
    PRINT '   Próximas migraciones: extender is_demo_data al resto de tablas';
    PRINT '   con data de implementación (componentes, instrumentos, etc.)';
    PRINT '═══════════════════════════════════════════';

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT '❌ V531 FAIL: ' + ERROR_MESSAGE() + ' línea ' + CAST(ERROR_LINE() AS varchar);
    THROW;
END CATCH;
GO
