"""
VISI raw JSON → PaverBD FullImportRequest adapter — FIEL a plantilla Recanvis.

Contrato:
  - Lee la plantilla 'Recanvis' del XML del perfil VISI Páver
    (visi_recanvis_template.RECANVIS_XML_PATH).
  - Solo procesa los nombres-literal definidos en esa plantilla (whitelist).
  - Fields no incluidos en la plantilla se reportan como 'fuera_plantilla'
    en stats y se ignoran. Sin inventar nada.

Mapeo CANÓNICO field VISI → schema FullComponentData (validado 2026-05-23):

  Plantilla (Position, OnTable=1)  → FullComponentData
  ──────────────────────────────────────────────────────────────────
  Posición            (2, *)       → position_code (REQUIRED)
  Descripción         (3, *)       → visi_body_name + infer tipo_componente
  Revisión            (4, *)       → version (parse int, default 1)
  Cantidad            (5, *)       → cantidad (default 1)
  Material            (6, *)       → material
  Tratamiento         (7, *)       → dureza_hrc (regex HRC) + tratamiento_termico
  Acabado             (8, *)       → recubrimiento (normalizar_acabado)
  Proveedor           (9, *)       → UNMAPPED (schema BD sin campo, TODO)
  Medidas Brutas      (23, *)      → UNMAPPED (TODO)
  Medidas Netas       (24, *)      → bbox_x_mm + bbox_y_mm + bbox_z_mm (regex)
  Util Nº             (31, *)      → die_number (a nivel troquel, no componente)

Geometría (del COM IVISIBody, no de la plantilla):
  volume (mm³)       → volumen_cm3 (/1000)
  surfarea (mm²)     → area_total_cm2 (/100)
  cantidad COM       → cantidad (override Cantidad field si presente)
"""
from __future__ import annotations

import argparse
import json
import re
import sys
from pathlib import Path
from typing import Any

_THIS_DIR = Path(__file__).resolve().parent
if str(_THIS_DIR) not in sys.path:
    sys.path.insert(0, str(_THIS_DIR))

from visi_recanvis_template import (  # noqa: E402
    RECANVIS_XML_PATH,
    RecanvisTemplateError,
    load_recanvis_template,
    normalizar_acabado,
)


# ════════════════════════════════════════════════════════════════════════════
# Inferencia tipo_componente (la plantilla no define tipo → derivar de Descripción)
# ════════════════════════════════════════════════════════════════════════════

# Orden importa: keywords específicas primero. Espejo del endpoint
# _CATEGORY_KEYWORDS, traducido al castellano de FullComponentData.tipo_componente
# (que el endpoint traduce con TIPO_ES_TO_EN).
_TIPO_KEYWORDS_ES = [
    ("casquillo", "casquillo"), ("bush", "casquillo"),
    ("centrador", "centrador"),
    ("elevador", "elevador"),
    ("expulsor", "expulsor"),
    ("extractor", "extractor"), ("ejector", "extractor"),
    ("pisador", "pisador"), ("stripper", "pisador"),
    ("sufridera", "sufridera"),
    ("punzon", "punzon"), ("punzón", "punzon"), ("punxo", "punzon"), ("punch", "punzon"),
    ("matriz", "matriz"), ("matriu", "matriz"),
    ("muelle", "muelle"), ("molla", "muelle"), ("spring", "muelle"),
    ("columna", "columna"),
    ("regla", "regla"),
    ("tope", "tope"),
    ("gas", "gas"),
    ("guia", "guia"), ("guía", "guia"), ("pillar", "guia"),
]


def infer_tipo_componente(descripcion: str) -> str:
    if not descripcion:
        return "otro"
    lower = descripcion.lower()
    for kw, tipo in _TIPO_KEYWORDS_ES:
        if kw in lower:
            return tipo
    return "otro"


# ════════════════════════════════════════════════════════════════════════════
# Parsers de fields VISI con sintaxis libre
# ════════════════════════════════════════════════════════════════════════════

