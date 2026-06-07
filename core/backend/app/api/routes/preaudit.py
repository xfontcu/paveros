"""
Pre-Auditoria Router - PaverOS by Fontcu
========================================
Motor de pre-auditoria "de la verdad": compara el cumplimiento DECLARADO (matriz
curada compliance.compliance_matrix) con la EVIDENCIA REAL viva (registros con
is_demo_data=0), por norma y por clausula. Sobre V754:
  - compliance.sp_run_preaudit   (ejecuta los checks de evidencia)
  - compliance.v_preaudit_real   (scorecard declarado vs real por norma)
  - compliance.v_preaudit_detail (detalle por clausula + fuente del dato)

Genera ademas el INFORME de presentacion imprimible (HTML -> PDF) con el logo
"PaverOS by Fontcu" en CADA pagina y la guia de "como presentar" cada auditoria.

Acceso L5+ (Director/Admin): revela el estado real de certificacion.
Construido 2026-06-07.
"""
import base64
import logging
from datetime import datetime
from pathlib import Path
from typing import Optional

from fastapi import APIRouter, Depends, Query
from fastapi.responses import HTMLResponse

from app.api.dependencies import require_security_level
from app.database import db
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)
router = APIRouter()

# ── Logo embebido (base64) para que salga en cada pagina del informe ───────────
_LOGO_CACHE: Optional[str] = None


def _logo_data_uri() -> str:
    global _LOGO_CACHE
    if _LOGO_CACHE is None:
        try:
            # .../core/backend/app/api/routes/preaudit.py -> .../core/frontend/public/logo-paver.jpg
            p = Path(__file__).resolve().parents[4] / "frontend" / "public" / "logo-paver.jpg"
            _LOGO_CACHE = "data:image/jpeg;base64," + base64.b64encode(p.read_bytes()).decode("ascii")
        except Exception as e:  # pragma: no cover
            logger.warning("Informe pre-auditoria: no se pudo cargar el logo (%s)", e)
            _LOGO_CACHE = ""
    return _LOGO_CACHE


# ── Guia "como presentar" por norma (que pide el auditor, que mostrar) ─────────
GUIA_PRESENTACION = {
    "IATF-16949": {
        "titulo": "IATF 16949:2016 - Sistema de Gestion de la Calidad (Automocion)",
        "que_revisa": "El auditor sigue el enfoque por procesos y el Core Tools: Plan de Control, "
                      "PFMEA, PPAP, MSA, SPC y trazabilidad. No certifica esquemas: certifica un "
                      "proceso operando con registros reales en el tiempo.",
        "que_mostrar": [
            "Expediente PPAP completo (nivel 3) de una pieza real, con su Plan de Control y PFMEA enlazados.",
            "Estudios MSA (R&R) y capacidad (Cpk) reales de las caracteristicas especiales.",
            "Cartas SPC vivas de produccion y evidencia de reaccion ante fuera de control.",
            "Trazabilidad de lote/componente extremo a extremo.",
            "Auditorias internas por proceso + acciones correctivas (8D) cerradas.",
        ],
    },
    "ISO-9001": {
        "titulo": "ISO 9001:2015 - Sistema de Gestion de la Calidad",
        "que_revisa": "Contexto, liderazgo, planificacion de riesgos, operacion, evaluacion del "
                      "desempeno y mejora. Pide evidencia de que el SGC funciona y mejora.",
        "que_mostrar": [
            "Politica y objetivos de calidad con KPIs medidos.",
            "No conformidades reales con analisis de causa y accion correctiva eficaz.",
            "Revisiones de diseno y control de cambios documentados.",
            "Satisfaccion / reclamaciones de cliente y su tratamiento.",
            "Actas de revision por la direccion.",
        ],
    },
    "ISO-14001": {
        "titulo": "ISO 14001:2015 - Sistema de Gestion Ambiental",
        "que_revisa": "Aspectos e impactos ambientales, requisitos legales, objetivos, control "
                      "operacional, preparacion ante emergencias y evaluacion del cumplimiento legal.",
        "que_mostrar": [
            "Matriz de aspectos/impactos ambientales significativos.",
            "Registro de requisitos legales aplicables y su evaluacion de cumplimiento.",
            "Planes de emergencia y simulacros.",
            "Objetivos ambientales con seguimiento (consumos, residuos).",
            "Auditoria interna ambiental y revision por la direccion.",
        ],
    },
    "ISO-27001": {
        "titulo": "ISO/IEC 27001 - Seguridad de la Informacion",
        "que_revisa": "SGSI: analisis de riesgos, Declaracion de Aplicabilidad (SoA), controles "
                      "del Anexo A operando, integridad y trazabilidad de registros.",
        "que_mostrar": [
            "Analisis de riesgos y SoA vigentes.",
            "Integridad del registro de auditoria (cadena hash sin huecos).",
            "Gestion de accesos por rol (RBAC) realmente asignada a usuarios.",
            "Registro y respuesta a incidentes de seguridad.",
            "Copias de seguridad probadas y plan de continuidad.",
        ],
    },
    "RGPD": {
        "titulo": "RGPD - Proteccion de Datos",
        "que_revisa": "Base legal del tratamiento, derechos de los interesados, registro de "
                      "actividades, brechas y medidas tecnicas/organizativas.",
        "que_mostrar": [
            "Registro de actividades de tratamiento.",
            "Mecanismos de ejercicio de derechos (acceso, supresion...).",
            "Evaluaciones de impacto cuando proceda.",
            "Cifrado y control de acceso a datos personales.",
        ],
    },
}


