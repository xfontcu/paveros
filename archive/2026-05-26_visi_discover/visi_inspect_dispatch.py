"""Inspecciona profundamente los 3 CDispatch clave de VISI."""
import sys
import win32com.client


def inspect(obj, label, max_items=50):
    print(f"\n{'=' * 60}\n=== {label} ===\n{'=' * 60}", flush=True)
    print(f"Type: {type(obj).__name__}", flush=True)
    if obj is None:
        print("(None)", flush=True)
        return
    # Try len
    try:
        print(f"len: {len(obj)}", flush=True)
    except Exception:
        pass
    # Try iter
    try:
        items = list(obj)
        print(f"Iter: {len(items)} items", flush=True)
        for i, item in enumerate(items[:5]):
            print(f"  [{i}] {type(item).__name__}: {repr(item)[:150]}", flush=True)
    except Exception as e:
        print(f"Iter FAIL: {e}", flush=True)
    # Try Count + Item
    for attr in ("Count", "Length", "Size"):
        try:
            v = getattr(obj, attr)
            if callable(v):
                v = v()
            print(f"  .{attr} = {v}", flush=True)
        except Exception:
            pass
    # Listar props no callables
    print(f"\nProps (no callable):", flush=True)
    n = 0
    for name in sorted(set(dir(obj))):
        if name.startswith("_"):
            continue
        try:
            v = getattr(obj, name)
            if callable(v):
                continue
            s = repr(v)
            if len(s) > 150:
                s = s[:150] + "..."
            print(f"  .{name} = {s}", flush=True)
            n += 1
            if n >= max_items:
                break
        except Exception:
            continue
    # Listar metodos
    print(f"\nMethods:", flush=True)
    n = 0
    for name in sorted(set(dir(obj))):
        if name.startswith("_"):
            continue
        try:
            v = getattr(obj, name)
            if not callable(v):
                continue
            print(f"  .{name}()", flush=True)
            n += 1
            if n >= max_items:
                break
        except Exception:
            continue


def main():
    visi = win32com.client.Dispatch("VISICAD.VISIApplication")
    print(f"WKF: {visi.GetWkfFile()}", flush=True)

    # 1. ReadVISIFileInfo
    info = visi.ReadVISIFileInfo("F:/Troquel/M-2395.wkf")
    inspect(info, "ReadVISIFileInfo('M-2395.wkf')")

    # 2 + 3. GetVisibleEntities tuple parts
    ents = visi.GetVisibleEntities()
    inspect(ents[0], "GetVisibleEntities()[0]")
    inspect(ents[1], "GetVisibleEntities()[1]")


if __name__ == "__main__":
    main()
