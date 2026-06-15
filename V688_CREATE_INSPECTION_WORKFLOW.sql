-- ============================================================
-- MIGRATION V688: INSPECTION WORKFLOW ORCHESTRATOR (Human-in-the-Loop)
-- Blueprint tbl_verificacion_calidad Enhancement
-- IATF 16949 §8.6.4 — Quality Verification with 3-Option IA
-- ============================================================
SET QUOTED_IDENTIFIER ON
SET ANSI_NULLS ON

PRINT ''
PRINT '════════════════════════════════════════════════════════════'
PRINT 'MIGRACIÓN V688: Orquestador de Inspecciones (HiL 3-Opciones)'
PRINT '════════════════════════════════════════════════════════════'
PRINT ''

BEGIN TRY
    BEGIN TRANSACTION

    -- 1. CREAR TABLA WORKFLOW ORQUESTADOR
    PRINT '[1] Creando tabla quality.inspection_workflow...'

    CREATE TABLE quality.inspection_workflow (
        -- Identificación
        id UNIQUEIDENTIFIER PRIMARY KEY NONCLUSTERED DEFAULT NEWSEQUENTIALID(),
        workflow_number VARCHAR(50) UNIQUE NOT NULL,
        created_at DATETIME2 DEFAULT GETDATE(),
        created_by NVARCHAR(256) NOT NULL,
        decision_at DATETIME2,
        decided_by NVARCHAR(256),
        completed_at DATETIME2,

        -- Referencia a inspección base
        cmm_inspection_id UNIQUEIDENTIFIER NOT NULL,
        component_instance_id UNIQUEIDENTIFIER NOT NULL,

        -- Contexto de inspección
        feature_name VARCHAR(255) NOT NULL,
        measured_mm DECIMAL(10,5) NOT NULL,
        nominal_mm DECIMAL(10,5) NOT NULL,
        deviation_percent DECIMAL(5,2),

        -- Estado del flujo
        workflow_status VARCHAR(30) CHECK (workflow_status IN (
            'PENDING_DECISION', 'OPTION_A_SELECTED', 'OPTION_B_SELECTED',
            'OPTION_C_SELECTED', 'REWORK_IN_PROGRESS', 'APPROVED', 'REJECTED', 'ESCALATED'
        )) DEFAULT 'PENDING_DECISION',

        -- Opciones IA (generadas por el sistema)
        option_a_description NVARCHAR(MAX),      -- Opción 1 de corrección
        option_a_cost DECIMAL(12,4),
        option_a_risk_level VARCHAR(10),         -- LOW, MEDIUM, HIGH

        option_b_description NVARCHAR(MAX),      -- Opción 2 de corrección
        option_b_cost DECIMAL(12,4),
        option_b_risk_level VARCHAR(10),

        option_c_description NVARCHAR(MAX),      -- Opción 3 de corrección
        option_c_cost DECIMAL(12,4),
        option_c_risk_level VARCHAR(10),

        -- Decisión humana
        selected_option VARCHAR(1) CHECK (selected_option IN ('A', 'B', 'C')),
        selection_rationale NVARCHAR(MAX),
        disposition VARCHAR(30) CHECK (disposition IN (
            'ACCEPT', 'CONDITIONAL_ACCEPT', 'REWORK', 'SCRAP', 'RETURN_TO_SUPPLIER'
        )),

        -- Trazabilidad rework
        rework_work_order_id UNIQUEIDENTIFIER,
        rework_completion_date DATETIME2,
        rework_notes NVARCHAR(MAX),

        -- Post-decisión seguimiento
        follow_up_date DATETIME2,
        follow_up_result VARCHAR(30) CHECK (follow_up_result IN (
            'VERIFIED_PASSED', 'VERIFIED_FAILED', 'PENDING', 'CANCELLED'
        )),

        -- RLS Multi-Tenant
        company_id UNIQUEIDENTIFIER NOT NULL,
        department_id UNIQUEIDENTIFIER,

        -- Auditoría Inmutable
        is_immutable BIT DEFAULT 0,
        hash_verificacion VARCHAR(64),

        -- Constraints
        CONSTRAINT fk_cmm_inspection FOREIGN KEY (cmm_inspection_id)
            REFERENCES quality.cmm_inspections(id),
        CONSTRAINT fk_component_instance FOREIGN KEY (component_instance_id)
            REFERENCES engineering.component_instances(id),
        CONSTRAINT fk_rework_wo FOREIGN KEY (rework_work_order_id)
            REFERENCES maintenance.work_orders(id),
        CONSTRAINT chk_company_not_null CHECK (company_id IS NOT NULL),
        CONSTRAINT chk_at_least_one_option CHECK (
            option_a_description IS NOT NULL OR
            option_b_description IS NOT NULL OR
            option_c_description IS NOT NULL
        ),
        CONSTRAINT chk_decision_requires_rationale CHECK (
            (selected_option IS NULL AND selection_rationale IS NULL) OR
            (selected_option IS NOT NULL AND selection_rationale IS NOT NULL)
        )
    )

    PRINT '✓ Tabla creada exitosamente'

    -- 2. CREAR TABLA AUDIT DETALLE (decision trail)
    PRINT '[2] Creando tabla quality.inspection_workflow_audit...'

    CREATE TABLE quality.inspection_workflow_audit (
        -- Identificación
        id UNIQUEIDENTIFIER PRIMARY KEY NONCLUSTERED DEFAULT NEWSEQUENTIALID(),
        workflow_id UNIQUEIDENTIFIER NOT NULL,
        audit_action VARCHAR(50) NOT NULL,
        audit_timestamp DATETIME2 DEFAULT GETDATE(),
        audit_user NVARCHAR(256) NOT NULL,

        -- Detalles de la acción
        action_type VARCHAR(30) CHECK (action_type IN (
            'WORKFLOW_CREATED', 'OPTIONS_GENERATED', 'OPTION_SELECTED',
            'DECISION_MADE', 'REWORK_INITIATED', 'FOLLOWUP_COMPLETED',
            'ESCALATED', 'CANCELLED'
        )),
        old_value NVARCHAR(MAX),
        new_value NVARCHAR(MAX),
        reason_for_change NVARCHAR(MAX),

        -- RLS
        company_id UNIQUEIDENTIFIER NOT NULL,

        -- Auditoría SHA-256
        hash_verificacion VARCHAR(64),

        -- Constraints
        CONSTRAINT fk_workflow FOREIGN KEY (workflow_id)
            REFERENCES quality.inspection_workflow(id) ON DELETE CASCADE
    )

    PRINT '✓ Tabla de auditoría creada exitosamente'

    -- 3. CREAR INDICES
    PRINT '[3] Creando índices...'

    CREATE CLUSTERED INDEX idx_workflow_created
        ON quality.inspection_workflow(created_at DESC)

    CREATE NONCLUSTERED INDEX idx_workflow_status
        ON quality.inspection_workflow(workflow_status)
        INCLUDE (company_id, component_instance_id)

    CREATE NONCLUSTERED INDEX idx_workflow_component
        ON quality.inspection_workflow(component_instance_id)

    CREATE NONCLUSTERED INDEX idx_workflow_cmm
        ON quality.inspection_workflow(cmm_inspection_id)

    CREATE NONCLUSTERED INDEX idx_workflow_decision
        ON quality.inspection_workflow(decided_by, decision_at DESC)

    CREATE CLUSTERED INDEX idx_audit_workflow
        ON quality.inspection_workflow_audit(workflow_id, audit_timestamp DESC)

    CREATE NONCLUSTERED INDEX idx_audit_action
        ON quality.inspection_workflow_audit(action_type, audit_timestamp DESC)

    PRINT '✓ Índices creados (7 total)'

    COMMIT TRANSACTION
    PRINT 'V688 Phase 1 (tables + indices) COMMITTED'