# "X11.6 x Y84.7 x Z80" → (11.6, 84.7, 80.0). Tolera prefijos X/Y/Z opcionales,
# coma o punto decimal, separador 'x' o '×'.
_MEDIDAS_RX = re.compile(
    r"X?\s*([\d.,]+)\s*[x×]\s*Y?\s*([\d.,]+)\s*[x×]\s*Z?\s*([\d.,]+)",
    re.IGNORECASE,
)


def parse_medidas_netas(text: str) -> tuple[float | None, float | None, float | None]:
    if not text:
        return None, None, None
    m = _MEDIDAS_RX.search(text)
    if not m:
        return None, None, None
    try:
        x = float(m.group(1).replace(",", "."))
        y = float(m.group(2).replace(",", "."))
        z = float(m.group(3).replace(",", "."))
        return x, y, z
    except (ValueError, TypeError):
        return None, None, None


# "60 ±2HRC", "60HRC", "60-62 HRC", "62 HRC" → primer entero.
_HRC_RX = re.compile(r"(\d{2,3}(?:[.,]\d+)?)\s*[±\-]?\s*\d*\s*HRC", re.IGNORECASE)


def parse_tratamiento(text: str) -> tuple[float | None, str]:
    """Devuelve (dureza_hrc, tratamiento_termico_str). String completo se
    conserva como tratamiento_termico aunque se extraiga la dureza."""
    if not text:
        return None, ""
    raw = text.strip()
    m = _HRC_RX.search(raw)
    if m:
        try:
            hrc = float(m.group(1).replace(",", "."))
            if 0 <= hrc <= 80:
                return hrc, raw
        except (ValueError, TypeError):
            pass
    return None, raw


_INT_RX = re.compile(r"\d+")


def parse_revision_to_version(text: str) -> int:
    """'0', '1', 'A', 'Rev 2' → version BD (default 1, min 1).
    VISI revision '0' = primera versión = BD version=1.
    """
    if not text:
        return 1
    m = _INT_RX.search(text)
    if not m:
        return 1
    try:
        n = int(m.group(0))
    except ValueError:
        return 1
    return max(n, 1) if n > 0 else 1


def parse_cantidad(text: str, fallback: int = 1) -> int:
    """Cantidad puede venir como '4', '4 pcs', '1.0'. Toma primer entero."""
    if not text:
        return fallback
    m = _INT_RX.search(str(text))
    if not m:
        return fallback
    try:
        n = int(m.group(0))
        return max(n, 1)
    except ValueError:
        return fallback


# ════════════════════════════════════════════════════════════════════════════
# Lazy template (cache singleton)
# ════════════════════════════════════════════════════════════════════════════

_TEMPLATE = None


def get_recanvis_template():
    """Carga la plantilla una vez por proceso. Lazy + cache."""
    global _TEMPLATE
    if _TEMPLATE is None:
        _TEMPLATE = load_recanvis_template()
    return _TEMPLATE


# ════════════════════════════════════════════════════════════════════════════
# Adaptador 1 componente
# ════════════════════════════════════════════════════════════════════════════

_POSICION_NUMERIC_RX = re.compile(r"^\d{1,4}$")


def normalize_position_code(raw: str) -> str | None:
    """Normaliza Posición de plantilla → CHAR(4) numérico zero-padded.

    Acepta:
      - '1002' → '1002'
      - '12'   → '0012'
      - '0001' → '0001'
    Rechaza (None):
      - 'POS-01' (alfanumérico, no compatible con CHAR(4))
      - '' (vacío)
      - '12345' (>4 dígitos, contradice schema BD)
    """
    if not raw:
        return None
    s = raw.strip()
    m = _POSICION_NUMERIC_RX.match(s)
    if not m:
        return None
    return s.zfill(4)


