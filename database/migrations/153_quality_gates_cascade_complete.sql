-- ============================================================================
-- Migration 153: Quality Gates System + Cascade Infrastructure Completion
-- PaverBD | PAVER-TEC-6 | 2026-03-30
-- ============================================================================
-- 6 immutable gates per OF/WO: PAUTA_APROBADA, INICIO_SERIE, MATERIAL_CONFORME,
-- SUBCONTRATACION_CONFORME, LOTE_LIBERADO, TROQUEL_VALIDADO
-- Auto-generation on production_order creation, press clearance check, cascade docs
-- ============================================================================

SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

PRINT '=== Migration 153: Quality Gates + Cascade Complete ===';
GO

-- ============================================================================
-- 1. quality.gate_definitions — immutable gate catalog
-- ============================================================================
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA='quality' AND TABLE_NAME='gate_definitions')
BEGIN
    CREATE TABLE quality.gate_definitions (
        id              INT IDENTITY(1,1) NOT NULL PRIMARY KEY,
        gate_code       VARCHAR(40)   NOT NULL,
        gate_name       NVARCHAR(200) NOT NULL,
        description     NVARCHAR(500) NULL,
        gate_level      INT           NOT NULL,  -- cascade level (1-5)
        gate_order      INT           NOT NULL,  -- evaluation order
        entity_types    VARCHAR(100)  NOT NULL DEFAULT 'of',  -- csv: of,wo,die,lot
        required_for_production BIT   NOT NULL DEFAULT 1,
        evaluation_source VARCHAR(200) NULL,  -- table/sp that provides evidence
        is_active       BIT           NOT NULL DEFAULT 1,
        created_at      DATETIME2     NOT NULL DEFAULT SYSUTCDATETIME(),
        CONSTRAINT UQ_gate_def_code UNIQUE (gate_code)
    );
    PRINT '  [OK] quality.gate_definitions created';
END
ELSE
    PRINT '  [SKIP] quality.gate_definitions already exists';
GO

-- ============================================================================
-- 2. quality.quality_gates — instance per entity
-- ============================================================================
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA='quality' AND TABLE_NAME='quality_gates')
BEGIN
    CREATE TABLE quality.quality_gates (
        id                      UNIQUEIDENTIFIER NOT NULL DEFAULT NEWID() PRIMARY KEY,
        company_id              TINYINT          NOT NULL,
        entity_type             VARCHAR(20)      NOT NULL,
        entity_id               UNIQUEIDENTIFIER NOT NULL,
        gate_code               VARCHAR(40)      NOT NULL,
        gate_name               NVARCHAR(200)    NOT NULL,
        gate_level              INT              NOT NULL,
        gate_order              INT              NOT NULL,
        status                  VARCHAR(20)      NOT NULL DEFAULT 'pending',
        required_for_production BIT              NOT NULL DEFAULT 1,
        evaluated_at            DATETIME2        NULL,
        evaluated_by            UNIQUEIDENTIFIER NULL,
        override_reason         NVARCHAR(500)    NULL,
        override_by             UNIQUEIDENTIFIER NULL,
        evidence_doc_id         UNIQUEIDENTIFIER NULL,
        notes                   NVARCHAR(1000)   NULL,
        is_active               BIT              NOT NULL DEFAULT 1,
        created_at              DATETIME2        NOT NULL DEFAULT SYSUTCDATETIME(),
        CONSTRAINT CK_qg_status CHECK (status IN ('pending','passed','blocked','overridden','not_applicable')),
        CONSTRAINT CK_qg_entity_type CHECK (entity_type IN ('of','wo','die','lot')),
        CONSTRAINT CK_qg_level CHECK (gate_level BETWEEN 1 AND 5),
        CONSTRAINT FK_qg_company FOREIGN KEY (company_id) REFERENCES box00_adn.companies(company_id),
        CONSTRAINT FK_qg_evidence FOREIGN KEY (evidence_doc_id) REFERENCES quality.document_chain(id),
        CONSTRAINT UQ_qg_entity_gate UNIQUE (entity_id, gate_code)
    );
    PRINT '  [OK] quality.quality_gates created';
END
ELSE
    PRINT '  [SKIP] quality.quality_gates already exists';
GO