def _q(sql: str, params=None):
    return db.execute_query(sql, params)


# ── 1. Scorecard declarado vs REAL (L5+) ──────────────────────────────────────
@router.get("/summary")
@catch_api_errors
async def preaudit_summary(current_user: dict = Depends(require_security_level(5))):
    """Estado por norma: cumplimiento DECLARADO (matriz) vs REAL (evidencia viva)."""
    rows = _q(
        """SELECT standard_code, standard_name, certificate_number, next_certification_date,
                  declared_pct, declared_clauses, checks_total, checks_pass, checks_gap,
                  checks_error, real_pct, last_run_at
           FROM compliance.v_preaudit_real
           ORDER BY CASE WHEN checks_total > 0 THEN 0 ELSE 1 END, standard_code"""
    )
    return {"standards": rows, "generated_at": datetime.utcnow().isoformat() + "Z"}


# ── 2. Detalle por clausula (L5+) ─────────────────────────────────────────────
@router.get("/detail")
@catch_api_errors
async def preaudit_detail(
    standard: Optional[str] = Query(None, description="standard_code, p.ej. IATF-16949"),
    current_user: dict = Depends(require_security_level(5)),
):
    """Cada check de evidencia: estado, violaciones, fuente del dato y como cerrarlo."""
    base = (
        "SELECT standard_code, rule_code, clause_reference, rule_description, last_status, "
        "last_violations, last_run_at, severity, data_source, friendly_message, help_suggestion "
        "FROM compliance.v_preaudit_detail "
    )
    if standard:
        rows = _q(base + "WHERE standard_code = ? ORDER BY clause_reference", (standard,))
    else:
        rows = _q(base + "ORDER BY standard_code, clause_reference")
    return {"checks": rows}


# ── 3. Ejecutar el motor (L5+) ────────────────────────────────────────────────
@router.post("/run")
@catch_api_errors
async def preaudit_run(current_user: dict = Depends(require_security_level(5))):
    """Recalcula la evidencia real (sp_run_preaudit) y devuelve el scorecard."""
    run_by = (current_user.get("email") or current_user.get("username") or "preaudit")[:120]
    db.execute_non_query("EXEC compliance.sp_run_preaudit @run_by = ?", (run_by,))
    rows = _q(
        """SELECT standard_code, declared_pct, real_pct, checks_total, checks_pass,
                  checks_gap, checks_error
           FROM compliance.v_preaudit_real WHERE checks_total > 0 ORDER BY real_pct, standard_code"""
    )
    logger.info("Pre-auditoria ejecutada por %s", run_by)
    return {"ran": True, "by": run_by, "summary": rows}


# ── 4. Informe de presentacion (HTML imprimible, logo en cada pagina) ─────────
def _badge(status: str) -> str:
    s = (status or "").upper()
    cls = {"PASS": "ok", "GAP": "gap", "ERROR": "err"}.get(s, "na")
    txt = {"PASS": "CONFORME", "GAP": "FALTA EVIDENCIA", "ERROR": "ERROR"}.get(s, "SIN CHECK")
    return f'<span class="badge {cls}">{txt}</span>'


