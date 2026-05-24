"""Explora API COM de VISICAD.VISIApplication para descubrir como abrir documento."""
import sys
import win32com.client


def list_props(obj, label, max_items=300):
    print(f"\n=== {label} ({type(obj).__name__}) ===")
    try:
        names = sorted(set(dir(obj)))
    except Exception as e:
        print(f"  dir() fallo: {e}")
        return
    callables = []
    properties = []
    for n in names:
        if n.startswith("_"):
            continue
        try:
            v = getattr(obj, n)
            if callable(v):
                callables.append(n)
            else:
                s = repr(v)
                if len(s) > 100:
                    s = s[:100] + "..."
                properties.append((n, s))
        except Exception as e:
            callables.append(f"{n} <ERR getattr: {type(e).__name__}>")
    print(f"  -- properties ({len(properties)}) --")
    for n, v in properties[:max_items]:
        print(f"    {n} = {v}")
    print(f"  -- methods ({len(callables)}) --")
    for n in callables[:max_items]:
        print(f"    .{n}()")


def main():
    print("[INFO] Arrancando VISICAD.VISIApplication...")
    visi = win32com.client.Dispatch("VISICAD.VISIApplication")
    print(f"[OK] Tipo: {type(visi).__name__}")

    list_props(visi, "VISIApplication root")

    # Explorar sub-objetos clave
    for sub in ("Documents", "ActiveDocument", "DocumentManager", "Files",
                "Workspace", "Workbench", "Application", "Models"):
        try:
            obj = getattr(visi, sub, None)
            if obj is not None:
                list_props(obj, f"visi.{sub}")
        except Exception as e:
            print(f"  {sub}: ERR {e}")

    return 0


if __name__ == "__main__":
    sys.exit(main())
