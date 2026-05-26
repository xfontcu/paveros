"""
VISI COM Introspection — lectura no destructiva del modelo objeto.

Director tiene VISI 2025.2 abierto con F:\\Troquel\\M-2395.wkf cargado.
Conectamos via GetActiveObject (instancia running), exploramos jerarquia
objeto (Application -> Documents -> Active -> Assembly...) y listamos
propiedades + counts. NO guarda, NO modifica.

Uso:
    F:\\PaverOS\\backend\\.venv\\Scripts\\python.exe F:\\PaverOS\\backend\\scripts\\visi_introspect.py
"""
import sys
import json
from pathlib import Path

try:
    import win32com.client
    import pythoncom
except ImportError as e:
    print(f"FAIL: pywin32 no disponible: {e}", file=sys.stderr)
    sys.exit(1)


def safe_attr(obj, name, default="<n/a>"):
    """Get attribute without raising; useful for COM objects with optional members."""
    try:
        val = getattr(obj, name)
        if callable(val):
            try:
                val = val()
            except Exception:
                pass
        return val
    except Exception as e:
        return f"<ERR: {type(e).__name__}>"


def list_props(obj, max_props=40):
    """List public COM-exposed properties (no methods callable without args)."""
    out = {}
    try:
        names = dir(obj)
    except Exception:
        return out
    for n in names:
        if n.startswith("_"):
            continue
        try:
            v = getattr(obj, n)
            if callable(v):
                continue
            # Limit string repr
            s = repr(v)
            if len(s) > 120:
                s = s[:120] + "..."
            out[n] = s
            if len(out) >= max_props:
                break
        except Exception:
            continue
    return out


def main() -> int:
    progids = [
        "VISI.Application",
        "Visi.Application",
        "VISI.Application.30",
        "VISI20.Application",
        "VISI2025.Application",
    ]

    visi = None
    for progid in progids:
        try:
            visi = win32com.client.GetActiveObject(progid)
            print(f"[OK] Conectado via GetActiveObject('{progid}')")
            break
        except pythoncom.com_error as e:
            print(f"  - {progid}: {e.excepinfo[2] if e.excepinfo else e}", file=sys.stderr)
        except Exception as e:
            print(f"  - {progid}: {type(e).__name__}: {e}", file=sys.stderr)

    if visi is None:
        print("\n[FAIL] No se pudo conectar a ninguna instancia VISI activa.", file=sys.stderr)
        print("Comprueba que VISI 2025.2 esta corriendo con el archivo abierto.", file=sys.stderr)
        return 2

    print(f"\n=== VISI.Application ===")
    print(f"Type: {type(visi).__name__}")
    print(f"\nPropiedades top-level:")
    for k, v in list_props(visi).items():
        print(f"  {k} = {v}")

    # Documents collection / ActiveDocument
    print(f"\n=== ActiveDocument ===")
    active = safe_attr(visi, "ActiveDocument", None)
    if active is None:
        # Probar otros nombres
        for name in ("Document", "ActiveProject", "ActiveModel", "CurrentDocument"):
            active = safe_attr(visi, name, None)
            if active is not None:
                print(f"  (encontrado via '{name}')")
                break

    if active is None:
        print("  <no ActiveDocument expuesto>")
    else:
        print(f"  Type: {type(active).__name__}")
        for k, v in list_props(active).items():
            print(f"  {k} = {v}")

        # Buscar Assembly / Components
        print(f"\n=== Buscando Assembly/Components/Parts en ActiveDocument ===")
        candidates = [
            "Assembly", "AssemblyManager", "Components", "Parts",
            "Solids", "Bodies", "Features", "BodyList", "Tree",
            "Workgroup", "Children",
        ]
        for c in candidates:
            v = safe_attr(active, c, None)
            if v is None or (isinstance(v, str) and v.startswith("<")):
                continue
            try:
                count = safe_attr(v, "Count", None)
                print(f"  {c}: type={type(v).__name__} Count={count}")
            except Exception:
                print(f"  {c}: type={type(v).__name__} (sin Count)")

    # Documents collection
    print(f"\n=== Documents collection ===")
    docs = safe_attr(visi, "Documents", None)
    if docs is not None and not (isinstance(docs, str) and docs.startswith("<")):
        try:
            count = safe_attr(docs, "Count", 0)
            print(f"  Documents.Count = {count}")
            for i in range(1, int(count) + 1 if isinstance(count, (int, float)) else 2):
                try:
                    d = docs.Item(i) if hasattr(docs, "Item") else docs[i]
                    print(f"  Doc[{i}]:")
                    print(f"    FullName = {safe_attr(d, 'FullName', '?')}")
                    print(f"    Name = {safe_attr(d, 'Name', '?')}")
                except Exception as e:
                    print(f"  Doc[{i}] error: {e}")
        except Exception as e:
            print(f"  err: {e}")

    return 0


if __name__ == "__main__":
    sys.exit(main())
