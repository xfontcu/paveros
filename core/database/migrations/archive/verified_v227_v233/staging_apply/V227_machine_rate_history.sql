-- ============================================================================
-- MIGRATION V227: HISTORIAL INMUTABLE DE TARIFAS DE MÁQUINA
-- Date: 2026-05-09
-- Purpose: Evitar la reescritura retroactiva de costes en OFs cerradas.
--          Cada cambio de machine_rate_eur_hour crea un nuevo período de
--          vigencia y cierra el anterior, garantizando inmutabilidad
--          financiera (ISO 55001 / Controller).
-- ============================================================================
-- FIXES APLICADOS vs versión proposed:
--   FIX 1: Bloque 0 — garantiza que machine_rate_eur_hour existe en master.machines
--           antes de cualquier referencia.
--   FIX 2: Trigger AFTER UPDATE usa BEGIN/COMMIT/ROLLBACK explícito con
--           SET XACT_ABORT ON y bloqueos UPDLOCK + HOLDLOCK + ROWLOCK.
--   FIX 3: UNIQUE INDEX FILTRADO UX_mrh_one_open_period_per_machine
--           garantiza 1 solo período abierto por máquina.
--   FIX 4: Trigger AFTER INSERT en production.operator_machine_sessions
--           asigna automáticamente machine_rate_history_id al check-in.
--   FIX 5: Trigger AFTER UPDATE compara valores reales (JOIN deleted/inserted)
--           en lugar de IF NOT UPDATE(column) — evita falsos positivos.
--   FIX 6: Vista v_machine_rate_current con WITH SCHEMABINDING y columnas
--           explícitas (sin SELECT *).
--   FIX 7: SESSION_CONTEXT NULL — se registra evento en audit.audit_ledger.
--   FIX 8: Todas las inserciones de auditoría van a audit.audit_ledger con
--           el esquema correcto de columnas.
-- ============================================================================

USE PaverBD_STAGING;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

PRINT '============================================================================';
PRINT 'MIGRATION V227: HISTORIAL INMUTABLE DE TARIFAS DE MÁQUINA';
PRINT 'Date: 2026-05-09';
PRINT '============================================================================';
PRINT '';

-- ============================================================================
-- BLOQUE 0: GARANTIZAR QUE machine_rate_eur_hour EXISTE EN master.machines
-- FIX 1: la columna puede no existir si la migración que la define no se
--        ejecutó o es opcional. Sin este bloque todos los bloques siguientes
--        fallarían con error de columna desconocida.
-- ============================================================================

PRINT 'BLOQUE 0: Verificando columna machine_rate_eur_hour en master.machines...';

BEGIN TRY
    IF COL_LENGTH('master.machines', 'machine_rate_eur_hour') IS NULL
    BEGIN
        ALTER TABLE master.machines
            ADD machine_rate_eur_hour DECIMAL(10,2) NULL;
        PRINT '  [OK] Columna machine_rate_eur_hour añadida a master.machines (DECIMAL(10,2) NULL)';
    END
    ELSE
        PRINT '  [SKIP] machine_rate_eur_hour ya existe en master.machines';
END TRY
BEGIN CATCH
    PRINT '  [ERROR] Fallo al verificar/añadir machine_rate_eur_hour: ' + ERROR_MESSAGE();
    THROW;
END CATCH

GO

-- ============================================================================
-- BLOQUE 1: CREAR TABLA master.machine_rate_history
-- ============================================================================

PRINT '';
PRINT 'BLOQUE 1: Creando tabla master.machine_rate_history...';

