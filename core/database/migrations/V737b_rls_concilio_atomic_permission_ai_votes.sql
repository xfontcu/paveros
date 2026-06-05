-- =============================================================================
-- V737b - RLS granular para concilio.votes: permiso atomico concilio.see_ai_votes
-- =============================================================================
-- Autor   : Sonnet-A2 (2026-06-05)
-- Req     : Director Xavier Fontcuberta - P3 clarificacion: votos IA del Concilio
--           solo visibles a usuarios con permiso atomico concilio.see_ai_votes
-- Clausula: Constitucion §3.1 (Permisos Atomicos granulares, NO roles genericos)
--           IATF 16949 §7.5.3 · GDPR Art.25 · ADR-005
-- Cimiento: V737 (fn_rls_company_and_demo) sigue siendo valido. Esta migracion
--           anade una capa ADICIONAL encima para filtrar votos de fuente AI.
--
-- DISENO (orden de ejecucion):
--   FASE 1  ALTER TABLE concilio.votes ADD vote_source_type (columna no existia)
--   FASE 2  BACKFILL: todos los votos existentes = 'HUMAN'
--   FASE 3  Deshabilitar policy existente (si V737 ya aplicado) + DROP predicados
--   FASE 4  DROP funcion previa (si existia una version anterior de V737b)
--   FASE 5  CREATE FUNCTION concilio.fn_rls_concilio_votes_with_perm
--           Hereda company+demo de fn_rls_company_and_demo + capa permiso AI
--   FASE 6  ADD predicados a policy (existente o nueva)
--   FASE 7  Registrar permiso concilio.see_ai_votes en dome_iam.permissions
--   FASE 8  Asignar permiso a roles L>=5 (ROL24/25/46/47)
--   FASE 9  Registrar en migration_history
--
-- PITFALLS T-SQL aplicados:
--   - 1 policy/tabla: V737b ALTERA la policy de V737, no crea otra nueva
--   - EXEC sp_executesql N'...' en UNA linea para todo DDL
--   - NO RETURN fuera de SP
--   - NO GO dentro TRY/CATCH
--   - SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON al inicio
--   - ALTER ADD con DEFAULT para no romper filas existentes
--   - SCHEMABINDING en nueva funcion (requerido por RLS SECURITY POLICY)
--   - Orden correcto: deshabilitar policy ANTES de DROP funcion (evita error FK-like)
--
-- NOTA SESSION_CONTEXT:
--   database.py _apply_session_context setea:
--     sp_set_session_context @key=N'user_id', @value=str(staff_id del JWT)
--     sp_set_session_context @key=N'security_level', @value=str(security_level)
--     sp_set_session_context @key=N'user_security_level', @value=str(security_level) [compat V703]
--     sp_set_session_context @key=N'user_company_id_guid', @value=str(company_id)
--     sp_set_session_context @key=N'see_demo_data', @value='true'|'false'
--   La funcion RLS lee estas keys. No es necesario anadir nuevas keys al backend
--   para el permiso AI: la funcion consulta dome_iam directamente con user_id.
--
-- NOTA dome_iam.user_roles:
--   Columnas verificadas: id, user_id, role_id, company_id, assigned_at, is_active
--   user_id = box00_adn.staff.id = SESSION_CONTEXT(N'user_id')
--
-- PRE-REQUISITO: V737 debe estar redactada (su policy puede o no estar aplicada)
-- NO APLICAR. Solo redactar.
-- =============================================================================

SET NOCOUNT ON;
SET XACT_ABORT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;

USE PaverBD;
GO

DECLARE @start DATETIME2(7) = SYSUTCDATETIME();

PRINT N'================================================================';
PRINT N'V737b START ' + CONVERT(VARCHAR(30), @start, 121);
PRINT N'RLS granular concilio.votes: permiso atomico concilio.see_ai_votes';
PRINT N'================================================================';

-- ============================================================
-- PRE-FLIGHT: Verificar dependencias obligatorias
-- ============================================================

IF OBJECT_ID(N'dome_iam.permissions', N'U') IS NULL
BEGIN
    RAISERROR(N'ERROR V737b: dome_iam.permissions no existe. Abortar.', 16, 1);
    GOTO v737b_end;
END
PRINT N'PRE: dome_iam.permissions OK';

IF OBJECT_ID(N'dome_iam.role_permissions', N'U') IS NULL
BEGIN
    RAISERROR(N'ERROR V737b: dome_iam.role_permissions no existe. Abortar.', 16, 1);
    GOTO v737b_end;
