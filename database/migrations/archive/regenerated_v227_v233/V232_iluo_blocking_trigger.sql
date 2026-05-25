-- ============================================================================
-- MIGRATION V232: BLOQUEO ILUO — REQUISITOS DE CUALIFICACIÓN POR MÁQUINA
-- Fichero  : V232_iluo_blocking_trigger.sql
-- Versión  : REGENERADA desde cero (esquema verificado 2026-05-09)
-- Fecha    : 2026-05-09
-- Autor    : PaverBD Migration System
--
-- PROPÓSITO:
--   Impedir que un operario sea asignado a una máquina sin el nivel ILUO
--   mínimo requerido, o con la cualificación expirada.
--   Implementa la "Biblia RRHH" y el requisito de Cambio.
--
-- DEPENDENCIAS:
--   - production.operator_machine_sessions (V109 o anterior)
--   - master.machines (protegida por DDL trigger — NO ALTER)
--   - master.manufacturing_phase_types (PK UNIQUEIDENTIFIER — verificado)
--   - rrhh.iluo_qualifications (phase_type_id UNIQUEIDENTIFIER NOT NULL — verificado)
--   - box00_adn.staff (first_name, last_name — NO full_name)
--   - maintenance.audit_ledger (tabla canónica de auditoría)
--
-- ERRORES DE VERSIONES PREVIAS CORREGIDOS EN ESTA REGENERACIÓN:
--   ERR-1 — audit.audit_ledger NO EXISTE: tabla canónica es maintenance.audit_ledger.
--            INSERT canónico: table_name, record_id, action, new_values,
--            performed_by, performed_at, company_id, is_active, created_at, modified_at.
--   ERR-2 — box00_adn.staff NO tiene columna full_name:
--            usar first_name + N' ' + last_name en triggers y vistas.
--   ERR-3 — Columna machine_code no existe en master.machines:
--            la columna real es asset_code.
--   ERR-4 — rrhh.iluo_qualifications usa expiry_date (DATE), no expires_at:
--            corregido en fn_check_operator_iluo y v_iluo_compliance_by_machine.
--   ERR-5 — phase_type_id INT en versiones previas: es UNIQUEIDENTIFIER (verificado
--            en master.manufacturing_phase_types y rrhh.iluo_qualifications).
--   ERR-6 — USE PaverBD eliminado: el contexto de BD lo gestiona el despliegue.
-- ============================================================================

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

PRINT '============================================================================';
PRINT 'MIGRATION V232: BLOQUEO ILUO — REQUISITOS DE CUALIFICACIÓN POR MÁQUINA';
PRINT 'Fecha: ' + CONVERT(NVARCHAR(30), SYSUTCDATETIME(), 126);
PRINT '============================================================================';
PRINT '';

-- ============================================================================
-- SECCIÓN 1: CREATE TABLE master.machine_iluo_requirements
--
-- phase_type_id UNIQUEIDENTIFIER NULL — manufacturing_phase_types.id es UUID.
-- FK a master.machines ON DELETE NO ACTION (no CASCADE) — preservar requisitos
-- ante borrado accidental de máquina.
-- Dos índices únicos filtrados en lugar de UNIQUE constraint (NULL=NULL es FALSE
-- en SQL Server; los índices filtrados resuelven esto correctamente).
-- ============================================================================

PRINT 'SECCIÓN 1: Creando tabla master.machine_iluo_requirements...';

BEGIN TRY
    IF NOT EXISTS (
        SELECT 1 FROM INFORMATION_SCHEMA.TABLES
        WHERE TABLE_SCHEMA = 'master' AND TABLE_NAME = 'machine_iluo_requirements'
    )
    BEGIN
        CREATE TABLE master.machine_iluo_requirements (
            -- Clave primaria
            id               UNIQUEIDENTIFIER NOT NULL
                             CONSTRAINT PK_machine_iluo_requirements
                                 PRIMARY KEY DEFAULT NEWSEQUENTIALID(),

            -- Máquina a la que aplica el requisito
            -- ON DELETE NO ACTION: preservar requisitos si la máquina se borra accidentalmente
            machine_id       UNIQUEIDENTIFIER NOT NULL
                             CONSTRAINT FK_mir_machine
                                 REFERENCES master.machines(id)
                                 ON UPDATE NO ACTION
                                 ON DELETE NO ACTION,

            -- Fase de fabricación opcional (NULL = aplica a cualquier fase de la máquina)
            -- UNIQUEIDENTIFIER: master.manufacturing_phase_types.id es UNIQUEIDENTIFIER (verificado)
            phase_type_id    UNIQUEIDENTIFIER NULL
                             CONSTRAINT FK_mir_phase_type
                                 REFERENCES master.manufacturing_phase_types(id)
                                 ON UPDATE NO ACTION
                                 ON DELETE SET NULL,

            -- Nivel mínimo exigido: I(nstrucción) < L(icenciado) < U(suario) < O(perario experto)
            minimum_level    CHAR(1) NOT NULL
                             CONSTRAINT CK_mir_minimum_level
                                 CHECK (minimum_level IN ('I', 'L', 'U', 'O')),

            -- TRUE si el bloqueo es crítico (seguridad) o solo informativo
            is_critical      BIT NOT NULL
                             CONSTRAINT DF_mir_is_critical DEFAULT 0,

            -- Auditoría
            created_at       DATETIME2 NOT NULL
                             CONSTRAINT DF_mir_created_at DEFAULT SYSUTCDATETIME(),
            updated_at       DATETIME2 NOT NULL
                             CONSTRAINT DF_mir_updated_at DEFAULT SYSUTCDATETIME()

            -- Nota: sin UNIQUE constraint inline porque NULL=NULL es FALSE en SQL Server.
            -- Los índices únicos filtrados se crean a continuación.
        );

        PRINT '  [OK] Tabla master.machine_iluo_requirements creada.';
        PRINT '       phase_type_id: UNIQUEIDENTIFIER NULL (manufacturing_phase_types.id = UUID)';
        PRINT '       FK_mir_machine: ON DELETE NO ACTION';
    END
    ELSE
        PRINT '  [SKIP] master.machine_iluo_requirements ya existe.';