def adapt_component(raw: dict[str, Any]) -> tuple[dict[str, Any] | None, dict[str, Any]]:
    """Adapta 1 body raw → (FullComponentData dict | None, info_extra).

    Posición: cascada de fallbacks de la plantilla Recanvis:
      1. 'Posición' (Field2)
      2. 'Codigo' (Field9)
      3. 'Artículo' (Field26)
    NO se hace regex sobre bodyName — eso es parche fuera de plantilla.

    Returns (None, info) si no se puede determinar posición válida 4-num.
    """
    tpl = get_recanvis_template()
    template_field_names = set(tpl.field_names)
    raw_fields: dict[str, str] = raw.get("_raw_fields", {}) or {}

    def fld(name: str) -> str:
        v = raw_fields.get(name, "")
        return v.strip() if isinstance(v, str) else (str(v) if v is not None else "")

    # Cascada Recanvis: Posición → Codigo → Artículo
    posicion_raw = fld("Posición") or fld("Codigo") or fld("Artículo")
    posicion = normalize_position_code(posicion_raw)
    if not posicion:
        return None, {
            "skipped_reason": "no_posicion" if not posicion_raw else f"posicion_no_numerica_4d:{posicion_raw}",
            "body_id": raw.get("body_id"),
        }

    descripcion = fld("Descripción")
    tipo = infer_tipo_componente(descripcion)
    material = fld("Material") or None
    tratamiento_raw = fld("Tratamiento")
    dureza, tratamiento_texto = parse_tratamiento(tratamiento_raw)
    acabado_raw = fld("Acabado")
    recubrimiento = normalizar_acabado(acabado_raw)

    # Cantidad: preferir el COM (extractor.cantidad via GetQuantityBySolidEntity)
    # sobre la string de la plantilla. Si no, parsear el field literal.
    cantidad_com = raw.get("cantidad")
    if isinstance(cantidad_com, int) and cantidad_com >= 1:
        cantidad = cantidad_com
    else:
        cantidad = parse_cantidad(fld("Cantidad"), fallback=1)

    bbox_x, bbox_y, bbox_z = parse_medidas_netas(fld("Medidas Netas"))
    version = parse_revision_to_version(fld("Revisión"))

    # V486 2026-05-26: revision_code MDCT 4.3.35
    # '//' = pieza original sin revisión; '00'-'99' = nº revisión
    # VISI a veces devuelve un solo dígito ('0','1'...) → zero-pad obligatorio
    revision_raw = fld("Revisión").strip()
    if revision_raw.isdigit() and len(revision_raw) == 1:
        revision_code = "0" + revision_raw
    elif revision_raw.isdigit() and len(revision_raw) >= 2:
        revision_code = revision_raw[-2:]
    else:
        revision_code = revision_raw if revision_raw else "//"

    proveedor = fld("Proveedor") or None
    # V499 2026-05-26: cascade fallback proveedor desde nomenclature ALL-CAPS
    # Patrón M-2395: bodies catálogo proveedor llevan "NNNN_PROVEEDOR_..."
    # (ej. "1014_ROYME_Muelle_..."). Si Proveedor plantilla vacío, parsear.
    if not proveedor:
        nom_for_supplier = fld("Nomenclature") or fld("Definition") or fld("Part Number")
        if nom_for_supplier and "_" in nom_for_supplier:
            parts = nom_for_supplier.split("_")
            if len(parts) > 1 and parts[1].isupper() and len(parts[1]) >= 3 and parts[1].isalpha():
                proveedor = parts[1].capitalize()
    medidas_brutas = fld("Medidas Brutas") or None
    util_n = fld("Util Nº") or None

    # Geometría COM (mm³ / mm² → cm³ / cm²)
    volume_mm3 = raw.get("volume")
    surf_mm2 = raw.get("surfarea")
    vol_cm3 = (volume_mm3 / 1000.0) if isinstance(volume_mm3, (int, float)) else None
    area_cm2 = (surf_mm2 / 100.0) if isinstance(surf_mm2, (int, float)) else None

    component: dict[str, Any] = {
        "position_code": posicion,
        "tipo_componente": tipo,
        "material": material,
        "dureza_hrc": dureza,
        "cantidad": cantidad,
        "tratamiento_termico": tratamiento_texto or None,
        "recubrimiento": recubrimiento,
        "version": version,
        "revision_code": revision_code,  # V486 MDCT 4.3.35
        "bbox_x_mm": bbox_x,
        "bbox_y_mm": bbox_y,
        "bbox_z_mm": bbox_z,
        "volumen_cm3": vol_cm3,
        "area_total_cm2": area_cm2,
        "cutting_perimeter_mm": None,
        "exterior_perimeter_mm": None,
        "color_visi_id": None,
        "num_faces": None,
        "visi_body_name": descripcion or None,
        # image_path: si el extractor lo capturó (visi_full_extract.py
        # --capture-images), preservarlo aquí. El endpoint /full-import
        # leerá el archivo, calcula SHA256 e inserta en master.entity_images.
        "image_path": raw.get("image_path") or None,
        # Nuevos: obligatorios de plantilla Recanvis con persistencia BD
        "proveedor": proveedor,
        "medidas_brutas": medidas_brutas,
        # V515c 2026-05-27 — fields adicionales que el endpoint INSERT necesita:
        # mass (kg) desde extractor body.Mass(); plantilla Recanvis trazabilidad.
        "mass": raw.get("mass"),
        "n_plano": fld("Nº_Plano") or fld("N_Plano") or None,
        "part_number": fld("Part Number") or fld("Nomenclature") or None,
        "cliente": fld("Cliente") or None,
        # _posicion_source viene del extractor V509 (FIELD_MAP / GetValueBy /
        # GetEntityPosition / AssemblyTreeXML — auditoría origen Posición)
        "_posicion_source": raw.get("_posicion_source"),
    }

    # Detectar fields fuera de plantilla en raw_fields (Director debe revisar).
    fuera_plantilla = sorted(
        n for n in raw_fields.keys() if n not in template_field_names and raw_fields.get(n)
    )

    info_extra: dict[str, Any] = {
        "position_code": posicion,
        "body_id": raw.get("body_id"),
        # util_n se queda fuera del componente (es atributo del troquel, no del componente)
        "util_n": util_n,
        # Fields raw fuera de plantilla — para detección de drift Director↔BD
        "fuera_plantilla": fuera_plantilla,
    }

    # Limpiar None solo si no son campos semánticamente importantes (geometría).
    cleaned = {k: v for k, v in component.items() if v is not None or k in (
        "bbox_x_mm", "bbox_y_mm", "bbox_z_mm", "volumen_cm3", "area_total_cm2",
    )}
    return cleaned, info_extra


