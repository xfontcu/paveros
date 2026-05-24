/*
 * Migración 144 — Recambios & Mantenimiento de Troqueles: Gaps de los 45 Expertos
 * ================================================================================
 * Fecha: 2026-03-29
 * Resuelve los 10 gaps identificados por el tribunal de expertos.
 *
 * GAP 1: destination en lifecycle_log (trazabilidad completa de retirada)
 * GAP 2: purchase_order_drafts (reaprovisionamiento automático)
 * GAP 3: dimensional_reports ↔ spare_part_inventory FK (ya existe tabla, falta link)
 * GAP 4: quality.certificates (almacenamiento CoC/CoA)
 * GAP 5: v_spare_parts_cost_by_wear_class (vista agregada)
 * GAP 6: (frontend — no SQL)
 * GAP 7: master.locations.capacity + FK validada en spare_part_inventory
 * GAP 8: v_component_wear_prediction (base predictivo)
 * GAP 9: cost_per_regrind_eur + regrind tracking en cost_entries
 * GAP 10: trg_prevent_cross_die_cannibalism (anti-canibalismo)
 *
 * Zero parches. Zero duplicidad. Todo idempotente.
 */

SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;

PRINT '=== Migración 144: Spare Parts Expert Gaps ===';

-- ─────────────────────────────────────────────────────────────────────────────
-- GAP 1: Columna 'destination' en component_lifecycle_log
-- Para saber ADÓNDE fue el componente retirado (sharpening/scrapped/rework/quality_hold)
-- ─────────────────────────────────────────────────────────────────────────────

IF NOT EXISTS (
    SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA = 'maintenance' AND TABLE_NAME = 'component_lifecycle_log'
      AND COLUMN_NAME = 'destination'
)
BEGIN
    ALTER TABLE maintenance.component_lifecycle_log
        ADD destination VARCHAR(30) NULL
            CONSTRAINT ck_lifecycle_destination
            CHECK (destination IN ('sharpening','scrapped','rework','quality_hold','stock','installed','external'));
    PRINT 'GAP 1: destination añadido a component_lifecycle_log';
END
ELSE PRINT 'GAP 1: destination ya existe — skip';
GO

-- ─────────────────────────────────────────────────────────────────────────────
-- GAP 2: Tabla purchase_order_drafts (borradores auto de pedido por reorder_point)
-- ─────────────────────────────────────────────────────────────────────────────

IF NOT EXISTS (
    SELECT 1 FROM INFORMATION_SCHEMA.TABLES
    WHERE TABLE_SCHEMA = 'maintenance' AND TABLE_NAME = 'purchase_order_drafts'
)
BEGIN
    CREATE TABLE maintenance.purchase_order_drafts (
        id               UNIQUEIDENTIFIER NOT NULL DEFAULT NEWSEQUENTIALID(),
        company_id       TINYINT          NOT NULL,
        component_def_id UNIQUEIDENTIFIER NOT NULL,
        spare_id         UNIQUEIDENTIFIER NULL,
        supplier_id      UNIQUEIDENTIFIER NULL,
        quantity_needed   INT              NOT NULL,
        unit_cost_eur    DECIMAL(12,2)    NULL,
        total_cost_eur   AS (quantity_needed * unit_cost_eur) PERSISTED,
        urgency          VARCHAR(20)      NOT NULL DEFAULT 'normal'
            CONSTRAINT ck_pod_urgency CHECK (urgency IN ('critical','high','normal','low')),
        status           VARCHAR(20)      NOT NULL DEFAULT 'draft'
            CONSTRAINT ck_pod_status CHECK (status IN ('draft','sent','confirmed','received','cancelled')),
        trigger_reason   VARCHAR(50)      NOT NULL DEFAULT 'reorder_point'
            CONSTRAINT ck_pod_reason CHECK (trigger_reason IN ('reorder_point','manual','predictive','stockout')),
        current_stock    INT              NULL,
        min_stock_level  INT              NULL,
        reorder_quantity INT              NULL,
        supplier_lead_days INT            NULL,
        estimated_delivery DATE           NULL,
        sent_at          DATETIME2        NULL,
        confirmed_at     DATETIME2        NULL,
        received_at      DATETIME2        NULL,
        notes            NVARCHAR(500)    NULL,
        created_at       DATETIME2        NOT NULL DEFAULT SYSDATETIME(),
        created_by       UNIQUEIDENTIFIER NULL,
        modified_at      DATETIME2        NOT NULL DEFAULT SYSDATETIME(),
        is_active        BIT              NOT NULL DEFAULT 1,
        CONSTRAINT pk_purchase_order_drafts PRIMARY KEY (id),
        CONSTRAINT ck_pod_qty_positive CHECK (quantity_needed > 0)
    );

    CREATE INDEX ix_pod_status ON maintenance.purchase_order_drafts (status) WHERE is_active = 1;
    CREATE INDEX ix_pod_company ON maintenance.purchase_order_drafts (company_id, status) WHERE is_active = 1;
    CREATE INDEX ix_pod_supplier ON maintenance.purchase_order_drafts (supplier_id) WHERE is_active = 1 AND supplier_id IS NOT NULL;

    PRINT 'GAP 2: purchase_order_drafts creada con 3 índices';