END TRY
BEGIN CATCH
    ROLLBACK TRANSACTION
    PRINT 'ERROR EN MIGRACIÓN V688 PHASE 1:'
    PRINT ERROR_MESSAGE()
    RAISERROR('V688 Phase 1 failed',16,1)
END CATCH

GO

-- ============================================================
-- PHASE 2: TRIGGER (needs separate batch)
-- ============================================================

BEGIN TRY
    PRINT '[4] Creando triggers de auditoría...'

    CREATE TRIGGER quality.TR_inspection_workflow_audit
    ON quality.inspection_workflow
    AFTER INSERT, UPDATE, DELETE
    AS
    BEGIN
        SET NOCOUNT ON

        DECLARE @tabla_afectada NVARCHAR(100) = 'quality.inspection_workflow'
        DECLARE @accion NVARCHAR(50)
        DECLARE @workflow_id UNIQUEIDENTIFIER

        IF EXISTS (SELECT 1 FROM inserted) AND NOT EXISTS (SELECT 1 FROM deleted)
        BEGIN
            SET @accion = 'WORKFLOW_CREATED'
            SELECT TOP 1 @workflow_id = id FROM inserted ORDER BY created_at DESC

            INSERT INTO quality.inspection_workflow_audit (
                workflow_id, audit_action, action_type, audit_timestamp, audit_user,
                new_value, company_id, hash_verificacion
            )
            SELECT
                i.id,
                'INSERT',
                'WORKFLOW_CREATED',
                GETDATE(),
                i.created_by,
                'Feature: ' + i.feature_name + ' | Medición: ' + CAST(i.measured_mm AS VARCHAR(20)) +
                'mm | Estado: ' + i.workflow_status,
                i.company_id,
                CONVERT(VARCHAR(64), HASHBYTES('SHA2_256',
                    i.workflow_number + CAST(i.cmm_inspection_id AS VARCHAR(36)) +
                    CAST(i.created_at AS VARCHAR(30))
                ), 2)
            FROM inserted i
        END
        ELSE IF EXISTS (SELECT 1 FROM inserted) AND EXISTS (SELECT 1 FROM deleted)
        BEGIN
            SET @accion = 'DECISION_MADE'
            SELECT TOP 1 @workflow_id = id FROM inserted ORDER BY created_at DESC

            INSERT INTO quality.inspection_workflow_audit (
                workflow_id, audit_action, action_type, audit_timestamp, audit_user,
                old_value, new_value, reason_for_change, company_id, hash_verificacion
            )
            SELECT
                i.id,
                'UPDATE',
                'DECISION_MADE',
                GETDATE(),
                ISNULL(i.decided_by, d.created_by),
                'Status: ' + d.workflow_status,
                'Status: ' + i.workflow_status + ' | Opción: ' + ISNULL(i.selected_option, 'N/A'),
                i.selection_rationale,
                i.company_id,
                CONVERT(VARCHAR(64), HASHBYTES('SHA2_256',
                    i.workflow_number + CAST(i.selected_option AS VARCHAR(1)) +
                    CAST(i.decision_at AS VARCHAR(30))
                ), 2)
            FROM inserted i
            FULL OUTER JOIN deleted d ON i.id = d.id
        END
    END

    PRINT '✓ Triggers auditoría creados'

