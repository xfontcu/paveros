"""Report Generator Service - PaverBD
Genera informes Word (.docx) y PDF desde plantillas + datos SQL.
Usa python-docx para Word, y weasyprint/reportlab para PDF.

Migración 099: Sistema de plantillas de informes.
"""
import os
import json
import time
import logging
from typing import Optional, Dict, Any, List
from datetime import datetime
from pathlib import Path
from app.database import Database

logger = logging.getLogger(__name__)

REPORTS_DIR = os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(__file__))), "storage", "reports")
os.makedirs(REPORTS_DIR, exist_ok=True)


def generate_report(
    db: Database,
    template_id: str,
    parameters: Dict[str, Any],
    generated_by: Optional[str] = None,
) -> Dict[str, Any]:
    """Genera un informe desde una plantilla.

    Returns dict con file_path, file_size, generation_time_ms, status.
    """
    start = time.time()

    # Obtener plantilla
    tmpl = db.execute_query(
        "SELECT * FROM docvault.report_templates WHERE id = ? AND is_active = 1",
        [template_id],
    )
    if not tmpl:
        return {"error": "Plantilla no encontrada", "status": "failed"}
    tmpl = tmpl[0]

    template_code = tmpl["template_code"]
    output_format = tmpl["output_format"]
    sql_query = tmpl.get("sql_query")

    # Ejecutar SQL con parámetros
    data_rows = []
    if sql_query:
        try:
            # Reemplazar @params en la query
            query = sql_query
            params = []
            for key, value in parameters.items():
                placeholder = f"@{key}"
                if placeholder in query:
                    query = query.replace(placeholder, "?")
                    params.append(value)
            data_rows = db.execute_query(query, params)
        except Exception as e:
            logger.error(f"Error ejecutando SQL de plantilla {template_code}: {e}")
            return {"error": f"Error SQL: {str(e)}", "status": "failed"}

    # Generar archivo
    timestamp = datetime.now().strftime("%Y%m%d_%H%M%S")
    filename = f"{template_code}_{timestamp}.{output_format}"
    filepath = os.path.join(REPORTS_DIR, filename)

    try:
        if output_format == "docx":
            _generate_docx(filepath, tmpl, data_rows, parameters)
        elif output_format == "pdf":
            _generate_pdf_simple(filepath, tmpl, data_rows, parameters)
        elif output_format == "xlsx":
            _generate_xlsx(filepath, tmpl, data_rows, parameters)
        elif output_format == "html":
            _generate_html(filepath, tmpl, data_rows, parameters)
        else:
            return {"error": f"Formato no soportado: {output_format}", "status": "failed"}
    except Exception as e:
        logger.error(f"Error generando informe {template_code}: {e}")
        _save_report_record(db, template_id, filename, filepath, 0, parameters, "failed", str(e), generated_by, int((time.time() - start) * 1000))
        return {"error": str(e), "status": "failed"}

    file_size = os.path.getsize(filepath) if os.path.exists(filepath) else 0
    gen_time = int((time.time() - start) * 1000)

    # Registrar en BD
    _save_report_record(db, template_id, filename, filepath, file_size, parameters, "completed", None, generated_by, gen_time)

    return {
        "status": "completed",
        "file_path": filepath,
        "filename": filename,
        "file_size_bytes": file_size,
        "generation_time_ms": gen_time,
        "rows_processed": len(data_rows),
    }


def _save_report_record(db, template_id, title, filepath, size, params, status, error, generated_by, gen_time):
    try:
        db.execute_non_query("""
            INSERT INTO docvault.generated_reports
                (template_id, report_title, file_path, file_size_bytes,
                 parameters_used, generation_status, generation_time_ms,
                 error_message, generated_by)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
        """, [
            template_id, title, filepath, size,
            json.dumps(params, ensure_ascii=False, default=str),
            status, gen_time, error, generated_by,
        ])
    except Exception as e:
        logger.error(f"Error registrando informe: {e}")


