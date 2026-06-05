"""Rutas API para exportación de informes - PaverBD v27
Genera PDF y Excel desde datos KPI del GMAO.
Protegido por permisos de la Cúpula Cuántica."""
import io
import logging
from datetime import datetime
from typing import Optional
from uuid import UUID

from fastapi import APIRouter, Query, Depends
from fastapi.responses import StreamingResponse
from fpdf import FPDF
from openpyxl import Workbook
from openpyxl.styles import Font, PatternFill, Alignment, Border, Side
from openpyxl.utils import get_column_letter

from app.database import Database, get_db
from app.api.dependencies import get_current_user, require_security_level, rls_company_filter
from app.config import settings
from app.api.error_handler import handle_api_error
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)
router = APIRouter()

# Maximum rows allowed per Excel export to prevent massive exports
MAX_EXPORT_ROWS = getattr(settings, "MAX_EXPORT_ROWS", 10000)


@catch_api_errors
def _v(val, default=0):
    """Safe value: convierte None/Decimal a float/int para formateo."""
    if val is None:
        return default
    try:
        return float(val)
    except (TypeError, ValueError):
        return default


# ── Helpers ───────────────────────────────────────────────────────────────────


@catch_api_errors
def _fetch_mtbf_mttr(db: Database, current_user: dict, months: int) -> list:
    """Reutiliza la query de KPI MTBF/MTTR."""
    rls_sql, rls_params = rls_company_filter(current_user, "d.")
    sql = f"""
        WITH wo_completed AS (
            SELECT wo.die_id, wo.started_at, wo.completed_at,
                   DATEDIFF(HOUR, wo.started_at, wo.completed_at) AS repair_hours,
                   LAG(wo.completed_at) OVER (PARTITION BY wo.die_id ORDER BY wo.completed_at) AS prev_completed
            FROM maintenance.work_orders wo
            JOIN engineering.dies d ON d.id = wo.die_id
            WHERE wo.status = 'completed'
              AND wo.started_at IS NOT NULL AND wo.completed_at IS NOT NULL
              AND wo.completed_at >= DATEADD(MONTH, -?, SYSDATETIME())
              AND wo.is_active = 1 AND {rls_sql}
        )
        SELECT d.die_number, COUNT(wc.die_id) AS completed_wos,
               ISNULL(AVG(wc.repair_hours), 0) AS mttr_hours,
               ISNULL(AVG(CASE WHEN wc.prev_completed IS NOT NULL
                   THEN DATEDIFF(DAY, wc.prev_completed, wc.started_at) ELSE NULL END), 0) AS mtbf_days,
               ISNULL(SUM(wc.repair_hours), 0) AS total_downtime_hours,
               CASE WHEN COUNT(wc.die_id) > 0
                    THEN ROUND(100.0 - (CAST(SUM(wc.repair_hours) AS FLOAT) / (? * 24.0 * 30.0) * 100.0), 1)
                    ELSE 100.0 END AS availability_pct
        FROM engineering.dies d
        LEFT JOIN wo_completed wc ON wc.die_id = d.id
        WHERE d.is_active = 1 AND d.status = 'active'
        GROUP BY d.die_number
        ORDER BY completed_wos DESC, d.die_number
    """
    return db.execute_query(sql, [months] + rls_params + [months])


@catch_api_errors
def _fetch_cost_trends(db: Database, current_user: dict, months: int) -> list:
    """Reutiliza la query de KPI cost-trends."""
    rls_sql, rls_params = rls_company_filter(current_user, "d.")
    sql = f"""
        SELECT FORMAT(wo.completed_at, 'yyyy-MM') AS month,
               COUNT(*) AS completed_wos,
               ISNULL(SUM(wo.total_labor_hours), 0) AS total_labor_hours,
               ISNULL(SUM(wo.total_parts_cost), 0) AS total_parts_cost,
               ISNULL(SUM(wo.total_cost), 0) AS total_cost,
               ISNULL(AVG(wo.total_cost), 0) AS avg_cost_per_wo
        FROM maintenance.work_orders wo
        JOIN engineering.dies d ON d.id = wo.die_id
        WHERE wo.status = 'completed'
          AND wo.completed_at >= DATEADD(MONTH, -?, SYSDATETIME())
          AND wo.is_active = 1 AND {rls_sql}
        GROUP BY FORMAT(wo.completed_at, 'yyyy-MM')
        ORDER BY month
    """
    return db.execute_query(sql, [months] + rls_params)


