-- =============================================================================
-- GAP_facturacion_sps_failsafe_2026_06_14.sql
-- PaverOS · Módulo: Facturación Interna (3 flujos controlados FAIL-SAFE)
-- Autor : Sonnet (SQL/SSMS) — equipo PaverOS
-- Fecha  : 2026-06-14
-- BD     : PaverBD_STAGING   Servidor: PAVER-TEC-6
--
-- OBJETIVO
--   Cerrar los 3 flujos de facturación interna como PROCEDIMIENTOS CONTROLADOS
--   (NO triggers auto-disparados; los llama el backend o un job programado).
--   FAIL-SAFE: @is_demo_data BIT = 1 por defecto → nada entra en el ledger
--   REAL hasta que se llame explícitamente con @is_demo_data = 0.
--
-- PROCEDIMIENTOS
--   1. procurement.sp_spare_reorder_check
--        stock<mínimo → purchase_requisition (SIN insertar req_seq IDENTITY)
--   2. commercial.sp_charge_nonquality_to_production
--        incidente OF negligencia → internal_invoice + cost_imputation
--   3. maintenance.sp_impute_predictive_to_maintenance
--        causa predictiva → cost_imputation a presupuesto Mantenimiento
--
-- REGLAS APLICADAS
--   · ADITIVO: CREATE OR ALTER (idempotente)
--   · REVERSIBLE: sección DROP al pie (comentada)
--   · FAIL-SAFE: @is_demo_data=1 por defecto, FK validadas antes de INSERT
--   · root_cause_category: valores reales CHECK (man/machine/material/method/
--       environment/measurement)
--   · marcadores origen (NEGLIGENCIA/PREDICTIVO) → campo notes/concept, NUNCA
--     como FK created_by
--   · req_seq es IDENTITY → NO se inserta
--   · COLUMNAS COMPUTED (error 271 — NO se pueden insertar, se autogeneran):
--       procurement.purchase_requisitions.requisition_code  = 'REQ-'+right('000000'+req_seq,6)
--       procurement.requisition_lines.estimated_total_eur   = quantity*isnull(estimated_unit_price_eur,0)
--       commercial.internal_invoices.total_eur              = quantity*unit_price_eur
--     → NINGUNA de las 3 aparece en ningún INSERT de este script.
--   · SP1 @requester_staff_id → FK box00_adn.staff (única FK real de purchase_requisitions.requester_id)
--   · SP1 tabla real = procurement.requisition_lines (NO purchase_requisition_lines)
--   · SP1 material_id en línea = die_components.material_id → master.materials (Opción A, 1227/1227 match)
--   · created_by en commercial.internal_invoices = uniqueidentifier FK staff
--   · created_by en nexus.cost_imputations     = uniqueidentifier FK users
--   · dome_sentry re-sellado al final
--   · Triple verificación con dato REAL (SELECT que devuelve valor)
--   · GO entre batches; SET QUOTED_IDENTIFIER ON
--
-- DEPARTAMENTOS REALES (company Pàver 1960BF0D-541E-F111-BD92-3CE9F7C1ABEB)
--   DEPT-PROD : AE730CC4-FC64-4F4C-88CE-40AC6B0D145B
--   DEPT-MNT  : A7EE3DEA-0C1F-F111-BD93-3CE9F7C1ABEB
--   CPR       : C7A91B19-5602-427A-A578-47B3CAAD04A0
-- =============================================================================

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

-- =============================================================================
-- SP 1: procurement.sp_spare_reorder_check
-- =============================================================================
-- Escanea maintenance.stock_levels vs maintenance.spare_part_minimum_stock.
-- Por cada componente con available_quantity < minimum_qty que NO tenga ya
-- una requisición en estado draft/pending_approval para ese componente,
-- crea una purchase_requisition (cabecera) + una requisition_line en procurement.
-- req_seq es IDENTITY → NO se inserta (lo genera SQL Server).
--
-- DECISIÓN MATERIAL_ID (Opción A — confirmada read-only 2026-06-14):
--   engineering.die_components.material_id es FK a master.materials.id.
--   Verificación: 1227/1227 die_components activos tienen material_id con
--   match exacto en master.materials (0 sin match). Los candidatos con stock
--   bajo también resuelven correctamente (Acero 1.2379 D2 confirmado).
--   procurement.requisition_lines.material_id también es FK a master.materials.
--   Por tanto: se usa dc.material_id directamente en la línea de requisición.
--   La Opción B (solo cabecera) queda descartada porque el enlace existe y
--   está 100% poblado.
--
-- TABLA CORRECTA: procurement.requisition_lines (NO purchase_requisition_lines).
--   Columnas reales: id, requisition_id, material_id, description, quantity,
--   unit varchar(10) default 'pcs', estimated_unit_price_eur,
--   estimated_total_eur, preferred_supplier_id, created_at, created_by nvarchar,
--   modified_at, modified_by, is_demo_data.  SIN is_active.
--
-- REQUESTER_ID: FK solo a box00_adn.staff (FK fk_pr_requester confirmada).
--   Parámetro renombrado a @requester_staff_id.
--
-- REQUISITION_CODE: COLUMNA COMPUTED — 'REQ-'+right('000000'+req_seq,6).
--   NO se inserta manualmente. SQL Server la autogenera a partir de req_seq (IDENTITY).
--   El intento previo de insertar 'RQ-YYMM-XX' era incorrecto: error 271.
-- =============================================================================

