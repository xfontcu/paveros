-- =============================================================================
-- V634 — Tablas base DFMEA/PFMEA + vinculación change_orders a die_component
-- =============================================================================
-- Sprint H3 Concilio — Director 2026-05-31
--
-- PROBLEMA RAÍZ:
--   V616 añadió dfmea_row_id/pfmea_row_id a engineering.die_components como
--   "FK futura" (sin REFERENCES) porque las tablas destino no existían aún.
--   Esta migración materializa dichas tablas y formaliza las FK pendientes.
--
-- CONTENIDO:
--   F1. engineering.dfmea_rows (Design FMEA — AIAG-VDA PFMEA 2019 §4)
--   F2. engineering.pfmea_rows (Process FMEA — AIAG-VDA PFMEA 2019 §5)
--   F3. FK formales desde die_components → dfmea_rows / pfmea_rows
--   F4. ALTER engineering.change_orders: affected_die_component_id
--   F5. ALTER engineering.change_orders: ecr_ecn_status ECR→ECN workflow
--   F6. Índice IX_change_orders_die_component (filtered)
--   F7. INV-COMP-CHANGE-CUSTOMER-APPROVAL (IATF 16949 §8.3.6)
--   F8. Registro migration_history
--
-- NORMA: AIAG-VDA PFMEA 2019 (1ª ed.) + IATF 16949:2016 §8.3.6
--        "Customer approval required before implementing design changes."
-- ESTILO: idempotente · solo aditivo · SYSUTCDATETIME() · XACT_ABORT ON
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

PRINT '════ V634 START ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' ════';
GO

-- ─── F1. engineering.dfmea_rows ───────────────────────────────────────────────
-- DFMEA = Design FMEA. Cada fila representa un modo de fallo de diseño
-- a nivel componente de troquel. Relación N:1 die_component → dfmea_row
-- (varios componentes pueden compartir la misma fila DFMEA si tienen el
-- mismo modo de fallo, p.ej. todos los punzones 1.2379 del mismo troquel).
--
-- RPN = S × O × D calculado PERSISTED (legacy AIAG-1994).
-- Action Priority (H/M/L) sigue tabla AIAG-VDA 2019 (no fórmula).
-- =============================================================================
IF OBJECT_ID('engineering.dfmea_rows') IS NULL
BEGIN
    CREATE TABLE engineering.dfmea_rows (
        -- ── Identificación ──────────────────────────────────────────────────
        id                       UNIQUEIDENTIFIER NOT NULL
                                     CONSTRAINT PK_dfmea_rows PRIMARY KEY CLUSTERED
                                     DEFAULT NEWSEQUENTIALID(),
        dfmea_code               VARCHAR(50)      NOT NULL,   -- p.ej. 'DFMEA-M2395-001'
        -- ── Función y modo de fallo (AIAG-VDA PFMEA §4.2) ──────────────────
        component_function       NVARCHAR(500)    NOT NULL,   -- "Cortar chapa 1.5mm DC01"
        potential_failure_mode   NVARCHAR(500)    NOT NULL,   -- "Rotura prematura por fatiga"
        potential_effects        NVARCHAR(MAX)    NULL,       -- efectos en el proceso/cliente
        -- ── Severity (S) — AIAG-VDA Tabla 5-6 ─────────────────────────────
        severity                 INT              NOT NULL
                                     CONSTRAINT CK_dfmea_severity CHECK (severity BETWEEN 1 AND 10),
        -- ── Ocurrencia (O) — AIAG-VDA Tabla 5-7 ───────────────────────────
        potential_causes         NVARCHAR(MAX)    NULL,       -- causas raíz identificadas
        occurrence               INT              NOT NULL
                                     CONSTRAINT CK_dfmea_occurrence CHECK (occurrence BETWEEN 1 AND 10),
        -- ── Detección (D) — AIAG-VDA Tabla 5-8 ────────────────────────────
        current_design_controls  NVARCHAR(MAX)    NULL,       -- controles de diseño actuales
        detection                INT              NOT NULL
                                     CONSTRAINT CK_dfmea_detection CHECK (detection BETWEEN 1 AND 10),
        -- ── Action Priority (AP) — AIAG-VDA 2019 tabla combinada S×O×D ────
        action_priority          VARCHAR(1)       NOT NULL
                                     CONSTRAINT CK_dfmea_action_priority CHECK (action_priority IN ('H','M','L')),
        -- ── RPN legacy (COMPUTED PERSISTED) ─────────────────────────────────
        rpn                      AS (CAST(severity AS INT) * CAST(occurrence AS INT) * CAST(detection AS INT))
                                     PERSISTED,               -- rango 1-1000; solo referencia legacy
        -- ── Acciones recomendadas ────────────────────────────────────────────
        recommended_actions      NVARCHAR(MAX)    NULL,
        responsible_id           UNIQUEIDENTIFIER NULL,       -- FK a hr.staff (sin FK formal: tabla puede no existir aún)
        target_date              DATE             NULL,
        completed_at             DATETIME2(3)     NULL,       -- NULL = acción pendiente
        -- ── Trazabilidad ─────────────────────────────────────────────────────
        is_active                BIT              NOT NULL DEFAULT 1,
        created_at               DATETIME2(3)     NOT NULL DEFAULT SYSUTCDATETIME(),
        created_by               UNIQUEIDENTIFIER NULL,
        modified_at              DATETIME2(3)     NULL,
        modified_by              UNIQUEIDENTIFIER NULL,
        company_id               UNIQUEIDENTIFIER NULL,
        is_demo_data             BIT              NOT NULL DEFAULT 0,
        -- ── Unicidad ─────────────────────────────────────────────────────────
        CONSTRAINT UQ_dfmea_rows_code UNIQUE (dfmea_code)
    );
    PRINT '  [F1] engineering.dfmea_rows creada (AIAG-VDA DFMEA 2019)';