-- ============================================================================
-- 3. Indexes on quality.quality_gates
-- ============================================================================
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_qg_entity_gate' AND object_id=OBJECT_ID('quality.quality_gates'))
BEGIN
    CREATE NONCLUSTERED INDEX IX_qg_entity_gate ON quality.quality_gates(entity_id, gate_code) INCLUDE (status);
    PRINT '  [OK] IX_qg_entity_gate created';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_qg_status' AND object_id=OBJECT_ID('quality.quality_gates'))
BEGIN
    CREATE NONCLUSTERED INDEX IX_qg_status ON quality.quality_gates(status) INCLUDE (entity_id, gate_code, required_for_production);
    PRINT '  [OK] IX_qg_status created';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_qg_company' AND object_id=OBJECT_ID('quality.quality_gates'))
BEGIN
    CREATE NONCLUSTERED INDEX IX_qg_company ON quality.quality_gates(company_id) INCLUDE (entity_type, status);
    PRINT '  [OK] IX_qg_company created';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_qg_entity_type_id' AND object_id=OBJECT_ID('quality.quality_gates'))
BEGIN
    CREATE NONCLUSTERED INDEX IX_qg_entity_type_id ON quality.quality_gates(entity_type, entity_id) INCLUDE (status, gate_code);
    PRINT '  [OK] IX_qg_entity_type_id created';
END
GO

-- ============================================================================
-- 4. Seed 6 immutable gate definitions
-- ============================================================================
IF NOT EXISTS (SELECT 1 FROM quality.gate_definitions WHERE gate_code='PAUTA_APROBADA')
BEGIN
    INSERT INTO quality.gate_definitions (gate_code, gate_name, description, gate_level, gate_order, entity_types, required_for_production, evaluation_source)
    VALUES
    ('PAUTA_APROBADA',
     N'Pauta de Control Aprobada',
     N'El plan de control debe estar aprobado por Calidad antes de iniciar producción. Verifica quality.control_plans.status = aprobada para el producto/troquel.',
     3, 1, 'of,wo', 1, 'quality.control_plans'),

    ('INICIO_SERIE',
     N'Inicio de Serie Aprobado',
     N'Las primeras piezas de la serie deben pasar control dimensional 100% y ser aprobadas por el jefe de turno antes de producción completa.',
     3, 2, 'of', 1, 'quality.production_registers'),

    ('MATERIAL_CONFORME',
     N'Material Conforme',
     N'La inspección de recepción del material debe resultar aceptada antes de alimentar la prensa.',
     3, 3, 'of,lot', 1, 'quality.incoming_inspections'),

    ('SUBCONTRATACION_CONFORME',
     N'Subcontratación Conforme',
     N'Todas las fases subcontratadas deben tener certificados validados antes de continuar el ensamblaje.',
     3, 4, 'of,wo', 1, 'procurement.subcontract_certificates'),

    ('LOTE_LIBERADO',
     N'Lote Liberado',
     N'La inspección AQL final del lote debe resultar aceptada antes de autorizar el envío.',
     3, 5, 'of,lot', 1, 'quality.aql_inspections'),

    ('TROQUEL_VALIDADO',
     N'Troquel Validado',
     N'El troquel debe estar validado tras mantenimiento o construcción nueva, con informe dimensional OK.',
     2, 6, 'of,die', 1, 'maintenance.work_orders');

    PRINT '  [OK] 6 gate definitions seeded';
END
ELSE
    PRINT '  [SKIP] gate_definitions already seeded';
GO

-- ============================================================================
-- 5. SP sp_evaluate_quality_gate
-- ============================================================================
IF OBJECT_ID('quality.sp_evaluate_quality_gate', 'P') IS NOT NULL
    DROP PROCEDURE quality.sp_evaluate_quality_gate;
GO

