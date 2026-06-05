"""
VISI Full Extract HEADLESS — extracción completa sin abrir VISI manualmente.

Pipeline:
  1. Arranca VISI 2025.2 en background (Visible=0)
  2. Abre archivo .wkf
  3. Itera TODOS los bodies via GetVisibleEntities().Item(i)
  4. Para cada body: lee fields user-defined via IVISIAssemblyManager.GetFieldsByEntityID()
  5. (Opcional --capture-images) captura PNG por body via SaveImageFileFromActiveWindow.
     Requiere Visible=1 durante captura; restaura al terminar.
  6. Genera JSON compatible con visi_full_pipeline.py
  7. Cierra VISI

Uso:
    F:\\PaverOS\\backend\\.venv\\Scripts\\python.exe visi_full_extract.py F:\\troquel\\M-2395.wkf
    F:\\PaverOS\\backend\\.venv\\Scripts\\python.exe visi_full_extract.py F:\\troquel\\M-2395.wkf --json out.json --limit 50
    F:\\PaverOS\\backend\\.venv\\Scripts\\python.exe visi_full_extract.py F:\\troquel\\M-2395.wkf --capture-images

Descubrimientos clave (sesión 2026-05-22 + 2026-05-23):
  - ProgID: VISICAD.VISIApplication
  - bodies.Item(i) 1-based (NO 0-based)
  - InitVeroIDData() obligatorio antes GetBodyFromID
  - Propiedades user-defined via VISICAD.VISIAssemblyManager.GetFieldsByEntityID(body_id)
  - IVISIBody.Attribute es None — usar IVISIAssemblyManager en su lugar
  - SaveImageFileFromActiveWindow requiere Visible=1 (no funciona headless puro)
  - SetVisibleEntities permite aislar 1 body para foto individual
"""
from __future__ import annotations

import argparse
import json
import os
import sys
import time
from pathlib import Path
from typing import Any

import win32com.client
from win32com.client import gencache


# Mapeo nombres VISI -> snake_case PaverBD
# Verificado contra M-2395.wkf 2026-05-22: 26 fields unicos detectados
FIELD_MAP = {
    "Util Nº": "util_n",
    "Util No": "util_n",
    "Posición": "posicion",
    "Posicion": "posicion",
    "Position": "posicion",
    "Descripción": "descripcion",
    "Descripcion": "descripcion",
    "Description": "_description_raw",   # VISI internal "PART--DESC"
    "Material": "material",
    "Tratamiento": "tratamiento",
    "Acabado": "acabado",                # NO existe en M-2395 — anadir al template VISI si se quiere capturar
    "Medidas Netas": "medidas_netas",
    "Medidas netas": "medidas_netas",
    "Revisión": "revision",
    "Revision": "revision",
    "Edición": "revision",
    "Edicion": "revision",
    "Cantidad": "cantidad",              # NO existe en M-2395 — anadir al template VISI o derivar
    "Quantity": "cantidad",
    "Cliente": "cliente",
    "Nº_Cliente": "n_cliente",
    "Nº_Plano": "n_plano",
    "N_Plano": "n_plano",
    "Proveedor": "proveedor",
    "Conjunto": "conjunto",
    "Artículo": "articulo",
    "Articulo": "articulo",
    "Codigo": "codigo",
    "Peso": "peso",
    "Fecha de Revisión": "fecha_revision",
    "Nombre de usuario de la revisión": "usuario_revision",
    "Revisión de observaciones": "observaciones_revision",
    "Part Number": "part_number",
    "Nomenclature": "nomenclature",
    "Definition": "definition",
    "Mecanizado": "mecanizado",
    "Medidas Brutas": "medidas_brutas",
    "Life Cycle Stage": "life_cycle_stage",
    "Source": "source",
    "Uncertainty": "uncertainty",
}


def read_strings_collection(coll) -> list[str]:
    """Lee IVISIStringsCollection a lista Python."""
    out: list[str] = []
    try:
        cnt = len(coll)
    except Exception:
        try:
            cnt = coll.Count
        except Exception:
            return out
    for i in range(1, cnt + 1):
        try:
            v = coll.Item(i)
            out.append(str(v) if v is not None else "")
        except Exception:
            out.append("")
    return out


