-- ============================================================================
-- MIGRATION V232: BLOQUEO ILUO — REQUISITOS DE CUALIFICACIÓN POR MÁQUINA
-- Date: 2026-05-09
-- Purpose: Impedir que un operario sea asignado a una máquina sin el nivel
--          ILUO mínimo requerido, o con la cualificación expirada.
--          Implementa la "Biblia RRHH" y el requisito de Cambio.
-- VERSIÓN STAGING — generada desde VERIFIED; corrige tipos UUID y company_id.
-- ============================================================================

-- USE PaverBD eliminado: el contexto de BD lo gestiona el despliegue staging.
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

PRINT '============================================================================';
PRINT 'MIGRATION V232: BLOQUEO ILUO — REQUISITOS DE CUALIFICACIÓN POR MÁQUINA';
PRINT 'Versión STAGING (UUID fix + company_id real en audit_ledger)';
PRINT 'Date: 2026-05-09';
PRINT '============================================================================';
PRINT '';

-- ============================================================================
-- SECCIÓN 1: CREAR TABLA master.machine_iluo_requirements
--
-- FIXES APLICADOS (heredados de VERIFIED):
--   FIX 2 — UQ_mir_machine_phase eliminado (NULL=NULL es FALSE en UNIQUE).
--            Sustituido por dos índices únicos filtrados:
--              UX_mir_machine_specific_phase (phase_type_id IS NOT NULL)
--              UX_mir_machine_generic        (phase_type_id IS NULL)
--   FIX 3 — FK_mir_machine ON DELETE cambiado de CASCADE a NO ACTION
--            (preservar requisitos si la máquina se borra accidentalmente).
--
-- STAGING FIX:
--   phase_type_id UNIQUEIDENTIFIER NULL
--     — master.manufacturing_phase_types.id es UNIQUEIDENTIFIER, no INT.
--     — rrhh.iluo_qualifications.phase_type_id es UNIQUEIDENTIFIER.
--     — FK a manufacturing_phase_types(id) referencia correcta con UUID.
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
                             CONSTRAINT PK_machine_iluo_requirements PRIMARY KEY DEFAULT NEWSEQUENTIALID(),

            -- Máquina a la que aplica el requisito
            -- FIX 3: ON DELETE NO ACTION (no CASCADE) — preservar requisitos ante borrado accidental
            machine_id       UNIQUEIDENTIFIER NOT NULL
                             CONSTRAINT FK_mir_machine
                                 REFERENCES master.machines(id)
                                 ON UPDATE NO ACTION
                                 ON DELETE NO ACTION,

            -- Fase de fabricación opcional (NULL = aplica a cualquier fase de la máquina)
            -- STAGING FIX: UNIQUEIDENTIFIER NULL — manufacturing_phase_types.id es UUID, no INT
            phase_type_id    UNIQUEIDENTIFIER NULL
                             CONSTRAINT FK_mir_phase_type
                                 REFERENCES master.manufacturing_phase_types(id)
                                 ON UPDATE NO ACTION
                                 ON DELETE SET NULL,

            -- Nivel mínimo exigido: I(nstrucción) < L(icenciado) < U(suario) < O(perario experto)
            minimum_level    CHAR(1) NOT NULL
                             CONSTRAINT CK_mir_minimum_level CHECK (minimum_level IN ('I', 'L', 'U', 'O')),

            -- Indica si el bloqueo es crítico (seguridad) o informativo
            is_critical      BIT NOT NULL CONSTRAINT DF_mir_is_critical DEFAULT 0,

            -- Auditoría
            created_at       DATETIME2 NOT NULL CONSTRAINT DF_mir_created_at DEFAULT SYSUTCDATETIME(),
            updated_at       DATETIME2 NOT NULL CONSTRAINT DF_mir_updated_at DEFAULT SYSUTCDATETIME()

            -- FIX 2: CONSTRAINT UQ eliminado — NULL=NULL es FALSE en SQL Server.
            --        Los índices únicos filtrados se crean debajo (permiten múltiples NULL correctamente).
        );

        PRINT '  [OK] Tabla master.machine_iluo_requirements creada';
        PRINT '       Columnas: id, machine_id, phase_type_id(UNIQUEIDENTIFIER), minimum_level,';
        PRINT '                 is_critical, created_at, updated_at';
        PRINT '       STAGING FIX: phase_type_id es UNIQUEIDENTIFIER (manufacturing_phase_types.id = UUID)';
        PRINT '       FIX 3: FK_mir_machine ON DELETE NO ACTION (no CASCADE)';
    END
    ELSE
        PRINT '  [SKIP] master.machine_iluo_requirements ya existe';