CREATE OR ALTER PROCEDURE procurement.sp_spare_reorder_check
    @requester_staff_id UNIQUEIDENTIFIER,          -- FK box00_adn.staff (obligatorio)
    @company_id         UNIQUEIDENTIFIER,           -- company de contexto (RLS)
    @is_demo_data       BIT = 1,                    -- FAIL-SAFE: 1=demo, 0=ledger real
    @dry_run            BIT = 0,                    -- 1=solo devuelve lo que crearía, sin INSERT
    @rows_created       INT = 0 OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    -- -------------------------------------------------------------------------
    -- Validación de parámetros de entrada
    -- -------------------------------------------------------------------------
    IF @requester_staff_id IS NULL
        THROW 50001, 'sp_spare_reorder_check: @requester_staff_id es obligatorio.', 1;

    IF @company_id IS NULL
        THROW 50002, 'sp_spare_reorder_check: @company_id es obligatorio.', 1;

    -- Validar que @requester_staff_id exista en box00_adn.staff (única FK válida de purchase_requisitions.requester_id)
    IF NOT EXISTS (
        SELECT 1 FROM box00_adn.staff WHERE id = @requester_staff_id AND is_active = 1
    )
        THROW 50003, 'sp_spare_reorder_check: @requester_staff_id no existe en box00_adn.staff activos.', 1;

    -- -------------------------------------------------------------------------
    -- CPR dept_id para esta company (departamento Compras)
    -- -------------------------------------------------------------------------
    DECLARE @dept_cpr UNIQUEIDENTIFIER;
    SELECT TOP 1 @dept_cpr = id
    FROM   box00_adn.departments
    WHERE  code       = 'CPR'
      AND  company_id = @company_id
      AND  is_active  = 1;

    IF @dept_cpr IS NULL
        THROW 50004, 'sp_spare_reorder_check: departamento CPR no encontrado para esta company.', 1;

    -- -------------------------------------------------------------------------
    -- Tabla de trabajo: componentes por debajo del mínimo sin PR pendiente
    -- material_id = dc.material_id (FK a master.materials, 100% poblado)
    -- -------------------------------------------------------------------------
    DECLARE @candidates TABLE (
        component_def_id  UNIQUEIDENTIFIER NOT NULL,
        material_id       UNIQUEIDENTIFIER NOT NULL,   -- dc.material_id → master.materials
        component_desc    NVARCHAR(500)    NULL,
        reorder_qty       INT              NOT NULL,
        available_qty     INT              NOT NULL,
        minimum_qty       INT              NOT NULL
    );

    INSERT INTO @candidates (component_def_id, material_id, component_desc, reorder_qty, available_qty, minimum_qty)
    SELECT
        ms.component_def_id,
        dc.material_id,
        dc.description,
        ms.reorder_qty,
        ISNULL(sl.available_quantity, 0) AS available_qty,
        ms.minimum_qty
    FROM   maintenance.spare_part_minimum_stock ms
    JOIN   engineering.die_components dc
           ON dc.id = ms.component_def_id
          AND dc.is_active = 1
    LEFT JOIN maintenance.stock_levels sl
           ON sl.component_def_id = ms.component_def_id
          AND sl.company_id       = @company_id
          AND sl.is_active        = 1
    WHERE  ms.is_active  = 1
      AND  ISNULL(sl.available_quantity, 0) < ms.minimum_qty
      -- No crear si ya hay una PR abierta (draft/pending_approval) para ese componente
      -- Búsqueda en procurement.requisition_lines (nombre real de la tabla)
      AND  NOT EXISTS (
               SELECT 1
               FROM   procurement.purchase_requisitions pr
               JOIN   procurement.requisition_lines rl
                      ON rl.requisition_id = pr.id
               JOIN   engineering.die_components dc2
                      ON dc2.material_id = rl.material_id
               WHERE  dc2.id        = ms.component_def_id
                 AND  pr.status     IN ('draft', 'pending_approval')
                 AND  pr.company_id = @company_id
           );

    -- -------------------------------------------------------------------------
    -- Si @dry_run=1, devolver candidates y salir sin INSERT
    -- -------------------------------------------------------------------------
    IF @dry_run = 1
    BEGIN
        SELECT
            c.component_def_id,
            c.material_id,
            c.available_qty,
            c.minimum_qty,
            c.reorder_qty,
            'draft' AS would_create_status
        FROM @candidates c;
        RETURN;
    END;

    -- -------------------------------------------------------------------------
    -- INSERT purchase_requisitions (cabecera) + requisition_lines (línea)
    -- req_seq es IDENTITY → NO se incluye en el INSERT
    -- -------------------------------------------------------------------------
    DECLARE @now DATETIME2 = SYSDATETIME();
    SET @rows_created = 0;

    DECLARE @comp_id     UNIQUEIDENTIFIER;
    DECLARE @mat_id      UNIQUEIDENTIFIER;
    DECLARE @comp_desc   NVARCHAR(500);
    DECLARE @req_qty     INT;
    DECLARE @avail_qty   INT;
    DECLARE @min_qty     INT;
    DECLARE @new_pr_id   UNIQUEIDENTIFIER;

    DECLARE cur_candidates CURSOR LOCAL FAST_FORWARD FOR
        SELECT component_def_id, material_id, component_desc, reorder_qty, available_qty, minimum_qty
        FROM @candidates;

    OPEN cur_candidates;
    FETCH NEXT FROM cur_candidates INTO @comp_id, @mat_id, @comp_desc, @req_qty, @avail_qty, @min_qty;

    WHILE @@FETCH_STATUS = 0
    BEGIN
        SET @new_pr_id = NEWID();

        -- requisition_code es COLUMNA COMPUTED: 'REQ-'+right('000000'+req_seq,6)
        -- Se autogenera a partir de req_seq (IDENTITY). NO se inserta manualmente.

        -- Cabecera de requisición
        -- req_seq (IDENTITY) y requisition_code (COMPUTED desde req_seq) se omiten
        INSERT INTO procurement.purchase_requisitions (
            id,
            requester_id,
            department_id,
            urgency,
            status,
            required_date,
            notes,
            company_id,
            created_at,
            created_by,
            is_demo_data
        )
        VALUES (
            @new_pr_id,
            @requester_staff_id,           -- FK box00_adn.staff (validado arriba)
            @dept_cpr,
            'normal',
            'draft',
            DATEADD(DAY, 14, CAST(@now AS DATE)),
            N'Reorden automático por stock bajo mínimo. Componente: ' +
                ISNULL(@comp_desc, CAST(@comp_id AS NVARCHAR(36))) +
                N' | Disponible: ' + CAST(@avail_qty AS NVARCHAR(10)) +
                N' | Mínimo: '     + CAST(@min_qty  AS NVARCHAR(10)) +
                N' | Generado por sp_spare_reorder_check.',
            @company_id,
            @now,
            CAST(@requester_staff_id AS NVARCHAR(256)),
            @is_demo_data
        );

        -- Línea de requisición en procurement.REQUISITION_LINES (nombre real)
        -- material_id = dc.material_id → master.materials (Opción A confirmada)
        -- Columnas reales: id, requisition_id, material_id, description, quantity,
        --   unit, estimated_unit_price_eur, estimated_total_eur, created_at,
        --   created_by nvarchar(256), modified_at, modified_by, is_demo_data
        -- SIN is_active (no existe en esta tabla)
        INSERT INTO procurement.requisition_lines (
            id,
            requisition_id,
            material_id,
            description,
            quantity,
            unit,
            created_at,
            created_by,
            is_demo_data
        )
        VALUES (
            NEWID(),
            @new_pr_id,
            @mat_id,                       -- dc.material_id → FK master.materials validada
            ISNULL(@comp_desc, N'Repuesto de troquel — reorden automático por stock bajo mínimo'),
            CAST(@req_qty AS DECIMAL(18,2)),
            'pcs',
            @now,
            CAST(@requester_staff_id AS NVARCHAR(256)),
            @is_demo_data
        );

        SET @rows_created = @rows_created + 1;

        FETCH NEXT FROM cur_candidates INTO @comp_id, @mat_id, @comp_desc, @req_qty, @avail_qty, @min_qty;
    END;

    CLOSE cur_candidates;
    DEALLOCATE cur_candidates;

    -- Devolver resumen
    SELECT @rows_created AS requisitions_created, @is_demo_data AS is_demo_data_flag;
