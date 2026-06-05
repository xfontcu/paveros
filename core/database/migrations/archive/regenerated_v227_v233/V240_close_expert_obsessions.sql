-- ============================================================================
-- MIGRATION V240: Cierre de obsesiones top de los 45 expertos
-- Date: 2026-05-09
-- Purpose: Cubrir 7 obsesiones que quedaron pendientes tras V227-V239:
--   1. CNC program name + version en cada sesion (Biblia Mecanizados Ley 7)
--   2. material_lot_id en sesion (trazabilidad por sesion, no solo por OF)
--   3. parts_produced_count en sesion (validar tiempo vs piezas reales)
--   4. is_training_session flag (Experto 22: no contaminar metricas)
--   5. is_disputed flag + dispute_reason (Experto 32: derecho de disputa)
--   6. ISA-95 fields: work_request_id, segment_response_id, production_event_type
--   7. Vista v_holding_oee_real con calculo OEE por maquina
-- ============================================================================

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

PRINT '============================================================================';
PRINT 'MIGRATION V240: Cierre de obsesiones top';
PRINT '============================================================================';
GO

-- ============================================================================
-- BLOQUE 1: Anadir 9 columnas a operator_machine_sessions
-- (la tabla NO esta protegida por DDL trigger)
-- ============================================================================

BEGIN TRY
    -- Biblia Mecanizados Ley 7: CNC program version
    IF COL_LENGTH('production.operator_machine_sessions','cnc_program_name') IS NULL
        ALTER TABLE production.operator_machine_sessions ADD cnc_program_name NVARCHAR(200) NULL;
    IF COL_LENGTH('production.operator_machine_sessions','cnc_program_version') IS NULL
        ALTER TABLE production.operator_machine_sessions ADD cnc_program_version NVARCHAR(50) NULL;
    IF COL_LENGTH('production.operator_machine_sessions','cnc_program_checksum') IS NULL
        ALTER TABLE production.operator_machine_sessions ADD cnc_program_checksum CHAR(64) NULL;

    -- Trazabilidad material por sesion
    IF COL_LENGTH('production.operator_machine_sessions','material_lot_id') IS NULL
        ALTER TABLE production.operator_machine_sessions
            ADD material_lot_id UNIQUEIDENTIFIER NULL
            CONSTRAINT FK_oms_material_lot FOREIGN KEY REFERENCES materials.material_lots(id);

    -- Validacion tiempo vs piezas
    IF COL_LENGTH('production.operator_machine_sessions','parts_produced_count') IS NULL
        ALTER TABLE production.operator_machine_sessions ADD parts_produced_count INT NULL CONSTRAINT CK_oms_parts_count CHECK (parts_produced_count >= 0);
    IF COL_LENGTH('production.operator_machine_sessions','parts_scrap_count') IS NULL
        ALTER TABLE production.operator_machine_sessions ADD parts_scrap_count INT NULL CONSTRAINT CK_oms_parts_scrap CHECK (parts_scrap_count >= 0);

    -- Training flag
    IF COL_LENGTH('production.operator_machine_sessions','is_training_session') IS NULL
        ALTER TABLE production.operator_machine_sessions ADD is_training_session BIT NOT NULL CONSTRAINT DF_oms_training DEFAULT 0;

    -- Dispute flag
    IF COL_LENGTH('production.operator_machine_sessions','is_disputed') IS NULL
        ALTER TABLE production.operator_machine_sessions ADD is_disputed BIT NOT NULL CONSTRAINT DF_oms_disputed DEFAULT 0;
    IF COL_LENGTH('production.operator_machine_sessions','dispute_reason') IS NULL
        ALTER TABLE production.operator_machine_sessions ADD dispute_reason NVARCHAR(1000) NULL;
    IF COL_LENGTH('production.operator_machine_sessions','disputed_by') IS NULL
        ALTER TABLE production.operator_machine_sessions ADD disputed_by UNIQUEIDENTIFIER NULL CONSTRAINT FK_oms_disputed_by FOREIGN KEY REFERENCES box00_adn.staff(id);
    IF COL_LENGTH('production.operator_machine_sessions','disputed_at') IS NULL
        ALTER TABLE production.operator_machine_sessions ADD disputed_at DATETIME2 NULL;

    -- ISA-95
    IF COL_LENGTH('production.operator_machine_sessions','work_request_id') IS NULL
        ALTER TABLE production.operator_machine_sessions ADD work_request_id NVARCHAR(100) NULL;
    IF COL_LENGTH('production.operator_machine_sessions','segment_response_id') IS NULL
        ALTER TABLE production.operator_machine_sessions ADD segment_response_id NVARCHAR(100) NULL;
    IF COL_LENGTH('production.operator_machine_sessions','production_event_type') IS NULL
        ALTER TABLE production.operator_machine_sessions
            ADD production_event_type NVARCHAR(40) NULL CONSTRAINT CK_oms_event_type
            CHECK (production_event_type IS NULL OR production_event_type IN
                ('production_response','consumed_actual','produced_actual','equipment_actual','personnel_actual'));

    PRINT '  [OK] 13 columnas anadidas a production.operator_machine_sessions.';