END
ELSE PRINT 'GAP 2: purchase_order_drafts ya existe — skip';
GO

-- ─────────────────────────────────────────────────────────────────────────────
-- GAP 3: Link dimensional_reports ↔ spare_part_inventory
-- last_dimensional_report_id ya existe en spare_part_inventory,
-- dimensional_reports ya existe en quality. Solo falta FK si no existe.
-- ─────────────────────────────────────────────────────────────────────────────

IF NOT EXISTS (
    SELECT 1 FROM sys.foreign_keys
    WHERE name = 'fk_spare_dimensional_report'
)
BEGIN
    ALTER TABLE maintenance.spare_part_inventory
        ADD CONSTRAINT fk_spare_dimensional_report
        FOREIGN KEY (last_dimensional_report_id)
        REFERENCES quality.dimensional_reports (id);
    PRINT 'GAP 3: FK spare→dimensional_reports creada';
END
ELSE PRINT 'GAP 3: FK ya existe — skip';
GO

-- Añadir spare_id a dimensional_reports para link inverso (de qué recambio es el informe)
IF NOT EXISTS (
    SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA = 'quality' AND TABLE_NAME = 'dimensional_reports'
      AND COLUMN_NAME = 'spare_id'
)
BEGIN
    ALTER TABLE quality.dimensional_reports ADD spare_id UNIQUEIDENTIFIER NULL;
    PRINT 'GAP 3: spare_id añadido a dimensional_reports';
END
ELSE PRINT 'GAP 3: spare_id ya existe en dimensional_reports — skip';
GO

-- ─────────────────────────────────────────────────────────────────────────────
-- GAP 4: quality.certificates (CoC/CoA de proveedor)
-- ─────────────────────────────────────────────────────────────────────────────

IF NOT EXISTS (
    SELECT 1 FROM INFORMATION_SCHEMA.TABLES
    WHERE TABLE_SCHEMA = 'quality' AND TABLE_NAME = 'certificates'
)
BEGIN
    CREATE TABLE quality.certificates (
        id               UNIQUEIDENTIFIER NOT NULL DEFAULT NEWSEQUENTIALID(),
        company_id       TINYINT          NOT NULL,
        certificate_type VARCHAR(30)      NOT NULL
            CONSTRAINT ck_cert_type CHECK (certificate_type IN (
                'coc','coa','material_cert','heat_treatment','coating','dimensional','test_report','other'
            )),
        certificate_number NVARCHAR(100)  NOT NULL,
        supplier_id      UNIQUEIDENTIFIER NULL,
        issue_date       DATE             NULL,
        expiry_date      DATE             NULL,
        file_path        NVARCHAR(500)    NULL,
        file_hash        VARCHAR(64)      NULL,
        verified_by      UNIQUEIDENTIFIER NULL,
        verified_at      DATETIME2        NULL,
        verification_status VARCHAR(20)   NOT NULL DEFAULT 'pending'
            CONSTRAINT ck_cert_verif CHECK (verification_status IN ('pending','verified','rejected','expired')),
        notes            NVARCHAR(500)    NULL,
        created_at       DATETIME2        NOT NULL DEFAULT SYSDATETIME(),
        created_by       UNIQUEIDENTIFIER NULL,
        modified_at      DATETIME2        NOT NULL DEFAULT SYSDATETIME(),
        is_active        BIT              NOT NULL DEFAULT 1,
        CONSTRAINT pk_certificates PRIMARY KEY (id)
    );

    CREATE INDEX ix_cert_supplier ON quality.certificates (supplier_id) WHERE is_active = 1;
    CREATE INDEX ix_cert_type ON quality.certificates (certificate_type, verification_status) WHERE is_active = 1;
    CREATE UNIQUE INDEX uq_cert_number ON quality.certificates (company_id, certificate_number) WHERE is_active = 1;

    PRINT 'GAP 4: quality.certificates creada con 3 índices';