END;
GO

-- =============================================================================
-- SP 2: commercial.sp_charge_nonquality_to_production
-- =============================================================================
-- Para un incidente OF (of_incident) cuya root_cause_category sea 'man' o
-- 'operator_error-like' (negligencia de operario), crea:
--   a) commercial.internal_invoices  → cargo del coste al departamento Producción
--   b) nexus.cost_imputations        → imputa de DEPT-PROD a ningún proveedor
--      (de_depto_prod → DEPT-PROD mismo, como coste de no-calidad interno)
-- El marcador "NEGLIGENCIA" va en concept/notes, NUNCA en created_by.
-- =============================================================================

CREATE OR ALTER PROCEDURE commercial.sp_charge_nonquality_to_production
    @of_incident_id         UNIQUEIDENTIFIER,   -- FK maintenance.of_incidents.id
    @created_by_staff_id    UNIQUEIDENTIFIER,   -- FK box00_adn.staff (quien ejecuta)
    @created_by_user_id     UNIQUEIDENTIFIER,   -- FK dome_iam.users  (para cost_imputation)
    @company_id             UNIQUEIDENTIFIER,   -- company de contexto
    @is_demo_data           BIT = 1,            -- FAIL-SAFE
    @invoice_id_out         UNIQUEIDENTIFIER = NULL OUTPUT,
    @imputation_id_out      UNIQUEIDENTIFIER = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    -- -------------------------------------------------------------------------
    -- Validaciones FK
    -- -------------------------------------------------------------------------
    IF @of_incident_id IS NULL
        THROW 50010, 'sp_charge_nonquality_to_production: @of_incident_id es obligatorio.', 1;

    IF @created_by_staff_id IS NULL
        THROW 50011, 'sp_charge_nonquality_to_production: @created_by_staff_id es obligatorio.', 1;

    IF @created_by_user_id IS NULL
        THROW 50012, 'sp_charge_nonquality_to_production: @created_by_user_id es obligatorio.', 1;

    -- Validar staff
    IF NOT EXISTS (SELECT 1 FROM box00_adn.staff WHERE id = @created_by_staff_id AND is_active = 1)
        THROW 50013, 'sp_charge_nonquality_to_production: @created_by_staff_id no existe en staff activos.', 1;

    -- Validar user
    IF NOT EXISTS (SELECT 1 FROM dome_iam.users WHERE id = @created_by_user_id AND is_active = 1)
        THROW 50014, 'sp_charge_nonquality_to_production: @created_by_user_id no existe en users activos.', 1;

    -- -------------------------------------------------------------------------
    -- Obtener datos del incidente
    -- -------------------------------------------------------------------------
    DECLARE @cost_impact         DECIMAL(9,2);
    DECLARE @root_cause_category VARCHAR(30);
    DECLARE @of_id               UNIQUEIDENTIFIER;
    DECLARE @incident_description NVARCHAR(MAX);

    SELECT
        @cost_impact          = oi.cost_impact,
        @root_cause_category  = oi.root_cause_category,
        @of_id                = oi.of_id,
        @incident_description = oi.description
    FROM maintenance.of_incidents oi
    WHERE oi.id        = @of_incident_id
      AND oi.is_active = 1;

    IF @of_id IS NULL
        THROW 50015, 'sp_charge_nonquality_to_production: of_incident no encontrado o inactivo.', 1;

    -- Validar que root_cause_category sea del CHECK real: man/machine/material/method/environment/measurement
    IF @root_cause_category NOT IN ('man', 'machine', 'material', 'method', 'environment', 'measurement')
        THROW 50016, 'sp_charge_nonquality_to_production: root_cause_category fuera del CHECK válido (man/machine/material/method/environment/measurement).', 1;

    -- Para no-calidad por negligencia el root_cause_category DEBE ser 'man'
    IF @root_cause_category <> 'man'
        THROW 50017, 'sp_charge_nonquality_to_production: este SP aplica a incidentes con root_cause_category=''man'' (negligencia operario). Para otras categorías usar el SP correspondiente.', 1;

    IF ISNULL(@cost_impact, 0) <= 0
        THROW 50018, 'sp_charge_nonquality_to_production: cost_impact debe ser > 0 para generar cargo.', 1;

    -- -------------------------------------------------------------------------
    -- Departamentos para esta company
    -- -------------------------------------------------------------------------
    DECLARE @dept_prod UNIQUEIDENTIFIER;
    SELECT TOP 1 @dept_prod = id
    FROM   box00_adn.departments
    WHERE  code = 'DEPT-PROD' AND company_id = @company_id AND is_active = 1;

    IF @dept_prod IS NULL
        THROW 50019, 'sp_charge_nonquality_to_production: departamento DEPT-PROD no encontrado para esta company.', 1;

    -- -------------------------------------------------------------------------
    -- Generar invoice_code correlativo: FI-YYYY-NNN
    -- -------------------------------------------------------------------------
    DECLARE @now DATETIME2 = SYSDATETIME();
    DECLARE @year_str VARCHAR(4) = FORMAT(@now, 'yyyy');

    DECLARE @max_seq INT;
    SELECT @max_seq = ISNULL(MAX(
        TRY_CAST(
            SUBSTRING(invoice_code, 9, LEN(invoice_code))
            AS INT)
        ), 0)
    FROM commercial.internal_invoices
    WHERE invoice_code LIKE 'FI-' + @year_str + '-%';

    DECLARE @next_seq     INT  = @max_seq + 1;
    DECLARE @invoice_code VARCHAR(30) = 'FI-' + @year_str + '-' + RIGHT('000' + CAST(@next_seq AS VARCHAR(3)), 3);

    -- -------------------------------------------------------------------------
    -- Concept: incluir marcador NEGLIGENCIA en texto (NO en created_by)
    -- -------------------------------------------------------------------------
    DECLARE @concept NVARCHAR(1000);
    SET @concept = N'Cargo no-calidad [NEGLIGENCIA OPERARIO] — Incidente OF ' +
                   CAST(@of_incident_id AS NVARCHAR(36)) +
                   N' | root_cause: man | importe: ' +
                   CAST(@cost_impact AS NVARCHAR(20)) + N' EUR';

    -- -------------------------------------------------------------------------
    -- INSERT commercial.internal_invoices
    -- total_eur es COLUMNA COMPUTED: quantity*unit_price_eur → NO se inserta.
    -- SQL Server la autocalcula tras insertar quantity y unit_price_eur.
    -- -------------------------------------------------------------------------
    SET @invoice_id_out = NEWID();

    INSERT INTO commercial.internal_invoices (
        id,
        invoice_code,
        of_id,
        concept,
        quantity,
        unit_price_eur,
        -- total_eur OMITIDA: columna computed (quantity*unit_price_eur), error 271 si se inserta
        status,
        notes,
        created_at,
        created_by,        -- uniqueidentifier FK box00_adn.staff
        is_active,
        company_id,
        transfer_price_eur,
        is_at_cost,
        is_demo_data
    )
    VALUES (
        @invoice_id_out,
        @invoice_code,
        @of_id,
        @concept,
        1,
        @cost_impact,
        -- total_eur no va aquí (computed)
        'borrador',
        N'Generado automáticamente por sp_charge_nonquality_to_production. ' +
        N'Descripción incidente: ' + ISNULL(LEFT(@incident_description, 300), N'N/A'),
        @now,
        @created_by_staff_id,  -- uniqueidentifier correcto
        1,
        @company_id,
        @cost_impact,
        1,       -- is_at_cost = precio de coste real
        @is_demo_data
    );

    -- -------------------------------------------------------------------------
    -- Generar imputation_number correlativo: IMP-YYYY-NNN
    -- -------------------------------------------------------------------------
    DECLARE @max_imp_seq INT;
    SELECT @max_imp_seq = ISNULL(MAX(
        TRY_CAST(
            SUBSTRING(imputation_number, LEN('IMP-' + @year_str + '-') + 1, LEN(imputation_number))
            AS INT)
        ), 0)
    FROM nexus.cost_imputations
    WHERE imputation_number LIKE 'IMP-' + @year_str + '-%';

    DECLARE @next_imp_seq   INT  = @max_imp_seq + 1;
    DECLARE @imp_number  VARCHAR(20) = 'IMP-' + @year_str + '-' + RIGHT('000' + CAST(@next_imp_seq AS VARCHAR(3)), 3);

    DECLARE @period VARCHAR(7) = FORMAT(@now, 'yyyy-MM');

    -- -------------------------------------------------------------------------
    -- INSERT nexus.cost_imputations
    -- (from_dept=PROD → to_dept=PROD: coste de no-calidad interno)
    -- concept_category real del CHECK: 'labor' (coste humano negligencia)
    -- marcador NEGLIGENCIA va en concept (texto), NUNCA en created_by
    -- -------------------------------------------------------------------------
    SET @imputation_id_out = NEWID();

    INSERT INTO nexus.cost_imputations (
        id,
        imputation_number,
        period,
        from_dept_id,
        to_dept_id,
        concept,
        concept_category,
        amount,
        status,
        created_by,         -- uniqueidentifier FK dome_iam.users
        created_at,
        modified_at,
        is_active,
        is_demo_data
    )
    VALUES (
        @imputation_id_out,
        @imp_number,
        @period,
        @dept_prod,    -- from: Producción asume el coste
        @dept_prod,    -- to: mismo dpto (coste absorbido internamente)
        N'[NO-CALIDAD/NEGLIGENCIA] Coste impacto OF incidente ' +
        CAST(@of_incident_id AS NVARCHAR(36)) +
        N' — root_cause_category: man — factura ref: ' + @invoice_code,
        'labor',       -- valor real del CHECK: labor (coste de mano de obra negligente)
        @cost_impact,
        'draft',
        @created_by_user_id,   -- uniqueidentifier FK dome_iam.users
        @now,
        @now,
        1,
        @is_demo_data
    );

    -- Devolver resumen
    SELECT
        @invoice_id_out      AS invoice_id,
        @invoice_code        AS invoice_code,
        @imputation_id_out   AS imputation_id,
        @imp_number          AS imputation_number,
        @cost_impact         AS cost_eur,
        @is_demo_data        AS is_demo_data_flag;