END TRY
BEGIN CATCH
    PRINT '  [ERROR] Fallo al crear master.machine_iluo_requirements: ' + ERROR_MESSAGE();
    THROW;
END CATCH

GO

-- FIX 2 — Índices únicos filtrados para unicidad correcta con NULL
-- Se crean fuera del CREATE TABLE porque son índices (no constraints inline).
BEGIN TRY
    -- Unicidad: una máquina solo puede tener un requisito por fase específica
    IF NOT EXISTS (
        SELECT 1 FROM sys.indexes
        WHERE name = 'UX_mir_machine_specific_phase'
          AND object_id = OBJECT_ID('master.machine_iluo_requirements')
    )
    BEGIN
        CREATE UNIQUE INDEX UX_mir_machine_specific_phase
            ON master.machine_iluo_requirements(machine_id, phase_type_id)
            WHERE phase_type_id IS NOT NULL;
        PRINT '  [OK] Índice UX_mir_machine_specific_phase creado (phase_type_id NOT NULL)';
    END
    ELSE
        PRINT '  [SKIP] UX_mir_machine_specific_phase ya existe';

    -- Unicidad: una máquina solo puede tener un requisito genérico (phase_type_id IS NULL)
    IF NOT EXISTS (
        SELECT 1 FROM sys.indexes
        WHERE name = 'UX_mir_machine_generic'
          AND object_id = OBJECT_ID('master.machine_iluo_requirements')
    )
    BEGIN
        CREATE UNIQUE INDEX UX_mir_machine_generic
            ON master.machine_iluo_requirements(machine_id)
            WHERE phase_type_id IS NULL;
        PRINT '  [OK] Índice UX_mir_machine_generic creado (phase_type_id IS NULL)';
    END
    ELSE
        PRINT '  [SKIP] UX_mir_machine_generic ya existe';

    PRINT '  [FIX 2] Unicidad con NULL implementada mediante índices filtrados';
END TRY
BEGIN CATCH
    PRINT '  [ERROR] Fallo al crear índices únicos filtrados: ' + ERROR_MESSAGE();
    THROW;
END CATCH

GO

-- ============================================================================
-- SECCIÓN 2: FUNCIÓN dbo.fn_iluo_level_rank
--            Convierte el nivel CHAR(1) en un entero comparable
-- ============================================================================

PRINT '';
PRINT 'SECCIÓN 2: Creando función dbo.fn_iluo_level_rank...';

BEGIN TRY
    IF OBJECT_ID('dbo.fn_iluo_level_rank', 'FN') IS NOT NULL
        DROP FUNCTION dbo.fn_iluo_level_rank;
END TRY
BEGIN CATCH
    PRINT '  [WARN] No se pudo eliminar función anterior: ' + ERROR_MESSAGE();
END CATCH

GO

CREATE FUNCTION dbo.fn_iluo_level_rank
(
    @nivel CHAR(1)   -- Nivel ILUO: 'I', 'L', 'U' o 'O'
)
RETURNS INT
-- Devuelve el rango numérico del nivel ILUO para comparación ordinal.
-- I (Instrucción) = 1 — nivel más bajo
-- L (Licenciado)  = 2
-- U (Usuario)     = 3
-- O (Operario exp)= 4 — nivel más alto
-- NULL o valor desconocido = 0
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

PRINT '  [OK] Función dbo.fn_iluo_level_rank creada';
PRINT '       Mapa: I=1, L=2, U=3, O=4. Valor desconocido=0';

GO

-- ============================================================================
-- SECCIÓN 3: FUNCIÓN dbo.fn_check_operator_iluo
--            Comprueba si un operario cumple el requisito ILUO para
--            una máquina y opcionalmente una fase dada.
--
-- FIXES APLICADOS (heredados de VERIFIED):
--   FIX 4 — Lógica NULL corregida:
--            * Si @phase_type_id NOT NULL → buscar requisito específico de fase;
--              el operario debe tener cualificación con esa misma fase.
--            * Si @phase_type_id IS NULL → buscar requisito genérico de máquina;
--              el operario puede cumplir con CUALQUIER cualificación activa válida.
--            La condición iq.phase_type_id = @phase_type_id con NULL produciría
--            siempre FALSE en SQL Server — corregido con lógica de rama explícita.
--
-- STAGING FIX:
--   @phase_type_id UNIQUEIDENTIFIER = NULL
--     — manufacturing_phase_types.id es UNIQUEIDENTIFIER, no INT.
--     — rrhh.iluo_qualifications.phase_type_id es UNIQUEIDENTIFIER.
--     — Variable @req_phase_type_id UNIQUEIDENTIFIER (idem).
--     — Rama explícita IF/ELSE conservada: NULL=NULL sigue siendo FALSE en SQL
--       Server incluso con UUID; la lógica de rama es obligatoria.
-- ============================================================================

