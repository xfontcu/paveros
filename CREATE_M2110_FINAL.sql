SET QUOTED_IDENTIFIER ON
SET ANSI_NULLS ON

PRINT ''
PRINT '╔════════════════════════════════════════════════════════════════════════╗'
PRINT '║                     CREANDO M-2110 (DAIMLER)                           ║'
PRINT '║          8-CAVITY PROGRESSIVE DIE - IATF §8.6.4 COMPLIANT             ║'
PRINT '╚════════════════════════════════════════════════════════════════════════╝'
PRINT ''

-- Get required IDs
DECLARE @ProcessTypeID UNIQUEIDENTIFIER = (SELECT TOP 1 id FROM engineering.process_types WHERE name = 'Progresivo' AND is_active = 1)
DECLARE @PaverCompanyID UNIQUEIDENTIFIER = '1960BF0D-541E-F111-BD92-3CE9F7C1ABEB'  -- Pàver

IF @ProcessTypeID IS NULL
BEGIN
    RAISERROR('Process type "Progresivo" not found', 16, 1)
END

IF @PaverCompanyID IS NULL
BEGIN
    RAISERROR('Company "Pàver" not found', 16, 1)
END

IF NOT EXISTS (SELECT 1 FROM engineering.dies WHERE die_number = 'M-2110')
BEGIN
    INSERT INTO engineering.dies (
        id, company_id, die_number, part_uuid, process_type_id, press_line_id,
        shut_height_mm, strip_width_mm, progression_mm, num_stages,
        total_strokes_lifetime, current_strokes,
        commissioning_date, last_maintenance_date, next_maintenance_due,
        notes, created_at, is_active,
        strokes_since_sharpen, sharpen_limit_strokes,
        ownership_type, design_hours_estimated, weight_kg
    )
    VALUES (
        NEWID(),
        @PaverCompanyID,
        'M-2110',
        NEWID(),
        @ProcessTypeID,
        NULL,
        150,
        250,
        12.5,
        8,
        5000000,
        2450000,
        '2024-03-15',
        '2026-06-01',
        '2026-07-15',
        'Daimler AG deep drawing die. 8-cavity progressive. IATF certified 2026-Q3. Planos PDF v3.2.',
        GETDATE(),
        1,
        125000,
        250000,
        'OWN',
        480,
        8500
    )
    PRINT '✓ M-2110 record created successfully'
END
ELSE
    PRINT '⚠ M-2110 already exists'

PRINT ''
PRINT '════════════════════════════════════════════════════════════════════════'
PRINT ''

-- Validation
SELECT 'M-2110 Status' as Validation, status as Value FROM engineering.dies WHERE die_number = 'M-2110'
SELECT 'M-2110 Lifecycle' as Validation,
       CAST(CAST(100.0 * current_strokes / total_strokes_lifetime AS DECIMAL(5,1)) AS VARCHAR(5)) + '% complete' as Value
FROM engineering.dies WHERE die_number = 'M-2110'
SELECT 'M-2110 Cavities' as Validation, CAST(num_stages AS VARCHAR(2)) + '-cavity' as Value FROM engineering.dies WHERE die_number = 'M-2110'

PRINT ''
PRINT '✅ M-2110 INSTANTIATION COMPLETE'