END TRY
BEGIN CATCH
    PRINT '  [ERROR] Fallo al crear master.machine_iluo_requirements: ' + ERROR_MESSAGE();
    THROW;
END CATCH;
GO

-- Índices únicos filtrados (fuera del CREATE TABLE porque son CREATE INDEX)
BEGIN TRY
    -- Unicidad: una máquina solo puede tener un requisito por fase específica
    IF NOT EXISTS (
        SELECT 1 FROM sys.indexes
        WHERE name = 'UX_mir_machine_specific_phase'
          AND object_id = OBJECT_ID('master.machine_iluo_requirements')
    )
    BEGIN
        CREATE UNIQUE INDEX UX_mir_machine_specific_phase
            ON master.machine_iluo_requirements (machine_id, phase_type_id)
            WHERE phase_type_id IS NOT NULL;
        PRINT '  [OK] Índice UX_mir_machine_specific_phase creado (phase_type_id IS NOT NULL).';
    END
    ELSE
        PRINT '  [SKIP] UX_mir_machine_specific_phase ya existe.';

    -- Unicidad: una máquina solo puede tener un requisito genérico (phase_type_id IS NULL)
    IF NOT EXISTS (
        SELECT 1 FROM sys.indexes
        WHERE name = 'UX_mir_machine_generic'
          AND object_id = OBJECT_ID('master.machine_iluo_requirements')
    )
    BEGIN
        CREATE UNIQUE INDEX UX_mir_machine_generic
            ON master.machine_iluo_requirements (machine_id)
            WHERE phase_type_id IS NULL;
        PRINT '  [OK] Índice UX_mir_machine_generic creado (phase_type_id IS NULL).';
    END
    ELSE
        PRINT '  [SKIP] UX_mir_machine_generic ya existe.';

END TRY
BEGIN CATCH
    PRINT '  [ERROR] Fallo al crear índices únicos filtrados: ' + ERROR_MESSAGE();
    THROW;
END CATCH;
GO

-- ============================================================================
-- SECCIÓN 2: FUNCIÓN dbo.fn_iluo_level_rank
--
-- Convierte el nivel CHAR(1) en un entero comparable para determinar si el
-- nivel de un operario es suficiente para el nivel mínimo requerido.
-- ============================================================================

PRINT '';
PRINT 'SECCIÓN 2: Creando función dbo.fn_iluo_level_rank...';

BEGIN TRY
    IF OBJECT_ID('dbo.fn_iluo_level_rank', 'FN') IS NOT NULL
        DROP FUNCTION dbo.fn_iluo_level_rank;
END TRY
BEGIN CATCH
    PRINT '  [WARN] No se pudo eliminar función anterior: ' + ERROR_MESSAGE();
END CATCH;
GO

CREATE FUNCTION dbo.fn_iluo_level_rank
(
    @nivel CHAR(1)   -- Nivel ILUO: 'I', 'L', 'U' o 'O'
)
RETURNS INT
/*
  Función  : dbo.fn_iluo_level_rank
  Propósito: Devuelve el rango numérico del nivel ILUO para comparación ordinal.
             I (Instrucción)   = 1 — nivel más bajo
             L (Licenciado)    = 2
             U (Usuario)       = 3
             O (Operario exp.) = 4 — nivel más alto
             NULL o desconocido = 0
  Creada en: V232
*/
AS
BEGIN
    RETURN CASE @nivel
               WHEN 'I' THEN 1
               WHEN 'L' THEN 2
               WHEN 'U' THEN 3
               WHEN 'O' THEN 4
               ELSE 0
           END;
END;
GO

PRINT '  [OK] Función dbo.fn_iluo_level_rank creada (I=1, L=2, U=3, O=4).';
GO

