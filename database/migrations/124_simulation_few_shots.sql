-- Migration 124: Simulation Few-Shots for 32B Model
-- Adds specific simulation scenarios so the 32B can handle "what if" requests intelligently.
-- Date: 2026-03-27

INSERT INTO ai.few_shot_examples (id, category, user_input, ideal_response, context_tags, is_active, created_at) VALUES
(NEWID(), 'sql_query', 'que pasaria si anadimos un turno de noche',
'Para simular un turno de noche necesito los siguientes datos reales de la BD:
1. Capacidad actual por turno (SELECT SUM(estimated_minutes) FROM maintenance.work_order_operations WHERE status=''pending'')
2. Maquinas disponibles (SELECT COUNT(*) FROM master.machines WHERE is_active=1 AND status=''active'')
3. Operarios cualificados disponibles (SELECT COUNT(*) FROM box00_adn.staff WHERE is_active=1)
4. OEE medio actual (SELECT AVG(oee) FROM telemetry.oee_shifts WHERE shift_date >= DATEADD(MONTH,-1,GETDATE()))

Con estos datos puedo calcular:
- Incremento de produccion estimado: +33% (1 turno mas de 3)
- Horas maquina adicionales: X maquinas * 8h = Xh/dia
- Coste adicional: operarios * CHR + energia nocturna (+15%)
- Piezas adicionales estimadas: golpes/hora * 8h * maquinas activas

Quieres que ejecute estas consultas para darte numeros reales?',
'simulacion,turno,noche,capacidad,produccion', 1, SYSUTCDATETIME()),

(NEWID(), 'sql_query', 'simula que recibimos un pedido de 2 millones de piezas',
'Para simular un pedido de 2M piezas necesito consultar:
1. Capacidad actual: SELECT TOP 5 m.name, oe.avg_oee, oe.avg_strokes_per_shift FROM master.machines m JOIN (SELECT machine_id, AVG(oee) as avg_oee, AVG(total_strokes) as avg_strokes_per_shift FROM telemetry.oee_shifts GROUP BY machine_id) oe ON oe.machine_id = m.id ORDER BY oe.avg_strokes_per_shift DESC
2. Troquel disponible: necesito saber que pieza es para buscar el troquel
3. Material necesario: del strip study (ancho * paso * 2M piezas / rendimiento)
4. Stock materia prima actual
5. Calendario laboral: SELECT COUNT(*) as dias_laborables FROM rrhh.calendar_days WHERE is_working_day=1 AND day_date > GETDATE()

Estimacion rapida sin datos especificos:
- A 20 golpes/min = 1200/hora = 9600/turno (2 turnos)
- 2.000.000 / 9.600 = 208 turnos = ~104 dias laborables = ~5 meses
- Material: ~2M * peso_pieza / rendimiento_banda kg

Que pieza seria? Con el troquel especifico puedo dar numeros exactos.',
'simulacion,pedido,capacidad,millones,piezas,produccion', 1, SYSUTCDATETIME()),

(NEWID(), 'sql_query', 'que pasa si se rompe el troquel M-2206',
'Impacto de rotura del troquel M-2206:

1. Estado actual:
SELECT d.die_number, d.status, d.current_strokes, d.max_strokes FROM engineering.dies d WHERE d.die_number LIKE ''%2206%''

2. OFs activas afectadas:
SELECT mo.order_number, mo.quantity, mo.status FROM maintenance.manufacturing_orders mo WHERE mo.die_id = (SELECT id FROM engineering.dies WHERE die_number LIKE ''%2206%'')

3. Recambios disponibles:
SELECT spare_code, status, position_code FROM maintenance.spare_part_inventory WHERE die_number_v64 LIKE ''%2206%'' AND status = ''disponible''

4. Tiempo estimado reparacion: depende del componente roto
- Si es punzon: 1-2 dias (si hay recambio), 5-7 dias (si hay que fabricar)
- Si es matriz: 3-5 dias (si hay recambio), 10-15 dias (si hay que fabricar)

5. Coste parada: horas_parada * coste_hora_prensa

Quieres que consulte los datos reales?',
'simulacion,rotura,troquel,impacto,parada', 1, SYSUTCDATETIME()),

(NEWID(), 'sql_query', 'simula que compramos una prensa nueva de 400 toneladas',
'Para simular la adquisicion de una prensa 400Tn:

1. Parque actual de prensas 400Tn:
SELECT name, press_type, tonnage, status FROM master.machines WHERE machine_category LIKE ''%press%'' AND tonnage BETWEEN 350 AND 450

2. Carga actual de las prensas similares:
SELECT m.name, COUNT(mo.id) as ofs_activas, SUM(mo.quantity) as piezas_pendientes FROM master.machines m LEFT JOIN maintenance.manufacturing_orders mo ON mo.machine_id = m.id AND mo.status IN (''activa'',''planificada'') WHERE m.tonnage BETWEEN 350 AND 450 GROUP BY m.name

3. Troqueles compatibles (por fuerza):
SELECT die_number, required_tonnage FROM engineering.dies WHERE required_tonnage <= 400 AND is_active = 1

Impacto estimado:
- Aumento capacidad: +1 turno * 8h * 20 golpes/min = +9600 piezas/turno
- Inversion: ~200-400K EUR (segun tipo: mecanica, hidraulica, servo)
- ROI: depende de la carga actual. Si las prensas actuales estan >85% OEE, se justifica
- Espacio: necesita ~25m2 + cimentacion

Quieres que calcule el ROI con datos reales de carga?',
'simulacion,compra,prensa,inversion,roi,capacidad', 1, SYSUTCDATETIME());