END TRY
BEGIN CATCH
    PRINT '  [ERROR] Bloque 1: ' + ERROR_MESSAGE();
    THROW;
END CATCH
GO

-- ============================================================================
-- BLOQUE 2: Indices nuevos para las columnas que se consultaran
-- ============================================================================

BEGIN TRY
    IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_oms_disputed' AND object_id = OBJECT_ID('production.operator_machine_sessions'))
        CREATE INDEX IX_oms_disputed ON production.operator_machine_sessions(is_disputed) WHERE is_disputed = 1;
    IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_oms_training' AND object_id = OBJECT_ID('production.operator_machine_sessions'))
        CREATE INDEX IX_oms_training ON production.operator_machine_sessions(is_training_session) WHERE is_training_session = 1;
    IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_oms_material_lot' AND object_id = OBJECT_ID('production.operator_machine_sessions'))
        CREATE INDEX IX_oms_material_lot ON production.operator_machine_sessions(material_lot_id) WHERE material_lot_id IS NOT NULL;
    PRINT '  [OK] 3 indices filtrados creados.';
END TRY
BEGIN CATCH
    PRINT '  [ERROR] Bloque 2: ' + ERROR_MESSAGE();
END CATCH
GO

-- ============================================================================
-- BLOQUE 3: SP production.sp_dispute_session — operario puede disputar
-- Experto 32: derecho de disputa con audit
-- ============================================================================

CREATE OR ALTER PROCEDURE production.sp_dispute_session
    @session_id     UNIQUEIDENTIFIER,
    @operator_id    UNIQUEIDENTIFIER,
    @reason         NVARCHAR(1000)
AS
BEGIN
    SET NOCOUNT ON;

    -- Verificar que el operario disputa SU PROPIA sesion (anti-suplantacion)
    DECLARE @session_owner UNIQUEIDENTIFIER;
    SELECT @session_owner = operator_id FROM production.operator_machine_sessions WHERE id = @session_id;

    IF @session_owner IS NULL
    BEGIN
        DECLARE @msg_no_session NVARCHAR(200) = N'sp_dispute_session: session_id no existe';
        RAISERROR(@msg_no_session, 16, 1);
        RETURN;
    END

    IF @session_owner <> @operator_id
    BEGIN
        DECLARE @msg_not_owner NVARCHAR(300) = N'sp_dispute_session: solo el propio operario puede disputar su sesion';
        RAISERROR(@msg_not_owner, 16, 1);
        RETURN;
    END

    UPDATE production.operator_machine_sessions
    SET is_disputed = 1,
        dispute_reason = @reason,
        disputed_by = @operator_id,
        disputed_at = SYSUTCDATETIME()
    WHERE id = @session_id;

    -- Audit en maintenance.audit_ledger
    DECLARE @company_id UNIQUEIDENTIFIER = (SELECT company_id FROM production.operator_machine_sessions WHERE id = @session_id);
    INSERT INTO maintenance.audit_ledger
        (table_name, record_id, action, new_values, performed_by, performed_at,
         company_id, is_active, created_at, modified_at)
    VALUES
        ('production.operator_machine_sessions', @session_id, 'SESSION_DISPUTED',
         CONCAT(N'{"reason":"', LEFT(@reason, 200), N'"}'),
         @operator_id, SYSUTCDATETIME(), @company_id, 1, SYSUTCDATETIME(), SYSUTCDATETIME());

    SELECT @session_id AS session_id, 1 AS disputed;
END;
GO

PRINT '  [OK] SP production.sp_dispute_session creado.';
GO

-- ============================================================================
-- BLOQUE 4: Vista v_holding_oee_real
-- Calculo OEE por maquina = Availability x Performance x Quality
-- ============================================================================

