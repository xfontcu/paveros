/*
 * Migration 118 — Department Client/Supplier Relations + CHR by Department View
 * PaverBD — 2026-03-27
 *
 * Feature 1: box00_adn.department_relations (internal client/supplier between departments)
 * Feature 2: rrhh.v_chr_by_department (aggregated CHR per department from real data)
 */

-- ============================================================
-- FEATURE 1: Department Client/Supplier Relations
-- ============================================================

IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA='box00_adn' AND TABLE_NAME='department_relations')
BEGIN
    CREATE TABLE box00_adn.department_relations (
        id UNIQUEIDENTIFIER DEFAULT NEWSEQUENTIALID() PRIMARY KEY,
        client_department_id UNIQUEIDENTIFIER NOT NULL,
        supplier_department_id UNIQUEIDENTIFIER NOT NULL,
        relation_type VARCHAR(30) NOT NULL DEFAULT 'interno',
        service_description NVARCHAR(500) NULL,
        sla_days INT NULL,
        cost_allocation_method VARCHAR(20) DEFAULT 'directo',
        is_active BIT DEFAULT 1,
        created_at DATETIME2 DEFAULT SYSUTCDATETIME(),
        CONSTRAINT FK_dr_client FOREIGN KEY (client_department_id) REFERENCES box00_adn.departments(id),
        CONSTRAINT FK_dr_supplier FOREIGN KEY (supplier_department_id) REFERENCES box00_adn.departments(id),
        CONSTRAINT CK_dr_not_self CHECK (client_department_id != supplier_department_id),
        CONSTRAINT CK_dr_relation_type CHECK (relation_type IN ('interno', 'externo', 'mixto')),
        CONSTRAINT CK_dr_cost_method CHECK (cost_allocation_method IN ('directo', 'prorrateo', 'abc')),
        CONSTRAINT UQ_dr_pair UNIQUE (client_department_id, supplier_department_id)
    );

    PRINT 'Created table box00_adn.department_relations';
END
GO

-- Index for lookups by client and supplier
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_dr_client_dept')
    CREATE INDEX IX_dr_client_dept ON box00_adn.department_relations(client_department_id) WHERE is_active = 1;
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_dr_supplier_dept')
    CREATE INDEX IX_dr_supplier_dept ON box00_adn.department_relations(supplier_department_id) WHERE is_active = 1;
GO

-- Seed real Paver department relations (company_id = 20)
-- Using department IDs from box00_adn.departments where company_id=20
DECLARE @PROD UNIQUEIDENTIFIER = 'AE730CC4-FC64-4F4C-88CE-40AC6B0D145B'; -- Produccion
DECLARE @ING  UNIQUEIDENTIFIER = 'A8EE3DEA-0C1F-F111-BD93-3CE9F7C1ABEB';  -- Ingenieria
DECLARE @MNT  UNIQUEIDENTIFIER = 'A7EE3DEA-0C1F-F111-BD93-3CE9F7C1ABEB';  -- Mantenimiento
DECLARE @CAL  UNIQUEIDENTIFIER = 'B70293E9-7E10-4427-A0B7-9A6519053F6A';  -- Calidad
DECLARE @COM  UNIQUEIDENTIFIER = 'EC6923C0-D1EA-4030-A398-A8C6A0B04BA1';  -- Comercial
DECLARE @MEC  UNIQUEIDENTIFIER = '350ADC23-2B4B-47DE-9F6F-1C247F42C33D';  -- Mecanizado
DECLARE @ITS  UNIQUEIDENTIFIER = '640E40E7-9A01-4C42-A781-4774AECCC8D3';  -- IT / Seguridad

-- Produccion (client) <- Ingenieria (supplier): Diseno y fabricacion de troqueles
IF NOT EXISTS (SELECT 1 FROM box00_adn.department_relations WHERE client_department_id=@PROD AND supplier_department_id=@ING)
    INSERT INTO box00_adn.department_relations (client_department_id, supplier_department_id, relation_type, service_description, sla_days, cost_allocation_method)
    VALUES (@PROD, @ING, 'interno', N'Diseño y fabricación de troqueles', 15, 'directo');

