"""
VISI Headless Extract — extrae componentes de un .wkf sin abrir VISI manualmente.

Arranca VISI 2025.2 en background (Visible=False), abre el archivo, lee de cada
body las propiedades estandar (posicion, descripcion, revision, cantidad,
material, tratamiento, acabado, medidas netas, util nº) y vuelca a JSON.

Si VISI ya esta corriendo con el archivo abierto, reusa esa instancia.

Uso:
    F:\\PaverOS\\backend\\.venv\\Scripts\\python.exe visi_headless_extract.py F:\\Troquel\\M-2395.wkf
    F:\\PaverOS\\backend\\.venv\\Scripts\\python.exe visi_headless_extract.py F:\\Troquel\\M-2395.wkf --json out.json --csv out.csv
"""
from __future__ import annotations

import argparse
import csv
import json
import os
import re
import sys
import time
from pathlib import Path

try:
    import win32com.client
    import pythoncom
except ImportError as e:
    print(f"FAIL: pywin32 no disponible ({e}). Instala: pip install pywin32", file=sys.stderr)
    sys.exit(1)


PROGIDS = [
    "VISICAD.VISIApplication",      # VISI 2025.2 real (verificado en HKCR)
    "VISICAD.VISIApplication.1",
    "VISI.Application", "Visi.Application",
    "VISI2025.Application", "VISI2.Application",
]

# Mapeo propiedad logica -> aliases en VISI (orden = prioridad)
PROPERTY_ALIASES = {
    "posicion":       ["Posición", "Posicion", "Position", "Pos"],
    "descripcion":    ["Descripción", "Descripcion", "Description"],
    "revision":       ["Edición", "Edicion", "Revisión", "Revision", "Rev"],
    "cantidad":       ["Cantidad", "Quantity", "Qty"],
    "material":       ["Material"],
    "tratamiento":    ["Tratamiento", "Treatment"],
    "acabado":        ["Acabado", "Finish", "Surface"],
    "medidas_netas":  ["Medidas Netas", "Medidas netas", "Net Size", "NetSize"],
    "util_n":         ["Util Nº", "Util No", "UtilNo", "Util N°", "Util N"],
}


def safe(obj, name, default=None):
    try:
        return getattr(obj, name)
    except Exception:
        return default


def get_count(coll):
    try:
        return int(coll.Count)
    except Exception:
        try:
            return len(coll)
        except Exception:
            return None


def read_body_property(body, prop_name: str) -> str:
    """Lee una propiedad estandar de un body VISI. Devuelve '' si no existe."""
    # Metodo 1: GetUserAttribute / GetProperty
    for method in ("GetUserAttribute", "GetProperty", "GetAttribute", "Property"):
        m = safe(body, method, None)
        if m is None or not callable(m):
            continue
        try:
            v = m(prop_name)
            if v is not None:
                s = str(v).strip()
                if s:
                    return s
        except Exception:
            continue

    # Metodo 2: Properties / UserAttributes collection
    for coll_name in ("Properties", "UserAttributes", "Attributes"):
        coll = safe(body, coll_name, None)
        if coll is None:
            continue
        try:
            # Algunos VISI exponen Properties.Item("PropName").Value
            item = coll.Item(prop_name) if hasattr(coll, "Item") else None
            if item is not None:
                val = safe(item, "Value", None) or safe(item, "Text", None)
                if val is not None:
                    s = str(val).strip()
                    if s:
                        return s
        except Exception:
            pass

    # Metodo 3: getattr directo (VISI a veces expone como atributos)
    attr_key = re.sub(r"[^a-zA-Z0-9_]", "", prop_name)
    v = safe(body, attr_key, None)
    if v is not None and not callable(v):
        s = str(v).strip()
        if s:
            return s

    return ""


def extract_component(body) -> dict:
    """Extrae las 9 propiedades estandar de un body."""
    comp = {}
    for logical, aliases in PROPERTY_ALIASES.items():
        value = ""
        for alias in aliases:
            value = read_body_property(body, alias)
            if value:
                break
        comp[logical] = value
    # Anadir metadatos auxiliares (nombre body, type)
    comp["_body_name"] = str(safe(body, "Name", "") or "")
    comp["_body_index"] = int(safe(body, "Index", 0) or 0)
    return comp


def get_or_start_visi():
    """Conecta a VISI corriendo o arranca nueva instancia headless."""
    for pid in PROGIDS:
        try:
            visi = win32com.client.GetActiveObject(pid)
            return visi, False
        except (pythoncom.com_error, Exception):
            continue

    last_err = None
    for pid in PROGIDS:
        try:
            visi = win32com.client.Dispatch(pid)
            try:
                visi.Visible = False  # headless si lo soporta
            except Exception:
                pass
            return visi, True
        except Exception as e:
            last_err = e
            continue
    raise RuntimeError(f"No se pudo arrancar VISI: {last_err}")


def already_open(visi, file_path: str):
    target = Path(file_path).resolve()
    docs = safe(visi, "Documents", None)
    if docs is None:
        return None
    cnt = get_count(docs)
    if cnt is None or cnt == 0:
        return None
    for i in range(1, cnt + 1):
        try:
            d = docs.Item(i) if hasattr(docs, "Item") else docs[i]
            fn = safe(d, "FullName", None) or safe(d, "Path", None) or safe(d, "Name", None)
            if fn and Path(str(fn)).resolve() == target:
                return d
        except Exception:
            continue
    return None