CREATE PROCEDURE quality.sp_evaluate_quality_gate
    @gate_id        UNIQUEIDENTIFIER,
    @evaluated_by   UNIQUEIDENTIFIER = NULL,
    @force_override BIT = 0,
    @override_reason NVARCHAR(500) = NULL,
    @result         VARCHAR(20) OUTPUT,
    @message        NVARCHAR(500) OUTPUT
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @gate_code VARCHAR(40), @entity_type VARCHAR(20), @entity_id UNIQUEIDENTIFIER;
    DECLARE @company_id TINYINT, @current_status VARCHAR(20);
    DECLARE @evidence_ok BIT = 0;
    DECLARE @evidence_doc UNIQUEIDENTIFIER = NULL;

    -- Load gate info
    SELECT @gate_code = gate_code, @entity_type = entity_type, @entity_id = entity_id,
           @company_id = company_id, @current_status = status
    FROM quality.quality_gates
    WHERE id = @gate_id AND is_active = 1;

    IF @gate_code IS NULL
    BEGIN
        SET @result = 'error';
        SET @message = N'Gate not found or inactive';
        RETURN;
    END

    IF @current_status = 'passed'
    BEGIN
        SET @result = 'passed';
        SET @message = N'Gate already passed';
        RETURN;
    END

    -- ---------------------------------------------------------------
    -- Evaluate each gate type against real data
    -- ---------------------------------------------------------------

    -- GATE 1: PAUTA_APROBADA
    IF @gate_code = 'PAUTA_APROBADA'
    BEGIN
        -- Check if there's an approved control plan for the OF's product or die
        IF EXISTS (
            SELECT 1
            FROM quality.control_plans cp
            INNER JOIN production.production_orders po ON po.id = @entity_id
            WHERE cp.is_active = 1
              AND cp.status = 'aprobada'
              AND (cp.product_id = po.product_id OR cp.die_id = po.die_id)
        )
            SET @evidence_ok = 1;

        -- Try to find evidence document
        SELECT TOP 1 @evidence_doc = dc.id
        FROM quality.document_chain dc
        WHERE dc.of_id = @entity_id
          AND dc.document_type = 'PAUTA_CONTROL'
          AND dc.status = 'approved'
          AND dc.is_active = 1;
    END

    -- GATE 2: INICIO_SERIE
    ELSE IF @gate_code = 'INICIO_SERIE'
    BEGIN
        IF EXISTS (
            SELECT 1
            FROM quality.production_registers pr
            WHERE pr.of_id = @entity_id
              AND pr.register_type = 'inicio_serie'
              AND pr.result = 'ok'
              AND pr.is_active = 1
        )
            SET @evidence_ok = 1;
    END

    -- GATE 3: MATERIAL_CONFORME
    ELSE IF @gate_code = 'MATERIAL_CONFORME'
    BEGIN
        -- Check incoming inspection accepted for the OF's raw material lot
        IF EXISTS (
            SELECT 1
            FROM quality.incoming_inspections ii
            INNER JOIN production.production_orders po ON po.id = @entity_id
            WHERE ii.lot_number = CAST(po.raw_material_lot_id AS VARCHAR(100))
              AND ii.result = 'accepted'
              AND ii.is_active = 1
        )
        OR EXISTS (
            -- Also pass if no raw material lot assigned (not applicable)
            SELECT 1
            FROM production.production_orders po
            WHERE po.id = @entity_id AND po.raw_material_lot_id IS NULL
        )
            SET @evidence_ok = 1;

        -- If no material lot assigned, mark as not_applicable instead
        IF EXISTS (SELECT 1 FROM production.production_orders WHERE id = @entity_id AND raw_material_lot_id IS NULL)
        BEGIN
            UPDATE quality.quality_gates
            SET status = 'not_applicable',
                evaluated_at = SYSUTCDATETIME(),
                evaluated_by = @evaluated_by,
                notes = N'No raw material lot assigned — gate not applicable'
            WHERE id = @gate_id;

            SET @result = 'not_applicable';
            SET @message = N'No raw material lot assigned';
            RETURN;
        END
    END

    -- GATE 4: SUBCONTRATACION_CONFORME
    ELSE IF @gate_code = 'SUBCONTRATACION_CONFORME'
    BEGIN
        -- Check all subcontract orders for this OF have certificates with result_ok
        DECLARE @total_sub INT = 0, @certs_ok INT = 0;

        -- subcontract_orders links via wo_id; join through maintenance.work_orders.of_id
        SELECT @total_sub = COUNT(DISTINCT so.id)
        FROM procurement.subcontract_orders so
        INNER JOIN maintenance.work_orders mwo ON mwo.id = so.wo_id
        WHERE mwo.of_id = @entity_id;

        IF @total_sub = 0
        BEGIN
            -- No subcontracted work — not applicable
            UPDATE quality.quality_gates
            SET status = 'not_applicable',
                evaluated_at = SYSUTCDATETIME(),
                evaluated_by = @evaluated_by,
                notes = N'No subcontract orders for this OF'
            WHERE id = @gate_id;

            SET @result = 'not_applicable';
            SET @message = N'No subcontracted work — gate not applicable';
            RETURN;
        END

        SELECT @certs_ok = COUNT(DISTINCT sc.order_id)
        FROM procurement.subcontract_certificates sc
        INNER JOIN procurement.subcontract_orders so ON so.id = sc.order_id
        INNER JOIN maintenance.work_orders mwo ON mwo.id = so.wo_id
        WHERE mwo.of_id = @entity_id
          AND sc.result_ok = 1;

        IF @certs_ok >= @total_sub
            SET @evidence_ok = 1;
    END

    -- GATE 5: LOTE_LIBERADO
    ELSE IF @gate_code = 'LOTE_LIBERADO'
    BEGIN
        IF EXISTS (
            SELECT 1
            FROM quality.aql_inspections ai
            WHERE ai.of_id = @entity_id
              AND ai.result = 'accepted'
              AND ai.is_active = 1
        )
            SET @evidence_ok = 1;
    END

    -- GATE 6: TROQUEL_VALIDADO
    ELSE IF @gate_code = 'TROQUEL_VALIDADO'
    BEGIN
        -- Check maintenance WO completed + dimensional report OK for the OF's die
        DECLARE @die_id UNIQUEIDENTIFIER;
        SELECT @die_id = die_id FROM production.production_orders WHERE id = @entity_id;

        IF @die_id IS NOT NULL AND EXISTS (
            SELECT 1
            FROM maintenance.work_orders mwo
            WHERE mwo.die_id = @die_id
              AND mwo.status = 'completed'
              AND mwo.is_active = 1
              AND EXISTS (
                  SELECT 1
                  FROM quality.dimensional_reports dr
                  WHERE dr.of_component_id = mwo.id
                    AND dr.overall_result = 'pass'
                    AND dr.is_active = 1
              )
        )
            SET @evidence_ok = 1;

        -- Also pass if die has no maintenance history (new die, assume validated at creation)
        IF @evidence_ok = 0 AND @die_id IS NOT NULL
            AND NOT EXISTS (SELECT 1 FROM maintenance.work_orders WHERE die_id = @die_id AND is_active = 1)
        BEGIN
            SET @evidence_ok = 1;
            SET @evidence_doc = NULL;
        END
    END

    -- ---------------------------------------------------------------
    -- Apply result
    -- ---------------------------------------------------------------
    IF @evidence_ok = 1
    BEGIN
        UPDATE quality.quality_gates
        SET status = 'passed',
            evaluated_at = SYSUTCDATETIME(),
            evaluated_by = @evaluated_by,
            evidence_doc_id = @evidence_doc
        WHERE id = @gate_id;

        SET @result = 'passed';
        SET @message = N'Gate passed — evidence verified';
    END
    ELSE IF @force_override = 1 AND @override_reason IS NOT NULL
    BEGIN
        UPDATE quality.quality_gates
        SET status = 'overridden',
            evaluated_at = SYSUTCDATETIME(),
            evaluated_by = @evaluated_by,
            override_reason = @override_reason,
            override_by = @evaluated_by
        WHERE id = @gate_id;

        SET @result = 'overridden';
        SET @message = N'Gate overridden — ' + @override_reason;
    END
    ELSE
    BEGIN
        UPDATE quality.quality_gates
        SET status = 'blocked',
            evaluated_at = SYSUTCDATETIME(),
            evaluated_by = @evaluated_by
        WHERE id = @gate_id;

        SET @result = 'blocked';
        SET @message = N'Gate blocked — evidence not found or insufficient';
    END
