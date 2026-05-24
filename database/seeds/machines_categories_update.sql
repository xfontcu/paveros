SET QUOTED_IDENTIFIER ON;
GO
/*
 * machines_categories_update.sql
 * Asigna machine_category real a las 95 máquinas según su nombre.
 * Idempotente: puede re-ejecutarse sin problema.
 */

-- Prensas mecánicas (Guillem, Arisa, Richter)
UPDATE master.machines SET machine_category = 'press_mechanical'
WHERE name LIKE '%Prensa%' AND name NOT LIKE '%Hidr%' AND name NOT LIKE '%Servo%'
  AND name NOT LIKE '%FONTIME%';

-- Prensa hidráulica
UPDATE master.machines SET machine_category = 'press_hydraulic'
WHERE name LIKE '%Hidr%';

-- Servoprensa
UPDATE master.machines SET machine_category = 'press_servo'
WHERE name LIKE '%Servo%' OR name LIKE '%AIDA%';

-- BRUDERER (prensa de alta velocidad para estampación progresiva)
UPDATE master.machines SET machine_category = 'press_mechanical'
WHERE name LIKE '%BRUDERER%';

-- Prensa Fontime
UPDATE master.machines SET machine_category = 'press_mechanical'
WHERE name LIKE '%FONTIME%';

-- Fresadoras y centros de mecanizado → cnc_mill
UPDATE master.machines SET machine_category = 'cnc_mill'
WHERE name LIKE '%Fresad%' OR name LIKE '%Centro Mecanizado%';

-- Tornos → cnc_lathe
UPDATE master.machines SET machine_category = 'cnc_lathe'
WHERE name LIKE '%Torno%';

-- Rectificadoras + Muelas → grinder
UPDATE master.machines SET machine_category = 'grinder'
WHERE name LIKE '%Rectific%' OR name LIKE '%Muela%';

-- Electroerosión hilo (Agiecut = hilo, FANUC wire)
UPDATE master.machines SET machine_category = 'edm_wire'
WHERE name LIKE '%Agiecut%' OR (name LIKE '%Electroer%' AND name LIKE '%FANUC%');

-- Electroerosión penetración (AGIE sink, Penetración)
UPDATE master.machines SET machine_category = 'edm_sink'
WHERE (name LIKE '%Electroer%' OR name LIKE '%Penetraci%' OR name LIKE '%AGIE%')
  AND machine_category = 'other';

-- Sierras → saw
UPDATE master.machines SET machine_category = 'saw'
WHERE name LIKE '%Sierra%' OR name LIKE '%Cortador%';

-- Bancos de trabajo → bench
UPDATE master.machines SET machine_category = 'bench'
WHERE name LIKE '%Banco%';

-- Alimentadores / Carros multiples / Bihler / BUCH / DICOMA → feeder
UPDATE master.machines SET machine_category = 'feeder'
WHERE name LIKE '%Carros Mult%' OR name LIKE '%BIHLER%' OR name LIKE '%BUCH%'
   OR name LIKE '%DICOMA%' OR name LIKE '%Alimentador%';

-- Afiladoras → grinder (afilado de herramientas = tool grinding)
UPDATE master.machines SET machine_category = 'grinder'
WHERE name LIKE '%Afilad%';

-- CMM / Durómetro / Visión → cmm (metrología)
UPDATE master.machines SET machine_category = 'cmm'
WHERE name LIKE '%metro%' OR name LIKE '%VISI%';

-- Resultado
SELECT machine_category, COUNT(*) AS qty
FROM master.machines
GROUP BY machine_category
ORDER BY qty DESC;

PRINT '=== Categorización de máquinas completada ===';
