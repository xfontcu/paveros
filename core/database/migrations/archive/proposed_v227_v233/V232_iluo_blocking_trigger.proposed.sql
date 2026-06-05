-- ============================================================================
-- MIGRATION V232: BLOQUEO ILUO — REQUISITOS DE CUALIFICACIÓN POR MÁQUINA
-- Date: 2026-05-09
-- Purpose: Impedir que un operario sea asignado a una máquina sin el nivel
--          ILUO mínimo requerido, o con la cualificación expirada.
--          Implementa la "Biblia RRHH" y el requisito de Cambio.
-- ============================================================================

USE PaverBD;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

PRINT '============================================================================';
PRINT 'MIGRATION V232: BLOQUEO ILUO — REQUISITOS DE CUALIFICACIÓN POR MÁQUINA';
PRINT 'Date: 2026-05-09';
PRINT '============================================================================';
PRINT '';

-- ============================================================================
-- SECCIÓN 1: CREAR TABLA master.machine_iluo_requirements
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
            machine_id       UNIQUEIDENTIFIER NOT NULL
                             CONSTRAINT FK_mir_machine
                                 REFERENCES master.machines(id)
                                 ON UPDATE NO ACTION
                                 ON DELETE CASCADE,

            -- Fase de fabricación opcional (NULL = aplica a cualquier fase de la máquina)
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
            updated_at       DATETIME2 NOT NULL CONSTRAINT DF_mir_updated_at DEFAULT SYSUTCDATETIME(),

            -- Una máquina solo puede tener un requisito por combinación (machine, fase)
            -- Si phase_type_id es NULL se permite solo un requisito genérico por máquina
            CONSTRAINT UQ_mir_machine_phase UNIQUE (machine_id, phase_type_id)
        );

        PRINT '  [OK] Tabla master.machine_iluo_requirements creada';
        PRINT '       Columnas: id, machine_id, phase_type_id, minimum_level,';
        PRINT '                 is_critical, created_at, updated_at';
        PRINT '       Constraints: PK_machine_iluo_requirements, FK_mir_machine,';
        PRINT '                    FK_mir_phase_type, CK_mir_minimum_level,';
        PRINT '                    UQ_mir_machine_phase';
    END
    ELSE
        PRINT '  [SKIP] master.machine_iluo_requirements ya existe';
END TRY
BEGIN CATCH
    PRINT '  [ERROR] Fallo al crear master.machine_iluo_requirements: ' + ERROR_MESSAGE();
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
--            una máquina y fase dadas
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

CREATE FUNCTION dbo.fn_check_operator_iluo
(
    @operator_id   UNIQUEIDENTIFIER,   -- ID del operario (box00_adn.staff)
    @machine_id    UNIQUEIDENTIFIER,   -- ID de la máquina (master.machines)
    @phase_type_id UNIQUEIDENTIFIER    -- ID de la fase (puede ser NULL)
)
RETURNS BIT
-- Devuelve 1 si el operario cumple el requisito ILUO para la máquina+fase.
-- Devuelve 0 si no cumple (nivel insuficiente o cualificación expirada).
-- Si no existe ningún requisito configurado para esa máquina+fase, devuelve 1
-- (sin requisito configurado = sin restricción).
AS
BEGIN
    DECLARE @resultado BIT = 1;

    -- Buscar el requisito aplicable:
    -- Primero requisito específico por fase; si no, requisito genérico (phase_type_id IS NULL)
    DECLARE @nivel_requerido CHAR(1);

    SELECT TOP 1 @nivel_requerido = mir.minimum_level
    FROM   master.machine_iluo_requirements AS mir
    WHERE  mir.machine_id = @machine_id
      AND  (mir.phase_type_id = @phase_type_id OR mir.phase_type_id IS NULL)
    ORDER BY
        -- Prioridad: requisito específico de fase por encima del genérico
        CASE WHEN mir.phase_type_id = @phase_type_id THEN 0 ELSE 1 END;

    -- Si no hay requisito configurado, el operario puede pasar
    IF @nivel_requerido IS NULL
        RETURN 1;

    -- Buscar la cualificación vigente del operario para esa fase
    -- (cualificación no expirada o sin fecha de expiración)
    DECLARE @nivel_actual CHAR(1);

    SELECT TOP 1 @nivel_actual = iq.level
    FROM   rrhh.iluo_qualifications AS iq
    WHERE  iq.staff_id      = @operator_id
      AND  iq.phase_type_id = @phase_type_id
      AND  (iq.expires_at IS NULL OR iq.expires_at > SYSUTCDATETIME())
    ORDER BY dbo.fn_iluo_level_rank(iq.level) DESC;  -- tomar el nivel más alto vigente

    -- Comparar niveles
    IF @nivel_actual IS NULL
        SET @resultado = 0;  -- Sin cualificación vigente
    ELSE IF dbo.fn_iluo_level_rank(@nivel_actual) < dbo.fn_iluo_level_rank(@nivel_requerido)
        SET @resultado = 0;  -- Nivel insuficiente

    RETURN @resultado;