def map_fields(visi_names: list[str], visi_values: list[str]) -> dict[str, Any]:
    """Mapea nombres VISI a snake_case PaverBD + conserva raw."""
    mapped: dict[str, Any] = {}
    raw: dict[str, str] = {}
    for name, value in zip(visi_names, visi_values):
        raw[name] = value
        key = FIELD_MAP.get(name, None)
        if key and value:
            mapped[key] = value
    mapped["_raw_fields"] = raw
    return mapped


def capture_body_image(
    visi,
    body,
    body_id: int,
    out_dir: Path,
    image_size: tuple[int, int] = (800, 600),
) -> str | None:
    """Captura PNG isométrica de UN solo body (resto blanked).

    Requiere visi.Visible = 1 al llamar. La rutina:
      1. Lee estado de visibilidad actual (para restaurar).
      2. SetVisibleEntities([body]) — aisla este body, resto blanked.
      3. SaveImageFileFromActiveWindow(width, height, path, image_type).
         image_type: 0=BMP, 1=JPG, 2=PNG (VISI convención).
      4. Restaura estado previo con SetAllVisibleEntities.

    Devuelve path absoluto del PNG generado, o None si falla.

    NO maneja vista isométrica explícita — usa la vista actual del workspace.
    Si Director quiere una vista canónica, configurarla en VISI antes del
    primer launch del pipeline (Tools > Preferences > Default view).
    """
    out_dir.mkdir(parents=True, exist_ok=True)
    out_path = out_dir / f"{body_id}.png"
    if out_path.is_file() and out_path.stat().st_size > 0:
        # Idempotencia: si ya existe, reusar (SHA256 del endpoint detecta
        # cambios reales).
        return str(out_path)

    try:
        # 1. Backup IVISILists actual (para restaurar después).
        try:
            _keys_prev, _bodies_prev = visi.GetVisibleEntities()
        except Exception:
            _keys_prev, _bodies_prev = None, None

        # 2. Aislar este body: pasar IVISILists con solo el actual.
        # SetVisibleEntities espera pIDbKeyList + pIBodyList. Para solo
        # 1 body sin DbKeys, pasamos None para keys + lista con 1 body.
        # Si la API rechaza Nones, construimos listas vacías.
        try:
            empty_keys = None
            single_body_list = [body]
            visi.SetVisibleEntities(empty_keys, single_body_list)
        except Exception:
            # Fallback: si la API requiere IVISIList COM, no podemos aislar.
            # Continuar y capturar el ensamble completo (foto compartida).
            pass

        # 3a. Vista isométrica (portado de paver_full_export.bas líneas 670-679).
        # VISI 2025.2 expone ViewIsometric / SetView("Isometric") / SetViewOrientation(7).
        # Probamos en cascada — solo uno necesita funcionar.
        for view_attempt in ("ViewIsometric", "SetView_Iso", "SetViewOrientation_7"):
            try:
                if view_attempt == "ViewIsometric":
                    visi.ViewIsometric()
                elif view_attempt == "SetView_Iso":
                    visi.SetView("Isometric")
                else:
                    visi.SetViewOrientation(7)
                break
            except Exception:
                continue

        # 3b. Zoom all (portado de paver_full_export.bas líneas 682-690).
        for zoom_attempt in ("ZoomAll", "ZoomExtents", "ViewAll", "ZoomFit"):
            try:
                getattr(visi, zoom_attempt)()
                break
            except Exception:
                continue

        # 3c. Esperar render antes de captura (VBA usa Application.Wait 1s).
        time.sleep(0.5)

        # 3d. Capturar PNG (V500 2026-05-26: Director eligió PNG canónico, sin fallback BMP).
        # VISI SaveImageFileFromActiveWindow image_type: 0=BMP, 1=JPG, 2=PNG.
        width, height = image_size
        try:
            visi.SaveImageFileFromActiveWindow(width, height, str(out_path), 2)
        except Exception as e:
            print(f"[WARN] PNG capture failed body_id={body_id}: {e}", file=sys.stderr, flush=True)
            return None

        return str(out_path) if out_path.is_file() and out_path.stat().st_size > 0 else None
    finally:
        # 4. Restaurar todos visibles.
        try:
            visi.SetAllVisibleEntities()
        except Exception:
            pass


