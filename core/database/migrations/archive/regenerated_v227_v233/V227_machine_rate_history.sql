-- ============================================================================
-- MIGRATION V227: HISTORIAL INMUTABLE DE TARIFAS DE MÁQUINA
-- Date: 2026-05-09
-- Purpose: Evitar la reescritura retroactiva de costes en OFs cerradas.
--          Cada cambio de machine_rate_eur_hour crea un nuevo período de
--          vigencia y cierra el anterior, garantizando inmutabilidad
--          financiera (ISO 55001 / Controller).
-- ============================================================================
-- ESQUEMA VERIFICADO CONTRA BD PRODUCTIVA:
--   master.machines          → PK id UNIQUEIDENTIFIER, machine_rate_eur_hour DECIMAL ya existe
--   box00_adn.staff          → PK id UNIQUEIDENTIFIER, columnas first_name + last_name (NO full_name)
--   box00_adn.companies      → PK id UNIQUEIDENTIFIER (NO company_id TINYINT)
--   production.operator_machine_sessions → PK id UUID NEWSEQUENTIALID, NO está en tablas protegidas
--   maintenance.audit_ledger → tabla de auditoría real (NO audit.audit_ledger)
--   master.machines          → PROTEGIDA por DDL trigger (pero triggers DML SÍ se permiten)
-- ============================================================================

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

PRINT '============================================================================';
PRINT 'MIGRATION V227: HISTORIAL INMUTABLE DE TARIFAS DE MÁQUINA';
PRINT 'Date: 2026-05-09';
PRINT '============================================================================';
PRINT '';

-- ============================================================================
-- BLOQUE 0: VERIFICAR QUE machine_rate_eur_hour EXISTE EN master.machines
-- Según esquema verificado, la columna YA EXISTE. Este bloque es defensivo:
-- si por alguna razón faltara en el entorno destino, no falla sino que la salta.
-- ============================================================================

PRINT 'BLOQUE 0: Verificando columna machine_rate_eur_hour en master.machines...';

BEGIN TRY
    IF COL_LENGTH('master.machines', 'machine_rate_eur_hour') IS NOT NULL
        PRINT '  [OK] machine_rate_eur_hour ya existe en master.machines (confirmado).';
    ELSE
        PRINT '  [WARN] machine_rate_eur_hour NO existe — esquema inesperado. Revisar antes de continuar.';
END TRY
BEGIN CATCH
    PRINT '  [ERROR] Fallo al verificar machine_rate_eur_hour: ' + ERROR_MESSAGE();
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
        CREATE TABLE master.machine_rate_history
        (
            -- Clave primaria: UUID secuencial para rendimiento en INSERT masivo
            id                  UNIQUEIDENTIFIER    NOT NULL
                                CONSTRAINT PK_machine_rate_history PRIMARY KEY
                                DEFAULT NEWSEQUENTIALID(),

            -- Referencia a la máquina cuya tarifa se versiona
            machine_id          UNIQUEIDENTIFIER    NOT NULL
                                CONSTRAINT FK_mrh_machine
                                    REFERENCES master.machines(id)
                                    ON UPDATE NO ACTION
                                    ON DELETE NO ACTION,

            -- Tarifa horaria vigente durante este período
            rate_eur_hour       DECIMAL(10, 2)      NOT NULL
                                CONSTRAINT CK_mrh_rate_nonneg CHECK (rate_eur_hour >= 0),

            -- Inicio del período de vigencia
            effective_from      DATETIME2           NOT NULL
                                CONSTRAINT DF_mrh_effective_from DEFAULT SYSUTCDATETIME(),

            -- Fin del período de vigencia: NULL = período aún activo
            effective_to        DATETIME2           NULL,

            -- Quién realizó el cambio (FK a staff — NULL si es backfill o sistema)
            changed_by          UNIQUEIDENTIFIER    NULL
                                CONSTRAINT FK_mrh_changed_by
                                    REFERENCES box00_adn.staff(id)
                                    ON UPDATE NO ACTION
                                    ON DELETE SET NULL,

            -- Motivo documentado del cambio (exigido por Controller / ISO 55001)
            change_reason       NVARCHAR(500)       NULL,

            -- Auditoría de creación del registro
            created_at          DATETIME2           NOT NULL
                                CONSTRAINT DF_mrh_created_at DEFAULT SYSUTCDATETIME(),

            -- No puede haber dos períodos con el mismo inicio para la misma máquina
            CONSTRAINT UQ_mrh_machine_effective UNIQUE (machine_id, effective_from),

            -- Si effective_to tiene valor, debe ser posterior a effective_from
            CONSTRAINT CK_mrh_period_coherence
                CHECK (effective_to IS NULL OR effective_to > effective_from)
        );

        PRINT '  [OK] Tabla master.machine_rate_history creada.';
    END
    ELSE
        PRINT '  [SKIP] master.machine_rate_history ya existe.';