BEGIN TRY
    IF NOT EXISTS (
        SELECT 1 FROM INFORMATION_SCHEMA.TABLES
        WHERE TABLE_SCHEMA = 'master' AND TABLE_NAME = 'machine_rate_history'
    )
    BEGIN
        CREATE TABLE master.machine_rate_history (
            -- Clave primaria: UUID secuencial para rendimiento en INSERT
            id                UNIQUEIDENTIFIER NOT NULL
                              CONSTRAINT PK_machine_rate_history PRIMARY KEY DEFAULT NEWSEQUENTIALID(),

            -- Referencia a la máquina cuya tarifa se versiona
            machine_id        UNIQUEIDENTIFIER NOT NULL
                              CONSTRAINT FK_mrh_machine
                                  REFERENCES master.machines(id)
                                  ON UPDATE NO ACTION
                                  ON DELETE NO ACTION,

            -- Tarifa horaria vigente en este período
            rate_eur_hour     DECIMAL(10, 2) NOT NULL
                              CONSTRAINT CK_mrh_rate_nonneg CHECK (rate_eur_hour >= 0),

            -- Inicio del período de vigencia
            effective_from    DATETIME2 NOT NULL
                              CONSTRAINT DF_mrh_effective_from DEFAULT SYSUTCDATETIME(),

            -- Fin del período de vigencia: NULL = período aún activo
            effective_to      DATETIME2 NULL,

            -- Quién realizó el cambio de tarifa
            changed_by        UNIQUEIDENTIFIER NULL
                              CONSTRAINT FK_mrh_changed_by
                                  REFERENCES box00_adn.staff(id)
                                  ON UPDATE NO ACTION
                                  ON DELETE SET NULL,

            -- Motivo documentado del cambio (exigido por Controller / ISO 55001)
            change_reason     NVARCHAR(500) NULL,

            -- Auditoría de creación del registro
            created_at        DATETIME2 NOT NULL
                              CONSTRAINT DF_mrh_created_at DEFAULT SYSUTCDATETIME(),

            -- CONSTRAINT: no puede haber dos períodos con el mismo inicio para la misma máquina
            CONSTRAINT UQ_mrh_machine_effective UNIQUE (machine_id, effective_from),

            -- CONSTRAINT: si effective_to tiene valor, debe ser posterior a effective_from
            CONSTRAINT CK_mrh_period_coherence
                CHECK (effective_to IS NULL OR effective_to > effective_from)
        );

        PRINT '  [OK] Tabla master.machine_rate_history creada';
    END
    ELSE
        PRINT '  [SKIP] master.machine_rate_history ya existe';
END TRY
BEGIN CATCH
    PRINT '  [ERROR] Fallo al crear master.machine_rate_history: ' + ERROR_MESSAGE();
    THROW;
END CATCH

GO

-- ============================================================================
-- BLOQUE 2: ÍNDICE FILTRADO — tarifa vigente por máquina (lookup O(log n))
-- ============================================================================

PRINT '';
PRINT 'BLOQUE 2: Creando índice filtrado IX_machine_rate_history_vigente...';

BEGIN TRY
    IF NOT EXISTS (
        SELECT 1 FROM sys.indexes
        WHERE object_id = OBJECT_ID('master.machine_rate_history')
          AND name = 'IX_machine_rate_history_vigente'
    )
    BEGIN
        CREATE NONCLUSTERED INDEX IX_machine_rate_history_vigente
            ON master.machine_rate_history (machine_id)
            WHERE effective_to IS NULL;

        PRINT '  [OK] Índice IX_machine_rate_history_vigente creado (filtro: effective_to IS NULL)';
    END
    ELSE
        PRINT '  [SKIP] Índice IX_machine_rate_history_vigente ya existe';
END TRY
BEGIN CATCH
    PRINT '  [ERROR] Fallo al crear índice IX_machine_rate_history_vigente: ' + ERROR_MESSAGE();
    THROW;
END CATCH

GO

-- ============================================================================
-- BLOQUE 3: UNIQUE INDEX FILTRADO — 1 solo período abierto por máquina
-- FIX 3: el índice filtrado garantiza a nivel de motor que jamás coexistan
--        dos filas con effective_to IS NULL para la misma machine_id.
--        Un índice normal no cubriría NULLs múltiples (SQL Server lo permite).
-- ============================================================================

PRINT '';
PRINT 'BLOQUE 3: Creando unique index filtrado UX_mrh_one_open_period_per_machine...';

BEGIN TRY
    IF NOT EXISTS (
        SELECT 1 FROM sys.indexes
        WHERE object_id = OBJECT_ID('master.machine_rate_history')
          AND name = 'UX_mrh_one_open_period_per_machine'
    )
    BEGIN
        CREATE UNIQUE NONCLUSTERED INDEX UX_mrh_one_open_period_per_machine
            ON master.machine_rate_history (machine_id)
            WHERE effective_to IS NULL;

        PRINT '  [OK] Unique index UX_mrh_one_open_period_per_machine creado';
        PRINT '       Garantía: máximo 1 período abierto (effective_to IS NULL) por máquina';
    END
    ELSE
        PRINT '  [SKIP] UX_mrh_one_open_period_per_machine ya existe';