@catch_api_errors
def _fetch_component_wear(db: Database, current_user: dict, die_id: Optional[UUID]) -> list:
    """Reutiliza la query de KPI component-wear."""
    rls_sql, rls_params = rls_company_filter(current_user, "d.")
    conditions = [rls_sql, "ci.is_active = 1", "ci.status NOT IN ('discarded')"]
    params = list(rls_params)
    if die_id:
        conditions.append("dc.die_id = ?")
        params.append(str(die_id))
    where = " AND ".join(conditions)
    sql = f"""
        SELECT ci.barcode_id, ci.status, ci.current_length_mm, ci.regrind_count,
               dc.position_code, dc.component_category,
               dc.nominal_length_mm, dc.minimum_safe_length_mm, dc.max_regrind_cycles,
               d.die_number,
               CASE WHEN dc.nominal_length_mm > dc.minimum_safe_length_mm
                    THEN ROUND((CAST(dc.nominal_length_mm - ci.current_length_mm AS FLOAT)
                         / NULLIF(dc.nominal_length_mm - dc.minimum_safe_length_mm, 0)) * 100, 1)
                    ELSE 0 END AS wear_pct,
               ISNULL(ci.current_length_mm - dc.minimum_safe_length_mm, 0) AS remaining_mm,
               ISNULL(dc.max_regrind_cycles - ci.regrind_count, 0) AS cycles_remaining,
               CASE
                   WHEN ci.current_length_mm <= dc.minimum_safe_length_mm THEN 'critical'
                   WHEN dc.nominal_length_mm > dc.minimum_safe_length_mm
                        AND (ci.current_length_mm - dc.minimum_safe_length_mm)
                            / NULLIF(dc.nominal_length_mm - dc.minimum_safe_length_mm, 0) < 0.2 THEN 'high'
                   WHEN dc.nominal_length_mm > dc.minimum_safe_length_mm
                        AND (ci.current_length_mm - dc.minimum_safe_length_mm)
                            / NULLIF(dc.nominal_length_mm - dc.minimum_safe_length_mm, 0) < 0.5 THEN 'medium'
                   ELSE 'low'
               END AS severity
        FROM engineering.component_instances ci
        JOIN engineering.die_components dc ON dc.id = ci.component_def_id
        JOIN engineering.dies d ON d.id = dc.die_id
        WHERE {where}
        ORDER BY wear_pct DESC
    """
    return db.execute_query(sql, params)


@catch_api_errors
def _fetch_wo_flow(db: Database, current_user: dict, months: int) -> dict:
    """Reutiliza la query de KPI wo-flow-stats."""
    rls_sql, rls_params = rls_company_filter(current_user, "d.")
    sql = f"""
        SELECT COUNT(*) AS total_wos,
               SUM(CASE WHEN wo.status = 'completed' THEN 1 ELSE 0 END) AS completed,
               SUM(CASE WHEN wo.status = 'cancelled' THEN 1 ELSE 0 END) AS cancelled,
               SUM(CASE WHEN wo.status IN ('draft','pending','assigned','in_progress','on_hold')
                   THEN 1 ELSE 0 END) AS in_flight,
               CASE WHEN COUNT(*) > 0
                    THEN ROUND(100.0 * SUM(CASE WHEN wo.status = 'completed' THEN 1 ELSE 0 END) / COUNT(*), 1)
                    ELSE 0 END AS completion_rate,
               AVG(CASE WHEN wo.completed_at IS NOT NULL AND wo.started_at IS NOT NULL
                   THEN CAST(DATEDIFF(HOUR, wo.started_at, wo.completed_at) AS FLOAT) ELSE NULL END) AS avg_mttr_hours,
               AVG(CASE WHEN wo.status = 'completed' THEN wo.total_cost ELSE NULL END) AS avg_cost,
               SUM(CASE WHEN wo.maintenance_type = 'preventive' THEN 1 ELSE 0 END) AS preventive_count,
               SUM(CASE WHEN wo.maintenance_type = 'corrective' THEN 1 ELSE 0 END) AS corrective_count,
               SUM(CASE WHEN wo.maintenance_type = 'predictive' THEN 1 ELSE 0 END) AS predictive_count
        FROM maintenance.work_orders wo
        JOIN engineering.dies d ON d.id = wo.die_id
        WHERE wo.created_at >= DATEADD(MONTH, -?, SYSDATETIME())
          AND wo.is_active = 1 AND {rls_sql}
    """
    result = db.execute_query(sql, [months] + rls_params)
    return result[0] if result else {}


# ── PDF Export ────────────────────────────────────────────────────────────────