END
ELSE PRINT 'GAP 4: quality.certificates ya existe — skip';
GO

-- FK spare_part_inventory.quality_certificate_id → quality.certificates
IF NOT EXISTS (
    SELECT 1 FROM sys.foreign_keys WHERE name = 'fk_spare_certificate'
)
BEGIN
    ALTER TABLE maintenance.spare_part_inventory
        ADD CONSTRAINT fk_spare_certificate
        FOREIGN KEY (quality_certificate_id)
        REFERENCES quality.certificates (id);
    PRINT 'GAP 4: FK spare→certificates creada';
END
ELSE PRINT 'GAP 4: FK spare→certificates ya existe — skip';
GO

-- ─────────────────────────────────────────────────────────────────────────────
-- GAP 5: Vista v_spare_parts_cost_by_wear_class
-- ─────────────────────────────────────────────────────────────────────────────

IF EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.VIEWS WHERE TABLE_SCHEMA='maintenance' AND TABLE_NAME='v_spare_parts_cost_by_wear_class')
    DROP VIEW maintenance.v_spare_parts_cost_by_wear_class;
GO

CREATE VIEW maintenance.v_spare_parts_cost_by_wear_class AS
SELECT
    spi.company_id,
    COALESCE(spi.component_category, 'sin_clasificar') AS component_category,
    COUNT(*)                                            AS total_spares,
    COUNT(CASE WHEN spi.status = 'disponible' THEN 1 END)  AS disponibles,
    COUNT(CASE WHEN spi.status = 'chatarra' THEN 1 END)    AS chatarra,
    SUM(COALESCE(spi.cost_material_eur, 0))             AS total_material_eur,
    SUM(COALESCE(spi.cost_machining_eur, 0))            AS total_machining_eur,
    SUM(COALESCE(spi.cost_sharpenings_eur, 0))          AS total_sharpenings_eur,
    SUM(COALESCE(spi.cost_subcontract_eur, 0))          AS total_subcontract_eur,
    SUM(COALESCE(spi.cost_coatings_eur, 0))             AS total_coatings_eur,
    SUM(COALESCE(spi.cost_total_live_eur, 0))           AS total_live_eur,
    SUM(COALESCE(spi.cost_downtime_eur, 0))             AS total_downtime_eur,
    AVG(COALESCE(spi.cost_total_live_eur, 0))           AS avg_cost_per_spare_eur,
    SUM(COALESCE(spi.sharpening_count, 0))              AS total_sharpenings_done,
    AVG(CAST(spi.life_remaining_pct AS FLOAT))          AS avg_life_remaining_pct
FROM maintenance.spare_part_inventory spi
WHERE spi.is_active = 1
GROUP BY spi.company_id, COALESCE(spi.component_category, 'sin_clasificar');
GO

PRINT 'GAP 5: v_spare_parts_cost_by_wear_class creada';
GO

-- ─────────────────────────────────────────────────────────────────────────────
-- GAP 7: master.locations — añadir capacity + shelf info
-- ─────────────────────────────────────────────────────────────────────────────

IF NOT EXISTS (
    SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA = 'master' AND TABLE_NAME = 'locations'
      AND COLUMN_NAME = 'max_capacity'
)
BEGIN
    ALTER TABLE master.locations ADD max_capacity INT NULL;
    ALTER TABLE master.locations ADD current_occupancy INT NOT NULL DEFAULT 0;
    ALTER TABLE master.locations ADD shelf_code NVARCHAR(30) NULL;
    ALTER TABLE master.locations ADD zone NVARCHAR(50) NULL;
    PRINT 'GAP 7: capacity + shelf + zone añadidos a master.locations';