END;

GO

PRINT '  [OK] Función dbo.fn_check_operator_iluo creada';
PRINT '       Lógica: busca requisito (específico > genérico), verifica nivel y vigencia';

GO

-- ============================================================================
-- SECCIÓN 4: TRIGGER AFTER INSERT EN production.operator_machine_sessions
--            Bloquea el check-in si el operario no cumple el requisito ILUO
-- ============================================================================

PRINT '';
PRINT 'SECCIÓN 4: Creando trigger trg_oms_iluo_check...';

BEGIN TRY
    IF OBJECT_ID('production.trg_oms_iluo_check', 'TR') IS NOT NULL
        DROP TRIGGER production.trg_oms_iluo_check;
END TRY
BEGIN CATCH
    PRINT '  [WARN] No se pudo eliminar trigger anterior: ' + ERROR_MESSAGE();
END CATCH

GO

CREATE TRIGGER production.trg_oms_iluo_check
ON production.operator_machine_sessions
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;

    -- BYPASS: super-administrador (security_level >= 5) puede saltarse la restricción
    IF CAST(ISNULL(SESSION_CONTEXT(N'security_level'), 0) AS INT) >= 5
        RETURN;

    -- Comprobar cada sesión insertada
    DECLARE
        @operator_id   UNIQUEIDENTIFIER,
        @machine_id    UNIQUEIDENTIFIER,
        @session_id    UNIQUEIDENTIFIER,
        @cumple        BIT;

    DECLARE cur_sesiones CURSOR LOCAL FAST_FORWARD FOR
        SELECT id, operator_id, machine_id
        FROM   inserted;

    OPEN cur_sesiones;
    FETCH NEXT FROM cur_sesiones INTO @session_id, @operator_id, @machine_id;

    WHILE @@FETCH_STATUS = 0
    BEGIN
        -- La verificación no depende de phase_type_id en la sesión (se pasa NULL = genérico)
        SET @cumple = dbo.fn_check_operator_iluo(@operator_id, @machine_id, NULL);

        IF @cumple = 0
        BEGIN
            -- Obtener datos para el mensaje de error descriptivo
            DECLARE
                @nombre_operario  NVARCHAR(200),
                @nivel_actual_txt NVARCHAR(10),
                @nivel_req_txt    NVARCHAR(10),
                @nombre_maquina   NVARCHAR(200);

            SELECT @nombre_operario = s.full_name
            FROM   box00_adn.staff AS s
            WHERE  s.id = @operator_id;

            SELECT TOP 1
                @nivel_actual_txt = ISNULL(iq.level, 'NINGUNO'),
                @nivel_req_txt    = mir.minimum_level
            FROM   master.machine_iluo_requirements AS mir
            LEFT JOIN rrhh.iluo_qualifications AS iq
                ON  iq.staff_id      = @operator_id
                AND iq.phase_type_id IS NULL
                AND (iq.expires_at IS NULL OR iq.expires_at > SYSUTCDATETIME())
            WHERE  mir.machine_id    = @machine_id
              AND  mir.phase_type_id IS NULL
            ORDER BY dbo.fn_iluo_level_rank(iq.level) DESC;

            -- nombre de máquina (columna genérica; ajustar si la tabla tiene otro campo)
            SELECT @nombre_maquina = CAST(@machine_id AS NVARCHAR(36))
            FROM   master.machines WHERE id = @machine_id;

            CLOSE cur_sesiones;
            DEALLOCATE cur_sesiones;

            -- ROLLBACK y mensaje de error claro en castellano
            DECLARE @msg NVARCHAR(500) =
                N'BLOQUEO ILUO: El operario "' + ISNULL(@nombre_operario, CAST(@operator_id AS NVARCHAR(36)))
                + N'" no tiene nivel suficiente para la máquina "' + ISNULL(@nombre_maquina, CAST(@machine_id AS NVARCHAR(36)))
                + N'". Nivel requerido: ' + ISNULL(@nivel_req_txt, '?')
                + N'. Nivel actual: ' + ISNULL(@nivel_actual_txt, 'NINGUNO')
                + N'. Contacte con RRHH para actualizar la cualificación ILUO.';

            RAISERROR (@msg, 16, 1);
            ROLLBACK TRANSACTION;
            RETURN;
        END

        FETCH NEXT FROM cur_sesiones INTO @session_id, @operator_id, @machine_id;
    END

    CLOSE cur_sesiones;
    DEALLOCATE cur_sesiones;