END;
GO

-- =============================================================================
-- SP 3: maintenance.sp_impute_predictive_to_maintenance
-- =============================================================================
-- Para un incidente OF con causa predictiva (root_cause_category en
-- machine/method/environment/measurement), crea una nexus.cost_imputation
-- de DEPT-PROD → DEPT-MNT, imputando el coste al presupuesto de Mantenimiento.
-- El marcador "PREDICTIVO" va en concept (texto), NUNCA en created_by.
-- =============================================================================

CREATE OR ALTER PROCEDURE maintenance.sp_impute_predictive_to_maintenance
    @of_incident_id      UNIQUEIDENTIFIER,   -- FK maintenance.of_incidents.id
    @created_by_user_id  UNIQUEIDENTIFIER,   -- FK dome_iam.users
    @company_id          UNIQUEIDENTIFIER,   -- company de contexto
    @work_order_id       UNIQUEIDENTIFIER = NULL,  -- FK opcional work order relacionada
    @is_demo_data        BIT = 1,            -- FAIL-SAFE
    @imputation_id_out   UNIQUEIDENTIFIER = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    -- -------------------------------------------------------------------------
    -- Validaciones FK
    -- -------------------------------------------------------------------------
    IF @of_incident_id IS NULL
        THROW 50020, 'sp_impute_predictive_to_maintenance: @of_incident_id es obligatorio.', 1;

    IF @created_by_user_id IS NULL
        THROW 50021, 'sp_impute_predictive_to_maintenance: @created_by_user_id es obligatorio.', 1;

    -- Validar user
    IF NOT EXISTS (SELECT 1 FROM dome_iam.users WHERE id = @created_by_user_id AND is_active = 1)
        THROW 50022, 'sp_impute_predictive_to_maintenance: @created_by_user_id no existe en users activos.', 1;

    -- Validar work_order_id si se proporciona
    IF @work_order_id IS NOT NULL
       AND NOT EXISTS (SELECT 1 FROM maintenance.work_orders WHERE id = @work_order_id)
        THROW 50023, 'sp_impute_predictive_to_maintenance: @work_order_id no existe en work_orders.', 1;

    -- -------------------------------------------------------------------------
    -- Obtener datos del incidente
    -- -------------------------------------------------------------------------
    DECLARE @cost_impact          DECIMAL(9,2);
    DECLARE @root_cause_category  VARCHAR(30);
    DECLARE @of_id                UNIQUEIDENTIFIER;
    DECLARE @incident_description NVARCHAR(MAX);

    SELECT
        @cost_impact          = oi.cost_impact,
        @root_cause_category  = oi.root_cause_category,
        @of_id                = oi.of_id,
        @incident_description = oi.description
    FROM maintenance.of_incidents oi
    WHERE oi.id        = @of_incident_id
      AND oi.is_active = 1;

    IF @of_id IS NULL
        THROW 50024, 'sp_impute_predictive_to_maintenance: of_incident no encontrado o inactivo.', 1;

    -- Validar categoría CHECK real: machine/method/environment/measurement
    -- (causas de tipo predictivo/sistémico, excluye 'man' que es negligencia)
    IF @root_cause_category NOT IN ('machine', 'method', 'environment', 'measurement', 'material')
        THROW 50025, 'sp_impute_predictive_to_maintenance: root_cause_category debe ser machine/method/environment/measurement/material para imputación predictiva. Para negligencia (man) usar sp_charge_nonquality_to_production.', 1;

    IF ISNULL(@cost_impact, 0) <= 0
        THROW 50026, 'sp_impute_predictive_to_maintenance: cost_impact debe ser > 0 para generar imputación.', 1;

    -- -------------------------------------------------------------------------
    -- Departamentos para esta company
    -- -------------------------------------------------------------------------
    DECLARE @dept_prod UNIQUEIDENTIFIER;
    DECLARE @dept_mnt  UNIQUEIDENTIFIER;

    SELECT TOP 1 @dept_prod = id
    FROM   box00_adn.departments
    WHERE  code = 'DEPT-PROD' AND company_id = @company_id AND is_active = 1;

    SELECT TOP 1 @dept_mnt = id
    FROM   box00_adn.departments
    WHERE  code = 'DEPT-MNT' AND company_id = @company_id AND is_active = 1;

    IF @dept_prod IS NULL
        THROW 50027, 'sp_impute_predictive_to_maintenance: departamento DEPT-PROD no encontrado para esta company.', 1;

    IF @dept_mnt IS NULL
        THROW 50028, 'sp_impute_predictive_to_maintenance: departamento DEPT-MNT no encontrado para esta company.', 1;

    -- -------------------------------------------------------------------------
    -- Generar imputation_number correlativo: IMP-YYYY-NNN
    -- -------------------------------------------------------------------------
    DECLARE @now      DATETIME2 = SYSDATETIME();
    DECLARE @year_str VARCHAR(4) = FORMAT(@now, 'yyyy');
    DECLARE @period   VARCHAR(7) = FORMAT(@now, 'yyyy-MM');

    DECLARE @max_imp_seq INT;
    SELECT @max_imp_seq = ISNULL(MAX(
        TRY_CAST(
            SUBSTRING(imputation_number, LEN('IMP-' + @year_str + '-') + 1, LEN(imputation_number))
            AS INT)
        ), 0)
    FROM nexus.cost_imputations
    WHERE imputation_number LIKE 'IMP-' + @year_str + '-%';

    DECLARE @next_seq  INT  = @max_imp_seq + 1;
    DECLARE @imp_number VARCHAR(20) = 'IMP-' + @year_str + '-' + RIGHT('000' + CAST(@next_seq AS VARCHAR(3)), 3);

    -- Mapeo root_cause_category → concept_category (CHECK nexus: labor/material/machinery/overhead/subcontract/other)
    DECLARE @concept_cat VARCHAR(30);
    SET @concept_cat = CASE @root_cause_category
                           WHEN 'machine'      THEN 'machinery'
                           WHEN 'method'       THEN 'overhead'
                           WHEN 'environment'  THEN 'overhead'
                           WHEN 'measurement'  THEN 'overhead'
                           WHEN 'material'     THEN 'material'
                           ELSE 'other'
                       END;

    -- -------------------------------------------------------------------------
    -- INSERT nexus.cost_imputations
    -- from_dept=PROD (quien detecta el coste) → to_dept=MNT (quien lo absorbe)
    -- marcador PREDICTIVO en concept (texto)
    -- -------------------------------------------------------------------------
    SET @imputation_id_out = NEWID();

    INSERT INTO nexus.cost_imputations (
        id,
        imputation_number,
        period,
        from_dept_id,
        to_dept_id,
        concept,
        concept_category,
        amount,
        work_order_id,
        status,
        created_by,        -- uniqueidentifier FK dome_iam.users
        created_at,
        modified_at,
        is_active,
        is_demo_data
    )
    VALUES (
        @imputation_id_out,
        @imp_number,
        @period,
        @dept_prod,    -- from: Producción detecta la avería/fallo sistémico
        @dept_mnt,     -- to: Mantenimiento absorbe el coste predictivo
        N'[PREDICTIVO/' + UPPER(@root_cause_category) + N'] Imputación coste mantenimiento — OF incidente ' +
        CAST(@of_incident_id AS NVARCHAR(36)) +
        N' | root_cause_category: ' + @root_cause_category,
        @concept_cat,
        @cost_impact,
        @work_order_id,
        'draft',
        @created_by_user_id,  -- uniqueidentifier FK dome_iam.users
        @now,
        @now,
        1,
        @is_demo_data
    );

    -- Devolver resumen
    SELECT
        @imputation_id_out  AS imputation_id,
        @imp_number         AS imputation_number,
        @cost_impact        AS cost_eur,
        @concept_cat        AS concept_category_used,
        @is_demo_data       AS is_demo_data_flag;