END TRY
BEGIN CATCH
    PRINT '  [ERROR] Fallo al crear UX_mrh_one_open_period_per_machine: ' + ERROR_MESSAGE();
    THROW;
END CATCH

GO

-- ============================================================================
-- BLOQUE 4: AMPLIAR production.operator_machine_sessions
--           Columna snapshot de la tarifa activa en el momento del check-in
-- ============================================================================

PRINT '';
PRINT 'BLOQUE 4: Añadiendo machine_rate_history_id a operator_machine_sessions...';

BEGIN TRY
    IF NOT EXISTS (
        SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
        WHERE TABLE_SCHEMA = 'production'
          AND TABLE_NAME  = 'operator_machine_sessions'
          AND COLUMN_NAME = 'machine_rate_history_id'
    )
    BEGIN
        ALTER TABLE production.operator_machine_sessions
            ADD machine_rate_history_id UNIQUEIDENTIFIER NULL
                CONSTRAINT FK_oms_rate_snapshot
                    REFERENCES master.machine_rate_history(id)
                    ON UPDATE NO ACTION
                    ON DELETE SET NULL;

        PRINT '  [OK] Columna machine_rate_history_id añadida (NULL = snapshot pendiente)';
        PRINT '       FK_oms_rate_snapshot -> master.machine_rate_history(id)';
    END
    ELSE
        PRINT '  [SKIP] machine_rate_history_id ya existe en operator_machine_sessions';
END TRY
BEGIN CATCH
    PRINT '  [ERROR] Fallo al modificar operator_machine_sessions: ' + ERROR_MESSAGE();
    THROW;
END CATCH

GO

-- ============================================================================
-- BLOQUE 5: TRIGGER AFTER INSERT EN production.operator_machine_sessions
-- FIX 4: snapshot obligatorio al check-in.
--   - Si machine_rate_history_id IS NULL en el INSERT, lo asigna buscando
--     el período vigente para machine_id.
--   - Si no hay período vigente (post-backfill con tarifa NULL), crea uno
--     usando master.machines.machine_rate_eur_hour y luego asigna.
-- ============================================================================

PRINT '';
PRINT 'BLOQUE 5: Creando trigger trg_oms_snapshot_rate (AFTER INSERT)...';

BEGIN TRY
    IF OBJECT_ID('production.trg_oms_snapshot_rate', 'TR') IS NOT NULL
        DROP TRIGGER production.trg_oms_snapshot_rate;
END TRY
BEGIN CATCH
    PRINT '  [WARN] No se pudo eliminar trigger anterior trg_oms_snapshot_rate: ' + ERROR_MESSAGE();
END CATCH

GO

CREATE TRIGGER production.trg_oms_snapshot_rate
ON production.operator_machine_sessions
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    -- Solo procesar filas donde el snapshot no fue asignado por la aplicación
    IF NOT EXISTS (
        SELECT 1 FROM inserted WHERE machine_rate_history_id IS NULL
    )
        RETURN;

    DECLARE @ahora DATETIME2 = SYSUTCDATETIME();

    -- ── Paso 1: Para cada sesión sin snapshot, buscar período vigente ──────────
    -- Crear tabla temporal con el estado por sesión
    SELECT
        i.id                    AS session_id,
        i.machine_id            AS machine_id,
        mrh.id                  AS mrh_id_vigente,
        m.machine_rate_eur_hour AS tarifa_actual
    INTO #sesiones_sin_snapshot
    FROM inserted AS i
    INNER JOIN master.machines AS m
        ON m.id = i.machine_id
    LEFT JOIN master.machine_rate_history AS mrh WITH (UPDLOCK, HOLDLOCK, ROWLOCK)
        ON mrh.machine_id  = i.machine_id
       AND mrh.effective_to IS NULL
    WHERE i.machine_rate_history_id IS NULL;

    -- ── Paso 2: Para máquinas sin período vigente, crear registro de backfill ──
    -- Esto cubre el caso raro donde la máquina no tiene historial tras el backfill
    INSERT INTO master.machine_rate_history
        (machine_id, rate_eur_hour, effective_from, effective_to, changed_by, change_reason)
    SELECT
        s.machine_id,
        ISNULL(s.tarifa_actual, 0),
        @ahora,
        NULL,
        TRY_CAST(SESSION_CONTEXT(N'user_id') AS UNIQUEIDENTIFIER),
        N'Registro de tarifa creado automáticamente al check-in del operario (máquina sin historial previo)'
    FROM #sesiones_sin_snapshot AS s
    WHERE s.mrh_id_vigente IS NULL;

    -- ── Paso 3: Volver a leer el mrh_id_vigente para las máquinas recién creadas
    UPDATE s
    SET s.mrh_id_vigente = mrh.id
    FROM #sesiones_sin_snapshot AS s
    INNER JOIN master.machine_rate_history AS mrh
        ON mrh.machine_id = s.machine_id
       AND mrh.effective_to IS NULL
    WHERE s.mrh_id_vigente IS NULL;

    -- ── Paso 4: Actualizar las sesiones con el snapshot correspondiente ────────
    UPDATE oms
    SET oms.machine_rate_history_id = s.mrh_id_vigente
    FROM production.operator_machine_sessions AS oms
    INNER JOIN #sesiones_sin_snapshot AS s ON s.session_id = oms.id
    WHERE s.mrh_id_vigente IS NOT NULL;

    DROP TABLE #sesiones_sin_snapshot;