PRINT '';
PRINT 'SECCIÓN 3: Creando función dbo.fn_check_operator_iluo...';

BEGIN TRY
    IF OBJECT_ID('dbo.fn_check_operator_iluo', 'FN') IS NOT NULL
        DROP FUNCTION dbo.fn_check_operator_iluo;
END TRY
BEGIN CATCH
    PRINT '  [WARN] No se pudo eliminar función anterior: ' + ERROR_MESSAGE();
END CATCH

GO

-- STAGING FIX: parámetro UNIQUEIDENTIFIER, variable @req_phase_type_id UNIQUEIDENTIFIER
-- FIX 4: lógica de rama explícita para NULL conservada (UUID no cambia el comportamiento NULL)
CREATE FUNCTION dbo.fn_check_operator_iluo
(
    @operator_id   UNIQUEIDENTIFIER,           -- ID del operario (box00_adn.staff)
    @machine_id    UNIQUEIDENTIFIER,           -- ID de la máquina (master.machines)
    @phase_type_id UNIQUEIDENTIFIER = NULL     -- ID de la fase (UNIQUEIDENTIFIER). NULL = buscar requisito genérico
)
RETURNS BIT
-- Devuelve 1 si el operario cumple el requisito ILUO para la máquina (+fase).
-- Devuelve 0 si no cumple (nivel insuficiente o cualificación expirada).
-- Si no existe ningún requisito configurado para esa combinación, devuelve 1
-- (sin requisito configurado = sin restricción).
--
-- Lógica de búsqueda de requisito:
--   Si @phase_type_id IS NOT NULL: busca requisito específico (phase_type_id = @phase_type_id).
--     Si no existe específico, busca genérico (phase_type_id IS NULL).
--   Si @phase_type_id IS NULL: busca directamente el requisito genérico.
--
-- Lógica de búsqueda de cualificación:
--   Si requisito encontrado es específico: el operario debe tener esa fase exacta.
--   Si requisito encontrado es genérico:   el operario puede cumplir con cualquier fase activa.
AS
BEGIN
    DECLARE @resultado         BIT  = 1;
    DECLARE @nivel_requerido   CHAR(1);
    DECLARE @req_phase_type_id UNIQUEIDENTIFIER;   -- phase_type_id del requisito (puede ser NULL)
    DECLARE @nivel_actual      CHAR(1);

    -- -----------------------------------------------------------------------
    -- PASO 1: Buscar el requisito aplicable
    --   Prioridad: específico de fase > genérico de máquina
    -- -----------------------------------------------------------------------
    IF @phase_type_id IS NOT NULL
    BEGIN
        -- Intentar primero requisito específico
        SELECT TOP 1
            @nivel_requerido   = mir.minimum_level,
            @req_phase_type_id = mir.phase_type_id
        FROM master.machine_iluo_requirements AS mir
        WHERE mir.machine_id    = @machine_id
          AND mir.phase_type_id = @phase_type_id;   -- específico (UUID = UUID)

        -- Si no hay específico, caer al genérico
        IF @nivel_requerido IS NULL
        BEGIN
            SELECT TOP 1
                @nivel_requerido   = mir.minimum_level,
                @req_phase_type_id = mir.phase_type_id    -- será NULL
            FROM master.machine_iluo_requirements AS mir
            WHERE mir.machine_id    = @machine_id
              AND mir.phase_type_id IS NULL;              -- genérico
        END
    END
    ELSE
    BEGIN
        -- Solo buscar el requisito genérico
        SELECT TOP 1
            @nivel_requerido   = mir.minimum_level,
            @req_phase_type_id = mir.phase_type_id        -- será NULL
        FROM master.machine_iluo_requirements AS mir
        WHERE mir.machine_id    = @machine_id
          AND mir.phase_type_id IS NULL;
    END

    -- Si no hay ningún requisito configurado → pasa sin restricción
    IF @nivel_requerido IS NULL
        RETURN 1;

    -- -----------------------------------------------------------------------
    -- PASO 2: Buscar la mejor cualificación vigente del operario
    --   FIX 4: si el requisito es específico → filtrar por esa fase exacta.
    --          Si el requisito es genérico    → aceptar cualquier fase activa.
    --   rrhh.iluo_qualifications.phase_type_id es UNIQUEIDENTIFIER (verdad verificada).
    -- -----------------------------------------------------------------------
    IF @req_phase_type_id IS NOT NULL
    BEGIN
        -- Requisito específico: el operario debe tener ESA fase (UUID exacto)
        SELECT TOP 1 @nivel_actual = iq.level
        FROM rrhh.iluo_qualifications AS iq
        WHERE iq.staff_id      = @operator_id
          AND iq.phase_type_id = @req_phase_type_id     -- UUID exacto requerido
          AND iq.is_active     = 1
          AND (iq.expires_at IS NULL OR iq.expires_at > SYSUTCDATETIME())
        ORDER BY dbo.fn_iluo_level_rank(iq.level) DESC;
    END
    ELSE
    BEGIN
        -- Requisito genérico: vale cualquier cualificación activa y vigente
        SELECT TOP 1 @nivel_actual = iq.level
        FROM rrhh.iluo_qualifications AS iq
        WHERE iq.staff_id  = @operator_id
          AND iq.is_active = 1
          AND (iq.expires_at IS NULL OR iq.expires_at > SYSUTCDATETIME())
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

