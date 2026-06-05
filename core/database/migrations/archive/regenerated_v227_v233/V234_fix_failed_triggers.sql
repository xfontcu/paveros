-- ============================================================================
-- MIGRATION V234: FIX TRIGGERS/SP CON RAISERROR MULTI-LINEA
-- Fichero  : V234_fix_failed_triggers.sql
-- Version  : 1.0
-- Fecha    : 2026-05-09
--
-- PROPOSITO:
--   Recrear los 8 triggers/SP que fallaron al aplicar V228–V233 con el error
--   "Sintaxis incorrecta cerca de '+'" causado por RAISERROR con concatenacion
--   de cadenas literales en multiples lineas.
--
-- REGLA APLICADA EN TODOS LOS BLOQUES:
--   Cada RAISERROR usa EXACTAMENTE una de estas dos formas:
--   Forma A — literal en una sola linea:
--     RAISERROR(N'Mensaje completo en una linea.', 16, 1);
--   Forma B — variable construida antes del RAISERROR:
--     DECLARE @msg NVARCHAR(2000) = CONCAT(N'Parte1 ', N'Parte2');
--     RAISERROR(@msg, 16, 1);
--   NUNCA se usa concatenacion con '+' como argumento directo de RAISERROR.
--
-- OBJETOS RECREADOS:
--   1. materials.trg_mlc_descuenta_stock          (V228 AFTER INSERT)
--   2. engineering.trg_wiv_immutability_and_current (V229 AFTER UPDATE)
--   3. engineering.trg_wiv_no_delete_published    (V229 INSTEAD OF DELETE)
--   4. production.sp_detect_and_close_zombie_sessions (V231 SP)
--   5. production.trg_oms_iluo_check              (V232 AFTER INSERT)
--   6. production.trg_oms_iluo_check_update       (V232 AFTER UPDATE)
--   7. production.trg_oms_checkout_reason_enforcement (V233 AFTER UPDATE)
--   8. production.trg_oms_block_machine_acr_pending (V233 AFTER INSERT)
--
-- DEPENDENCIAS:
--   V228–V233 deben estar aplicadas (tablas y columnas ya existen).
--   Este fichero solo recrea los objetos de codigo (triggers y SP).
-- ============================================================================

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

PRINT '============================================================================';
PRINT 'MIGRATION V234: FIX TRIGGERS/SP CON RAISERROR MULTI-LINEA';
PRINT 'Fecha: 2026-05-09';
PRINT '============================================================================';
PRINT '';

-- ============================================================================
-- BLOQUE 1: materials.trg_mlc_descuenta_stock (V228)
--
-- Tabla  : materials.material_lot_consumption AFTER INSERT
-- Logica : UPDLOCK+HOLDLOCK para evitar race-condition de stock negativo.
--          Si quantity_remaining quedaria negativo → ROLLBACK + error.
--          UPDATE quantity_remaining; si queda en 0 y estaba 'approved' → 'consumed'.
--          INSERT en maintenance.audit_ledger (STOCK_CONSUMED).
-- FIX    : RAISERROR con mensaje directo en una sola linea (sin '+' multi-linea).
-- ============================================================================

PRINT 'BLOQUE 1: Recreando materials.trg_mlc_descuenta_stock...';

BEGIN TRY
    IF OBJECT_ID('materials.trg_mlc_descuenta_stock', 'TR') IS NOT NULL
        DROP TRIGGER materials.trg_mlc_descuenta_stock;
END TRY
BEGIN CATCH
    PRINT '  [WARN] No se pudo eliminar trigger previo: ' + ERROR_MESSAGE();
END CATCH;
GO

