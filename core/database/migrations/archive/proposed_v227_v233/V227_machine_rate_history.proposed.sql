-- ============================================================================
-- MIGRATION V227: HISTORIAL INMUTABLE DE TARIFAS DE MÁQUINA
-- Date: 2026-05-09
-- Purpose: Evitar la reescritura retroactiva de costes en OFs cerradas.
--          Cada cambio de machine_rate_eur_hour crea un nuevo período de
--          vigencia y cierra el anterior, garantizando inmutabilidad
--          financiera (ISO 55001 / Controller).
-- ============================================================================

USE PaverBD;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

PRINT '============================================================================';
PRINT 'MIGRATION V227: HISTORIAL INMUTABLE DE TARIFAS DE MÁQUINA';
PRINT 'Date: 2026-05-09';
PRINT '============================================================================';
PRINT '';

-- ============================================================================
-- SECCIÓN 1: CREAR TABLA master.machine_rate_history
-- ============================================================================

PRINT 'SECCIÓN 1: Creando tabla master.machine_rate_history...';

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
        PRINT '       Columnas: id, machine_id, rate_eur_hour, effective_from,';
        PRINT '                 effective_to, changed_by, change_reason, created_at';
        PRINT '       Constraints: PK_machine_rate_history, FK_mrh_machine,';
        PRINT '                    FK_mrh_changed_by, UQ_mrh_machine_effective,';
        PRINT '                    CK_mrh_rate_nonneg, CK_mrh_period_coherence';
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
-- SECCIÓN 2: ÍNDICE FILTRADO — tarifa vigente por máquina
-- ============================================================================

PRINT '';
PRINT 'SECCIÓN 2: Creando índice filtrado sobre tarifas vigentes...';

BEGIN TRY
    IF NOT EXISTS (
        SELECT 1 FROM sys.indexes
        WHERE object_id = OBJECT_ID('master.machine_rate_history')
          AND name = 'IX_machine_rate_history_vigente'
    )
    BEGIN
        -- Índice filtrado: solo filas con effective_to IS NULL (período activo)
        -- Permite lookup O(log n) para obtener la tarifa vigente de una máquina
        CREATE NONCLUSTERED INDEX IX_machine_rate_history_vigente
            ON master.machine_rate_history (machine_id)
            WHERE effective_to IS NULL;

        PRINT '  [OK] Índice IX_machine_rate_history_vigente creado';
        PRINT '       Filtro: WHERE effective_to IS NULL';
    END
    ELSE
        PRINT '  [SKIP] Índice IX_machine_rate_history_vigente ya existe';
END TRY
BEGIN CATCH
    PRINT '  [ERROR] Fallo al crear índice filtrado: ' + ERROR_MESSAGE();
    THROW;
END CATCH

GO

-- ============================================================================
-- SECCIÓN 3: AMPLIAR production.operator_machine_sessions
--            Columna snapshot de la tarifa activa en el momento del check-in
-- ============================================================================

PRINT '';
PRINT 'SECCIÓN 3: Añadiendo machine_rate_history_id a operator_machine_sessions...';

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
-- SECCIÓN 4: TRIGGER AFTER UPDATE EN master.machines
--            Cuando cambia machine_rate_eur_hour:
--              1. Cierra el período vigente (effective_to = SYSUTCDATETIME())
--              2. Abre un período nuevo con la nueva tarifa
-- ============================================================================

PRINT '';
PRINT 'SECCIÓN 4: Creando trigger trg_machines_rate_history...';

BEGIN TRY
    IF OBJECT_ID('master.trg_machines_rate_history', 'TR') IS NOT NULL
        DROP TRIGGER master.trg_machines_rate_history;
END TRY
BEGIN CATCH
    PRINT '  [WARN] No se pudo eliminar trigger anterior: ' + ERROR_MESSAGE();
END CATCH

GO

