"""
NL2SQL Service - Natural Language to SQL for PaverBD
Generates safe READ-ONLY SQL from user questions, validates and executes them.
"""
import re
import time
import logging
from datetime import datetime
from typing import Any, Dict, List, Optional, Tuple

logger = logging.getLogger(__name__)

# Maximum query execution time in seconds
SQL_TIMEOUT_SECONDS = 5

# Only SELECT statements are allowed
FORBIDDEN_SQL_PATTERNS = [
    r'\bDROP\b', r'\bDELETE\b', r'\bUPDATE\b', r'\bINSERT\b',
    r'\bALTER\b', r'\bCREATE\b', r'\bTRUNCATE\b', r'\bEXEC\b',
    r'\bMERGE\b', r'\bGRANT\b', r'\bREVOKE\b', r'\bDENY\b',
    r'\bxp_cmdshell\b', r'\bsp_configure\b', r'\bOPENROWSET\b',
    r'\bBULK\s+INSERT\b', r'\bSHUTDOWN\b', r'\bBACKUP\b',
    r'\bRESTORE\b', r'\bDBCC\b',
]

# Schema summary cache
_schema_summary_cache: Optional[str] = None
_schema_summary_timestamp: float = 0
_SCHEMA_CACHE_TTL = 300  # 5 minutes


TUTORIAL_KEYWORDS = [
    'quiero aprender', 'enseñame', 'ensenname', 'tutorial', 'como funciona',
    'explicame la bd', 'que modulos', 'ciclo de vida', 'que es un him',
    'que es una ot', 'que es smart-coding', 'que es nexus', 'que es cupula',
    'que es pgo', 'que es smed', 'que es oee', 'que es iluo',
    'como funciona el sistema', 'ayuda sobre',
]

TUTORIALS = {
    'overview': {
        'title': 'Vision General de PaverBD',
        'icon': 'database',
        'sections': [
            {'heading': 'Que es PaverBD', 'content': 'Sistema integral del Grupo Paver para gestion de matriceria de estampacion en frio. 28 schemas, 400+ tablas, 1100+ endpoints.'},
            {'heading': 'Empresas', 'content': 'Grupo Paver (holding), Paver (principal), Relem y Fontime (produccion+calidad).'},
            {'heading': 'Modulos principales', 'content': 'Ingenieria (troqueles, componentes), Mantenimiento (OTs, OFs, HIMs), Produccion (OEE, SMED), Calidad (SPC, FMEA, 8D), RRHH (ILUO, fatiga), Logistica, Compras, Finanzas, ESG.'},
            {'heading': 'Filosofia PGO', 'content': 'Pasion, Grandeza, Obsesion. 3 Pilares: Control Financiero, Felicidad Cliente, Felicidad Trabajador.'},
        ],
    },
    'die_lifecycle': {
        'title': 'Ciclo de Vida del Troquel',
        'icon': 'cog',
        'sections': [
            {'heading': '1. Diseno', 'content': 'CAD/CAM en VISI Hexagon. Planos, BOM, Smart-Coding de componentes.'},
            {'heading': '2. Fabricacion', 'content': 'OFs con fases: fresado CNC, torneado, EDM (hilo+penetracion), rectificado, ajuste fino.'},
            {'heading': '3. Puesta a punto', 'content': 'Tryout en prensa. Ajuste fino. Validacion pieza OK. Aprobacion PPAP si automotive.'},
            {'heading': '4. Produccion', 'content': 'Golpes en prensa. OEE automatico. Quality flags si anomalia. Smart-Coding trazabilidad.'},
            {'heading': '5. Mantenimiento', 'content': 'Preventivo (por golpes/tiempo), Correctivo (HIM), Predictivo (telemetria). Afilados programados.'},
            {'heading': '6. Fin de vida', 'content': 'Cuando reparacion no es viable. Status: retired -> scrapped. Historial preservado 50 anos.'},
        ],
    },
    'him': {
        'title': 'Control de Intervenciones (HIM)',
        'icon': 'alert-triangle',
        'sections': [
            {'heading': 'Que es un HIM', 'content': 'Registro de incidencia sobre un troquel: rotura, desgaste, desajuste, anomalia calidad.'},
            {'heading': 'Flujo', 'content': 'Deteccion -> Apertura HIM (severidad 1-5, tipo) -> Si sev>=3: genera OT automatica -> Asignacion matricero -> Ejecucion -> Resolucion -> Cierre.'},
            {'heading': 'Tabla', 'content': 'maintenance.him_interventions: him_number, die_id, incident_type, severity, status (open/in_progress/closed).'},
            {'heading': 'Impacto', 'content': 'Cada HIM alimenta el historial del troquel y afecta su puntuacion de salud y prediccion de mantenimiento.'},
        ],
    },
    'smart_coding': {
        'title': 'Smart-Coding V6.4',
        'icon': 'barcode',
        'sections': [
            {'heading': 'Formato', 'content': 'POSICION(4díg)-REVISION(2díg)-TROQUEL(4díg)-LOTE(2díg). Ej: 3100-02-2050-01 = punzón corte, 2ª rectificación, troquel M-2050, lote 01.'},
            {'heading': 'Posiciones', 'content': '3100=punzon corte, 3200=punzon embuticion, 1110=postizo corte, S001=pisador, G001=guia, M001=muelle, B001/B002=bases.'},
            {'heading': 'Revision', 'content': '00=original, 01-99=rectificados sucesivos. Cada rectificado reduce current_length_mm.'},
            {'heading': 'Trazabilidad', 'content': 'Barcode fisico -> component_instances.barcode_id -> historial golpes, rectificados, costes.'},
        ],
    },
    'gmao': {
        'title': 'GMAO - Gestion de Mantenimiento',
        'icon': 'wrench',
        'sections': [
            {'heading': 'Que es el GMAO', 'content': 'Sistema de Gestion de Mantenimiento Asistido por Ordenador. Gestiona OTs (Ordenes de Trabajo) preventivas, correctivas y predictivas para todas las maquinas de planta.'},
            {'heading': 'Como acceder', 'content': 'Menu lateral > Dashboard GMAO. Veras: OTs pendientes, urgentes, programadas, y estadisticas de mantenimiento.'},
            {'heading': 'Crear una OT', 'content': '1) Click "+ Nueva OT" 2) Selecciona maquina 3) Tipo (preventivo/correctivo/predictivo) 4) Prioridad (urgente/alta/normal/baja) 5) Describe el problema 6) Asigna tecnico 7) Guarda.'},
            {'heading': 'Flujo de una OT', 'content': 'Borrador -> Abierta -> En progreso (tecnico trabaja) -> Completada. Si es urgente aparece en rojo en el dashboard.'},
            {'heading': 'Mantenimiento preventivo', 'content': 'Checklists programados por maquina y horas/golpes. El sistema genera OTs automaticas cuando vence el plazo.'},
            {'heading': 'Quality Flags', 'content': 'Alertas de calidad que se generan automaticamente: cost_overrun, fatigue_warning, die_wear_critical. Van ligadas a OTs.'},
            {'heading': 'Tablas BD', 'content': 'maintenance.work_orders, maintenance.quality_flags, maintenance.checklists, maintenance.him_interventions.'},
        ],
    },
    'produccion': {
        'title': 'Modulo de Produccion',
        'icon': 'factory',
        'sections': [
            {'heading': 'Que es', 'content': 'Gestiona las Ordenes de Fabricacion (OFs) desde la planificacion hasta el embalaje. Cada OF tiene fases que los operarios fichan en el Kiosk.'},
            {'heading': 'Como acceder', 'content': 'Menu lateral > Ordenes Produccion o Produccion. Veras lista de OFs con estado, producto, fechas.'},
            {'heading': 'Fases de fabricacion', 'content': 'Corte, Estampacion, Acabado, Control, Embalaje. Cada fase se ficha con el Kiosk 3 Botones (Verde=empezar, Rojo=parar, Azul=cambiar).'},
            {'heading': 'OEE', 'content': 'Overall Equipment Effectiveness. Se calcula automaticamente por maquina y turno. Objetivo >75%. Menu > OEE para ver graficos.'},
            {'heading': 'Tablas BD', 'content': 'production.manufacturing_orders, production.phases, production.phase_time_logs, telemetry.oee_shifts.'},
        ],
    },
    'calidad': {
        'title': 'Modulo de Calidad',
        'icon': 'check-circle',
        'sections': [
            {'heading': 'Que es', 'content': 'Controla la calidad de piezas, troqueles y procesos. Incluye NCR, AMFE, SPC, 8D y homologacion.'},
            {'heading': 'NCR', 'content': 'No Conformidades. Registro de defectos encontrados en piezas o procesos. Menu > Calidad > NCR.'},
            {'heading': 'AMFE/FMEA', 'content': 'Analisis de Modos de Fallo. Evalua riesgos potenciales y define acciones preventivas. Menu > Calidad > AMFE.'},
            {'heading': 'SPC', 'content': 'Control Estadistico de Procesos. Graficos de control para monitorizar estabilidad de produccion.'},
            {'heading': 'Tablas BD', 'content': 'quality.spc_charts, quality.fmea_analyses, quality.eight_d_reports, quality.die_quality_incidents.'},
        ],
    },
    'ot_flow': {
        'title': 'Flujo de Ordenes de Trabajo (OT)',
        'icon': 'clipboard',
        'sections': [
            {'heading': 'Creacion', 'content': 'Manual (director) o automatica (HIM sev>=3, mantenimiento preventivo vencido, telemetria).'},
            {'heading': 'Tipos', 'content': 'Preventive (programada), Corrective (incidencia), Predictive (datos OEE/sensores).'},
            {'heading': 'Flujo estados', 'content': 'draft -> open -> in_progress -> completed. Cada OT genera OFs con fases de mecanizado.'},
            {'heading': 'Costes', 'content': 'labor_cost (CHR 47.54 EUR/h x horas) + machine_cost + subcontract_cost = total_cost_eur.'},
            {'heading': 'Tablas', 'content': 'work_orders -> manufacturing_orders -> of_components -> of_component_phases -> phase_time_logs.'},
        ],
    },
    'strip_analysis': {
        'title': 'Calculo Fuerzas Estampacion',
        'icon': 'zap',
        'sections': [
            {'heading': 'Fuerza de corte', 'content': 'F = L * e * Rc (L=perimetro mm, e=espesor mm, Rc=resistencia cizalladura MPa).'},
            {'heading': 'Fuerza embuticion', 'content': 'F = pi * D * e * Rm * k (D=diametro, Rm=resistencia traccion, k=coeficiente ratio).'},
            {'heading': 'Extraccion (stripping)', 'content': 'F_strip = 2-8% de F_corte segun material y lubricacion.'},
            {'heading': 'Seleccion prensa', 'content': 'F_prensa >= F_total * 1.2 (factor seguridad 20%). Dato en master.machines.max_press_force_tons.'},
        ],
    },
    'nexus_cupula': {
        'title': 'Nexus Box + Cupula Cuantica',
        'icon': 'network',
        'sections': [
            {'heading': 'Nexus Box', 'content': '15 cajas departamentales. Agrupan objetos (maquinas, troqueles, staff). Event Bus asincrono con 22 channels y 7 reglas escalation.'},
            {'heading': 'Cupula Cuantica', 'content': 'Gobierno central. 15 scopes (1 global + 3 estrategicos + 11 operativos). Niveles L1-L5.'},
            {'heading': 'Simulacion', 'content': 'fn_is_simulation_active() permite probar cambios sin afectar produccion real.'},
            {'heading': 'Survival Journal', 'content': 'Registro append-only de eventos criticos del sistema. Inmutable.'},
        ],
    },
    'pgo': {
        'title': 'PGO: Pasion, Grandeza, Obsesion',
        'icon': 'heart',
        'sections': [
            {'heading': 'Filosofia', 'content': 'Cada accion beneficia al companero. Pensamiento generacional (50 anos).'},
            {'heading': '3 Pilares', 'content': '1) Control Financiero (rentabilidad sostenible), 2) Felicidad del Cliente (calidad percibida), 3) Felicidad del Trabajador (ambiente, crecimiento).'},
            {'heading': '45 Obsesiones', 'content': 'Una por cada experto del Consejo Paver. Filtro para cada decision.'},
            {'heading': 'Mecanismos', 'content': 'Reconocimientos peer-to-peer, Kaizen proposals, Knowledge Shares, 9 badges automaticos.'},
        ],
    },
    'smed': {
        'title': 'SMED (Cambio Rapido Troquel)',
        'icon': 'timer',
        'sections': [
            {'heading': 'Concepto', 'content': 'Single Minute Exchange of Die. Reducir tiempo cambio troquel en prensa a menos de 10 min.'},
            {'heading': 'Tareas internas', 'content': 'Solo con prensa parada: montar troquel, ajustar, verificar primera pieza.'},
            {'heading': 'Tareas externas', 'content': 'Con prensa en marcha: preparar herramientas, pre-calentar, verificar stock componentes.'},
            {'heading': 'Datos', 'content': '2700 tareas SMED registradas, 180 changeovers historicos. Tabla: production.smed_changeovers.'},
        ],
    },
    'datos_maestros': {
        'title': 'Datos Maestros',
        'icon': 'database',
        'sections': [
            {'heading': 'Materiales', 'content': 'master.materials: aceros, aleaciones con propiedades mecanicas (Rm, Rc, elongacion).'},
            {'heading': 'Maquinas', 'content': '95 unidades en 18 categorias. Specs por categoria (174 campos). 65 fabricantes.'},
            {'heading': 'Fases fabricacion', 'content': 'master.manufacturing_phase_types: fresado, torneado, rectificado, EDM, ajuste, subcontratacion.'},
            {'heading': 'MTM', 'content': '54 tiempos estandar cientificos por fase x complejidad (simple/medio/complejo).'},
            {'heading': 'Proveedores', 'content': '27 proveedores evaluados con servicios y clasificacion Kraljic.'},
        ],
    },
}

CHART_KEYWORDS = [
    'grafico', 'grafica', 'grafic', 'chart', 'graph',
    'diagrama', 'visualiza', 'dibuja', 'pinta', 'plotea',
    'grafico de barras', 'grafico de lineas', 'grafico circular',
    'tarta', 'pie chart', 'radar', 'treemap', 'embudo', 'funnel',
    'evolucion de', 'tendencia de', 'comparativa de',
    'distribucion de', 'desglose de',
    'muestrame un grafico', 'hazme un grafico', 'genera un grafico',
    'representacion grafica', 'visual',
]