END
ELSE PRINT 'GAP 7: capacity ya existe en master.locations — skip';
GO

-- FK spare_part_inventory.location_id → master.locations (si no existe)
IF NOT EXISTS (
    SELECT 1 FROM sys.foreign_keys WHERE name = 'fk_spare_location'
)
BEGIN
    -- Solo crear si todos los location_id existentes son válidos o NULL
    IF NOT EXISTS (
        SELECT 1 FROM maintenance.spare_part_inventory spi
        WHERE spi.location_id IS NOT NULL
          AND NOT EXISTS (SELECT 1 FROM master.locations l WHERE l.id = spi.location_id)
    )
    BEGIN
        ALTER TABLE maintenance.spare_part_inventory
            ADD CONSTRAINT fk_spare_location
            FOREIGN KEY (location_id) REFERENCES master.locations (id);
        PRINT 'GAP 7: FK spare→locations creada';
    END
    ELSE
        PRINT 'GAP 7: Hay location_id huérfanos — FK no creada (corregir datos primero)';
END
ELSE PRINT 'GAP 7: FK spare→locations ya existe — skip';
GO

-- ─────────────────────────────────────────────────────────────────────────────
-- GAP 8: Vista v_component_wear_prediction (base para predictivo)
-- Proyecta fecha estimada de fallo por tasa de desgaste histórica
-- ─────────────────────────────────────────────────────────────────────────────

IF EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.VIEWS WHERE TABLE_SCHEMA='maintenance' AND TABLE_NAME='v_component_wear_prediction')
    DROP VIEW maintenance.v_component_wear_prediction;
GO

CREATE VIEW maintenance.v_component_wear_prediction AS
SELECT
    ci.id                                                AS instance_id,
    ci.barcode_id,
    ci.component_def_id,
    ci.current_die_id                                    AS die_id,
    d.die_number,
    ci.status,
    ci.regrind_count,
    cd.max_regrind_cycles,
    CASE WHEN cd.max_regrind_cycles > 0
         THEN CAST(ci.regrind_count AS FLOAT) / cd.max_regrind_cycles * 100
         ELSE 0 END                                      AS regrind_pct,
    ci.current_length_mm,
    cd.nominal_length_mm,
    cd.grinding_allowance_mm,
    CASE WHEN cd.grinding_allowance_mm > 0
         THEN (cd.nominal_length_mm - COALESCE(ci.current_length_mm, cd.nominal_length_mm))
              / cd.grinding_allowance_mm * 100
         ELSE 0 END                                      AS length_wear_pct,
    d.current_strokes,
    ci.strokes_at_install,
    d.current_strokes - COALESCE(ci.strokes_at_install, 0) AS strokes_since_install,
    -- Tasa de desgaste: mm por 1000 golpes
    CASE WHEN (d.current_strokes - COALESCE(ci.strokes_at_install, 0)) > 1000
         THEN (cd.nominal_length_mm - COALESCE(ci.current_length_mm, cd.nominal_length_mm))
              / NULLIF(d.current_strokes - COALESCE(ci.strokes_at_install, 0), 0) * 1000
         ELSE NULL END                                    AS wear_rate_mm_per_1k,
    -- Golpes restantes estimados hasta afilado
    CASE WHEN (d.current_strokes - COALESCE(ci.strokes_at_install, 0)) > 1000
              AND cd.grinding_allowance_mm > 0
         THEN CAST(
              (cd.grinding_allowance_mm - (cd.nominal_length_mm - COALESCE(ci.current_length_mm, cd.nominal_length_mm)))
              / NULLIF(
                  (cd.nominal_length_mm - COALESCE(ci.current_length_mm, cd.nominal_length_mm))
                  / NULLIF(d.current_strokes - COALESCE(ci.strokes_at_install, 0), 0),
                  0)
              AS BIGINT)
         ELSE NULL END                                    AS estimated_strokes_remaining,
    ci.installed_at