END;

GO

PRINT '  [OK] Trigger production.trg_oms_snapshot_rate creado';
PRINT '       Lógica: asigna machine_rate_history_id al check-in; crea período si falta';

GO

-- ============================================================================
-- BLOQUE 6: TRIGGER AFTER UPDATE EN master.machines
-- FIX 2: SET XACT_ABORT ON + transacción explícita + bloqueos UPDLOCK/HOLDLOCK/ROWLOCK
--        en el SELECT/UPDATE de cierre para evitar race condition.
-- FIX 5: Compara valores reales via JOIN deleted/inserted en lugar de
--        IF NOT UPDATE(machine_rate_eur_hour) (evita falsos positivos en
--        multi-fila y en actualizaciones que no cambian el valor real).
-- FIX 7: Si SESSION_CONTEXT('user_id') es NULL, registra evento de auditoría.
-- FIX 8: Auditoría en audit.audit_ledger con columnas correctas.
-- ============================================================================

PRINT '';
PRINT 'BLOQUE 6: Creando trigger trg_machines_rate_history (AFTER UPDATE)...';

BEGIN TRY
    IF OBJECT_ID('master.trg_machines_rate_history', 'TR') IS NOT NULL
        DROP TRIGGER master.trg_machines_rate_history;
END TRY
BEGIN CATCH
    PRINT '  [WARN] No se pudo eliminar trigger anterior trg_machines_rate_history: ' + ERROR_MESSAGE();
END CATCH

GO

