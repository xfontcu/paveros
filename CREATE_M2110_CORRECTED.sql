SET QUOTED_IDENTIFIER ON
SET ANSI_NULLS ON

PRINT '===================== Creando M-2110 ====================='

INSERT INTO engineering.dies (
    id, die_number, part_uuid, status,
    shut_height_mm, strip_width_mm, progression_mm, num_stages,
    total_strokes_lifetime, current_strokes,
    commissioning_date, last_maintenance_date, next_maintenance_due,
    notes, created_at, created_by, modified_at, modified_by, is_active,
    strokes_since_sharpen, sharpen_limit_strokes,
    ownership_type, design_hours_estimated, weight_kg
)
VALUES (
    NEWID(),
    'M-2110',
    NEWID(),
    'OPERATIONAL',
    150,
    250,
    12.5,
    8,
    5000000,
    2450000,
    CAST('2024-03-15' AS DATE),
    CAST('2026-06-01' AS DATE),
    CAST('2026-07-15' AS DATE),
    'Daimler AG deep drawing die. 8-cavity progressive. IATF certified 2026-Q3.',
    GETDATE(),
    'xfontcuberta@paver.es',
    GETDATE(),
    'xfontcuberta@paver.es',
    1,
    125000,
    250000,
    'OWN',
    480,
    8500
)

PRINT 'M-2110 record created'
PRINT ''
PRINT '===================== Validación ====================='

SELECT
    'M-2110 exists' as Validacion,
    CASE WHEN EXISTS(SELECT 1 FROM engineering.dies WHERE die_number = 'M-2110')
        THEN 'SÍ' ELSE 'NO' END as Resultado

SELECT
    'M-2110 strokes at 49% lifecycle' as Validacion,
    CAST(current_strokes AS VARCHAR(10)) + ' / ' + CAST(total_strokes_lifetime AS VARCHAR(10)) as Valor
FROM engineering.dies
WHERE die_number = 'M-2110'