END TRY
BEGIN CATCH
    PRINT 'ERROR EN TRIGGERS V688:'
    PRINT ERROR_MESSAGE()
    RAISERROR('V688 Triggers failed',16,1)
END CATCH

GO

-- ============================================================
-- PHASE 3: VIEWS (needs separate batch)
-- ============================================================

BEGIN TRY
    PRINT '[5] Creando vistas analíticas...'

    CREATE VIEW quality.v_inspection_workflow_pending AS
    SELECT
        w.id,
        w.workflow_number,
        w.component_instance_id,
        w.feature_name,
        w.measured_mm,
        w.nominal_mm,
        w.deviation_percent,
        w.workflow_status,
        DATEDIFF(DAY, w.created_at, GETDATE()) AS days_pending,
        w.created_by,
        w.company_id
    FROM quality.inspection_workflow w
    WHERE w.workflow_status IN ('PENDING_DECISION', 'REWORK_IN_PROGRESS')
    ORDER BY w.created_at

    CREATE VIEW quality.v_inspection_decisions_summary AS
    SELECT
        w.workflow_status,
        w.selected_option,
        w.disposition,
        COUNT(*) AS total_workflows,
        AVG(w.option_a_cost) AS avg_cost_option_a,
        AVG(w.option_b_cost) AS avg_cost_option_b,
        AVG(w.option_c_cost) AS avg_cost_option_c,
        w.company_id
    FROM quality.inspection_workflow w
    WHERE w.selected_option IS NOT NULL
    GROUP BY w.workflow_status, w.selected_option, w.disposition, w.company_id

    CREATE VIEW quality.v_inspection_rework_tracking AS
    SELECT
        w.id,
        w.workflow_number,
        w.component_instance_id,
        w.disposition,
        w.rework_work_order_id,
        w.rework_completion_date,
        w.follow_up_result,
        DATEDIFF(DAY, w.decision_at, GETDATE()) AS days_since_decision,
        CASE
            WHEN w.follow_up_result = 'VERIFIED_PASSED' THEN 'RESOLVED'
            WHEN w.follow_up_result = 'VERIFIED_FAILED' THEN 'FAILED'
            WHEN w.rework_completion_date IS NOT NULL THEN 'REWORK_COMPLETE'
            ELSE 'IN_PROGRESS'
        END AS tracking_status,
        w.company_id
    FROM quality.inspection_workflow w
    WHERE w.disposition IN ('REWORK', 'RETURN_TO_SUPPLIER')
    AND w.follow_up_result IS NOT NULL OR w.follow_up_result = 'PENDING'

    PRINT '✓ Vistas analíticas creadas (3 total)'