def _esc(x) -> str:
    if x is None:
        return ""
    return (str(x).replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;"))


def _build_report(standards, details, only_code: Optional[str]) -> str:
    logo = _logo_data_uri()
    fecha = datetime.now().strftime("%d/%m/%Y %H:%M")
    det_by_std = {}
    for d in details:
        det_by_std.setdefault(d["standard_code"], []).append(d)

    shown = [s for s in standards if (not only_code or s["standard_code"] == only_code)]
    # priorizar normas con checks reales arriba
    shown.sort(key=lambda s: (0 if (s.get("checks_total") or 0) > 0 else 1, s["standard_code"]))

    secciones = []
    for s in shown:
        code = s["standard_code"]
        g = GUIA_PRESENTACION.get(code, {})
        declared = s.get("declared_pct")
        real = s.get("real_pct")
        ct = s.get("checks_total") or 0
        certifiable = "SI" if (real is not None and real >= 80) else "NO"
        cert_cls = "ok" if certifiable == "SI" else "gap"
        # filas de detalle
        filas = ""
        for d in det_by_std.get(code, []):
            filas += (
                "<tr>"
                f"<td>{_esc(d.get('clause_reference'))}</td>"
                f"<td>{_esc(d.get('rule_description'))}</td>"
                f"<td>{_badge(d.get('last_status'))}</td>"
                f"<td>{_esc(d.get('data_source'))}</td>"
                f"<td>{_esc(d.get('help_suggestion'))}</td>"
                "</tr>"
            )
        if not filas:
            filas = ('<tr><td colspan="5" class="muted">Sin checks automaticos de evidencia para '
                     'esta norma todavia (estado declarado, sin verificacion viva).</td></tr>')
        # guia presentacion
        guia = ""
        if g:
            items = "".join(f"<li>{_esc(i)}</li>" for i in g.get("que_mostrar", []))
            guia = (
                f'<div class="guia"><h4>Como presentar esta auditoria</h4>'
                f'<p><b>Que revisa el auditor:</b> {_esc(g.get("que_revisa"))}</p>'
                f'<p><b>Que debes mostrar:</b></p><ul>{items}</ul></div>'
            )
        titulo = g.get("titulo", code)
        decl_txt = f"{declared:.1f}%" if declared is not None else "n/d"
        real_txt = f"{real:.1f}%" if real is not None else "n/d"
        secciones.append(f"""
        <section class="norma">
          <h2>{_esc(titulo)}</h2>
          <table class="score">
            <tr>
              <td><div class="k">Declarado (estructura)</div><div class="v decl">{decl_txt}</div></td>
              <td><div class="k">REAL (evidencia viva)</div><div class="v real">{real_txt}</div></td>
              <td><div class="k">Checks</div><div class="v">{s.get('checks_pass') or 0} conformes / {ct}</div></td>
              <td><div class="k">Certificable hoy</div><div class="v"><span class="badge {cert_cls}">{certifiable}</span></div></td>
            </tr>
          </table>
          <table class="detalle">
            <thead><tr><th>Clausula</th><th>Requisito de evidencia</th><th>Estado</th><th>Fuente del dato</th><th>Como cerrarlo</th></tr></thead>
            <tbody>{filas}</tbody>
          </table>
          {guia}
        </section>""")

    # resumen global
    con_checks = [s for s in shown if (s.get("checks_total") or 0) > 0]
    avg_decl = (sum((s.get("declared_pct") or 0) for s in con_checks) / len(con_checks)) if con_checks else 0
    avg_real = (sum((s.get("real_pct") or 0) for s in con_checks) / len(con_checks)) if con_checks else 0
    titulo_doc = "Informe de Pre-Auditoria" + (f" - {only_code}" if only_code else " - Todas las normas")

    return f"""<!DOCTYPE html>
<html lang="es"><head><meta charset="utf-8"><title>{_esc(titulo_doc)} - PaverOS by Fontcu</title>
<style>
  @page {{ size: A4; margin: 2.4cm 1.4cm 1.8cm 1.4cm; }}
  * {{ box-sizing: border-box; }}
  body {{ font-family: 'Segoe UI', Arial, sans-serif; color: #1f2937; font-size: 12px; margin: 0; }}
  /* Cabecera y pie FIJOS -> se repiten en CADA pagina al imprimir */
  .page-header {{ position: fixed; top: 0; left: 0; right: 0; height: 1.9cm;
    display: flex; align-items: center; gap: 10px; padding: 6px 14px;
    border-bottom: 2px solid #C9A227; background: #fff; }}
  .page-header img {{ height: 34px; width: 34px; border-radius: 7px; object-fit: contain; background: #fff; }}
  .brand b {{ color: #C9A227; font-size: 16px; }}
  .brand span {{ color: #6b7280; font-size: 9px; display:block; line-height:1; }}
  .page-header .doc {{ margin-left: auto; text-align: right; color:#6b7280; font-size: 10px; }}
  .page-footer {{ position: fixed; bottom: 0; left: 0; right: 0; height: 1.2cm;
    border-top: 1px solid #e5e7eb; color:#9ca3af; font-size: 9px;
    display:flex; justify-content: space-between; align-items:center; padding: 0 14px; background:#fff; }}
  .content {{ margin-top: 2.2cm; margin-bottom: 1.4cm; padding: 0 4px; }}
  h1 {{ font-size: 20px; margin: 6px 0 2px; }}
  h2 {{ font-size: 15px; margin: 22px 0 8px; color:#111827; border-left: 4px solid #C9A227; padding-left: 8px; }}
  h4 {{ margin: 10px 0 4px; font-size: 12px; }}
  .sub {{ color:#6b7280; margin: 0 0 10px; }}
  table {{ width: 100%; border-collapse: collapse; margin: 6px 0; }}
  .score td {{ width: 25%; text-align:center; border: 1px solid #e5e7eb; padding: 8px; vertical-align: top; }}
  .score .k {{ font-size: 9px; color:#6b7280; text-transform: uppercase; letter-spacing:.4px; }}
  .score .v {{ font-size: 18px; font-weight: 700; margin-top: 3px; }}
  .score .v.decl {{ color:#2563eb; }}
  .score .v.real {{ color:#b91c1c; }}
  .detalle th {{ background:#f9fafb; border:1px solid #e5e7eb; padding:6px; text-align:left; font-size:10px; }}
  .detalle td {{ border:1px solid #e5e7eb; padding:6px; font-size:10.5px; vertical-align: top; }}
  .badge {{ padding: 2px 7px; border-radius: 10px; font-size: 9px; font-weight:700; color:#fff; white-space:nowrap; }}
  .badge.ok {{ background:#16a34a; }} .badge.gap {{ background:#dc2626; }}
  .badge.err {{ background:#d97706; }} .badge.na {{ background:#9ca3af; }}
  .muted {{ color:#9ca3af; font-style: italic; }}
  .guia {{ background:#fffdf5; border:1px solid #f0e6c8; border-radius:8px; padding:10px 14px; margin:8px 0 4px; }}
  .guia ul {{ margin: 4px 0 0 0; padding-left: 18px; }}
  .resumen {{ background:#f9fafb; border:1px solid #e5e7eb; border-radius:8px; padding:12px 16px; }}
  .nota {{ font-size:10px; color:#6b7280; margin-top:6px; }}
  section.norma {{ page-break-inside: avoid; }}
</style></head>
<body>
  <div class="page-header">
    {'<img src="' + logo + '" alt="logo"/>' if logo else ''}
    <div class="brand"><b>PaverOS</b><span>by Fontcu</span></div>
    <div class="doc">{_esc(titulo_doc)}<br>{fecha}</div>
  </div>
  <div class="page-footer">
    <span>PaverOS by Fontcu - Documento interno confidencial</span>
    <span>Generado {fecha}</span>
  </div>
  <div class="content">
    <h1>{_esc(titulo_doc)}</h1>
    <p class="sub">Estado de preparacion para auditoria - comparativa entre cumplimiento <b>declarado</b>
       (estructura/matriz) y <b>evidencia real viva</b> (registros operativos, is_demo_data=0).</p>
    <div class="resumen">
      <b>Resumen ejecutivo</b> (normas con verificacion automatica):
      promedio declarado <b style="color:#2563eb">{avg_decl:.1f}%</b> vs
      promedio REAL <b style="color:#b91c1c">{avg_real:.1f}%</b>.
      <div class="nota">La diferencia mide cuanta evidencia operativa real falta por cargar para sostener
      lo declarado ante un auditor. "FALTA EVIDENCIA" no significa que la norma este mal modelada: significa
      que aun no hay registros reales (no demo) que lo demuestren. La evidencia se carga desde las areas
      indicadas en "Fuente del dato"; no se debe fabricar (seria un hallazgo mayor en auditoria real).</div>
    </div>
    {''.join(secciones)}
  </div>
</body></html>"""


@router.get("/report", response_class=HTMLResponse)
async def preaudit_report(
    standard: Optional[str] = Query(None, description="standard_code; vacio = todas"),
    current_user: dict = Depends(require_security_level(5)),
):
    """Informe de presentacion imprimible (PDF via navegador), logo en cada pagina."""
    try:
        standards = _q(
            """SELECT standard_code, standard_name, certificate_number, next_certification_date,
                      declared_pct, declared_clauses, checks_total, checks_pass, checks_gap,
                      checks_error, real_pct, last_run_at
               FROM compliance.v_preaudit_real ORDER BY standard_code"""
        )
        details = _q(
            "SELECT standard_code, clause_reference, rule_description, last_status, "
            "last_violations, data_source, help_suggestion FROM compliance.v_preaudit_detail "
            "ORDER BY standard_code, clause_reference"
        )
        html = _build_report(standards, details, standard)
        return HTMLResponse(content=html)
    except Exception as e:  # pragma: no cover
        logger.exception("Error generando informe pre-auditoria")
        return HTMLResponse(
            content=f"<h1>Error generando el informe</h1><pre>{_esc(e)}</pre>", status_code=500
        )