END;
GO

-- =============================================================================
-- DOME_SENTRY RE-SELLO (re-registrar los 3 SPs)
-- Se ejecuta tras cada CREATE OR ALTER para actualizar expected_hash.
-- Usa HASHBYTES('SHA2_256', OBJECT_DEFINITION(OBJECT_ID(...)))
-- =============================================================================

-- Asegurar que la tabla object_registry existe antes de hacer merge
IF NOT EXISTS (
    SELECT 1 FROM sys.objects o
    JOIN sys.schemas s ON o.schema_id = s.schema_id
    WHERE s.name = 'dome_sentry' AND o.name = 'object_registry' AND o.type = 'U'
)
    THROW 50090, 'dome_sentry.object_registry no existe — verificar instalación dome_sentry.', 1;
GO

-- SP 1: procurement.sp_spare_reorder_check
MERGE dome_sentry.object_registry AS tgt
USING (
    SELECT
        'procurement'                        AS schema_name,
        'sp_spare_reorder_check'             AS object_name,
        'PROCEDURE'                          AS object_type,
        HASHBYTES(
            'SHA2_256',
            ISNULL(OBJECT_DEFINITION(OBJECT_ID('procurement.sp_spare_reorder_check')), '')
        )                                    AS expected_hash,
        SYSDATETIME()                        AS ts,
        SYSTEM_USER                          AS usr
) AS src
ON  tgt.schema_name  = src.schema_name
AND tgt.object_name  = src.object_name
WHEN MATCHED THEN
    UPDATE SET
        expected_hash     = src.expected_hash,
        last_verified_at  = src.ts,
        last_verified_hash= src.expected_hash,
        is_tampered       = 0,
        modified_at       = src.ts,
        modified_by       = src.usr