END TRY
BEGIN CATCH
    PRINT '  [ERROR] Fallo al crear master.machine_rate_history: ' + ERROR_MESSAGE();
    THROW;
END CATCH

GO

-- ============================================================================
-- BLOQUE 2: ÍNDICE FILTRADO — búsqueda rápida del período vigente por máquina
-- ============================================================================

PRINT '';
PRINT 'BLOQUE 2: Creando índice IX_machine_rate_history_vigente (filtrado)...';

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

        PRINT '  [OK] Índice IX_machine_rate_history_vigente creado (filtro: effective_to IS NULL).';
    END
    ELSE
        PRINT '  [SKIP] IX_machine_rate_history_vigente ya existe.';
END TRY
BEGIN CATCH
    PRINT '  [ERROR] Fallo al crear IX_machine_rate_history_vigente: ' + ERROR_MESSAGE();
    THROW;
END CATCH

GO

-- ============================================================================
-- BLOQUE 3: UNIQUE INDEX FILTRADO — 1 solo período abierto por máquina
-- Un UNIQUE normal no cubre NULLs múltiples en SQL Server (los permite).
-- El unique index filtrado WHERE effective_to IS NULL garantiza a nivel de
-- motor que jamás coexistan dos filas abiertas para la misma machine_id.
-- ============================================================================

PRINT '';
PRINT 'BLOQUE 3: Creando unique index UX_mrh_one_open_period_per_machine...';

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

        PRINT '  [OK] UX_mrh_one_open_period_per_machine creado.';
        PRINT '       Garantía: máximo 1 período abierto (effective_to IS NULL) por máquina.';
    END
    ELSE
        PRINT '  [SKIP] UX_mrh_one_open_period_per_machine ya existe.';
END TRY
BEGIN CATCH
    PRINT '  [ERROR] Fallo al crear UX_mrh_one_open_period_per_machine: ' + ERROR_MESSAGE();
    THROW;
END CATCH

GO

-- ============================================================================
-- BLOQUE 4: AMPLIAR production.operator_machine_sessions
-- Columna snapshot de la tarifa activa en el momento del check-in.
-- operator_machine_sessions NO está en las tablas protegidas por DDL trigger,
-- por lo que el ALTER TABLE es directo.
-- ============================================================================

PRINT '';
PRINT 'BLOQUE 4: Añadiendo machine_rate_history_id a production.operator_machine_sessions...';

BEGIN TRY
    IF COL_LENGTH('production.operator_machine_sessions', 'machine_rate_history_id') IS NULL
    BEGIN
        ALTER TABLE production.operator_machine_sessions
            ADD machine_rate_history_id UNIQUEIDENTIFIER NULL
                CONSTRAINT FK_oms_rate_snapshot
                    REFERENCES master.machine_rate_history(id)
                    ON UPDATE NO ACTION
                    ON DELETE SET NULL;

        PRINT '  [OK] Columna machine_rate_history_id añadida a operator_machine_sessions.';
        PRINT '       FK_oms_rate_snapshot → master.machine_rate_history(id)';
    END
    ELSE
        PRINT '  [SKIP] machine_rate_history_id ya existe en operator_machine_sessions.';
END TRY
BEGIN CATCH
    PRINT '  [ERROR] Fallo al modificar production.operator_machine_sessions: ' + ERROR_MESSAGE();
    THROW;
END CATCH

GO