FROM engineering.component_instances ci
JOIN engineering.component_definitions cd ON cd.id = ci.component_def_id
LEFT JOIN engineering.dies d ON d.id = ci.current_die_id
WHERE ci.status = 'installed' AND ci.is_active = 1;
GO

PRINT 'GAP 8: v_component_wear_prediction creada';
GO

-- ─────────────────────────────────────────────────────────────────────────────
-- GAP 9: Tracking coste por ciclo de afilado
-- Añadir regrind_cycle a spare_part_cost_entries para agrupar costes por afilado
-- ─────────────────────────────────────────────────────────────────────────────

IF NOT EXISTS (
    SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA = 'maintenance' AND TABLE_NAME = 'spare_part_cost_entries'
      AND COLUMN_NAME = 'regrind_cycle'
)
BEGIN
    ALTER TABLE maintenance.spare_part_cost_entries
        ADD regrind_cycle INT NULL;
    PRINT 'GAP 9: regrind_cycle añadido a spare_part_cost_entries';
END
ELSE PRINT 'GAP 9: regrind_cycle ya existe — skip';
GO

-- Vista v_cost_per_regrind_cycle
IF EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.VIEWS WHERE TABLE_SCHEMA='maintenance' AND TABLE_NAME='v_cost_per_regrind_cycle')
    DROP VIEW maintenance.v_cost_per_regrind_cycle;
GO

CREATE VIEW maintenance.v_cost_per_regrind_cycle AS
SELECT
    spce.spare_id,
    spi.spare_code,
    spi.die_number_v64                                    AS die_number,
    spi.position_code,
    spi.component_category,
    spce.regrind_cycle,
    COUNT(*)                                              AS entries,
    SUM(CASE WHEN spce.cost_type = 'afilado' THEN spce.amount_eur ELSE 0 END)         AS cost_sharpening_eur,
    SUM(CASE WHEN spce.cost_type = 'recubrimiento' THEN spce.amount_eur ELSE 0 END)   AS cost_coating_eur,
    SUM(CASE WHEN spce.cost_type = 'subcontratacion' THEN spce.amount_eur ELSE 0 END) AS cost_subcontract_eur,
    SUM(spce.amount_eur)                                  AS total_cycle_cost_eur
FROM maintenance.spare_part_cost_entries spce
JOIN maintenance.spare_part_inventory spi ON spi.id = spce.spare_id
WHERE spce.is_active = 1 AND spce.regrind_cycle IS NOT NULL
GROUP BY spce.spare_id, spi.spare_code, spi.die_number_v64, spi.position_code,
         spi.component_category, spce.regrind_cycle;
GO

PRINT 'GAP 9: v_cost_per_regrind_cycle creada';
GO

-- ─────────────────────────────────────────────────────────────────────────────
-- GAP 10: Trigger anti-canibalismo
-- Impide instalar componente de un troquel en otro sin rol maintenance.admin
-- Se activa en work_order_components INSERT cuando action_type = 'installed' o 'replaced'
-- ─────────────────────────────────────────────────────────────────────────────

IF EXISTS (SELECT 1 FROM sys.triggers WHERE name = 'trg_prevent_cross_die_cannibalism')
    DROP TRIGGER maintenance.trg_prevent_cross_die_cannibalism;
GO

CREATE TRIGGER maintenance.trg_prevent_cross_die_cannibalism
ON maintenance.work_order_components
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;
    -- Solo aplica a replaced/installed con instancia existente
    IF NOT EXISTS (
        SELECT 1 FROM inserted
        WHERE action_type IN ('replaced','installed')
          AND component_instance_id IS NOT NULL
    ) RETURN;

    -- Verificar que la instancia a instalar no viene de otro troquel activo
    -- (solo si la instancia tiene current_die_id distinto al die_id de la OT)
    IF EXISTS (
        SELECT 1
        FROM inserted i
        JOIN maintenance.work_orders wo ON wo.id = i.work_order_id
        JOIN engineering.component_instances ci ON ci.id = i.component_instance_id
        WHERE i.action_type IN ('replaced','installed')
          AND ci.current_die_id IS NOT NULL
          AND ci.current_die_id != wo.die_id
          AND ci.status = 'installed'
    )
    BEGIN
        RAISERROR(
            'Anti-canibalismo: No se puede instalar un componente que está montado en otro troquel activo. Retírelo primero del troquel origen.',
            16, 1
        );
        ROLLBACK TRANSACTION;
        RETURN;
    END