WHEN NOT MATCHED THEN
    INSERT (schema_name, object_name, object_type, expected_hash,
            last_verified_at, last_verified_hash, is_tampered,
            registered_at, registered_by, created_at, created_by, modified_at)
    VALUES (src.schema_name, src.object_name, src.object_type, src.expected_hash,
            src.ts, src.expected_hash, 0,
            src.ts, src.usr, src.ts, src.usr, src.ts);
GO

-- SP 2: commercial.sp_charge_nonquality_to_production
MERGE dome_sentry.object_registry AS tgt
USING (
    SELECT
        'commercial'                                   AS schema_name,
        'sp_charge_nonquality_to_production'           AS object_name,
        'PROCEDURE'                                    AS object_type,
        HASHBYTES(
            'SHA2_256',
            ISNULL(OBJECT_DEFINITION(OBJECT_ID('commercial.sp_charge_nonquality_to_production')), '')
        )                                              AS expected_hash,
        SYSDATETIME()                                  AS ts,
        SYSTEM_USER                                    AS usr
) AS src
ON  tgt.schema_name = src.schema_name
AND tgt.object_name = src.object_name
WHEN MATCHED THEN
    UPDATE SET
        expected_hash      = src.expected_hash,
        last_verified_at   = src.ts,
        last_verified_hash = src.expected_hash,
        is_tampered        = 0,
        modified_at        = src.ts,
        modified_by        = src.usr
WHEN NOT MATCHED THEN
    INSERT (schema_name, object_name, object_type, expected_hash,
            last_verified_at, last_verified_hash, is_tampered,
            registered_at, registered_by, created_at, created_by, modified_at)
    VALUES (src.schema_name, src.object_name, src.object_type, src.expected_hash,
            src.ts, src.expected_hash, 0,
            src.ts, src.usr, src.ts, src.usr, src.ts);
GO

-- SP 3: maintenance.sp_impute_predictive_to_maintenance
MERGE dome_sentry.object_registry AS tgt
USING (
    SELECT
        'maintenance'                              AS schema_name,
        'sp_impute_predictive_to_maintenance'      AS object_name,
        'PROCEDURE'                                AS object_type,
        HASHBYTES(
            'SHA2_256',
            ISNULL(OBJECT_DEFINITION(OBJECT_ID('maintenance.sp_impute_predictive_to_maintenance')), '')
        )                                          AS expected_hash,
        SYSDATETIME()                              AS ts,
        SYSTEM_USER                                AS usr
) AS src
ON  tgt.schema_name = src.schema_name
AND tgt.object_name = src.object_name
WHEN MATCHED THEN
    UPDATE SET
        expected_hash      = src.expected_hash,
        last_verified_at   = src.ts,
        last_verified_hash = src.expected_hash,
        is_tampered        = 0,
        modified_at        = src.ts,
        modified_by        = src.usr