CREATE TRIGGER materials.trg_mlc_descuenta_stock
ON materials.material_lot_consumption
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    -- UPDLOCK + HOLDLOCK: serializa consumos concurrentes sobre el mismo lote.
    -- Sin esto, dos transacciones concurrentes podrian verificar el mismo saldo
    -- positivo y ambas pasar, generando stock negativo.
    IF EXISTS (
        SELECT 1
        FROM inserted AS i
        INNER JOIN materials.material_lots AS ml WITH (UPDLOCK, HOLDLOCK)
            ON ml.id = i.material_lot_id
        WHERE i.reverted = 0
          AND (ml.quantity_remaining - i.quantity_consumed) < 0
    )
    BEGIN
        -- FIX: RAISERROR en una sola linea, sin concatenacion '+' multi-linea
        RAISERROR(N'Stock insuficiente en el lote de material: quantity_remaining quedaria negativo. Verifique la cantidad disponible antes de registrar el consumo.', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END

    -- Descontar quantity_consumed de quantity_remaining.
    -- Si el stock llega a 0 y el lote estaba aprobado, marcarlo como 'consumed'.
    UPDATE ml
    SET
        ml.quantity_remaining = ml.quantity_remaining - i.quantity_consumed,
        ml.updated_at         = SYSUTCDATETIME(),
        ml.status             = CASE
                                    WHEN (ml.quantity_remaining - i.quantity_consumed) = 0
                                         AND ml.status = 'approved'
                                    THEN 'consumed'
                                    ELSE ml.status
                                END
    FROM materials.material_lots AS ml
    INNER JOIN inserted AS i ON ml.id = i.material_lot_id
    WHERE i.reverted = 0;

    -- Auditoria del consumo en maintenance.audit_ledger
    INSERT INTO maintenance.audit_ledger
        (table_name, record_id, action, new_values, performed_by, performed_at,
         company_id, is_active, created_at, modified_at)
    SELECT
        'materials.material_lots',
        i.material_lot_id,
        'STOCK_CONSUMED',
        CONCAT(
            '{"quantity_consumed":', CAST(i.quantity_consumed AS NVARCHAR(10)),
            ',"entity_type":"', i.consumed_in_entity_type,
            '","entity_id":"', CAST(i.consumed_in_entity_id AS NVARCHAR(36)), '"}'
        ),
        ISNULL(TRY_CAST(SESSION_CONTEXT(N'user_id') AS UNIQUEIDENTIFIER),
               '00000000-0000-0000-0000-000000000000'),
        SYSUTCDATETIME(),
        ml.company_id,
        1,
        SYSUTCDATETIME(),
        SYSUTCDATETIME()
    FROM inserted AS i
    INNER JOIN materials.material_lots AS ml ON ml.id = i.material_lot_id
    WHERE i.reverted = 0;
END;
GO

PRINT '  [OK] Trigger materials.trg_mlc_descuenta_stock recreado (RAISERROR en linea unica).';
GO

-- ============================================================================
-- BLOQUE 2: engineering.trg_wiv_immutability_and_current (V229)
--
-- Tabla  : engineering.work_instruction_versions AFTER UPDATE
-- Logica : Guarda TRIGGER_NESTLEVEL() > 1 RETURN.
--          Regla 1: si content_html/content_md/file_path/file_checksum_sha256
--                   cambia con released_at IS NOT NULL → ROLLBACK + error.
--          Regla 2: si is_current pasa a 1, desmarcar otras versiones de la
--                   misma instruccion y registrar su obsoleted_at.
-- FIX    : RAISERROR con variable @msg declarada antes (Forma B).
-- ============================================================================

PRINT 'BLOQUE 2: Recreando engineering.trg_wiv_immutability_and_current...';

BEGIN TRY
    IF OBJECT_ID('engineering.trg_wiv_immutability_and_current', 'TR') IS NOT NULL
        DROP TRIGGER engineering.trg_wiv_immutability_and_current;
END TRY
BEGIN CATCH
    PRINT '  [WARN] No se pudo eliminar trigger previo: ' + ERROR_MESSAGE();
END CATCH;
GO

CREATE TRIGGER engineering.trg_wiv_immutability_and_current
ON engineering.work_instruction_versions
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    -- Guarda anti-recursividad: si llamado desde otro trigger, salir.
    IF TRIGGER_NESTLEVEL() > 1 RETURN;

    -- ------------------------------------------------------------------
    -- REGLA 1: Inmutabilidad de versiones publicadas.
    -- Los campos de contenido y referencia de fichero son inmutables
    -- una vez que released_at IS NOT NULL.
    -- ------------------------------------------------------------------
    IF UPDATE(content_html) OR UPDATE(content_md)
       OR UPDATE(file_path) OR UPDATE(file_checksum_sha256)
    BEGIN
        IF EXISTS (
            SELECT 1
            FROM inserted i
            INNER JOIN deleted  d ON i.id = d.id
            WHERE d.released_at IS NOT NULL
              AND (
                    ISNULL(i.content_html,        N'') <> ISNULL(d.content_html,        N'')
                 OR ISNULL(i.content_md,          N'') <> ISNULL(d.content_md,          N'')
                 OR ISNULL(i.file_path,           N'') <> ISNULL(d.file_path,           N'')
                 OR ISNULL(i.file_checksum_sha256,N'') <> ISNULL(d.file_checksum_sha256,N'')
              )
        )
        BEGIN
            -- FIX: variable declarada antes del RAISERROR
            DECLARE @msg_inmutable NVARCHAR(2000) = N'Version publicada inmutable. No se puede modificar content_html, content_md, file_path ni file_checksum_sha256 una vez que released_at tiene valor. Cree una nueva version.';
            RAISERROR(@msg_inmutable, 16, 1);
            ROLLBACK TRANSACTION;
            RETURN;
        END
    END

    -- ------------------------------------------------------------------
    -- REGLA 2: Solo una version vigente por instruccion.
    -- Si alguna fila actualizada pasa a is_current=1, desmarcar las demas
    -- versiones de esa instruccion y registrar su obsoleted_at.
    -- ------------------------------------------------------------------
    IF UPDATE(is_current)
    BEGIN
        UPDATE wiv
        SET    wiv.is_current   = 0,
               wiv.obsoleted_at = SYSUTCDATETIME()
        FROM   engineering.work_instruction_versions wiv
        INNER JOIN (
            SELECT DISTINCT instruction_id
            FROM   inserted
            WHERE  is_current = 1
        ) AS nuevas_vigentes ON wiv.instruction_id = nuevas_vigentes.instruction_id
        -- Excluir las filas que acaban de marcarse como vigentes
        WHERE  wiv.id NOT IN (SELECT id FROM inserted WHERE is_current = 1)
          AND  wiv.is_current = 1;
    END
END;
GO

PRINT '  [OK] Trigger engineering.trg_wiv_immutability_and_current recreado.';
GO

-- ============================================================================
-- BLOQUE 3: engineering.trg_wiv_no_delete_published (V229)
--
-- Tabla  : engineering.work_instruction_versions INSTEAD OF DELETE
-- Logica : Si alguna fila borrada tiene released_at IS NOT NULL → ROLLBACK + error.
--          Si todas son borradores (released_at IS NULL) → DELETE real.
-- FIX    : RAISERROR con variable @msg declarada antes (Forma B).
-- ============================================================================

PRINT 'BLOQUE 3: Recreando engineering.trg_wiv_no_delete_published...';

BEGIN TRY
    IF OBJECT_ID('engineering.trg_wiv_no_delete_published', 'TR') IS NOT NULL
        DROP TRIGGER engineering.trg_wiv_no_delete_published;
END TRY
BEGIN CATCH
    PRINT '  [WARN] No se pudo eliminar trigger previo: ' + ERROR_MESSAGE();
END CATCH;
GO

CREATE TRIGGER engineering.trg_wiv_no_delete_published
ON engineering.work_instruction_versions
INSTEAD OF DELETE
AS
BEGIN
    SET NOCOUNT ON;

    -- Si alguna fila borrada tiene released_at NOT NULL, cancelar toda la operacion.
    IF EXISTS (
        SELECT 1 FROM deleted WHERE released_at IS NOT NULL
    )
    BEGIN
        -- FIX: variable declarada antes del RAISERROR
        DECLARE @msg_nodelete NVARCHAR(2000) = N'No se puede eliminar una version de instruccion ya publicada (released_at IS NOT NULL). Las versiones publicadas son inmutables. Marque la instruccion como obsoleta si ya no aplica.';
        RAISERROR(@msg_nodelete, 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END

    -- Solo llegar aqui si TODAS las filas son borradores (released_at IS NULL).
    DELETE wiv
    FROM   engineering.work_instruction_versions wiv
    INNER JOIN deleted d ON wiv.id = d.id;
END;
GO

PRINT '  [OK] Trigger engineering.trg_wiv_no_delete_published recreado.';
GO

-- ============================================================================
-- BLOQUE 4: production.sp_detect_and_close_zombie_sessions (V231)
--
-- SP sin parametros.
-- SET XACT_ABORT ON + BEGIN TRY/CATCH + BEGIN TRAN/COMMIT/ROLLBACK.
-- Detecta sesiones con ended_at IS NULL cuyo ultimo heartbeat supero el umbral
-- o que nunca tuvieron heartbeat y llevan mas de timeout_seconds abiertas.
-- Cierra con: ended_at calculado, is_zombie=1, zombie_detected_at,
--             zombie_closed_by_system=1, checkout_reason_id=ZOMBIE_TIMEOUT.
-- INSERT en maintenance.audit_ledger (SESSION_ZOMBIE_CLOSED).
-- Devuelve recuento de cierres.
-- FIX    : RAISERROR con variable @msg declarada antes (Forma B).
-- ============================================================================

PRINT 'BLOQUE 4: Recreando production.sp_detect_and_close_zombie_sessions...';

BEGIN TRY
    IF OBJECT_ID('production.sp_detect_and_close_zombie_sessions', 'P') IS NOT NULL
        DROP PROCEDURE production.sp_detect_and_close_zombie_sessions;
END TRY
BEGIN CATCH
    PRINT '  [WARN] No se pudo eliminar SP previo: ' + ERROR_MESSAGE();
END CATCH;
GO

CREATE PROCEDURE production.sp_detect_and_close_zombie_sessions
AS
/*
  Procedimiento: production.sp_detect_and_close_zombie_sessions
  Parametros   : ninguno
  Proposito    : Detectar sesiones "zombie" (abiertas sin heartbeat dentro del
                 umbral configurado por sesion) y cerrarlas en una transaccion
                 atomica. Cada cierre queda auditado en maintenance.audit_ledger.
  Retorna      : resultado SELECT con recuento de sesiones cerradas.
  Uso tipico   : llamar desde SQL Server Agent Job cada 30 segundos
                 (PAVERBD_DETECT_ZOMBIE_SESSIONS).
  Recreado en  : V234 (fix RAISERROR multi-linea)

  ATOMICIDAD:
    SET XACT_ABORT ON garantiza rollback automatico si cualquier sentencia
    falla dentro de la transaccion explicita.

  SEGURIDAD ended_at:
    ended_at = CASE
                 WHEN last_heartbeat_at IS NOT NULL
                  AND last_heartbeat_at >= started_at THEN last_heartbeat_at
                 ELSE @ahora
               END
    Garantiza ended_at >= started_at (respeta CK_oms_checkout_gte_checkin).

  AUDITORIA:
    maintenance.audit_ledger — tabla canonica verificada.
    Firma: table_name, record_id, action, new_values, performed_by,
           performed_at, company_id, is_active, created_at, modified_at.
*/
SET NOCOUNT ON;
SET XACT_ABORT ON;

DECLARE @zombies_cerradas   INT             = 0;
DECLARE @zombie_reason_id   UNIQUEIDENTIFIER;
DECLARE @ahora              DATETIME2       = SYSUTCDATETIME();

BEGIN TRY

    -- Obtener ID del motivo ZOMBIE_TIMEOUT (V233 garantiza que existe)
    SELECT @zombie_reason_id = id
    FROM   production.checkout_reason_codes
    WHERE  code = N'ZOMBIE_TIMEOUT';

    IF @zombie_reason_id IS NULL
    BEGIN
        -- FIX: variable declarada antes del RAISERROR
        DECLARE @msg_zombie NVARCHAR(2000) = N'[sp_detect_zombie] Codigo ZOMBIE_TIMEOUT no encontrado en checkout_reason_codes. Asegurese de que V233 esta aplicada antes de ejecutar este SP.';
        RAISERROR(@msg_zombie, 16, 1);
        RETURN;
    END

    -- ----------------------------------------------------------------
    -- PASO 1: Detectar — identificar sesiones zombie en tabla temporal
    -- ----------------------------------------------------------------
    CREATE TABLE #zombies_detectadas (
        session_id              UNIQUEIDENTIFIER NOT NULL,
        operator_id             UNIQUEIDENTIFIER NOT NULL,
        machine_id              UNIQUEIDENTIFIER NOT NULL,
        company_id              UNIQUEIDENTIFIER NULL,
        started_at              DATETIME2        NOT NULL,
        last_heartbeat_at       DATETIME2        NULL,
        -- ended_at calculado respetando CK_oms_checkout_gte_checkin
        ended_at_calculado      DATETIME2        NOT NULL
    );

    INSERT INTO #zombies_detectadas (
        session_id, operator_id, machine_id, company_id,
        started_at, last_heartbeat_at, ended_at_calculado
    )
    SELECT
        oms.id,
        oms.operator_id,
        oms.machine_id,
        oms.company_id,
        oms.started_at,
        oms.last_heartbeat_at,
        -- Si last_heartbeat_at es valido y >= started_at → usarlo como ended_at
        -- Si no → usar @ahora
        CASE
            WHEN oms.last_heartbeat_at IS NOT NULL
             AND oms.last_heartbeat_at >= oms.started_at
            THEN oms.last_heartbeat_at
            ELSE @ahora
        END AS ended_at_calculado
    FROM  production.operator_machine_sessions oms
    WHERE oms.ended_at   IS NULL
      AND oms.is_zombie  = 0
      AND (
            -- Caso A: hay heartbeats pero el ultimo supero el timeout
            (    oms.last_heartbeat_at IS NOT NULL
             AND oms.last_heartbeat_at < DATEADD(SECOND, -oms.heartbeat_timeout_seconds, @ahora)
            )
            OR
            -- Caso B: nunca hubo heartbeat y la sesion lleva mas de timeout_seconds abierta
            (    oms.last_heartbeat_at IS NULL
             AND oms.started_at < DATEADD(SECOND, -oms.heartbeat_timeout_seconds, @ahora)
            )
          );

    SET @zombies_cerradas = @@ROWCOUNT;

    IF @zombies_cerradas > 0
    BEGIN

        BEGIN TRANSACTION;

            -- ----------------------------------------------------------------
            -- PASO 2: Cerrar — marcar y cerrar las sesiones zombie
            -- ----------------------------------------------------------------
            UPDATE oms
            SET
                oms.is_zombie               = 1,
                oms.zombie_detected_at      = @ahora,
                oms.zombie_closed_by_system = 1,
                oms.ended_at                = z.ended_at_calculado,
                oms.operator_checkout_at    = z.ended_at_calculado,
                oms.checkout_reason_id      = @zombie_reason_id
            FROM  production.operator_machine_sessions oms
            INNER JOIN #zombies_detectadas z ON z.session_id = oms.id;

            -- ----------------------------------------------------------------
            -- PASO 3: Auditar — registrar en maintenance.audit_ledger
            -- Firma canonica verificada:
            --   table_name, record_id, action, new_values, performed_by,
            --   performed_at, company_id, is_active, created_at, modified_at
            -- ----------------------------------------------------------------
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
                z.session_id,
                N'SESSION_ZOMBIE_CLOSED',
                CONCAT(
                    N'{"session_id":"',           CAST(z.session_id AS NVARCHAR(36)),
                    N'","operator_id":"',          CAST(z.operator_id AS NVARCHAR(36)),
                    N'","machine_id":"',           CAST(z.machine_id  AS NVARCHAR(36)),
                    N'","last_heartbeat_at":"',
                        ISNULL(CONVERT(NVARCHAR(30), z.last_heartbeat_at, 126), N'null'),
                    N'","ended_at_aplicado":"',
                        CONVERT(NVARCHAR(30), z.ended_at_calculado, 126),
                    N'","closed_at":"',            CONVERT(NVARCHAR(30), @ahora, 126),
                    N'"}'
                ),
                ISNULL(CAST(SESSION_CONTEXT(N'user_id') AS UNIQUEIDENTIFIER),
                       '00000000-0000-0000-0000-000000000000'),
                @ahora,
                z.company_id,
                1,
                @ahora,
                @ahora
            FROM #zombies_detectadas z;

        COMMIT TRANSACTION;

    END

    DROP TABLE #zombies_detectadas;

    -- Devolver recuento para que el Agent Job pueda loguearlo
    SELECT @zombies_cerradas AS zombies_cerradas;

    IF @zombies_cerradas > 0
        PRINT '[sp_detect_zombie] Sesiones zombie cerradas: '
              + CAST(@zombies_cerradas AS NVARCHAR(10));
    ELSE
        PRINT '[sp_detect_zombie] Ninguna sesion zombie detectada.';