END
ELSE PRINT '  [F1] engineering.dfmea_rows ya existía';
GO

-- ─── F2. engineering.pfmea_rows ───────────────────────────────────────────────
-- PFMEA = Process FMEA. Estructura análoga a DFMEA + columnas de proceso.
-- Un die_component puede estar implicado en varios pasos de proceso
-- (torneado, rectificado, tratamiento térmico, coating) → misma fila PFMEA.
-- =============================================================================
IF OBJECT_ID('engineering.pfmea_rows') IS NULL
BEGIN
    CREATE TABLE engineering.pfmea_rows (
        -- ── Identificación ──────────────────────────────────────────────────
        id                       UNIQUEIDENTIFIER NOT NULL
                                     CONSTRAINT PK_pfmea_rows PRIMARY KEY CLUSTERED
                                     DEFAULT NEWSEQUENTIALID(),
        pfmea_code               VARCHAR(50)      NOT NULL,   -- p.ej. 'PFMEA-M2395-001'
        -- ── Estructura de proceso (añadidas respecto a DFMEA) ───────────────
        process_step             NVARCHAR(200)    NOT NULL,   -- "OP-040 Rectificado plano"
        process_function         NVARCHAR(500)    NOT NULL,   -- "Obtener planitud ≤ 0.01 mm"
        -- ── Modo de fallo y efectos ──────────────────────────────────────────
        potential_failure_mode   NVARCHAR(500)    NOT NULL,   -- "Deformación térmica en grinding"
        potential_effects        NVARCHAR(MAX)    NULL,
        -- ── Severity (S) ────────────────────────────────────────────────────
        severity                 INT              NOT NULL
                                     CONSTRAINT CK_pfmea_severity CHECK (severity BETWEEN 1 AND 10),
        -- ── Ocurrencia (O) ──────────────────────────────────────────────────
        potential_causes         NVARCHAR(MAX)    NULL,
        occurrence               INT              NOT NULL
                                     CONSTRAINT CK_pfmea_occurrence CHECK (occurrence BETWEEN 1 AND 10),
        -- ── Detección (D) ───────────────────────────────────────────────────
        current_process_controls NVARCHAR(MAX)    NULL,       -- controles de proceso actuales
        detection                INT              NOT NULL
                                     CONSTRAINT CK_pfmea_detection CHECK (detection BETWEEN 1 AND 10),
        -- ── Action Priority ──────────────────────────────────────────────────
        action_priority          VARCHAR(1)       NOT NULL
                                     CONSTRAINT CK_pfmea_action_priority CHECK (action_priority IN ('H','M','L')),
        -- ── RPN legacy PERSISTED ─────────────────────────────────────────────
        rpn                      AS (CAST(severity AS INT) * CAST(occurrence AS INT) * CAST(detection AS INT))
                                     PERSISTED,
        -- ── Acciones recomendadas ────────────────────────────────────────────
        recommended_actions      NVARCHAR(MAX)    NULL,
        responsible_id           UNIQUEIDENTIFIER NULL,
        target_date              DATE             NULL,
        completed_at             DATETIME2(3)     NULL,
        -- ── Vínculo con plan de control ──────────────────────────────────────
        -- Un PFMEA alimenta directamente el Plan de Control (IATF §8.6.2)
        control_plan_id          UNIQUEIDENTIFIER NULL,       -- FK futura a quality.control_plans
        -- ── Trazabilidad ─────────────────────────────────────────────────────
        is_active                BIT              NOT NULL DEFAULT 1,
        created_at               DATETIME2(3)     NOT NULL DEFAULT SYSUTCDATETIME(),
        created_by               UNIQUEIDENTIFIER NULL,
        modified_at              DATETIME2(3)     NULL,
        modified_by              UNIQUEIDENTIFIER NULL,
        company_id               UNIQUEIDENTIFIER NULL,
        is_demo_data             BIT              NOT NULL DEFAULT 0,
        -- ── Unicidad ─────────────────────────────────────────────────────────
        CONSTRAINT UQ_pfmea_rows_code UNIQUE (pfmea_code)
    );
    PRINT '  [F2] engineering.pfmea_rows creada (AIAG-VDA PFMEA 2019)';