-- ============================================================================
-- SECCIÓN 3: FUNCIÓN dbo.fn_check_operator_iluo
--
-- Comprueba si un operario cumple el requisito ILUO para una máquina y
-- opcionalmente una fase dada.
--
-- Parámetros: @operator_id UUID, @machine_id UUID, @phase_type_id UUID = NULL
--
-- LÓGICA CON IF/ELSE EXPLÍCITO (obligatorio):
--   SQL Server evalúa NULL = NULL como FALSE. No se puede usar
--   iq.phase_type_id = @phase_type_id cuando @phase_type_id es NULL.
--   La lógica de ramas separadas (IF @phase_type_id IS NOT NULL / ELSE)
--   es la única forma correcta de manejar esto.
--
-- ERR-4 corregido: usa expiry_date DATE (no expires_at — verificado en schema dump).
-- ERR-5 corregido: @phase_type_id UNIQUEIDENTIFIER (no INT).
-- ============================================================================

PRINT '';
PRINT 'SECCIÓN 3: Creando función dbo.fn_check_operator_iluo...';

BEGIN TRY
    IF OBJECT_ID('dbo.fn_check_operator_iluo', 'FN') IS NOT NULL
        DROP FUNCTION dbo.fn_check_operator_iluo;
END TRY
BEGIN CATCH
    PRINT '  [WARN] No se pudo eliminar función anterior: ' + ERROR_MESSAGE();
END CATCH;
GO

CREATE FUNCTION dbo.fn_check_operator_iluo
(
    @operator_id   UNIQUEIDENTIFIER,
    @machine_id    UNIQUEIDENTIFIER,
    @phase_type_id UNIQUEIDENTIFIER = NULL   -- UUID. NULL = buscar requisito genérico
)
RETURNS BIT
/*
  Función  : dbo.fn_check_operator_iluo
  Retorna  : 1 si el operario cumple el requisito ILUO para la máquina (+fase opcional).
             0 si no cumple (nivel insuficiente o cualificación expirada).
             1 si no existe ningún requisito configurado (sin requisito = sin restricción).
  Creada en: V232

  Lógica de búsqueda de requisito (IF/ELSE explícito — no expresión directa con NULL):
    Si @phase_type_id IS NOT NULL:
      1. Buscar requisito específico de fase (phase_type_id = @phase_type_id).
      2. Si no existe específico, caer al genérico (phase_type_id IS NULL).
    Si @phase_type_id IS NULL:
      Buscar directamente el requisito genérico (phase_type_id IS NULL).

  Lógica de búsqueda de cualificación (rrhh.iluo_qualifications):
    Si requisito específico: operario debe tener ESA fase exacta.
    Si requisito genérico: operario puede cumplir con cualquier cualificación activa.

  Columna expiración: expiry_date DATE (no expires_at — verificado en schema dump).
*/
AS
BEGIN
    DECLARE @resultado         BIT             = 1;
    DECLARE @nivel_requerido   CHAR(1);
    DECLARE @req_phase_type_id UNIQUEIDENTIFIER;   -- UNIQUEIDENTIFIER (no INT)
    DECLARE @nivel_actual      CHAR(1);

    -- -----------------------------------------------------------------------
    -- PASO 1: Buscar el requisito aplicable
    --   Prioridad: específico de fase > genérico de máquina
    -- -----------------------------------------------------------------------
    IF @phase_type_id IS NOT NULL
    BEGIN
        -- Intentar primero requisito específico de fase
        SELECT TOP 1
            @nivel_requerido   = mir.minimum_level,
            @req_phase_type_id = mir.phase_type_id
        FROM master.machine_iluo_requirements AS mir
        WHERE mir.machine_id    = @machine_id
          AND mir.phase_type_id = @phase_type_id;   -- UUID = UUID (ambos NOT NULL aquí)

        -- Si no hay específico, caer al genérico
        IF @nivel_requerido IS NULL
        BEGIN
            SELECT TOP 1
                @nivel_requerido   = mir.minimum_level,
                @req_phase_type_id = NULL              -- genérico
            FROM master.machine_iluo_requirements AS mir
            WHERE mir.machine_id    = @machine_id
              AND mir.phase_type_id IS NULL;
        END
    END
    ELSE
    BEGIN
        -- Solo buscar el requisito genérico (phase_type_id IS NULL)
        SELECT TOP 1
            @nivel_requerido   = mir.minimum_level,
            @req_phase_type_id = NULL
        FROM master.machine_iluo_requirements AS mir
        WHERE mir.machine_id    = @machine_id
          AND mir.phase_type_id IS NULL;
    END

    -- Si no hay ningún requisito configurado → pasa sin restricción
    IF @nivel_requerido IS NULL
        RETURN 1;

    -- -----------------------------------------------------------------------
    -- PASO 2: Buscar la mejor cualificación vigente del operario
    --   rrhh.iluo_qualifications.expiry_date DATE (verificado en schema dump)
    -- -----------------------------------------------------------------------
    IF @req_phase_type_id IS NOT NULL
    BEGIN
        -- Requisito específico: el operario debe tener ESA fase (UUID exacto)
        SELECT TOP 1 @nivel_actual = iq.level
        FROM rrhh.iluo_qualifications AS iq
        WHERE iq.staff_id      = @operator_id
          AND iq.phase_type_id = @req_phase_type_id     -- UUID exacto requerido
          AND iq.is_active     = 1
          AND (iq.expiry_date IS NULL OR iq.expiry_date > CAST(GETDATE() AS DATE))
        ORDER BY dbo.fn_iluo_level_rank(iq.level) DESC;
    END
    ELSE
    BEGIN
        -- Requisito genérico: vale cualquier cualificación activa y vigente
        SELECT TOP 1 @nivel_actual = iq.level
        FROM rrhh.iluo_qualifications AS iq
        WHERE iq.staff_id  = @operator_id
          AND iq.is_active = 1
          AND (iq.expiry_date IS NULL OR iq.expiry_date > CAST(GETDATE() AS DATE))
        ORDER BY dbo.fn_iluo_level_rank(iq.level) DESC;
    END

    -- -----------------------------------------------------------------------
    -- PASO 3: Comparar nivel obtenido con nivel requerido
    -- -----------------------------------------------------------------------
    IF @nivel_actual IS NULL
        SET @resultado = 0;   -- Sin cualificación vigente
    ELSE IF dbo.fn_iluo_level_rank(@nivel_actual) < dbo.fn_iluo_level_rank(@nivel_requerido)
        SET @resultado = 0;   -- Nivel insuficiente

    RETURN @resultado;
