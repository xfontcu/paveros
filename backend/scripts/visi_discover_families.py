"""
VISI Discover Families/Workgroups/Tree — lectura no destructiva.

OBJETIVO: identificar como VISI 2025.2 agrupa bodies en "familias",
"workgroups", "layers" o "trees" — para que la macro paver_full_export.bas
pueda filtrar SOLO los componentes de la familia "troquel" en lugar de
TODOS los bodies del documento.

Precondicion: VISI 2025.2 abierto con F:\\Troquel\\M-2395.wkf cargado.

Uso:
    F:\\PaverOS\\backend\\.venv\\Scripts\\python.exe F:\\PaverOS\\backend\\scripts\\visi_discover_families.py
"""
import json
import sys
from pathlib import Path

try:
    import win32com.client
    import pythoncom
except ImportError as e:
    print(f"FAIL: pywin32 no disponible: {e}", file=sys.stderr)
    sys.exit(1)


# Candidatos COM que pueden agrupar bodies en VISI
GROUPING_CANDIDATES = [
    "Workgroups", "Workgroup",
    "Families", "Family",
    "Layers", "Layer",
    "Groups", "Group",
    "Trees", "Tree", "FeatureTree", "AssemblyTree",
    "Assemblies", "Assembly",
    "Components", "Component",
    "Sets", "Set",
    "Categories", "Category",
    "Folders", "Folder",
    "Parts", "Part",
    "Bodies", "Solids",
]


def safe(obj, name, default=None):
    try:
        v = getattr(obj, name)
        return v
    except Exception:
        return default


def get_count(coll):
    """Return Count of a COM collection, or None."""
    try:
        return int(coll.Count)
    except Exception:
        try:
            return len(coll)
        except Exception:
            return None


def inspect_item(item, idx, depth=0):
    """Print key properties of a single COM item."""
    indent = "  " * depth
    print(f"{indent}[{idx}] {type(item).__name__}")
    # Common naming properties
    for prop in ("Name", "Title", "Description", "Label", "Id", "Type", "TypeName", "Category", "Path"):
        v = safe(item, prop, None)
        if v is None or callable(v):
            continue
        s = repr(v)
        if len(s) > 80:
            s = s[:80] + "..."
        if s and s != "''" and s != 'None':
            print(f"{indent}    {prop} = {s}")
    # Count of children if any
    for child_prop in ("Bodies", "Children", "Items", "Members", "SubGroups", "SubAssemblies", "Components", "Parts"):
        sub = safe(item, child_prop, None)
        if sub is None:
            continue
        cnt = get_count(sub)
        if cnt is not None and cnt > 0:
            print(f"{indent}    .{child_prop} = {cnt} items")


def explore_collection(coll, name, max_items=20, depth=0):
    indent = "  " * depth
    cnt = get_count(coll)
    if cnt is None:
        print(f"{indent}{name}: <sin Count, no es coleccion>")
        return
    print(f"{indent}{name}: Count={cnt}")
    if cnt == 0:
        return
    # Itera elementos
    for i in range(1, min(cnt, max_items) + 1):
        try:
            item = coll.Item(i) if hasattr(coll, "Item") else coll[i]
            inspect_item(item, i, depth + 1)
        except Exception as e:
            print(f"{indent}  [{i}] ERR accediendo item: {type(e).__name__}: {e}")
    if cnt > max_items:
        print(f"{indent}  ... ({cnt - max_items} mas)")


def connect_visi():
    """Conecta a la instancia activa VISI 2025.2."""
    progids = [
        "VISI.Application", "Visi.Application",
        "VISI2025.Application", "VISI2.Application",
    ]
    for progid in progids:
        try:
            visi = win32com.client.GetActiveObject(progid)
            print(f"[OK] Conectado via '{progid}'")
            return visi
        except pythoncom.com_error:
            continue
        except Exception:
            continue

    # Fallback: Running Object Table
    try:
        rot = pythoncom.GetRunningObjectTable()
        ctx = pythoncom.CreateBindCtx(0)
        for moniker in rot.EnumRunning():
            try:
                display_name = moniker.GetDisplayName(ctx, None)
                if "visi" in display_name.lower() or "wkf" in display_name.lower():
                    obj = rot.GetObject(moniker)
                    visi = win32com.client.Dispatch(obj.QueryInterface(pythoncom.IID_IDispatch))
                    print(f"[OK] Conectado via ROT: '{display_name}'")
                    return visi
            except Exception:
                continue
    except Exception:
        pass

    return None


def main():
    visi = connect_visi()
    if visi is None:
        print("[FAIL] No se pudo conectar a VISI. Asegurate que VISI 2025.2 esta", file=sys.stderr)
        print("       corriendo con F:\\Troquel\\M-2395.wkf abierto.", file=sys.stderr)
        return 1

    print(f"\n=== VISI.Application ({type(visi).__name__}) ===")

    # ActiveDocument
    active = safe(visi, "ActiveDocument", None) or safe(visi, "ActiveProject", None)
    if active is None:
        print("[FAIL] No hay ActiveDocument. Abre M-2395.wkf en VISI.", file=sys.stderr)
        return 2

    print(f"\n=== ActiveDocument ({type(active).__name__}) ===")
    name = safe(active, "Name", "?") or safe(active, "FullName", "?")
    print(f"  Name: {name}")

    # Explorar TODAS las colecciones candidatas
    print(f"\n=== Exploracion de agrupaciones potenciales ===\n")
    found_groupings = []
    for candidate in GROUPING_CANDIDATES:
        coll = safe(active, candidate, None)
        if coll is None:
            continue
        # Ignorar si no es objeto COM con Count
        cnt = get_count(coll)
        if cnt is None:
            continue
        print(f"\n--- ActiveDocument.{candidate} ---")
        explore_collection(coll, candidate, max_items=30)
        found_groupings.append((candidate, cnt))

    print("\n" + "=" * 60)
    print("RESUMEN AGRUPACIONES")
    print("=" * 60)
    for name, cnt in found_groupings:
        print(f"  ActiveDocument.{name} = {cnt} items")

    if not found_groupings:
        print("\n[WARN] No se encontraron agrupaciones expuestas. Quiza haya que")
        print("       acceder via Assembly o Workgroup en nivel mas profundo.")

    return 0


if __name__ == "__main__":
    sys.exit(main())