-- Produccion (client) <- Mantenimiento (supplier): Mantenimiento preventivo/correctivo
IF NOT EXISTS (SELECT 1 FROM box00_adn.department_relations WHERE client_department_id=@PROD AND supplier_department_id=@MNT)
    INSERT INTO box00_adn.department_relations (client_department_id, supplier_department_id, relation_type, service_description, sla_days, cost_allocation_method)
    VALUES (@PROD, @MNT, 'interno', N'Mantenimiento preventivo y correctivo de maquinaria', 3, 'directo');

-- Produccion (client) <- Calidad (supplier): Control de calidad y SPC
IF NOT EXISTS (SELECT 1 FROM box00_adn.department_relations WHERE client_department_id=@PROD AND supplier_department_id=@CAL)
    INSERT INTO box00_adn.department_relations (client_department_id, supplier_department_id, relation_type, service_description, sla_days, cost_allocation_method)
    VALUES (@PROD, @CAL, 'interno', N'Control de calidad, SPC y validación dimensional', 1, 'prorrateo');

-- Comercial (client) <- Ingenieria (supplier): Estudios de factibilidad
IF NOT EXISTS (SELECT 1 FROM box00_adn.department_relations WHERE client_department_id=@COM AND supplier_department_id=@ING)
    INSERT INTO box00_adn.department_relations (client_department_id, supplier_department_id, relation_type, service_description, sla_days, cost_allocation_method)
    VALUES (@COM, @ING, 'interno', N'Estudios de factibilidad y presupuestos técnicos', 5, 'directo');

-- Comercial (client) <- Produccion (supplier): Fabricacion de pedidos
IF NOT EXISTS (SELECT 1 FROM box00_adn.department_relations WHERE client_department_id=@COM AND supplier_department_id=@PROD)
    INSERT INTO box00_adn.department_relations (client_department_id, supplier_department_id, relation_type, service_description, sla_days, cost_allocation_method)
    VALUES (@COM, @PROD, 'interno', N'Fabricación de pedidos y entregas a cliente', 20, 'abc');

-- Ingenieria (client) <- Mecanizado (supplier): Mecanizado de componentes
IF NOT EXISTS (SELECT 1 FROM box00_adn.department_relations WHERE client_department_id=@ING AND supplier_department_id=@MEC)
    INSERT INTO box00_adn.department_relations (client_department_id, supplier_department_id, relation_type, service_description, sla_days, cost_allocation_method)
    VALUES (@ING, @MEC, 'interno', N'Mecanizado CNC de componentes de troquel', 10, 'directo');

-- All departments (using a representative set) <- IT: Soporte informatico
-- We'll add IT as supplier to all main departments
IF NOT EXISTS (SELECT 1 FROM box00_adn.department_relations WHERE client_department_id=@PROD AND supplier_department_id=@ITS)
    INSERT INTO box00_adn.department_relations (client_department_id, supplier_department_id, relation_type, service_description, sla_days, cost_allocation_method)
    VALUES (@PROD, @ITS, 'interno', N'Soporte informático y PaverBD', 1, 'prorrateo');

IF NOT EXISTS (SELECT 1 FROM box00_adn.department_relations WHERE client_department_id=@ING AND supplier_department_id=@ITS)
    INSERT INTO box00_adn.department_relations (client_department_id, supplier_department_id, relation_type, service_description, sla_days, cost_allocation_method)
    VALUES (@ING, @ITS, 'interno', N'Soporte informático y PaverBD', 1, 'prorrateo');

IF NOT EXISTS (SELECT 1 FROM box00_adn.department_relations WHERE client_department_id=@COM AND supplier_department_id=@ITS)
    INSERT INTO box00_adn.department_relations (client_department_id, supplier_department_id, relation_type, service_description, sla_days, cost_allocation_method)
    VALUES (@COM, @ITS, 'interno', N'Soporte informático y PaverBD', 1, 'prorrateo');

IF NOT EXISTS (SELECT 1 FROM box00_adn.department_relations WHERE client_department_id=@MNT AND supplier_department_id=@ITS)
    INSERT INTO box00_adn.department_relations (client_department_id, supplier_department_id, relation_type, service_description, sla_days, cost_allocation_method)
    VALUES (@MNT, @ITS, 'interno', N'Soporte informático y PaverBD', 1, 'prorrateo');

IF NOT EXISTS (SELECT 1 FROM box00_adn.department_relations WHERE client_department_id=@CAL AND supplier_department_id=@ITS)
    INSERT INTO box00_adn.department_relations (client_department_id, supplier_department_id, relation_type, service_description, sla_days, cost_allocation_method)
    VALUES (@CAL, @ITS, 'interno', N'Soporte informático y PaverBD', 1, 'prorrateo');