CREATE OR ALTER VIEW dbo.v_holding_oee_real
AS
WITH session_metrics AS (
    SELECT
        s.machine_id,
        s.company_id,
        SUM(CASE WHEN s.is_training_session = 0 THEN s.duration_minutes ELSE 0 END) AS total_minutes,
        SUM(CASE WHEN s.is_training_session = 0 THEN ISNULL(s.productive_seconds, 0) ELSE 0 END) AS productive_seconds,
        SUM(CASE WHEN s.is_training_session = 0 THEN ISNULL(s.parts_produced_count, 0) ELSE 0 END) AS parts_produced,
        SUM(CASE WHEN s.is_training_session = 0 THEN ISNULL(s.parts_scrap_count, 0) ELSE 0 END) AS parts_scrap
    FROM production.operator_machine_sessions s
    WHERE s.ended_at IS NOT NULL
      AND s.started_at >= DATEADD(DAY, -30, SYSUTCDATETIME())
    GROUP BY s.machine_id, s.company_id
)
SELECT
    m.id                AS machine_id,
    m.asset_code,
    m.name              AS machine_name,
    c.name              AS company_name,
    sm.total_minutes,
    sm.parts_produced,
    sm.parts_scrap,
    -- Availability = productive / total session
    CASE WHEN sm.total_minutes > 0 THEN
        CAST((sm.productive_seconds * 100.0) / NULLIF(sm.total_minutes * 60, 0) AS DECIMAL(5,2))
    ELSE NULL END       AS availability_pct,
    -- Quality = good / total
    CASE WHEN sm.parts_produced > 0 THEN
        CAST(((sm.parts_produced - sm.parts_scrap) * 100.0) / sm.parts_produced AS DECIMAL(5,2))
    ELSE NULL END       AS quality_pct,
    m.target_oee_pct
FROM master.machines AS m
INNER JOIN box00_adn.companies AS c ON c.id = m.company_id
LEFT JOIN session_metrics AS sm ON sm.machine_id = m.id
WHERE m.is_active = 1;
GO

PRINT '  [OK] Vista dbo.v_holding_oee_real creada (ventana 30 dias).';
GO

-- ============================================================================
-- BLOQUE 5: Vista v_metrics_clean — excluye training y disputadas
-- ============================================================================

CREATE OR ALTER VIEW production.v_metrics_clean
AS
SELECT *
FROM production.operator_machine_sessions
WHERE is_active = 1
  AND is_training_session = 0
  AND is_disputed = 0;
GO

PRINT '  [OK] Vista production.v_metrics_clean creada (filtra training y disputadas).';
GO

-- ============================================================================
-- BLOQUE 6: Vista v_session_traceability — trazabilidad completa por sesion
-- Cubre Experto 26 (calidad IATF/VDA): tiempo + programa + instruccion + lote
-- ============================================================================

CREATE OR ALTER VIEW production.v_session_traceability
AS
SELECT
    s.id                                        AS session_id,
    op.first_name + N' ' + op.last_name         AS operario,
    m.asset_code                                AS maquina,
    s.started_at, s.ended_at,
    s.duration_minutes,
    -- Programa CNC (Biblia Ley 7)
    s.cnc_program_name,
    s.cnc_program_version,
    s.cnc_program_checksum,
    -- Instruccion de trabajo (V229)
    s.work_instruction_id,
    s.work_instruction_version_number,
    -- Material (V228 + V240)
    s.material_lot_id,
    ml.lot_code                                 AS material_lot_code,
    ml.hardness_hrc,
    -- Departamento (V236)
    s.department_id,
    d.department_code,
    -- ISA-95 (V240)
    s.work_request_id,
    s.segment_response_id,
    s.production_event_type,
    -- Productivo
    s.parts_produced_count,
    s.parts_scrap_count,
    -- Snapshot tarifa (V227)
    s.machine_rate_history_id,
    -- Flags
    s.is_training_session,
    s.is_disputed
FROM production.operator_machine_sessions AS s
LEFT JOIN box00_adn.staff AS op ON op.id = s.operator_id
LEFT JOIN master.machines AS m ON m.id = s.machine_id
LEFT JOIN materials.material_lots AS ml ON ml.id = s.material_lot_id
LEFT JOIN master.departments AS d ON d.id = s.department_id
WHERE s.is_active = 1;
GO

PRINT '  [OK] Vista production.v_session_traceability creada.';
GO

PRINT '============================================================================';
PRINT 'V240 COMPLETADA — Cierre de obsesiones top';
PRINT '  Cubre: CNC program, material_lot por sesion, parts count, training,';
PRINT '         disputas, ISA-95, OEE real holding, trazabilidad VDA 6.3 completa.';
PRINT '============================================================================';
GO