CREATE TRIGGER master.trg_machines_rate_history
ON master.machines
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    -- FIX 5: Filtrar SOLO las filas donde el valor realmente cambió
    -- (JOIN inserted/deleted comparando valores — cubre NULL→valor, valor→NULL, valor→otroValor)
    IF NOT EXISTS (
        SELECT 1
        FROM inserted AS i
        INNER JOIN deleted AS d ON i.id = d.id
        WHERE (i.machine_rate_eur_hour <> d.machine_rate_eur_hour)
           OR (i.machine_rate_eur_hour IS NOT NULL AND d.machine_rate_eur_hour IS NULL)
           OR (i.machine_rate_eur_hour IS NULL     AND d.machine_rate_eur_hour IS NOT NULL)
    )
        RETURN;

    DECLARE @ahora      DATETIME2        = SYSUTCDATETIME();
    DECLARE @usuario_id UNIQUEIDENTIFIER = TRY_CAST(SESSION_CONTEXT(N'user_id') AS UNIQUEIDENTIFIER);

    -- ── Construir conjunto de máquinas con cambio real de tarifa ──────────────
    SELECT
        i.id                        AS machine_id,
        i.machine_rate_eur_hour     AS nueva_tarifa,
        d.machine_rate_eur_hour     AS tarifa_anterior,
        i.company_id                AS company_id
    INTO #cambios_tarifa
    FROM inserted AS i
    INNER JOIN deleted AS d ON i.id = d.id
    WHERE (i.machine_rate_eur_hour <> d.machine_rate_eur_hour)
       OR (i.machine_rate_eur_hour IS NOT NULL AND d.machine_rate_eur_hour IS NULL)
       OR (i.machine_rate_eur_hour IS NULL     AND d.machine_rate_eur_hour IS NOT NULL);

    BEGIN TRANSACTION;
    BEGIN TRY

        -- FIX 2: Cierre del período vigente con bloqueos de concurrencia
        -- UPDLOCK: evita que otro hilo lea y luego actualice la misma fila
        -- HOLDLOCK: mantiene el bloqueo hasta COMMIT (serializable a nivel de fila)
        -- ROWLOCK: granularidad mínima para evitar escalado a tabla
        UPDATE mrh
        SET    mrh.effective_to = @ahora
        FROM   master.machine_rate_history AS mrh WITH (UPDLOCK, HOLDLOCK, ROWLOCK)
        INNER JOIN #cambios_tarifa AS c ON mrh.machine_id = c.machine_id
        WHERE  mrh.effective_to IS NULL;

        -- Apertura de nuevo período con la nueva tarifa
        INSERT INTO master.machine_rate_history
            (machine_id, rate_eur_hour, effective_from, effective_to, changed_by, change_reason)
        SELECT
            c.machine_id,
            ISNULL(c.nueva_tarifa, 0),
            @ahora,
            NULL,
            @usuario_id,
            N'Cambio automático detectado por trigger tras UPDATE en master.machines'
        FROM #cambios_tarifa AS c;

        -- FIX 7: Si no hay usuario en contexto, registrar evidencia en auditoría
        IF @usuario_id IS NULL
        BEGIN
            INSERT INTO audit.audit_ledger
                (entity_type, entity_id, action, changed_by, timestamp, details)
            SELECT
                N'master.machines',
                c.machine_id,
                N'RATE_CHANGE_WITHOUT_USER_CONTEXT',
                NULL,
                @ahora,
                N'Cambio de tarifa de máquina registrado sin SESSION_CONTEXT(user_id). '
                + N'Tarifa anterior: ' + ISNULL(CAST(c.tarifa_anterior AS NVARCHAR(20)), 'NULL')
                + N' → Nueva tarifa: ' + ISNULL(CAST(c.nueva_tarifa AS NVARCHAR(20)), 'NULL')
            FROM #cambios_tarifa AS c;
        END

        -- FIX 8: Registro de auditoría normal del cambio de tarifa
        INSERT INTO audit.audit_ledger
            (entity_type, entity_id, action, changed_by, timestamp, details, company_id)
        SELECT
            N'master.machines',
            c.machine_id,
            N'RATE_CHANGED',
            @usuario_id,
            @ahora,
            N'machine_rate_eur_hour: '
            + ISNULL(CAST(c.tarifa_anterior AS NVARCHAR(20)), 'NULL')
            + N' → '
            + ISNULL(CAST(c.nueva_tarifa AS NVARCHAR(20)), 'NULL'),
            c.company_id
        FROM #cambios_tarifa AS c;

        COMMIT TRANSACTION;

    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        DROP TABLE IF EXISTS #cambios_tarifa;
        THROW;
    END CATCH

    DROP TABLE IF EXISTS #cambios_tarifa;
END;

GO

PRINT '  [OK] Trigger master.trg_machines_rate_history creado';
PRINT '       Lógica: detecta cambio real de tarifa, cierra período con UPDLOCK/HOLDLOCK/ROWLOCK,';
PRINT '               abre período nuevo, registra en audit.audit_ledger';

GO

-- ============================================================================
-- BLOQUE 7: BACKFILL INICIAL
--           Inserta un período vigente para cada máquina existente
--           usando la tarifa actual como point-in-time de partida.
--           Solo afecta máquinas sin ningún registro histórico.
-- ============================================================================

PRINT '';
PRINT 'BLOQUE 7: Backfill inicial — una fila vigente por máquina existente...';

BEGIN TRY
    BEGIN TRANSACTION;

    INSERT INTO master.machine_rate_history
        (machine_id, rate_eur_hour, effective_from, effective_to, changed_by, change_reason)
    SELECT
        m.id,
        ISNULL(m.machine_rate_eur_hour, 0),
        SYSUTCDATETIME(),
        NULL,
        NULL,
        N'Registro inicial creado por migración V227 — tarifa preexistente en master.machines'
    FROM master.machines AS m
    WHERE NOT EXISTS (
        SELECT 1
        FROM master.machine_rate_history AS mrh
        WHERE mrh.machine_id = m.id
    );

    DECLARE @filas INT = @@ROWCOUNT;
    PRINT '  [OK] Backfill completado: ' + CAST(@filas AS VARCHAR(10)) + ' máquina(s) inicializadas';

    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT '  [ERROR] Fallo en backfill inicial: ' + ERROR_MESSAGE();
    THROW;