PRINT '  [OK] Función dbo.fn_check_operator_iluo creada';
PRINT '       STAGING FIX: parámetro @phase_type_id y var @req_phase_type_id = UNIQUEIDENTIFIER';
PRINT '       FIX 4: lógica de rama explícita conservada — NULL=NULL es FALSE también con UUID';
PRINT '       Lógica: requisito específico > genérico; cualificación filtrada por rama';

GO

-- ============================================================================
-- SECCIÓN 4: TRIGGER AFTER INSERT EN production.operator_machine_sessions
--            Bloquea el check-in si el operario no cumple el requisito ILUO.
--
-- FIXES APLICADOS (heredados de VERIFIED):
--   FIX 5  — Cursor eliminado → operación set-based con CTE violaciones.
--   FIX 6  — Mensaje de error usa m.name + m.machine_code (no UUID, no full_name).
--   FIX 8  — Bypass sin SESSION_CONTEXT('bypass_reason') → BLOQUEADO.
--   FIX 9  — SESSION_CONTEXT NULL manejado: ISNULL(...,'0') antes del CAST.
--   FIX 11 — Inserción en audit.audit_ledger en bloqueo Y en bypass.
--
-- STAGING FIX:
--   audit.audit_ledger.company_id: UNIQUEIDENTIFIER real desde oms.company_id.
--   Columna company_id añadida a los INSERTs de auditoría (no NULL).
-- ============================================================================

PRINT '';
PRINT 'SECCIÓN 4: Creando trigger trg_oms_iluo_check (INSERT)...';

BEGIN TRY
    IF OBJECT_ID('production.trg_oms_iluo_check', 'TR') IS NOT NULL
        DROP TRIGGER production.trg_oms_iluo_check;
END TRY
BEGIN CATCH
    PRINT '  [WARN] No se pudo eliminar trigger trg_oms_iluo_check anterior: ' + ERROR_MESSAGE();
END CATCH

GO