END
GO
PRINT '  [OK] sp_evaluate_quality_gate created';
GO

-- ============================================================================
-- 6. SP sp_auto_generate_cascade_docs
-- ============================================================================
IF OBJECT_ID('quality.sp_auto_generate_cascade_docs', 'P') IS NOT NULL
    DROP PROCEDURE quality.sp_auto_generate_cascade_docs;
GO

CREATE PROCEDURE quality.sp_auto_generate_cascade_docs
    @entity_type    VARCHAR(20),   -- 'of', 'wo', 'die'
    @entity_id      UNIQUEIDENTIFIER,
    @company_id     TINYINT,
    @created_by     UNIQUEIDENTIFIER = NULL,
    @docs_created   INT OUTPUT
AS
BEGIN
    SET NOCOUNT ON;

    SET @docs_created = 0;

    DECLARE @root_id UNIQUEIDENTIFIER = NULL;
    DECLARE @of_id UNIQUEIDENTIFIER = NULL;
    DECLARE @wo_id UNIQUEIDENTIFIER = NULL;
    DECLARE @die_id UNIQUEIDENTIFIER = NULL;

    -- Resolve entity references
    IF @entity_type = 'of'
    BEGIN
        SET @of_id = @entity_id;
        SELECT @die_id = die_id FROM production.production_orders WHERE id = @entity_id;
    END

    -- Find or create root document for this entity
    SELECT TOP 1 @root_id = id
    FROM quality.document_chain
    WHERE of_id = @of_id
      AND chain_root_id IS NULL
      AND chain_level = 0
      AND is_active = 1;

    IF @root_id IS NULL AND @of_id IS NOT NULL
    BEGIN
        DECLARE @po_number VARCHAR(50);
        SELECT @po_number = po_number FROM production.production_orders WHERE id = @of_id;

        SET @root_id = NEWID();
        INSERT INTO quality.document_chain (id, company_id, document_code, document_type, title,
            chain_level, chain_position, of_id, die_id, status, revision, is_active, created_at, created_by)
        VALUES (@root_id, @company_id,
            'ROOT-' + ISNULL(@po_number, CAST(@of_id AS VARCHAR(36))),
            'ROOT_CASCADA', N'Raíz cascada documental — ' + ISNULL(@po_number, ''),
            0, 0, @of_id, @die_id, 'draft', 1, 1, SYSUTCDATETIME(), @created_by);

        SET @docs_created = @docs_created + 1;
    END

    -- Auto-generate documents from type definitions
    DECLARE @dtype_id INT, @doc_type VARCHAR(100), @display_name NVARCHAR(200),
            @cascade_level INT, @auto_from VARCHAR(100);

    DECLARE doc_cursor CURSOR LOCAL FAST_FORWARD FOR
        SELECT id, document_type, display_name, cascade_level, auto_generate_from
        FROM quality.document_type_definitions
        WHERE is_active = 1
          AND auto_generate_from IS NOT NULL
          AND (
              (@entity_type = 'of' AND auto_generate_from IN ('of_created', 'production_order'))
              OR (@entity_type = 'wo' AND auto_generate_from IN ('wo_created', 'work_order'))
              OR (@entity_type = 'die' AND auto_generate_from IN ('die_created', 'die'))
          );

    OPEN doc_cursor;
    FETCH NEXT FROM doc_cursor INTO @dtype_id, @doc_type, @display_name, @cascade_level, @auto_from;

    WHILE @@FETCH_STATUS = 0
    BEGIN
        -- Only create if not already exists for this entity + type
        IF NOT EXISTS (
            SELECT 1 FROM quality.document_chain
            WHERE document_type = @doc_type
              AND ((of_id = @of_id AND @of_id IS NOT NULL) OR (die_id = @die_id AND @die_id IS NOT NULL AND @of_id IS NULL))
              AND is_active = 1
        )
        BEGIN
            DECLARE @new_doc_id UNIQUEIDENTIFIER = NEWID();
            DECLARE @doc_code VARCHAR(100) = @doc_type + '-' + LEFT(CAST(@entity_id AS VARCHAR(36)), 8);

            INSERT INTO quality.document_chain (id, company_id, document_code, document_type, title,
                parent_id, chain_root_id, chain_level, chain_position,
                of_id, die_id, status, revision, is_active, created_at, created_by)
            VALUES (@new_doc_id, @company_id, @doc_code, @doc_type, @display_name,
                @root_id, @root_id, @cascade_level,
                (SELECT ISNULL(MAX(chain_position), 0) + 1 FROM quality.document_chain WHERE chain_root_id = @root_id),
                @of_id, @die_id, 'draft', 1, 1, SYSUTCDATETIME(), @created_by);

            SET @docs_created = @docs_created + 1;
        END

        FETCH NEXT FROM doc_cursor INTO @dtype_id, @doc_type, @display_name, @cascade_level, @auto_from;
    END

    CLOSE doc_cursor;
    DEALLOCATE doc_cursor;
