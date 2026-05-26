"""
Tests del adaptador VISI fiel a plantilla Recanvis.

Verifica:
  - Plantilla Recanvis se carga del XML (50 fields, 11 obligatorios).
  - parsers (medidas, tratamiento, revision, cantidad)
  - infer_tipo_componente keywords castellano
  - normalizar_acabado mapeo VBA-equivalente
  - adapt_component skippea bodies sin Posición
  - adapt_component completa body M-2395 sintético
  - adapt_extractor_payload genera FullImportRequest válido
  - fields fuera de plantilla se detectan y reportan
"""
from __future__ import annotations

import sys
from pathlib import Path

_THIS_DIR = Path(__file__).resolve().parent
if str(_THIS_DIR) not in sys.path:
    sys.path.insert(0, str(_THIS_DIR))

from visi_recanvis_template import (  # noqa: E402
    load_recanvis_template,
    normalizar_acabado,
)
from visi_to_paverbd_adapter import (  # noqa: E402
    adapt_component,
    adapt_extractor_payload,
    infer_tipo_componente,
    parse_cantidad,
    parse_medidas_netas,
    parse_revision_to_version,
    parse_tratamiento,
)


def _assert_eq(actual, expected, label):
    if actual != expected:
        print(f"  [FAIL] {label}: esperado={expected!r}  actual={actual!r}")
        return False
    print(f"  [OK]   {label}")
    return True


def _assert_close(actual, expected, label, tol=1e-6):
    if actual is None or abs(actual - expected) > tol:
        print(f"  [FAIL] {label}: esperado~{expected}  actual={actual!r}")
        return False
    print(f"  [OK]   {label}")
    return True


def test_template_load():
    print("\n[test] visi_recanvis_template.load_recanvis_template")
    tpl = load_recanvis_template()
    ok = True
    ok &= _assert_eq(tpl.name, "Recanvis", "name")
    ok &= _assert_eq(len(tpl.fields), 50, "50 fields totales")
    ok &= _assert_eq(len(tpl.obligatorios), 11, "11 obligatorios")
    expected_obl = (
        "Posición", "Descripción", "Revisión", "Cantidad", "Material",
        "Tratamiento", "Acabado", "Proveedor", "Medidas Brutas",
        "Medidas Netas", "Util Nº",
    )
    ok &= _assert_eq(tpl.obligatorios, expected_obl, "obligatorios orden")
    ok &= _assert_eq(tpl.fields[6].name, "Acabado", "Field7 == Acabado")
    return ok


def test_normalizar_acabado():
    print("\n[test] normalizar_acabado")
    ok = True
    ok &= _assert_eq(normalizar_acabado("Balinit Triton Star"), "TiAlN", "balinit triton")
    ok &= _assert_eq(normalizar_acabado("Balinit Alcrona"), "AlCrN", "balinit alcrona")
    ok &= _assert_eq(normalizar_acabado("Balinit Futura"), "TiAlN", "balinit futura")
    ok &= _assert_eq(normalizar_acabado("TiAlN multicapa"), "TiAlN", "TiAlN suelto")
    ok &= _assert_eq(normalizar_acabado("DLC"), "DLC", "DLC")
    ok &= _assert_eq(normalizar_acabado("WC/C"), "WC/C", "WC/C")
    ok &= _assert_eq(normalizar_acabado("ninguno"), "ninguno", "ninguno")
    ok &= _assert_eq(normalizar_acabado("Sin recubrimiento"), "ninguno", "sin recubrimiento")
    ok &= _assert_eq(normalizar_acabado(""), None, "vacío → None")
    ok &= _assert_eq(normalizar_acabado(None), None, "None → None")
    ok &= _assert_eq(normalizar_acabado("Otra cosa rara"), "Otra cosa rara", "desconocido preserva")
    return ok