class PaverPDF(FPDF):
    """PDF con estilo corporativo PaverBD."""

    @catch_api_errors
    def header(self):
        self.set_font("Helvetica", "B", 14)
        self.set_text_color(30, 58, 95)  # paver-blue
        self.cell(0, 10, "PaverBD - GMAO", new_x="LMARGIN", new_y="NEXT")
        self.set_font("Helvetica", "", 8)
        self.set_text_color(128, 128, 128)
        self.cell(0, 5, f"Generado: {datetime.now().strftime('%d/%m/%Y %H:%M')}",
                  new_x="LMARGIN", new_y="NEXT")
        self.line(10, self.get_y(), 200, self.get_y())
        self.ln(5)

    @catch_api_errors
    def footer(self):
        self.set_y(-15)
        self.set_font("Helvetica", "I", 8)
        self.set_text_color(128, 128, 128)
        self.cell(0, 10, f"Pagina {self.page_no()}/{{nb}} | Cupula Cuantica",
                  align="C")

    @catch_api_errors
    def section_title(self, title: str):
        self.set_font("Helvetica", "B", 11)
        self.set_text_color(30, 58, 95)
        self.cell(0, 8, title, new_x="LMARGIN", new_y="NEXT")
        self.ln(2)

    @catch_api_errors
    def table_header(self, headers: list, widths: list):
        self.set_font("Helvetica", "B", 8)
        self.set_fill_color(30, 58, 95)
        self.set_text_color(255, 255, 255)
        for h, w in zip(headers, widths):
            self.cell(w, 7, h, border=1, fill=True, align="C")
        self.ln()
        self.set_text_color(0, 0, 0)

    @catch_api_errors
    def table_row(self, values: list, widths: list, fill: bool = False):
        self.set_font("Helvetica", "", 8)
        if fill:
            self.set_fill_color(240, 240, 240)
        for v, w in zip(values, widths):
            self.cell(w, 6, str(v), border=1, fill=fill, align="C")
        self.ln()