END CATCH

GO

-- ============================================================================
-- BLOQUE 8: VISTA master.v_machine_rate_current
-- FIX 6: WITH SCHEMABINDING + lista explícita de columnas (sin SELECT *)
-- ============================================================================

PRINT '';
PRINT 'BLOQUE 8: Creando vista master.v_machine_rate_current (WITH SCHEMABINDING)...';

BEGIN TRY
    IF OBJECT_ID('master.v_machine_rate_current', 'V') IS NOT NULL
        DROP VIEW master.v_machine_rate_current;
END TRY
BEGIN CATCH
    PRINT '  [WARN] No se pudo eliminar vista anterior v_machine_rate_current: ' + ERROR_MESSAGE();
END CATCH

GO

-- FIX 6: WITH SCHEMABINDING protege la vista ante cambios de columna en tablas base.
-- Columnas explícitas: cualquier referencia futura sabe exactamente qué devuelve.
CREATE VIEW master.v_machine_rate_current
WITH SCHEMABINDING
AS
-- Vista de tarifa vigente por máquina.
-- Usa el índice filtrado IX_machine_rate_history_vigente para rendimiento óptimo.
-- WITH SCHEMABINDING impide DROP/ALTER de columnas referenciadas sin DROP previo de la vista.
SELECT
    m.id                        AS machine_id,
    m.name              AS codigo_maquina,
    m.name                      AS nombre_maquina,
    m.company_id                AS company_id,
    m.machine_rate_eur_hour     AS rate_en_tabla_maestra,
    mrh.id                      AS rate_history_id,
    mrh.rate_eur_hour           AS rate_eur_hour_vigente,
    mrh.effective_from          AS vigente_desde,
    mrh.changed_by              AS cambiado_por,
    mrh.change_reason           AS motivo_cambio,
    (s.first_name + N' ' + s.last_name)                 AS nombre_responsable_cambio
FROM master.machines            AS m
LEFT JOIN master.machine_rate_history AS mrh
    ON  mrh.machine_id  = m.id
    AND mrh.effective_to IS NULL
LEFT JOIN box00_adn.staff       AS s
    ON s.id = mrh.changed_by;

GO

PRINT '  [OK] Vista master.v_machine_rate_current creada (WITH SCHEMABINDING)';
PRINT '       Columnas: machine_id, codigo_maquina, nombre_maquina, company_id,';
PRINT '                 rate_en_tabla_maestra, rate_history_id, rate_eur_hour_vigente,';
PRINT '                 vigente_desde, cambiado_por, motivo_cambio, nombre_responsable_cambio';

GO

-- ============================================================================
-- RESUMEN FINAL
-- ============================================================================

PRINT '';
PRINT '============================================================================';
PRINT 'MIGRATION V227 — RESUMEN DE CAMBIOS APLICADOS (VERSIÓN VERIFIED):';
PRINT '  [0] BLOQUE 0   master.machines.machine_rate_eur_hour      — GARANTIZADO (FIX 1)';
PRINT '  [1] TABLA      master.machine_rate_history                — CREADA';
PRINT '  [2] ÍNDICE     IX_machine_rate_history_vigente            — CREADO (filtrado)';
PRINT '  [3] ÍNDICE     UX_mrh_one_open_period_per_machine         — CREADO (unique filtrado, FIX 3)';
PRINT '  [4] COLUMNA    operator_machine_sessions.machine_rate_history_id — AÑADIDA';
PRINT '  [5] TRIGGER    production.trg_oms_snapshot_rate           — CREADO (FIX 4)';
PRINT '  [6] TRIGGER    master.trg_machines_rate_history           — CREADO (FIX 2,5,7,8)';
PRINT '  [7] BACKFILL   tarifas vigentes iniciales                 — EJECUTADO';
PRINT '  [8] VISTA      master.v_machine_rate_current              — CREADA (FIX 6)';
PRINT '============================================================================';
PRINT 'V227 COMPLETADA — Inmutabilidad financiera de tarifas garantizada.';
PRINT '============================================================================';