END;
GO

PRINT '  [OK] Función dbo.fn_check_operator_iluo creada.';
PRINT '       @phase_type_id: UNIQUEIDENTIFIER (no INT — ERR-5 corregido)';
PRINT '       expiry_date DATE (no expires_at — ERR-4 corregido)';
PRINT '       Lógica IF/ELSE explícita (NULL=NULL es FALSE en SQL Server)';
GO

-- ============================================================================
-- SECCIÓN 4: TRIGGER AFTER INSERT en production.operator_machine_sessions
--
-- Bloquea el check-in si el operario no cumple el requisito ILUO.
-- Operación set-based (sin cursor) mediante CTE violaciones + tabla temporal.
-- Bypass disponible para seguridad >= 5 con bypass_reason documentado.
--
-- ERR-1 corregido: maintenance.audit_ledger (firma canónica).
-- ERR-2 corregido: first_name + N' ' + last_name (no full_name).
-- ERR-3 corregido: asset_code (no machine_code).
-- ============================================================================

PRINT '';
PRINT 'SECCIÓN 4: Creando trigger trg_oms_iluo_check (AFTER INSERT)...';

BEGIN TRY
    IF OBJECT_ID('production.trg_oms_iluo_check', 'TR') IS NOT NULL
        DROP TRIGGER production.trg_oms_iluo_check;
END TRY
BEGIN CATCH
    PRINT '  [WARN] No se pudo eliminar trigger anterior: ' + ERROR_MESSAGE();
END CATCH;
GO