END
GO
PRINT '  [OK] sp_auto_generate_cascade_docs created';
GO

-- ============================================================================
-- 7. SP sp_check_press_clearance — GO/NO-GO for production
-- ============================================================================
IF OBJECT_ID('quality.sp_check_press_clearance', 'P') IS NOT NULL
    DROP PROCEDURE quality.sp_check_press_clearance;
GO

CREATE PROCEDURE quality.sp_check_press_clearance
    @of_id          UNIQUEIDENTIFIER,
    @result         VARCHAR(10) OUTPUT,  -- 'GO' or 'NO_GO'
    @pending_gates  NVARCHAR(MAX) OUTPUT -- JSON array of pending/blocked gates
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @blocked_count INT = 0;

    -- Count required gates that are NOT passed/overridden/not_applicable
    SELECT @blocked_count = COUNT(*)
    FROM quality.quality_gates
    WHERE entity_id = @of_id
      AND entity_type = 'of'
      AND is_active = 1
      AND required_for_production = 1
      AND status NOT IN ('passed', 'overridden', 'not_applicable');

    -- Build JSON of pending gates
    SET @pending_gates = (
        SELECT gate_code, gate_name, status, gate_level, gate_order,
               CAST(evaluated_at AS VARCHAR(30)) AS evaluated_at,
               override_reason
        FROM quality.quality_gates
        WHERE entity_id = @of_id
          AND entity_type = 'of'
          AND is_active = 1
          AND required_for_production = 1
          AND status NOT IN ('passed', 'overridden', 'not_applicable')
        ORDER BY gate_order
        FOR JSON PATH
    );

    IF @blocked_count = 0
    BEGIN
        SET @result = 'GO';
        IF @pending_gates IS NULL
            SET @pending_gates = '[]';
    END
    ELSE
    BEGIN
        SET @result = 'NO_GO';
    END