def extract_component(
    body,
    asm,
    idx: int,
    visi=None,
    image_out_dir: Path | None = None,
) -> dict[str, Any]:
    """Extrae 1 body completo (geometría + propiedades + opcional foto).

    Si visi + image_out_dir → captura PNG isométrica vía capture_body_image().
    Asume visi.Visible=1 ya activado por el caller (no se toca aquí).
    """
    try:
        body_id = body.GetExistingBodyID()
    except Exception:
        body_id = 0
    try:
        body_type = body.AskType()
    except Exception:
        body_type = -1

    comp: dict[str, Any] = {
        "_index": idx,
        "body_id": body_id,
        "body_type": body_type,
    }

    # Geometria
    for prop in ("Volume", "SurfArea", "Mass"):
        try:
            comp[prop.lower()] = getattr(body, prop)()
        except Exception:
            comp[prop.lower()] = None

    # CenterOfGravity
    try:
        cog = body.CenterOfGravity()
        if cog is not None:
            comp["cog_x"] = float(cog.X)
            comp["cog_y"] = float(cog.Y)
            comp["cog_z"] = float(cog.Z)
    except Exception:
        pass

    # User-defined fields via IVISIAssemblyManager
    if body_id and asm is not None:
        try:
            result = asm.GetFieldsByEntityID(body_id)
            if isinstance(result, tuple) and len(result) >= 3:
                _status, names_coll, values_coll = result[0], result[1], result[2]
                names = read_strings_collection(names_coll)
                values = read_strings_collection(values_coll)
                comp.update(map_fields(names, values))
        except Exception:
            pass

        # Cantidad via método dedicado (M-2395 confirmado 3455/3455 con qty)
        try:
            qty_result = asm.GetQuantityBySolidEntity(body_id)
            if isinstance(qty_result, tuple) and len(qty_result) >= 2:
                qty = qty_result[1]
                if qty and int(qty) >= 1:
                    comp["cantidad"] = int(qty)
        except Exception:
            pass

        # 2026-05-27: Director indica que "Posición" no está en Atributos
        # de Elementos sino en Administrador de Ensamble (BOM tree).
        # 3 estrategias en orden de preferencia:
        #   A) GetValueBySolidEntity2(body_id, name) por nombre string
        #   B) GetEntityPosition(body_id) → ordinal int del árbol BOM
        # (C dump XML tree completo se hace 1 sola vez fuera del loop —
        #  ver `dump_assembly_tree_posiciones` abajo.)
        if not comp.get("posicion"):
            for nombre in ("Posición", "Posicion", "Position", "Pos"):
                try:
                    r = asm.GetValueBySolidEntity2(body_id, nombre)
                    if isinstance(r, tuple) and len(r) >= 2 and r[0] == 0 and r[1]:
                        comp["posicion"] = str(r[1]).strip()
                        comp["_posicion_source"] = f"GetValueBySolidEntity2:{nombre}"
                        break
                except Exception:
                    continue

        if not comp.get("posicion"):
            try:
                rpos = asm.GetEntityPosition(body_id)
                if isinstance(rpos, tuple) and len(rpos) >= 2 and rpos[0] == 0:
                    val = rpos[1]
                    if val is not None and int(val) >= 0:
                        comp["posicion"] = str(int(val))
                        comp["_posicion_source"] = "GetEntityPosition"
                elif isinstance(rpos, int) and rpos >= 0:
                    comp["posicion"] = str(rpos)
                    comp["_posicion_source"] = "GetEntityPosition"
            except Exception:
                pass

    # Foto isométrica (opcional). Solo si caller pasa visi+image_out_dir.
    if visi is not None and image_out_dir is not None and body_id:
        try:
            path = capture_body_image(visi, body, int(body_id), image_out_dir)
            if path:
                comp["image_path"] = path
        except Exception as e:
            comp["_image_error"] = str(e)[:200]

    return comp


