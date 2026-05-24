-- Migration 140: Simulation 32B Intelligence
-- Adds 6 new simulation few-shots (complementing 4 from mig 124) + shared memory for 32B simulator.
-- Date: 2026-03-28

-- ══════════════════════════════════════════════════════════════════════════════
-- TASK 1: 6 new simulation few-shots (categories the 124 didn't cover)
-- ══════════════════════════════════════════════════════════════════════════════

INSERT INTO ai.few_shot_examples (id, category, user_input, ideal_response, context_tags, is_active, created_at) VALUES

-- 5. Proveedor TT con retraso
(NEWID(), 'simulation', N'que pasa si el proveedor de tratamiento termico tarda 2 semanas mas',
N'Impacto de retraso TT (+2 semanas):

1. Subcontrataciones pendientes de TT:
SELECT sc.id, sc.subcontract_code, sc.status, sc.planned_return_date, d.die_number
FROM supply.subcontracts sc
JOIN engineering.dies d ON d.id = sc.die_id
WHERE sc.service_type = ''tratamiento_termico'' AND sc.status IN (''sent'',''in_progress'')

2. OFs afectadas (esperando piezas de esos troqueles):
SELECT mo.order_number, mo.quantity, mo.due_date, mo.status
FROM maintenance.manufacturing_orders mo
WHERE mo.die_id IN (SELECT die_id FROM supply.subcontracts WHERE service_type = ''tratamiento_termico'' AND status IN (''sent'',''in_progress''))

3. Proveedores alternativos TT:
SELECT s.name, s.lead_time_days, ss.avg_rating
FROM master.suppliers s
LEFT JOIN supply.supplier_scores ss ON ss.supplier_id = s.id
WHERE s.supplier_type LIKE ''%termico%'' AND s.is_homologated = 1

Calculo impacto:
- Dias adicionales parada: 14
- Coste parada/dia: num_prensas_afectadas * coste_hora_prensa * 16h (2 turnos)
- Entregas retrasadas: todas las OFs con due_date < GETDATE() + 14

Alternativas: redirigir a proveedor homologado alternativo, priorizar troqueles criticos.',
N'simulacion,proveedor,tt,retraso,subcontratacion,impacto', 1, SYSUTCDATETIME()),

-- 6. Subida de precios
(NEWID(), 'simulation', N'si subimos el precio un 10 por ciento perderíamos clientes',
N'Analisis impacto subida precio +10%:

1. Margenes actuales por cliente:
SELECT c.customer_name, COUNT(q.id) as cotizaciones,
       AVG(q.margin_pct) as margen_medio_pct,
       SUM(q.total_amount_eur) as facturacion_total
FROM engineering.customers c
JOIN commercial.quotations q ON q.customer_id = c.id
WHERE q.status IN (''accepted'',''invoiced'') AND q.created_at > DATEADD(YEAR,-1,GETDATE())
GROUP BY c.customer_name ORDER BY facturacion_total DESC

2. Historial de pedidos (fidelidad):
SELECT c.customer_name, COUNT(mo.id) as pedidos_12m, MIN(mo.created_at) as primer_pedido
FROM engineering.customers c
JOIN maintenance.manufacturing_orders mo ON mo.customer_id = c.id
WHERE mo.created_at > DATEADD(YEAR,-1,GETDATE())
GROUP BY c.customer_name

3. Productos con margen bajo (riesgo si suben):
SELECT p.product_code, p.product_name, AVG(q.margin_pct) as margen_medio
FROM engineering.products p
JOIN commercial.quotation_lines ql ON ql.product_id = p.id
JOIN commercial.quotations q ON q.id = ql.quotation_id
GROUP BY p.product_code, p.product_name HAVING AVG(q.margin_pct) < 15

Impacto estimado:
- Mejora margen: +10% sobre facturacion anual
- Riesgo: clientes con margen ya alto (>25%) probablemente acepten
- Peligro: clientes con margen <10% podrian buscar alternativas
- Recomendacion: subida escalonada (5% ahora, 5% en 6 meses) o selectiva por producto',
N'simulacion,precio,clientes,margen,riesgo,comercial', 1, SYSUTCDATETIME()),

-- 7. Contratar 5 operarios mas
(NEWID(), 'simulation', N'que pasaria si contratamos 5 operarios mas',
N'Simulacion contratacion +5 operarios:

1. Plantilla actual y cobertura:
SELECT COUNT(*) as total_operarios,
       SUM(CASE WHEN is_active=1 THEN 1 ELSE 0 END) as activos
FROM box00_adn.staff WHERE job_title LIKE ''%operari%'' OR job_title LIKE ''%prens%''

2. Asignaciones multi-maquina actuales:
SELECT s.first_name + '' '' + s.last_name as operario, COUNT(oma.id) as maquinas_asignadas
FROM box00_adn.staff s
JOIN production.operator_machine_assignments oma ON oma.operator_id = s.id AND oma.is_active = 1
GROUP BY s.first_name, s.last_name HAVING COUNT(oma.id) > 1

3. Maquinas sin operario asignado:
SELECT m.name, m.machine_category FROM master.machines m
WHERE m.is_active = 1 AND m.status = ''active''
AND m.id NOT IN (SELECT machine_id FROM production.operator_machine_assignments WHERE is_active = 1)

4. CHR actual (coste hora real):
SELECT AVG(chr_eur_hour) as chr_medio FROM rrhh.chr_snapshots WHERE snapshot_date > DATEADD(MONTH,-3,GETDATE())

Calculo:
- Coste anual: 5 * CHR_medio * 1760h (220 dias * 8h) + SS (~30%)
- Capacidad ganada: 5 operarios * 8h * 2 turnos = 80h-operario/dia
- Reduccion multi-maquina: operarios con >2 maquinas podrian tener 1-2
- ROI: si desbloquean maquinas paradas, recuperacion en 3-6 meses',
N'simulacion,operarios,contratacion,capacidad,coste,rrhh', 1, SYSUTCDATETIME()),

-- 8. OEE sube al 85%
(NEWID(), 'simulation', N'si el OEE sube del 77 al 85 cuantas piezas mas producimos',
N'Simulacion mejora OEE 77% -> 85%:

1. OEE actual por maquina (ultimo mes):
SELECT m.name, AVG(os.oee_pct) as oee_actual, SUM(os.good_parts) as piezas_buenas_mes,
       SUM(os.total_strokes) as golpes_totales
FROM telemetry.oee_shifts os
JOIN master.machines m ON m.id = os.machine_id
WHERE os.shift_date > DATEADD(MONTH,-1,GETDATE())
GROUP BY m.name ORDER BY oee_actual

2. Produccion total mensual actual:
SELECT SUM(good_parts) as piezas_buenas_mes, SUM(total_strokes) as golpes_mes,
       SUM(reject_parts) as rechazos_mes
FROM telemetry.oee_shifts WHERE shift_date > DATEADD(MONTH,-1,GETDATE())

3. Calculo incremento:
- Factor mejora: 85/77 = 1.104 (+10.4%)
- Piezas adicionales/mes: piezas_buenas_mes * 0.104
- Menos rechazos: la mejora en Quality reduce scrap
- Ingreso adicional: piezas_extra * precio_medio_pieza

4. Como conseguirlo (segun Kaizen PGO):
- Reducir micro-paradas (Availability): SMED, mantenimiento preventivo
- Reducir rechazos (Quality): SPC, control dimensional CMM
- Aumentar velocidad (Performance): optimizar golpes/min por troquel',
N'simulacion,oee,mejora,produccion,kaizen,calidad', 1, SYSUTCDATETIME()),

-- 9. Material sube 15%
(NEWID(), 'simulation', N'que impacto tiene si el material sube un 15 por ciento',
N'Impacto subida material +15%:

1. Costes actuales de material por producto:
SELECT p.product_code, rm.material_name, rm.cost_per_kg_eur,
       rm.cost_per_kg_eur * 1.15 as nuevo_coste_kg,
       rm.cost_per_kg_eur * 0.15 as incremento_kg
FROM engineering.raw_materials rm
JOIN engineering.products p ON p.primary_material_id = rm.id
WHERE rm.is_active = 1 ORDER BY rm.cost_per_kg_eur DESC

2. Margen actual por producto:
SELECT p.product_code, p.product_name, q.margin_pct
FROM engineering.products p
JOIN commercial.quotation_lines ql ON ql.product_id = p.id
JOIN commercial.quotations q ON q.id = ql.quotation_id
WHERE q.status = ''accepted'' AND q.created_at > DATEADD(MONTH,-6,GETDATE())

3. Productos que serian NO rentables:
Aquellos con margen < 15% perderian la rentabilidad si el material sube 15%

Calculo:
- Incremento coste anual: consumo_kg_anual * coste_kg * 0.15
- Productos en riesgo: los que tienen margen < 15%
- Opciones: renegociar precios, buscar material alternativo, optimizar rendimiento banda (strip study)',
N'simulacion,material,coste,margen,precio,supply', 1, SYSUTCDATETIME()),

-- 10. Automatizar control dimensional CMM
(NEWID(), 'simulation', N'si automatizamos el control dimensional con CMM cuanto ahorramos',
N'Simulacion automatizacion CMM (Mitutoyo Crysta-Apex V + MeasurLink):

1. Tiempo actual de inspeccion manual:
SELECT COUNT(*) as inspecciones_mes,
       AVG(DATEDIFF(MINUTE, started_at, completed_at)) as minutos_medio_inspeccion
FROM quality.inspection_records
WHERE created_at > DATEADD(MONTH,-1,GETDATE()) AND inspection_type = ''dimensional''

2. Operarios dedicados a inspeccion:
SELECT s.first_name + '' '' + s.last_name, COUNT(ir.id) as inspecciones
FROM quality.inspection_records ir
JOIN box00_adn.staff s ON s.id = ir.inspector_id
WHERE ir.created_at > DATEADD(MONTH,-1,GETDATE())
GROUP BY s.first_name, s.last_name

3. CHR inspectores:
SELECT AVG(chr_eur_hour) as chr_medio FROM rrhh.chr_snapshots cs
JOIN box00_adn.staff s ON s.id = cs.staff_id
WHERE s.job_title LIKE ''%calidad%'' OR s.job_title LIKE ''%inspector%''

Calculo:
- Tiempo ahorrado/mes: inspecciones_mes * (tiempo_manual - tiempo_CMM_auto)
- CMM auto: ~2min por pieza vs ~15min manual = ahorro 87%
- Ahorro EUR/mes: horas_ahorradas * CHR_medio
- Inversion CMM: ~80-120K EUR + MeasurLink ~15K EUR
- ROI: inversion / ahorro_mensual meses
- Beneficio extra: trazabilidad 100%, datos SPC automaticos, 0 errores humanos',
N'simulacion,cmm,automatizacion,calidad,inspeccion,ahorro', 1, SYSUTCDATETIME());


-- ══════════════════════════════════════════════════════════════════════════════
-- TASK 3: Shared memory for 32B simulator rules
-- ══════════════════════════════════════════════════════════════════════════════

INSERT INTO ai.user_memory (id, staff_id, memory_type, context_key, context_value, confidence, usage_count, last_used_at, created_at) VALUES
(NEWID(), NULL, 'shared', N'simulacion_reglas_32b',
N'REGLAS SIMULACION 32B:
1) NUNCA inventar datos — usar SOLO datos reales de la BD PaverBD.
2) Si falta un dato critico, PREGUNTAR al usuario antes de asumir.
3) Calcular siempre con numeros reales: OEE (telemetry.oee_shifts), golpes (total_strokes), coste hora (rrhh.chr_snapshots), stock (maintenance.spare_part_inventory).
4) Considerar restricciones: calendario laboral (rrhh.calendar_days), capacidad maquinas (master.machines), lead times proveedores (master.suppliers.lead_time_days), turnos (2 turnos x 8h default).
5) Proponer SIEMPRE alternativas si el escenario tiene riesgos.
6) Los 45 expertos del Grupo Paver deben intervenir en simulaciones complejas (multi-departamento).
7) Resultado SIEMPRE con tabla de impacto: produccion, coste EUR, plazo dias, personal, calidad.
8) Filosofia PGO: Pasion por el detalle, Grupo (impacto transversal), Obsesion por la excelencia.
9) Fuentes de datos clave: telemetry.oee_shifts (OEE), telemetry.daily_summaries (produccion diaria), master.machines (parque maquinas), engineering.dies (troqueles), maintenance.manufacturing_orders (OFs), rrhh.chr_snapshots (CHR), engineering.customers (clientes), commercial.quotations (cotizaciones).
10) Si la simulacion afecta a mas de 2 departamentos, recomendar reunion de Cupula.',
1.0, 1, SYSUTCDATETIME(), SYSUTCDATETIME());

PRINT 'Migration 140: 6 simulation few-shots + shared memory for 32B simulator inserted OK';