def _generate_docx(filepath: str, tmpl: dict, rows: list, params: dict):
    """Genera un documento Word (.docx)."""
    try:
        from docx import Document
        from docx.shared import Inches, Pt, RGBColor
        from docx.enum.text import WD_ALIGN_PARAGRAPH
        from docx.enum.table import WD_TABLE_ALIGNMENT
    except ImportError:
        # Fallback si python-docx no está instalado
        _generate_docx_simple(filepath, tmpl, rows, params)
        return

    doc = Document()

    # Estilo título
    title = doc.add_heading(tmpl["template_name"], level=1)
    title.alignment = WD_ALIGN_PARAGRAPH.CENTER

    # Metadata
    doc.add_paragraph(f"Generado: {datetime.now().strftime('%d/%m/%Y %H:%M')}")
    doc.add_paragraph(f"Plantilla: {tmpl['template_code']}")
    if params:
        doc.add_paragraph(f"Parámetros: {json.dumps(params, ensure_ascii=False, default=str)}")
    doc.add_paragraph("")

    # Datos en tabla
    if rows:
        columns = list(rows[0].keys())
        # Limitar a 8 columnas max por legibilidad
        visible_cols = columns[:8]

        table = doc.add_table(rows=1, cols=len(visible_cols))
        table.style = "Table Grid"
        table.alignment = WD_TABLE_ALIGNMENT.CENTER

        # Header
        for i, col in enumerate(visible_cols):
            cell = table.rows[0].cells[i]
            cell.text = col.replace("_", " ").title()
            for paragraph in cell.paragraphs:
                for run in paragraph.runs:
                    run.bold = True
                    run.font.size = Pt(9)

        # Data rows
        for row in rows:
            row_cells = table.add_row().cells
            for i, col in enumerate(visible_cols):
                val = row.get(col, "")
                if val is None:
                    val = ""
                elif isinstance(val, (int, float)):
                    val = str(round(val, 2) if isinstance(val, float) else val)
                else:
                    val = str(val)[:100]  # Truncar valores largos
                row_cells[i].text = val
                for paragraph in row_cells[i].paragraphs:
                    for run in paragraph.runs:
                        run.font.size = Pt(8)

        doc.add_paragraph(f"\nTotal registros: {len(rows)}")
    else:
        doc.add_paragraph("No se encontraron datos para los parámetros especificados.")

    # Footer
    doc.add_paragraph("")
    footer = doc.add_paragraph("PaverBD — Sistema de Gestión Industrial")
    footer.alignment = WD_ALIGN_PARAGRAPH.CENTER

    doc.save(filepath)


def _generate_docx_simple(filepath: str, tmpl: dict, rows: list, params: dict):
    """Fallback sin python-docx: genera HTML simple renombrado."""
    _generate_html(filepath.replace(".docx", ".html"), tmpl, rows, params)
    # Copiar como .docx (Word puede abrir HTML)
    import shutil
    html_path = filepath.replace(".docx", ".html")
    if os.path.exists(html_path):
        shutil.copy2(html_path, filepath)


def _generate_pdf_simple(filepath: str, tmpl: dict, rows: list, params: dict):
    """Genera PDF simple. Usa reportlab si disponible, sino HTML."""
    try:
        from reportlab.lib.pagesizes import A4
        from reportlab.lib import colors
        from reportlab.lib.units import cm
        from reportlab.platypus import SimpleDocTemplate, Table, TableStyle, Paragraph, Spacer
        from reportlab.lib.styles import getSampleStyleSheet

        doc = SimpleDocTemplate(filepath, pagesize=A4)
        styles = getSampleStyleSheet()
        elements = []

        # Título
        elements.append(Paragraph(tmpl["template_name"], styles["Title"]))
        elements.append(Spacer(1, 0.5 * cm))
        elements.append(Paragraph(f"Generado: {datetime.now().strftime('%d/%m/%Y %H:%M')}", styles["Normal"]))
        elements.append(Spacer(1, 1 * cm))

        if rows:
            columns = list(rows[0].keys())[:6]  # Max 6 columns for PDF
            table_data = [columns]
            for row in rows[:100]:  # Max 100 rows
                table_data.append([str(row.get(c, ""))[:50] for c in columns])

            t = Table(table_data)
            t.setStyle(TableStyle([
                ("BACKGROUND", (0, 0), (-1, 0), colors.grey),
                ("TEXTCOLOR", (0, 0), (-1, 0), colors.whitesmoke),
                ("FONTSIZE", (0, 0), (-1, -1), 7),
                ("GRID", (0, 0), (-1, -1), 0.5, colors.black),
                ("ALIGN", (0, 0), (-1, -1), "LEFT"),
            ]))
            elements.append(t)
            elements.append(Spacer(1, 0.5 * cm))
            elements.append(Paragraph(f"Total: {len(rows)} registros", styles["Normal"]))
        else:
            elements.append(Paragraph("Sin datos.", styles["Normal"]))

        doc.build(elements)
    except ImportError:
        # Fallback: generar HTML como PDF
        _generate_html(filepath.replace(".pdf", ".html"), tmpl, rows, params)


