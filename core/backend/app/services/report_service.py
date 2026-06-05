"""Report Service — PaverBD
Genera informes Word (.docx) desde master.report_templates + datos SQL.
6 generadores: ot_summary, die_lifecycle, oee_monthly, ncr_report, iluo_operators, maintenance_sheet.

Migration 158.
"""
import io
import logging
from datetime import datetime
from typing import Dict, Any, List, Optional

from app.database import Database

logger = logging.getLogger(__name__)

try:
    from docx import Document
    from docx.shared import Inches, Pt, Cm, RGBColor
    from docx.enum.text import WD_ALIGN_PARAGRAPH
    from docx.enum.table import WD_TABLE_ALIGNMENT
    DOCX_AVAILABLE = True
except ImportError:
    DOCX_AVAILABLE = False


class ReportService:
    """Generates Word reports from DB-backed templates."""

    def __init__(self, db: Database):
        self.db = db

    # ── Public API ──────────────────────────────────────────────

    def list_templates(self) -> List[Dict[str, Any]]:
        """List all active report templates from master.report_templates."""
        rows = self.db.execute_query("""
            SELECT id, template_code, template_name, description,
                   content_type, category, parameters_schema, is_active
            FROM master.report_templates
            WHERE is_active = 1
            ORDER BY category, template_name
        """)
        return rows or []

    def generate(self, template_code: str, params: Dict[str, Any]) -> io.BytesIO:
        """Generate a Word report for the given template_code and params."""
        if not DOCX_AVAILABLE:
            raise RuntimeError("python-docx no instalado. Ejecutar: pip install python-docx")

        generators = {
            'ot_summary': self._gen_ot_summary,
            'die_lifecycle': self._gen_die_lifecycle,
            'oee_monthly': self._gen_oee_monthly,
            'ncr_report': self._gen_ncr_report,
            'iluo_operators': self._gen_iluo_operators,
            'maintenance_sheet': self._gen_maintenance_sheet,
        }
        gen = generators.get(template_code)
        if not gen:
            raise ValueError(f"Plantilla '{template_code}' no encontrada. Disponibles: {list(generators.keys())}")
        return gen(params)

    # ── Document helpers ────────────────────────────────────────

    def _create_doc(self, title: str) -> Document:
        """Create a new Document with Paver branding header."""
        doc = Document()
        # Header
        header = doc.sections[0].header
        hp = header.paragraphs[0]
        hp.alignment = WD_ALIGN_PARAGRAPH.CENTER
        run = hp.add_run("GRUPO PAVER")
        run.bold = True
        run.font.size = Pt(10)
        run.font.color.rgb = RGBColor(0, 51, 102)
        # Title
        heading = doc.add_heading(title, level=1)
        heading.alignment = WD_ALIGN_PARAGRAPH.CENTER
        # Metadata
        meta = doc.add_paragraph()
        meta.alignment = WD_ALIGN_PARAGRAPH.CENTER
        r = meta.add_run(f"Generado: {datetime.now().strftime('%d/%m/%Y %H:%M')}")
        r.font.size = Pt(9)
        r.font.color.rgb = RGBColor(100, 100, 100)
        doc.add_paragraph("")
        return doc

    def _add_section(self, doc: Document, title: str):
        """Add a section heading."""
        p = doc.add_paragraph()
        run = p.add_run(title)
        run.bold = True
        run.font.size = Pt(11)
        run.font.color.rgb = RGBColor(0, 51, 102)

    def _add_kv(self, doc: Document, key: str, value):
        """Add a key-value line."""
        p = doc.add_paragraph()
        rk = p.add_run(f"{key}: ")
        rk.bold = True
        rk.font.size = Pt(10)
        rv = p.add_run(str(value if value is not None else "-"))
        rv.font.size = Pt(10)

    def _add_table(self, doc: Document, headers: List[str], rows: List[list]):
        """Add a formatted table with headers."""
        table = doc.add_table(rows=1 + len(rows), cols=len(headers))
        table.style = 'Table Grid'
        table.alignment = WD_TABLE_ALIGNMENT.CENTER
        # Header
        for i, h in enumerate(headers):
            cell = table.rows[0].cells[i]
            cell.text = h
            for para in cell.paragraphs:
                for run in para.runs:
                    run.bold = True
                    run.font.size = Pt(9)
        # Data
        for r_idx, row_data in enumerate(rows):
            for c_idx, val in enumerate(row_data):
                cell = table.rows[r_idx + 1].cells[c_idx]
                cell.text = str(val if val is not None else "")
                for para in cell.paragraphs:
                    for run in para.runs:
                        run.font.size = Pt(9)
        return table

    def _add_footer(self, doc: Document):
        """Add standard footer."""
        doc.add_paragraph("")
        p = doc.add_paragraph()
        p.alignment = WD_ALIGN_PARAGRAPH.CENTER
        r = p.add_run("PaverBD \u2014 Sistema de Gesti\u00f3n Industrial")
        r.font.size = Pt(8)
        r.font.color.rgb = RGBColor(150, 150, 150)

    def _doc_to_bytes(self, doc: Document) -> io.BytesIO:
        """Save Document to BytesIO."""
        buf = io.BytesIO()
        doc.save(buf)
        buf.seek(0)
        return buf

    # ── Generators ──────────────────────────────────────────────

    def _gen_ot_summary(self, params: Dict[str, Any]) -> io.BytesIO:
        """Resumen de Orden de Trabajo."""
        order_id = params.get("order_id")
        if not order_id:
            raise ValueError("Falta parametro: order_id")

        # Order header
        order = self.db.execute_query("""
            SELECT po.id, po.order_code, po.status, po.priority,
                   po.planned_quantity, po.produced_quantity,
                   po.start_date, po.end_date,
                   p.name AS product_name,
                   d.die_code, m.machine_name
            FROM production.production_orders po
            LEFT JOIN engineering.products p ON p.id = po.product_id
            LEFT JOIN engineering.dies d ON d.id = po.die_id
            LEFT JOIN master.machines m ON m.id = po.machine_id
            WHERE po.id = ?
        """, [order_id])
        if not order:
            raise ValueError(f"Orden {order_id} no encontrada")
        o = order[0]

        doc = self._create_doc("RESUMEN ORDEN DE TRABAJO")
        self._add_kv(doc, "Codigo", o.get("order_code", "-"))
        self._add_kv(doc, "Estado", o.get("status", "-"))
        self._add_kv(doc, "Prioridad", o.get("priority", "-"))
        self._add_kv(doc, "Producto", o.get("product_name", "-"))
        self._add_kv(doc, "Troquel", o.get("die_code", "-"))
        self._add_kv(doc, "Maquina", o.get("machine_name", "-"))

        self._add_section(doc, "CANTIDADES")
        self._add_kv(doc, "Planificadas", o.get("planned_quantity", 0))
        self._add_kv(doc, "Producidas", o.get("produced_quantity", 0))
        self._add_kv(doc, "Inicio", str(o.get("start_date", "-"))[:10])
        self._add_kv(doc, "Fin", str(o.get("end_date", "-"))[:10])

        # Phases / runs
        runs = self.db.execute_query("""
            SELECT run_code, status, good_pieces, rejected_pieces,
                   start_time, end_time
            FROM production.production_runs
            WHERE order_id = ?
            ORDER BY start_time
        """, [order_id]) or []

        if runs:
            self._add_section(doc, "TIRADAS")
            run_rows = []
            for r in runs:
                run_rows.append([
                    r.get("run_code", ""),
                    r.get("status", ""),
                    r.get("good_pieces", 0),
                    r.get("rejected_pieces", 0),
                    str(r.get("start_time", ""))[:16],
                    str(r.get("end_time", ""))[:16],
                ])
            self._add_table(doc,
                ["Codigo", "Estado", "Buenas", "Rechazadas", "Inicio", "Fin"],
                run_rows)

        self._add_footer(doc)
        return self._doc_to_bytes(doc)

    def _gen_die_lifecycle(self, params: Dict[str, Any]) -> io.BytesIO:
        """Ciclo de Vida de Troquel."""
        die_id = params.get("die_id")
        if not die_id:
            raise ValueError("Falta parametro: die_id")

        die = self.db.execute_query("""
            SELECT d.id, d.die_code, d.die_name, d.die_type, d.status,
                   d.total_strokes, d.max_strokes,
                   d.manufactured_date, d.last_maintenance_date,
                   d.next_maintenance_date
            FROM engineering.dies d
            WHERE d.id = ?
        """, [die_id])
        if not die:
            raise ValueError(f"Troquel {die_id} no encontrado")
        d = die[0]

        doc = self._create_doc("CICLO DE VIDA DE TROQUEL")
        self._add_kv(doc, "Codigo", d.get("die_code", "-"))
        self._add_kv(doc, "Nombre", d.get("die_name", "-"))
        self._add_kv(doc, "Tipo", d.get("die_type", "-"))
        self._add_kv(doc, "Estado", d.get("status", "-"))
        self._add_kv(doc, "Golpes acumulados", f"{d.get('total_strokes', 0):,}")
        self._add_kv(doc, "Golpes maximos", f"{d.get('max_strokes', 0):,}")
        pct = 0
        if d.get("max_strokes") and d.get("total_strokes"):
            pct = round(d["total_strokes"] / d["max_strokes"] * 100, 1)
        self._add_kv(doc, "Desgaste", f"{pct}%")
        self._add_kv(doc, "Fabricado", str(d.get("manufactured_date", "-"))[:10])
        self._add_kv(doc, "Ultimo mantenimiento", str(d.get("last_maintenance_date", "-"))[:10])
        self._add_kv(doc, "Proximo mantenimiento", str(d.get("next_maintenance_date", "-"))[:10])

        # Maintenance history
        wos = self.db.execute_query("""
            SELECT wo.work_order_code, wo.wo_type, wo.status,
                   wo.created_at, wo.completed_at
            FROM gmao.work_orders wo
            WHERE wo.die_id = ?
            ORDER BY wo.created_at DESC
        """, [die_id]) or []

        if wos:
            self._add_section(doc, "HISTORIAL DE MANTENIMIENTO")
            wo_rows = []
            for w in wos:
                wo_rows.append([
                    w.get("work_order_code", ""),
                    w.get("wo_type", ""),
                    w.get("status", ""),
                    str(w.get("created_at", ""))[:10],
                    str(w.get("completed_at", ""))[:10],
                ])
            self._add_table(doc,
                ["OT", "Tipo", "Estado", "Creada", "Completada"],
                wo_rows)

        # Components
        comps = self.db.execute_query("""
            SELECT dc.position_code, dc.component_category, dc.component_name,
                   ci.instance_code, ci.status, ci.regrind_count
            FROM engineering.die_components dc
            LEFT JOIN engineering.component_instances ci
                ON ci.die_component_id = dc.id AND ci.is_active = 1 AND ci.status = 'installed'
            WHERE dc.die_id = ? AND dc.is_active = 1
            ORDER BY dc.position_code
        """, [die_id]) or []

        if comps:
            self._add_section(doc, "COMPONENTES ACTUALES")
            comp_rows = []
            for c in comps:
                comp_rows.append([
                    c.get("position_code", ""),
                    c.get("component_category", ""),
                    c.get("component_name", ""),
                    c.get("instance_code", "-"),
                    c.get("status", "-"),
                    c.get("regrind_count", 0),
                ])
            self._add_table(doc,
                ["Posicion", "Categoria", "Componente", "Instancia", "Estado", "Afilados"],
                comp_rows)

        self._add_footer(doc)
        return self._doc_to_bytes(doc)

    def _gen_oee_monthly(self, params: Dict[str, Any]) -> io.BytesIO:
        """OEE Mensual por Maquina."""
        machine_id = params.get("machine_id")
        year = params.get("year")
        month = params.get("month")
        if not machine_id or not year or not month:
            raise ValueError("Faltan parametros: machine_id, year, month")

        year = int(year)
        month = int(month)

        # Machine info
        machine = self.db.execute_query(
            "SELECT machine_name, machine_code FROM master.machines WHERE id = ?",
            [machine_id]
        )
        machine_name = machine[0].get("machine_name", "-") if machine else "-"
        machine_code = machine[0].get("machine_code", "-") if machine else "-"

        # OEE daily data for the month
        shifts = self.db.execute_query("""
            SELECT shift_date, shift_type,
                   availability_pct, performance_pct, quality_pct, oee_pct,
                   total_strokes, good_pieces, rejected_pieces,
                   planned_time_min, actual_run_time_min, downtime_min
            FROM telemetry.oee_shifts
            WHERE machine_id = ?
              AND YEAR(shift_date) = ?
              AND MONTH(shift_date) = ?
            ORDER BY shift_date, shift_type
        """, [machine_id, year, month]) or []

        doc = self._create_doc(f"OEE MENSUAL \u2014 {machine_name}")
        self._add_kv(doc, "Maquina", f"{machine_code} - {machine_name}")
        self._add_kv(doc, "Periodo", f"{month:02d}/{year}")

        if shifts:
            # Summary
            total_strokes = sum(s.get("total_strokes", 0) or 0 for s in shifts)
            total_good = sum(s.get("good_pieces", 0) or 0 for s in shifts)
            total_rejected = sum(s.get("rejected_pieces", 0) or 0 for s in shifts)
            avg_oee = sum(s.get("oee_pct", 0) or 0 for s in shifts) / len(shifts)
            avg_avail = sum(s.get("availability_pct", 0) or 0 for s in shifts) / len(shifts)
            avg_perf = sum(s.get("performance_pct", 0) or 0 for s in shifts) / len(shifts)
            avg_qual = sum(s.get("quality_pct", 0) or 0 for s in shifts) / len(shifts)

            self._add_section(doc, "RESUMEN")
            self._add_kv(doc, "Turnos registrados", len(shifts))
            self._add_kv(doc, "Golpes totales", f"{total_strokes:,}")
            self._add_kv(doc, "Piezas buenas", f"{total_good:,}")
            self._add_kv(doc, "Piezas rechazadas", f"{total_rejected:,}")
            self._add_kv(doc, "OEE medio", f"{avg_oee:.1f}%")
            self._add_kv(doc, "Disponibilidad media", f"{avg_avail:.1f}%")
            self._add_kv(doc, "Rendimiento medio", f"{avg_perf:.1f}%")
            self._add_kv(doc, "Calidad media", f"{avg_qual:.1f}%")

            self._add_section(doc, "DETALLE POR TURNO")
            shift_rows = []
            for s in shifts:
                shift_rows.append([
                    str(s.get("shift_date", ""))[:10],
                    s.get("shift_type", ""),
                    f"{s.get('oee_pct', 0):.1f}%",
                    f"{s.get('availability_pct', 0):.1f}%",
                    f"{s.get('performance_pct', 0):.1f}%",
                    f"{s.get('quality_pct', 0):.1f}%",
                    s.get("total_strokes", 0),
                ])
            self._add_table(doc,
                ["Fecha", "Turno", "OEE", "Disp.", "Rend.", "Cal.", "Golpes"],
                shift_rows)
        else:
            doc.add_paragraph("No hay datos OEE para el periodo seleccionado.")

        self._add_footer(doc)
        return self._doc_to_bytes(doc)

    def _gen_ncr_report(self, params: Dict[str, Any]) -> io.BytesIO:
        """Informe de No Conformidad."""
        nc_id = params.get("nc_id")
        if not nc_id:
            raise ValueError("Falta parametro: nc_id")

        nc = self.db.execute_query("""
            SELECT nc.id, nc.nc_code, nc.title, nc.description, nc.severity,
                   nc.status, nc.nc_type, nc.source,
                   nc.root_cause, nc.corrective_action, nc.preventive_action,
                   nc.cost_eur, nc.quantity_affected, nc.quantity_rejected,
                   nc.created_at, nc.closed_at,
                   nc.responsible_user_id,
                   c.customer_name,
                   p.name AS product_name
            FROM quality.nonconformances nc
            LEFT JOIN engineering.customers c ON c.id = nc.customer_id
            LEFT JOIN engineering.products p ON p.id = nc.product_id
            WHERE nc.id = ?
        """, [nc_id])
        if not nc:
            raise ValueError(f"No conformidad {nc_id} no encontrada")
        n = nc[0]

        doc = self._create_doc("INFORME DE NO CONFORMIDAD")
        self._add_kv(doc, "Codigo", n.get("nc_code", "-"))
        self._add_kv(doc, "Estado", n.get("status", "-"))
        self._add_kv(doc, "Severidad", n.get("severity", "-"))
        self._add_kv(doc, "Tipo", n.get("nc_type", "-"))
        self._add_kv(doc, "Origen", n.get("source", "-"))
        self._add_kv(doc, "Fecha apertura", str(n.get("created_at", "-"))[:10])
        self._add_kv(doc, "Fecha cierre", str(n.get("closed_at", "-"))[:10])

        self._add_section(doc, "CONTEXTO")
        self._add_kv(doc, "Cliente", n.get("customer_name", "-"))
        self._add_kv(doc, "Producto", n.get("product_name", "-"))
        self._add_kv(doc, "Cantidad afectada", n.get("quantity_affected", "-"))
        self._add_kv(doc, "Cantidad rechazada", n.get("quantity_rejected", "-"))

        self._add_section(doc, "DESCRIPCION")
        doc.add_paragraph(n.get("description") or "(Sin descripcion)")

        self._add_section(doc, "CAUSA RAIZ")
        doc.add_paragraph(n.get("root_cause") or "(Pendiente de analisis)")

        self._add_section(doc, "ACCION CORRECTIVA")
        doc.add_paragraph(n.get("corrective_action") or "(Pendiente)")

        self._add_section(doc, "ACCION PREVENTIVA")
        doc.add_paragraph(n.get("preventive_action") or "(Pendiente)")

        self._add_section(doc, "COSTE")
        self._add_kv(doc, "Coste total (EUR)", f"{n.get('cost_eur', 0):,.2f}")

        self._add_footer(doc)
        return self._doc_to_bytes(doc)

    def _gen_iluo_operators(self, params: Dict[str, Any]) -> io.BytesIO:
        """Cualificaciones ILUO."""
        department_id = params.get("department_id")
        company_id = params.get("company_id")

        # Build query with optional filters
        sql = """
            SELECT iq.operator_name, iq.position_name, iq.qualification_level,
                   iq.evaluated_at, iq.evaluator_name, iq.notes,
                   iq.status
            FROM rrhh.iluo_qualifications iq
            WHERE iq.is_active = 1
        """
        sql_params = []
        if department_id:
            sql += " AND iq.department_id = ?"
            sql_params.append(department_id)
        if company_id:
            sql += " AND iq.company_id = ?"
            sql_params.append(int(company_id))
        sql += " ORDER BY iq.operator_name, iq.position_name"

        rows = self.db.execute_query(sql, sql_params) or []

        doc = self._create_doc("MATRIZ ILUO \u2014 CUALIFICACIONES OPERARIOS")
        if department_id:
            self._add_kv(doc, "Departamento", department_id)
        if company_id:
            self._add_kv(doc, "Empresa", company_id)
        self._add_kv(doc, "Total registros", len(rows))

        if rows:
            self._add_section(doc, "CUALIFICACIONES")
            iluo_rows = []
            for r in rows:
                iluo_rows.append([
                    r.get("operator_name", ""),
                    r.get("position_name", ""),
                    r.get("qualification_level", ""),
                    r.get("status", ""),
                    str(r.get("evaluated_at", ""))[:10],
                    r.get("evaluator_name", ""),
                ])
            self._add_table(doc,
                ["Operario", "Puesto", "Nivel", "Estado", "Evaluado", "Evaluador"],
                iluo_rows)

            # Summary by level
            levels = {}
            for r in rows:
                lvl = r.get("qualification_level", "?")
                levels[lvl] = levels.get(lvl, 0) + 1
            self._add_section(doc, "RESUMEN POR NIVEL")
            level_rows = [[k, v] for k, v in sorted(levels.items())]
            self._add_table(doc, ["Nivel", "Cantidad"], level_rows)
        else:
            doc.add_paragraph("No se encontraron cualificaciones ILUO con los filtros especificados.")

        self._add_footer(doc)
        return self._doc_to_bytes(doc)

    def _gen_maintenance_sheet(self, params: Dict[str, Any]) -> io.BytesIO:
        """Hoja de Mantenimiento."""
        wo_id = params.get("work_order_id")
        if not wo_id:
            raise ValueError("Falta parametro: work_order_id")

        wo = self.db.execute_query("""
            SELECT wo.id, wo.work_order_code, wo.wo_type, wo.status,
                   wo.priority, wo.description,
                   wo.created_at, wo.started_at, wo.completed_at,
                   wo.estimated_hours, wo.actual_hours,
                   d.die_code, d.die_name,
                   m.machine_name, m.machine_code
            FROM gmao.work_orders wo
            LEFT JOIN engineering.dies d ON d.id = wo.die_id
            LEFT JOIN master.machines m ON m.id = wo.machine_id
            WHERE wo.id = ?
        """, [wo_id])
        if not wo:
            raise ValueError(f"OT {wo_id} no encontrada")
        w = wo[0]

        doc = self._create_doc("HOJA DE MANTENIMIENTO")
        self._add_kv(doc, "OT", w.get("work_order_code", "-"))
        self._add_kv(doc, "Tipo", w.get("wo_type", "-"))
        self._add_kv(doc, "Estado", w.get("status", "-"))
        self._add_kv(doc, "Prioridad", w.get("priority", "-"))
        self._add_kv(doc, "Troquel", f"{w.get('die_code', '')} - {w.get('die_name', '')}")
        self._add_kv(doc, "Maquina", f"{w.get('machine_code', '')} - {w.get('machine_name', '')}")
        self._add_kv(doc, "Creada", str(w.get("created_at", "-"))[:16])
        self._add_kv(doc, "Iniciada", str(w.get("started_at", "-"))[:16])
        self._add_kv(doc, "Completada", str(w.get("completed_at", "-"))[:16])
        self._add_kv(doc, "Horas estimadas", w.get("estimated_hours", "-"))
        self._add_kv(doc, "Horas reales", w.get("actual_hours", "-"))

        self._add_section(doc, "DESCRIPCION")
        doc.add_paragraph(w.get("description") or "(Sin descripcion)")

        # Operations
        ops = self.db.execute_query("""
            SELECT woo.operation_seq, woo.operation_type, woo.description,
                   woo.status, woo.duration_min, woo.technician_name
            FROM gmao.work_order_operations woo
            WHERE woo.work_order_id = ?
            ORDER BY woo.operation_seq
        """, [wo_id]) or []

        if ops:
            self._add_section(doc, "OPERACIONES REALIZADAS")
            op_rows = []
            for op in ops:
                op_rows.append([
                    op.get("operation_seq", ""),
                    op.get("operation_type", ""),
                    op.get("description", ""),
                    op.get("status", ""),
                    f"{op.get('duration_min', 0)} min",
                    op.get("technician_name", ""),
                ])
            self._add_table(doc,
                ["#", "Tipo", "Descripcion", "Estado", "Duracion", "Tecnico"],
                op_rows)

        # Components consumed
        comps = self.db.execute_query("""
            SELECT woc.action_type, woc.notes,
                   dc.position_code, dc.component_name,
                   ci_new.instance_code AS new_instance,
                   ci_old.instance_code AS old_instance
            FROM maintenance.work_order_components woc
            LEFT JOIN engineering.die_components dc ON dc.id = woc.die_component_id
            LEFT JOIN engineering.component_instances ci_new ON ci_new.id = woc.new_instance_id
            LEFT JOIN engineering.component_instances ci_old ON ci_old.id = woc.old_instance_id
            WHERE woc.work_order_id = ?
            ORDER BY woc.created_at
        """, [wo_id]) or []

        if comps:
            self._add_section(doc, "COMPONENTES")
            comp_rows = []
            for c in comps:
                comp_rows.append([
                    c.get("position_code", ""),
                    c.get("component_name", ""),
                    c.get("action_type", ""),
                    c.get("old_instance", "-"),
                    c.get("new_instance", "-"),
                    c.get("notes", ""),
                ])
            self._add_table(doc,
                ["Posicion", "Componente", "Accion", "Pieza Ret.", "Pieza Inst.", "Notas"],
                comp_rows)

        # Signature block
        doc.add_paragraph("")
        doc.add_paragraph("")
        sig_table = doc.add_table(rows=2, cols=3)
        for i, label in enumerate(["Tecnico", "Responsable Mto.", "Jefe Taller"]):
            sig_table.rows[0].cells[i].text = label
            sig_table.rows[1].cells[i].text = "\n\n\n___________________"
            for p in sig_table.rows[0].cells[i].paragraphs:
                for run in p.runs:
                    run.bold = True
                    run.font.size = Pt(9)

        self._add_footer(doc)
        return self._doc_to_bytes(doc)