def test_medidas_netas():
    print("\n[test] parse_medidas_netas")
    ok = True
    x, y, z = parse_medidas_netas("X11.6 x Y84.7 x Z80")
    ok &= _assert_close(x, 11.6, "X11.6")
    ok &= _assert_close(y, 84.7, "Y84.7")
    ok &= _assert_close(z, 80.0, "Z80")
    x, _, _ = parse_medidas_netas("11.6 x 84.7 x 80")
    ok &= _assert_close(x, 11.6, "sin prefijo")
    x, _, _ = parse_medidas_netas("X11,6 x Y84,7 x Z80")
    ok &= _assert_close(x, 11.6, "coma decimal")
    ok &= _assert_eq(parse_medidas_netas(""), (None, None, None), "vacío")
    ok &= _assert_eq(parse_medidas_netas("basura"), (None, None, None), "basura")
    return ok


def test_tratamiento():
    print("\n[test] parse_tratamiento")
    ok = True
    hrc, txt = parse_tratamiento("60 ±2HRC")
    ok &= _assert_close(hrc, 60.0, "60 ±2HRC → 60")
    ok &= _assert_eq(txt, "60 ±2HRC", "preserva texto")
    hrc, _ = parse_tratamiento("62 HRC")
    ok &= _assert_close(hrc, 62.0, "62 HRC")
    hrc, _ = parse_tratamiento("Nitrurado")
    ok &= _assert_eq(hrc, None, "nitrurado sin HRC")
    return ok


def test_revision():
    print("\n[test] parse_revision_to_version")
    ok = True
    ok &= _assert_eq(parse_revision_to_version("0"), 1, "'0' → 1")
    ok &= _assert_eq(parse_revision_to_version("2"), 2, "'2' → 2")
    ok &= _assert_eq(parse_revision_to_version("Rev 3"), 3, "'Rev 3' → 3")
    ok &= _assert_eq(parse_revision_to_version("A"), 1, "'A' → 1")
    ok &= _assert_eq(parse_revision_to_version(""), 1, "vacío → 1")
    return ok


def test_cantidad():
    print("\n[test] parse_cantidad")
    ok = True
    ok &= _assert_eq(parse_cantidad("4"), 4, "'4' → 4")
    ok &= _assert_eq(parse_cantidad("4 pcs"), 4, "'4 pcs' → 4")
    ok &= _assert_eq(parse_cantidad("1.0"), 1, "'1.0' → 1")
    ok &= _assert_eq(parse_cantidad(""), 1, "vacío → 1")
    ok &= _assert_eq(parse_cantidad("xxx"), 1, "'xxx' → 1")
    return ok


def test_tipo():
    print("\n[test] infer_tipo_componente")
    ok = True
    ok &= _assert_eq(infer_tipo_componente("Punzon Silueta"), "punzon", "Punzon")
    ok &= _assert_eq(infer_tipo_componente("Matriz inferior"), "matriz", "Matriz")
    ok &= _assert_eq(infer_tipo_componente("Expulsor 12"), "expulsor", "Expulsor")
    ok &= _assert_eq(infer_tipo_componente("Muelle MR-32"), "muelle", "Muelle")
    ok &= _assert_eq(infer_tipo_componente("Casquillo guía"), "casquillo", "Casquillo>guia")
    ok &= _assert_eq(infer_tipo_componente("Tornillo M6"), "otro", "Tornillo → otro")
    return ok


def test_adapt_component_skip():
    print("\n[test] adapt_component sin Posición → None")
    raw = {"_raw_fields": {"Descripción": "Punzon", "Material": "1.2379"}}
    c, info = adapt_component(raw)
    ok = True
    ok &= _assert_eq(c, None, "componente None")
    ok &= _assert_eq(info.get("skipped_reason"), "no_posicion", "skipped_reason")
    return ok


