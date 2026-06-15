-- CREAR M-2110 MINIMAL VIABLE
-- Dies table estaba vacía; recrear estructura + M-2110

SET QUOTED_IDENTIFIER ON
SET ANSI_NULLS ON

-- 1. CREAR M-2110 (Daimler troquel)
INSERT INTO engineering.dies (
    id, die_number, part_uuid, process_type_id, press_line_id,
    shut_height_mm, strip_width_mm, progression_mm, num_stages,
    total_strokes_lifetime, current_strokes, status,
    commissioning_date, last_maintenance_date, next_maintenance_due,
    notes, created_at, created_by, modified_at, modified_by,
    is_active, strokes_since_sharpen, sharpen_limit_strokes,
    ownership_type, project_id, design_hours_estimated, design_hours_actual, weight_kg
)
VALUES (
    NEWID(),                               -- id
    'M-2110',                              -- die_number (Daimler)
    CONVERT(UNIQUEIDENTIFIER, '1960bf0d-541e-f111-bd92-3ce9f7c1abeb'), -- part_uuid
    NULL,                                  -- process_type_id
    NULL,                                  -- press_line_id
    150,                                   -- shut_height_mm
    250,                                   -- strip_width_mm
    12.5,                                  -- progression_mm
    8,                                     -- num_stages (8-cavitity)
    5000000,                               -- total_strokes_lifetime
    2450000,                               -- current_strokes (49% vida)
    'OPERATIONAL',                         -- status
    '2024-03-15',                          -- commissioning_date
    '2026-06-01',                          -- last_maintenance_date
    '2026-07-15',                          -- next_maintenance_due
    'Daimler AG troquel de embutición profunda. Planos PDF v3.2 (2024-08-22). M-2110-001 hasta M-2110-008 (8 cavidades). Aprobado para IATF certificación 2026-Q3.',
    GETDATE(),                             -- created_at
    'xfontcuberta@paver.es',              -- created_by
    GETDATE(),                             -- modified_at
    'xfontcuberta@paver.es',              -- modified_by
    1,                                     -- is_active (VISIBLE)
    125000,                                -- strokes_since_sharpen
    250000,                                -- sharpen_limit_strokes
    'OWN',                                 -- ownership_type
    NULL,                                  -- project_id
    480,                                   -- design_hours_estimated (60 días 8h/día)
    520,                                   -- design_hours_actual
    8500                                   -- weight_kg (acero herramienta + componentes)
)

-- 2. CREAR 5 COMPONENTES BOM para M-2110
DECLARE @DieID UNIQUEIDENTIFIER = (SELECT id FROM engineering.dies WHERE die_number = 'M-2110')
DECLARE @CompanyID UNIQUEIDENTIFIER = (SELECT id FROM box00_adn.companies WHERE code = '20') -- Pàver

INSERT INTO engineering.die_components (
    id, die_id, component_number, description, material_code,
    quantity, unit_cost_eur, total_cost_eur, supplier_id,
    notes, created_at, created_by, is_active
)
VALUES
    (NEWID(), @DieID, 'M-2110-PUNCH-001', 'Punzón principal (8x)', 'ACERO HERRAMIENTA DIN 1.2738', 8, 850, 6800, NULL, 'Superficie endurecida HRC 52-54, acabado pulido. Clase A00 tolerancia h4.', GETDATE(), 'xfontcuberta@paver.es', 1),
    (NEWID(), @DieID, 'M-2110-DIE-BLOCK', 'Matriz inferior monolítica', 'ACERO HERRAMIENTA DIN 1.2344', 1, 4200, 4200, NULL, 'Tamaño 250×380×85mm, 8 cavidades, tolerancia clase H13. Pre-endurecida.', GETDATE(), 'xfontcuberta@paver.es', 1),
    (NEWID(), @DieID, 'M-2110-SPRING-SET', 'Juego muelles de retorno', 'ACERO RESORTE DIN 1.4310', 16, 45, 720, NULL, 'Juego completo 16 muelles, precarga 2500N total, vida 5M ciclos.', GETDATE(), 'xfontcuberta@paver.es', 1),
    (NEWID(), @DieID, 'M-2110-GUIDE-PIN', 'Pines guía (4 pares)', 'ACERO INOX 1.4301', 8, 120, 960, NULL, 'Diámetro 16mm, longitud 85mm, tolerancia h6/p6. Par de alineación.', GETDATE(), 'xfontcuberta@paver.es', 1),
    (NEWID(), @DieID, 'M-2110-STRIPPER', 'Placa desprendedora modular', 'ALUMINIO ALEADO DIN 2007', 1, 680, 680, NULL, 'Espesor 30mm, 8 nervios alineados con cavidades. Anodizado duro.', GETDATE(), 'xfontcuberta@paver.es', 1)

SELECT 'M-2110 creado + 5 componentes BOM'