def open_document(visi, file_path: str):
    """Abre archivo .wkf via Application.OpenFile (API real VISI 2025.2).

    Signature: OpenFile(path, flag) — flag=0 abre normal.
    """
    try:
        result = visi.OpenFile(file_path, 0)
        return visi
    except Exception as e:
        print(f"  [err] OpenFile() fallo: {e}", file=sys.stderr)
        raise


def get_bodies(visi):
    """Obtiene lista de IDs de bodies via GetLatestMergedBodies."""
    try:
        bodies_ids = visi.GetLatestMergedBodies()
        if bodies_ids is None:
            return None, None, 0
        # Convertir tuple/list COM SafeArray a Python list
        try:
            ids_list = list(bodies_ids)
        except TypeError:
            return None, "GetLatestMergedBodies", 0
        return ids_list, "GetLatestMergedBodies", len(ids_list)
    except Exception as e:
        print(f"  [err] GetLatestMergedBodies() fallo: {e}", file=sys.stderr)
        return None, None, 0


def main():
    parser = argparse.ArgumentParser(description="VISI Headless Extract — extrae componentes con propiedades estandar")
    parser.add_argument("wkf_file", help="Ruta .wkf (ej F:\\Troquel\\M-2395.wkf)")
    parser.add_argument("--json", help="Ruta salida JSON")
    parser.add_argument("--csv", help="Ruta salida CSV")
    parser.add_argument("--keep-doc", action="store_true", help="Debug: no cerrar documento tras leer")
    parser.add_argument("--keep-visi", action="store_true", help="Debug: no quit VISI tras leer")
    parser.add_argument("--limit", type=int, default=0, help="Limitar a N bodies (debug)")
    args = parser.parse_args()

    file_path = os.path.abspath(args.wkf_file)
    if not os.path.isfile(file_path):
        print(f"[FAIL] archivo no existe: {file_path}", file=sys.stderr)
        return 1

    print(f"[INFO] Conectando a VISI...", file=sys.stderr)
    visi, started_by_us = get_or_start_visi()
    print(f"[OK] VISI {'arrancado headless' if started_by_us else 'instancia activa reusada'}", file=sys.stderr)

    # VISI 2025.2 mantiene UN solo documento activo (no Documents multi-collection).
    # Detectar si ya hay archivo abierto y si coincide con el target.
    current_wkf = ""
    try:
        current_wkf = str(visi.GetWkfFile() or "")
    except Exception:
        pass

    target_path = Path(file_path).resolve()
    if current_wkf and Path(current_wkf).resolve() == target_path:
        print(f"[INFO] Archivo ya abierto: {current_wkf}", file=sys.stderr)
        opened_by_us = False
    else:
        if current_wkf:
            print(f"[INFO] Otro archivo abierto ({current_wkf}). Cargando target...", file=sys.stderr)
        else:
            print(f"[INFO] Abriendo {file_path}...", file=sys.stderr)
        open_document(visi, file_path)
        opened_by_us = True
        time.sleep(2)

    ids_list, source, cnt = get_bodies(visi)
    if ids_list is None or cnt == 0:
        print("[FAIL] No se encontraron bodies (GetLatestMergedBodies vacio).", file=sys.stderr)
        print("       Posible causa: el archivo no se cargo correctamente.", file=sys.stderr)
        if started_by_us and not args.keep_visi:
            try: visi.Exit()
            except Exception: pass
        return 3

    print(f"[OK] Archivo cargado. {source}() = {cnt} bodies", file=sys.stderr)

    take = cnt if args.limit == 0 else min(cnt, args.limit)
    print(f"[INFO] Extrayendo propiedades de {take} bodies...", file=sys.stderr)

    components = []
    for i, body_id in enumerate(ids_list[:take], start=1):
        try:
            body = visi.GetBodyFromID(body_id)
        except Exception as e:
            print(f"  [warn] GetBodyFromID({body_id}) error: {e}", file=sys.stderr)
            continue
        if body is None:
            continue
        comp = extract_component(body)
        comp["_visi_id"] = body_id
        if comp.get("posicion") or comp.get("descripcion") or comp.get("util_n"):
            components.append(comp)
        if i % 100 == 0:
            print(f"  ... procesados {i}/{take}", file=sys.stderr)

    # Cleanup: VISI no tiene Close por documento (flat API), solo Quit/Exit
    if started_by_us and not args.keep_visi:
        try:
            visi.Exit()
            print(f"[INFO] VISI cerrado", file=sys.stderr)
        except Exception:
            pass

    # Output
    result = {
        "wkf_file": file_path,
        "bodies_total": cnt,
        "components_with_data": len(components),
        "components": components,
    }

    output_json = json.dumps(result, indent=2, ensure_ascii=False, default=str)
    if args.json:
        Path(args.json).write_text(output_json, encoding="utf-8")
        print(f"[OK] JSON guardado: {args.json}", file=sys.stderr)
    else:
        print(output_json)

    if args.csv:
        with open(args.csv, "w", newline="", encoding="utf-8") as f:
            fields = list(PROPERTY_ALIASES.keys()) + ["_body_name", "_body_index"]
            writer = csv.DictWriter(f, fieldnames=fields)
            writer.writeheader()
            for c in components:
                writer.writerow(c)
        print(f"[OK] CSV guardado: {args.csv}", file=sys.stderr)

    print("", file=sys.stderr)
    print(f"=== RESUMEN ===", file=sys.stderr)
    print(f"  Bodies totales: {cnt}", file=sys.stderr)
    print(f"  Con datos extraidos: {len(components)}", file=sys.stderr)
    return 0


if __name__ == "__main__":
    sys.exit(main())