def test_adapt_component_skip_alfanumerico():
    print("\n[test] adapt_component Posición alfanumérica → None")
    raw = {"_raw_fields": {"Posición": "POS-01", "Descripción": "Punzon"}}
    c, info = adapt_component(raw)
    ok = True
    ok &= _assert_eq(c, None, "rechaza POS-01")
    ok &= _assert_eq(info["skipped_reason"].startswith("posicion_no_numerica"), True, "razón clara")
    return ok


def test_adapt_component_completo():
    print("\n[test] adapt_component body M-2395 sintético (literales plantilla)")
    raw = {
        "_index": 4,
        "body_id": 1710936178,
        "volume": 38400000.0,    # 38400 cm³
        "surfarea": 12000.0,     # 120 cm²
        "cantidad": 4,           # del COM GetQuantityBySolidEntity
        "_raw_fields": {
            "Posición": "1002",
            "Descripción": "Punzon Silueta",
            "Material": "1.2379",
            "Tratamiento": "60 ±2HRC",
            "Acabado": "Balinit Triton Star",
            "Medidas Netas": "X11.6 x Y84.7 x Z80",
            "Medidas Brutas": "X15 x Y90 x Z85",
            "Revisión": "0",
            "Cantidad": "4",
            "Proveedor": "Moldetipo",
            "Util Nº": "M-2395",
        },
    }
    c, info = adapt_component(raw)
    ok = True
    ok &= _assert_eq(c is not None, True, "no skipped")
    ok &= _assert_eq(c["position_code"], "1002", "position_code zero-pad 4")
    ok &= _assert_eq(c["tipo_componente"], "punzon", "tipo inferido punzon")
    ok &= _assert_eq(c["material"], "1.2379", "material")
    ok &= _assert_close(c["dureza_hrc"], 60.0, "dureza_hrc")
    ok &= _assert_eq(c["cantidad"], 4, "cantidad")
    ok &= _assert_eq(c["recubrimiento"], "TiAlN", "recubrimiento normalizado")
    ok &= _assert_eq(c["tratamiento_termico"], "60 ±2HRC", "tratamiento_termico")
    ok &= _assert_eq(c["version"], 1, "version")
    ok &= _assert_close(c["bbox_x_mm"], 11.6, "bbox_x")
    ok &= _assert_close(c["bbox_y_mm"], 84.7, "bbox_y")
    ok &= _assert_close(c["bbox_z_mm"], 80.0, "bbox_z")
    ok &= _assert_close(c["volumen_cm3"], 38400.0, "volumen_cm3")
    ok &= _assert_close(c["area_total_cm2"], 120.0, "area_total_cm2")
    ok &= _assert_eq(c["visi_body_name"], "Punzon Silueta", "visi_body_name")
    # Proveedor + medidas_brutas ahora en componente (no info_extra)
    ok &= _assert_eq(c["proveedor"], "Moldetipo", "proveedor en componente")
    ok &= _assert_eq(c["medidas_brutas"], "X15 x Y90 x Z85", "medidas_brutas en componente")
    ok &= _assert_eq(info["util_n"], "M-2395", "util_n en info")
    return ok


def test_adapt_component_zero_pad():
    print("\n[test] position_code zero-padding")
    raw = {"_raw_fields": {"Posición": "12", "Descripción": "Punzon"}}
    c, _ = adapt_component(raw)
    return _assert_eq(c["position_code"], "0012", "'12' → '0012'")


def test_adapt_component_fallback_codigo():
    print("\n[test] fallback Posición vacía → Codigo")
    raw = {"_raw_fields": {"Codigo": "3210", "Descripción": "Matriz"}}
    c, _ = adapt_component(raw)
    return _assert_eq(c["position_code"], "3210", "Codigo como fallback")


def test_adapt_component_fallback_articulo():
    print("\n[test] fallback Posición y Codigo vacíos → Artículo")
    raw = {"_raw_fields": {"Artículo": "1111", "Descripción": "Punzon"}}
    c, _ = adapt_component(raw)
    return _assert_eq(c["position_code"], "1111", "Artículo como fallback")