END
PRINT N'PRE: dome_iam.role_permissions OK';

IF OBJECT_ID(N'dome_iam.user_roles', N'U') IS NULL
BEGIN
    RAISERROR(N'ERROR V737b: dome_iam.user_roles no existe. Abortar.', 16, 1);
    GOTO v737b_end;
END
PRINT N'PRE: dome_iam.user_roles OK';

IF OBJECT_ID(N'dbo.fn_rls_company_and_demo', N'IF') IS NULL
BEGIN
    RAISERROR(N'ERROR V737b: dbo.fn_rls_company_and_demo no existe (base logica). Abortar.', 16, 1);
    GOTO v737b_end;
END
PRINT N'PRE: dbo.fn_rls_company_and_demo OK';

IF OBJECT_ID(N'concilio.votes', N'U') IS NULL
BEGIN
    RAISERROR(N'ERROR V737b: concilio.votes no existe. Abortar.', 16, 1);
    GOTO v737b_end;
END
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID(N'concilio.votes') AND name = N'company_id')
   OR NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID(N'concilio.votes') AND name = N'is_demo_data')
BEGIN
    RAISERROR(N'ERROR V737b: concilio.votes requiere company_id + is_demo_data (prerequisito V737). Abortar.', 16, 1);
    GOTO v737b_end;
END
PRINT N'PRE: concilio.votes columnas base OK';

PRINT N'Pre-flight: PASS';
PRINT N'';