SCHEMA_KEYWORDS = [
    'que tablas', 'diagrama', 'relaciones', 'como se conecta', 'fk de',
    'que campos', 'estructura de', 'schema de', 'columnas de', 'foreign key',
    'que tiene la tabla', 'describe la tabla', 'campos de',
]


def _match_tutorial(question: str) -> Optional[str]:
    """Match question to a tutorial topic. Returns tutorial key or None."""
    q = question.lower()
    mappings = [
        (['gmao', 'gamo', 'mantenimiento', 'maintenance'], 'gmao'),
        (['produccion', 'fabricacion', 'of ', 'ofs ', 'kiosk', 'oee'], 'produccion'),
        (['calidad', 'quality', 'ncr', 'amfe', 'fmea', 'spc', '8d'], 'calidad'),
        (['ciclo de vida', 'lifecycle', 'fases troquel'], 'die_lifecycle'),
        (['him', 'intervencion', 'incidencia troquel'], 'him'),
        (['smart-coding', 'smart coding', 'codificacion', 'barcode', 'posicion componente'], 'smart_coding'),
        (['orden de trabajo', 'flujo ot', 'ot ', 'ots '], 'ot_flow'),
        (['fuerza', 'estampacion', 'corte', 'embuticion', 'stripping', 'calculo fuerza'], 'strip_analysis'),
        (['nexus', 'cupula', 'event bus', 'governance', 'simulacion'], 'nexus_cupula'),
        (['pgo', 'pasion grandeza', 'obsesion', 'filosofia paver'], 'pgo'),
        (['smed', 'cambio rapido', 'changeover'], 'smed'),
        (['datos maestros', 'master data', 'materiales', 'recubrimientos'], 'datos_maestros'),
        (['troquel', 'troqueles', 'die ', 'dies '], 'die_lifecycle'),
        (['maquina', 'prensa', 'maquinaria'], 'produccion'),
        (['iluo', 'rrhh', 'cualificacion', 'operario'], 'overview'),
        (['modulos', 'vision general', 'overview', 'que es paverbd', 'explicame la bd', 'que modulos'], 'overview'),
    ]
    for keywords, key in mappings:
        for kw in keywords:
            if kw in q:
                return key
    return 'overview'  # Default