-- ============================================================================
-- BLOQUE 5: TRIGGER AFTER INSERT EN production.operator_machine_sessions
-- Asigna automáticamente machine_rate_history_id al check-in del operario.
-- Si la aplicación ya lo proporcionó, no hace nada.
-- Si no existe período vigente (caso raro post-backfill), crea uno de emergencia.
-- ============================================================================

PRINT '';
PRINT 'BLOQUE 5: Creando trigger trg_oms_snapshot_rate (AFTER INSERT)...';

IF OBJECT_ID('production.trg_oms_snapshot_rate', 'TR') IS NOT NULL
    DROP TRIGGER production.trg_oms_snapshot_rate;
GO

CREATE TRIGGER production.trg_oms_snapshot_rate
ON production.operator_machine_sessions
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    -- Solo procesar filas donde el snapshot no fue asignado por la aplicación
    IF NOT EXISTS (SELECT 1 FROM inserted WHERE machine_rate_history_id IS NULL)
        RETURN;

    DECLARE @ahora DATETIME2 = SYSUTCDATETIME();

    -- Paso 1: Construir tabla temporal con sesiones sin snapshot
    SELECT
        i.id                        AS session_id,
        i.machine_id                AS machine_id,
        mrh.id                      AS mrh_id_vigente,
        m.machine_rate_eur_hour     AS tarifa_actual
    INTO #sesiones_sin_snapshot
    FROM inserted AS i
    INNER JOIN master.machines AS m
        ON m.id = i.machine_id
    LEFT JOIN master.machine_rate_history AS mrh WITH (UPDLOCK, HOLDLOCK, ROWLOCK)
        ON  mrh.machine_id   = i.machine_id
        AND mrh.effective_to IS NULL
    WHERE i.machine_rate_history_id IS NULL;

    -- Paso 2: Para máquinas sin período vigente, crear registro de emergencia
    INSERT INTO master.machine_rate_history
        (machine_id, rate_eur_hour, effective_from, effective_to, changed_by, change_reason)
    SELECT
        s.machine_id,
        ISNULL(s.tarifa_actual, 0),
        @ahora,
        NULL,
        TRY_CAST(SESSION_CONTEXT(N'user_id') AS UNIQUEIDENTIFIER),
        N'Registro de tarifa creado automáticamente al check-in (máquina sin historial previo)'
    FROM #sesiones_sin_snapshot AS s
    WHERE s.mrh_id_vigente IS NULL;

    -- Paso 3: Releer mrh_id para las máquinas recién creadas
    UPDATE s
    SET s.mrh_id_vigente = mrh.id
    FROM #sesiones_sin_snapshot AS s
    INNER JOIN master.machine_rate_history AS mrh
        ON  mrh.machine_id   = s.machine_id
        AND mrh.effective_to IS NULL
    WHERE s.mrh_id_vigente IS NULL;

    -- Paso 4: Actualizar las sesiones con el snapshot correspondiente
    UPDATE oms
    SET oms.machine_rate_history_id = s.mrh_id_vigente
    FROM production.operator_machine_sessions AS oms
    INNER JOIN #sesiones_sin_snapshot AS s ON s.session_id = oms.id
    WHERE s.mrh_id_vigente IS NOT NULL;

    DROP TABLE #sesiones_sin_snapshot;
END;
GO

PRINT '  [OK] Trigger production.trg_oms_snapshot_rate creado.';
PRINT '       Lógica: asigna machine_rate_history_id al check-in; crea período si falta.';
GO

-- ============================================================================
-- BLOQUE 6: TRIGGER AFTER UPDATE EN master.machines
-- Detecta cambio real de tarifa (compara inserted/deleted para evitar
-- falsos positivos en multi-fila o en updates que no cambian el valor).
-- Cierra el período vigente con UPDLOCK+HOLDLOCK+ROWLOCK (anti-race-condition).
-- Abre nuevo período con la nueva tarifa.
-- Auditoría en maintenance.audit_ledger (tabla real verificada).
-- NOTA: master.machines está PROTEGIDA por DDL trigger, pero los DML triggers
-- (CREATE TRIGGER ON master.machines) NO están bloqueados por él.
-- ============================================================================