BEGIN TRY
    BEGIN TRAN;

    -- ============================================================
    -- FASE 1: ADD vote_source_type a concilio.votes (si no existe)
    -- ============================================================
    IF NOT EXISTS (
        SELECT 1 FROM sys.columns
        WHERE object_id = OBJECT_ID(N'concilio.votes')
          AND name = N'vote_source_type'
    )
    BEGIN
        EXEC sp_executesql N'ALTER TABLE concilio.votes ADD vote_source_type NVARCHAR(20) NOT NULL CONSTRAINT df_votes_source_type DEFAULT N''HUMAN''';
        EXEC sp_executesql N'ALTER TABLE concilio.votes ADD CONSTRAINT ck_votes_source_type CHECK (vote_source_type IN (N''HUMAN'', N''AI''))';
        PRINT N'FASE 1: vote_source_type NVARCHAR(20) NOT NULL DEFAULT HUMAN + CHECK constraint OK';
    END
    ELSE
        PRINT N'FASE 1: vote_source_type ya existe - sin cambios';

    -- ============================================================
    -- FASE 2: BACKFILL - votos existentes = 'HUMAN'
    -- ============================================================
    UPDATE concilio.votes
       SET vote_source_type = N'HUMAN'
     WHERE vote_source_type <> N'HUMAN'
        OR vote_source_type IS NULL;

    PRINT N'FASE 2: backfill HUMAN = ' + CAST(@@ROWCOUNT AS NVARCHAR(10)) + ' filas actualizadas';

    -- ============================================================
    -- FASE 3: Deshabilitar policy existente + DROP predicados
    --         (DEBE ir ANTES de DROP funcion: SQL Server bloquea DROP
    --          de una funcion referenciada por una policy activa)
    -- ============================================================
    IF EXISTS (
        SELECT 1 FROM sys.security_policies
        WHERE name = N'sp_rls_concilio_votes'
          AND OBJECT_SCHEMA_NAME(object_id) = N'concilio'
    )
    BEGIN
        EXEC sp_executesql N'ALTER SECURITY POLICY concilio.sp_rls_concilio_votes WITH (STATE = OFF)';
        PRINT N'FASE 3a: policy STATE=OFF';

        -- DROP cada predicado individualmente (SQL Server no acepta DROP multiples en 1 ALTER)
        EXEC sp_executesql N'ALTER SECURITY POLICY concilio.sp_rls_concilio_votes DROP FILTER PREDICATE ON concilio.votes';
        EXEC sp_executesql N'ALTER SECURITY POLICY concilio.sp_rls_concilio_votes DROP BLOCK PREDICATE ON concilio.votes AFTER INSERT';
        EXEC sp_executesql N'ALTER SECURITY POLICY concilio.sp_rls_concilio_votes DROP BLOCK PREDICATE ON concilio.votes AFTER UPDATE';
        EXEC sp_executesql N'ALTER SECURITY POLICY concilio.sp_rls_concilio_votes DROP BLOCK PREDICATE ON concilio.votes BEFORE UPDATE';
        EXEC sp_executesql N'ALTER SECURITY POLICY concilio.sp_rls_concilio_votes DROP BLOCK PREDICATE ON concilio.votes BEFORE DELETE';
        PRINT N'FASE 3b: predicados DROP OK (policy vacia, pendiente nuevos predicados)';
    END
    ELSE
        PRINT N'FASE 3: policy sp_rls_concilio_votes no existe aun (V737 pendiente)';

    -- ============================================================
    -- FASE 4: DROP funcion previa (si V737b ya fue aplicado antes)
    -- ============================================================
    IF OBJECT_ID(N'concilio.fn_rls_concilio_votes_with_perm', N'IF') IS NOT NULL
    BEGIN
        EXEC sp_executesql N'DROP FUNCTION concilio.fn_rls_concilio_votes_with_perm';
        PRINT N'FASE 4: funcion previa DROP OK';
    END
    ELSE
        PRINT N'FASE 4: funcion no existe aun - sin DROP';

    -- ============================================================
    -- FASE 5: CREATE FUNCTION concilio.fn_rls_concilio_votes_with_perm
    -- ============================================================
    -- Logica de la funcion (evaluada por SQL Server para cada fila):
    --
    -- CAPA A - Bypass admin (short-circuit: si true, no evalua capas B/C/D):
    --   IS_MEMBER('db_owner') = 1
    --   OR security_level >= 6 (GestionIT L6, Director L7)
    --   OR user_security_level >= 6 (alias compat fn V703)
    --
    -- CAPA B+C - Filtro company+demo (inline de fn_rls_company_and_demo):
    --   company_id = SESSION_CONTEXT(user_company_id_guid)  [o NULL = admin]
    --   AND (is_demo_data=0 OR see_demo_data='true' OR NULL=admin)
    --
    -- CAPA D - Permiso AI (NUEVA - solo evalua si vote_source_type='AI'):
    --   vote_source_type <> 'AI'   [votos HUMAN siempre pasan]
    --   OR EXISTS permiso en dome_iam.user_roles (asignacion directa)
    --   OR EXISTS permiso en box00_adn.staff_assignments (vigente)
    --
    -- Columna clave: dome_iam.user_roles.user_id = SESSION_CONTEXT(N'user_id')
    --   (el backend setea user_id con el staff_id del JWT)

    EXEC sp_executesql N'CREATE FUNCTION concilio.fn_rls_concilio_votes_with_perm(@company_id UNIQUEIDENTIFIER, @is_demo_data BIT, @vote_source_type NVARCHAR(20)) RETURNS TABLE WITH SCHEMABINDING AS RETURN SELECT 1 AS allow WHERE (IS_MEMBER(N''db_owner'') = 1 OR CONVERT(INT, ISNULL(SESSION_CONTEXT(N''security_level''), N''0'')) >= 6 OR CONVERT(INT, ISNULL(SESSION_CONTEXT(N''user_security_level''), N''0'')) >= 6) OR ((@company_id = CONVERT(UNIQUEIDENTIFIER, SESSION_CONTEXT(N''user_company_id_guid'')) OR SESSION_CONTEXT(N''user_company_id_guid'') IS NULL) AND (@is_demo_data = 0 OR CONVERT(NVARCHAR(10), SESSION_CONTEXT(N''see_demo_data'')) = N''true'' OR SESSION_CONTEXT(N''see_demo_data'') IS NULL) AND (@vote_source_type <> N''AI'' OR EXISTS (SELECT 1 FROM dome_iam.user_roles ur JOIN dome_iam.roles r ON r.id = ur.role_id AND r.is_active = 1 JOIN dome_iam.role_permissions rp ON rp.role_id = r.id JOIN dome_iam.permissions p ON p.id = rp.permission_id AND p.is_active = 1 AND p.permission_code = N''concilio.see_ai_votes'' WHERE ur.user_id = CONVERT(UNIQUEIDENTIFIER, SESSION_CONTEXT(N''user_id'')) AND ur.is_active = 1) OR EXISTS (SELECT 1 FROM box00_adn.staff_assignments sa JOIN dome_iam.roles r ON r.id = sa.role_id AND r.is_active = 1 JOIN dome_iam.role_permissions rp ON rp.role_id = r.id JOIN dome_iam.permissions p ON p.id = rp.permission_id AND p.is_active = 1 AND p.permission_code = N''concilio.see_ai_votes'' WHERE sa.staff_id = CONVERT(UNIQUEIDENTIFIER, SESSION_CONTEXT(N''user_id'')) AND sa.is_active = 1 AND sa.valid_from <= CAST(GETDATE() AS DATE) AND (sa.valid_to IS NULL OR sa.valid_to >= CAST(GETDATE() AS DATE)))))';

    PRINT N'FASE 5: fn_rls_concilio_votes_with_perm CREADA OK';

    -- ============================================================
    -- FASE 6: ADD predicados a la policy (existente o nueva)
    -- ============================================================
    IF EXISTS (
        SELECT 1 FROM sys.security_policies
        WHERE name = N'sp_rls_concilio_votes'
          AND OBJECT_SCHEMA_NAME(object_id) = N'concilio'
    )
    BEGIN
        -- Policy de V737 vacia (fase 3 la limpio): ADD predicados nuevos
        EXEC sp_executesql N'ALTER SECURITY POLICY concilio.sp_rls_concilio_votes ADD FILTER PREDICATE concilio.fn_rls_concilio_votes_with_perm(company_id, is_demo_data, vote_source_type) ON concilio.votes';
        EXEC sp_executesql N'ALTER SECURITY POLICY concilio.sp_rls_concilio_votes ADD BLOCK PREDICATE concilio.fn_rls_concilio_votes_with_perm(company_id, is_demo_data, vote_source_type) ON concilio.votes AFTER INSERT';
        EXEC sp_executesql N'ALTER SECURITY POLICY concilio.sp_rls_concilio_votes ADD BLOCK PREDICATE concilio.fn_rls_concilio_votes_with_perm(company_id, is_demo_data, vote_source_type) ON concilio.votes AFTER UPDATE';
        EXEC sp_executesql N'ALTER SECURITY POLICY concilio.sp_rls_concilio_votes ADD BLOCK PREDICATE concilio.fn_rls_concilio_votes_with_perm(company_id, is_demo_data, vote_source_type) ON concilio.votes BEFORE UPDATE';
        EXEC sp_executesql N'ALTER SECURITY POLICY concilio.sp_rls_concilio_votes ADD BLOCK PREDICATE concilio.fn_rls_concilio_votes_with_perm(company_id, is_demo_data, vote_source_type) ON concilio.votes BEFORE DELETE';
        EXEC sp_executesql N'ALTER SECURITY POLICY concilio.sp_rls_concilio_votes WITH (STATE = ON)';
        PRINT N'FASE 6: sp_rls_concilio_votes ALTERADA con nuevos predicados + STATE=ON';
    END
    ELSE
    BEGIN
        -- V737 no fue aplicado: CREATE policy nueva directamente con fn V737b
        EXEC sp_executesql N'CREATE SECURITY POLICY concilio.sp_rls_concilio_votes ADD FILTER PREDICATE concilio.fn_rls_concilio_votes_with_perm(company_id, is_demo_data, vote_source_type) ON concilio.votes, ADD BLOCK PREDICATE concilio.fn_rls_concilio_votes_with_perm(company_id, is_demo_data, vote_source_type) ON concilio.votes AFTER INSERT, ADD BLOCK PREDICATE concilio.fn_rls_concilio_votes_with_perm(company_id, is_demo_data, vote_source_type) ON concilio.votes AFTER UPDATE, ADD BLOCK PREDICATE concilio.fn_rls_concilio_votes_with_perm(company_id, is_demo_data, vote_source_type) ON concilio.votes BEFORE UPDATE, ADD BLOCK PREDICATE concilio.fn_rls_concilio_votes_with_perm(company_id, is_demo_data, vote_source_type) ON concilio.votes BEFORE DELETE WITH (STATE = ON, SCHEMABINDING = ON)';
        PRINT N'FASE 6: sp_rls_concilio_votes CREADA con fn_rls_concilio_votes_with_perm (V737 no estaba aplicado)';
    END

    -- ============================================================
    -- FASE 7: Registrar permiso atomico en dome_iam.permissions
    -- ============================================================
    DECLARE @perm_id UNIQUEIDENTIFIER;

    IF NOT EXISTS (
        SELECT 1 FROM dome_iam.permissions
        WHERE permission_code = N'concilio.see_ai_votes'
    )
    BEGIN
        SET @perm_id = NEWID();
        INSERT INTO dome_iam.permissions
            (id, permission_code, description, resource_type, action_type, created_at, modified_at, is_active)
        VALUES
            (@perm_id,
             N'concilio.see_ai_votes',
             N'Ver votos emitidos por IA en el Concilio de Expertos (Constitucion §3.1 permisos atomicos)',
             N'concilio',
             N'READ',
             SYSUTCDATETIME(),
             SYSUTCDATETIME(),
             1);
        PRINT N'FASE 7: permiso concilio.see_ai_votes CREADO id=' + CAST(@perm_id AS NVARCHAR(40));
    END
    ELSE
    BEGIN
        SELECT @perm_id = id FROM dome_iam.permissions WHERE permission_code = N'concilio.see_ai_votes';
        PRINT N'FASE 7: permiso concilio.see_ai_votes ya existia id=' + CAST(@perm_id AS NVARCHAR(40));
    END

    -- ============================================================
    -- FASE 8: Asignar permiso a roles L>=5 (idempotente)
    -- ============================================================
    -- ROL25 Soberano (L5), ROL24 Administrador Sistema (L5)
    -- ROL46 Gestion IT (L6), ROL47 Director (L7)
    -- La funcion RLS hace bypass para L>=6, pero la asignacion explicita
    -- en dome_iam garantiza que el backend (require_permission) tambien pase.
    INSERT INTO dome_iam.role_permissions (id, role_id, permission_id, assigned_at, assigned_by)
    SELECT
        NEWID(),
        r.id,
        @perm_id,
        SYSUTCDATETIME(),
        NULL
    FROM dome_iam.roles r
    WHERE r.role_code IN (N'ROL25', N'ROL24', N'ROL46', N'ROL47')
      AND r.is_active = 1
      AND NOT EXISTS (
          SELECT 1 FROM dome_iam.role_permissions rp2
          WHERE rp2.role_id = r.id
            AND rp2.permission_id = @perm_id
      );

    PRINT N'FASE 8: ' + CAST(@@ROWCOUNT AS NVARCHAR(10)) + ' asignaciones creadas (ROL24/25/46/47)';

    -- ============================================================
    -- FASE 9: migration_history
    -- ============================================================
    IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = N'737b')
    BEGIN
        INSERT INTO dbo.migration_history (version, applied_at)
        VALUES (N'737b', SYSUTCDATETIME());
        PRINT N'migration_history: V737b registrado';
    END

    COMMIT TRAN;
    PRINT N'V737b COMMIT OK';

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRAN;
    PRINT N'';
    PRINT N'ERROR V737b: ' + ERROR_MESSAGE();
    PRINT N'Numero : ' + CAST(ERROR_NUMBER()  AS NVARCHAR(10));
    PRINT N'Linea  : ' + CAST(ERROR_LINE()    AS NVARCHAR(10));
    PRINT N'Estado : ' + CAST(ERROR_STATE()   AS NVARCHAR(10));
    THROW;