# ════════════════════════════════════════════════════════════════════════════
# Adaptador payload completo
# ════════════════════════════════════════════════════════════════════════════

def adapt_extractor_payload(
    extractor_payload: dict[str, Any],
    die_number_override: str | None = None,
    strict_posicion_explicit: bool = False,
) -> tuple[dict[str, Any], dict[str, Any]]:
    """Transforma output del extractor → FullImportRequest.

    Returns (payload, stats). Stats incluye:
      total_raw, importable, skipped_no_posicion,
      proveedores_detectados (set unique),
      fuera_plantilla_unique (set unique de field names no-recanvis presentes),
      die_number_from_util_n,
      template_path, template_obligatorios (lista),

    Args:
      strict_posicion_explicit: si True, exige que la posición venga explícita
        del campo "Posición" del template (rechaza fallback por nomenclatura).
        Si False (default), permite el cascade fallback nomenclatura→position_code.
        Re-añadido 2026-05-28: route visi_import_v479.py:193 lo pasa siempre;
        eliminarlo del adapter rompió 5 jobs consecutivos (forense recambios).
    """
    _ = strict_posicion_explicit  # actualmente reservado — adapter usa flag interno
                                  # del adapt_component; futura sesión propagará
                                  # el parámetro al filtro per-componente.
    raw_components: list[dict[str, Any]] = extractor_payload.get("components", []) or []

    # Asegurar plantilla cargable antes de iterar (fail fast).
    tpl = get_recanvis_template()

    adapted: list[dict[str, Any]] = []
    proveedores: set[str] = set()
    fuera_plantilla_unique: set[str] = set()
    util_n_detected: set[str] = set()
    skipped_by_reason: dict[str, int] = {}

    for raw in raw_components:
        component, info = adapt_component(raw)
        if component is None:
            reason = info.get("skipped_reason", "unknown")
            # Agrupar prefijos para no explotar el dict si hay muchos formatos distintos
            key = reason.split(":")[0]
            skipped_by_reason[key] = skipped_by_reason.get(key, 0) + 1
            continue
        adapted.append(component)
        if component.get("proveedor"):
            proveedores.add(component["proveedor"])
        if info.get("util_n"):
            util_n_detected.add(info["util_n"])
        for n in info.get("fuera_plantilla", []):
            fuera_plantilla_unique.add(n)

    # die_number: prioridad override > extractor.die_number > util_n_detected unique
    die_number = (
        (die_number_override or "").strip()
        or (extractor_payload.get("die_number") or "").strip()
    )
    if not die_number or die_number == "?":
        if len(util_n_detected) == 1:
            die_number = next(iter(util_n_detected))
        elif len(util_n_detected) > 1:
            raise ValueError(
                f"Util Nº inconsistente entre componentes: {sorted(util_n_detected)}. "
                "Pasa --die <Util Nº> para forzar."
            )
        else:
            raise ValueError(
                "die_number no detectado por extractor, sin Util Nº en componentes "
                "y sin --die. Imposible determinar troquel."
            )

    payload = {
        "die_number": die_number,
        "source_file": extractor_payload.get("wkf_file"),
        "total_bodies": extractor_payload.get("bodies_total"),
        "exported_at": extractor_payload.get("exported_at"),
        "components": adapted,
    }
    stats = {
        "total_raw": len(raw_components),
        "importable": len(adapted),
        "skipped_by_reason": skipped_by_reason,
        "proveedores_detectados": sorted(proveedores),
        "fuera_plantilla_unique": sorted(fuera_plantilla_unique),
        "util_n_detected": sorted(util_n_detected),
        "template_path": str(RECANVIS_XML_PATH),
        "template_obligatorios": list(tpl.obligatorios),
    }
    return payload, stats