END;
GO

PRINT 'GAP 10: trg_prevent_cross_die_cannibalism creado';
GO

-- ─────────────────────────────────────────────────────────────────────────────
-- EXTRA: Vista de rendimiento de proveedores por tasa de rechazo
-- (complementa GAP 4 con métricas basadas en incoming_inspections existente)
-- ─────────────────────────────────────────────────────────────────────────────

IF EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.VIEWS WHERE TABLE_SCHEMA='quality' AND TABLE_NAME='v_supplier_quality_performance')
    DROP VIEW quality.v_supplier_quality_performance;
GO

CREATE VIEW quality.v_supplier_quality_performance AS
SELECT
    ii.supplier_id,
    s.trade_name                                           AS supplier_name,
    COUNT(*)                                               AS total_inspections,
    SUM(CASE WHEN ii.result = 'accepted' THEN 1 ELSE 0 END) AS accepted,
    SUM(CASE WHEN ii.result = 'rejected' THEN 1 ELSE 0 END) AS rejected,
    SUM(CASE WHEN ii.result = 'conditional' THEN 1 ELSE 0 END) AS conditional,
    CAST(
        SUM(CASE WHEN ii.result = 'accepted' THEN 1.0 ELSE 0 END)
        / NULLIF(COUNT(*), 0) * 100
        AS DECIMAL(5,2)
    )                                                      AS acceptance_rate_pct,
    SUM(ii.quantity_inspected)                              AS total_qty_inspected,
    SUM(ii.quantity_rejected)                               AS total_qty_rejected,
    MAX(ii.created_at)                                     AS last_inspection_at
FROM quality.incoming_inspections ii
LEFT JOIN master.suppliers s ON s.id = ii.supplier_id
WHERE ii.is_active = 1
GROUP BY ii.supplier_id, s.trade_name;
GO

PRINT 'EXTRA: v_supplier_quality_performance creada';
GO

-- ─────────────────────────────────────────────────────────────────────────────
-- SP: sp_generate_reorder_drafts — genera borradores de pedido automáticos
-- ─────────────────────────────────────────────────────────────────────────────

IF EXISTS (SELECT 1 FROM sys.procedures WHERE schema_id = SCHEMA_ID('maintenance') AND name = 'sp_generate_reorder_drafts')
    DROP PROCEDURE maintenance.sp_generate_reorder_drafts;
GO

CREATE PROCEDURE maintenance.sp_generate_reorder_drafts
    @generated_count INT OUTPUT
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @now DATETIME2 = SYSDATETIME();
    SET @generated_count = 0;

    -- Buscar componentes con stock por debajo de min_stock y sin borrador activo
    INSERT INTO maintenance.purchase_order_drafts
        (company_id, component_def_id, spare_id, supplier_id, quantity_needed,
         unit_cost_eur, urgency, trigger_reason, current_stock, min_stock_level,
         reorder_quantity, created_at)
    SELECT
        sl.company_id,
        sl.component_def_id,
        spi.id,                              -- spare_id (el que disparó)
        spi.manufacturer_id,                 -- supplier preferido
        COALESCE(cd.reorder_quantity, cd.min_stock_level, 1)  AS qty_needed,
        spi.cost_material_eur,               -- coste unitario estimado
        CASE
            WHEN sl.current_quantity = 0 THEN 'critical'
            WHEN sl.current_quantity <= cd.min_stock_level / 2 THEN 'high'
            ELSE 'normal'
        END,
        'reorder_point',
        sl.current_quantity,
        cd.min_stock_level,
        COALESCE(cd.reorder_quantity, cd.min_stock_level),
        @now
    FROM maintenance.stock_levels sl
    JOIN engineering.component_definitions cd ON cd.id = sl.component_def_id
    LEFT JOIN maintenance.spare_part_inventory spi
        ON spi.component_def_id = sl.component_def_id
        AND spi.company_id = sl.company_id
        AND spi.is_active = 1
        AND spi.status = 'disponible'
    WHERE sl.is_active = 1
      AND cd.min_stock_level IS NOT NULL
      AND cd.min_stock_level > 0
      AND sl.current_quantity <= cd.min_stock_level
      -- No generar si ya hay borrador pendiente para este componente
      AND NOT EXISTS (
          SELECT 1 FROM maintenance.purchase_order_drafts pod
          WHERE pod.component_def_id = sl.component_def_id
            AND pod.company_id = sl.company_id
            AND pod.status IN ('draft','sent')
            AND pod.is_active = 1
      );

    SET @generated_count = @@ROWCOUNT;

    PRINT 'sp_generate_reorder_drafts: ' + CAST(@generated_count AS VARCHAR) + ' borradores generados';