END
ELSE PRINT '  [F2] engineering.pfmea_rows ya existía';
GO

-- ─── F3. Formalizar FK pendientes desde V616 ─────────────────────────────────
-- V616 añadió dfmea_row_id y pfmea_row_id como columnas sin REFERENCES.
-- Ahora que las tablas existen se añaden los FK constraints.
-- =============================================================================

-- F3a. FK die_components.dfmea_row_id → engineering.dfmea_rows(id)
IF NOT EXISTS (
    SELECT 1 FROM sys.foreign_keys
    WHERE name = 'FK_die_components_dfmea_row'
      AND parent_object_id = OBJECT_ID('engineering.die_components')
)
BEGIN
    ALTER TABLE engineering.die_components
        ADD CONSTRAINT FK_die_components_dfmea_row
            FOREIGN KEY (dfmea_row_id) REFERENCES engineering.dfmea_rows(id);
    PRINT '  [F3a] FK_die_components_dfmea_row añadido';
END
ELSE PRINT '  [F3a] FK_die_components_dfmea_row ya existía';
GO

-- F3b. FK die_components.pfmea_row_id → engineering.pfmea_rows(id)
IF NOT EXISTS (
    SELECT 1 FROM sys.foreign_keys
    WHERE name = 'FK_die_components_pfmea_row'
      AND parent_object_id = OBJECT_ID('engineering.die_components')
)
BEGIN
    ALTER TABLE engineering.die_components
        ADD CONSTRAINT FK_die_components_pfmea_row
            FOREIGN KEY (pfmea_row_id) REFERENCES engineering.pfmea_rows(id);
    PRINT '  [F3b] FK_die_components_pfmea_row añadido';
END
ELSE PRINT '  [F3b] FK_die_components_pfmea_row ya existía';
GO

-- ─── F4. ALTER change_orders: affected_die_component_id ──────────────────────
-- Permite vincular un ECO/ECN a un componente específico del troquel, no solo
-- al troquel completo (affected_die_id ya existe). Granularidad IATF §8.3.6:
-- el cambio de diseño puede afectar solo a un punzón, no a todo el troquel.
-- =============================================================================
IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('engineering.change_orders')
      AND name = 'affected_die_component_id'
)
BEGIN
    ALTER TABLE engineering.change_orders
        ADD affected_die_component_id UNIQUEIDENTIFIER NULL
            CONSTRAINT FK_change_orders_die_component
                REFERENCES engineering.die_components(id);
    PRINT '  [F4] affected_die_component_id añadida a change_orders (FK → die_components)';
END
ELSE PRINT '  [F4] affected_die_component_id ya existía';
GO