END;

GO

PRINT '  [OK] Trigger production.trg_oms_iluo_check creado';
PRINT '       Lógica: bloquea INSERT si operario no cumple nivel ILUO mínimo';
PRINT '       Bypass: SESSION_CONTEXT(security_level) >= 5';

GO

-- ============================================================================
-- SECCIÓN 5: VISTA rrhh.v_iluo_compliance_by_machine
--            Cobertura ILUO por máquina: operarios cualificados vs. requeridos
-- ============================================================================

PRINT '';
PRINT 'SECCIÓN 5: Creando vista rrhh.v_iluo_compliance_by_machine...';

BEGIN TRY
    IF OBJECT_ID('rrhh.v_iluo_compliance_by_machine', 'V') IS NOT NULL
        DROP VIEW rrhh.v_iluo_compliance_by_machine;
END TRY
BEGIN CATCH
    PRINT '  [WARN] No se pudo eliminar vista anterior: ' + ERROR_MESSAGE();
END CATCH

GO

CREATE VIEW rrhh.v_iluo_compliance_by_machine
AS
-- Vista de cumplimiento ILUO por máquina.
-- Muestra para cada máquina con requisito ILUO:
--   - El nivel mínimo requerido
--   - El número de operarios activos que lo cumplen
--   - El número de operarios activos que NO lo cumplen (o sin cualificación vigente)
WITH
-- Requisitos por máquina (uno por máquina, tomamos el genérico si existe)
requisitos AS (
    SELECT
        mir.machine_id,
        mir.minimum_level,
        mir.is_critical,
        mir.phase_type_id
    FROM master.machine_iluo_requirements AS mir
),
-- Operarios activos del sistema
operarios AS (
    SELECT id AS operator_id, full_name, company_id
    FROM   box00_adn.staff
    WHERE  is_active = 1
),
-- Cruce: por cada par (máquina, operario) se evalúa el cumplimiento
cumplimiento AS (
    SELECT
        r.machine_id,
        r.minimum_level,
        r.is_critical,
        o.operator_id,
        o.full_name,
        dbo.fn_check_operator_iluo(o.operator_id, r.machine_id, r.phase_type_id) AS cumple
    FROM   requisitos AS r
    CROSS JOIN operarios AS o
)
SELECT
    c.machine_id,
    c.minimum_level                         AS nivel_requerido,
    dbo.fn_iluo_level_rank(c.minimum_level) AS rango_requerido,
    c.is_critical,
    COUNT(*)                                AS total_operarios_activos,
    SUM(CASE WHEN c.cumple = 1 THEN 1 ELSE 0 END) AS operarios_cualificados,
    SUM(CASE WHEN c.cumple = 0 THEN 1 ELSE 0 END) AS operarios_sin_nivel,
    -- Ratio de cobertura (0.00–1.00)
    CAST(
        SUM(CASE WHEN c.cumple = 1 THEN 1.0 ELSE 0.0 END)
        / NULLIF(COUNT(*), 0)
    AS DECIMAL(5, 2))                       AS ratio_cobertura
FROM cumplimiento AS c
GROUP BY
    c.machine_id,
    c.minimum_level,
    c.is_critical;

GO

PRINT '  [OK] Vista rrhh.v_iluo_compliance_by_machine creada';
PRINT '       Columnas: machine_id, nivel_requerido, rango_requerido, is_critical,';
PRINT '                 total_operarios_activos, operarios_cualificados,';
PRINT '                 operarios_sin_nivel, ratio_cobertura';

GO

-- ============================================================================
-- RESUMEN FINAL
-- ============================================================================

PRINT '';
PRINT '============================================================================';
PRINT 'MIGRATION V232 — RESUMEN DE CAMBIOS APLICADOS:';
PRINT '  [1] TABLA    master.machine_iluo_requirements      — CREADA';
PRINT '  [2] FUNCIÓN  dbo.fn_iluo_level_rank                — CREADA';
PRINT '  [3] FUNCIÓN  dbo.fn_check_operator_iluo            — CREADA';
PRINT '  [4] TRIGGER  production.trg_oms_iluo_check         — CREADO';
PRINT '  [5] VISTA    rrhh.v_iluo_compliance_by_machine     — CREADA';
PRINT '============================================================================';
PRINT 'V232 COMPLETADA — Bloqueo ILUO activo en operator_machine_sessions.';
PRINT '============================================================================';