def test_adapt_component_fuera_plantilla():
    print("\n[test] adapt_component detecta fields fuera de plantilla")
    raw = {
        "_raw_fields": {
            "Posición": "2042",
            "Descripción": "Matriz",
            "Tratamiento": "62 HRC",
            "Acabado": "DLC",
            "CampoInventado": "X",            # NO está en plantilla Recanvis
            "OtroExtraño": "Y",               # tampoco
        },
    }
    c, info = adapt_component(raw)
    ok = True
    ok &= _assert_eq(c is not None, True, "componente no skipped")
    ok &= _assert_eq(c["recubrimiento"], "DLC", "recubrimiento DLC")
    fp = info["fuera_plantilla"]
    ok &= _assert_eq("CampoInventado" in fp, True, "CampoInventado detectado")
    ok &= _assert_eq("OtroExtraño" in fp, True, "OtroExtraño detectado")
    return ok


def test_adapt_payload_completo():
    print("\n[test] adapt_extractor_payload conjunto")
    raw_payload = {
        "wkf_file": "F:/Troquel/M-2395.wkf",
        "die_number": "M-2395",
        "bodies_total": 3,
        "components": [
            {
                "_raw_fields": {
                    "Posición": "1002", "Descripción": "Punzon", "Material": "1.2379",
                    "Util Nº": "M-2395",
                },
            },
            {"_raw_fields": {"Descripción": "Body sin posicion"}},  # skipped
            {
                "_raw_fields": {
                    "Posición": "2042", "Descripción": "Matriz", "Material": "1.2842",
                    "Util Nº": "M-2395",
                },
            },
        ],
    }
    payload, stats = adapt_extractor_payload(raw_payload)
    ok = True
    ok &= _assert_eq(stats["total_raw"], 3, "total_raw=3")
    ok &= _assert_eq(stats["importable"], 2, "importable=2")
    ok &= _assert_eq(stats["skipped_by_reason"].get("no_posicion", 0), 1, "skipped 1 no_posicion")
    ok &= _assert_eq(payload["die_number"], "M-2395", "die_number")
    ok &= _assert_eq(stats["util_n_detected"], ["M-2395"], "util_n_detected")
    ok &= _assert_eq(len(stats["template_obligatorios"]), 11, "11 obligatorios reportados")
    # Override
    payload2, _ = adapt_extractor_payload(
        {**raw_payload, "die_number": "?"}, die_number_override="M-9999",
    )
    ok &= _assert_eq(payload2["die_number"], "M-9999", "override die_number")
    # Sin die_number ni util_n ni override → error
    raised = False
    try:
        adapt_extractor_payload({"components": [{"_raw_fields": {"Posición": "1001"}}]})
    except ValueError:
        raised = True
    ok &= _assert_eq(raised, True, "ValueError sin die_number")
    # die_number auto desde util_n único cuando extractor no lo trae
    payload3, _ = adapt_extractor_payload({"components": raw_payload["components"]})
    ok &= _assert_eq(payload3["die_number"], "M-2395", "auto die_number desde util_n único")
    return ok


def main() -> int:
    tests = [
        test_template_load,
        test_normalizar_acabado,
        test_medidas_netas,
        test_tratamiento,
        test_revision,
        test_cantidad,
        test_tipo,
        test_adapt_component_skip,
        test_adapt_component_skip_alfanumerico,
        test_adapt_component_completo,
        test_adapt_component_zero_pad,
        test_adapt_component_fallback_codigo,
        test_adapt_component_fallback_articulo,
        test_adapt_component_fuera_plantilla,
        test_adapt_payload_completo,
    ]
    results = [t() for t in tests]
    passed = sum(1 for r in results if r)
    total = len(results)
    print(f"\n{'=' * 50}")
    print(f"  {passed}/{total} tests pasados")
    print(f"{'=' * 50}")
    return 0 if passed == total else 1


if __name__ == "__main__":
    sys.exit(main())