END TRY
BEGIN CATCH

    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    IF OBJECT_ID('tempdb..#zombies_detectadas') IS NOT NULL
        DROP TABLE #zombies_detectadas;

    PRINT '[ERROR] sp_detect_and_close_zombie_sessions: ' + ERROR_MESSAGE();
    THROW;

END CATCH;
GO

PRINT '  [OK] SP production.sp_detect_and_close_zombie_sessions recreado.';
GO

-- ============================================================================
-- BLOQUE 5: production.trg_oms_iluo_check (V232) — AFTER INSERT
--
-- Tabla  : production.operator_machine_sessions AFTER INSERT
-- Logica : Set-based con CTE violaciones (sin cursor).
--          Bypass por SESSION_CONTEXT('security_level') >= 5 + bypass_reason.
--          Si bypass sin bypass_reason → ROLLBACK + error.
--          Audit en maintenance.audit_ledger (ILUO_BLOCKED o ILUO_BYPASS_BY_ADMIN).
--          Mensaje de error incluye first_name + last_name (no full_name)
--          y m.name + m.asset_code (no machine_code).
-- FIX    : RAISERROR con variable @msg declarada antes.
--          Concatenaciones en SELECT para new_values son inline (no argumento
--          de RAISERROR directamente).
-- ============================================================================