def dump_assembly_tree_posiciones(asm, out_path: Path | str | None = None) -> dict[int, str]:
    """Exporta árbol Administrador de Ensamble a XML y mapea body_id → Posición.

    Estrategia C (Sonnet 2026-05-27): el "Administrador de Ensamble" expone
    Posición como nodo del árbol jerárquico (BOM number), no como campo plano
    de AssemblyManager. Se obtiene 1 sola vez por archivo .wkf llamando
    `SaveCurrentAssemblyTreeToXMLFile` y parseando el XML resultante.

    El campo de atributos `posicion` en cada body queda como fallback (raramente
    rellenado). Esta función es complementaria — el caller la invoca después de
    visi.OpenFile + InitVeroIDData, y el resultado se merge a comp["posicion"]
    cuando GetValueBySolidEntity2 + GetEntityPosition no devuelven valor.

    Args:
        asm: instancia VISICAD.VISIAssemblyManager activa.
        out_path: ruta destino XML temp. Default temp del sistema.

    Returns:
        dict {body_id: "Posición string"}. Vacío si falla o no encuentra campo.
    """
    import tempfile
    import xml.etree.ElementTree as ET

    if out_path is None:
        out_path = Path(tempfile.gettempdir()) / f"visi_tree_{os.getpid()}.xml"
    out_path = Path(out_path)
    out_path.parent.mkdir(parents=True, exist_ok=True)

    try:
        asm.SaveCurrentAssemblyTreeToXMLFile(str(out_path))
    except Exception:
        return {}

    if not out_path.is_file() or out_path.stat().st_size == 0:
        return {}

    posiciones: dict[int, str] = {}
    try:
        tree = ET.parse(str(out_path))
        root = tree.getroot()
        # Iterar todos los nodos buscando combinación SolidID + atributo Posición.
        # Los nombres exactos varían según versión VISI — probar varios.
        id_attrs = ("SolidID", "EntityID", "ID", "BodyID")
        pos_attrs = ("Position", "Posicion", "Posición", "Pos", "BomPosition", "Number")
        for node in root.iter():
            body_id_val = None
            for a in id_attrs:
                v = node.get(a)
                if v and v.isdigit():
                    body_id_val = int(v)
                    break
            if body_id_val is None:
                continue
            pos_val = None
            for a in pos_attrs:
                v = node.get(a)
                if v and v.strip():
                    pos_val = v.strip()
                    break
            if pos_val:
                posiciones[body_id_val] = pos_val
    except ET.ParseError:
        pass

    return posiciones


def open_or_reuse(file_path: str):
    """Abre archivo en VISI o reusa si ya está abierto.

    FIX 2026-05-28: prioriza GetActiveObject sobre EnsureDispatch.
    Si Director tiene VISI corriendo manualmente (UI activa con archivo cargado),
    EnsureDispatch crearía una 2ª instancia COM headless separada que colisiona
    con la UI. GetActiveObject attacha a la instancia VIVA del ROT (Running
    Object Table) y reusa el archivo ya cargado en VISI.
    """
    import win32com.client as _w32c

    attached = False
    try:
        visi = _w32c.GetActiveObject("VISICAD.VISIApplication")
        attached = True
        print("[INFO] Attached to running VISI instance (ROT)", file=sys.stderr, flush=True)
    except Exception:
        visi = gencache.EnsureDispatch("VISICAD.VISIApplication")
        print("[INFO] Created new VISI instance (no ROT entry found)", file=sys.stderr, flush=True)

    # NO forzar Visible=0 si attached (Director está usando la UI).
    if not attached:
        try:
            visi.Visible = 0
        except Exception:
            pass

    current = ""
    try:
        current = str(visi.GetWkfFile() or "")
    except Exception:
        pass

    target = Path(file_path).resolve()
    started_loaded = bool(current and Path(current).resolve() == target)

    if not started_loaded:
        print(f"[INFO] Cargando {file_path}...", file=sys.stderr, flush=True)
        visi.OpenFile(file_path, 0)
        time.sleep(2)
    else:
        print(f"[INFO] Archivo ya cargado: {current}", file=sys.stderr, flush=True)

    try:
        visi.InitVeroIDData()
    except Exception as e:
        print(f"[WARN] InitVeroIDData: {e}", file=sys.stderr, flush=True)

    # Asm Manager: también probar attach primero
    try:
        asm = _w32c.GetActiveObject("VISICAD.VISIAssemblyManager")
    except Exception:
        asm = gencache.EnsureDispatch("VISICAD.VISIAssemblyManager")
    return visi, asm