-- ─── F5. ALTER change_orders: ecr_ecn_status ─────────────────────────────────
-- Ciclo de vida Engineering Change Request (ECR) → Engineering Change Notice (ECN).
-- Separado de la columna 'status' genérica existente porque esta columna
-- modela específicamente el flujo normativo ISO 10007 + IATF §8.3.6:
--   ecr_draft       — redacción inicial del ECR, sin aprobar
--   ecr_submitted   — ECR enviado a Ingeniería para evaluación de impacto
--   ecn_approved    — ECN aprobado (con/sin aprobación cliente)
--   ecn_implemented — cambio físico ejecutado y verificado en BD
--   rejected        — ECR rechazado por Ingeniería o cliente
-- =============================================================================
IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('engineering.change_orders')
      AND name = 'ecr_ecn_status'
)
BEGIN
    ALTER TABLE engineering.change_orders
        ADD ecr_ecn_status VARCHAR(20) NULL
            CONSTRAINT CK_change_orders_ecr_ecn_status
                CHECK (ecr_ecn_status IN (
                    'ecr_draft',
                    'ecr_submitted',
                    'ecn_approved',
                    'ecn_implemented',
                    'rejected'
                ));
    PRINT '  [F5] ecr_ecn_status añadida a change_orders (ECR→ECN workflow ISO 10007)';
END
ELSE PRINT '  [F5] ecr_ecn_status ya existía';
GO

-- ─── F6. Índice filtered: change_orders → die_component ──────────────────────
-- Solo para filas que apuntan a un componente específico (≠ afección a troquel
-- completo). Uso principal: panel "Cambios pendientes por componente" y
-- lookup desde die_component detail page.
-- =============================================================================
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = 'IX_change_orders_die_component'
      AND object_id = OBJECT_ID('engineering.change_orders')
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_change_orders_die_component
        ON engineering.change_orders(affected_die_component_id, ecr_ecn_status)
        INCLUDE (eco_number, title, priority, requires_customer_approval, customer_approved)
        WHERE affected_die_component_id IS NOT NULL;
    PRINT '  [F6] IX_change_orders_die_component creado (filtered)';
END
ELSE PRINT '  [F6] IX_change_orders_die_component ya existía';
GO

-- ─── F7. Invariante: aprobación cliente obligatoria antes de implementar ──────
-- IATF 16949:2016 §8.3.6: "The organization shall obtain documented approval
-- from the customer before implementing a design change, when required."
-- Regla: si requires_customer_approval = 1, entonces customer_approved = 1
-- ANTES de que ecr_ecn_status pase a 'ecn_implemented'.
-- La query de verificación devuelve 0 = sin violaciones (= PASS).
-- =============================================================================
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-COMP-CHANGE-CUSTOMER-APPROVAL')
BEGIN
    INSERT INTO dbo.business_invariants
        (id, code, name, description, category, ers_section, biblia_reference,
         enforcement_mechanism, verification_query, violation_severity, is_active, created_at)
    VALUES (
        NEWID(),
        'INV-COMP-CHANGE-CUSTOMER-APPROVAL',
        N'ECN implementado requiere aprobación cliente previa (IATF §8.3.6)',
        N'Ningún change_order con requires_customer_approval = 1 puede tener '
        + N'ecr_ecn_status = ''ecn_implemented'' sin customer_approved = 1. '
        + N'IATF 16949:2016 §8.3.6: la organización debe obtener aprobación '
        + N'documentada del cliente antes de implementar cambios de diseño '
        + N'cuando sea requerida. Aplica a cambios en troqueles o componentes '
        + N'que afecten a características del producto entregado al cliente.',
        'compliance',
        'BD',
        N'V634 Director 2026-05-31 · Sprint H3 Concilio · IATF 16949:2016 §8.3.6',
        N'Invariante nightly + CHECK en backend al intentar transicionar a ecn_implemented.',
        N'SELECT COUNT(*) AS violations '
        + N'FROM engineering.change_orders '
        + N'WHERE is_active = 1 '
        + N'  AND requires_customer_approval = 1 '
        + N'  AND ecr_ecn_status = ''ecn_implemented'' '
        + N'  AND (customer_approved IS NULL OR customer_approved = 0)',
        'CRITICAL',
        1,
        SYSUTCDATETIME()
    );
    PRINT '  [F7] INV-COMP-CHANGE-CUSTOMER-APPROVAL registrado (compliance · CRITICAL)';
END
ELSE PRINT '  [F7] INV-COMP-CHANGE-CUSTOMER-APPROVAL ya existía';
GO

-- ─── F8. Registro migration_history ──────────────────────────────────────────
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '634')
    INSERT INTO dbo.migration_history
        (version, script_name, checksum, applied_by, applied_at, success,
         created_at, created_by, modified_at, modified_by)
    VALUES (
        '634',
        'V634_change_orders_dfmea_pfmea_bases.sql',
        '__V634_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1,
        SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME()
    );
GO

PRINT '════ V634 DONE — dfmea_rows + pfmea_rows + FK V616 + change_orders ECR/ECN + INV CRITICAL ════';
GO