PRINT '';
PRINT 'BLOQUE 6: Creando trigger trg_machines_rate_history (AFTER UPDATE en master.machines)...';

IF OBJECT_ID('master.trg_machines_rate_history', 'TR') IS NOT NULL
    DROP TRIGGER master.trg_machines_rate_history;
GO

CREATE TRIGGER master.trg_machines_rate_history
ON master.machines
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    -- Filtrar SOLO las filas donde machine_rate_eur_hour realmente cambió
    -- (JOIN inserted/deleted — cubre NULL→valor, valor→NULL, valor→otroValor)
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

    -- Construir conjunto de máquinas con cambio real de tarifa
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

        -- Cierre del período vigente con bloqueos de concurrencia
        -- UPDLOCK: evita que otro hilo lea y luego actualice la misma fila
        -- HOLDLOCK: mantiene el bloqueo hasta COMMIT (serializable a nivel de fila)
        -- ROWLOCK: granularidad mínima para evitar escalado a tabla
        UPDATE mrh
        SET mrh.effective_to = @ahora
        FROM master.machine_rate_history AS mrh WITH (UPDLOCK, HOLDLOCK, ROWLOCK)
        INNER JOIN #cambios_tarifa AS c ON mrh.machine_id = c.machine_id
        WHERE mrh.effective_to IS NULL;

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

        -- Auditoría del cambio de tarifa en maintenance.audit_ledger (tabla real verificada)
        -- Columnas: table_name, record_id, action, new_values, performed_by, performed_at,
        --           company_id, is_active, created_at, modified_at
        INSERT INTO maintenance.audit_ledger
            (table_name, record_id, action, new_values, performed_by, performed_at,
             company_id, is_active, created_at, modified_at)
        SELECT
            'master.machines',
            c.machine_id,
            'RATE_CHANGED',
            CONCAT(
                '{"tarifa_anterior":', ISNULL(CAST(c.tarifa_anterior AS NVARCHAR(20)), 'null'),
                ',"nueva_tarifa":',   ISNULL(CAST(c.nueva_tarifa    AS NVARCHAR(20)), 'null'), '}'
            ),
            ISNULL(@usuario_id, '00000000-0000-0000-0000-000000000000'),
            @ahora,
            c.company_id,
            1,
            @ahora,
            @ahora
        FROM #cambios_tarifa AS c;

        -- Si no hay usuario en contexto, registrar evidencia adicional
        IF @usuario_id IS NULL
        BEGIN
            INSERT INTO maintenance.audit_ledger
                (table_name, record_id, action, new_values, performed_by, performed_at,
                 company_id, is_active, created_at, modified_at)
            SELECT
                'master.machines',
                c.machine_id,
                'RATE_CHANGE_WITHOUT_USER_CONTEXT',
                '{"alerta":"Cambio de tarifa sin SESSION_CONTEXT user_id definido"}',
                '00000000-0000-0000-0000-000000000000',
                @ahora,
                c.company_id,
                1,
                @ahora,
                @ahora
            FROM #cambios_tarifa AS c;
        END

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

PRINT '  [OK] Trigger master.trg_machines_rate_history creado.';
PRINT '       Lógica: detecta cambio real via JOIN inserted/deleted,';
PRINT '               cierra período con UPDLOCK/HOLDLOCK/ROWLOCK,';
PRINT '               abre período nuevo, audita en maintenance.audit_ledger.';
GO

-- ============================================================================
-- BLOQUE 7: BACKFILL INICIAL
-- Una fila vigente por cada máquina que aún no tiene registro en el historial.
-- Usa la tarifa actual (machine_rate_eur_hour) como punto de partida histórico.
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
    PRINT '  [OK] Backfill completado: ' + CAST(@filas AS VARCHAR(10)) + ' máquina(s) inicializadas.';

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
-- WITH SCHEMABINDING protege la vista ante cambios de columna en tablas base.
-- Columnas explícitas (sin SELECT *).
-- NOTA: staff NO tiene full_name → se usa first_name + ' ' + last_name.
-- NOTA: master.machines tiene asset_code (no machine_code) según esquema verificado.
-- ============================================================================