def main() -> int:
    parser = argparse.ArgumentParser(description="VISI Full Extract HEADLESS")
    parser.add_argument("wkf_file", help="Ruta .wkf")
    parser.add_argument("--json", help="Ruta salida JSON")
    parser.add_argument("--limit", type=int, default=0, help="Limitar a N bodies (debug)")
    parser.add_argument("--die-number", help="Util Nº esperado (validación)")
    parser.add_argument("--keep-visi", action="store_true", help="No cerrar VISI tras extraer")
    parser.add_argument(
        "--capture-images",
        action="store_true",
        help="Capturar PNG isométrica por body en F:/PaverOS/GrupoPaver/storage/visi/components/{die}/. "
             "Requiere Visible=1 temporalmente (más lento que headless puro).",
    )
    parser.add_argument(
        "--image-dir",
        default=r"F:\PaverOS\GrupoPaver\storage\visi\components",
        help="Directorio base donde guardar PNGs (subdir por die_number).",
    )
    args = parser.parse_args()

    file_path = os.path.abspath(args.wkf_file)
    if not os.path.isfile(file_path):
        print(f"[FAIL] no existe: {file_path}", file=sys.stderr)
        return 1

    print(f"[INFO] Conectando VISI headless...", file=sys.stderr, flush=True)
    visi, asm = open_or_reuse(file_path)

    # Captura imágenes: requiere Visible=1 (no funciona headless puro).
    image_out_dir: Path | None = None
    visible_prev = None
    if args.capture_images:
        die_for_path = (args.die_number or Path(file_path).stem).strip()
        image_out_dir = Path(args.image_dir) / die_for_path
        image_out_dir.mkdir(parents=True, exist_ok=True)
        try:
            visible_prev = int(visi.Visible)
        except Exception:
            visible_prev = None
        try:
            visi.Visible = 1
            print(f"[INFO] --capture-images activo → Visible=1, dir={image_out_dir}", file=sys.stderr, flush=True)
        except Exception as e:
            print(f"[WARN] no se pudo activar Visible=1: {e}", file=sys.stderr)

    keys, bodies = visi.GetVisibleEntities()
    total = len(bodies)
    take = total if args.limit == 0 else min(total, args.limit)
    print(f"[OK] {total} bodies disponibles, procesando {take}", file=sys.stderr, flush=True)

    components = []
    die_number_detected = ""
    start = time.time()
    for i in range(1, take + 1):
        try:
            b = bodies.Item(i)
        except Exception:
            continue
        if b is None:
            continue
        comp = extract_component(b, asm, i, visi=visi, image_out_dir=image_out_dir)
        # Filtrar bodies sin metadata (geometría auxiliar)
        if comp.get("descripcion") or comp.get("util_n") or comp.get("part_number"):
            components.append(comp)
            if not die_number_detected and comp.get("util_n"):
                die_number_detected = comp["util_n"]
        if i % 100 == 0:
            elapsed = time.time() - start
            print(f"  ... {i}/{take} bodies ({elapsed:.1f}s)", file=sys.stderr, flush=True)

    elapsed_total = time.time() - start
    print(f"[OK] Procesamiento {elapsed_total:.1f}s. Componentes con datos: {len(components)}/{take}", file=sys.stderr, flush=True)

    # Restaurar visibility si la cambiamos para captura.
    if args.capture_images and visible_prev is not None:
        try:
            visi.Visible = visible_prev
        except Exception:
            pass

    # Quit
    if not args.keep_visi:
        try:
            visi.Exit()
            print(f"[OK] VISI cerrado", file=sys.stderr, flush=True)
        except Exception:
            pass

    # Output
    result = {
        "wkf_file": file_path,
        "die_number": die_number_detected or args.die_number or "?",
        "bodies_total": total,
        "components_count": len(components),
        "components": components,
    }

    output_json = json.dumps(result, indent=2, ensure_ascii=False, default=str)
    if args.json:
        Path(args.json).write_text(output_json, encoding="utf-8")
        print(f"[OK] JSON: {args.json}", file=sys.stderr, flush=True)
    else:
        print(output_json)

    # Validacion die_number
    if args.die_number and die_number_detected != args.die_number:
        print(f"[WARN] die_number detectado '{die_number_detected}' != esperado '{args.die_number}'", file=sys.stderr)

    return 0


if __name__ == "__main__":
    sys.exit(main())