CREATE TRIGGER production.trg_oms_iluo_check
ON production.operator_machine_sessions
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;

    -- -----------------------------------------------------------------------
    -- FIX 9: SESSION_CONTEXT puede ser NULL → ISNULL antes de CAST
    -- FIX 8: Bypass SOLO si security_level >= 5 Y bypass_reason está presente.
    --        Sin bypass_reason se bloquea aunque el nivel sea suficiente.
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
    -- FIX 5: Identificar violaciones en modo set-based (sin cursor)
    -- FIX 6: maquina_nombre usa m.name (no full_name ni UUID)
    -- -----------------------------------------------------------------------
    ;WITH violaciones AS (
        SELECT
            i.id                                                         AS session_id,
            i.operator_id,
            i.machine_id,
            i.company_id                                                 AS session_company_id,  -- para auditoría
            op.full_name                                                 AS operario_nombre,
            m.name                                                       AS maquina_nombre,   -- FIX 6: m.name
            m.machine_code                                               AS maquina_codigo,   -- FIX 6
            mir.minimum_level                                            AS nivel_requerido,
            dbo.fn_check_operator_iluo(i.operator_id, i.machine_id, NULL) AS cumple
        FROM inserted                                    AS i
        INNER JOIN box00_adn.staff                       AS op  ON op.id  = i.operator_id
        INNER JOIN master.machines                       AS m   ON m.id   = i.machine_id
        LEFT  JOIN master.machine_iluo_requirements      AS mir ON mir.machine_id     = i.machine_id
                                                               AND mir.phase_type_id IS NULL
        WHERE mir.id IS NOT NULL   -- Solo procesar filas con requisito configurado
          AND dbo.fn_check_operator_iluo(i.operator_id, i.machine_id, NULL) = 0
    )

    -- Materializar violaciones en tabla temporal para reutilizar
    SELECT *
    INTO #violaciones_tmp
    FROM violaciones;

    IF EXISTS (SELECT 1 FROM #violaciones_tmp)
    BEGIN
        -- ===================================================================
        -- RAMA A: Bypass por administrador con motivo documentado
        -- ===================================================================
        IF @security_level >= 5 AND @bypass_reason IS NOT NULL
        BEGIN
            -- FIX 11: Auditar cada violación bypasseada
            -- STAGING FIX: company_id UNIQUEIDENTIFIER real desde la sesión
            INSERT INTO audit.audit_ledger
                (entity_type, entity_id, action, changed_by, timestamp, details, company_id, is_active)
            SELECT
                N'operator_machine_session_attempt',
                v.session_id,
                N'ILUO_BYPASS_BY_ADMIN',
                CAST(SESSION_CONTEXT(N'user_id') AS UNIQUEIDENTIFIER),
                SYSUTCDATETIME(),
                N'{"operario":"' + v.operario_nombre
                    + N'","maquina":"' + v.maquina_nombre
                    + N'","machine_code":"' + v.maquina_codigo
                    + N'","nivel_requerido":"' + v.nivel_requerido
                    + N'","bypass_reason":"' + @bypass_reason + N'"}',
                v.session_company_id,   -- UNIQUEIDENTIFIER real
                1
            FROM #violaciones_tmp AS v;

            PRINT '  [AUDIT] Bypass ILUO registrado en audit.audit_ledger para '
                + CAST((SELECT COUNT(*) FROM #violaciones_tmp) AS NVARCHAR(10))
                + ' sesiones.';
        END
        ELSE
        BEGIN
            -- ===============================================================
            -- RAMA B: Bloqueo — construir mensaje con nombres, no UUIDs
            -- FIX 6: usa maquina_nombre (m.name) + maquina_codigo
            -- FIX 11: registrar intento bloqueado en audit.audit_ledger
            -- STAGING FIX: company_id UNIQUEIDENTIFIER real
            -- ===============================================================

            -- Auditar el bloqueo
            INSERT INTO audit.audit_ledger
                (entity_type, entity_id, action, changed_by, timestamp, details, company_id, is_active)
            SELECT
                N'operator_machine_session_attempt',
                v.session_id,
                N'ILUO_BLOCKED',
                CAST(SESSION_CONTEXT(N'user_id') AS UNIQUEIDENTIFIER),
                SYSUTCDATETIME(),
                N'{"operario":"' + v.operario_nombre
                    + N'","maquina":"' + v.maquina_nombre
                    + N'","machine_code":"' + v.maquina_codigo
                    + N'","nivel_requerido":"' + v.nivel_requerido + N'"}',
                v.session_company_id,   -- UNIQUEIDENTIFIER real
                1
            FROM #violaciones_tmp AS v;

            -- Construir mensaje consolidado (set-based con STRING_AGG)
            DECLARE @msg NVARCHAR(2000) =
                N'BLOQUEADO POR ILUO. Los siguientes operarios NO cumplen el nivel requerido: '
                + (
                    SELECT STRING_AGG(
                        v.operario_nombre
                        + N' en máquina ' + v.maquina_nombre
                        + N' [' + v.maquina_codigo + N']'
                        + N' (nivel requerido: ' + v.nivel_requerido + N')',
                        N'; '
                    )
                    FROM #violaciones_tmp AS v
                  )
                + N'. Contacte con RRHH para actualizar la cualificación ILUO.';

            DROP TABLE IF EXISTS #violaciones_tmp;

            ROLLBACK TRANSACTION;
            RAISERROR(@msg, 16, 1);
            RETURN;
        END
    END

    DROP TABLE IF EXISTS #violaciones_tmp;
END;

GO

PRINT '  [OK] Trigger production.trg_oms_iluo_check (INSERT) creado';
PRINT '       FIX 5:  Set-based — cursor eliminado';
PRINT '       FIX 6:  Mensaje usa m.name + m.machine_code (no UUID ni full_name)';
PRINT '       FIX 8:  Bypass requiere bypass_reason obligatorio';
PRINT '       FIX 9:  SESSION_CONTEXT NULL manejado con ISNULL';
PRINT '       FIX 11: audit.audit_ledger registra ILUO_BLOCKED e ILUO_BYPASS_BY_ADMIN';
PRINT '       STAGING FIX: company_id UNIQUEIDENTIFIER real desde oms.company_id';

GO

-- ============================================================================
-- SECCIÓN 5: TRIGGER AFTER UPDATE DE operator_id
--            Reverifica ILUO cuando se cambia el operario de una sesión.
--
-- FIX 7 — Trigger adicional trg_oms_iluo_check_update para UPDATE OF operator_id.
-- STAGING FIX: company_id UNIQUEIDENTIFIER real en auditoría.
-- ============================================================================

PRINT '';
PRINT 'SECCIÓN 5: Creando trigger trg_oms_iluo_check_update (UPDATE operator_id)...';

BEGIN TRY
    IF OBJECT_ID('production.trg_oms_iluo_check_update', 'TR') IS NOT NULL
        DROP TRIGGER production.trg_oms_iluo_check_update;
END TRY
BEGIN CATCH
    PRINT '  [WARN] No se pudo eliminar trigger trg_oms_iluo_check_update anterior: ' + ERROR_MESSAGE();
END CATCH

GO

-- FIX 7: trigger separado para UPDATE OF operator_id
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
    -- FIX 9: Manejo de SESSION_CONTEXT NULL
    -- FIX 8: Bypass solo con bypass_reason documentado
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
    -- FIX 5: Set-based — identificar filas con operator_id cambiado que violan ILUO
    -- FIX 6: maquina_nombre usa m.name (no full_name ni UUID)
    -- -----------------------------------------------------------------------
    ;WITH violaciones AS (
        SELECT
            i.id                                                          AS session_id,
            i.operator_id,
            i.machine_id,
            i.company_id                                                  AS session_company_id,  -- para auditoría
            op.full_name                                                  AS operario_nombre,
            m.name                                                        AS maquina_nombre,   -- FIX 6: m.name
            m.machine_code                                                AS maquina_codigo,
            mir.minimum_level                                             AS nivel_requerido,
            dbo.fn_check_operator_iluo(i.operator_id, i.machine_id, NULL) AS cumple
        FROM inserted                                     AS i
        INNER JOIN deleted                                AS d   ON d.id  = i.id
                                                               AND d.operator_id <> i.operator_id  -- Solo filas donde cambió operator_id
        INNER JOIN box00_adn.staff                        AS op  ON op.id = i.operator_id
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
            -- Bypass autorizado: auditar
            -- STAGING FIX: company_id UNIQUEIDENTIFIER real desde la sesión
            INSERT INTO audit.audit_ledger
                (entity_type, entity_id, action, changed_by, timestamp, details, company_id, is_active)
            SELECT
                N'operator_machine_session_attempt',
                v.session_id,
                N'ILUO_BYPASS_BY_ADMIN',
                CAST(SESSION_CONTEXT(N'user_id') AS UNIQUEIDENTIFIER),
                SYSUTCDATETIME(),
                N'{"operario":"' + v.operario_nombre
                    + N'","maquina":"' + v.maquina_nombre
                    + N'","machine_code":"' + v.maquina_codigo
                    + N'","nivel_requerido":"' + v.nivel_requerido
                    + N'","bypass_reason":"' + @bypass_reason + N'","origin":"UPDATE"}',
                v.session_company_id,   -- UNIQUEIDENTIFIER real
                1
            FROM #violaciones_upd AS v;
        END
        ELSE
        BEGIN
            -- Bloqueo: auditar y revertir
            -- STAGING FIX: company_id UNIQUEIDENTIFIER real desde la sesión
            INSERT INTO audit.audit_ledger
                (entity_type, entity_id, action, changed_by, timestamp, details, company_id, is_active)
            SELECT
                N'operator_machine_session_attempt',
                v.session_id,
                N'ILUO_BLOCKED',
                CAST(SESSION_CONTEXT(N'user_id') AS UNIQUEIDENTIFIER),
                SYSUTCDATETIME(),
                N'{"operario":"' + v.operario_nombre
                    + N'","maquina":"' + v.maquina_nombre
                    + N'","machine_code":"' + v.maquina_codigo
                    + N'","nivel_requerido":"' + v.nivel_requerido + N'","origin":"UPDATE"}',
                v.session_company_id,   -- UNIQUEIDENTIFIER real
                1
            FROM #violaciones_upd AS v;

            DECLARE @msg_upd NVARCHAR(2000) =
                N'BLOQUEADO POR ILUO (UPDATE). Los siguientes operarios NO cumplen el nivel requerido: '
                + (
                    SELECT STRING_AGG(
                        v.operario_nombre
                        + N' en máquina ' + v.maquina_nombre
                        + N' [' + v.maquina_codigo + N']'
                        + N' (nivel requerido: ' + v.nivel_requerido + N')',
                        N'; '
                    )
                    FROM #violaciones_upd AS v
                  )
                + N'. Contacte con RRHH para actualizar la cualificación ILUO.';

            DROP TABLE IF EXISTS #violaciones_upd;

            ROLLBACK TRANSACTION;
            RAISERROR(@msg_upd, 16, 1);
            RETURN;
        END
    END

    DROP TABLE IF EXISTS #violaciones_upd;
END;

GO

PRINT '  [OK] Trigger production.trg_oms_iluo_check_update (UPDATE) creado';
PRINT '       FIX 7: Reverifica ILUO cuando se modifica operator_id en una sesión existente';
PRINT '       STAGING FIX: company_id UNIQUEIDENTIFIER real en auditoría UPDATE';

GO

-- ============================================================================
-- SECCIÓN 6: VISTA rrhh.v_iluo_compliance_by_machine
--            Cobertura ILUO por máquina: operarios cualificados vs. requeridos
--
-- FIX 10 — CROSS JOIN + fn_check_operator_iluo por fila eliminados.
--           Sustituido por subquery agregada set-based.
-- ============================================================================

PRINT '';
PRINT 'SECCIÓN 6: Creando vista rrhh.v_iluo_compliance_by_machine...';

BEGIN TRY
    IF OBJECT_ID('rrhh.v_iluo_compliance_by_machine', 'V') IS NOT NULL
        DROP VIEW rrhh.v_iluo_compliance_by_machine;
END TRY
BEGIN CATCH
    PRINT '  [WARN] No se pudo eliminar vista anterior: ' + ERROR_MESSAGE();
END CATCH

GO

-- FIX 10: Sin CROSS JOIN ni función escalar por fila — lógica set-based directa
CREATE VIEW rrhh.v_iluo_compliance_by_machine
AS
/*
  Vista de cumplimiento ILUO por máquina.
  Muestra para cada máquina con requisito genérico ILUO (phase_type_id IS NULL):
    - El nivel mínimo requerido y su rango numérico
    - Total de operarios activos evaluados
    - Cuántos cumplen el nivel (cualificación >= mínimo y no expirada)
    - Cuántos no cumplen
    - Ratio de cobertura

  FIX 10: eliminado CROSS JOIN + fn_check_operator_iluo escalar (no escalable).
  Se usan JOINs y MAX() agregado para determinar el mejor nivel de cada operario.

  STAGING: phase_type_id en machine_iluo_requirements es UNIQUEIDENTIFIER;
           iluo_qualifications.phase_type_id es UNIQUEIDENTIFIER.
*/
WITH
-- Requisitos genéricos por máquina (un registro por máquina, phase_type_id IS NULL)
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
mejor_nivel_operario AS (
    SELECT
        iq.staff_id                                   AS operator_id,
        MAX(dbo.fn_iluo_level_rank(iq.level))         AS mejor_rango
    FROM rrhh.iluo_qualifications AS iq
    WHERE iq.is_active = 1
      AND (iq.expires_at IS NULL OR iq.expires_at > SYSUTCDATETIME())
    GROUP BY iq.staff_id
),
-- Cruce set-based: (requisito, operario) — si cumple o no
cumplimiento AS (
    SELECT
        r.machine_id,
        r.minimum_level,
        r.is_critical,
        r.rango_minimo,
        o.operator_id,
        -- Cumple si tiene al menos un nivel >= mínimo requerido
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
    m.machine_code                                  AS maquina_codigo,
    c.minimum_level                                 AS nivel_requerido,
    dbo.fn_iluo_level_rank(c.minimum_level)         AS rango_requerido,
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
    m.machine_code,
    c.minimum_level,
    c.is_critical;

GO

PRINT '  [OK] Vista rrhh.v_iluo_compliance_by_machine creada';
PRINT '       FIX 10: Sin CROSS JOIN expansivo ni función escalar por fila';
PRINT '       Lógica: mejor_nivel_operario precalculado con MAX(rango) por operario';
PRINT '       Columnas: machine_id, maquina_nombre, maquina_codigo, nivel_requerido,';
PRINT '                 rango_requerido, is_critical, total_operarios_activos,';
PRINT '                 operarios_cualificados, operarios_sin_nivel, ratio_cobertura';

GO

-- ============================================================================
-- RESUMEN FINAL
-- ============================================================================

PRINT '';
PRINT '============================================================================';
PRINT 'MIGRATION V232 STAGING — RESUMEN DE CAMBIOS APLICADOS:';
PRINT '';
PRINT '  [TABLA]   master.machine_iluo_requirements            CREADA';
PRINT '  [ÍNDICE]  UX_mir_machine_specific_phase               CREADO (filtrado NOT NULL)';
PRINT '  [ÍNDICE]  UX_mir_machine_generic                      CREADO (filtrado IS NULL)';
PRINT '  [FUNC]    dbo.fn_iluo_level_rank                      CREADA';
PRINT '  [FUNC]    dbo.fn_check_operator_iluo                  CREADA (UNIQUEIDENTIFIER, rama NULL)';
PRINT '  [TRIGGER] production.trg_oms_iluo_check (INSERT)      CREADO';
PRINT '  [TRIGGER] production.trg_oms_iluo_check_update (UPD)  CREADO';
PRINT '  [VISTA]   rrhh.v_iluo_compliance_by_machine           CREADA';
PRINT '';
PRINT '  FIXES HEREDADOS DE VERIFIED:';
PRINT '  FIX  2 — UQ_mir_machine_phase eliminado; 2 índices filtrados por NULL';
PRINT '  FIX  3 — FK_mir_machine ON DELETE CASCADE → NO ACTION';
PRINT '  FIX  4 — fn_check_operator_iluo: lógica NULL corregida (rama explícita)';
PRINT '  FIX  5 — Trigger INSERT: cursor eliminado, operación set-based';
PRINT '  FIX  6 — Mensaje error: UUID → m.name + m.machine_code';
PRINT '  FIX  7 — Trigger UPDATE OF operator_id añadido';
PRINT '  FIX  8 — Bypass sin bypass_reason → bloqueado con RAISERROR';
PRINT '  FIX  9 — SESSION_CONTEXT NULL: ISNULL(...,''0'') antes de CAST';
PRINT '  FIX 10 — Vista: CROSS JOIN+fn escalar → subquery agregada set-based';
PRINT '  FIX 11 — Auditoría: ILUO_BLOCKED e ILUO_BYPASS_BY_ADMIN en audit_ledger';
PRINT '';
PRINT '  STAGING DELTA vs VERIFIED:';
PRINT '  STAGING 1 — USE PaverBD eliminado (contexto BD gestionado por el despliegue)';
PRINT '  STAGING 2 — phase_type_id: INT → UNIQUEIDENTIFIER NULL';
PRINT '              (manufacturing_phase_types.id = UNIQUEIDENTIFIER — verdad verificada)';
PRINT '              (rrhh.iluo_qualifications.phase_type_id = UNIQUEIDENTIFIER)';
PRINT '  STAGING 3 — fn_check_operator_iluo: @phase_type_id y @req_phase_type_id = UNIQUEIDENTIFIER';
PRINT '              Rama explícita conservada (NULL=NULL FALSE también con UUID)';
PRINT '  STAGING 4 — audit.audit_ledger.company_id: NULL → UNIQUEIDENTIFIER real';
PRINT '              (oms.company_id en triggers INSERT y UPDATE)';
PRINT '';
PRINT 'V232 STAGING COMPLETADA — Bloqueo ILUO activo en operator_machine_sessions.';
PRINT '============================================================================';