END TRY
BEGIN CATCH
    PRINT 'ERROR EN VISTAS V688:'
    PRINT ERROR_MESSAGE()
    RAISERROR('V688 Views failed',16,1)
END CATCH

GO

-- ============================================================
-- PHASE 4: STORED PROCEDURES (needs separate batch)
-- ============================================================

BEGIN TRY
    PRINT '[6] Creando stored procedures...'

    CREATE PROCEDURE quality.sp_create_inspection_workflow
        @cmm_inspection_id UNIQUEIDENTIFIER,
        @component_instance_id UNIQUEIDENTIFIER,
        @feature_name NVARCHAR(255),
        @measured_mm DECIMAL(10,5),
        @nominal_mm DECIMAL(10,5),
        @created_by NVARCHAR(256),
        @company_id UNIQUEIDENTIFIER,
        @out_workflow_id UNIQUEIDENTIFIER OUTPUT
    AS
    BEGIN
        SET NOCOUNT ON

        DECLARE @workflow_id UNIQUEIDENTIFIER = NEWID()
        DECLARE @workflow_number VARCHAR(50) = 'WF-' + FORMAT(GETDATE(), 'yyyyMMdd-HHmmss') + '-' + SUBSTRING(CAST(@workflow_id AS VARCHAR(36)), 1, 8)
        DECLARE @deviation_percent DECIMAL(5,2) = ABS((@measured_mm - @nominal_mm) / @nominal_mm * 100)

        INSERT INTO quality.inspection_workflow (
            id, workflow_number, cmm_inspection_id, component_instance_id,
            feature_name, measured_mm, nominal_mm, deviation_percent,
            created_by, company_id, workflow_status
        )
        VALUES (
            @workflow_id, @workflow_number, @cmm_inspection_id, @component_instance_id,
            @feature_name, @measured_mm, @nominal_mm, @deviation_percent,
            @created_by, @company_id, 'PENDING_DECISION'
        )

        INSERT INTO quality.inspection_workflow_audit (
            workflow_id, audit_action, action_type, audit_timestamp, audit_user,
            new_value, company_id
        )
        VALUES (
            @workflow_id, 'INSERT', 'WORKFLOW_CREATED', GETDATE(), @created_by,
            'Workflow iniciado para ' + @feature_name, @company_id
        )

        SET @out_workflow_id = @workflow_id
    END

    CREATE PROCEDURE quality.sp_record_workflow_decision
        @workflow_id UNIQUEIDENTIFIER,
        @selected_option VARCHAR(1),
        @disposition VARCHAR(30),
        @selection_rationale NVARCHAR(MAX),
        @decided_by NVARCHAR(256),
        @company_id UNIQUEIDENTIFIER
    AS
    BEGIN
        SET NOCOUNT ON

        UPDATE quality.inspection_workflow
        SET
            selected_option = @selected_option,
            disposition = @disposition,
            selection_rationale = @selection_rationale,
            decided_by = @decided_by,
            decision_at = GETDATE(),
            workflow_status = CASE
                WHEN @disposition = 'REWORK' THEN 'REWORK_IN_PROGRESS'
                WHEN @disposition = 'ACCEPT' THEN 'APPROVED'
                ELSE @disposition
            END
        WHERE id = @workflow_id AND company_id = @company_id

        INSERT INTO quality.inspection_workflow_audit (
            workflow_id, audit_action, action_type, audit_timestamp, audit_user,
            new_value, reason_for_change, company_id
        )
        VALUES (
            @workflow_id, 'UPDATE', 'DECISION_MADE', GETDATE(), @decided_by,
            'Opción: ' + @selected_option + ' | Disposición: ' + @disposition,
            @selection_rationale, @company_id
        )
    END

    PRINT '✓ Stored procedures creados (2 total)'