IF NOT EXISTS (SELECT 1 FROM box00_adn.department_relations WHERE client_department_id=@MEC AND supplier_department_id=@ITS)
    INSERT INTO box00_adn.department_relations (client_department_id, supplier_department_id, relation_type, service_description, sla_days, cost_allocation_method)
    VALUES (@MEC, @ITS, 'interno', N'Soporte informático y PaverBD', 1, 'prorrateo');

PRINT 'Seeded department relations (company_id=20)';
GO

-- View: v_department_relations joining with department names
CREATE OR ALTER VIEW box00_adn.v_department_relations AS
SELECT
    dr.id,
    dr.client_department_id,
    dc.code AS client_code,
    dc.name AS client_name,
    dr.supplier_department_id,
    ds.code AS supplier_code,
    ds.name AS supplier_name,
    dr.relation_type,
    dr.service_description,
    dr.sla_days,
    dr.cost_allocation_method,
    dr.is_active,
    dr.created_at
FROM box00_adn.department_relations dr
    JOIN box00_adn.departments dc ON dc.id = dr.client_department_id
    JOIN box00_adn.departments ds ON ds.id = dr.supplier_department_id;
GO

PRINT 'Created view box00_adn.v_department_relations';
GO

-- ============================================================
-- FEATURE 2: CHR by Department (aggregated view)
-- ============================================================

CREATE OR ALTER VIEW rrhh.v_chr_by_department AS
SELECT
    d.id AS department_id,
    d.name AS department_name,
    d.code AS department_code,
    COUNT(DISTINCT s.id) AS staff_count,
    -- Average CHR from staff (rrhh.chr_snapshots latest per staff in this dept)
    ISNULL(
        (SELECT AVG(cs.chr_eur_hour)
         FROM rrhh.chr_snapshots cs
         JOIN box00_adn.staff st ON st.id = cs.staff_id
         WHERE st.department_id = d.id AND st.is_active = 1
           AND cs.snapshot_date = (
               SELECT MAX(cs2.snapshot_date) FROM rrhh.chr_snapshots cs2 WHERE cs2.staff_id = cs.staff_id
           )
        ),
        -- Fallback: from work orders if no CHR snapshots
        ISNULL(
            (SELECT AVG(wo.chr_snapshot_eur_hour)
             FROM maintenance.work_orders wo
             WHERE wo.department_id = d.id AND wo.chr_snapshot_eur_hour > 0),
            45.00 -- default 45 EUR/h
        )
    ) AS avg_chr_eur_hour,
    -- Machine average purchase cost (no cost_per_hour column exists)
    ISNULL(
        (SELECT AVG(m.purchase_cost_eur)
         FROM master.machines m
         WHERE m.department_id = d.id AND m.purchase_cost_eur > 0),
        0
    ) AS avg_machine_purchase_cost_eur,
    -- Combined rate: staff CHR + amortized machine cost (rough: purchase / 5 years / 1800h)
    ISNULL(
        (SELECT AVG(cs.chr_eur_hour)
         FROM rrhh.chr_snapshots cs
         JOIN box00_adn.staff st ON st.id = cs.staff_id
         WHERE st.department_id = d.id AND st.is_active = 1
           AND cs.snapshot_date = (
               SELECT MAX(cs2.snapshot_date) FROM rrhh.chr_snapshots cs2 WHERE cs2.staff_id = cs.staff_id
           )
        ),
        ISNULL(
            (SELECT AVG(wo.chr_snapshot_eur_hour)
             FROM maintenance.work_orders wo
             WHERE wo.department_id = d.id AND wo.chr_snapshot_eur_hour > 0),
            45.00
        )
    ) + ISNULL(
        (SELECT AVG(m.purchase_cost_eur) / 5.0 / 1800.0
         FROM master.machines m
         WHERE m.department_id = d.id AND m.purchase_cost_eur > 0),
        0
    ) AS combined_rate_eur_hour
FROM box00_adn.departments d
LEFT JOIN box00_adn.staff s ON s.department_id = d.id AND s.is_active = 1
WHERE d.is_active = 1
GROUP BY d.id, d.name, d.code;
GO

PRINT 'Created view rrhh.v_chr_by_department';
GO

PRINT '=== Migration 118 complete: department_relations + v_chr_by_department ===';
GO