PRINT 'BLOQUE 5: Recreando production.trg_oms_iluo_check (AFTER INSERT)...';

BEGIN TRY
    IF OBJECT_ID('production.trg_oms_iluo_check', 'TR') IS NOT NULL
        DROP TRIGGER production.trg_oms_iluo_check;
END TRY
BEGIN CATCH
    PRINT '  [WARN] No se pudo eliminar trigger previo: ' + ERROR_MESSAGE();
END CATCH;
GO

CREATE TRIGGER production.trg_oms_iluo_check
ON production.operator_machine_sessions
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;

    -- -----------------------------------------------------------------------
    -- Leer contexto de sesion con proteccion frente a NULL.
    -- Bypass SOLO si security_level >= 5 Y bypass_reason esta presente.
    -- -----------------------------------------------------------------------
    DECLARE @security_level INT =
        CAST(ISNULL(SESSION_CONTEXT(N'security_level'), N'0') AS INT);

    DECLARE @bypass_reason NVARCHAR(500) =
        CAST(SESSION_CONTEXT(N'bypass_reason') AS NVARCHAR(500));

    IF @security_level >= 5 AND @bypass_reason IS NULL
    BEGIN
        -- FIX: RAISERROR en una sola linea
        RAISERROR(N'Bypass de ILUO requiere SESSION_CONTEXT(''bypass_reason''). Establezca el motivo antes de la operacion.', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END

    -- -----------------------------------------------------------------------
    -- Identificar violaciones en modo set-based (sin cursor).
    -- VERIFICADO: first_name + last_name (no full_name), asset_code (no machine_code).
    -- Solo procesar filas con requisito generico configurado (mir.id IS NOT NULL).
    -- -----------------------------------------------------------------------
    ;WITH violaciones AS (
        SELECT
            i.id                                                             AS session_id,
            i.operator_id,
            i.machine_id,
            i.company_id                                                     AS session_company_id,
            -- VERIFICADO: box00_adn.staff no tiene full_name
            s.first_name + N' ' + s.last_name                               AS operario_nombre,
            m.name                                                           AS maquina_nombre,
            -- VERIFICADO: columna real es asset_code
            m.asset_code                                                     AS maquina_codigo,
            mir.minimum_level                                                AS nivel_requerido
        FROM inserted                                    AS i
        INNER JOIN box00_adn.staff                       AS s   ON s.id  = i.operator_id
        INNER JOIN master.machines                       AS m   ON m.id  = i.machine_id
        LEFT  JOIN master.machine_iluo_requirements      AS mir ON mir.machine_id     = i.machine_id
                                                               AND mir.phase_type_id IS NULL
        WHERE mir.id IS NOT NULL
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
            -- Auditar cada violacion bypasseada en maintenance.audit_ledger
            INSERT INTO maintenance.audit_ledger (
                table_name, record_id, action, new_values, performed_by,
                performed_at, company_id, is_active, created_at, modified_at
            )
            SELECT
                N'production.operator_machine_sessions',
                v.session_id,
                N'ILUO_BYPASS_BY_ADMIN',
                N'{"operario":"'       + v.operario_nombre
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

            -- FIX: subconsulta no permitida en PRINT, usar variable
            DECLARE @cnt_bypassed_ins INT = (SELECT COUNT(*) FROM #violaciones_ins);
            DECLARE @msg_audit_ins NVARCHAR(500) = N'  [AUDIT] Bypass ILUO registrado en maintenance.audit_ledger para ' + CAST(@cnt_bypassed_ins AS NVARCHAR(10)) + N' sesiones.';
            PRINT @msg_audit_ins;
        END
        ELSE
        BEGIN
            -- ===============================================================
            -- RAMA B: Bloqueo — auditar intento y revertir transaccion
            -- ===============================================================

            -- Auditar el intento bloqueado en maintenance.audit_ledger
            INSERT INTO maintenance.audit_ledger (
                table_name, record_id, action, new_values, performed_by,
                performed_at, company_id, is_active, created_at, modified_at
            )
            SELECT
                N'production.operator_machine_sessions',
                v.session_id,
                N'ILUO_BLOCKED',
                N'{"operario":"'       + v.operario_nombre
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

            -- FIX: construir mensaje ANTES del RAISERROR, no como argumento concatenado
            DECLARE @msg_iluo_ins NVARCHAR(2000) =
                N'BLOQUEADO POR ILUO. Operarios sin nivel requerido: '
                + (
                    SELECT STRING_AGG(
                        v.operario_nombre
                        + N' en maquina ' + v.maquina_nombre
                        + N' (' + v.maquina_codigo + N')',
                        N'; '
                    )
                    FROM #violaciones_ins AS v
                  );
            SET @msg_iluo_ins = @msg_iluo_ins + N'. Contacte con RRHH para actualizar la cualificacion ILUO.';

            DROP TABLE IF EXISTS #violaciones_ins;

            ROLLBACK TRANSACTION;
            RAISERROR(@msg_iluo_ins, 16, 1);
            RETURN;
        END
    END

    DROP TABLE IF EXISTS #violaciones_ins;
END;
GO

PRINT '  [OK] Trigger production.trg_oms_iluo_check (AFTER INSERT) recreado.';
GO

-- ============================================================================
-- BLOQUE 6: production.trg_oms_iluo_check_update (V232) — AFTER UPDATE
--
-- Tabla  : production.operator_machine_sessions AFTER UPDATE
-- Logica : Misma logica que BLOQUE 5 pero solo cuando UPDATE(operator_id).
--          Filtra ademas por d.operator_id <> i.operator_id para procesar
--          solo las filas donde realmente cambio el operario.
-- FIX    : RAISERROR con variable @msg declarada antes.
-- ============================================================================

PRINT 'BLOQUE 6: Recreando production.trg_oms_iluo_check_update (AFTER UPDATE)...';

BEGIN TRY
    IF OBJECT_ID('production.trg_oms_iluo_check_update', 'TR') IS NOT NULL
        DROP TRIGGER production.trg_oms_iluo_check_update;
END TRY
BEGIN CATCH
    PRINT '  [WARN] No se pudo eliminar trigger previo: ' + ERROR_MESSAGE();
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
    -- Contexto de sesion con proteccion frente a NULL
    -- -----------------------------------------------------------------------
    DECLARE @security_level INT =
        CAST(ISNULL(SESSION_CONTEXT(N'security_level'), N'0') AS INT);

    DECLARE @bypass_reason NVARCHAR(500) =
        CAST(SESSION_CONTEXT(N'bypass_reason') AS NVARCHAR(500));

    IF @security_level >= 5 AND @bypass_reason IS NULL
    BEGIN
        -- FIX: RAISERROR en una sola linea
        RAISERROR(N'Bypass de ILUO requiere SESSION_CONTEXT(''bypass_reason''). Establezca el motivo antes de la operacion.', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END

    -- -----------------------------------------------------------------------
    -- Identificar filas donde operator_id cambio y violan ILUO (set-based).
    -- VERIFICADO: first_name + last_name (no full_name), asset_code (no machine_code).
    -- -----------------------------------------------------------------------
    ;WITH violaciones AS (
        SELECT
            i.id                                                              AS session_id,
            i.operator_id,
            i.machine_id,
            i.company_id                                                      AS session_company_id,
            -- VERIFICADO: no full_name
            s.first_name + N' ' + s.last_name                                AS operario_nombre,
            m.name                                                            AS maquina_nombre,
            -- VERIFICADO: asset_code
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
                table_name, record_id, action, new_values, performed_by,
                performed_at, company_id, is_active, created_at, modified_at
            )
            SELECT
                N'production.operator_machine_sessions',
                v.session_id,
                N'ILUO_BYPASS_BY_ADMIN',
                N'{"operario":"'       + v.operario_nombre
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
                table_name, record_id, action, new_values, performed_by,
                performed_at, company_id, is_active, created_at, modified_at
            )
            SELECT
                N'production.operator_machine_sessions',
                v.session_id,
                N'ILUO_BLOCKED',
                N'{"operario":"'       + v.operario_nombre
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

            -- FIX: construir mensaje ANTES del RAISERROR
            DECLARE @msg_iluo_upd NVARCHAR(2000) =
                N'BLOQUEADO POR ILUO (UPDATE). Operarios sin nivel requerido: '
                + (
                    SELECT STRING_AGG(
                        v.operario_nombre
                        + N' en maquina ' + v.maquina_nombre
                        + N' (' + v.maquina_codigo + N')',
                        N'; '
                    )
                    FROM #violaciones_upd AS v
                  );
            SET @msg_iluo_upd = @msg_iluo_upd + N'. Contacte con RRHH para actualizar la cualificacion ILUO.';

            DROP TABLE IF EXISTS #violaciones_upd;

            ROLLBACK TRANSACTION;
            RAISERROR(@msg_iluo_upd, 16, 1);
            RETURN;
        END
    END

    DROP TABLE IF EXISTS #violaciones_upd;
END;
GO

PRINT '  [OK] Trigger production.trg_oms_iluo_check_update (AFTER UPDATE) recreado.';
GO

-- ============================================================================
-- BLOQUE 7: production.trg_oms_checkout_reason_enforcement (V233) — AFTER UPDATE
--
-- Tabla  : production.operator_machine_sessions AFTER UPDATE
-- Regla 1 (bloquea): si EXISTS (inserted WHERE ended_at IS NOT NULL AND
--          checkout_reason_id IS NULL) → ROLLBACK + RAISERROR.
-- Regla 2 (no bloquea): si reason.requires_root_cause=1 y
--          root_cause_analysis_id IS NULL → INSERT alerta en audit_ledger.
-- Regla 3 (no bloquea): si reason.generates_predictive_signal=1 →
--          INSERT en predictive_signals_queue.
-- FIX    : RAISERROR en una sola linea (Forma A).
-- ============================================================================

PRINT 'BLOQUE 7: Recreando production.trg_oms_checkout_reason_enforcement...';

BEGIN TRY
    IF OBJECT_ID('production.trg_oms_checkout_reason_enforcement', 'TR') IS NOT NULL
        DROP TRIGGER production.trg_oms_checkout_reason_enforcement;
END TRY
BEGIN CATCH
    PRINT '  [WARN] No se pudo eliminar trigger previo: ' + ERROR_MESSAGE();
END CATCH;
GO

CREATE TRIGGER production.trg_oms_checkout_reason_enforcement
ON production.operator_machine_sessions
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    -- ----------------------------------------------------------------
    -- REGLA 1 (siempre, no solo cuando ended_at cambia):
    -- Bloquear cualquier UPDATE que deje la sesion con ended_at NOT NULL
    -- pero checkout_reason_id NULL.
    -- Cubre: cierre sin motivo + borrado manual de checkout_reason_id.
    -- ----------------------------------------------------------------
    IF EXISTS (
        SELECT 1
        FROM inserted i
        WHERE i.ended_at IS NOT NULL
          AND i.checkout_reason_id IS NULL
    )
    BEGIN
        -- FIX: RAISERROR en una sola linea
        RAISERROR(N'No se puede dejar una sesion cerrada sin motivo de cierre (checkout_reason_id). Use NORMAL_END para cierres de jornada normales.', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END

    -- ----------------------------------------------------------------
    -- REGLA 2: Si el motivo exige ACR y no tiene ACR -> alerta en
    -- maintenance.audit_ledger. No bloquea, solo registra.
    -- VERIFICADO: columnas canonicas de maintenance.audit_ledger.
    -- ----------------------------------------------------------------
    BEGIN TRY
        INSERT INTO maintenance.audit_ledger (
            table_name, record_id, action, new_values, performed_by,
            performed_at, company_id, is_active, created_at, modified_at
        )
        SELECT
            N'production.operator_machine_sessions',
            i.id,
            N'CHECKOUT_REASON_REQUIRES_ACR_PENDING',
            CONCAT(
                N'{"checkout_reason_id":"',   CAST(i.checkout_reason_id AS NVARCHAR(36)),
                N'","reason_code":"',          crc.code,
                N'","machine_id":"',           CAST(i.machine_id        AS NVARCHAR(36)),
                N'","operator_id":"',          ISNULL(CAST(i.operator_id AS NVARCHAR(36)), N'null'),
                N'","ended_at":"',             ISNULL(CONVERT(NVARCHAR(30), i.ended_at, 126), N'null'),
                N'"}'
            ),
            ISNULL(i.operator_id,
                   CAST('00000000-0000-0000-0000-000000000000' AS UNIQUEIDENTIFIER)),
            SYSUTCDATETIME(),
            i.company_id,
            1,
            SYSUTCDATETIME(),
            SYSUTCDATETIME()
        FROM inserted i
        INNER JOIN deleted d ON d.id = i.id
        INNER JOIN production.checkout_reason_codes crc
               ON crc.id = i.checkout_reason_id
        WHERE i.ended_at IS NOT NULL
          AND crc.requires_root_cause = 1
          AND i.root_cause_analysis_id IS NULL;
    END TRY
    BEGIN CATCH
        -- El fallo en la alerta no aborta el cierre de sesion
        PRINT N'ADVERTENCIA: Fallo al registrar alerta ACR en maintenance.audit_ledger: '
              + ERROR_MESSAGE();
    END CATCH;

    -- ----------------------------------------------------------------
    -- REGLA 3: Si el motivo genera senal predictiva →
    -- INSERT en production.predictive_signals_queue.
    -- ----------------------------------------------------------------
    BEGIN TRY
        INSERT INTO production.predictive_signals_queue (
            session_id,
            reason_code_id,
            machine_id,
            signal_timestamp,
            notes
        )
        SELECT
            i.id,
            i.checkout_reason_id,
            i.machine_id,
            i.ended_at,
            CONCAT(
                N'Senal predictiva generada al cerrar sesion. ',
                N'Codigo: ',    crc.code,
                N' | Categoria: ', crc.category,
                N' | Severidad: ', CAST(crc.severity AS NVARCHAR(2))
            )
        FROM inserted i
        INNER JOIN deleted d ON d.id = i.id
        INNER JOIN production.checkout_reason_codes crc
               ON crc.id = i.checkout_reason_id
        WHERE i.ended_at IS NOT NULL
          AND crc.generates_predictive_signal = 1;
    END TRY
    BEGIN CATCH
        -- No bloqueante: la senal predictiva es un enriquecimiento
        PRINT N'ADVERTENCIA: Fallo al encolar senal predictiva: ' + ERROR_MESSAGE();
    END CATCH;
END;
GO

PRINT '  [OK] Trigger production.trg_oms_checkout_reason_enforcement recreado.';
GO

-- ============================================================================
-- BLOQUE 8: production.trg_oms_block_machine_acr_pending (V233) — AFTER INSERT
--
-- Tabla  : production.operator_machine_sessions AFTER INSERT
-- Logica : Para cada fila inserted, buscar la ultima sesion cerrada de la
--          misma machine_id (ORDER BY ended_at DESC).
--          Si tiene checkout_reason con requires_root_cause=1 y
--          root_cause_analysis_id IS NULL → ROLLBACK + RAISERROR.
--          Bypass por SESSION_CONTEXT(security_level) >= 5 + audit log.
-- FIX    : RAISERROR con variable @msg_blk construida con CONCAT antes (Forma B).
-- ============================================================================

PRINT 'BLOQUE 8: Recreando production.trg_oms_block_machine_acr_pending...';

BEGIN TRY
    IF OBJECT_ID('production.trg_oms_block_machine_acr_pending', 'TR') IS NOT NULL
        DROP TRIGGER production.trg_oms_block_machine_acr_pending;
END TRY
BEGIN CATCH
    PRINT '  [WARN] No se pudo eliminar trigger previo (4b): ' + ERROR_MESSAGE();
END CATCH;
GO

CREATE TRIGGER production.trg_oms_block_machine_acr_pending
ON production.operator_machine_sessions
AFTER INSERT
AS
/*
  Trigger  : trg_oms_block_machine_acr_pending
  Evento   : AFTER INSERT en production.operator_machine_sessions
  Proposito: Implementar el BLOQUEO de reinicio de maquina cuando existe un
             ACR (Analisis de Causa Raiz) pendiente en la sesion anterior
             de esa maquina (Biblia Mecanizados §7).
  Bypass   : SESSION_CONTEXT(N'security_level') >= 5 (nivel supervisor+).
             El bypass queda registrado en maintenance.audit_ledger.
  Recreado en: V234 (fix RAISERROR multi-linea)
*/
BEGIN
    SET NOCOUNT ON;

    DECLARE @security_level INT
          = CAST(ISNULL(SESSION_CONTEXT(N'security_level'), 0) AS INT);

    DECLARE @new_session_id  UNIQUEIDENTIFIER;
    DECLARE @machine_id      UNIQUEIDENTIFIER;
    DECLARE @operator_id     UNIQUEIDENTIFIER;
    DECLARE @company_id_ins  UNIQUEIDENTIFIER;

    DECLARE @prev_session_id   UNIQUEIDENTIFIER;
    DECLARE @prev_ended_at     DATETIME2;
    DECLARE @prev_reason_code  NVARCHAR(20);
    DECLARE @prev_reason_label NVARCHAR(200);
    DECLARE @machine_name      NVARCHAR(300);
    DECLARE @msg_blk           NVARCHAR(2000);

    -- Cursor sobre filas insertadas (soporta batch insert)
    DECLARE cur_inserted CURSOR LOCAL FAST_FORWARD FOR
        SELECT i.id, i.machine_id, i.operator_id, i.company_id
        FROM   inserted i;

    OPEN cur_inserted;
    FETCH NEXT FROM cur_inserted
        INTO @new_session_id, @machine_id, @operator_id, @company_id_ins;

    WHILE @@FETCH_STATUS = 0
    BEGIN
        SET @prev_session_id = NULL;

        -- Buscar la sesion anterior cerrada de la misma maquina con ACR pendiente
        SELECT TOP 1
            @prev_session_id   = oms.id,
            @prev_ended_at     = oms.ended_at,
            @prev_reason_code  = crc.code,
            @prev_reason_label = crc.label
        FROM   production.operator_machine_sessions oms
        INNER JOIN production.checkout_reason_codes crc
               ON crc.id = oms.checkout_reason_id
        WHERE  oms.machine_id             = @machine_id
          AND  oms.ended_at               IS NOT NULL
          AND  oms.id                     <> @new_session_id
          AND  crc.requires_root_cause    = 1
          AND  oms.root_cause_analysis_id IS NULL
        ORDER BY oms.ended_at DESC;

        IF @prev_session_id IS NOT NULL
        BEGIN
            -- Obtener nombre de maquina para el mensaje
            -- VERIFICADO: columna name en master.machines
            SELECT @machine_name = ISNULL(m.name, CAST(@machine_id AS NVARCHAR(36)))
            FROM   master.machines m
            WHERE  m.id = @machine_id;

            IF @security_level >= 5
            BEGIN
                -- --------------------------------------------------------
                -- BYPASS AUTORIZADO: registrar en maintenance.audit_ledger
                -- VERIFICADO: columnas canonicas
                -- --------------------------------------------------------
                BEGIN TRY
                    INSERT INTO maintenance.audit_ledger (
                        table_name, record_id, action, new_values, performed_by,
                        performed_at, company_id, is_active, created_at, modified_at
                    )
                    VALUES (
                        N'production.operator_machine_sessions',
                        @new_session_id,
                        N'ACR_BLOCK_BYPASSED_BY_SECURITY_LEVEL',
                        CONCAT(
                            N'{"machine":"',        @machine_name,
                            N'","prev_session_id":"', CAST(@prev_session_id AS NVARCHAR(36)),
                            N'","prev_ended_at":"',   CONVERT(NVARCHAR(30), @prev_ended_at, 126),
                            N'","reason_code":"',     @prev_reason_code,
                            N'","security_level":',   CAST(@security_level AS NVARCHAR(5)),
                            N'}'
                        ),
                        ISNULL(@operator_id,
                               CAST('00000000-0000-0000-0000-000000000000' AS UNIQUEIDENTIFIER)),
                        SYSUTCDATETIME(),
                        @company_id_ins,
                        1,
                        SYSUTCDATETIME(),
                        SYSUTCDATETIME()
                    );
                END TRY
                BEGIN CATCH
                    PRINT N'ADVERTENCIA: Fallo al registrar bypass ACR en maintenance.audit_ledger: '
                          + ERROR_MESSAGE();
                END CATCH;
            END
            ELSE
            BEGIN
                -- --------------------------------------------------------
                -- BLOQUEO EFECTIVO: construir @msg_blk y luego RAISERROR
                -- FIX: variable @msg_blk construida con CONCAT ANTES del RAISERROR
                -- --------------------------------------------------------
                CLOSE     cur_inserted;
                DEALLOCATE cur_inserted;

                -- FIX: CONCAT en una asignacion de variable, no como argumento de RAISERROR
                SET @msg_blk = CONCAT(
                    N'MAQUINA BLOQUEADA POR ACR PENDIENTE. ',
                    N'Maquina: "', @machine_name, N'". ',
                    N'Ultimo cierre: ', CONVERT(NVARCHAR(30), @prev_ended_at, 126), N'. ',
                    N'Motivo: ', @prev_reason_code, N' - ', @prev_reason_label, N'. ',
                    N'Resolver el Analisis de Causa Raiz antes de iniciar nueva sesion. ',
                    N'Supervisores con security_level >= 5 pueden hacer bypass con registro obligatorio.'
                );

                RAISERROR(@msg_blk, 16, 1);
                ROLLBACK TRANSACTION;
                RETURN;
            END
        END

        FETCH NEXT FROM cur_inserted
            INTO @new_session_id, @machine_id, @operator_id, @company_id_ins;
    END

    CLOSE     cur_inserted;
    DEALLOCATE cur_inserted;
END;
GO

PRINT '  [OK] Trigger production.trg_oms_block_machine_acr_pending recreado.';
GO

-- ============================================================================
-- RESUMEN FINAL
-- ============================================================================

PRINT '';
PRINT '============================================================================';
PRINT 'MIGRATION V234 COMPLETADA';
PRINT '----------------------------------------------------------------------------';
PRINT '  BLOQUE 1 : materials.trg_mlc_descuenta_stock';
PRINT '             AFTER INSERT en materials.material_lot_consumption';
PRINT '             FIX: RAISERROR en una sola linea (sin concatenacion multi-linea)';
PRINT '  BLOQUE 2 : engineering.trg_wiv_immutability_and_current';
PRINT '             AFTER UPDATE en engineering.work_instruction_versions';
PRINT '             FIX: DECLARE @msg_inmutable antes del RAISERROR';
PRINT '  BLOQUE 3 : engineering.trg_wiv_no_delete_published';
PRINT '             INSTEAD OF DELETE en engineering.work_instruction_versions';
PRINT '             FIX: DECLARE @msg_nodelete antes del RAISERROR';
PRINT '  BLOQUE 4 : production.sp_detect_and_close_zombie_sessions';
PRINT '             SP sin parametros, SET XACT_ABORT ON, transaccion explicita';
PRINT '             FIX: DECLARE @msg_zombie antes del RAISERROR';
PRINT '  BLOQUE 5 : production.trg_oms_iluo_check (AFTER INSERT)';
PRINT '             Set-based con CTE violaciones + #temp. Bypass security_level>=5.';
PRINT '             FIX: DECLARE @msg_iluo_ins antes del RAISERROR; RAISERROR de';
PRINT '             bypass en una sola linea';
PRINT '  BLOQUE 6 : production.trg_oms_iluo_check_update (AFTER UPDATE)';
PRINT '             Misma logica que BLOQUE 5, solo si UPDATE(operator_id)';
PRINT '             FIX: DECLARE @msg_iluo_upd antes del RAISERROR';
PRINT '  BLOQUE 7 : production.trg_oms_checkout_reason_enforcement (AFTER UPDATE)';
PRINT '             Regla 1 bloquea, Reglas 2-3 solo registran/encolan';
PRINT '             FIX: RAISERROR en una sola linea';
PRINT '  BLOQUE 8 : production.trg_oms_block_machine_acr_pending (AFTER INSERT)';
PRINT '             Bloquea reinicio maquina con ACR pendiente (Biblia §7)';
PRINT '             FIX: SET @msg_blk = CONCAT(...) antes del RAISERROR';
PRINT '----------------------------------------------------------------------------';
PRINT '  REGLA APLICADA: RAISERROR usa variable pre-construida o literal';
PRINT '  en una sola linea. NUNCA concatenacion ''+'' como argumento directo.';
PRINT '  ESQUEMA: maintenance.audit_ledger (canonico), first_name+last_name,';
PRINT '  asset_code (no machine_code), company_id UNIQUEIDENTIFIER.';
PRINT '============================================================================';
GO