END CATCH

-- ============================================================
-- POST-FLIGHT: verificar estado final
-- ============================================================
PRINT N'';
PRINT N'POST-FLIGHT:';

-- P1: columna vote_source_type
SELECT
    c.name      AS columna,
    tp.name     AS tipo,
    c.max_length,
    c.is_nullable,
    dc.definition AS default_def
FROM sys.columns c
JOIN sys.types tp ON c.user_type_id = tp.user_type_id
LEFT JOIN sys.default_constraints dc
    ON dc.parent_object_id = c.object_id AND dc.parent_column_id = c.column_id
WHERE c.object_id = OBJECT_ID(N'concilio.votes')
  AND c.name = N'vote_source_type';

-- P2: policy activa + funcion aplicada
SELECT
    sp.name                       AS policy_name,
    OBJECT_NAME(pred.function_id) AS funcion_rls,
    pred.predicate_type_desc      AS tipo_predicado,
    sp.is_enabled                 AS habilitada
FROM sys.security_policies sp
JOIN sys.security_predicates pred ON sp.object_id = pred.object_id
WHERE pred.target_object_id = OBJECT_ID(N'concilio.votes')
ORDER BY pred.predicate_type_desc;

-- P3: permiso y asignaciones a roles
SELECT
    p.permission_code,
    r.role_code,
    r.role_name,
    r.security_level
FROM dome_iam.permissions p
JOIN dome_iam.role_permissions rp ON rp.permission_id = p.id
JOIN dome_iam.roles r ON r.id = rp.role_id
WHERE p.permission_code = N'concilio.see_ai_votes'
ORDER BY r.security_level DESC;

v737b_end:
PRINT N'================================================================';
PRINT N'V737b END ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121);
PRINT N'================================================================';
GO