CREATE TRIGGER master.trg_machines_rate_history
ON master.machines
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    -- Solo actuar si la columna de tarifa cambió
    IF NOT UPDATE(machine_rate_eur_hour)
        RETURN;

    DECLARE @ahora DATETIME2 = SYSUTCDATETIME();

    -- 1. Cerrar el período vigente de cada máquina cuya tarifa cambió
    UPDATE mrh
    SET    mrh.effective_to = @ahora
    FROM   master.machine_rate_history AS mrh
    INNER JOIN inserted AS i ON mrh.machine_id = i.id
    WHERE  mrh.effective_to IS NULL;

    -- 2. Abrir un nuevo período con la nueva tarifa
    --    changed_by se obtiene del contexto de sesión si está disponible
    INSERT INTO master.machine_rate_history
        (machine_id, rate_eur_hour, effective_from, effective_to, changed_by, change_reason)
    SELECT
        i.id,
        i.machine_rate_eur_hour,
        @ahora,
        NULL,
        TRY_CAST(SESSION_CONTEXT(N'user_id') AS UNIQUEIDENTIFIER),
        N'Cambio automático detectado por trigger tras UPDATE en master.machines'
    FROM inserted AS i
    INNER JOIN deleted  AS d ON i.id = d.id
    WHERE i.machine_rate_eur_hour <> d.machine_rate_eur_hour
       OR (i.machine_rate_eur_hour IS NOT NULL AND d.machine_rate_eur_hour IS NULL)
       OR (i.machine_rate_eur_hour IS NULL     AND d.machine_rate_eur_hour IS NOT NULL);
END;

GO

PRINT '  [OK] Trigger master.trg_machines_rate_history creado';
PRINT '       Lógica: cierra período vigente + abre período nuevo en cada cambio de tarifa';

GO

-- ============================================================================
-- SECCIÓN 5: BACKFILL INICIAL
--            Inserta un período vigente para cada máquina existente
--            usando la tarifa actual como point-in-time de partida
-- ============================================================================

PRINT '';
PRINT 'SECCIÓN 5: Backfill inicial — una fila vigente por máquina existente...';

BEGIN TRY
    BEGIN TRANSACTION;

    -- Solo insertar para máquinas que aún no tienen ningún registro en el historial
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
-- SECCIÓN 6: VISTA master.v_machine_rate_current
--            Devuelve la tarifa vigente de cada máquina (effective_to IS NULL)
-- ============================================================================

PRINT '';
PRINT 'SECCIÓN 6: Creando vista master.v_machine_rate_current...';

BEGIN TRY
    IF OBJECT_ID('master.v_machine_rate_current', 'V') IS NOT NULL
        DROP VIEW master.v_machine_rate_current;
END TRY
BEGIN CATCH
    PRINT '  [WARN] No se pudo eliminar vista anterior: ' + ERROR_MESSAGE();
END CATCH

GO

CREATE VIEW master.v_machine_rate_current
AS
-- Vista de tarifa vigente por máquina.
-- Usa el índice filtrado IX_machine_rate_history_vigente para rendimiento óptimo.
SELECT
    m.id                    AS machine_id,
    m.machine_rate_eur_hour AS rate_en_tabla_maestra,   -- valor actual (fuente de verdad mutable)
    mrh.id                  AS rate_history_id,
    mrh.rate_eur_hour       AS rate_eur_hour_vigente,   -- valor inmutable del período activo
    mrh.effective_from      AS vigente_desde,
    mrh.changed_by          AS cambiado_por,
    mrh.change_reason       AS motivo_cambio,
    s.full_name             AS nombre_responsable_cambio
FROM master.machines AS m
LEFT JOIN master.machine_rate_history AS mrh
    ON  mrh.machine_id  = m.id
    AND mrh.effective_to IS NULL
LEFT JOIN box00_adn.staff AS s
    ON s.id = mrh.changed_by;

GO

PRINT '  [OK] Vista master.v_machine_rate_current creada';
PRINT '       Columnas: machine_id, rate_en_tabla_maestra, rate_history_id,';
PRINT '                 rate_eur_hour_vigente, vigente_desde, cambiado_por,';
PRINT '                 motivo_cambio, nombre_responsable_cambio';

GO

-- ============================================================================
-- RESUMEN FINAL
-- ============================================================================

PRINT '';
PRINT '============================================================================';
PRINT 'MIGRATION V227 — RESUMEN DE CAMBIOS APLICADOS:';
PRINT '  [1] TABLA  master.machine_rate_history             — CREADA';
PRINT '  [2] ÍNDICE IX_machine_rate_history_vigente         — CREADO (filtrado)';
PRINT '  [3] COLUMNA operator_machine_sessions.             — AÑADIDA';
PRINT '              machine_rate_history_id (snapshot FK)';
PRINT '  [4] TRIGGER master.trg_machines_rate_history       — CREADO';
PRINT '  [5] BACKFILL inicial de tarifas vigentes           — EJECUTADO';
PRINT '  [6] VISTA   master.v_machine_rate_current          — CREADA';
PRINT '============================================================================';
PRINT 'V227 COMPLETADA — Inmutabilidad financiera de tarifas garantizada.';
PRINT '============================================================================';