@router.get("/pdf/kpi-report")
@handle_api_error
@catch_api_errors
def export_kpi_pdf(
    months: int = Query(6, ge=1, le=24),
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    """Exportar informe PDF completo de KPIs GMAO.
    Requiere nivel 3+ (supervisor)."""

    pdf = PaverPDF()
    pdf.alias_nb_pages()
    pdf.add_page()

    # Título informe
    pdf.set_font("Helvetica", "B", 16)
    pdf.set_text_color(30, 58, 95)
    pdf.cell(0, 12, f"Informe KPIs GMAO - Ultimos {months} meses",
             new_x="LMARGIN", new_y="NEXT", align="C")
    pdf.set_font("Helvetica", "", 9)
    pdf.set_text_color(80, 80, 80)
    pdf.cell(0, 6, f"Generado por: {current_user['full_name']} ({current_user['role_name']})",
             new_x="LMARGIN", new_y="NEXT", align="C")
    pdf.ln(8)

    # 1. Flujo de OTs
    flow = _fetch_wo_flow(db, current_user, months)
    pdf.section_title("1. Resumen de Ordenes de Trabajo")

    if flow:
        stats = [
            ("Total OTs", int(_v(flow.get("total_wos")))),
            ("Completadas", int(_v(flow.get("completed")))),
            ("En curso", int(_v(flow.get("in_flight")))),
            ("Canceladas", int(_v(flow.get("cancelled")))),
            ("Tasa completado", f"{_v(flow.get('completion_rate')):.1f}%"),
            ("MTTR promedio", f"{_v(flow.get('avg_mttr_hours')):.1f}h"),
            ("Coste medio", f"{_v(flow.get('avg_cost')):.2f} EUR"),
            ("Preventivas", int(_v(flow.get("preventive_count")))),
            ("Correctivas", int(_v(flow.get("corrective_count")))),
        ]
        pdf.set_font("Helvetica", "", 9)
        for label, value in stats:
            pdf.cell(55, 6, f"  {label}:", border=0)
            pdf.set_font("Helvetica", "B", 9)
            pdf.cell(35, 6, str(value), border=0, new_x="LMARGIN", new_y="NEXT")
            pdf.set_font("Helvetica", "", 9)
    pdf.ln(5)

    # 2. MTBF / MTTR por troquel
    mtbf_data = _fetch_mtbf_mttr(db, current_user, months)
    pdf.section_title("2. MTBF / MTTR por Troquel")

    if mtbf_data:
        headers = ["Troquel", "OTs Comp.", "MTTR (h)", "MTBF (dias)", "Downtime (h)", "Disp. %"]
        widths = [35, 25, 25, 30, 30, 25]
        pdf.table_header(headers, widths)
        for i, row in enumerate(mtbf_data[:20]):  # Max 20 filas
            pdf.table_row([
                row["die_number"],
                int(_v(row["completed_wos"])),
                f"{_v(row['mttr_hours']):.1f}",
                f"{_v(row['mtbf_days']):.0f}",
                f"{_v(row['total_downtime_hours']):.0f}",
                f"{_v(row['availability_pct']):.1f}",
            ], widths, fill=(i % 2 == 1))
    else:
        pdf.set_font("Helvetica", "I", 9)
        pdf.cell(0, 6, "Sin datos de mantenimiento en el periodo", new_x="LMARGIN", new_y="NEXT")
    pdf.ln(5)

    # 3. Tendencia de costes
    cost_data = _fetch_cost_trends(db, current_user, months)
    pdf.section_title("3. Tendencia de Costes Mensuales")

    if cost_data:
        headers = ["Mes", "OTs", "Horas labor", "Coste piezas", "Coste total", "Coste/OT"]
        widths = [25, 20, 30, 30, 30, 30]
        pdf.table_header(headers, widths)
        for i, row in enumerate(cost_data):
            pdf.table_row([
                row["month"],
                int(_v(row["completed_wos"])),
                f"{_v(row['total_labor_hours']):.1f}",
                f"{_v(row['total_parts_cost']):.2f}",
                f"{_v(row['total_cost']):.2f}",
                f"{_v(row['avg_cost_per_wo']):.2f}",
            ], widths, fill=(i % 2 == 1))
    else:
        pdf.set_font("Helvetica", "I", 9)
        pdf.cell(0, 6, "Sin datos de costes en el periodo", new_x="LMARGIN", new_y="NEXT")
    pdf.ln(5)

    # 4. Desgaste de componentes
    pdf.add_page()
    wear_data = _fetch_component_wear(db, current_user, die_id=None)
    pdf.section_title("4. Desgaste de Componentes")

    if wear_data:
        # Solo mostrar los mas criticos (top 30)
        headers = ["Barcode", "Troquel", "Posicion", "Desgaste %", "Restante mm", "Ciclos rest.", "Severidad"]
        widths = [30, 25, 22, 22, 25, 22, 22]
        pdf.table_header(headers, widths)
        for i, row in enumerate(wear_data[:30]):
            pdf.table_row([
                str(row.get("barcode_id") or "")[:12],
                row["die_number"],
                row["position_code"],
                f"{_v(row['wear_pct']):.1f}",
                f"{_v(row['remaining_mm']):.2f}",
                int(_v(row["cycles_remaining"])),
                row.get("severity", "low"),
            ], widths, fill=(i % 2 == 1))
    else:
        pdf.set_font("Helvetica", "I", 9)
        pdf.cell(0, 6, "Sin datos de desgaste", new_x="LMARGIN", new_y="NEXT")

    # Generar PDF en memoria
    buf = io.BytesIO(pdf.output())
    buf.seek(0)

    filename = f"KPI_GMAO_{datetime.now().strftime('%Y%m%d_%H%M')}.pdf"
    return StreamingResponse(
        buf,
        media_type="application/pdf",
        headers={"Content-Disposition": f'attachment; filename="{filename}"'},
    )


# ── Excel Export ──────────────────────────────────────────────────────────────


@catch_api_errors
def _style_header_row(ws, row: int, col_count: int):
    """Aplica estilo corporativo a la fila de headers."""
    header_font = Font(name="Calibri", bold=True, color="FFFFFF", size=10)
    header_fill = PatternFill(start_color="1E3A5F", end_color="1E3A5F", fill_type="solid")
    header_align = Alignment(horizontal="center", vertical="center")
    thin_border = Border(
        left=Side(style="thin"),
        right=Side(style="thin"),
        top=Side(style="thin"),
        bottom=Side(style="thin"),
    )
    for col in range(1, col_count + 1):
        cell = ws.cell(row=row, column=col)
        cell.font = header_font
        cell.fill = header_fill
        cell.alignment = header_align
        cell.border = thin_border


@catch_api_errors
def _auto_width(ws):
    """Ajusta ancho de columnas al contenido."""
    for col in ws.columns:
        max_length = 0
        column_letter = get_column_letter(col[0].column)
        for cell in col:
            try:
                if cell.value:
                    max_length = max(max_length, len(str(cell.value)))
            except (TypeError, ValueError, AttributeError) as e:
                logger.debug("Cell value conversion error: %s", str(e))
            except Exception as e:
                logger.warning("Export cleanup error: %s", str(e))
        ws.column_dimensions[column_letter].width = min(max_length + 3, 30)


@router.get("/excel/kpi-report")
@handle_api_error
@catch_api_errors
def export_kpi_excel(
    months: int = Query(6, ge=1, le=24),
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    """Exportar informe Excel completo de KPIs GMAO.
    Requiere nivel 3+ (supervisor). Genera libro con 4 hojas."""

    wb = Workbook()
    alt_fill = PatternFill(start_color="F0F0F0", end_color="F0F0F0", fill_type="solid")
    num_fmt_2dec = "#,##0.00"
    num_fmt_1dec = "#,##0.0"

    # ── Hoja 1: Flujo OTs ─────────────────────────────────────────────────
    ws1 = wb.active
    ws1.title = "Flujo OTs"
    flow = _fetch_wo_flow(db, current_user, months)

    ws1.cell(row=1, column=1, value="Informe KPIs GMAO").font = Font(bold=True, size=14, color="1E3A5F")
    ws1.cell(row=2, column=1, value=f"Periodo: ultimos {months} meses")
    ws1.cell(row=3, column=1, value=f"Generado: {datetime.now().strftime('%d/%m/%Y %H:%M')}")
    ws1.cell(row=4, column=1, value=f"Usuario: {current_user['full_name']} ({current_user['role_name']})")

    if flow:
        stats = [
            ("Metrica", "Valor"),
            ("Total OTs", int(_v(flow.get("total_wos")))),
            ("Completadas", int(_v(flow.get("completed")))),
            ("En curso", int(_v(flow.get("in_flight")))),
            ("Canceladas", int(_v(flow.get("cancelled")))),
            ("Tasa completado (%)", _v(flow.get("completion_rate"))),
            ("MTTR promedio (h)", _v(flow.get("avg_mttr_hours"))),
            ("Coste medio (EUR)", _v(flow.get("avg_cost"))),
            ("Preventivas", int(_v(flow.get("preventive_count")))),
            ("Correctivas", int(_v(flow.get("corrective_count")))),
            ("Predictivas", int(_v(flow.get("predictive_count")))),
        ]
        for r, (label, val) in enumerate(stats, start=6):
            ws1.cell(row=r, column=1, value=label)
            ws1.cell(row=r, column=2, value=val)
        _style_header_row(ws1, 6, 2)
    _auto_width(ws1)

    # ── Hoja 2: MTBF / MTTR ──────────────────────────────────────────────
    ws2 = wb.create_sheet("MTBF-MTTR")
    mtbf_data = _fetch_mtbf_mttr(db, current_user, months)

    headers = ["Troquel", "OTs Completadas", "MTTR (h)", "MTBF (dias)",
               "Downtime total (h)", "Disponibilidad (%)"]
    for c, h in enumerate(headers, 1):
        ws2.cell(row=1, column=c, value=h)
    _style_header_row(ws2, 1, len(headers))

    for r, row in enumerate(mtbf_data, start=2):
        ws2.cell(row=r, column=1, value=row["die_number"])
        ws2.cell(row=r, column=2, value=row["completed_wos"])
        ws2.cell(row=r, column=3, value=row["mttr_hours"]).number_format = num_fmt_1dec
        ws2.cell(row=r, column=4, value=row["mtbf_days"]).number_format = num_fmt_1dec
        ws2.cell(row=r, column=5, value=row["total_downtime_hours"]).number_format = num_fmt_1dec
        ws2.cell(row=r, column=6, value=row["availability_pct"]).number_format = num_fmt_1dec
        if r % 2 == 0:
            for c in range(1, len(headers) + 1):
                ws2.cell(row=r, column=c).fill = alt_fill
    _auto_width(ws2)

    # ── Hoja 3: Costes ───────────────────────────────────────────────────
    ws3 = wb.create_sheet("Costes")
    cost_data = _fetch_cost_trends(db, current_user, months)

    headers = ["Mes", "OTs Completadas", "Horas labor", "Coste piezas (EUR)",
               "Coste total (EUR)", "Coste/OT (EUR)"]
    for c, h in enumerate(headers, 1):
        ws3.cell(row=1, column=c, value=h)
    _style_header_row(ws3, 1, len(headers))

    for r, row in enumerate(cost_data, start=2):
        ws3.cell(row=r, column=1, value=row["month"])
        ws3.cell(row=r, column=2, value=row["completed_wos"])
        ws3.cell(row=r, column=3, value=row["total_labor_hours"]).number_format = num_fmt_1dec
        ws3.cell(row=r, column=4, value=row["total_parts_cost"]).number_format = num_fmt_2dec
        ws3.cell(row=r, column=5, value=row["total_cost"]).number_format = num_fmt_2dec
        ws3.cell(row=r, column=6, value=row["avg_cost_per_wo"]).number_format = num_fmt_2dec
        if r % 2 == 0:
            for c in range(1, len(headers) + 1):
                ws3.cell(row=r, column=c).fill = alt_fill
    _auto_width(ws3)

    # ── Hoja 4: Desgaste ─────────────────────────────────────────────────
    ws4 = wb.create_sheet("Desgaste")
    wear_data = _fetch_component_wear(db, current_user, die_id=None)

    headers = ["Barcode", "Troquel", "Posicion", "Categoria", "Estado",
               "Long. actual (mm)", "Long. nominal (mm)", "Minimo (mm)",
               "Desgaste (%)", "Restante (mm)", "Rectificados", "Max ciclos",
               "Ciclos restantes", "Severidad"]
    for c, h in enumerate(headers, 1):
        ws4.cell(row=1, column=c, value=h)
    _style_header_row(ws4, 1, len(headers))

    # Colores por severidad
    sev_fills = {
        "critical": PatternFill(start_color="FFCCCC", end_color="FFCCCC", fill_type="solid"),
        "high": PatternFill(start_color="FFE0CC", end_color="FFE0CC", fill_type="solid"),
        "medium": PatternFill(start_color="FFFFCC", end_color="FFFFCC", fill_type="solid"),
        "low": PatternFill(start_color="CCFFCC", end_color="CCFFCC", fill_type="solid"),
    }

    for r, row in enumerate(wear_data, start=2):
        ws4.cell(row=r, column=1, value=str(row.get("barcode_id", "")))
        ws4.cell(row=r, column=2, value=row["die_number"])
        ws4.cell(row=r, column=3, value=row["position_code"])
        ws4.cell(row=r, column=4, value=row["component_category"])
        ws4.cell(row=r, column=5, value=row["status"])
        ws4.cell(row=r, column=6, value=row["current_length_mm"]).number_format = num_fmt_2dec
        ws4.cell(row=r, column=7, value=row["nominal_length_mm"]).number_format = num_fmt_2dec
        ws4.cell(row=r, column=8, value=row["minimum_safe_length_mm"]).number_format = num_fmt_2dec
        ws4.cell(row=r, column=9, value=row["wear_pct"]).number_format = num_fmt_1dec
        ws4.cell(row=r, column=10, value=row["remaining_mm"]).number_format = num_fmt_2dec
        ws4.cell(row=r, column=11, value=row["regrind_count"])
        ws4.cell(row=r, column=12, value=row["max_regrind_cycles"])
        ws4.cell(row=r, column=13, value=row["cycles_remaining"])
        sev = row.get("severity", "low")
        ws4.cell(row=r, column=14, value=sev)

        # Colorear fila por severidad
        fill = sev_fills.get(sev)
        if fill:
            for c in range(1, len(headers) + 1):
                ws4.cell(row=r, column=c).fill = fill

    _auto_width(ws4)

    # Generar Excel en memoria
    buf = io.BytesIO()
    wb.save(buf)
    buf.seek(0)

    filename = f"KPI_GMAO_{datetime.now().strftime('%Y%m%d_%H%M')}.xlsx"
    return StreamingResponse(
        buf,
        media_type="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
        headers={"Content-Disposition": f'attachment; filename="{filename}"'},
    )


# ── Excel Exports — Listados ─────────────────────────────────────────────────


@router.get("/excel/dies")
@handle_api_error
@catch_api_errors
def export_dies_excel(
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    """Exportar listado de troqueles a Excel. Requiere nivel 3+."""
    rls_sql, rls_params = rls_company_filter(current_user, "d.")

    sql_dies_export = (
        "SELECT TOP " + str(int(MAX_EXPORT_ROWS)) + " d.die_number, d.description, d.status, d.die_type,"
        " d.num_cavities, d.total_strokes, d.last_maintenance_date,"
        " d.next_maintenance_due, d.location,"
        " CONCAT(s.first_name, ' ', s.last_name) AS responsible"
        " FROM engineering.dies d"
        " LEFT JOIN box00_adn.staff s ON s.id = d.responsible_id"
        " WHERE d.is_active = 1 AND " + rls_sql +
        " ORDER BY d.die_number"
    )
    rows = db.execute_query(sql_dies_export, rls_params)

    wb = Workbook()
    ws = wb.active
    ws.title = "Troqueles"

    headers = ["Troquel", "Descripcion", "Estado", "Tipo", "Cavidades",
               "Golpes totales", "Ultimo mto.", "Proximo mto.", "Ubicacion", "Responsable"]
    for c, h in enumerate(headers, 1):
        ws.cell(row=1, column=c, value=h)
    _style_header_row(ws, 1, len(headers))

    alt_fill = PatternFill(start_color="F0F0F0", end_color="F0F0F0", fill_type="solid")
    for r, row in enumerate(rows, start=2):
        ws.cell(row=r, column=1, value=row.get("die_number"))
        ws.cell(row=r, column=2, value=row.get("description"))
        ws.cell(row=r, column=3, value=row.get("status"))
        ws.cell(row=r, column=4, value=row.get("die_type"))
        ws.cell(row=r, column=5, value=row.get("num_cavities"))
        ws.cell(row=r, column=6, value=row.get("total_strokes"))
        ws.cell(row=r, column=7, value=str(row.get("last_maintenance_date") or ""))
        ws.cell(row=r, column=8, value=str(row.get("next_maintenance_due") or ""))
        ws.cell(row=r, column=9, value=row.get("location"))
        ws.cell(row=r, column=10, value=row.get("responsible"))
        if r % 2 == 0:
            for c in range(1, len(headers) + 1):
                ws.cell(row=r, column=c).fill = alt_fill
    _auto_width(ws)

    buf = io.BytesIO()
    wb.save(buf)
    buf.seek(0)

    filename = f"Dies_{datetime.now().strftime('%Y%m%d_%H%M')}.xlsx"
    return StreamingResponse(
        buf,
        media_type="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
        headers={"Content-Disposition": f'attachment; filename="{filename}"'},
    )


@router.get("/excel/work-orders")
@handle_api_error
@catch_api_errors
def export_work_orders_excel(
    months: int = Query(6, ge=1, le=36),
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    """Exportar listado de ordenes de trabajo a Excel. Requiere nivel 3+."""
    rls_sql, rls_params = rls_company_filter(current_user, "d.")

    _sql_wo = (
        "SELECT TOP " + str(int(MAX_EXPORT_ROWS)) +
        " wo.wo_number, wo.description, wo.status, wo.priority,"
        " wo.maintenance_type, d.die_number,"
        " wo.created_at, wo.started_at, wo.completed_at,"
        " wo.total_labor_hours, wo.total_parts_cost, wo.total_cost,"
        " CONCAT(s.first_name, ' ', s.last_name) AS assigned_to"
        " FROM maintenance.work_orders wo"
        " JOIN engineering.dies d ON d.id = wo.die_id"
        " LEFT JOIN box00_adn.staff s ON s.id = wo.assigned_to"
        " WHERE wo.is_active = 1"
        " AND wo.created_at >= DATEADD(MONTH, -?, SYSDATETIME())"
        " AND " + rls_sql +
        " ORDER BY wo.created_at DESC"
    )
    rows = db.execute_query(_sql_wo, [months] + rls_params)

    wb = Workbook()
    ws = wb.active
    ws.title = "Ordenes de Trabajo"

    headers = ["OT", "Descripcion", "Estado", "Prioridad", "Tipo mto.",
               "Troquel", "Creada", "Iniciada", "Completada",
               "Horas labor", "Coste piezas", "Coste total", "Asignado a"]
    for c, h in enumerate(headers, 1):
        ws.cell(row=1, column=c, value=h)
    _style_header_row(ws, 1, len(headers))

    alt_fill = PatternFill(start_color="F0F0F0", end_color="F0F0F0", fill_type="solid")
    num_fmt_2dec = "#,##0.00"
    num_fmt_1dec = "#,##0.0"
    for r, row in enumerate(rows, start=2):
        ws.cell(row=r, column=1, value=row.get("wo_number"))
        ws.cell(row=r, column=2, value=row.get("description"))
        ws.cell(row=r, column=3, value=row.get("status"))
        ws.cell(row=r, column=4, value=row.get("priority"))
        ws.cell(row=r, column=5, value=row.get("maintenance_type"))
        ws.cell(row=r, column=6, value=row.get("die_number"))
        ws.cell(row=r, column=7, value=str(row.get("created_at") or ""))
        ws.cell(row=r, column=8, value=str(row.get("started_at") or ""))
        ws.cell(row=r, column=9, value=str(row.get("completed_at") or ""))
        ws.cell(row=r, column=10, value=row.get("total_labor_hours")).number_format = num_fmt_1dec
        ws.cell(row=r, column=11, value=row.get("total_parts_cost")).number_format = num_fmt_2dec
        ws.cell(row=r, column=12, value=row.get("total_cost")).number_format = num_fmt_2dec
        ws.cell(row=r, column=13, value=row.get("assigned_to"))
        if r % 2 == 0:
            for c in range(1, len(headers) + 1):
                ws.cell(row=r, column=c).fill = alt_fill
    _auto_width(ws)

    buf = io.BytesIO()
    wb.save(buf)
    buf.seek(0)

    filename = f"WorkOrders_{datetime.now().strftime('%Y%m%d_%H%M')}.xlsx"
    return StreamingResponse(
        buf,
        media_type="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
        headers={"Content-Disposition": f'attachment; filename="{filename}"'},
    )


@router.get("/excel/stock")
@handle_api_error
@catch_api_errors
def export_stock_excel(
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    """Exportar niveles de stock a Excel. Requiere nivel 3+."""
    rls_sql, rls_params = rls_company_filter(current_user, "d.")

    _sql_stock = (
        "SELECT TOP " + str(int(MAX_EXPORT_ROWS)) +
        " dc.position_code, dc.component_category, d.die_number,"
        " sl.available_quantity, sl.reserved_quantity, sl.on_order_quantity,"
        " dc.min_stock_level, dc.reorder_quantity, dc.unit_cost_eur,"
        " CASE WHEN dc.min_stock_level > 0 AND sl.available_quantity <= 0 THEN 'critico'"
        " WHEN dc.min_stock_level > 0 AND sl.available_quantity <= dc.min_stock_level * 0.5 THEN 'alto'"
        " WHEN dc.min_stock_level > 0 AND sl.available_quantity <= dc.min_stock_level THEN 'medio'"
        " ELSE 'ok' END AS alerta"
        " FROM maintenance.stock_levels sl"
        " JOIN engineering.die_components dc ON dc.id = sl.component_def_id"
        " JOIN engineering.dies d ON d.id = dc.die_id"
        " WHERE dc.is_active = 1 AND " + rls_sql +
        " ORDER BY"
        " CASE WHEN dc.min_stock_level > 0 AND sl.available_quantity <= 0 THEN 0"
        " WHEN dc.min_stock_level > 0 AND sl.available_quantity <= dc.min_stock_level THEN 1"
        " ELSE 2 END,"
        " d.die_number, dc.position_code"
    )
    rows = db.execute_query(_sql_stock, rls_params)

    wb = Workbook()
    ws = wb.active
    ws.title = "Stock"

    headers = ["Posicion", "Categoria", "Troquel", "Disponible", "Reservado",
               "En pedido", "Stock minimo", "Cant. reposicion", "Coste unit. (EUR)", "Alerta"]
    for c, h in enumerate(headers, 1):
        ws.cell(row=1, column=c, value=h)
    _style_header_row(ws, 1, len(headers))

    sev_fills = {
        "critico": PatternFill(start_color="FFCCCC", end_color="FFCCCC", fill_type="solid"),
        "alto": PatternFill(start_color="FFE0CC", end_color="FFE0CC", fill_type="solid"),
        "medio": PatternFill(start_color="FFFFCC", end_color="FFFFCC", fill_type="solid"),
    }
    num_fmt_2dec = "#,##0.00"
    for r, row in enumerate(rows, start=2):
        ws.cell(row=r, column=1, value=row.get("position_code"))
        ws.cell(row=r, column=2, value=row.get("component_category"))
        ws.cell(row=r, column=3, value=row.get("die_number"))
        ws.cell(row=r, column=4, value=row.get("available_quantity"))
        ws.cell(row=r, column=5, value=row.get("reserved_quantity"))
        ws.cell(row=r, column=6, value=row.get("on_order_quantity"))
        ws.cell(row=r, column=7, value=row.get("min_stock_level"))
        ws.cell(row=r, column=8, value=row.get("reorder_quantity"))
        ws.cell(row=r, column=9, value=row.get("unit_cost_eur")).number_format = num_fmt_2dec
        alerta = row.get("alerta", "ok")
        ws.cell(row=r, column=10, value=alerta)
        fill = sev_fills.get(alerta)
        if fill:
            for c in range(1, len(headers) + 1):
                ws.cell(row=r, column=c).fill = fill
    _auto_width(ws)

    buf = io.BytesIO()
    wb.save(buf)
    buf.seek(0)

    filename = f"Stock_{datetime.now().strftime('%Y%m%d_%H%M')}.xlsx"
    return StreamingResponse(
        buf,
        media_type="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
        headers={"Content-Disposition": f'attachment; filename="{filename}"'},
    )