WHEN NOT MATCHED THEN
    INSERT (schema_name, object_name, object_type, expected_hash,
            last_verified_at, last_verified_hash, is_tampered,
            registered_at, registered_by, created_at, created_by, modified_at)
    VALUES (src.schema_name, src.object_name, src.object_type, src.expected_hash,
            src.ts, src.expected_hash, 0,
            src.ts, src.usr, src.ts, src.usr, src.ts);
GO

-- =============================================================================
-- VERIFICACIÓN TRIPLE (datos REALES, aislada en BEGIN TRAN...ROLLBACK)
-- Cada forma devuelve valor real de BD — NUNCA PRINT.
-- =============================================================================

-- *** FORMA 1: Los 3 SPs existen en sys.objects ***
BEGIN TRANSACTION;
    SELECT
        s.name + '.' + o.name AS procedure_full_name,
        o.type_desc,
        o.create_date,
        o.modify_date
    FROM sys.objects o
    JOIN sys.schemas s ON o.schema_id = s.schema_id
    WHERE o.type = 'P'
      AND (
            (s.name = 'procurement'  AND o.name = 'sp_spare_reorder_check')
         OR (s.name = 'commercial'   AND o.name = 'sp_charge_nonquality_to_production')
         OR (s.name = 'maintenance'  AND o.name = 'sp_impute_predictive_to_maintenance')
          )
    -- EXPECTED: 3 filas
    ;
ROLLBACK;
GO

-- *** FORMA 2: dome_sentry registra los 3 SPs con hash no-nulo ***
BEGIN TRANSACTION;
    SELECT
        schema_name,
        object_name,
        object_type,
        is_tampered,
        LEN(CAST(expected_hash AS VARCHAR(64))) AS hash_len_chars,
        last_verified_at
    FROM dome_sentry.object_registry
    WHERE object_name IN (
        'sp_spare_reorder_check',
        'sp_charge_nonquality_to_production',
        'sp_impute_predictive_to_maintenance'
    )
    -- EXPECTED: 3 filas, is_tampered=0, hash_len_chars > 0
    ;
ROLLBACK;
GO

-- *** FORMA 3: Comportamiento real — los 3 SPs con INSERT real en BEGIN TRAN...ROLLBACK ***
--
-- VERIFICACIÓN CONDUCTUAL OBLIGATORIA:
--   Los 3 SPs se ejecutan con @is_demo_data=1 y FKs reales confirmadas read-only.
--   Cada uno inserta filas reales dentro de la transacción, se verifica que existen
--   (sin error 271 columnas computed, sin error FK), y se hace ROLLBACK limpio.
--
-- Datos reales confirmados en BD (2026-06-14 read-only):
--   staff activo  : 444EFE76-0C1F-F111-BD93-3CE9F7C1ABEB (admin@paver.com)
--   staff SP2     : 85C7EF1D-8CFD-4682-B7CD-6C001A029965 (admin-e2e@paver.local)
--   user activo   : 6C044108-DF7E-4271-808F-0433735CF224 (xfontcuberta@paver.es)
--   company Pàver : 1960BF0D-541E-F111-BD92-3CE9F7C1ABEB
--   incidente man : EBF525B9-0764-4EAA-A076-0BA284611B14 (cost_impact=192.82, root_cause=man)
--   incidente pred: B097DB5D-24C8-4338-8B4F-03F1BA0A0A91 (cost_impact=101.04, root_cause=method)
--   (ambos buscados dinámicamente con SELECT TOP 1 para robustez ante cambios en BD)
--
-- SP1 prueba conductual (camino INSERT real, no dry_run):
--   - @requester_staff_id = 444EFE76-... (admin@paver.com, box00_adn.staff activo)
--   - @company_id = 1960BF0D-... (Pàver)
--   - @is_demo_data = 1 (fail-safe) · @dry_run = 0 → INSERT real dentro de TRAN+ROLLBACK
--   Verifica: purchase_requisitions + requisition_lines creados, sin error 271 en
--   requisition_code (computed) ni estimated_total_eur (computed).
BEGIN TRANSACTION;
    DECLARE @sp1_rows INT = 0;
    EXEC procurement.sp_spare_reorder_check
        @requester_staff_id = '444EFE76-0C1F-F111-BD93-3CE9F7C1ABEB',  -- Administrador Sistema, staff activo real
        @company_id         = '1960BF0D-541E-F111-BD92-3CE9F7C1ABEB',   -- Pàver
        @is_demo_data       = 1,
        @dry_run            = 0,
        @rows_created       = @sp1_rows OUTPUT;

    -- Verificar dentro de la transacción: cabeceras y líneas creadas
    SELECT
        pr.requisition_code,
        pr.status,
        pr.is_demo_data        AS pr_is_demo,
        rl.material_id,
        rl.quantity,
        rl.unit,
        rl.is_demo_data        AS rl_is_demo,
        @sp1_rows              AS output_rows_created
    FROM procurement.purchase_requisitions pr
    JOIN procurement.requisition_lines rl ON rl.requisition_id = pr.id
    WHERE pr.notes LIKE N'Reorden automático por stock bajo mínimo%'
      AND pr.created_at >= DATEADD(SECOND, -5, SYSDATETIME())
      AND pr.company_id = '1960BF0D-541E-F111-BD92-3CE9F7C1ABEB';
    -- EXPECTED: ≥1 fila por componente bajo mínimo, status='draft', is_demo=1,
    --           material_id no nulo, sin error de FK ni tabla inexistente
ROLLBACK;
GO

