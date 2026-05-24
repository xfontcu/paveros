"""
RAG Service - Retrieval Augmented Generation para PaverBD
Analiza preguntas del usuario, consulta la BD real y construye contexto
para que el LLM responda con datos verificados.
"""
import re
import logging
from typing import Any, Dict, List, Optional

logger = logging.getLogger(__name__)


class RAGService:
    """Servicio RAG: extrae entidades de la pregunta, consulta la BD y construye contexto."""

    # Mapeo tema interno → topic_code en dome_iam.rag_permission_topics
    TOPIC_PERMISSION_MAP: Dict[str, str] = {
        "troquel": "troqueles",
        "oferta": "ofertas",
        "coste": "precio_hora",
        "calidad": "calidad_basica",
        "produccion": "produccion",
        "mantenimiento": "mantenimiento",
        "conocimiento": "know_how",
        "proyecto": "proyectos_ext",
        "materia_prima": "materia_prima",
        "visi_cam": "visi_cam",
        "logistica": "logistica",
        "auditoria": "compliance",
        "sostenibilidad": "sostenibilidad",
        "lopd": "seguridad",
        "seguridad": "seguridad",
        "rrhh": "rrhh",
        "maquinaria": "produccion",
        "dashboard": "dashboard_dir",
    }

    # Mapeo entidades especificas → topic_code
    ENTITY_PERMISSION_MAP: Dict[str, str] = {
        "die_number": "troqueles",
        "wo_number": "mantenimiento",
        "of_number": "produccion",
        "qt_number": "ofertas",
        "ncr_number": "calidad_basica",
    }

    def __init__(self, db: Any, staff_id: Optional[str] = None):
        self.db = db
        self._sources: List[str] = []  # tablas/vistas consultadas
        self._staff_id = staff_id
        self._allowed_topics: Optional[List[str]] = None
        self._restricted_topics: List[str] = []  # temas bloqueados en esta consulta

    @property
    def sources(self) -> List[str]:
        return list(self._sources)

    @property
    def restricted_topics(self) -> List[str]:
        return list(self._restricted_topics)

    # ──────────────────────────────────────────────
    # PERMISOS RAG
    # ──────────────────────────────────────────────
    def get_user_allowed_topics(self) -> List[str]:
        """Obtiene los topic_codes permitidos para el usuario actual.
        Incluye todos los publicos (is_restricted=0) + los asignados explicitamente."""
        if self._allowed_topics is not None:
            return self._allowed_topics

        allowed: List[str] = []

        # Topics publicos (accesibles para todos)
        public = self._query("""
            SELECT topic_code FROM dome_iam.rag_permission_topics
            WHERE is_restricted = 0 AND is_active = 1
        """)
        allowed.extend(r["topic_code"] for r in public)

        # Topics con permiso explicito para este usuario
        if self._staff_id:
            granted = self._query("""
                SELECT rup.topic_code
                FROM dome_iam.rag_user_permissions rup
                JOIN dome_iam.rag_permission_topics rpt
                  ON rpt.topic_code = rup.topic_code AND rpt.is_active = 1
                WHERE rup.staff_id = ? AND rup.is_active = 1
            """, (self._staff_id,))
            for r in granted:
                if r["topic_code"] not in allowed:
                    allowed.append(r["topic_code"])

        self._allowed_topics = allowed
        return allowed

    def _check_topic_permission(self, topic_code: str) -> bool:
        """Verifica si el usuario tiene permiso para un topic_code."""
        allowed = self.get_user_allowed_topics()
        return topic_code in allowed

    def _get_topic_name(self, topic_code: str) -> str:
        """Obtiene el nombre legible de un topic_code."""
        rows = self._query(
            "SELECT topic_name FROM dome_iam.rag_permission_topics WHERE topic_code = ?",
            (topic_code,),
        )
        return rows[0]["topic_name"] if rows else topic_code

    # ──────────────────────────────────────────────
    # 1. EXTRACT ENTITIES
    # ──────────────────────────────────────────────
    def extract_entities(self, question: str) -> Dict[str, Any]:
        """Detecta entidades y temas en la pregunta del usuario."""
        q = question.lower().strip()
        entities: Dict[str, Any] = {"topics": [], "raw_question": question}

        # --- Entidades con patron ---
        # Troquel: M-XXXX o M-XX-XXXX
        die_match = re.search(r'\bM-[\dA-Z][\dA-Z\-]{2,10}\b', question, re.IGNORECASE)
        if die_match:
            entities["die_number"] = die_match.group(0).upper()

        # Orden de trabajo: OT-YYYY-NNNNN o WO-*
        wo_match = re.search(r'\b(?:OT|WO)-\d{4}-\d{3,5}\b', question, re.IGNORECASE)
        if wo_match:
            entities["wo_number"] = wo_match.group(0).upper()

        # Orden de fabricacion: OF-YYYY-NNNNN
        of_match = re.search(r'\bOF-\d{4}-\d{3,5}\b', question, re.IGNORECASE)
        if of_match:
            entities["of_number"] = of_match.group(0).upper()

        # Oferta/presupuesto: QT-YYYY-NNNNN
        qt_match = re.search(r'\bQT-\d{4}-\d{3,5}\b', question, re.IGNORECASE)
        if qt_match:
            entities["qt_number"] = qt_match.group(0).upper()

        # No conformidad: NCR-*
        ncr_match = re.search(r'\bNCR-[\dA-Z\-]+\b', question, re.IGNORECASE)
        if ncr_match:
            entities["ncr_number"] = ncr_match.group(0).upper()

        # Materiales: 1.2379, DC01, etc.
        mat_match = re.search(r'\b(?:1\.\d{4}|DC\d{2,3}|DIN\s?\d+|AISI\s?\w+)\b', question, re.IGNORECASE)
        if mat_match:
            entities["material_code"] = mat_match.group(0).upper()

        # Maquina: nombre o id
        maq_match = re.search(r'\b(?:maquina|maquina|machine)\s+([A-Za-z0-9\-_]+)\b', q)
        if maq_match:
            entities["machine_name"] = maq_match.group(1)

        # Empleado
        emp_match = re.search(r'\b(?:empleado|operario|tecnico)\s+([A-Za-z\s]+)', q)
        if emp_match:
            entities["employee_name"] = emp_match.group(1).strip()

        # --- Deteccion de temas por palabras clave ---
        topic_keywords = {
            "troquel": ["troquel", "die", "dies", "matriz", "punzon", "componente troquel",
                        "golpe", "strokes", "estampacion"],
            "oferta": ["oferta", "presupuesto", "quotation", "comercial", "pipeline",
                       "dna match", "cliente", "pedido"],
            "coste": ["coste", "costo", "precio hora", "chr", "hermes", "rentabilidad",
                      "gct", "amortizacion", "tarifa"],
            "calidad": ["calidad", "ncr", "no conformidad", "amfe", "rpn", "spc",
                        "control plan", "quality", "flag", "iatf"],
            "produccion": ["produccion", "turno", "fichar", "fichaje", "fase",
                           "checkout", "checkin", "kiosko", "terminal taller", "of "],
            "mantenimiento": ["mantenimiento", "afilado", "regrind", "preventivo",
                              "correctivo", "ot ", "orden trabajo", "work order", "calibracion"],
            "conocimiento": ["reunion", "acta", "know-how", "knowledge", "decision",
                             "lecciones aprendidas"],
            "proyecto": ["proyecto externo", "hito", "milestone", "external project"],
            "materia_prima": ["materia prima", "certificado 3.1", "lote", "raw material",
                              "espectrometria", "inspeccion entrada"],
            "visi_cam": ["visi", "cam", "cnc", "programa cnc", "mecanizado", "template cam"],
            "logistica": ["factura", "albaran", "envio", "almacen", "warehouse",
                          "stock", "inventario", "movimiento stock"],
            "auditoria": ["auditoria", "compliance", "hallazgo", "finding",
                          "audit", "iso", "iatf"],
            "sostenibilidad": ["huella carbono", "carbon footprint", "sostenibilidad",
                               "emisiones", "consumo energia", "sustainability"],
            "lopd": ["lopd", "rgpd", "gdpr", "consentimiento", "datos personales",
                     "proteccion datos"],
            "seguridad": ["usuario", "rol", "permiso", "acceso", "nivel",
                          "security level", "login", "password", "biometrico"],
            "rrhh": ["rrhh", "recursos humanos", "iluo", "pgo", "fatiga", "ifc",
                     "epi", "formacion", "onboarding", "competencia", "badge"],
            "maquinaria": ["maquina", "machine", "oee", "telemetria", "sensor",
                           "heartbeat", "iot", "prensa", "cnc"],
            "dashboard": ["resumen", "dashboard", "estado general", "kpi",
                          "situacion actual"],
        }

        for topic, keywords in topic_keywords.items():
            if any(kw in q for kw in keywords):
                entities["topics"].append(topic)

        # Si no se detecto ningun tema, marcar como general
        if not entities["topics"] and not any(
            k in entities for k in ["die_number", "wo_number", "of_number",
                                     "qt_number", "ncr_number"]
        ):
            entities["topics"].append("dashboard")

        return entities

    # ──────────────────────────────────────────────
    # 2. RETRIEVE CONTEXT
    # ──────────────────────────────────────────────
    def retrieve_context(self, entities: Dict[str, Any]) -> str:
        """Consulta la BD y construye contexto textual para el LLM.
        Verifica permisos RAG antes de cada consulta."""
        self._sources = []
        self._restricted_topics = []
        context_parts: List[str] = []

        try:
            # --- Entidades especificas (troquel, OT, OF, oferta, NCR) ---
            entity_handlers = {
                "die_number": self._ctx_die,
                "wo_number": self._ctx_work_order,
                "of_number": self._ctx_manufacturing_order,
                "qt_number": self._ctx_quotation,
                "ncr_number": self._ctx_ncr,
            }

            for entity_key, handler in entity_handlers.items():
                value = entities.get(entity_key)
                if not value:
                    continue
                perm_code = self.ENTITY_PERMISSION_MAP.get(entity_key)
                if perm_code and not self._check_topic_permission(perm_code):
                    topic_name = self._get_topic_name(perm_code)
                    self._restricted_topics.append(perm_code)
                    context_parts.append(
                        f"[ACCESO RESTRINGIDO] No tienes acceso a informacion sobre {topic_name}. "
                        f"Contacta con tu responsable para solicitar permisos."
                    )
                    continue
                ctx = handler(value)
                if ctx:
                    context_parts.append(ctx)

            # --- Temas ---
            for topic in entities.get("topics", []):
                perm_code = self.TOPIC_PERMISSION_MAP.get(topic)
                if perm_code and not self._check_topic_permission(perm_code):
                    topic_name = self._get_topic_name(perm_code)
                    self._restricted_topics.append(perm_code)
                    context_parts.append(
                        f"[ACCESO RESTRINGIDO] No tienes acceso a informacion sobre {topic_name}. "
                        f"Contacta con tu responsable para solicitar permisos."
                    )
                    continue
                handler = getattr(self, f"_topic_{topic}", None)
                if handler:
                    ctx = handler()
                    if ctx:
                        context_parts.append(ctx)

        except Exception as e:
            logger.error("RAG retrieve_context error: %s", e)
            context_parts.append(f"(Error parcial al consultar BD: {e})")

        return "\n\n".join(context_parts) if context_parts else ""

    # ──────────────────────────────────────────────
    # 3. BUILD AUGMENTED PROMPT
    # ──────────────────────────────────────────────
    def build_augmented_prompt(self, question: str, context: str) -> str:
        """Construye el prompt aumentado con contexto real de BD."""
        if not context:
            return question

        return f"""== CONTEXTO REAL DE LA BASE DE DATOS PAVERBD (datos en tiempo real) ==
{context}
== FIN CONTEXTO BD ==

Pregunta del usuario: {question}

INSTRUCCIONES:
- Responde usando EXCLUSIVAMENTE los datos reales proporcionados arriba cuando esten disponibles.
- Cita siempre la tabla o vista de donde viene la informacion (schema.tabla.campo).
- Si los datos no son suficientes para responder completamente, indicalo.
- Responde en espanol, de forma concisa y profesional.
- Marca [HECHO] los datos de BD y [RECOMENDACION] las sugerencias."""

    # ──────────────────────────────────────────────
    # CONTEXTO: ENTIDADES ESPECIFICAS
    # ──────────────────────────────────────────────
    def _ctx_die(self, die_number: str) -> str:
        """Contexto de un troquel especifico."""
        self._sources.append("engineering.dies")
        rows = self._query("""
            SELECT d.id, d.die_number, d.description, d.status, d.current_strokes,
                   d.max_strokes, d.total_strokes_lifetime, d.num_stages,
                   d.location, d.material_grade, d.next_maintenance_due,
                   d.created_at
            FROM engineering.dies d
            WHERE d.die_number = ? AND d.is_active = 1
        """, (die_number,))

        if not rows:
            return f"Troquel {die_number}: NO ENCONTRADO en engineering.dies."

        d = rows[0]
        parts = [f"TROQUEL {die_number} (engineering.dies):"]
        parts.append(f"  Estado: {d.get('status')} | Golpes: {d.get('current_strokes')}/{d.get('max_strokes')} (lifetime: {d.get('total_strokes_lifetime')})")
        parts.append(f"  Etapas: {d.get('num_stages')} | Ubicacion: {d.get('location')} | Material: {d.get('material_grade')}")
        parts.append(f"  Proximo mto: {d.get('next_maintenance_due')} | Creado: {d.get('created_at')}")

        die_id = d.get("id")

        # Componentes
        self._sources.append("engineering.die_components")
        comps = self._query("""
            SELECT COUNT(*) as total,
                   SUM(CASE WHEN min_stock_level > 0 THEN 1 ELSE 0 END) as con_stock_min
            FROM engineering.die_components WHERE die_id = ? AND is_active = 1
        """, (die_id,))
        if comps:
            parts.append(f"  Componentes: {comps[0].get('total')} totales ({comps[0].get('con_stock_min')} con stock minimo)")

        # OTs asociadas
        self._sources.append("maintenance.work_orders")
        wos = self._query("""
            SELECT status, COUNT(*) as cnt
            FROM maintenance.work_orders
            WHERE die_id = ? AND is_active = 1
            GROUP BY status
        """, (die_id,))
        if wos:
            wo_str = ", ".join(f"{r['status']}={r['cnt']}" for r in wos)
            parts.append(f"  OTs: {wo_str}")

        # OFs asociadas
        self._sources.append("maintenance.manufacturing_orders")
        ofs = self._query("""
            SELECT status, COUNT(*) as cnt
            FROM maintenance.manufacturing_orders
            WHERE die_id = ? AND is_active = 1
            GROUP BY status
        """, (die_id,))
        if ofs:
            of_str = ", ".join(f"{r['status']}={r['cnt']}" for r in ofs)
            parts.append(f"  OFs: {of_str}")

        return "\n".join(parts)

    def _ctx_work_order(self, wo_number: str) -> str:
        """Contexto de una orden de trabajo."""
        self._sources.append("maintenance.work_orders")
        rows = self._query("""
            SELECT wo.wo_number, wo.description, wo.wo_type, wo.status, wo.priority,
                   wo.scheduled_date, wo.completed_at, wo.estimated_hours,
                   d.die_number
            FROM maintenance.work_orders wo
            LEFT JOIN engineering.dies d ON d.id = wo.die_id
            WHERE wo.wo_number = ? AND wo.is_active = 1
        """, (wo_number,))
        if not rows:
            return f"OT {wo_number}: NO ENCONTRADA en maintenance.work_orders."

        w = rows[0]
        parts = [f"ORDEN DE TRABAJO {wo_number} (maintenance.work_orders):"]
        parts.append(f"  Tipo: {w.get('wo_type')} | Estado: {w.get('status')} | Prioridad: {w.get('priority')}")
        parts.append(f"  Descripcion: {w.get('description')}")
        parts.append(f"  Troquel: {w.get('die_number', 'N/A')} | Programada: {w.get('scheduled_date')}")
        parts.append(f"  Horas estimadas: {w.get('estimated_hours')} | Completada: {w.get('completed_at', 'Pendiente')}")
        return "\n".join(parts)

    def _ctx_manufacturing_order(self, of_number: str) -> str:
        """Contexto de una orden de fabricacion."""
        self._sources.append("maintenance.manufacturing_orders")
        rows = self._query("""
            SELECT mo.of_number, mo.description, mo.status, mo.priority,
                   mo.planned_start, mo.planned_end, mo.actual_start, mo.actual_end,
                   mo.total_cost_eur, mo.estimated_cost_eur,
                   d.die_number
            FROM maintenance.manufacturing_orders mo
            LEFT JOIN engineering.dies d ON d.id = mo.die_id
            WHERE mo.of_number = ? AND mo.is_active = 1
        """, (of_number,))
        if not rows:
            return f"OF {of_number}: NO ENCONTRADA en maintenance.manufacturing_orders."

        m = rows[0]
        parts = [f"ORDEN DE FABRICACION {of_number} (maintenance.manufacturing_orders):"]
        parts.append(f"  Estado: {m.get('status')} | Prioridad: {m.get('priority')}")
        parts.append(f"  Troquel: {m.get('die_number', 'N/A')}")
        parts.append(f"  Planificado: {m.get('planned_start')} a {m.get('planned_end')}")
        parts.append(f"  Real: {m.get('actual_start', '-')} a {m.get('actual_end', '-')}")
        parts.append(f"  Coste estimado: {m.get('estimated_cost_eur', '-')} EUR | Coste real: {m.get('total_cost_eur', '-')} EUR")

        return "\n".join(parts)

    def _ctx_quotation(self, qt_number: str) -> str:
        """Contexto de una oferta comercial."""
        self._sources.append("commercial.quotations")
        rows = self._query("""
            SELECT q.quotation_number, q.part_description, q.status, q.quotation_type,
                   q.total_amount_eur, q.created_at, q.sent_at, q.decision_at,
                   q.loss_reason, q.competitor_name
            FROM commercial.quotations q
            WHERE q.quotation_number = ? AND q.is_active = 1
        """, (qt_number,))
        if not rows:
            return f"Oferta {qt_number}: NO ENCONTRADA en commercial.quotations."

        q = rows[0]
        parts = [f"OFERTA {qt_number} (commercial.quotations):"]
        parts.append(f"  Pieza: {q.get('part_description')} | Tipo: {q.get('quotation_type')}")
        parts.append(f"  Estado: {q.get('status')} | Importe: {q.get('total_amount_eur', '-')} EUR")
        parts.append(f"  Creada: {q.get('created_at')} | Enviada: {q.get('sent_at', '-')}")
        if q.get("loss_reason"):
            parts.append(f"  Motivo perdida: {q.get('loss_reason')} | Competidor: {q.get('competitor_name', '-')}")
        return "\n".join(parts)

    def _ctx_ncr(self, ncr_number: str) -> str:
        """Contexto de una no conformidad."""
        self._sources.append("quality.non_conformances")
        rows = self._query("""
            SELECT ncr_number, title, status, severity, ncr_type,
                   root_cause, corrective_action, created_at, closed_at
            FROM quality.non_conformances
            WHERE ncr_number = ? AND is_active = 1
        """, (ncr_number,))
        if not rows:
            return f"NCR {ncr_number}: NO ENCONTRADA en quality.non_conformances."

        n = rows[0]
        parts = [f"NO CONFORMIDAD {ncr_number} (quality.non_conformances):"]
        parts.append(f"  Titulo: {n.get('title')} | Tipo: {n.get('ncr_type')} | Severidad: {n.get('severity')}")
        parts.append(f"  Estado: {n.get('status')} | Creada: {n.get('created_at')} | Cerrada: {n.get('closed_at', 'Abierta')}")
        if n.get("root_cause"):
            parts.append(f"  Causa raiz: {n.get('root_cause')}")
        if n.get("corrective_action"):
            parts.append(f"  Accion correctiva: {n.get('corrective_action')}")
        return "\n".join(parts)

    # ──────────────────────────────────────────────
    # CONTEXTO: TEMAS
    # ──────────────────────────────────────────────
    def _topic_troquel(self) -> str:
        self._sources.append("engineering.dies")
        rows = self._query("""
            SELECT status, COUNT(*) as cnt
            FROM engineering.dies WHERE is_active = 1
            GROUP BY status
        """)
        overdue = self._query("""
            SELECT COUNT(*) as cnt FROM engineering.dies
            WHERE next_maintenance_due < CAST(SYSDATETIME() AS DATE)
            AND status = 'active' AND is_active = 1
        """)
        parts = ["TROQUELES (engineering.dies):"]
        if rows:
            parts.append("  Distribucion: " + ", ".join(f"{r['status']}={r['cnt']}" for r in rows))
        if overdue and overdue[0].get("cnt", 0) > 0:
            parts.append(f"  ALERTA: {overdue[0]['cnt']} troqueles con mantenimiento vencido")
        return "\n".join(parts)

    def _topic_oferta(self) -> str:
        self._sources.append("commercial.quotations")
        self._sources.append("commercial.v_quotation_pipeline")
        rows = self._query("""
            SELECT status, COUNT(*) as cnt, SUM(total_amount_eur) as total_eur
            FROM commercial.quotations WHERE is_active = 1
            GROUP BY status
        """)
        parts = ["OFERTAS COMERCIALES (commercial.quotations):"]
        if rows:
            for r in rows:
                parts.append(f"  {r['status']}: {r['cnt']} ofertas ({r.get('total_eur', 0) or 0:.2f} EUR)")

        parts.append("""
FLUJO OFERTAS EN PAVERBD:
  1. Crear oferta: POST /api/v1/commercial/quotations (quotation_type, customer_id, part_description)
     Numero auto: QT-YYYY-NNNNN
  2. Anadir lineas: POST /api/v1/commercial/quotations/{id}/lines (conceptos: diseno, mecanizado, material, subcontratacion)
  3. DNA Match: POST /api/v1/commercial/quotations/{id}/dna-match (busca troqueles similares para heredar costes)
  4. Enviar: POST /api/v1/commercial/quotations/{id}/send -> status='enviada'
  5. Ganar: POST /api/v1/commercial/quotations/{id}/win -> crea pedido automaticamente
  6. Perder: POST /api/v1/commercial/quotations/{id}/lose -> registra motivo y competidor""")
        return "\n".join(parts)

    def _topic_coste(self) -> str:
        self._sources.append("rrhh.v_gct_precio_hora")
        self._sources.append("rrhh.gct_parametros")
        chr_row = self._query("SELECT TOP 1 * FROM rrhh.v_gct_precio_hora")
        parts = ["MOTOR HERMES (COSTES):"]
        if chr_row:
            parts.append(f"  CHR actual (rrhh.v_gct_precio_hora): {chr_row[0]}")
        parts.append("""  Estructura de costes:
  - Precio hora taller: rrhh.v_gct_precio_hora = total_estructura / horas_facturables
  - Parametros GCT: rrhh.gct_parametros (dias trabajados=218.8, horas=8, eficiencia=88%)
  - Costes directos: rrhh.gct_costes_directos (maquinaria con amortizacion)
  - Gastos indirectos: rrhh.gct_gastos_indirectos (alquiler, IT, seguros)
  - CHR dinamico por persona: rrhh.chr_snapshots (salario + SS + formacion + EPIs)
  - Coste total troquel: suma OTs + externos + material + afilados + NCRs""")
        return "\n".join(parts)

    def _topic_calidad(self) -> str:
        self._sources.append("quality.non_conformances")
        self._sources.append("quality.amfe_documents")
        self._sources.append("maintenance.quality_flags")
        ncr = self._query("""
            SELECT status, severity, COUNT(*) as cnt
            FROM quality.non_conformances WHERE is_active = 1
            AND status NOT IN ('closed','cancelled')
            GROUP BY status, severity
        """)
        flags = self._query("""
            SELECT severity, COUNT(*) as cnt
            FROM maintenance.quality_flags WHERE acknowledged_at IS NULL
            GROUP BY severity
        """)
        amfe = self._query("""
            SELECT COUNT(*) as total,
                   SUM(CASE WHEN al.rpn >= 100 THEN 1 ELSE 0 END) as alto_rpn
            FROM quality.amfe_lines al
            JOIN quality.amfe_documents ad ON ad.id = al.amfe_document_id
            WHERE ad.is_active = 1
        """)
        parts = ["CALIDAD:"]
        if ncr:
            parts.append("  NCRs abiertas (quality.non_conformances):")
            for r in ncr:
                parts.append(f"    {r['status']}/{r['severity']}: {r['cnt']}")
        if flags:
            parts.append("  Quality Flags sin revisar (maintenance.quality_flags):")
            for r in flags:
                parts.append(f"    {r['severity']}: {r['cnt']}")
        if amfe and amfe[0].get("total"):
            parts.append(f"  AMFE: {amfe[0]['total']} lineas totales, {amfe[0].get('alto_rpn', 0)} con RPN >= 100")
        return "\n".join(parts)

    def _topic_produccion(self) -> str:
        self._sources.append("maintenance.manufacturing_orders")
        self._sources.append("maintenance.of_component_phases")
        ofs = self._query("""
            SELECT status, COUNT(*) as cnt
            FROM maintenance.manufacturing_orders WHERE is_active = 1
            GROUP BY status
        """)
        parts = ["PRODUCCION:"]
        if ofs:
            parts.append("  OFs por estado (maintenance.manufacturing_orders):")
            for r in ofs:
                parts.append(f"    {r['status']}: {r['cnt']}")
        parts.append("""  FLUJO PRODUCCION:
  - Terminal Taller (kiosko): operario ficha en fase con su codigo + biometria
  - Checkin: POST /api/v1/phases/{id}/checkin (inicia cronometro)
  - Checkout: POST /api/v1/phases/{id}/checkout (cierra fase, genera quality_flags automaticos)
  - checkout_reason: normal, break, shift_end, fatigue, quality_check, emergency, other
  - Quality flags auto: time_overrun, time_underrun, cost_overrun, consecutive_pauses, sensor_anomaly""")
        return "\n".join(parts)

    def _topic_mantenimiento(self) -> str:
        self._sources.append("maintenance.work_orders")
        wos = self._query("""
            SELECT wo_type, status, COUNT(*) as cnt
            FROM maintenance.work_orders WHERE is_active = 1
            AND status NOT IN ('completed','cancelled')
            GROUP BY wo_type, status
        """)
        overdue = self._query("""
            SELECT COUNT(*) as cnt FROM engineering.dies
            WHERE next_maintenance_due < CAST(SYSDATETIME() AS DATE)
            AND status = 'active' AND is_active = 1
        """)
        parts = ["MANTENIMIENTO:"]
        if wos:
            parts.append("  OTs abiertas (maintenance.work_orders):")
            for r in wos:
                parts.append(f"    {r['wo_type']}/{r['status']}: {r['cnt']}")
        if overdue and overdue[0].get("cnt", 0) > 0:
            parts.append(f"  ALERTA: {overdue[0]['cnt']} troqueles con mantenimiento vencido")
        parts.append("""  FLUJO OT:
  - Crear OT: POST /api/v1/work-orders (wo_type: preventive/corrective/predictive, die_id, priority)
  - Numero auto: OT-YYYY-NNNNN
  - Asignar operaciones: POST /api/v1/work-orders/{id}/operations
  - Completar: PUT /api/v1/work-orders/{id} con status=completed""")
        return "\n".join(parts)

    def _topic_conocimiento(self) -> str:
        self._sources.append("knowledge.entries")
        self._sources.append("knowledge.meetings")
        entries = self._query("""
            SELECT entry_type, COUNT(*) as cnt
            FROM knowledge.entries WHERE is_active = 1
            GROUP BY entry_type
        """)
        meetings = self._query("""
            SELECT COUNT(*) as total,
                   SUM(CASE WHEN status = 'pending' THEN 1 ELSE 0 END) as pendientes
            FROM knowledge.meetings WHERE is_active = 1
        """)
        parts = ["GESTION DEL CONOCIMIENTO:"]
        if entries:
            parts.append("  Entradas knowledge (knowledge.entries):")
            for r in entries:
                parts.append(f"    {r['entry_type']}: {r['cnt']}")
        if meetings and meetings[0].get("total"):
            parts.append(f"  Reuniones: {meetings[0]['total']} totales ({meetings[0].get('pendientes', 0)} pendientes)")
        parts.append("""  FLUJO:
  - Crear entrada: POST /api/v1/knowledge/entries (tipo: lesson_learned, best_practice, know_how, troubleshooting)
  - Crear reunion: POST /api/v1/knowledge/meetings (con asistentes y acciones)
  - Buscar: GET /api/v1/knowledge/search?q=texto (usa knowledge.v_knowhow_search)""")
        return "\n".join(parts)

    def _topic_proyecto(self) -> str:
        self._sources.append("engineering.external_projects")
        projects = self._query("""
            SELECT status, COUNT(*) as cnt
            FROM engineering.external_projects WHERE is_active = 1
            GROUP BY status
        """)
        parts = ["PROYECTOS EXTERNOS (engineering.external_projects):"]
        if projects:
            for r in projects:
                parts.append(f"  {r['status']}: {r['cnt']}")
        parts.append("  Vista resumen: engineering.v_external_projects_status")
        parts.append("  Hitos: engineering.external_project_milestones (vista: engineering.v_milestone_reminders)")
        return "\n".join(parts)

    def _topic_materia_prima(self) -> str:
        self._sources.append("engineering.raw_material_lots")
        self._sources.append("master.materials")
        materials = self._query("""
            SELECT COUNT(*) as total FROM master.materials WHERE is_active = 1
        """)
        lots = self._query("""
            SELECT status, COUNT(*) as cnt
            FROM engineering.raw_material_lots WHERE is_active = 1
            GROUP BY status
        """)
        parts = ["MATERIA PRIMA:"]
        if materials:
            parts.append(f"  Materiales catalogados (master.materials): {materials[0]['total']}")
        if lots:
            parts.append("  Lotes (engineering.raw_material_lots):")
            for r in lots:
                parts.append(f"    {r['status']}: {r['cnt']}")
        parts.append("  Trazabilidad: maintenance.material_traceability (lote termico + espectrometria)")
        parts.append("  Certificados 3.1: maintenance.documents con entity_type='raw_material_lot'")
        return "\n".join(parts)

    def _topic_visi_cam(self) -> str:
        self._sources.append("maintenance.cnc_programs")
        self._sources.append("engineering.cam_templates")
        cnc = self._query("""
            SELECT COUNT(*) as total,
                   SUM(CASE WHEN approval_status = 'approved' THEN 1 ELSE 0 END) as aprobados
            FROM maintenance.cnc_programs WHERE is_active = 1
        """)
        templates = self._query("""
            SELECT COUNT(*) as total FROM engineering.cam_templates WHERE is_active = 1
        """)
        parts = ["VISI CAD/CAM:"]
        if cnc:
            parts.append(f"  Programas CNC (maintenance.cnc_programs): {cnc[0]['total']} ({cnc[0].get('aprobados', 0)} aprobados)")
        if templates:
            parts.append(f"  Templates CAM (engineering.cam_templates): {templates[0]['total']}")
        parts.append("  Sincronizacion VISI: engineering.visi_sync_log")
        parts.append("  Watch path: C:/VISI/Projects (configurable en config.py)")
        return "\n".join(parts)

    def _topic_logistica(self) -> str:
        self._sources.append("maintenance.stock_levels")
        self._sources.append("maintenance.stock_movements")
        stock_alerts = self._query("""
            SELECT COUNT(*) as cnt
            FROM maintenance.stock_levels sl
            JOIN engineering.die_components dc ON dc.id = sl.component_def_id
            WHERE dc.min_stock_level > 0 AND sl.available_quantity < dc.min_stock_level
        """)
        movements = self._query("""
            SELECT TOP 1 COUNT(*) as total FROM maintenance.stock_movements
        """)
        parts = ["LOGISTICA Y STOCK:"]
        if stock_alerts:
            parts.append(f"  Alertas stock bajo minimo: {stock_alerts[0]['cnt']} items")
        if movements:
            parts.append(f"  Movimientos stock registrados (maintenance.stock_movements): {movements[0]['total']}")
        parts.append("  Almacenes: integration.warehouse_zones")
        parts.append("  Movimientos almacen: integration.warehouse_movements")
        return "\n".join(parts)

    def _topic_auditoria(self) -> str:
        self._sources.append("maintenance.audit_ledger")
        ledger = self._query("""
            SELECT COUNT(*) as total FROM maintenance.audit_ledger
        """)
        parts = ["AUDITORIA Y COMPLIANCE:"]
        if ledger:
            parts.append(f"  Registros audit ledger (maintenance.audit_ledger): {ledger[0]['total']}")
        parts.append("  Audit ledger es append-only (no se puede modificar ni borrar)")
        parts.append("  Archivo: maintenance.vw_audit_ledger_archive_candidates")
        return "\n".join(parts)

    def _topic_sostenibilidad(self) -> str:
        parts = ["SOSTENIBILIDAD:"]
        parts.append("  Consumo energia: monitorizado via iot_heartbeats (spindle_power_kw por maquina)")
        parts.append("  Emisiones: calculables desde consumo energetico de maquinas activas")
        parts.append("  Responsable: Experto 17 — Sostenibilidad Industrial (Obsesion: Generosidad Intergeneracional)")
        return "\n".join(parts)

    def _topic_lopd(self) -> str:
        parts = ["LOPD / RGPD:"]
        parts.append("  Datos personales: box00_adn.staff (nombre, email, telefono)")
        parts.append("  Biometria: box00_adn.staff_biometrics (hash, no dato en crudo)")
        parts.append("  Historial medico: box00_adn.staff_medical_profile (acceso restringido)")
        parts.append("  Consentimientos: gestionados por flujo documental (docvault.approval_workflow)")
        parts.append("  Responsable: Experto 18 — Propiedad Industrial")
        return "\n".join(parts)

    def _topic_seguridad(self) -> str:
        self._sources.append("dome_iam.roles")
        roles = self._query("""
            SELECT role_name, security_level, COUNT(*) as cnt
            FROM dome_iam.roles r
            LEFT JOIN dome_iam.role_permissions rp ON rp.role_id = r.id
            GROUP BY role_name, security_level
        """)
        parts = ["SEGURIDAD (dome_iam):"]
        parts.append("  5 niveles: L1=Operario, L2=Tecnico, L3=Supervisor, L4=Gerente, L5=Soberano(admin)")
        if roles:
            parts.append("  Roles:")
            for r in roles:
                parts.append(f"    {r['role_name']} (L{r['security_level']}): {r['cnt']} permisos")
        parts.append("  JWT: 1h expiracion, bcrypt obligatorio, RLS por company_id")
        return "\n".join(parts)

    def _topic_rrhh(self) -> str:
        self._sources.append("box00_adn.staff")
        self._sources.append("rrhh.iluo_matrix")
        staff = self._query("""
            SELECT COUNT(*) as total,
                   SUM(CASE WHEN is_active = 1 THEN 1 ELSE 0 END) as activos
            FROM box00_adn.staff
        """)
        iluo = self._query("""
            SELECT qualification_level, COUNT(*) as cnt
            FROM rrhh.iluo_matrix WHERE is_active = 1
            GROUP BY qualification_level
        """)
        parts = ["RRHH:"]
        if staff:
            parts.append(f"  Empleados (box00_adn.staff): {staff[0].get('activos', 0)} activos de {staff[0]['total']}")
        if iluo:
            parts.append("  Matriz ILUO (rrhh.iluo_matrix):")
            for r in iluo:
                parts.append(f"    {r['qualification_level']}: {r['cnt']} cualificaciones")
        parts.append("  I=Instruccion, L=Limitado, U=Util, O=Optimo")
        parts.append("  PGO: rrhh.pgo_evaluations (sociometria entre pares)")
        parts.append("  IFC: rrhh.fatigue_records (fatiga cognitiva, niveles: normal/elevated/high_risk)")
        parts.append("  EPIs: rrhh.epi_assignments (con fechas de caducidad)")
        return "\n".join(parts)

    def _topic_maquinaria(self) -> str:
        self._sources.append("master.machines")
        machines = self._query("""
            SELECT machine_category AS category, status, COUNT(*) as cnt
            FROM master.machines WHERE is_active = 1
            GROUP BY machine_category, status ORDER BY machine_category
        """)
        parts = ["MAQUINARIA (master.machines):"]
        if machines:
            by_cat: dict = {}
            for r in machines:
                cat = r["category"]
                if cat not in by_cat:
                    by_cat[cat] = []
                by_cat[cat].append(f"{r['status']}={r['cnt']}")
            for cat, stats in by_cat.items():
                parts.append(f"  {cat}: {', '.join(stats)}")
        parts.append("  OEE por maquina: maintenance.machine_oee_snapshots")
        parts.append("  Telemetria: maintenance.iot_heartbeats (via iot_device_id)")
        parts.append("  Vista telemetria: maintenance.v_machine_telemetry_latest")
        return "\n".join(parts)

    def _topic_dashboard(self) -> str:
        self._sources.append("engineering.dies")
        self._sources.append("maintenance.work_orders")
        self._sources.append("maintenance.manufacturing_orders")
        self._sources.append("master.machines")
        summary = self._query("""
            SELECT
                (SELECT COUNT(*) FROM engineering.dies WHERE status='active' AND is_active=1) as troqueles_activos,
                (SELECT COUNT(*) FROM engineering.dies WHERE is_active=1) as troqueles_total,
                (SELECT COUNT(*) FROM maintenance.work_orders WHERE status NOT IN ('completed','cancelled') AND is_active=1) as ots_abiertas,
                (SELECT COUNT(*) FROM engineering.dies WHERE next_maintenance_due < CAST(SYSDATETIME() AS DATE) AND status='active' AND is_active=1) as mto_vencido,
                (SELECT COUNT(*) FROM maintenance.manufacturing_orders WHERE status IN ('draft','active') AND is_active=1) as ofs_activas,
                (SELECT COUNT(*) FROM maintenance.stock_levels sl JOIN engineering.die_components dc ON dc.id=sl.component_def_id WHERE dc.min_stock_level>0 AND sl.available_quantity<dc.min_stock_level) as stock_alertas,
                (SELECT COUNT(*) FROM master.machines WHERE status='active' AND is_active=1) as maquinas_activas,
                (SELECT COUNT(*) FROM box00_adn.staff WHERE is_active=1) as empleados_activos
        """)
        parts = ["RESUMEN GENERAL PAVERBD:"]
        if summary:
            s = summary[0]
            parts.append(f"  Troqueles: {s.get('troqueles_activos', 0)} activos de {s.get('troqueles_total', 0)}")
            parts.append(f"  OTs abiertas: {s.get('ots_abiertas', 0)} ({s.get('mto_vencido', 0)} con mto. vencido)")
            parts.append(f"  OFs activas: {s.get('ofs_activas', 0)}")
            parts.append(f"  Alertas stock: {s.get('stock_alertas', 0)}")
            parts.append(f"  Maquinas activas: {s.get('maquinas_activas', 0)}")
            parts.append(f"  Empleados activos: {s.get('empleados_activos', 0)}")
        return "\n".join(parts)

    # ──────────────────────────────────────────────
    # HELPERS
    # ──────────────────────────────────────────────
    def _query(self, sql: str, params: Optional[tuple] = None) -> List[Dict]:
        """Ejecuta query con manejo de errores."""
        try:
            return self.db.execute_query(sql, params)
        except Exception as e:
            logger.warning("RAG query error: %s | SQL: %s", e, sql[:120])
            return []