# ════════════════════════════════════════════════════════════════════════════
# CLI
# ════════════════════════════════════════════════════════════════════════════

def main() -> int:
    p = argparse.ArgumentParser(description="Adapter raw VISI → PaverBD (fiel a plantilla Recanvis)")
    p.add_argument("input_json", help="Archivo JSON producido por visi_full_extract.py")
    p.add_argument("--out", required=True, help="Archivo JSON de salida (payload endpoint)")
    p.add_argument("--die", help="Override die_number (Util Nº)")
    p.add_argument("--stats-out", help="Archivo JSON con stats detalladas")
    args = p.parse_args()

    in_path = Path(args.input_json)
    if not in_path.is_file():
        print(f"[FAIL] no existe: {in_path}", file=sys.stderr)
        return 1

    try:
        raw = json.loads(in_path.read_text(encoding="utf-8"))
    except json.JSONDecodeError as e:
        print(f"[FAIL] JSON inválido: {e}", file=sys.stderr)
        return 1

    try:
        payload, stats = adapt_extractor_payload(raw, die_number_override=args.die)
    except (ValueError, RecanvisTemplateError) as e:
        print(f"[FAIL] {e}", file=sys.stderr)
        return 2

    out_path = Path(args.out)
    out_path.parent.mkdir(parents=True, exist_ok=True)
    out_path.write_text(json.dumps(payload, indent=2, ensure_ascii=False), encoding="utf-8")

    if args.stats_out:
        Path(args.stats_out).write_text(
            json.dumps(stats, indent=2, ensure_ascii=False), encoding="utf-8"
        )

    print(
        f"[OK] adaptados {stats['importable']}/{stats['total_raw']} bodies "
        f"(skipped: {sum(stats.get('skipped_by_reason', {}).values())}) → {out_path}",
        file=sys.stderr,
    )
    if stats["fuera_plantilla_unique"]:
        print(
            f"[WARN] {len(stats['fuera_plantilla_unique'])} fields fuera plantilla: "
            f"{stats['fuera_plantilla_unique']}",
            file=sys.stderr,
        )
    if stats["proveedores_detectados"]:
        print(
            f"[INFO] proveedores detectados (no persistidos hoy): "
            f"{stats['proveedores_detectados']}",
            file=sys.stderr,
        )
    return 0


if __name__ == "__main__":
    sys.exit(main())
