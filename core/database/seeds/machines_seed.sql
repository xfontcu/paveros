-- ============================================================
-- Seeds: Parque de maquinaria — master.machines
-- Fuente: LISTADO MAQUINAS.xlsx (2026-03-18)
-- 95 máquinas: 93×company 20 (Pàver), 1×company 30 (Relem), 1×company 40 (Fontime)
-- Campos pendientes de completar: manufacturer, model, location, specs...
-- Idempotente: WHERE NOT EXISTS evita duplicados en re-ejecución
-- ============================================================

SET QUOTED_IDENTIFIER ON;
GO

PRINT '=== Seeds: master.machines (95 registros) ===';
GO

INSERT INTO master.machines
    (company_id, asset_code, name, machine_category,
     machine_rate_eur_hour, status, is_active)
SELECT v.company_id, v.asset_code, v.name, v.machine_category,
       v.machine_rate_eur_hour, v.status, v.is_active
FROM (VALUES
    (20, N'9',       N'Muela (Matricería)',              'other',  3.0000,    'available',      1),
    (20, N'17',      N'Cabezal Elgo',                   'other',  3.0000,    'available',      1),
    (20, N'19',      N'Máquina taladrar Aramón',        'other',  3.0000,    'available',      1),
    (20, N'22',      N'Sierra Lima Morales',            'other',  1.5000,    'available',      1),
    (20, N'23',      N'Torno Cil.700 mm.Leopold',       'other',  3.0000,    'available',      1),
    (20, N'28',      N'Máq.de Roscar Ciclomatic',       'other',  1.5000,    'available',      1),
    (20, N'33',      N'Rectificadora Churchill',        'other',  5.0000,    'available',      1),
    (20, N'35',      N'Cortador Mediano',               'other',  1.5000,    'available',      1),
    (20, N'41',      N'Prensa de 80 Tns.Guillem',       'other',  7.0000,    'available',      1),
    (20, N'44',      N'Máq.Soldar Sciaky 29 KVA.',      'other',  2.0000,    'available',      1),
    (20, N'45',      N'Fresadora Pend.LAGUN',           'other',  5.0000,    'available',      1),
    (20, N'46',      N'Fresadora Univ.FEXAC',           'other',  5.0000,    'available',      1),
    (20, N'47',      N'Rectific.univ.Churchill',        'other',  3.0000,    'available',      1),
    (20, N'50',      N'Prensa 40 Tns.Aut.Guillem',      'other',  3.0000,    'available',      1),
    (20, N'51',      N'Prensa 15 Tns.Guillem',          'other',  3.0000,    'available',      1),
    (20, N'53',      N'Fresad.Univ.FEXAC',              'other',  5.0000,    'available',      1),
    (20, N'54',      N'Prensa 40 Tns.Guillem',          'other',  3.0000,    'available',      1),
    (20, N'56',      N'Prensa 40 Tns.Guillem',          'other',  3.0000,    'available',      1),
    (20, N'59',      N'Máquina Pruebas embutib.',       'other',  3.0000,    'available',      1),
    (20, N'63',      N'Soldadura eléctr.DINARCO',       'other',  2.0000,    'available',      1),
    (20, N'69',      N'Afiladora Universal',            'other',  1.5000,    'available',      1),
    (20, N'71',      N'Sierra Mecánica de 18"',         'other',  1.5000,    'available',      1),
    (20, N'75',      N'Prensa 40 Tns.Guillem',          'other',  3.0000,    'available',      1),
    (20, N'76',      N'Durómetro univ.CENTAUR',         'other',  1.5000,    'available',      1),
    (20, N'77',      N'Taladro 35 CA Ibarmia',          'other',  3.0000,    'available',      1),
    (20, N'79',      N'Afiladora Elite',                'other',  3.0000,    'available',      1),
    (20, N'80',      N'Prensa 125 Tns.Guillem',         'other',  7.0000,    'available',      1),
    (20, N'82',      N'Prensa 80 Hidrául.Guillem',      'other',  7.0000,    'available',      1),
    (20, N'84',      N'Prensa 80 Tns.Guillem',          'other',  3.0000,    'available',      1),
    (20, N'86',      N'Taladro sobremesa Anfo',         'other',  3.0000,    'available',      1),
    (20, N'89',      N'Taladro 35 CA Ibarmia',          'other',  3.0000,    'available',      1),
    (20, N'90',      N'Bombo alisar galvanizador',      'other',  3.0051,    'available',      1),
    (20, N'92',      N'Máq.penetración L-15',           'other',  5.0000,    'available',      1),
    (20, N'94',      N'Prensa 40 Tns.Aut.Guillem',      'other',  4.0000,    'available',      1),
    (20, N'95',      N'Prensa 40 Tns.Aut.Guillem',      'other',  4.0000,    'available',      1),
    (20, N'101',     N'Sección encajado',               'other',  1.5000,    'available',      1),
    (20, N'102',     N'Banco de Matricería',            'other',  1.5000,    'available',      1),
    (20, N'103',     N'Taladro-Clevis',                 'other',  1.0000,    'available',      1),
    (20, N'104',     N'Prensa de 125 Tns.Arisa',        'other',  7.0000,    'available',      1),
    (20, N'105',     N'Máq.soldar Sciaky 53 KVA',       'other',  2.0000,    'available',      1),
    (20, N'113',     N'Máq.Electroer.D-250 AGIE',       'other', 10.0000,    'available',      1),
    (20, N'117',     N'Programador Electr.',             'other',  5.0000,    'available',      1),
    (20, N'119',     N'Taladro IRSA',                   'other',  3.0000,    'available',      1),
    (20, N'125',     N'Prensa de 125 Tns Gillem',       'other',  7.0000,    'available',      1),
    (20, N'136',     N'Rectificadora Sup 750x400',      'other',  5.0000,    'available',      1),
    (20, N'148',     N'Prensa de 40 Tns.Guillem',       'other',  3.0000,    'available',      1),
    (20, N'149',     N'Prensa de 25 Tns.Guillem',       'other',  3.0000,    'available',      1),
    (20, N'154',     N'Prensa de 200 Tns.Guillem',      'other', 24.0000,    'available',      1),
    (20, N'156',     N'Prensa 80 D.Mont.Guilleml',      'other',  5.5000,    'available',      1),
    (20, N'158',     N'Máq.Electroer.Agiecut-200',      'other', 10.0000,    'available',      1),
    (20, N'160',     N'Máq.de carros Mult. BUCH',       'other', 10.0000,    'available',      1),
    (20, N'160-D',   N'Máq.BUCH + Máq.Deseng.194',     'other', 10.0000,    'available',      1),
    (20, N'168',     N'Máq.Desengrase Bello',           'other',  1.2020,    'available',      1),
    (20, N'169',     N'Prensa de 200 Tns.Guillem',      'other', 24.0000,    'available',      1),
    (20, N'172',     N'Fresadora Univ.CNC MB50D',       'other',  9.0000,    'available',      1),
    (20, N'177',     N'Vibrador Palsis PB-250',         'other',  0.9015,    'available',      1),
    (20, N'181',     N'Máq.soldar Serra 125 KVA',       'other',  2.0000,    'available',      1),
    (20, N'182',     N'Prensa 80 D.Mont Guillem.',      'other',  5.5000,    'available',      1),
    (20, N'183',     N'Máq.Carros Mults.BIHLER',        'other', 18.0000,    'available',      1),
    (20, N'183B',    N'Bihler+Soldadura',               'other', 24.0000,    'available',      1),
    (20, N'183-D',   N'Máq.BHILER + Máq.Des.194',      'other', 16.8283,    'available',      1),
    (20, N'190',     N'Máq.Soldar Sciaky 35 KVA',       'other',  2.0000,    'available',      1),
    (20, N'190/192', N'MAQU.SOLDAR+AUTOMATISMO',        'other',  5.0000,    'available',      1),
    (20, N'191',     N'Máq.soldar (Valeo)',             'other',  1.2020,    'available',      1),
    (20, N'192',     N'Automatismo Protect.SAPI',       'other',  3.0000,    'available',      1),
    (20, N'193',     N'Fresadora Univ. FEXAC',          'other',  5.0000,    'available',      1),
    (20, N'194',     N'Máq.Desengrase (carros m)',      'other',  1.2020,    'available',      1),
    (20, N'198',     N'Máq.Carros Mults.DICOMA',        'other', 18.0000,    'available',      1),
    (20, N'211',     N'Prensa de 450 Tns.RICHTER',      'other', 10.0000,    'available',      1),
    (20, N'212',     N'Máq.Desengrase (RICHTER)',       'other',  1.2020,    'available',      1),
    (20, N'216',     N'Máquina Arisa 250 Tns.',         'other', 24.0000,    'available',      1),
    (20, N'217',     N'Máquina Abocardar',              'other',  6.0000,    'available',      1),
    (20, N'218',     N'BRUDERER',                       'other', 24.0000,    'available',      1),
    (20, N'219',     N'Maquina Electroeros.AGIE',       'other', 10.0000,    'available',      1),
    (20, N'220',     N'Util Bielas',                    'other',  6.0000,    'available',      1),
    (20, N'221',     N'Máquina Arisa 250 Tns.',         'other', 24.0000,    'available',      1),
    (20, N'222',     N'Util Bielas',                    'other',  6.0000,    'available',      1),
    (20, N'223',     N'TORNO PINACHO C.N.C.',           'other',  5.0000,    'available',      1),
    (20, N'224',     N'Máquina Arisa 250 Tns.',         'other', 24.0000,    'available',      1),
    (20, N'228',     N'Centro Mecanizado',              'other', 10.0000,    'available',      1),
    (20, N'229',     N'Máquina desengrase',             'other', 19.5000,    'available',      1),
    (20, N'233',     N'Maquina Arisa de 160 Tns.',      'other', 24.0000,    'available',      1),
    (20, N'234',     N'Máquina Penetración',            'other',  5.0000,    'available',      1),
    (20, N'236',     N'Electroerosión FANUC',           'other', 10.0000,    'available',      1),
    (20, N'239',     N'Rectificadora GER',              'other',  4.0000,    'available',      1),
    (20, N'240',     N'Máquina desengrase REK',         'other', 24.2500,    'available',      1),
    (20, N'242',     N'Máq VISIÓN BIELAS VIRADAS',      'other',  1.0000,    'available',      1),
    (20, N'244',     N'Servoprensa AIDA',               'other', 50.0000,    'available',      1),
    (20, N'245',     N'Centro de Mecanizado DMG',       'other', 15.0000,    'available',      1),
    (20, N'246',     N'Rectificadora KENT',             'other',  3.0000,    'available',      1),
    (20, N'248',     N'AGIE electroerosión',            'other', 13.0000,    'available',      1),
    (20, N'500',     N'Verificado y Encajado',          'other',  0.0000,    'available',      1),
    (30, N'501',     N'Verificar/entrada (Relem)',      'other',  0.0000,    'available',      1),
    (40, N'563',     N'PRENSA - PAVER FONTIME',         'other',  0.0000,    'decommissioned', 0),
    (20, N'998',     N'Máquina Exterior',               'other',  3.0000,    'available',      1)
) AS v(company_id, asset_code, name, machine_category, machine_rate_eur_hour, status, is_active)
WHERE NOT EXISTS (
    SELECT 1 FROM master.machines m
    WHERE m.company_id = v.company_id AND m.asset_code = v.asset_code
);
GO

DECLARE @inserted INT = @@ROWCOUNT;
PRINT CONCAT('Insertadas: ', @inserted, ' máquinas nuevas.');
PRINT '(Si = 0, los registros ya existían — seed idempotente OK)';
GO

-- ============================================================
-- VERIFICACIÓN
-- ============================================================

PRINT '--- Totales por empresa ---';
SELECT company_id,
       COUNT(*) AS total,
       SUM(CASE WHEN is_active = 0 THEN 1 ELSE 0 END) AS inactivas
FROM master.machines
GROUP BY company_id
ORDER BY company_id;
GO
-- Esperado: 20→93, 30→1, 40→1 (la 563 inactiva)

PRINT '--- Rates con decimales significativos ---';
SELECT asset_code, machine_rate_eur_hour
FROM master.machines
WHERE asset_code IN ('177','183-D','90','168','240','244','90')
ORDER BY asset_code;
GO

PRINT '--- Alfanuméricos y excepciones ---';
SELECT asset_code, name, company_id, status, is_active
FROM master.machines
WHERE asset_code IN ('160-D','183B','183-D','190/192','501','563')
ORDER BY asset_code;
GO

PRINT '=== Seeds master.machines completado ===';
GO