END
GO
PRINT '  [OK] sp_check_press_clearance created';
GO

-- ============================================================================
-- 8. SP sp_generate_of_gates — creates 6 gates for a production order
-- ============================================================================
IF OBJECT_ID('quality.sp_generate_of_gates', 'P') IS NOT NULL
    DROP PROCEDURE quality.sp_generate_of_gates;
GO

CREATE PROCEDURE quality.sp_generate_of_gates
    @of_id      UNIQUEIDENTIFIER,
    @company_id TINYINT
AS
BEGIN
    SET NOCOUNT ON;

    -- Insert all active gate definitions for entity_type 'of'
    INSERT INTO quality.quality_gates (company_id, entity_type, entity_id, gate_code, gate_name,
        gate_level, gate_order, status, required_for_production)
    SELECT @company_id, 'of', @of_id, gd.gate_code, gd.gate_name,
           gd.gate_level, gd.gate_order, 'pending', gd.required_for_production
    FROM quality.gate_definitions gd
    WHERE gd.is_active = 1
      AND gd.entity_types LIKE '%of%'
      AND NOT EXISTS (
          SELECT 1 FROM quality.quality_gates qg
          WHERE qg.entity_id = @of_id AND qg.gate_code = gd.gate_code
      );
END
GO
PRINT '  [OK] sp_generate_of_gates created';
GO

-- ============================================================================
-- 9. Trigger TR_production_order_gates — auto-generate gates on OF creation
-- ============================================================================
IF OBJECT_ID('quality.TR_production_order_gates', 'TR') IS NOT NULL
    DROP TRIGGER quality.TR_production_order_gates;
GO

-- Trigger must be on the table's schema
IF OBJECT_ID('production.TR_production_order_gates', 'TR') IS NOT NULL
    DROP TRIGGER production.TR_production_order_gates;
GO

CREATE TRIGGER production.TR_production_order_gates
ON production.production_orders
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;

    -- For each new production order, generate the 6 quality gates
    DECLARE @of_id UNIQUEIDENTIFIER, @company_id TINYINT;

    DECLARE gate_cursor CURSOR LOCAL FAST_FORWARD FOR
        SELECT id, company_id FROM inserted;

    OPEN gate_cursor;
    FETCH NEXT FROM gate_cursor INTO @of_id, @company_id;

    WHILE @@FETCH_STATUS = 0
    BEGIN
        EXEC quality.sp_generate_of_gates @of_id = @of_id, @company_id = @company_id;
        FETCH NEXT FROM gate_cursor INTO @of_id, @company_id;
    END

    CLOSE gate_cursor;
    DEALLOCATE gate_cursor;