-- SP2 prueba conductual (BEGIN TRAN aislado → ROLLBACK, sin efecto permanente)
-- Busca dinámicamente un incidente real con root_cause_category='man' y cost_impact>0.
-- Confirmado en BD: EBF525B9-0764-4EAA-A076-0BA284611B14 (cost_impact=192.82).
-- Verifica que internal_invoices se crea sin error 271 (total_eur computed omitida).
-- Si no hay ninguno en BD la query devuelve SIN_DATO honesto.
BEGIN TRANSACTION;
    DECLARE @test_incident_id UNIQUEIDENTIFIER;
    SELECT TOP 1 @test_incident_id = id
    FROM maintenance.of_incidents
    WHERE root_cause_category = 'man'
      AND cost_impact > 0
      AND is_active = 1;

    IF @test_incident_id IS NOT NULL
    BEGIN
        DECLARE @inv_out  UNIQUEIDENTIFIER;
        DECLARE @imp_out  UNIQUEIDENTIFIER;

        EXEC commercial.sp_charge_nonquality_to_production
            @of_incident_id      = @test_incident_id,
            @created_by_staff_id = '85C7EF1D-8CFD-4682-B7CD-6C001A029965',  -- staff activo real
            @created_by_user_id  = '6C044108-DF7E-4271-808F-0433735CF224',  -- user activo real
            @company_id          = '1960BF0D-541E-F111-BD92-3CE9F7C1ABEB',
            @is_demo_data        = 1,
            @invoice_id_out      = @inv_out  OUTPUT,
            @imputation_id_out   = @imp_out  OUTPUT;

        -- Verificar que los registros existen DENTRO de la transacción
        SELECT
            ii.invoice_code, ii.status, ii.is_demo_data AS ii_is_demo,
            ci.imputation_number, ci.status AS ci_status, ci.is_demo_data AS ci_is_demo
        FROM commercial.internal_invoices ii
        CROSS JOIN nexus.cost_imputations ci
        WHERE ii.id = @inv_out AND ci.id = @imp_out;
        -- EXPECTED: 1 fila con status='borrador'/'draft', is_demo_data=1
    END
    ELSE
    BEGIN
        -- SIN_DATO honesto: no hay incidente man/cost>0 en BD actual
        SELECT 'SIN_DATO' AS resultado,
               'No hay of_incident con root_cause_category=man y cost_impact>0 activo' AS detalle;
    END;
ROLLBACK;
GO

-- SP3 prueba conductual (aislada)
-- Busca dinámicamente un incidente predictivo (machine/method/environment/measurement/material)
-- con cost_impact>0. Confirmado en BD: B097DB5D-24C8-4338-8B4F-03F1BA0A0A91 (method, 101.04).
-- SP3 no toca columnas computed (nexus.cost_imputations no las tiene).
BEGIN TRANSACTION;
    DECLARE @test_pred_id UNIQUEIDENTIFIER;
    SELECT TOP 1 @test_pred_id = id
    FROM maintenance.of_incidents
    WHERE root_cause_category IN ('machine','method','environment','measurement','material')
      AND cost_impact > 0
      AND is_active = 1;

    IF @test_pred_id IS NOT NULL
    BEGIN
        DECLARE @imp_pred_out UNIQUEIDENTIFIER;

        EXEC maintenance.sp_impute_predictive_to_maintenance
            @of_incident_id     = @test_pred_id,
            @created_by_user_id = '6C044108-DF7E-4271-808F-0433735CF224',
            @company_id         = '1960BF0D-541E-F111-BD92-3CE9F7C1ABEB',
            @is_demo_data       = 1,
            @imputation_id_out  = @imp_pred_out OUTPUT;

        SELECT
            ci.imputation_number,
            ci.concept_category,
            ci.status,
            ci.from_dept_id,
            ci.to_dept_id,
            ci.is_demo_data
        FROM nexus.cost_imputations ci
        WHERE ci.id = @imp_pred_out;
        -- EXPECTED: 1 fila con status='draft', is_demo_data=1,
        --           from_dept=DEPT-PROD, to_dept=DEPT-MNT
    END
    ELSE
    BEGIN
        SELECT 'SIN_DATO' AS resultado,
               'No hay of_incident predictivo (machine/method/environment/measurement/material) con cost_impact>0' AS detalle;
    END;
ROLLBACK;
GO

-- =============================================================================
-- ROLLBACK / REVERSIBILIDAD (COMENTADO — ejecutar solo si se quiere deshacer)
-- =============================================================================
/*
-- 1. Eliminar SPs
IF OBJECT_ID('procurement.sp_spare_reorder_check',          'P') IS NOT NULL DROP PROCEDURE procurement.sp_spare_reorder_check;
IF OBJECT_ID('commercial.sp_charge_nonquality_to_production','P') IS NOT NULL DROP PROCEDURE commercial.sp_charge_nonquality_to_production;
IF OBJECT_ID('maintenance.sp_impute_predictive_to_maintenance','P') IS NOT NULL DROP PROCEDURE maintenance.sp_impute_predictive_to_maintenance;

-- 2. Limpiar dome_sentry registry
DELETE FROM dome_sentry.object_registry
WHERE object_name IN (
    'sp_spare_reorder_check',
    'sp_charge_nonquality_to_production',
    'sp_impute_predictive_to_maintenance'
);

-- 3. (SOLO si se ejecutó con @is_demo_data=0 y se quieren limpiar datos reales)
-- Limpiar imputaciones/facturas generadas por estos SPs (buscar por concepto):
-- DELETE FROM nexus.cost_imputations WHERE concept LIKE '[PREDICTIVO/%' OR concept LIKE '[NO-CALIDAD/NEGLIGENCIA]%';
-- DELETE FROM commercial.internal_invoices WHERE concept LIKE 'Cargo no-calidad [NEGLIGENCIA%';
-- DELETE FROM procurement.purchase_requisitions WHERE notes LIKE 'Reorden automático%';
-- (Revisar FKs antes de borrar)
*/

-- =============================================================================
-- FIN DEL SCRIPT
-- =============================================================================