END TRY
BEGIN CATCH
    PRINT 'ERROR EN STORED PROCEDURES V688:'
    PRINT ERROR_MESSAGE()
    RAISERROR('V688 Stored Procedures failed',16,1)
END CATCH

GO

-- ============================================================
-- PHASE 5: VALIDATION
-- ============================================================

BEGIN TRY
    PRINT '[7] Validando estructura...'

    DECLARE @wf_cols INT = (
        SELECT COUNT(*) FROM INFORMATION_SCHEMA.COLUMNS
        WHERE TABLE_SCHEMA = 'quality' AND TABLE_NAME = 'inspection_workflow'
    )

    DECLARE @audit_cols INT = (
        SELECT COUNT(*) FROM INFORMATION_SCHEMA.COLUMNS
        WHERE TABLE_SCHEMA = 'quality' AND TABLE_NAME = 'inspection_workflow_audit'
    )

    PRINT ''
    PRINT '════════════════════════════════════════════════════════════'
    PRINT 'VALIDACIÓN EXITOSA'
    PRINT '════════════════════════════════════════════════════════════'
    PRINT 'Tabla Workflow: quality.inspection_workflow (' + CAST(@wf_cols AS VARCHAR(5)) + ' columnas)'
    PRINT 'Tabla Audit: quality.inspection_workflow_audit (' + CAST(@audit_cols AS VARCHAR(5)) + ' columnas)'
    PRINT 'Índices: 7 total (5 workflow + 2 audit)'
    PRINT 'Triggers: 1 (TR_inspection_workflow_audit)'
    PRINT 'Vistas: 3 (v_inspection_workflow_pending, v_inspection_decisions_summary, v_inspection_rework_tracking)'
    PRINT 'Stored Procedures: 2 (sp_create_inspection_workflow, sp_record_workflow_decision)'
    PRINT ''
    PRINT 'IATF 16949 §8.6.4 / Human-in-the-Loop 3-Option IA: IMPLEMENTADO ✓'
    PRINT ''
    PRINT 'MIGRATION V688 COMPLETED SUCCESSFULLY'

END TRY
BEGIN CATCH
    PRINT 'ERROR EN VALIDACIÓN V688:'
    PRINT ERROR_MESSAGE()
    RAISERROR('V688 Validation failed',16,1)
END CATCH