class NL2SQLService:
    """Converts natural language questions to SQL, executes safely, returns results."""

    # Spanish/Catalan term mappings to SQL entities
    TERM_MAP = {
        # ── Engineering / Troquelería ──
        'troquel': 'engineering.dies', 'troqueles': 'engineering.dies',
        'troquel activo': "engineering.dies WHERE status='active'",
        'die': 'engineering.dies', 'dies': 'engineering.dies',
        'matriz': 'engineering.dies', 'matrices': 'engineering.dies',
        'troquels': 'engineering.dies',  # Catalan
        'troquel retirado': "engineering.dies WHERE status='retired'",
        'troquel en mantenimiento': "engineering.dies WHERE status='maintenance'",
        'bom troquel': 'engineering.die_bom',
        'revision troquel': 'engineering.die_revisions',
        'modificacion troquel': 'engineering.die_modifications',
        'tarea modificacion': 'engineering.die_modification_tasks',
        'mejora troquel': 'engineering.die_improvement_actions',
        'desgaste troquel': 'engineering.die_wear_counters',
        'desgaste': 'engineering.die_wear_counters',
        'contador desgaste': 'engineering.die_wear_counters',
        'contadores': 'engineering.die_wear_counters',
        'vida util troquel': 'engineering.toollife_stats',
        'toollife': 'engineering.toollife_stats',
        'mtbf': 'engineering.toollife_stats',
        'tolerancia': 'engineering.tolerance_feedback',
        'feedback tolerancia': 'engineering.tolerance_feedback',
        'analisis pieza': 'engineering.part_analysis',
        'banda': 'engineering.strip_designs', 'strip': 'engineering.strip_designs',
        'diseno banda': 'engineering.strip_designs',
        'estudio factibilidad': 'engineering.feasibility_studies',
        'factibilidad': 'engineering.feasibility_studies',
        'revision diseno': 'engineering.design_reviews',
        'simulacion resultado': 'engineering.simulation_results',
        'simulacion': 'engineering.simulation_results',
        'estacion troquel': 'engineering.die_station_operations',
        'parametro proceso': 'engineering.process_parameters',
        'tryout': 'engineering.tryout_sessions',
        'prueba troquel': 'engineering.tryout_sessions',
        'ajuste tryout': 'engineering.tryout_adjustments',
        'medicion tryout': 'engineering.tryout_measurements',
        'tipo proceso': 'engineering.process_types',
        'linea prensa': 'engineering.press_lines',
        'orden cambio': 'engineering.change_orders',
        'cambio ingenieria': 'engineering.change_orders',
        # Components
        'punzon': "engineering.die_components WHERE component_category='punch'",
        'punzones': "engineering.die_components WHERE component_category='punch'",
        'componente': 'engineering.die_components', 'componentes': 'engineering.die_components',
        'muelle': "engineering.die_components WHERE component_category='spring'",
        'muelles': "engineering.die_components WHERE component_category='spring'",
        'guia': "engineering.die_components WHERE component_category='guide'",
        'guias': "engineering.die_components WHERE component_category='guide'",
        'componente normalizado': 'master.normalized_components',
        'normalizado': 'master.normalized_components',
        'proveedor componente': 'master.component_suppliers',
        'precio componente': 'master.component_price_history',
        'historial precio': 'master.component_price_history',
        'plantilla fase': 'engineering.component_phase_templates',
        'plantilla fabricacion': 'engineering.manufacturing_templates',
        'plantilla': 'engineering.manufacturing_templates',
        'fase plantilla': 'engineering.manufacturing_template_phases',
        # Instances
        'instancia': 'engineering.component_instances', 'instancias': 'engineering.component_instances',
        'pieza fisica': 'engineering.component_instances',
        'barcode': 'engineering.component_instances',
        'codigo barras': 'engineering.component_instances',
        # Geometry & CAM
        'geometria': 'engineering.geometry_analysis',
        'analisis geometria': 'engineering.geometry_analysis',
        'feature': 'engineering.detected_features',
        'feature detectada': 'engineering.detected_features',
        'regla feature': 'engineering.feature_rules',
        'aprendizaje feature': 'engineering.feature_learning_log',
        'cam': 'engineering.cam_executions',
        'programa cam': 'engineering.cam_executions',
        'plantilla cam': 'engineering.cam_templates',
        'visi': 'engineering.visi_sync_log',
        'sync visi': 'engineering.visi_sync_log',
        'color visi': 'engineering.visi_color_standards',
        # Materials Engineering
        'material estampacion': 'engineering.stamping_material_library',
        'libreria materiales': 'engineering.stamping_material_library',
        'norma material': 'engineering.material_norms',
        'certificado material': 'engineering.material_certificates',
        'lote materia prima': 'engineering.raw_material_lots',
        # Products & Customers
        'producto': 'engineering.products', 'productos': 'engineering.products',
        'version producto': 'engineering.product_versions',
        'cliente': 'engineering.customers', 'clientes': 'engineering.customers',
        'historial cliente': 'engineering.customer_product_history',
        'material prima producto': 'engineering.raw_materials',
        'materia prima producto': 'engineering.raw_materials',
        'embalaje': 'engineering.packaging_specs',
        'packaging': 'engineering.packaging_specs',
        'mapa troquel producto': 'engineering.die_production_map',
        'proyecto externo': 'engineering.external_projects',
        'hito proyecto': 'engineering.external_project_milestones',
        'coste proyecto externo': 'engineering.external_project_costs',
        'documento proyecto': 'engineering.external_project_documents',

        # ── Work Orders / Maintenance ──
        'orden de trabajo': 'maintenance.work_orders', 'ordenes de trabajo': 'maintenance.work_orders',
        'ot': 'maintenance.work_orders', 'ots': 'maintenance.work_orders',
        'ot abierta': "maintenance.work_orders WHERE status='open'",
        'ot pendiente': "maintenance.work_orders WHERE status IN ('draft','open')",
        'ot critica': "maintenance.work_orders WHERE priority='critical'",
        'operacion ot': 'maintenance.work_order_operations',
        'staff operacion': 'maintenance.work_order_operation_staff',
        'regla escalamiento': 'maintenance.wo_escalation_rules',
        # Manufacturing orders
        'orden de fabricacion': 'maintenance.manufacturing_orders',
        'ordenes de fabricacion': 'maintenance.manufacturing_orders',
        'of': 'maintenance.manufacturing_orders', 'ofs': 'maintenance.manufacturing_orders',
        'componente of': 'maintenance.of_components',
        'fase': 'maintenance.of_component_phases', 'fases': 'maintenance.of_component_phases',
        'fase of': 'maintenance.of_component_phases',
        'tiempo fase': 'maintenance.phase_time_logs',
        'sesion tiempo': 'maintenance.of_time_sessions',
        'consumible fase': 'maintenance.phase_consumables',
        'incidente of': 'maintenance.of_incidents',
        'trazabilidad material': 'maintenance.material_traceability',
        'cnc': 'maintenance.cnc_programs', 'programa cnc': 'maintenance.cnc_programs',
        'subcontratacion': 'maintenance.subcontract_orders',
        'subcontrata': 'maintenance.subcontract_orders',
        'tracking subcontrata': 'maintenance.subcontract_tracking',
        'afilado': 'maintenance.sharpening_records',
        'afilados': 'maintenance.sharpening_records',
        'rectificado': 'maintenance.sharpening_records',
        # HIMs
        'him': 'maintenance.him_interventions', 'hims': 'maintenance.him_interventions',
        'intervencion': 'maintenance.him_interventions',
        'intervenciones': 'maintenance.him_interventions',
        'tarea him': 'maintenance.him_tasks',
        'aprobacion him': 'maintenance.him_approvals',
        'verificacion him': 'maintenance.him_verifications',
        'version documento him': 'maintenance.him_document_versions',
        # Predictive & Calibration
        'alerta predictiva': 'maintenance.predictive_alerts',
        'calibracion': 'maintenance.machine_calibrations',
        'instrumento calibracion': 'maintenance.calibration_instruments',
        'mantenimiento maquina': 'maintenance.machine_maintenance_log',
        'log mantenimiento': 'maintenance.machine_maintenance_log',
        'rca': 'maintenance.incident_rca_analysis',
        'analisis causa raiz': 'maintenance.incident_rca_analysis',
        'nodo rca': 'maintenance.incident_rca_nodes',
        # Checklists
        'checklist': 'maintenance.checklist_templates',
        'plantilla checklist': 'maintenance.checklist_templates',
        'item checklist': 'maintenance.checklist_template_items',
        'ejecucion checklist': 'maintenance.checklist_executions',
        'respuesta checklist': 'maintenance.checklist_responses',
        'checklist troquel': 'maintenance.die_checklist_items',
        # Documents
        'documento mantenimiento': 'maintenance.documents',
        'plantilla documento': 'maintenance.document_templates',
        # Stock
        'stock': 'maintenance.stock_levels',
        'inventario': 'maintenance.stock_levels',
        'movimiento stock': 'maintenance.stock_movements',
        'quality flag': 'maintenance.quality_flags',
        'quality flags': 'maintenance.quality_flags',
        'audit ledger': 'maintenance.audit_ledger',
        'celda trabajo': 'maintenance.work_cells',
        'asignacion celda': 'maintenance.cell_assignments',
        'codigo emergencia': 'maintenance.emergency_codes',
        'cola tareas': 'maintenance.task_queue',
        'signal mes': 'maintenance.mes_signals',

        # ── Machines ──
        'maquina': 'master.machines', 'maquinas': 'master.machines',
        'machine': 'master.machines', 'machines': 'master.machines',
        'prensa': "master.machines WHERE machine_category='press'",
        'prensas': "master.machines WHERE machine_category='press'",
        'rectificadora': "master.machines WHERE machine_category='grinder'",
        'fresa': "master.machines WHERE machine_category='cnc_mill'",
        'fresadora': "master.machines WHERE machine_category='cnc_mill'",
        'torno': "master.machines WHERE machine_category='cnc_lathe'",
        'edm': "master.machines WHERE machine_category LIKE '%edm%'",
        'edm hilo': "master.machines WHERE machine_category='wire_edm'",
        'edm penetracion': "master.machines WHERE machine_category='sinker_edm'",
        'sierra': "master.machines WHERE machine_category='saw'",
        'puente grua': "master.machines WHERE machine_category='crane'",
        'horno': "master.machines WHERE machine_category='heat_treatment'",
        'coste maquina': 'master.machine_cost_breakdown',
        'desglose coste maquina': 'master.machine_cost_breakdown',
        'asignacion fase maquina': 'master.machine_phase_assignments',
        'campo maquina': 'master.machine_category_fields',
        'spec maquina': 'master.machine_field_values',
        'specs maquina': 'master.machine_field_values',
        'oee maquina': 'maintenance.machine_oee_snapshots',
        'ajuste prensa': 'master.press_adjustments',
        'ajuste matricero': 'master.press_adjustments',
        'setup ideal': 'master.press_setup_profiles',
        'receta prensa': 'master.press_setup_profiles',
        'perfil setup': 'master.press_setup_profiles',

        # ── Staff / RRHH ──
        'empleado': 'box00_adn.staff', 'empleados': 'box00_adn.staff',
        'operario': 'box00_adn.staff', 'operarios': 'box00_adn.staff',
        'personal': 'box00_adn.staff', 'staff': 'box00_adn.staff',
        'biometria': 'box00_adn.staff_biometrics',
        'perfil medico': 'box00_adn.staff_medical_profile',
        'fatiga': 'rrhh.fatigue_records',
        'ifc': 'rrhh.fatigue_records',
        'fatiga operario': 'rrhh.fatigue_records',
        'iluo': 'rrhh.iluo_qualifications',
        'cualificacion iluo': 'rrhh.iluo_qualifications',
        'matriz iluo': 'rrhh.iluo_matrix',
        'requisito iluo maquina': 'rrhh.machine_iluo_requirements',
        'onboarding': 'rrhh.onboarding_tasks',
        'acogida': 'rrhh.onboarding_tasks',
        'kit onboarding': 'rrhh.onboarding_kits',
        'asignacion': 'box00_adn.staff_assignments',
        'asignacion personal': 'box00_adn.staff_assignments',
        'asignacion staff': 'box00_adn.staff_assignments',
        'chr': 'rrhh.chr_events', 'evento chr': 'rrhh.chr_events',
        'snapshot chr': 'rrhh.chr_snapshots',
        'badge': 'rrhh.staff_badges', 'badges': 'rrhh.staff_badges',
        'badge reputacion': 'rrhh.reputation_badges',
        'transferencia conocimiento': 'rrhh.knowledge_transfer_requirements',
        'calendario laboral': 'rrhh.work_calendars',
        'dia laborable': 'rrhh.calendar_days',
        'ausencia': 'rrhh.employee_absences', 'ausencias': 'rrhh.employee_absences',
        'baja': 'rrhh.employee_absences',
        'categoria skill': 'rrhh.skill_categories',
        'evaluacion pgo': 'rrhh.pgo_evaluations',
        'epi': 'rrhh.epi_assignments', 'epis': 'rrhh.epi_assignments',
        'tipo epi': 'rrhh.epi_types',
        'gct personal': 'rrhh.gct_personal',
        'gct parametros': 'rrhh.gct_parametros',
        'gct costes directos': 'rrhh.gct_costes_directos',
        'gct gastos indirectos': 'rrhh.gct_gastos_indirectos',

        # ── Production ──
        'produccion': 'production.production_orders',
        'orden produccion': 'production.production_orders',
        'run produccion': 'production.production_runs',
        'turno': 'production.shifts', 'turnos': 'production.shifts',
        'centro trabajo': 'production.workcenters',
        'tiempo trabajo': 'production.time_entries',
        'parada': 'production.downtime_events', 'paradas': 'production.downtime_events',
        'downtime': 'production.downtime_events',
        'cambio troquel': 'production.smed_changeovers',
        'cambios troquel': 'production.smed_changeovers',
        'smed': 'production.smed_changeovers',
        'tarea smed': 'production.smed_tasks',
        'plantilla smed': 'production.smed_templates',
        'paso smed': 'production.smed_template_steps',
        'handover turno': 'production.shift_handover_notes',
        'nota turno': 'production.shift_handover_notes',
        'prevision demanda': 'production.demand_forecasts',
        'demanda': 'production.demand_forecasts',
        'validacion material': 'production.material_scan_validations',
        'instruccion operario': 'production.operator_instructions',
        'incidente rapido': 'production.incident_quick_report',
        'tres botones': 'production.three_button_sessions',
        'auto header': 'production.auto_header_config',

        # ── Materials ──
        'material': 'master.materials', 'materiales': 'master.materials',
        'recubrimiento': 'master.coatings', 'recubrimientos': 'master.coatings',
        'mtm': 'master.mtm_standard_times',
        'tiempo estandar': 'master.mtm_standard_times',
        'tipo fase': 'master.manufacturing_phase_types',
        'fase fabricacion': 'master.manufacturing_phase_types',
        'localizacion': 'master.locations', 'ubicacion': 'master.locations',
        'unidad medida': 'master.units_of_measure',
        'moneda': 'master.currencies',
        'imagen': 'master.entity_images', 'imagenes': 'master.entity_images',
        'servicio proveedor': 'master.supplier_services',

        # ── Supply Chain / Logistica ──
        'bobina': 'supply.coil_fractions',
        'bobina fraccionada': 'supply.coil_fractions',
        'bobinas fraccionadas': 'supply.coil_fractions',
        'fraccion bobina': 'supply.coil_fractions',
        'proveedor': 'master.suppliers', 'proveedores': 'master.suppliers',
        'proveedor supply': 'master.suppliers',
        'material proveedor': 'supply.supplier_materials',
        'material prima': 'supply.supplier_materials',
        'materia prima': 'supply.supplier_materials',
        'riesgo cadena': 'supply.supply_risk_events',
        'riesgo suministro': 'supply.supply_risk_events',
        'evento riesgo supply': 'supply.supply_risk_events',
        'rendimiento proveedor': 'supply.supplier_performance',
        'performance proveedor': 'supply.supplier_performance',
        'criticidad material': 'supply.material_criticality',

        # ── Procurement / Compras ──
        'compra': 'procurement.purchase_orders', 'compras': 'procurement.purchase_orders',
        'pedido compra': 'procurement.purchase_orders',
        'orden compra': 'procurement.purchase_orders',
        'linea compra': 'procurement.purchase_order_lines',
        'recepcion': 'procurement.goods_receipts', 'recepciones': 'procurement.goods_receipts',
        'linea recepcion': 'procurement.goods_receipt_lines',
        'rating proveedor': 'procurement.supplier_ratings',
        'evaluacion proveedor': 'procurement.supplier_ratings',
        'referencia proveedor': 'procurement.vendor_references',
        'solicitud compra': 'procurement.purchase_requisitions',
        'requisicion': 'procurement.purchase_requisitions',
        'linea requisicion': 'procurement.requisition_lines',
        'incidente proveedor': 'procurement.supplier_incidents',
        'sustitucion material': 'procurement.material_substitutions',
        'formula precio': 'procurement.price_revision_formulas',

        # ── Quality / Calidad ──
        'ncr': 'quality.non_conformances', 'no conformidad': 'quality.non_conformances',
        'no conformidades': 'quality.non_conformances',
        'amfe': 'quality.amfe_documents', 'amfe documento': 'quality.amfe_documents',
        'linea amfe': 'quality.amfe_lines',
        'fmea': 'quality.fmea_headers',
        'item fmea': 'quality.fmea_items',
        'spc': 'quality.spc_charts',
        'control estadistico': 'quality.spc_charts',
        'grafico spc': 'quality.spc_charts',
        'lectura spc': 'quality.spc_readings',
        'medicion spc': 'quality.spc_measurements',
        'capacidad spc': 'quality.spc_capability',
        'cpk': 'quality.spc_capability',
        '8d': 'quality.problem_reports_8d',
        'reclamacion': 'quality.problem_reports_8d',
        'informe 8d': 'quality.problem_reports_8d',
        'accion correctiva': 'quality.corrective_actions',
        'homologacion': 'quality.homologation_checklists',
        'checklist homologacion': 'quality.homologation_checklists',
        'item homologacion': 'quality.homologation_items',
        'plantilla homologacion': 'quality.homologation_template_items',
        'plan control': 'quality.control_plans',
        'caracteristica control': 'quality.control_plan_characteristics',
        'plan control header': 'quality.control_plan_headers',
        'item plan control': 'quality.control_plan_items',
        'certificado lote': 'quality.lot_certificates',
        'estacion vision': 'quality.vision_stations',
        'inspeccion vision': 'quality.vision_inspections',
        'punto medicion vision': 'quality.vision_measurement_points',
        'msa': 'quality.msa_studies',
        'estudio msa': 'quality.msa_studies',
        'ppap': 'quality.ppap_submissions',
        'capabilidad': 'quality.capability_studies',
        'capability': 'quality.capability_studies',
        'incidente calidad troquel': 'quality.die_quality_incidents',
        'requisito cliente': 'quality.customer_specific_requirements',
        'caracteristica critica': 'quality.critical_characteristics',
        'claim cliente': 'quality.customer_claims',
        'reclamacion cliente': 'quality.customer_claims',
        'contencion': 'quality.containment_actions',
        'satisfaccion cliente': 'quality.customer_satisfaction',
        'nps': 'quality.customer_satisfaction',

        # ── Telemetry / OEE ──
        'oee': 'telemetry.oee_shifts',
        'turno oee': 'telemetry.oee_shifts',
        'shift': 'telemetry.oee_shifts',
        'golpes': 'telemetry.oee_shifts',
        'strokes': 'telemetry.oee_shifts',
        'oee diario': 'telemetry.daily_summaries',
        'resumen diario': 'telemetry.daily_summaries',
        'daily summary': 'telemetry.daily_summaries',
        'prensa config': 'telemetry.press_configurations',
        'configuracion prensa': 'telemetry.press_configurations',
        'press config': 'telemetry.press_configurations',
        'token agregador': 'telemetry.aggregator_tokens',
        'dispositivo iot': 'telemetry.device_registry',
        'iot': 'telemetry.device_registry',
        'heartbeat iot': 'maintenance.iot_heartbeats',
        'metrica': 'telemetry.metric_definitions',
        'data point': 'telemetry.data_points',
        'regla anomalia': 'telemetry.anomaly_rules',
        'schema csv': 'telemetry.csv_schema_definitions',
        'fichero raw': 'telemetry.raw_file_registry',
        'energia': 'telemetry.energy_per_cycle',
        'kwh': 'telemetry.energy_per_cycle',
        'consumo energia': 'telemetry.energy_per_cycle',
        'energia ciclo': 'telemetry.energy_per_cycle',

        # ── Costing ──
        'coste': 'maintenance.of_component_phases',
        'costes': 'maintenance.of_component_phases',
        'gasto': 'maintenance.of_component_phases',
        'centro coste': 'costing.cost_centers',
        'gasto anual': 'costing.annual_expenses',
        'componente salario': 'costing.salary_components',
        'rate mecanizado': 'costing.machining_rate_factors',
        'gct config': 'costing.gct_config',
        'gct staff': 'costing.gct_staff_costs',
        'gct activos': 'costing.gct_assets',
        'gct gastos': 'costing.gct_expenses',
        'coste golpe': 'telemetry.energy_per_cycle',
        'coste pieza': 'telemetry.energy_per_cycle',
        'rentabilidad proyecto': 'financial.project_profitability',
        'escenario riesgo': 'financial.project_risk_scenarios',

        # ── Financial ──
        'factura': 'commercial.invoices', 'facturas': 'commercial.invoices',
        'linea factura': 'financial.invoice_lines',
        'pago': 'financial.payments', 'pagos': 'financial.payments',
        'coste troquel': 'commercial.die_cost_breakdown',
        'coste pieza comercial': 'commercial.piece_cost_breakdown',

        # ── Commercial / Ofertas ──
        'oferta': 'commercial.quotations', 'ofertas': 'commercial.quotations',
        'presupuesto': 'commercial.quotations',
        'cotizacion': 'commercial.quotations',
        'linea oferta': 'commercial.quotation_lines',
        'pedido': 'commercial.orders', 'pedidos': 'commercial.orders',
        'contacto cliente': 'commercial.customer_contacts',
        'actividad comercial': 'commercial.activity_log',
        'dna match': 'commercial.dna_match_results',
        'criterio match': 'commercial.dna_match_criteria',
        'proyecto comercial': 'commercial.projects',
        'hito comercial': 'commercial.project_milestones',

        # ── Logistics ──
        'envio': 'logistics.shipments', 'envios': 'logistics.shipments',
        'linea envio': 'logistics.shipment_lines',
        'albaran': 'commercial.delivery_notes', 'albaranes': 'commercial.delivery_notes',
        'linea albaran': 'logistics.delivery_note_lines',
        'devolucion': 'logistics.returns', 'devoluciones': 'logistics.returns',
        'contenedor': 'logistics.container_tracking',
        'tracking contenedor': 'logistics.container_tracking',
        'ubicacion almacen': 'logistics.warehouse_locations',
        'programacion entrega': 'logistics.delivery_schedules',
        'packing list': 'logistics.packing_lists',
        'inventario logistico': 'logistics.stock_inventory',
        'zona almacen': 'integration.warehouse_zones',
        'movimiento almacen': 'integration.warehouse_movements',

        # ── Sustainability / ESG ──
        'carbono': 'sustainability.product_carbon_footprint',
        'huella carbono': 'sustainability.product_carbon_footprint',
        'carbon footprint': 'sustainability.product_carbon_footprint',
        'factor emision': 'sustainability.emission_factors',
        'consumo recurso': 'sustainability.consumption_records',
        'lectura energia': 'sustainability.energy_readings',
        'residuo': 'sustainability.waste_records', 'residuos': 'sustainability.waste_records',
        'agua': 'sustainability.water_consumption',
        'consumo agua': 'sustainability.water_consumption',
        'objetivo sostenibilidad': 'sustainability.sustainability_targets',
        'target carbono': 'sustainability.carbon_targets',
        'esg proveedor': 'sustainability.supplier_esg_scores',
        'esg': 'sustainability.supplier_esg_scores',

        # ── Compliance ──
        'ambiente': 'compliance.environment_records',
        'temperatura': 'compliance.environment_records',
        'humedad': 'compliance.environment_records',
        'registro ambiental': 'compliance.environment_records',
        'accidente': 'rrhh.workplace_incidents',
        'incidente laboral': 'rrhh.workplace_incidents',
        'accidente laboral': 'rrhh.workplace_incidents',
        'riesgo laboral': 'rrhh.risk_assessments',
        'evaluacion riesgo': 'rrhh.risk_assessments',
        'formacion seguridad': 'rrhh.safety_trainings',
        'training seguridad': 'rrhh.safety_trainings',
        'asistente formacion': 'rrhh.safety_training_attendees',
        'auditoria': 'compliance.audits', 'auditorias': 'compliance.audits',
        'hallazgo auditoria': 'compliance.audit_findings',
        'auditor': 'compliance.auditors',
        'equipo auditoria': 'compliance.audit_team',
        'norma': 'compliance.standards', 'normas': 'compliance.standards',
        'matriz cumplimiento': 'compliance.compliance_matrix',
        'consentimiento': 'compliance.data_consents',
        'derecho datos': 'compliance.data_rights_requests',
        'registro tratamiento': 'compliance.data_processing_registry',
        'retencion datos': 'compliance.data_retention_policies',
        'bcp': 'dome_core.continuity_plans',
        'continuidad negocio': 'dome_core.continuity_plans',
        'plan continuidad': 'dome_core.continuity_plans',
        'bia': 'dome_core.business_impact_analysis',
        'impacto negocio': 'dome_core.business_impact_analysis',
        'backup': 'dome_core.backup_test_log',
        'test backup': 'dome_core.backup_test_log',
        'recuperacion': 'dome_core.backup_test_log',

        # ── PGO ──
        'pgo': 'master.pgo_pillars',
        'pilar pgo': 'master.pgo_pillars',
        'obsesion pgo': 'master.pgo_expert_obsessions',
        'obsesiones': 'master.pgo_expert_obsessions',
        'reconocimiento': 'rrhh.pgo_recognitions',
        'reconocimiento pgo': 'rrhh.pgo_recognitions',
        'knowledge share': 'rrhh.pgo_knowledge_shares',
        'compartir conocimiento': 'rrhh.pgo_knowledge_shares',
        'kaizen': 'rrhh.pgo_improvement_proposals',
        'propuesta mejora': 'rrhh.pgo_improvement_proposals',

        # ── Nexus / Digital ──
        'nexus box': 'nexus.boxes', 'box': 'nexus.boxes',
        'canal datos': 'nexus.box_data_channels',
        'regla escalamiento nexus': 'nexus.escalation_rules',
        'indice objeto': 'nexus.object_index',
        'object index': 'nexus.object_index',
        'event bus': 'nexus.event_bus',
        'evento nexus': 'nexus.event_bus',
        'relacion departamento': 'box00_adn.department_relations',
        'historial relacion': 'nexus.department_relations_history',
        'orden servicio interna': 'nexus.internal_service_orders',
        'imputacion coste': 'nexus.cost_imputations',
        'workflow': 'nexus.workflow_templates',
        'plantilla workflow': 'nexus.workflow_templates',
        'paso workflow': 'nexus.workflow_steps',
        'instancia workflow': 'nexus.workflow_instances',
        'aprobacion workflow': 'nexus.workflow_approvals',
        'bandeja entrada': 'nexus.inbox',
        'inbox': 'nexus.inbox',
        'changelog': 'nexus.change_log',
        'politica archivo': 'nexus.archive_policies',
        'activo digital': 'nexus.digital_asset_lifecycle',
        'lifecycle': 'nexus.digital_asset_lifecycle',
        'ciclo vida activo': 'nexus.digital_asset_lifecycle',
        'dataset': 'nexus.ai_training_datasets',
        'entrenamiento ia': 'nexus.ai_training_datasets',
        'training dataset': 'nexus.ai_training_datasets',
        'mirror nexus': 'dome_core.nexus_mirror_config',
        'log mirror': 'dome_core.nexus_mirror_log',

        # ── Digital Thread / ISA-95 ──
        'thread': 'nexus.digital_thread_links',
        'hilo digital': 'nexus.digital_thread_links',
        'digital thread': 'nexus.digital_thread_links',
        'handover': 'manufacturing.shift_handovers',
        'handover fabricacion': 'manufacturing.shift_handovers',
        'capacidad produccion': 'manufacturing.production_capabilities',
        'rendimiento maquina producto': 'manufacturing.machine_product_performance',
        'parametro fabricacion': 'manufacturing.process_parameters',

        # ── Dome / Governance ──
        'cupula': 'dome_core.cupula_scopes',
        'scope cupula': 'dome_core.cupula_scopes',
        'audit cupula': 'dome_core.cupula_audit_log',
        'estado sistema': 'dome_core.system_state',
        'escenario simulacion': 'dome_core.simulation_scenarios',
        'survival journal': 'dome_core.survival_journal',
        'quorum': 'dome_core.quorum_requests',
        'aprobacion quorum': 'dome_core.quorum_approvals',
        'heartbeat dome': 'dome_time.heartbeat',
        'anomalia reloj': 'dome_time.clock_anomalies',
        'sello diario': 'dome_core.daily_seals',
        'token resiliencia': 'dome_core.resilience_tokens',
        'version schema': 'dome_core.schema_version',
        'shadow ot': 'dome_core.shadow_work_orders',
        'shadow stock': 'dome_core.shadow_stock_levels',
        'shadow instancia': 'dome_core.shadow_component_instances',
        'resultado escenario': 'dome_core.scenario_results',
        'i18n': 'dome_core.i18n_labels',
        'etiqueta traduccion': 'dome_core.i18n_labels',

        # ── Security ──
        'rol': 'dome_iam.roles', 'roles': 'dome_iam.roles',
        'permiso': 'dome_iam.permissions', 'permisos': 'dome_iam.permissions',
        'rol permiso': 'dome_iam.role_permissions',
        'plantilla rol': 'dome_iam.role_templates',
        'intento login': 'dome_iam.login_attempts',
        'login fallido': 'dome_iam.login_attempts',
        'alerta seguridad': 'dome_sec.aegis_alerts',
        'amenaza': 'dome_sec.aegis_threat_patterns',
        'rate limit': 'dome_sec.rate_limit_tracking',
        'geofencing': 'dome_sec.geofencing_rules',
        'vulnerabilidad': 'dome_sec.vulnerability_scans',
        'baseline seguridad': 'dome_sec.security_baselines',
        'ddl audit': 'dome_sec.ddl_audit_log',
        'ventana mantenimiento': 'dome_sec.ddl_maintenance_windows',
        'firma api': 'dome_sec.api_request_signatures',
        'perfil comportamiento': 'dome_sec.behavioral_profiles',
        'anomalia sesion': 'dome_sec.session_anomaly_log',
        'acceso datos': 'dome_sec.data_access_log',
        'cambio permiso': 'dome_sec.permission_changes',
        'rag permiso': 'dome_iam.rag_permission_topics',
        'rag usuario': 'dome_iam.rag_user_permissions',

        # ── Knowledge / Reuniones ──
        'conocimiento': 'knowledge.entries', 'knowledge': 'knowledge.entries',
        'entrada knowledge': 'knowledge.entries',
        'enlace knowledge': 'knowledge.entry_links',
        'adjunto knowledge': 'knowledge.entry_attachments',
        'valoracion knowledge': 'knowledge.entry_ratings',
        'reunion': 'knowledge.meetings', 'reuniones': 'knowledge.meetings',
        'meeting': 'knowledge.meetings',
        'asistente reunion': 'knowledge.meeting_attendees',
        'accion reunion': 'knowledge.meeting_actions',
        'decision acta': 'knowledge.acta_decisions',
        'enlace reunion': 'knowledge.meeting_links',
        'plantilla reunion': 'knowledge.meeting_templates',
        'punto agenda': 'knowledge.meeting_agenda_items',
        'acuerdo reunion': 'knowledge.meeting_agreements',

        # ── DocVault ──
        'documento': 'maintenance.documents', 'documentos': 'maintenance.documents',
        'repositorio': 'docvault.repositories',
        'version documento': 'docvault.document_versions',
        'enlace documento': 'docvault.document_links',
        'aprobacion documento': 'docvault.approval_workflow',
        'tag documento': 'docvault.document_tags',

        # ── Integration ──
        'sage': 'integration.sage_sync_config',
        'sync sage': 'integration.sage_sync_log',
        'mapa sage': 'integration.sage_entity_map',
        'export sage pendiente': 'integration.sage_pending_exports',
        'email m365': 'integration.m365_email_log',
        'regla email': 'integration.m365_email_rules',
        'conector': 'integration.connectors',
        'indice email': 'integration.email_index',
        'interaccion ia': 'integration.ai_interactions',
        'config api': 'integration.api_exposure_config',
        'capacidad chronos': 'integration.chronos_capacity',
        'planificacion chronos': 'integration.chronos_schedule',
        'escalamiento ia': 'integration.ai_escalation_config',
        'log escalamiento': 'integration.ai_escalation_log',

        # ── AI ──
        'catalogo schema': 'ai.schema_catalog',
        'audit query': 'ai.query_audit_log',
        'regla acceso schema': 'ai.schema_access_rules',
        'regla norma ia': 'ai.norm_rules',
        'alerta norma ia': 'ai.norm_alerts',
        'decision ia': 'ai.decision_rationales',
        'patron causal': 'ai.causal_patterns',
        'propuesta accion': 'ai.action_proposals',
        'aprobacion propuesta': 'ai.proposal_approvals',
        'feedback aprendizaje': 'ai.learning_feedback',
        'estado modelo': 'ai.model_knowledge_state',

        # ── R+D+i ──
        'investigacion': 'rdi.research_projects',
        'proyecto investigacion': 'rdi.research_projects',
        'innovacion': 'rdi.innovation_initiatives',
        'propiedad intelectual': 'rdi.intellectual_property',
        'patente': 'rdi.intellectual_property',
        'vigilancia tecnologica': 'rdi.technology_watch',
        'experimento': 'rdi.experiments',
        'ensayo estampacion': 'rdi.stamping_trials',
        'ensayo material': 'rdi.material_trials',
        'equipo proyecto': 'rdi.project_team',
        'presupuesto proyecto': 'rdi.project_budget',
        'activo conocimiento': 'rdi.knowledge_assets',
        'leccion aprendida': 'rdi.lessons_learned',
        'colaboracion': 'rdi.collaborations',

        # ── Companies / Org ──
        'empresa': 'box00_adn.companies', 'empresas': 'box00_adn.companies',
        'departamento': 'box00_adn.departments', 'departamentos': 'box00_adn.departments',
    }

    # Intent classification keywords
    INTENT_KEYWORDS = {
        'DATA_QUERY': [
            'cuantos', 'cuantas', 'cuanto', 'cuanta', 'cuales',
            'cuantos hay', 'cuantas hay', 'lista', 'listado', 'listame',
            'dame', 'dime', 'que hay', 'cuantos tenemos',
            'total', 'suma', 'promedio', 'media', 'maximo', 'minimo',
            'top', 'ranking', 'los mas', 'las mas', 'el mas', 'la mas',
            'cuantos golpes', 'cuanto hemos gastado', 'cuanto cuesta',
            'bajo minimo', 'sin stock', 'agotado',
            'quants', 'quantes',  # Catalan
            'oee de', 'oee medio', 'oee la prensa',
            'estado del troquel', 'golpes del troquel',
            'coste total', 'facturacion', 'produccion de hoy',
            'piezas nok', 'cadencia', 'que operario',
        ],
        'ANALYSIS': [
            'necesitan mantenimiento', 'tendencia', 'comparar', 'analisis',
            'que pasa', 'problema', 'alerta', 'aviso', 'critico',
            'vencido', 'pendiente', 'atrasado',
            'eficiencia', 'rendimiento', 'productividad',
            'necesitan afilado', 'fuera de control',
        ],
        'HOW_IT_WORKS': [
            'como funciona', 'como se calcula', 'de donde sale',
            'que formula', 'como se genera', 'de donde viene',
            'como se obtiene', 'que trigger', 'que vista',
            'como se alimenta', 'que tablas alimentan',
            'como se actualiza', 'que proceso', 'como se rellena',
            'que stored procedure', 'como se dispara',
            'que constraints tiene', 'como se valida',
        ],
        'NAVIGATION': [
            'abre', 'abrir', 'ir a', 've a', 'llevame', 'navega',
            'muestrame la pagina', 'quiero ver la pantalla',
            'donde esta la pagina', 'abre la pagina',
            'lleva a', 'ves a', 'entra en', 'accede a',
        ],
        'GUIDED_ACTION': [
            'como creo', 'como crear', 'como hago', 'como se hace',
            'como registro', 'como registrar', 'quiero crear',
            'necesito crear', 'ayudame a crear', 'pasos para',
            'como pongo', 'como poner', 'como envio', 'como enviar',
        ],
        'CONVERSATION': [
            'hola', 'buenos dias', 'buenas tardes', 'buenas noches',
            'que tal', 'como estas', 'gracias', 'muchas gracias',
            'perfecto', 'vale', 'ok', 'genial', 'entendido',
            'adios', 'hasta luego', 'nos vemos', 'bye',
            'que puedes hacer', 'como me puedes ayudar',
            'quien eres', 'que eres', 'presentate',
            'bon dia', 'bona tarda', 'gracies',  # Catalan
        ],
    }

    # Guided action patterns: detect intent + provide steps and navigation
    GUIDED_PATTERNS = [
        {
            'keywords': ['crear him', 'nuevo him', 'registrar him', 'abrir him', 'incidencia him'],
            'route': '/him/new',
            'label': 'Nuevo HIM',
            'steps': [
                'Ir a HIM > Nuevo',
                'Seleccionar troquel afectado',
                'Elegir tipo de incidencia (rotura, desgaste, etc.)',
                'Rellenar descripcion y severidad',
                'El sistema genera OT automaticamente si es necesario',
            ],
        },
        {
            'keywords': ['crear ot', 'nueva ot', 'orden de trabajo nueva', 'abrir ot'],
            'route': '/work-orders/new',
            'label': 'Nueva OT',
            'steps': [
                'Ir a Ordenes de Trabajo > Nueva',
                'Seleccionar troquel y tipo (preventiva/correctiva/predictiva)',
                'Asignar prioridad y fecha programada',
                'Opcionalmente asignar operario',
            ],
        },
        {
            'keywords': ['ver troquel', 'buscar troquel', 'estado troquel', 'info troquel'],
            'route': '/dies',
            'label': 'Troqueles',
            'steps': [
                'Ir a Troqueles',
                'Buscar por codigo (ej: M-2050)',
                'Click en el troquel para ver detalle completo',
            ],
        },
        {
            'keywords': ['afilar', 'rectificar', 'reafilar', 'desgaste'],
            'route': '/him/new',
            'label': 'HIM Desgaste',
            'steps': [
                'Crear HIM de tipo desgaste',
                'Seleccionar troquel y componentes afectados',
                'El sistema evaluara si necesita OT de rectificado',
                'Se genera OT automaticamente si procede',
            ],
        },
        {
            'keywords': ['cambio troquel', 'cambiar troquel', 'smed', 'setup'],
            'route': '/production',
            'label': 'Produccion / SMED',
            'steps': [
                'Ir a Produccion',
                'Registrar cambio de troquel (SMED)',
                'Seleccionar maquina, troquel saliente y entrante',
                'Registrar tiempos de cambio',
            ],
        },
        {
            'keywords': ['sugerencia', 'proponer mejora', 'buzon', 'buzón', 'idea mejora'],
            'route': '/suggestions',
            'label': 'Buzon Sugerencias',
            'steps': [
                'Ir a Buzon de Sugerencias',
                'Pulsar "Nueva Sugerencia"',
                'Rellenar titulo, categoria y descripcion',
                'Por defecto es anonima (puedes elegir mostrar tu nombre)',
            ],
        },
        {
            'keywords': ['nueva oferta', 'crear oferta', 'presupuesto nuevo', 'cotizar'],
            'route': '/quotations/new',
            'label': 'Nueva Oferta',
            'steps': [
                'Ir a Ofertas > Nueva',
                'Seleccionar cliente',
                'Anadir lineas con troqueles y piezas',
                'El Motor Hermes calculara costes automaticamente',
            ],
        },
        {
            'keywords': ['fichar', 'registrar tiempo', 'imputar horas'],
            'route': '/time-entry',
            'label': 'Fichar Tiempo',
            'steps': [
                'Ir a Fichar Tiempo',
                'Seleccionar OF y fase',
                'Registrar minutos trabajados',
            ],
        },
    ]

    # Navigation map: keywords -> (route, label)
    NAVIGATION_MAP = [
        (['inicio', 'home', 'portal', 'inici'], '/', 'Inicio'),
        (['troquel', 'troqueles', 'dies', 'die'], '/dies', 'Troqueles'),
        (['orden trabajo', 'ots', 'work order'], '/work-orders', 'Ordenes de Trabajo'),
        (['orden fabricacion', 'ofs', 'fabricacion', 'manufacturing'], '/manufacturing-orders', 'Ordenes de Fabricacion'),
        (['maquina', 'maquinas', 'maquinaria', 'machines'], '/machines', 'Maquinaria'),
        (['kanban mecanizado', 'kanban'], '/kanban', 'Kanban Mecanizado'),
        (['kanban mantenimiento', 'kanban mto'], '/maintenance-kanban', 'Kanban Mantenimiento'),
        (['recambio', 'recambios', 'spare', 'stock componentes'], '/spare-parts', 'Recambios V6.4'),
        (['proveedor', 'proveedores', 'supplier'], '/suppliers', 'Proveedores'),
        (['calidad dashboard', 'calidad'], '/quality', 'Dashboard Calidad'),
        (['no conformidad', 'ncr', '8d', 'spc', 'calidad reactiva'], '/quality/reactive', 'Calidad Reactiva'),
        (['cascada documental', 'documentos calidad'], '/quality/document-chain', 'Cascada Documental'),
        (['comercial', 'ventas', 'ofertas', 'pedidos', 'facturas'], '/commercial/dashboard', 'Dashboard Comercial'),
        (['ingenieria', 'engineering', 'factibilidad', 'presupuesto'], '/engineering/dashboard', 'Ingenieria'),
        (['kiosk', 'kiosco', 'terminal', 'operario prensa', 'fichar'], '/kiosk-production', 'Kiosk Produccion'),
        (['rrhh', 'personal', 'recursos humanos', 'empleados', 'iluo'], '/rrhh', 'RRHH'),
        (['reunion', 'reuniones', 'meeting'], '/meetings', 'Reuniones'),
        (['sugerencia', 'sugerencias', 'buzon'], '/suggestions', 'Buzon Sugerencias'),
        (['ia it', 'chat sql', 'chat 32b', 'chat avanzado'], '/ai/it-chat', 'Chat IA IT (32B)'),
        (['simulacion', 'what if', 'what-if'], '/simulations', 'Simulaciones'),
        (['datos maestros', 'master data', 'materiales'], '/master-data', 'Datos Maestros'),
        (['oee', 'telemetria', 'eficiencia'], '/telemetry', 'OEE / Telemetria'),
        (['him', 'incidencia', 'intervencion'], '/him', 'HIMs'),
        (['produccion', 'production dashboard'], '/production/dashboard', 'Dashboard Produccion'),
        (['seguridad', 'security', 'audit'], '/security-dashboard', 'Seguridad'),
    ]

    def __init__(self, db: Any):
        self.db = db

    # ── Few-shot retrieval for NL2SQL ──────────────────────────────────────

    def get_relevant_few_shots(self, question: str, max_examples: int = 5) -> str:
        """Retrieve relevant SQL few-shot examples from ai.few_shot_examples
        to inject into the NL2SQL prompt. Uses keyword matching on context_tags."""
        try:
            q = question.lower()
            # Extract keywords from the question
            stop_words = {
                'el', 'la', 'los', 'las', 'de', 'del', 'en', 'un', 'una',
                'que', 'es', 'y', 'a', 'por', 'para', 'con', 'se', 'su',
                'al', 'lo', 'le', 'me', 'te', 'nos', 'como', 'mas', 'hay',
                'tiene', 'tenemos', 'esta', 'estan', 'son', 'fue',
            }
            words = re.findall(r'[a-záéíóúñü]+', q)
            keywords = [w for w in words if len(w) > 2 and w not in stop_words][:6]

            if not keywords:
                return ""

            # Build LIKE clauses for context_tags
            like_clauses = []
            params: list = []
            for kw in keywords:
                like_clauses.append("(fse.context_tags LIKE ? OR fse.user_input LIKE ?)")
                params.extend([f"%{kw}%", f"%{kw}%"])

            where = " OR ".join(like_clauses)
            params.append(max_examples)

            rows = self.db.execute_query(f"""
                SELECT TOP (?) fse.user_input, fse.ideal_response
                FROM ai.few_shot_examples fse
                WHERE ({where})
                  AND fse.category = 'sql_query'
                  AND fse.is_active = 1
                  AND fse.quality_score >= 0.8
                ORDER BY fse.quality_score DESC, fse.usage_count DESC
            """, tuple(params))

            if not rows:
                return ""

            parts = ["EJEMPLOS DE CONSULTAS SQL SIMILARES (usa como referencia):"]
            for i, row in enumerate(rows, 1):
                parts.append(f"\nEjemplo {i}:")
                parts.append(f"Pregunta: {row['user_input']}")
                parts.append(f"Respuesta: {row['ideal_response'][:600]}")

            return "\n".join(parts)

        except Exception as e:
            logger.debug("get_relevant_few_shots error: %s", e)
            return ""

    def build_conversation_response(self, question: str) -> str:
        """Build a friendly conversational response for greetings/thanks/chitchat."""
        q = question.lower().strip().rstrip('!?.')

        # Greetings
        if any(g in q for g in ['hola', 'buenos dias', 'buenas tardes', 'buenas noches', 'bon dia', 'bona tarda']):
            return (
                "Hola! Soy el asistente IA de PaverBD. "
                "Puedo ayudarte con consultas sobre troqueles, OTs, OFs, produccion, "
                "calidad, recambios, OEE... Preguntame lo que necesites!"
            )

        # Thanks
        if any(t in q for t in ['gracias', 'muchas gracias', 'gracies', 'merci', 'thanks']):
            return (
                "De nada! Si necesitas algo mas, aqui estoy. "
                "Puedo consultar datos en tiempo real de la BD."
            )

        # Farewell
        if any(f in q for f in ['adios', 'hasta luego', 'bye', 'nos vemos']):
            return "Hasta luego! Aqui estare cuando me necesites."

        # What can you do
        if any(w in q for w in ['que puedes', 'como me puedes', 'que haces', 'quien eres', 'que eres', 'presentate']):
            return (
                "Soy el asistente IA de PaverBD. Puedo ayudarte con:\n"
                "- **Consultar datos**: troqueles, OTs, OFs, stock, OEE, calidad, personal...\n"
                "- **Navegar**: decirte donde encontrar cada pantalla\n"
                "- **Explicar**: como funciona cada modulo (ILUO, PGO, CHR, Smart-Coding...)\n"
                "- **Guiar**: pasos para crear OTs, HIMs, OFs...\n"
                "- **Analizar**: tendencias OEE, alertas, costes, rendimiento...\n\n"
                "Pregunta con naturalidad, como si hablaras con un companero de planta."
            )

        # Generic OK/acknowledgment
        return "Entendido. Dime en que mas puedo ayudarte."

    def build_navigation_response(self, question: str) -> Dict[str, Any]:
        """Build a navigation response: find the best matching page for the user's request."""
        q = question.lower()
        best_match = None
        best_score = 0

        for keywords, route, label in self.NAVIGATION_MAP:
            score = sum(1 for kw in keywords if kw in q)
            if score > best_score:
                best_score = score
                best_match = (route, label)

        if best_match:
            route, label = best_match
            return {
                "answer": f"Para acceder a **{label}**, navega a `{route}` en el menu lateral.",
                "navigation": {"route": route, "label": label},
            }

        return {
            "answer": (
                "No he encontrado una pagina exacta. Las principales son:\n"
                "- `/dies` - Troqueles\n"
                "- `/work-orders` - Ordenes de Trabajo\n"
                "- `/manufacturing-orders` - OFs\n"
                "- `/machines` - Maquinaria\n"
                "- `/spare-parts` - Recambios\n"
                "- `/quality` - Calidad\n"
                "- `/commercial/dashboard` - Comercial\n"
                "- `/kiosk-production` - Kiosk Operario\n"
                "Dime a que seccion necesitas ir."
            ),
            "navigation": None,
        }

    def classify_guided_action(self, question: str) -> Optional[Dict[str, Any]]:
        """Check if the question matches a guided action pattern.
        Returns the pattern dict if matched, None otherwise."""
        q = question.lower().strip()
        for pattern in self.GUIDED_PATTERNS:
            for kw in pattern['keywords']:
                if kw in q:
                    return pattern
        return None

    def build_guided_response(self, question: str, pattern: Dict[str, Any]) -> Dict[str, Any]:
        """Build a GUIDED_ACTION response with steps and navigation."""
        steps_text = "\n".join(f"  {i+1}. {s}" for i, s in enumerate(pattern['steps']))
        answer = f"Para realizar esta accion:\n{steps_text}\n\nTe puedo llevar directamente a la pantalla."
        return {
            "intent": "GUIDED_ACTION",
            "answer": answer,
            "navigation": {
                "route": pattern['route'],
                "label": pattern['label'],
            },
            "steps": pattern['steps'],
        }

    def classify_intent(self, question: str) -> str:
        """Classify user intent from the question text.

        Intent hierarchy:
        1. CONVERSATION — greetings, thanks, chitchat (short, no data words)
        2. HOW_IT_WORKS — "como funciona X" + known entity
        3. TUTORIAL — learning requests
        4. SCHEMA_QUERY — asks about table structure
        5. GUIDED_ACTION — "como creo..." step-by-step
        6. NAVIGATION — "abre", "ir a" page references
        7. ANALYSIS / DATA_QUERY — asks about data
        """
        q = question.lower().strip()

        # ── 0. CONVERSATION: greetings, thanks, chitchat ──
        # Short messages that are clearly conversational
        conversation_exact = {
            'hola', 'buenos dias', 'buenas tardes', 'buenas noches',
            'que tal', 'gracias', 'muchas gracias', 'ok', 'vale',
            'perfecto', 'genial', 'entendido', 'adios', 'hasta luego',
            'bye', 'bon dia', 'bona tarda', 'gracies', 'merci',
        }
        if q.rstrip('!?.') in conversation_exact:
            return 'CONVERSATION'

        # Slightly longer conversational patterns
        for kw in self.INTENT_KEYWORDS.get('CONVERSATION', []):
            if q.startswith(kw) and len(q) < 40:
                # Make sure it's not actually a data question disguised
                has_data_word = any(dw in q for dw in [
                    'troquel', 'ot ', 'of ', 'maquina', 'prensa', 'oee',
                    'stock', 'recambio', 'golpe', 'produccion',
                ])
                if not has_data_word:
                    return 'CONVERSATION'

        # Too vague? (but not a greeting)
        if len(q) < 5:
            return 'CLARIFICATION_NEEDED'
        if q in ['dame informacion', 'informacion', 'datos', 'info']:
            return 'CLARIFICATION_NEEDED'

        # ── 1. HOW_IT_WORKS: "como funciona X" + known entity ──
        how_it_works_match = False
        for kw in self.INTENT_KEYWORDS.get('HOW_IT_WORKS', []):
            if kw in q:
                how_it_works_match = True
                break
        if how_it_works_match:
            for term in self.TERM_MAP:
                if term in q:
                    return 'HOW_IT_WORKS'

        # ── 2. CHART_QUERY: solicita visualizacion grafica ──
        for kw in CHART_KEYWORDS:
            if kw in q:
                return 'CHART_QUERY'

        # ── 2b. TUTORIAL ──
        for kw in TUTORIAL_KEYWORDS:
            if kw in q:
                return 'TUTORIAL'

        # ── 3. SCHEMA_QUERY ──
        for kw in SCHEMA_KEYWORDS:
            if kw in q:
                return 'SCHEMA_QUERY'

        # ── 4. GUIDED_ACTION ──
        guided = self.classify_guided_action(q)
        if guided:
            return 'GUIDED_ACTION'

        # ── 5. NAVIGATION: "abre X", "ir a X", "donde esta X" ──
        for kw in self.INTENT_KEYWORDS.get('NAVIGATION', []):
            if kw in q:
                return 'NAVIGATION'

        # "muestrame" is NAVIGATION only when followed by page-like words
        if 'muestrame' in q and any(pw in q for pw in [
            'pagina', 'pantalla', 'menu', 'modulo', 'dashboard',
            'panel', 'vista', 'seccion',
        ]):
            return 'NAVIGATION'

        # ── 6. DATA_QUERY / ANALYSIS ──
        for intent, keywords in self.INTENT_KEYWORDS.items():
            if intent in ('GUIDED_ACTION', 'HOW_IT_WORKS', 'NAVIGATION', 'CONVERSATION'):
                continue  # Already checked above
            for kw in keywords:
                if kw in q:
                    return intent

        # If specific entity mentioned (M-xxxx, OT-xxxx) -> DATA_QUERY
        if re.search(r'\b(?:M-[\dA-Z]{2,10}|OT-\d{4}|OF-\d{4}|QT-\d{4}|NCR-|HIM-)\b', question, re.IGNORECASE):
            return 'DATA_QUERY'

        # Default: try as data query if question mark present or verb structure
        if '?' in q or any(q.startswith(w) for w in ['que ', 'cual ', 'como ', 'donde ', 'cuando ', 'quien ']):
            return 'DATA_QUERY'

        return 'DATA_QUERY'  # Default to data query

    def get_schema_summary(self) -> str:
        """Get cached schema summary for AI context."""
        global _schema_summary_cache, _schema_summary_timestamp

        now = time.time()
        if _schema_summary_cache and (now - _schema_summary_timestamp) < _SCHEMA_CACHE_TTL:
            return _schema_summary_cache

        try:
            rows = self.db.execute_query("EXEC ai.sp_generate_schema_summary")
            if rows and rows[0].get('schema_summary'):
                _schema_summary_cache = rows[0]['schema_summary']
                _schema_summary_timestamp = now
                return _schema_summary_cache
        except Exception as e:
            logger.warning("Failed to get schema summary: %s", e)

        return _schema_summary_cache or "(schema summary not available)"

    def get_domain_context(self, question: str) -> str:
        """Get specific domain context based on question keywords."""
        q = question.lower()
        context_parts = []

        # Always include key table relationships
        context_parts.append(
            "RELACIONES CLAVE:\n"
            "- engineering.dies.id -> engineering.die_components.die_id -> engineering.component_instances.component_def_id\n"
            "- engineering.dies.id -> maintenance.work_orders.die_id\n"
            "- engineering.dies.id -> maintenance.manufacturing_orders.die_id\n"
            "- maintenance.manufacturing_orders.id -> maintenance.of_components.manufacturing_order_id -> maintenance.of_component_phases\n"
            "- master.machines.iot_device_id -> maintenance.iot_heartbeats.device_id\n"
            "- box00_adn.staff.id -> maintenance.of_component_phases.operator_id"
        )

        # Add domain-specific column info
        if any(w in q for w in ['troquel', 'die', 'golpe', 'stroke', 'troquels']):
            context_parts.append(
                "TROQUELES (engineering.dies): columnas clave: die_number, status(active/maintenance/retired/scrapped), "
                "current_strokes, max_strokes, total_strokes_lifetime, num_stages, location, material_grade, "
                "next_maintenance_due, company_id, is_active"
            )
        if any(w in q for w in ['componente', 'punzon', 'muelle', 'guia', 'instancia', 'barcode']):
            context_parts.append(
                "COMPONENTES (engineering.die_components): position_code, component_category(punch/matrix/spring/guide/other), "
                "revision_code, material_id, coating_id, min_stock_level, die_id\n"
                "INSTANCIAS (engineering.component_instances): barcode_id, status(active/worn/scrapped/in_regrind), "
                "total_strokes, regrind_count, current_length_mm, component_def_id"
            )
        if any(w in q for w in ['ot', 'orden trabajo', 'work order', 'mantenimiento']):
            context_parts.append(
                "OTs (maintenance.work_orders): wo_number, wo_type(preventive/corrective/predictive), "
                "status(draft/open/in_progress/completed/cancelled), priority(low/medium/high/critical), "
                "die_id, scheduled_date, estimated_hours"
            )
        if any(w in q for w in ['of', 'fabricacion', 'manufacturing', 'fase', 'coste']):
            context_parts.append(
                "OFs (maintenance.manufacturing_orders): of_number, status, die_id, total_cost_eur, estimated_cost_eur\n"
                "FASES (maintenance.of_component_phases): phase_type_id, operator_id, machine_id, "
                "actual_minutes, labor_cost_eur, machine_cost_eur, total_cost_eur, is_subcontracted, subcontract_cost"
            )
        if any(w in q for w in ['him', 'intervencion']):
            context_parts.append(
                "HIMs (maintenance.him_interventions): him_number, die_id, incident_type, status(open/in_progress/closed), "
                "severity, description, resolution"
            )
        if any(w in q for w in ['maquina', 'machine', 'prensa', 'fresa', 'torno', 'edm', 'rectificadora']):
            context_parts.append(
                "MAQUINAS (master.machines): name, machine_category(cnc_mill/cnc_lathe/grinder/wire_edm/sinker_edm/press/crane/heat_treatment), "
                "status(active/maintenance/inactive/decommissioned), power_kw, max_rpm, "
                "machine_rate_eur_hour, oee_target_pct"
            )
        if any(w in q for w in ['oee', 'disponibilidad', 'rendimiento', 'eficiencia']):
            context_parts.append(
                "OEE (telemetry.oee_shifts): machine_id, shift_date, shift_number, "
                "availability_pct, performance_pct, quality_pct, oee_pct, total_strokes, good_pieces, scrap_pieces"
            )
        if any(w in q for w in ['stock', 'inventario', 'bajo minimo']):
            context_parts.append(
                "STOCK (maintenance.stock_levels): component_def_id, quantity, reserved_quantity, available_quantity. "
                "JOIN engineering.die_components para min_stock_level"
            )
        if any(w in q for w in ['empleado', 'operario', 'personal', 'staff']):
            context_parts.append(
                "STAFF (box00_adn.staff): employee_code, first_name, last_name, email, job_title, "
                "is_active. NOTA: datos personales sensibles, no mostrar a nivel <3"
            )
        if any(w in q for w in ['ncr', 'no conformidad', 'calidad']):
            context_parts.append(
                "NCRs (quality.non_conformances): ncr_number, title, status, severity, ncr_type, "
                "root_cause, corrective_action"
            )
        if any(w in q for w in ['cambio troquel', 'smed']):
            context_parts.append(
                "SMED (production.smed_changeovers): die_id, machine_id, actual_minutes, planned_minutes, "
                "changeover_date, operator_id"
            )
        if any(w in q for w in ['bobina', 'fraccion', 'coil']):
            context_parts.append(
                "BOBINAS (supply.coil_fractions): coil_id, fraction_number, weight_kg, width_mm, "
                "thickness_mm, material_grade, supplier_id, status"
            )
        if any(w in q for w in ['proveedor', 'supply', 'suministro', 'kraljic']):
            context_parts.append(
                "PROVEEDORES (master.suppliers): name, code, category, kraljic_classification. "
                "supply.supplier_performance: delivery_score, quality_score, overall_score. "
                "supply.supply_risk_events: risk_type, severity, status"
            )
        if any(w in q for w in ['compra', 'purchase', 'pedido compra', 'requisicion']):
            context_parts.append(
                "COMPRAS (procurement.purchase_orders): po_number, supplier_id, status, total_amount. "
                "procurement.goods_receipts: receipt_date, status. "
                "procurement.supplier_ratings: overall_rating, delivery_score, quality_score"
            )
        if any(w in q for w in ['spc', 'control estadistico', 'cpk', 'capacidad']):
            context_parts.append(
                "SPC (quality.spc_charts): chart_type(xbar_r/xbar_s/p/c/u), characteristic, ucl, lcl, target. "
                "quality.spc_readings: value, timestamp, in_control. "
                "quality.spc_capability: cp, cpk, pp, ppk"
            )
        if any(w in q for w in ['fmea', 'amfe', '8d', 'reclamacion']):
            context_parts.append(
                "FMEA (quality.fmea_headers): fmea_type, product_id, die_id, status. "
                "quality.fmea_items: failure_mode, severity, occurrence, detection, rpn. "
                "8D (quality.problem_reports_8d): problem_description, root_cause, status. "
                "quality.corrective_actions: action_type, responsible, due_date, status"
            )
        if any(w in q for w in ['auditoria', 'auditoría', 'preauditoria', 'pre-auditoria', 'pre-auditoría',
                                'cumplimiento', 'compliance', 'iatf', 'iso 9001', 'iso 14001', 'iso 27001',
                                'norma', 'certificacion', 'certificación', 'preparados', 'listos para']):
            context_parts.append(
                "PRE-AUDITORIA / CUMPLIMIENTO (declarado vs evidencia REAL viva, motor V754):\n"
                "- compliance.v_preaudit_real: una fila por norma. Columnas: standard_code, standard_name, "
                "declared_pct (cumplimiento DECLARADO en la matriz), real_pct (cumplimiento REAL demostrable con "
                "evidencia viva is_demo_data=0), checks_total, checks_pass, checks_gap, checks_error, "
                "certificate_number, next_certification_date. Filtra WHERE checks_total>0 para las normas con verificacion automatica.\n"
                "- compliance.v_preaudit_detail: una fila por clausula comprobada. Columnas: standard_code, clause_reference, "
                "rule_description, last_status (PASS/GAP/ERROR), last_violations, data_source (de donde sale la evidencia), "
                "help_suggestion (como cerrar el hueco).\n"
                "NOTA: real_pct=0 significa que aun no hay evidencia real cargada (todo es demo), NO que la norma este mal modelada. "
                "Para '¿listos para X?' compara declared_pct vs real_pct de esa norma y enumera las clausulas en GAP."
            )
        if any(w in q for w in ['ppap', 'msa', 'homologacion', 'capabilidad']):
            context_parts.append(
                "PPAP (quality.ppap_submissions): level, status, customer_id, die_id. "
                "MSA (quality.msa_studies): study_type(gage_rr/bias/linearity), result_pct. "
                "quality.capability_studies: cp, cpk, specification"
            )
        if any(w in q for w in ['fatiga', 'ifc', 'iluo', 'onboarding']):
            context_parts.append(
                "FATIGA (rrhh.fatigue_records): operator_id, fatigue_level, timestamp. "
                "ILUO (rrhh.iluo_qualifications): staff_id, machine_id, level(I/L/U/O), certified_date. "
                "ONBOARDING (rrhh.onboarding_tasks): staff_id, task_name, status, due_date"
            )
        if any(w in q for w in ['accidente', 'incidente laboral', 'riesgo laboral', 'seguridad laboral']):
            context_parts.append(
                "SEGURIDAD (rrhh.workplace_incidents): incident_type, severity, body_part, days_lost. "
                "rrhh.risk_assessments: risk_level, area, status. "
                "rrhh.safety_trainings: training_type, date, attendees_count"
            )
        if any(w in q for w in ['carbono', 'huella', 'esg', 'sostenibilidad', 'residuo', 'energia']):
            context_parts.append(
                "ESG (sustainability.product_carbon_footprint): product_id, co2_kg, scope(1/2/3). "
                "sustainability.waste_records: waste_type, weight_kg, disposal_method. "
                "sustainability.energy_readings: kwh, source, timestamp. "
                "telemetry.energy_per_cycle: machine_id, kwh_per_cycle, cost_eur"
            )
        if any(w in q for w in ['factura', 'pago', 'coste proyecto', 'rentabilidad']):
            context_parts.append(
                "FINANCIERO (commercial.invoices): invoice_number, total_amount, status, due_date. "
                "financial.payments: amount, payment_date, method. "
                "financial.project_profitability: revenue, costs, margin_pct"
            )
        if any(w in q for w in ['oferta', 'presupuesto', 'cotizacion', 'pedido cliente']):
            context_parts.append(
                "COMERCIAL (commercial.quotations): qt_number, customer_id, status, total_amount. "
                "commercial.quotation_lines: die_id, quantity, unit_price. "
                "commercial.orders: order_number, status, delivery_date"
            )
        if any(w in q for w in ['envio', 'albaran', 'devolucion', 'logistica', 'contenedor']):
            context_parts.append(
                "LOGISTICA (logistics.shipments): tracking_number, carrier, status. "
                "commercial.delivery_notes: dn_number, customer_id, status. "
                "logistics.returns: reason, status, quantity"
            )
        if any(w in q for w in ['thread', 'hilo digital', 'handover', 'isa-95']):
            context_parts.append(
                "DIGITAL THREAD (nexus.digital_thread_links): source_type, source_id, target_type, target_id, link_type. "
                "manufacturing.shift_handovers: shift_from, shift_to, notes, critical_items"
            )
        if any(w in q for w in ['pgo', 'reconocimiento', 'kaizen', 'obsesion']):
            context_parts.append(
                "PGO (master.pgo_pillars): name, description. "
                "master.pgo_expert_obsessions: expert_name, obsession, pillar_id. "
                "rrhh.pgo_recognitions: from_staff_id, to_staff_id, pillar_id, message. "
                "rrhh.pgo_improvement_proposals: title, status, estimated_savings_eur"
            )
        if any(w in q for w in ['nexus', 'box', 'event bus', 'workflow', 'inbox']):
            context_parts.append(
                "NEXUS (nexus.boxes): name, department_id, description. "
                "nexus.event_bus: event_type, payload, status, created_at. "
                "nexus.workflow_instances: template_id, status, current_step. "
                "nexus.inbox: recipient_id, subject, read, created_at"
            )
        if any(w in q for w in ['documento', 'docvault', 'repositorio']):
            context_parts.append(
                "DOCVAULT (maintenance.documents): title, document_type, repository_id, status. "
                "docvault.document_versions: version_number, file_path, uploaded_by. "
                "docvault.approval_workflow: approver_id, status, decision_date"
            )
        if any(w in q for w in ['investigacion', 'innovacion', 'rdi', 'patente', 'experimento']):
            context_parts.append(
                "R+D+i (rdi.research_projects): title, status, budget, start_date. "
                "rdi.innovation_initiatives: initiative_type, expected_roi. "
                "rdi.experiments: hypothesis, result, conclusions. "
                "rdi.intellectual_property: ip_type(patent/utility_model/trade_secret), registration_number"
            )
        if any(w in q for w in ['auditoria', 'norma', 'cumplimiento', 'compliance']):
            context_parts.append(
                "COMPLIANCE (compliance.audits): audit_type, standard_id, status, score. "
                "compliance.audit_findings: finding_type(major/minor/observation), status. "
                "compliance.standards: name, code(ISO_9001/IATF_16949/ISO_14001/ISO_45001)"
            )
        if any(w in q for w in ['bcp', 'continuidad', 'backup', 'recuperacion', 'bia']):
            context_parts.append(
                "CONTINUIDAD (dome_core.continuity_plans): plan_type, status, rto_hours, rpo_hours. "
                "dome_core.business_impact_analysis: process_name, criticality, max_downtime. "
                "dome_core.backup_test_log: test_date, result, recovery_time_minutes"
            )
        if any(w in q for w in ['ajuste prensa', 'setup', 'receta', 'press setup']):
            context_parts.append(
                "AJUSTE PRENSA (master.press_adjustments): machine_id, die_id, parameter, value, operator_id. "
                "master.press_setup_profiles: die_id, machine_id, speed_spm, tonnage, shut_height_mm, "
                "feed_length_mm, is_validated"
            )
        if any(w in q for w in ['desgaste', 'wear', 'contadores', 'afilado']):
            context_parts.append(
                "DESGASTE (engineering.die_wear_counters): die_id, component_id, stroke_count, wear_level, "
                "last_inspection_date. "
                "maintenance.sharpening_records: die_id, component_id, material_removed_mm, operator_id, date"
            )
        if any(w in q for w in ['tolerancia', 'feedback tolerancia']):
            context_parts.append(
                "TOLERANCIA (engineering.tolerance_feedback): die_id, feature_name, nominal, tolerance_plus, "
                "tolerance_minus, actual_value, deviation, status"
            )
        if any(w in q for w in ['ambiente', 'temperatura', 'humedad']):
            context_parts.append(
                "AMBIENTE (compliance.environment_records): location, temperature_c, humidity_pct, "
                "pressure_hpa, timestamp, is_in_spec"
            )

        return "\n".join(context_parts)

    def build_nl2sql_prompt(self, question: str, conversation_history: list,
                            schema_summary: str, domain_context: str) -> str:
        """Build the prompt that instructs the AI to generate SQL.
        Now includes relevant few-shot examples from ai.few_shot_examples."""
        history_text = ""
        if conversation_history:
            history_text = "\nHISTORIAL DE CONVERSACION (para contexto):\n"
            for msg in conversation_history[-6:]:  # Last 6 messages
                role = "Usuario" if msg['role'] == 'user' else 'Asistente'
                content = msg['content'][:300]  # Truncate long messages
                history_text += f"  {role}: {content}\n"

        # Fetch relevant few-shot examples from BD
        few_shots_text = self.get_relevant_few_shots(question, max_examples=4)

        return f"""Eres un asistente SQL experto para la base de datos PaverBD (SQL Server 2022).
Tu trabajo es generar consultas SQL SELECT seguras para responder preguntas del usuario.

ESQUEMA DE LA BASE DE DATOS:
{schema_summary}

{domain_context}

{few_shots_text}
{history_text}
REGLAS ESTRICTAS:
1. SOLO genera SELECT. Nunca INSERT/UPDATE/DELETE/DROP/ALTER/EXEC.
2. Siempre incluye WHERE is_active = 1 cuando la tabla tenga esa columna.
3. Usa TOP 20 por defecto para limitar resultados. TOP 1 si piden "el mas" / "el que tiene mas".
4. Formatea numeros: CAST(x AS DECIMAL(12,2)) para euros, FORMAT(x, 'N0') para conteos grandes.
5. Si la pregunta es vaga, responde SIN SQL y pide aclaracion con 3 ejemplos concretos.
6. Si no puedes generar SQL, responde en texto explicando que necesitas.
7. Responde SIEMPRE en espanol.
8. Si generas SQL, ponlo EXACTAMENTE entre marcadores: ```sql ... ```
9. Despues del SQL, escribe una breve explicacion de que hace la consulta.
10. Si el usuario se refiere a algo del historial (ej: "sus componentes"), usa el contexto previo.
11. Para pronombres (el, ella, sus, este, ese), resuelve la referencia del historial.
12. PRIORIZA los ejemplos de referencia: si hay un ejemplo similar, adaptalo a la pregunta concreta.
13. Cuando el usuario pregunte por un troquel especifico (ej: M-2050), sustituye el valor en la query.

PREGUNTA DEL USUARIO: {question}

Genera la respuesta:"""

    def validate_sql(self, sql: str) -> Tuple[bool, str]:
        """Validate SQL is safe (read-only, no dangerous patterns)."""
        sql_stripped = sql.strip()

        # Must start with SELECT or WITH
        if not re.match(r'^(SELECT|WITH)\b', sql_stripped, re.IGNORECASE):
            return False, "Solo se permiten consultas SELECT."

        # Check forbidden patterns
        for pattern in FORBIDDEN_SQL_PATTERNS:
            if re.search(pattern, sql_stripped, re.IGNORECASE):
                return False, f"Patron SQL no permitido detectado."

        # No semicolons (prevent multi-statement)
        if ';' in sql_stripped:
            # Allow only if semicolon is at the very end
            if sql_stripped.rstrip().endswith(';') and sql_stripped.count(';') == 1:
                pass  # single trailing semicolon is OK
            else:
                return False, "Multiple statements no permitidos."

        # Limit max length
        if len(sql_stripped) > 4000:
            return False, "Consulta demasiado larga (max 4000 chars)."

        return True, "OK"

    def extract_sql_from_response(self, response: str) -> Optional[str]:
        """Extract SQL from AI response (between ```sql ... ``` markers)."""
        pattern = r'```sql\s*(.*?)```'
        matches = re.findall(pattern, response, re.DOTALL | re.IGNORECASE)
        if matches:
            return matches[0].strip()

        # Try generic code blocks that look like SQL
        pattern2 = r'```\s*((?:SELECT|WITH)\s+.*?)```'
        matches2 = re.findall(pattern2, response, re.DOTALL | re.IGNORECASE)
        if matches2:
            return matches2[0].strip()

        return None

    def execute_sql_safe(self, sql: str) -> Dict[str, Any]:
        """Execute validated SQL with timeout and return results."""
        is_valid, msg = self.validate_sql(sql)
        if not is_valid:
            return {"success": False, "error": msg, "sql": sql}

        # Remove trailing semicolon for pyodbc
        sql_clean = sql.rstrip().rstrip(';')

        try:
            t0 = time.time()
            rows = self.db.execute_query(sql_clean)
            elapsed_ms = int((time.time() - t0) * 1000)

            if elapsed_ms > SQL_TIMEOUT_SECONDS * 1000:
                return {
                    "success": False,
                    "error": f"Consulta excedio timeout ({SQL_TIMEOUT_SECONDS}s)",
                    "sql": sql,
                    "execution_time_ms": elapsed_ms,
                }

            # Serialize results
            columns = list(rows[0].keys()) if rows else []
            data = []
            for row in rows[:50]:  # Max 50 rows
                serialized_row = {}
                for k, v in row.items():
                    if isinstance(v, datetime):
                        serialized_row[k] = v.isoformat()
                    elif v is None:
                        serialized_row[k] = None
                    else:
                        serialized_row[k] = v
                data.append(serialized_row)

            return {
                "success": True,
                "columns": columns,
                "data": data,
                "row_count": len(rows),
                "displayed_count": len(data),
                "execution_time_ms": elapsed_ms,
                "sql": sql,
            }

        except Exception as e:
            logger.warning("NL2SQL execution error: %s | SQL: %s", e, sql[:200])
            return {
                "success": False,
                "error": str(e),
                "sql": sql,
            }

    def format_results_for_ai(self, result: Dict[str, Any]) -> str:
        """Format SQL results as text for the AI to interpret."""
        if not result.get("success"):
            return f"ERROR ejecutando SQL: {result.get('error', 'desconocido')}"

        if not result.get("data"):
            return "La consulta no devolvio resultados (0 filas)."

        columns = result["columns"]
        data = result["data"]

        lines = [f"Resultados ({result['row_count']} filas, {result['execution_time_ms']}ms):"]

        # Format as table
        for i, row in enumerate(data):
            row_parts = []
            for col in columns:
                val = row.get(col)
                if val is None:
                    row_parts.append(f"{col}=NULL")
                elif isinstance(val, (int, float)):
                    if 'eur' in col.lower() or 'cost' in col.lower() or 'amount' in col.lower():
                        row_parts.append(f"{col}={val:,.2f} EUR")
                    elif 'pct' in col.lower():
                        row_parts.append(f"{col}={val:.1f}%")
                    else:
                        row_parts.append(f"{col}={val}")
                else:
                    row_parts.append(f"{col}={val}")
            lines.append(f"  [{i+1}] {' | '.join(row_parts)}")

        if result['row_count'] > result['displayed_count']:
            lines.append(f"  ... y {result['row_count'] - result['displayed_count']} filas mas")

        return "\n".join(lines)

    def build_response_prompt(self, question: str, sql_result_text: str,
                               original_ai_response: str) -> str:
        """Build prompt to generate final human-readable response from SQL results."""
        return f"""Tienes los resultados de una consulta SQL sobre la base de datos PaverBD.
Tu respuesta debe al usuario debe ser CONCISA, PROFESIONAL y en ESPANOL.

PREGUNTA ORIGINAL: {question}

SQL GENERADO POR TI:
{original_ai_response}

RESULTADOS DE LA EJECUCION:
{sql_result_text}

INSTRUCCIONES:
- Responde directamente a la pregunta del usuario con los datos reales.
- Usa formato numerico espanol (separador miles: punto, decimal: coma).
- Si hay muchos resultados, resume y destaca los mas relevantes.
- Cita la tabla fuente entre parentesis al menos una vez.
- Si los resultados estan vacios, dilo claramente.
- NO generes mas SQL. Solo interpreta los resultados.
- Marca como [HECHO] (datos de BD) vs [RECOMENDACION] (tu sugerencia).

Tu respuesta:"""

    def get_clarification_response(self, question: str) -> str:
        """Generate a clarification request when the question is too vague."""
        q = question.lower()

        if any(w in q for w in ['troquel', 'die', 'troquels']):
            return (
                "Claro, sobre troqueles! Que necesitas exactamente? Por ejemplo:\n"
                "- \"Cuantos troqueles activos tenemos?\"\n"
                "- \"Que troquel tiene mas golpes?\"\n"
                "- \"Componentes del troquel M-2050\"\n"
                "- \"Troqueles que necesitan afilado\""
            )
        if any(w in q for w in ['coste', 'costo', 'gasto', 'precio']):
            return (
                "Sobre costes, podrias ser mas especifico? Por ejemplo:\n"
                "- \"Cuanto hemos gastado en subcontratacion?\"\n"
                "- \"Top 5 troqueles por coste de fabricacion\"\n"
                "- \"Coste total de la OF-2026-00015\"\n"
                "- \"Precio hora actual del taller\""
            )
        if any(w in q for w in ['maquina', 'machine']):
            return (
                "Perfecto, sobre maquinaria! Dime que necesitas:\n"
                "- \"Cuantas maquinas activas tenemos?\"\n"
                "- \"Maquinas paradas ahora\"\n"
                "- \"OEE de las prensas este mes\"\n"
                "- \"Que prensa tiene peor rendimiento?\""
            )

        # Check for greetings first
        q = question.lower().strip()
        greetings = ['hola', 'hey', 'bon dia', 'buenos dias', 'buenas', 'buenas tardes', 'buenas noches', 'hi', 'hello', 'que tal', 'ei', 'ey']
        for g in greetings:
            if q.startswith(g) or q == g:
                return (
                    "Hola! Soy tu asistente IA de PaverBD. Estoy aqui para ayudarte!\n\n"
                    "Puedes preguntarme cosas como:\n"
                    "- \"Como funciona el GMAO?\" (mantenimiento)\n"
                    "- \"Cuantos troqueles activos tenemos?\"\n"
                    "- \"OTs urgentes pendientes\"\n"
                    "- \"OEE de ayer por maquina\"\n"
                    "- \"Ensenname como funciona produccion\"\n\n"
                    "O si necesitas algo mas avanzado (SQL, modificar BD), ve al Chat IT en el menu Inteligencia Artificial."
                )

        return (
            "Perdona, no estoy seguro de entender lo que necesitas. Me puedes dar mas detalles?\n\n"
            "Por ejemplo, puedes preguntarme:\n"
            "- \"Como funciona el GMAO?\" — te explico el modulo\n"
            "- \"Cuantos troqueles activos tenemos?\" — consulto la BD\n"
            "- \"OTs abiertas de prioridad alta\" — busco datos reales\n"
            "- \"Ensenname como funciona calidad\" — tutorial paso a paso\n\n"
            "Si necesitas algo mas tecnico (SQL, modificar datos), usa el Chat IT (/ai/it-chat)."
        )

    def build_tutorial_response(self, question: str) -> Dict[str, Any]:
        """Build a TUTORIAL response with structured content."""
        topic_key = _match_tutorial(question)
        tutorial = TUTORIALS.get(topic_key, TUTORIALS['overview'])
        sections_text = "\n\n".join(
            f"**{s['heading']}**\n{s['content']}" for s in tutorial['sections']
        )
        answer = f"# {tutorial['title']}\n\n{sections_text}"

        # Build list of related tutorials
        related = [
            {'key': k, 'title': v['title']}
            for k, v in TUTORIALS.items() if k != topic_key
        ][:5]

        return {
            "intent": "TUTORIAL",
            "answer": answer,
            "tutorial": {
                "key": topic_key,
                "title": tutorial['title'],
                "icon": tutorial.get('icon', 'book'),
                "sections": tutorial['sections'],
            },
            "related_tutorials": related,
        }

    def get_table_relationships(self, table_pattern: str) -> Dict[str, Any]:
        """Query sys.foreign_keys + sys.columns to show table relationships."""
        # Validate: only allow safe SQL identifier characters (alphanumeric, underscore, dot)
        table_clean = table_pattern.strip()
        if not re.match(r'^[a-zA-Z0-9_.]+$', table_clean):
            return {"success": False, "relationships": [], "message": "Nombre de tabla no valido."}

        sql = """
        SELECT
            SCHEMA_NAME(fk.schema_id) + '.' + OBJECT_NAME(fk.parent_object_id) AS source_table,
            COL_NAME(fkc.parent_object_id, fkc.parent_column_id) AS source_column,
            SCHEMA_NAME(t.schema_id) + '.' + t.name AS target_table,
            COL_NAME(fkc.referenced_object_id, fkc.referenced_column_id) AS target_column,
            fk.name AS fk_name
        FROM sys.foreign_keys fk
        INNER JOIN sys.foreign_key_columns fkc ON fk.object_id = fkc.constraint_object_id
        INNER JOIN sys.tables t ON fk.referenced_object_id = t.object_id
        WHERE OBJECT_NAME(fk.parent_object_id) LIKE ?
           OR OBJECT_NAME(fk.referenced_object_id) LIKE ?
           OR SCHEMA_NAME(fk.schema_id) LIKE ?
        ORDER BY source_table, fk_name
        """
        like_param = f"%{table_clean}%"

        try:
            rows = self.db.execute_query(sql, [like_param, like_param, like_param])
            if not rows:
                return {
                    "success": True,
                    "relationships": [],
                    "message": f"No se encontraron relaciones para '{table_pattern}'.",
                }
            return {
                "success": True,
                "relationships": rows,
                "message": f"Se encontraron {len(rows)} relaciones para '{table_pattern}'.",
            }
        except Exception as e:
            logger.warning("Schema query error: %s", e)
            return {"success": False, "relationships": [], "message": str(e)}

    def get_table_structure(self, table_pattern: str) -> Dict[str, Any]:
        """Get column info for a table matching the pattern."""
        table_clean = table_pattern.strip()
        if not re.match(r'^[a-zA-Z0-9_.]+$', table_clean):
            return {"success": False, "columns": [], "message": "Nombre de tabla no valido."}

        sql = """
        SELECT
            SCHEMA_NAME(t.schema_id) + '.' + t.name AS full_table,
            c.name AS column_name,
            tp.name AS data_type,
            c.max_length,
            c.is_nullable,
            c.is_identity,
            CASE WHEN pk.column_id IS NOT NULL THEN 1 ELSE 0 END AS is_pk
        FROM sys.tables t
        INNER JOIN sys.columns c ON t.object_id = c.object_id
        INNER JOIN sys.types tp ON c.system_type_id = tp.system_type_id AND c.user_type_id = tp.user_type_id
        LEFT JOIN (
            SELECT ic.object_id, ic.column_id
            FROM sys.index_columns ic
            INNER JOIN sys.indexes i ON ic.object_id = i.object_id AND ic.index_id = i.index_id
            WHERE i.is_primary_key = 1
        ) pk ON c.object_id = pk.object_id AND c.column_id = pk.column_id
        WHERE t.name LIKE ?
           OR SCHEMA_NAME(t.schema_id) + '.' + t.name LIKE ?
        ORDER BY full_table, c.column_id
        """
        like_param = f"%{table_clean}%"

        try:
            rows = self.db.execute_query(sql, [like_param, like_param])
            if not rows:
                return {
                    "success": True,
                    "columns": [],
                    "message": f"No se encontro tabla '{table_pattern}'.",
                }
            return {
                "success": True,
                "columns": rows,
                "message": f"Estructura de tabla(s) que contienen '{table_pattern}'.",
            }
        except Exception as e:
            logger.warning("Schema structure error: %s", e)
            return {"success": False, "columns": [], "message": str(e)}

    def build_schema_response(self, question: str) -> Dict[str, Any]:
        """Build a SCHEMA_QUERY response showing table relationships or structure."""
        q = question.lower()

        # Extract table name from question
        table_pattern = None
        for prefix in ['estructura de ', 'schema de ', 'campos de ', 'columnas de ',
                        'que campos tiene ', 'describe la tabla ', 'fk de ',
                        'como se conecta ', 'relaciones de ', 'que tablas tiene ',
                        'que tiene la tabla ']:
            if prefix in q:
                table_pattern = q.split(prefix, 1)[1].strip().split(' ')[0].strip('?.,;')
                break

        if not table_pattern:
            # Try to find schema.table pattern
            import re as _re
            match = _re.search(r'(\w+\.\w+)', question)
            if match:
                table_pattern = match.group(1)
            else:
                # Try single word that looks like a table
                words = q.replace('?', '').split()
                for w in reversed(words):
                    if w not in SCHEMA_KEYWORDS and len(w) > 2:
                        table_pattern = w
                        break

        if not table_pattern:
            return {
                "intent": "SCHEMA_QUERY",
                "answer": "Especifica la tabla que quieres explorar. Ejemplo: 'estructura de engineering.dies' o 'relaciones de work_orders'.",
                "schema_data": None,
            }

        # Get both relationships and structure
        rels = self.get_table_relationships(table_pattern)
        struct = self.get_table_structure(table_pattern)

        # Build formatted answer
        parts = [f"## Exploracion de '{table_pattern}'\n"]

        if struct.get('columns'):
            tables_seen = {}
            for col in struct['columns']:
                tbl = col.get('full_table', '')
                if tbl not in tables_seen:
                    tables_seen[tbl] = []
                pk_mark = ' [PK]' if col.get('is_pk') else ''
                null_mark = ' NULL' if col.get('is_nullable') else ' NOT NULL'
                tables_seen[tbl].append(
                    f"  - {col['column_name']} ({col['data_type']}){pk_mark}{null_mark}"
                )
            for tbl, cols in tables_seen.items():
                parts.append(f"**Tabla: {tbl}** ({len(cols)} columnas)")
                parts.extend(cols[:30])  # Limit
                if len(cols) > 30:
                    parts.append(f"  ... y {len(cols)-30} columnas mas")

        if rels.get('relationships'):
            parts.append(f"\n**Relaciones FK ({len(rels['relationships'])})**")
            for r in rels['relationships'][:20]:
                parts.append(
                    f"  {r['source_table']}.{r['source_column']} -> "
                    f"{r['target_table']}.{r['target_column']} ({r['fk_name']})"
                )

        if not struct.get('columns') and not rels.get('relationships'):
            parts.append(f"No se encontraron tablas ni relaciones para '{table_pattern}'.")

        return {
            "intent": "SCHEMA_QUERY",
            "answer": "\n".join(parts),
            "schema_data": {
                "table_pattern": table_pattern,
                "columns": struct.get('columns', [])[:50],
                "relationships": rels.get('relationships', [])[:30],
            },
        }

    def _resolve_term_to_table(self, question: str) -> Optional[str]:
        """Find the best matching TERM_MAP table for a question."""
        q = question.lower().strip()
        # Try longest match first (multi-word terms like "bobinas fraccionadas")
        sorted_terms = sorted(self.TERM_MAP.keys(), key=len, reverse=True)
        for term in sorted_terms:
            if term in q:
                table_expr = self.TERM_MAP[term]
                # Extract just the schema.table part (strip WHERE clauses)
                return table_expr.split(' WHERE ')[0].strip()
        return None

    def build_how_it_works_response(self, question: str) -> Dict[str, Any]:
        """Build a HOW_IT_WORKS response: explain table structure, views, triggers, sources."""
        table_name = self._resolve_term_to_table(question)
        if not table_name:
            return {
                "intent": "HOW_IT_WORKS",
                "answer": "No he podido identificar la tabla. Especifica el concepto: ej. 'como se calcula el OEE', 'de donde sale la fatiga'.",
                "documentation": None,
            }

        parts = [f"## Como funciona: {table_name}\n"]
        doc_data = {"table": table_name, "columns": [], "views": [], "triggers": [], "foreign_keys": []}

        # 1. Table structure (columns, types, constraints)
        try:
            # Extract schema and table parts for flexible matching
            if '.' in table_name:
                schema_part, tbl_part = table_name.rsplit('.', 1)
            else:
                schema_part, tbl_part = None, table_name

            # Validate identifier parts
            if not re.match(r'^[a-zA-Z_][a-zA-Z0-9_]*$', tbl_part):
                raise ValueError(f"Invalid table name: {tbl_part!r}")
            if schema_part and not re.match(r'^[a-zA-Z_][a-zA-Z0-9_]*$', schema_part):
                raise ValueError(f"Invalid schema name: {schema_part!r}")

            col_params: list = [tbl_part]
            schema_filter = ""
            if schema_part:
                schema_filter = "AND SCHEMA_NAME(t.schema_id) = ?"
                col_params.append(schema_part)

            col_sql = f"""
            SELECT
                c.name AS column_name,
                tp.name AS data_type,
                c.max_length,
                c.precision,
                c.scale,
                c.is_nullable,
                c.is_identity,
                c.is_computed,
                CASE WHEN pk.column_id IS NOT NULL THEN 1 ELSE 0 END AS is_pk,
                dc.definition AS default_value,
                cc.definition AS check_constraint
            FROM sys.tables t
            INNER JOIN sys.columns c ON t.object_id = c.object_id
            INNER JOIN sys.types tp ON c.system_type_id = tp.system_type_id AND c.user_type_id = tp.user_type_id
            LEFT JOIN (
                SELECT ic.object_id, ic.column_id
                FROM sys.index_columns ic
                INNER JOIN sys.indexes i ON ic.object_id = i.object_id AND ic.index_id = i.index_id
                WHERE i.is_primary_key = 1
            ) pk ON c.object_id = pk.object_id AND c.column_id = pk.column_id
            LEFT JOIN sys.default_constraints dc ON c.default_object_id = dc.object_id
            LEFT JOIN sys.check_constraints cc ON cc.parent_object_id = t.object_id AND cc.parent_column_id = c.column_id
            WHERE t.name = ?
              {schema_filter}
            ORDER BY c.column_id
            """
            cols = self.db.execute_query(col_sql, col_params)
            if cols:
                parts.append(f"**Estructura ({len(cols)} columnas):**")
                for col in cols:
                    flags = []
                    if col.get('is_pk'):
                        flags.append('PK')
                    if col.get('is_identity'):
                        flags.append('IDENTITY')
                    if col.get('is_computed'):
                        flags.append('COMPUTED')
                    if not col.get('is_nullable'):
                        flags.append('NOT NULL')
                    dtype = col['data_type']
                    if col.get('precision') and dtype in ('decimal', 'numeric'):
                        dtype = f"{dtype}({col['precision']},{col['scale']})"
                    flag_str = f" [{', '.join(flags)}]" if flags else ""
                    default_str = f" DEFAULT {col['default_value']}" if col.get('default_value') else ""
                    check_str = f" CHECK {col['check_constraint']}" if col.get('check_constraint') else ""
                    parts.append(f"  - **{col['column_name']}** {dtype}{flag_str}{default_str}{check_str}")
                doc_data['columns'] = cols
        except Exception as e:
            logger.warning("HOW_IT_WORKS columns error: %s", e)

        # 2. Related views (formulas, calculations)
        try:
            view_sql = """
            SELECT
                SCHEMA_NAME(v.schema_id) + '.' + v.name AS view_name,
                LEFT(m.definition, 500) AS definition_preview
            FROM sys.views v
            INNER JOIN sys.sql_modules m ON v.object_id = m.object_id
            WHERE m.definition LIKE ?
            ORDER BY v.name
            """
            views = self.db.execute_query(view_sql, [f"%{tbl_part}%"])
            if views:
                parts.append(f"\n**Vistas que referencian esta tabla ({len(views)}):**")
                for v in views[:10]:
                    parts.append(f"  - **{v['view_name']}**")
                    # Extract key formulas from view definition
                    defn = v.get('definition_preview', '')
                    if defn:
                        # Show a brief excerpt of the formula
                        clean = ' '.join(defn.split())
                        if len(clean) > 200:
                            clean = clean[:200] + '...'
                        parts.append(f"    Formula: `{clean}`")
                doc_data['views'] = views
        except Exception as e:
            logger.warning("HOW_IT_WORKS views error: %s", e)

        # 3. Triggers that affect the data
        try:
            trigger_sql = """
            SELECT
                tr.name AS trigger_name,
                CASE WHEN tr.is_instead_of_trigger = 1 THEN 'INSTEAD OF' ELSE 'AFTER' END AS trigger_type,
                STUFF((
                    SELECT ', ' + te.type_desc
                    FROM sys.trigger_events te
                    WHERE te.object_id = tr.object_id
                    FOR XML PATH('')
                ), 1, 2, '') AS events,
                LEFT(m.definition, 300) AS definition_preview
            FROM sys.triggers tr
            INNER JOIN sys.sql_modules m ON tr.object_id = m.object_id
            WHERE tr.parent_id = OBJECT_ID(?)
            ORDER BY tr.name
            """
            triggers = self.db.execute_query(trigger_sql, [table_name])
            if triggers:
                parts.append(f"\n**Triggers ({len(triggers)}):**")
                for tr in triggers:
                    events = tr.get('events', '')
                    ttype = tr.get('trigger_type', '')
                    parts.append(f"  - **{tr['trigger_name']}** ({ttype} {events})")
                    defn = tr.get('definition_preview', '')
                    if defn:
                        clean = ' '.join(defn.split())
                        if len(clean) > 150:
                            clean = clean[:150] + '...'
                        parts.append(f"    Logica: `{clean}`")
                doc_data['triggers'] = triggers
        except Exception as e:
            logger.warning("HOW_IT_WORKS triggers error: %s", e)

        # 4. Foreign keys (source tables that feed into it)
        try:
            fk_sql = """
            SELECT
                fk.name AS fk_name,
                COL_NAME(fkc.parent_object_id, fkc.parent_column_id) AS column_name,
                SCHEMA_NAME(rt.schema_id) + '.' + rt.name AS references_table,
                COL_NAME(fkc.referenced_object_id, fkc.referenced_column_id) AS references_column
            FROM sys.foreign_keys fk
            INNER JOIN sys.foreign_key_columns fkc ON fk.object_id = fkc.constraint_object_id
            INNER JOIN sys.tables rt ON fk.referenced_object_id = rt.object_id
            WHERE fk.parent_object_id = OBJECT_ID(?)
            ORDER BY fk.name
            """
            fks = self.db.execute_query(fk_sql, [table_name])
            if fks:
                parts.append(f"\n**Tablas fuente (FKs salientes: {len(fks)}):**")
                for fk in fks:
                    parts.append(f"  - {fk['column_name']} -> **{fk['references_table']}**.{fk['references_column']}")
                doc_data['foreign_keys'] = fks

            # Also get incoming FKs (tables that reference this one)
            fk_in_sql = """
            SELECT
                SCHEMA_NAME(pt.schema_id) + '.' + pt.name AS source_table,
                COL_NAME(fkc.parent_object_id, fkc.parent_column_id) AS source_column,
                COL_NAME(fkc.referenced_object_id, fkc.referenced_column_id) AS target_column
            FROM sys.foreign_keys fk
            INNER JOIN sys.foreign_key_columns fkc ON fk.object_id = fkc.constraint_object_id
            INNER JOIN sys.tables pt ON fk.parent_object_id = pt.object_id
            WHERE fk.referenced_object_id = OBJECT_ID(?)
            ORDER BY source_table
            """
            fks_in = self.db.execute_query(fk_in_sql, [table_name])
            if fks_in:
                parts.append(f"\n**Tablas dependientes (FKs entrantes: {len(fks_in)}):**")
                for fk in fks_in[:15]:
                    parts.append(f"  - **{fk['source_table']}**.{fk['source_column']} -> {fk['target_column']}")
                if len(fks_in) > 15:
                    parts.append(f"  ... y {len(fks_in) - 15} mas")
        except Exception as e:
            logger.warning("HOW_IT_WORKS FK error: %s", e)

        if len(parts) == 1:
            parts.append(f"No se encontro informacion para '{table_name}'. Verifica que la tabla exista.")

        return {
            "intent": "HOW_IT_WORKS",
            "answer": "\n".join(parts),
            "documentation": doc_data,
        }

    def log_interaction(self, staff_id: Optional[str], question: str,
                        sql: Optional[str], response: str, model: str,
                        latency_ms: int, success: bool):
        """Log the AI interaction to integration.ai_interactions."""
        try:
            self.db.execute_non_query("""
                INSERT INTO integration.ai_interactions (
                    id, interaction_type, user_query, ai_response, ai_model,
                    ai_provider, latency_ms, staff_id, created_at, is_active
                ) VALUES (
                    NEWID(), 'nl2sql_rag', ?, ?,
                    ?, 'ollama_local', ?, ?, GETDATE(), 1
                )
            """, (
                question[:4000],
                (response[:4000] if response else ''),
                model,
                latency_ms,
                staff_id,
            ))
        except Exception as e:
            logger.warning("Failed to log AI interaction: %s", e)