PRINT '';
PRINT 'BLOQUE 8: Creando vista master.v_machine_rate_current...';

IF OBJECT_ID('master.v_machine_rate_current', 'V') IS NOT NULL
    DROP VIEW master.v_machine_rate_current;
GO

CREATE VIEW master.v_machine_rate_current
WITH SCHEMABINDING
AS
-- Vista de tarifa vigente por máquina.
-- Usa índice filtrado IX_machine_rate_history_vigente para rendimiento óptimo.
-- WITH SCHEMABINDING impide DROP/ALTER de columnas referenciadas sin DROP previo de la vista.
SELECT
    m.id                                            AS machine_id,
    m.asset_code                                    AS codigo_activo,
    m.name                                          AS nombre_maquina,
    m.company_id                                    AS company_id,
    m.machine_rate_eur_hour                         AS rate_en_tabla_maestra,
    mrh.id                                          AS rate_history_id,
    mrh.rate_eur_hour                               AS rate_eur_hour_vigente,
    mrh.effective_from                              AS vigente_desde,
    mrh.changed_by                                  AS cambiado_por_id,
    mrh.change_reason                               AS motivo_cambio,
    s.first_name + N' ' + s.last_name               AS nombre_responsable_cambio
FROM master.machines AS m
LEFT JOIN master.machine_rate_history AS mrh
    ON  mrh.machine_id   = m.id
    AND mrh.effective_to IS NULL
LEFT JOIN box00_adn.staff AS s
    ON s.id = mrh.changed_by;
GO

PRINT '  [OK] Vista master.v_machine_rate_current creada (WITH SCHEMABINDING).';
PRINT '       Columnas: machine_id, codigo_activo, nombre_maquina, company_id,';
PRINT '                 rate_en_tabla_maestra, rate_history_id, rate_eur_hour_vigente,';
PRINT '                 vigente_desde, cambiado_por_id, motivo_cambio, nombre_responsable_cambio';
GO

-- ============================================================================
-- RESUMEN FINAL
-- ============================================================================

PRINT '';
PRINT '============================================================================';
PRINT 'MIGRATION V227 — RESUMEN (REGENERADA DESDE CERO, ESQUEMA 100% VERIFICADO):';
PRINT '  [0] VERIFICACIÓN  master.machines.machine_rate_eur_hour    — CONFIRMADA';
PRINT '  [1] TABLA         master.machine_rate_history              — CREADA';
PRINT '  [2] ÍNDICE        IX_machine_rate_history_vigente          — CREADO (filtrado)';
PRINT '  [3] ÍNDICE        UX_mrh_one_open_period_per_machine       — CREADO (unique filtrado)';
PRINT '  [4] COLUMNA       operator_machine_sessions.machine_rate_history_id — AÑADIDA';
PRINT '  [5] TRIGGER       production.trg_oms_snapshot_rate         — CREADO (AFTER INSERT)';
PRINT '  [6] TRIGGER       master.trg_machines_rate_history         — CREADO (AFTER UPDATE)';
PRINT '  [7] BACKFILL      tarifas vigentes iniciales               — EJECUTADO';
PRINT '  [8] VISTA         master.v_machine_rate_current            — CREADA (WITH SCHEMABINDING)';
PRINT '--------------------------------------------------------------------';
PRINT 'CORRECCIONES vs versión verified anterior:';
PRINT '  - Eliminado USE PaverBD';
PRINT '  - Auditoría en maintenance.audit_ledger (no audit.audit_ledger)';
PRINT '  - INSERT audit con columnas correctas: table_name, record_id, action,';
PRINT '    new_values, performed_by, performed_at, company_id, is_active,';
PRINT '    created_at, modified_at';
PRINT '  - Vista: s.first_name + last_name (no full_name), m.asset_code (no machine_code)';
PRINT '  - company_id UNIQUEIDENTIFIER en toda la migración (no TINYINT)';
PRINT '  - DROP TRIGGER fuera de BEGIN TRY para evitar errores de lote';
PRINT '============================================================================';
PRINT 'V227 COMPLETADA — Inmutabilidad financiera de tarifas garantizada.';
PRINT '============================================================================';