END;
GO

PRINT 'SP: sp_generate_reorder_drafts creado';
GO

-- ─────────────────────────────────────────────────────────────────────────────
-- Verificación final
-- ─────────────────────────────────────────────────────────────────────────────

PRINT '';
PRINT '=== Verificación Migración 144 ===';

SELECT 'lifecycle_log.destination' AS feature,
       CASE WHEN EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_SCHEMA='maintenance' AND TABLE_NAME='component_lifecycle_log' AND COLUMN_NAME='destination') THEN 'OK' ELSE 'FAIL' END AS status
UNION ALL
SELECT 'purchase_order_drafts',
       CASE WHEN EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA='maintenance' AND TABLE_NAME='purchase_order_drafts') THEN 'OK' ELSE 'FAIL' END
UNION ALL
SELECT 'fk_spare→dimensional_reports',
       CASE WHEN EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name='fk_spare_dimensional_report') THEN 'OK' ELSE 'FAIL' END
UNION ALL
SELECT 'quality.certificates',
       CASE WHEN EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA='quality' AND TABLE_NAME='certificates') THEN 'OK' ELSE 'FAIL' END
UNION ALL
SELECT 'v_spare_parts_cost_by_wear_class',
       CASE WHEN EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.VIEWS WHERE TABLE_SCHEMA='maintenance' AND TABLE_NAME='v_spare_parts_cost_by_wear_class') THEN 'OK' ELSE 'FAIL' END
UNION ALL
SELECT 'locations.max_capacity',
       CASE WHEN EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_SCHEMA='master' AND TABLE_NAME='locations' AND COLUMN_NAME='max_capacity') THEN 'OK' ELSE 'FAIL' END
UNION ALL
SELECT 'v_component_wear_prediction',
       CASE WHEN EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.VIEWS WHERE TABLE_SCHEMA='maintenance' AND TABLE_NAME='v_component_wear_prediction') THEN 'OK' ELSE 'FAIL' END
UNION ALL
SELECT 'cost_entries.regrind_cycle',
       CASE WHEN EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_SCHEMA='maintenance' AND TABLE_NAME='spare_part_cost_entries' AND COLUMN_NAME='regrind_cycle') THEN 'OK' ELSE 'FAIL' END
UNION ALL
SELECT 'v_cost_per_regrind_cycle',
       CASE WHEN EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.VIEWS WHERE TABLE_SCHEMA='maintenance' AND TABLE_NAME='v_cost_per_regrind_cycle') THEN 'OK' ELSE 'FAIL' END
UNION ALL
SELECT 'trg_prevent_cross_die_cannibalism',
       CASE WHEN EXISTS (SELECT 1 FROM sys.triggers WHERE name='trg_prevent_cross_die_cannibalism') THEN 'OK' ELSE 'FAIL' END
UNION ALL
SELECT 'v_supplier_quality_performance',
       CASE WHEN EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.VIEWS WHERE TABLE_SCHEMA='quality' AND TABLE_NAME='v_supplier_quality_performance') THEN 'OK' ELSE 'FAIL' END
UNION ALL
SELECT 'sp_generate_reorder_drafts',
       CASE WHEN EXISTS (SELECT 1 FROM sys.procedures WHERE schema_id = SCHEMA_ID('maintenance') AND name = 'sp_generate_reorder_drafts') THEN 'OK' ELSE 'FAIL' END;

PRINT '';
PRINT '=== Migración 144 completada ===';
GO