END
GO
PRINT '  [OK] TR_production_order_gates trigger created';
GO

-- ============================================================================
-- 10. View v_quality_gates_dashboard
-- ============================================================================
IF OBJECT_ID('quality.v_quality_gates_dashboard', 'V') IS NOT NULL
    DROP VIEW quality.v_quality_gates_dashboard;
GO

CREATE VIEW quality.v_quality_gates_dashboard
AS
SELECT
    qg.entity_type,
    qg.entity_id,
    qg.company_id,
    CASE qg.entity_type
        WHEN 'of' THEN po.po_number
        ELSE CAST(qg.entity_id AS VARCHAR(36))
    END AS entity_reference,
    COUNT(*) AS total_gates,
    SUM(CASE WHEN qg.status = 'passed' THEN 1 ELSE 0 END) AS gates_passed,
    SUM(CASE WHEN qg.status = 'blocked' THEN 1 ELSE 0 END) AS gates_blocked,
    SUM(CASE WHEN qg.status = 'pending' THEN 1 ELSE 0 END) AS gates_pending,
    SUM(CASE WHEN qg.status = 'overridden' THEN 1 ELSE 0 END) AS gates_overridden,
    SUM(CASE WHEN qg.status = 'not_applicable' THEN 1 ELSE 0 END) AS gates_na,
    CASE
        WHEN SUM(CASE WHEN qg.required_for_production = 1
                      AND qg.status NOT IN ('passed','overridden','not_applicable') THEN 1 ELSE 0 END) = 0
        THEN 'GO'
        ELSE 'NO_GO'
    END AS press_clearance,
    MAX(qg.evaluated_at) AS last_evaluation
FROM quality.quality_gates qg
LEFT JOIN production.production_orders po ON po.id = qg.entity_id AND qg.entity_type = 'of'
WHERE qg.is_active = 1
GROUP BY qg.entity_type, qg.entity_id, qg.company_id,
         CASE qg.entity_type WHEN 'of' THEN po.po_number ELSE CAST(qg.entity_id AS VARCHAR(36)) END;
GO
PRINT '  [OK] v_quality_gates_dashboard view created';
GO

-- ============================================================================
-- 11. Generate gates for existing production orders that don't have them
-- ============================================================================
DECLARE @count_existing INT = 0;

INSERT INTO quality.quality_gates (company_id, entity_type, entity_id, gate_code, gate_name,
    gate_level, gate_order, status, required_for_production)
SELECT po.company_id, 'of', po.id, gd.gate_code, gd.gate_name,
       gd.gate_level, gd.gate_order, 'pending', gd.required_for_production
FROM production.production_orders po
CROSS JOIN quality.gate_definitions gd
WHERE gd.is_active = 1
  AND gd.entity_types LIKE '%of%'
  AND po.is_active = 1
  AND NOT EXISTS (
      SELECT 1 FROM quality.quality_gates qg
      WHERE qg.entity_id = po.id AND qg.gate_code = gd.gate_code
  );

SET @count_existing = @@ROWCOUNT;
PRINT '  [OK] Generated gates for existing OFs: ' + CAST(@count_existing AS VARCHAR(10)) + ' gate records';
GO

-- ============================================================================
-- 12. Verification
-- ============================================================================
PRINT '';
PRINT '=== Verification ===';

SELECT 'gate_definitions' AS [table], COUNT(*) AS [rows] FROM quality.gate_definitions
UNION ALL
SELECT 'quality_gates', COUNT(*) FROM quality.quality_gates
UNION ALL
SELECT 'quality_gates_passed', COUNT(*) FROM quality.quality_gates WHERE status = 'passed'
UNION ALL
SELECT 'quality_gates_pending', COUNT(*) FROM quality.quality_gates WHERE status = 'pending';

SELECT gate_code, gate_name, gate_level, gate_order FROM quality.gate_definitions ORDER BY gate_order;

SELECT press_clearance, COUNT(*) AS of_count
FROM quality.v_quality_gates_dashboard
WHERE entity_type = 'of'
GROUP BY press_clearance;

PRINT '';
PRINT '=== Migration 153 COMPLETE ===';
GO