CREATE TRIGGER production.trg_oms_iluo_check
ON production.operator_machine_sessions
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;

    -- -----------------------------------------------------------------------
    -- Leer contexto de sesión con protección frente a NULL
    -- SESSION_CONTEXT puede ser NULL → ISNULL antes de CAST
    -- Bypass SOLO si security_level >= 5 Y bypass_reason está presente.
    -- Sin bypass_reason se bloquea aunque el nivel sea suficiente.
    -- -----------------------------------------------------------------------
    DECLARE @security_level INT =
        CAST(ISNULL(SESSION_CONTEXT(N'security_level'), N'0') AS INT);

    DECLARE @bypass_reason NVARCHAR(500) =
        CAST(SESSION_CONTEXT(N'bypass_reason') AS NVARCHAR(500));

    IF @security_level >= 5 AND @bypass_reason IS NULL
    BEGIN
        RAISERROR(
            N'Bypass de ILUO requiere SESSION_CONTEXT(''bypass_reason''). '
          + N'Establezca el motivo antes de la operación.',
            16, 1
        );
        ROLLBACK TRANSACTION;
        RETURN;
    END

    -- -----------------------------------------------------------------------
    -- Identificar violaciones en modo set-based (sin cursor).
    -- ERR-2: first_name + N' ' + last_name (no full_name)
    -- ERR-3: asset_code (no machine_code)
    -- Solo procesar filas con requisito genérico configurado (mir.id IS NOT NULL).
    -- -----------------------------------------------------------------------
    ;WITH violaciones AS (
        SELECT
            i.id                                                             AS session_id,
            i.operator_id,
            i.machine_id,
            i.company_id                                                     AS session_company_id,
            -- ERR-2: box00_adn.staff no tiene full_name
            s.first_name + N' ' + s.last_name                               AS operario_nombre,
            m.name                                                           AS maquina_nombre,
            -- ERR-3: columna real es asset_code
            m.asset_code                                                     AS maquina_codigo,
            mir.minimum_level                                                AS nivel_requerido
        FROM inserted                                    AS i
        INNER JOIN box00_adn.staff                       AS s   ON s.id  = i.operator_id
        INNER JOIN master.machines                       AS m   ON m.id  = i.machine_id
        LEFT  JOIN master.machine_iluo_requirements      AS mir ON mir.machine_id     = i.machine_id
                                                               AND mir.phase_type_id IS NULL
        WHERE mir.id IS NOT NULL   -- Solo si hay requisito configurado
          AND dbo.fn_check_operator_iluo(i.operator_id, i.machine_id, NULL) = 0
    )
    SELECT *
    INTO #violaciones_ins
    FROM violaciones;

    IF EXISTS (SELECT 1 FROM #violaciones_ins)
    BEGIN
        -- ===================================================================
        -- RAMA A: Bypass autorizado por administrador con motivo documentado
        -- ===================================================================
        IF @security_level >= 5 AND @bypass_reason IS NOT NULL
        BEGIN
            -- Auditar cada violación bypasseada en maintenance.audit_ledger
            INSERT INTO maintenance.audit_ledger (
                table_name,
                record_id,
                action,
                new_values,
                performed_by,
                performed_at,
                company_id,
                is_active,
                created_at,
                modified_at
            )
            SELECT
                N'production.operator_machine_sessions',
                v.session_id,
                N'ILUO_BYPASS_BY_ADMIN',
                N'{"operario":"'    + v.operario_nombre
                    + N'","maquina":"'      + v.maquina_nombre
                    + N'","asset_code":"'   + v.maquina_codigo
                    + N'","nivel_requerido":"' + v.nivel_requerido
                    + N'","bypass_reason":"' + @bypass_reason + N'"}',
                ISNULL(CAST(SESSION_CONTEXT(N'user_id') AS UNIQUEIDENTIFIER),
                       '00000000-0000-0000-0000-000000000000'),
                SYSUTCDATETIME(),
                v.session_company_id,
                1,
                SYSUTCDATETIME(),
                SYSUTCDATETIME()
            FROM #violaciones_ins AS v;

            PRINT '  [AUDIT] Bypass ILUO registrado en maintenance.audit_ledger para '
                + CAST((SELECT COUNT(*) FROM #violaciones_ins) AS NVARCHAR(10))
                + ' sesiones.';
        END
        ELSE
        BEGIN
            -- ===============================================================
            -- RAMA B: Bloqueo — auditar intento y revertir transacción
            -- ===============================================================

            -- Auditar el intento bloqueado en maintenance.audit_ledger
            INSERT INTO maintenance.audit_ledger (
                table_name,
                record_id,
                action,
                new_values,
                performed_by,
                performed_at,
                company_id,
                is_active,
                created_at,
                modified_at
            )
            SELECT
                N'production.operator_machine_sessions',
                v.session_id,
                N'ILUO_BLOCKED',
                N'{"operario":"'    + v.operario_nombre
                    + N'","maquina":"'         + v.maquina_nombre
                    + N'","asset_code":"'      + v.maquina_codigo
                    + N'","nivel_requerido":"' + v.nivel_requerido + N'"}',
                ISNULL(CAST(SESSION_CONTEXT(N'user_id') AS UNIQUEIDENTIFIER),
                       '00000000-0000-0000-0000-000000000000'),
                SYSUTCDATETIME(),
                v.session_company_id,
                1,
                SYSUTCDATETIME(),
                SYSUTCDATETIME()
            FROM #violaciones_ins AS v;

            -- Construir mensaje consolidado (set-based con STRING_AGG)
            DECLARE @msg NVARCHAR(2000) =
                N'BLOQUEADO POR ILUO. Operarios sin nivel requerido: '
                + (
                    SELECT STRING_AGG(
                        v.operario_nombre
                        + N' en máquina ' + v.maquina_nombre
                        + N' (' + v.maquina_codigo + N')',
                        N'; '
                    )
                    FROM #violaciones_ins AS v
                  );
            SET @msg = @msg + N'. Contacte con RRHH para actualizar la cualificación ILUO.';

            DROP TABLE IF EXISTS #violaciones_ins;

            ROLLBACK TRANSACTION;
            RAISERROR(@msg, 16, 1);
            RETURN;
        END
    END

    DROP TABLE IF EXISTS #violaciones_ins;
END;
GO

PRINT '  [OK] Trigger production.trg_oms_iluo_check (AFTER INSERT) creado.';
PRINT '       Set-based (sin cursor). Bypass: security_level>=5 + bypass_reason obligatorio.';
PRINT '       maintenance.audit_ledger: ILUO_BLOCKED e ILUO_BYPASS_BY_ADMIN.';
PRINT '       ERR-2 corregido: first_name + last_name (no full_name).';
PRINT '       ERR-3 corregido: asset_code (no machine_code).';
GO

-- ============================================================================
-- SECCIÓN 5: TRIGGER AFTER UPDATE en production.operator_machine_sessions
--
-- Reverifica ILUO cuando se modifica operator_id en una sesión existente.
-- Solo se activa si UPDATE(operator_id) es verdadero.
-- Misma lógica de bypass y auditoría que el trigger INSERT.
-- ============================================================================

PRINT '';
PRINT 'SECCIÓN 5: Creando trigger trg_oms_iluo_check_update (AFTER UPDATE)...';

BEGIN TRY
    IF OBJECT_ID('production.trg_oms_iluo_check_update', 'TR') IS NOT NULL
        DROP TRIGGER production.trg_oms_iluo_check_update;
END TRY
BEGIN CATCH
    PRINT '  [WARN] No se pudo eliminar trigger anterior: ' + ERROR_MESSAGE();
END CATCH;
GO

CREATE TRIGGER production.trg_oms_iluo_check_update
ON production.operator_machine_sessions
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    -- Ejecutar solo si operator_id fue modificado en alguna fila
    IF NOT UPDATE(operator_id)
        RETURN;

    -- -----------------------------------------------------------------------
    -- Contexto de sesión con protección frente a NULL
    -- -----------------------------------------------------------------------
    DECLARE @security_level INT =
        CAST(ISNULL(SESSION_CONTEXT(N'security_level'), N'0') AS INT);

    DECLARE @bypass_reason NVARCHAR(500) =
        CAST(SESSION_CONTEXT(N'bypass_reason') AS NVARCHAR(500));

    IF @security_level >= 5 AND @bypass_reason IS NULL
    BEGIN
        RAISERROR(
            N'Bypass de ILUO requiere SESSION_CONTEXT(''bypass_reason''). '
          + N'Establezca el motivo antes de la operación.',
            16, 1
        );
        ROLLBACK TRANSACTION;
        RETURN;
    END

    -- -----------------------------------------------------------------------
    -- Identificar filas donde operator_id cambió y violan ILUO (set-based)
    -- ERR-2: first_name + N' ' + last_name
    -- ERR-3: asset_code
    -- -----------------------------------------------------------------------
    ;WITH violaciones AS (
        SELECT
            i.id                                                              AS session_id,
            i.operator_id,
            i.machine_id,
            i.company_id                                                      AS session_company_id,
            -- ERR-2: no full_name
            s.first_name + N' ' + s.last_name                                AS operario_nombre,
            m.name                                                            AS maquina_nombre,
            -- ERR-3: asset_code
            m.asset_code                                                      AS maquina_codigo,
            mir.minimum_level                                                 AS nivel_requerido
        FROM inserted                                     AS i
        INNER JOIN deleted                                AS d   ON d.id  = i.id
                                                               AND d.operator_id <> i.operator_id
        INNER JOIN box00_adn.staff                        AS s   ON s.id  = i.operator_id
        INNER JOIN master.machines                        AS m   ON m.id  = i.machine_id
        LEFT  JOIN master.machine_iluo_requirements       AS mir ON mir.machine_id     = i.machine_id
                                                                AND mir.phase_type_id IS NULL
        WHERE mir.id IS NOT NULL
          AND dbo.fn_check_operator_iluo(i.operator_id, i.machine_id, NULL) = 0
    )
    SELECT *
    INTO #violaciones_upd
    FROM violaciones;

    IF EXISTS (SELECT 1 FROM #violaciones_upd)
    BEGIN
        IF @security_level >= 5 AND @bypass_reason IS NOT NULL
        BEGIN
            -- Bypass autorizado: auditar en maintenance.audit_ledger
            INSERT INTO maintenance.audit_ledger (
                table_name,
                record_id,
                action,
                new_values,
                performed_by,
                performed_at,
                company_id,
                is_active,
                created_at,
                modified_at
            )
            SELECT
                N'production.operator_machine_sessions',
                v.session_id,
                N'ILUO_BYPASS_BY_ADMIN',
                N'{"operario":"'    + v.operario_nombre
                    + N'","maquina":"'         + v.maquina_nombre
                    + N'","asset_code":"'      + v.maquina_codigo
                    + N'","nivel_requerido":"' + v.nivel_requerido
                    + N'","bypass_reason":"'   + @bypass_reason
                    + N'","origin":"UPDATE"}',
                ISNULL(CAST(SESSION_CONTEXT(N'user_id') AS UNIQUEIDENTIFIER),
                       '00000000-0000-0000-0000-000000000000'),
                SYSUTCDATETIME(),
                v.session_company_id,
                1,
                SYSUTCDATETIME(),
                SYSUTCDATETIME()
            FROM #violaciones_upd AS v;
        END
        ELSE
        BEGIN
            -- Bloqueo: auditar y revertir
            INSERT INTO maintenance.audit_ledger (
                table_name,
                record_id,
                action,
                new_values,
                performed_by,
                performed_at,
                company_id,
                is_active,
                created_at,
                modified_at
            )
            SELECT
                N'production.operator_machine_sessions',
                v.session_id,
                N'ILUO_BLOCKED',
                N'{"operario":"'    + v.operario_nombre
                    + N'","maquina":"'         + v.maquina_nombre
                    + N'","asset_code":"'      + v.maquina_codigo
                    + N'","nivel_requerido":"' + v.nivel_requerido
                    + N'","origin":"UPDATE"}',
                ISNULL(CAST(SESSION_CONTEXT(N'user_id') AS UNIQUEIDENTIFIER),
                       '00000000-0000-0000-0000-000000000000'),
                SYSUTCDATETIME(),
                v.session_company_id,
                1,
                SYSUTCDATETIME(),
                SYSUTCDATETIME()
            FROM #violaciones_upd AS v;

            DECLARE @msg_upd NVARCHAR(2000) =
                N'BLOQUEADO POR ILUO (UPDATE). Operarios sin nivel requerido: '
                + (
                    SELECT STRING_AGG(
                        v.operario_nombre
                        + N' en máquina ' + v.maquina_nombre
                        + N' (' + v.maquina_codigo + N')',
                        N'; '
                    )
                    FROM #violaciones_upd AS v
                  );
            SET @msg_upd = @msg_upd + N'. Contacte con RRHH para actualizar la cualificación ILUO.';

            DROP TABLE IF EXISTS #violaciones_upd;

            ROLLBACK TRANSACTION;
            RAISERROR(@msg_upd, 16, 1);
            RETURN;
        END
    END

    DROP TABLE IF EXISTS #violaciones_upd;
END;
GO

PRINT '  [OK] Trigger production.trg_oms_iluo_check_update (AFTER UPDATE) creado.';
PRINT '       Reverifica ILUO cuando se modifica operator_id en una sesión existente.';
GO

-- ============================================================================
-- SECCIÓN 6: VISTA rrhh.v_iluo_compliance_by_machine
--
-- Cobertura ILUO por máquina: operarios cualificados vs. requeridos.
-- Set-based con CTE precalculada (sin CROSS JOIN con función escalar por fila).
-- ERR-4 corregido: expiry_date DATE (no expires_at).
-- ERR-3 corregido: asset_code (no machine_code).
-- ============================================================================

PRINT '';
PRINT 'SECCIÓN 6: Creando vista rrhh.v_iluo_compliance_by_machine...';

BEGIN TRY
    IF OBJECT_ID('rrhh.v_iluo_compliance_by_machine', 'V') IS NOT NULL
        DROP VIEW rrhh.v_iluo_compliance_by_machine;
END TRY
BEGIN CATCH
    PRINT '  [WARN] No se pudo eliminar vista anterior: ' + ERROR_MESSAGE();
END CATCH;
GO

CREATE VIEW rrhh.v_iluo_compliance_by_machine
AS
/*
  Vista    : rrhh.v_iluo_compliance_by_machine
  Propósito: Muestra para cada máquina con requisito genérico ILUO configurado
             el nivel mínimo requerido, total de operarios activos evaluados,
             cuántos cumplen y cuántos no, y el ratio de cobertura.
  Creada en: V232

  Implementación set-based con CTEs precalculadas:
    - requisitos:          requisitos genéricos (phase_type_id IS NULL) por máquina
    - operarios:           operarios activos
    - mejor_nivel_operario: mejor rango ILUO vigente por operario (MAX de rango)
    - cumplimiento:        cruce (máquina × operario) con indicador cumple/no cumple

  Sin CROSS JOIN + función escalar por fila (escala mal con miles de operarios).
  ERR-4: expiry_date DATE (columna real en rrhh.iluo_qualifications).
  ERR-3: asset_code (columna real en master.machines).
*/
WITH
-- Requisitos genéricos por máquina (phase_type_id IS NULL — un registro por máquina)
requisitos AS (
    SELECT
        mir.machine_id,
        mir.minimum_level,
        mir.is_critical,
        dbo.fn_iluo_level_rank(mir.minimum_level) AS rango_minimo
    FROM master.machine_iluo_requirements AS mir
    WHERE mir.phase_type_id IS NULL
),
-- Operarios activos
operarios AS (
    SELECT id AS operator_id
    FROM   box00_adn.staff
    WHERE  is_active = 1
),
-- Para cada operario: mejor nivel ILUO vigente (máximo rango entre sus cualificaciones activas)
-- ERR-4: expiry_date DATE (no expires_at)
mejor_nivel_operario AS (
    SELECT
        iq.staff_id                                   AS operator_id,
        MAX(dbo.fn_iluo_level_rank(iq.level))         AS mejor_rango
    FROM rrhh.iluo_qualifications AS iq
    WHERE iq.is_active   = 1
      AND (iq.expiry_date IS NULL OR iq.expiry_date > CAST(GETDATE() AS DATE))
    GROUP BY iq.staff_id
),
-- Cruce set-based: para cada (requisito, operario) determinar si cumple
cumplimiento AS (
    SELECT
        r.machine_id,
        r.minimum_level,
        r.is_critical,
        r.rango_minimo,
        o.operator_id,
        CASE
            WHEN ISNULL(mno.mejor_rango, 0) >= r.rango_minimo THEN 1
            ELSE 0
        END AS cumple
    FROM   requisitos   AS r
    CROSS JOIN operarios AS o
    LEFT JOIN mejor_nivel_operario AS mno ON mno.operator_id = o.operator_id
)
SELECT
    c.machine_id,
    m.name                                          AS maquina_nombre,
    -- ERR-3: asset_code (no machine_code)
    m.asset_code                                    AS maquina_codigo,
    c.minimum_level                                 AS nivel_requerido,
    c.rango_minimo                                  AS rango_requerido,
    c.is_critical,
    COUNT(*)                                        AS total_operarios_activos,
    SUM(CASE WHEN c.cumple = 1 THEN 1 ELSE 0 END)  AS operarios_cualificados,
    SUM(CASE WHEN c.cumple = 0 THEN 1 ELSE 0 END)  AS operarios_sin_nivel,
    CAST(
        SUM(CASE WHEN c.cumple = 1 THEN 1.0 ELSE 0.0 END)
        / NULLIF(COUNT(*), 0)
    AS DECIMAL(5, 2))                               AS ratio_cobertura
FROM cumplimiento AS c
INNER JOIN master.machines AS m ON m.id = c.machine_id
GROUP BY
    c.machine_id,
    m.name,
    m.asset_code,
    c.minimum_level,
    c.rango_minimo,
    c.is_critical;
GO

PRINT '  [OK] Vista rrhh.v_iluo_compliance_by_machine creada.';
PRINT '       Set-based con CTEs: requisitos, operarios, mejor_nivel_operario, cumplimiento.';
PRINT '       ERR-4: expiry_date (no expires_at). ERR-3: asset_code (no machine_code).';
GO

-- ============================================================================
-- PRINT FINAL
-- ============================================================================

PRINT '';
PRINT '============================================================================';
PRINT 'MIGRATION V232 COMPLETADA CORRECTAMENTE';
PRINT '----------------------------------------------------------------------------';
PRINT '  SECCIÓN 1 : master.machine_iluo_requirements CREADA';
PRINT '              phase_type_id: UNIQUEIDENTIFIER NULL';
PRINT '              FK_mir_machine: ON DELETE NO ACTION';
PRINT '              UX_mir_machine_specific_phase (filtrado IS NOT NULL)';
PRINT '              UX_mir_machine_generic         (filtrado IS NULL)';
PRINT '  SECCIÓN 2 : dbo.fn_iluo_level_rank CREADA (I=1, L=2, U=3, O=4)';
PRINT '  SECCIÓN 3 : dbo.fn_check_operator_iluo CREADA';
PRINT '              @phase_type_id UNIQUEIDENTIFIER (ERR-5 corregido)';
PRINT '              expiry_date DATE (ERR-4 corregido)';
PRINT '              Lógica IF/ELSE explícita (NULL=NULL es FALSE en SQL Server)';
PRINT '  SECCIÓN 4 : production.trg_oms_iluo_check (AFTER INSERT) CREADO';
PRINT '              Set-based, sin cursor';
PRINT '              Bypass: security_level>=5 + bypass_reason obligatorio';
PRINT '              maintenance.audit_ledger: ILUO_BLOCKED / ILUO_BYPASS_BY_ADMIN';
PRINT '  SECCIÓN 5 : production.trg_oms_iluo_check_update (AFTER UPDATE) CREADO';
PRINT '              Solo si UPDATE(operator_id). Misma lógica que INSERT.';
PRINT '  SECCIÓN 6 : rrhh.v_iluo_compliance_by_machine CREADA';
PRINT '              CTEs precalculadas (sin fn escalar por fila)';
PRINT '----------------------------------------------------------------------------';
PRINT '  ERRORES CORREGIDOS vs versiones previas:';
PRINT '  ERR-1 — audit.audit_ledger → maintenance.audit_ledger (tabla canónica real)';
PRINT '           Firma canónica: table_name, record_id, action, new_values,';
PRINT '           performed_by, performed_at, company_id, is_active, created_at, modified_at';
PRINT '  ERR-2 — full_name → first_name + N'' '' + last_name (no existe full_name)';
PRINT '  ERR-3 — machine_code → asset_code (columna real en master.machines)';
PRINT '  ERR-4 — expires_at → expiry_date DATE (columna real en iluo_qualifications)';
PRINT '  ERR-5 — phase_type_id: INT → UNIQUEIDENTIFIER (manufacturing_phase_types.id = UUID)';
PRINT '  ERR-6 — USE PaverBD eliminado';
PRINT '============================================================================';
PRINT 'Fin V232: ' + CONVERT(NVARCHAR(30), SYSUTCDATETIME(), 126);
GO