def _generate_xlsx(filepath: str, tmpl: dict, rows: list, params: dict):
    """Genera Excel usando openpyxl."""
    try:
        from openpyxl import Workbook
        from openpyxl.styles import Font, PatternFill

        wb = Workbook()
        ws = wb.active
        ws.title = tmpl["template_code"][:31]

        if rows:
            columns = list(rows[0].keys())
            # Headers
            for col_idx, col_name in enumerate(columns, 1):
                cell = ws.cell(row=1, column=col_idx, value=col_name.replace("_", " ").title())
                cell.font = Font(bold=True, size=10)
                cell.fill = PatternFill(start_color="4472C4", end_color="4472C4", fill_type="solid")
                cell.font = Font(bold=True, size=10, color="FFFFFF")

            # Data
            for row_idx, row in enumerate(rows, 2):
                for col_idx, col_name in enumerate(columns, 1):
                    val = row.get(col_name)
                    ws.cell(row=row_idx, column=col_idx, value=val)

        wb.save(filepath)
    except ImportError:
        logger.error("openpyxl no instalado para generar XLSX")


def _generate_html(filepath: str, tmpl: dict, rows: list, params: dict):
    """Genera HTML simple."""
    html = f"""<!DOCTYPE html>
<html><head><meta charset="utf-8">
<title>{tmpl['template_name']}</title>
<style>
body {{ font-family: Arial, sans-serif; margin: 2em; }}
h1 {{ color: #1a56db; border-bottom: 2px solid #1a56db; padding-bottom: 8px; }}
table {{ border-collapse: collapse; width: 100%; margin-top: 1em; }}
th {{ background: #1a56db; color: white; padding: 8px; text-align: left; font-size: 12px; }}
td {{ border: 1px solid #ddd; padding: 6px; font-size: 11px; }}
tr:nth-child(even) {{ background: #f8f9fa; }}
.meta {{ color: #666; font-size: 12px; margin-bottom: 1em; }}
.footer {{ margin-top: 2em; text-align: center; color: #999; font-size: 11px; }}
</style></head><body>
<h1>{tmpl['template_name']}</h1>
<p class="meta">Generado: {datetime.now().strftime('%d/%m/%Y %H:%M')} | Plantilla: {tmpl['template_code']}</p>
"""
    if rows:
        columns = list(rows[0].keys())
        html += "<table><tr>"
        for col in columns:
            html += f"<th>{col.replace('_', ' ').title()}</th>"
        html += "</tr>"
        for row in rows:
            html += "<tr>"
            for col in columns:
                val = row.get(col, "")
                if val is None:
                    val = ""
                html += f"<td>{str(val)[:200]}</td>"
            html += "</tr>"
        html += f"</table><p>Total: {len(rows)} registros</p>"
    else:
        html += "<p>Sin datos para los parámetros especificados.</p>"

    html += '<p class="footer">PaverBD — Sistema de Gestión Industrial</p></body></html>'

    with open(filepath, "w", encoding="utf-8") as f:
        f.write(html)
