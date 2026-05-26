"""Extracción VISI usando EnsureDispatch (wrapper makepy con types correctos)."""
import sys
import win32com.client
from win32com.client import gencache


def main():
    print("[INFO] EnsureDispatch VISICAD.VISIApplication", flush=True)
    visi = gencache.EnsureDispatch("VISICAD.VISIApplication")
    print(f"[OK] Type: {type(visi).__name__}", flush=True)
    print(f"WKF: {visi.GetWkfFile()}", flush=True)

    # Con EnsureDispatch, GetVisibleEntities devuelve tuple (DbKeyList, BodyList)
    print("\n[INFO] GetVisibleEntities()", flush=True)
    keys_list, body_list = visi.GetVisibleEntities()
    print(f"  Keys list type: {type(keys_list).__name__}", flush=True)
    print(f"  Body list type: {type(body_list).__name__}", flush=True)

    # Probar Count + Item
    for name, obj in [("keys", keys_list), ("body", body_list)]:
        for method in ("Count", "GetCount", "Length"):
            try:
                v = getattr(obj, method)
                if callable(v):
                    v = v()
                print(f"  {name}.{method} = {v}", flush=True)
                break
            except Exception:
                continue

    # Listar primeros 3 bodies
    print("\n[INFO] Primer body via Item(1) y GetItem(1)", flush=True)
    for method_name in ("Item", "GetItem", "GetAt"):
        try:
            b = getattr(body_list, method_name)(1)
            print(f"  body_list.{method_name}(1) -> {type(b).__name__}", flush=True)
            if b is not None:
                # Listar metodos relevantes
                for prop_or_method in ("GetBodyID", "GetExistingBodyID", "AskType", "Mass", "GetAttrib", "Name"):
                    try:
                        v = getattr(b, prop_or_method)
                        if callable(v):
                            v = v()
                        print(f"    body.{prop_or_method}() = {repr(v)[:100]}", flush=True)
                    except Exception as e:
                        pass
            break
        except Exception as e:
            print(f"  body_list.{method_name}(1) FAIL: {str(e)[:120]}", flush=True)

    # Probar iter Python directo
    print("\n[INFO] Iterar body_list con for", flush=True)
    try:
        bodies = []
        for b in body_list:
            bodies.append(b)
            if len(bodies) >= 3:
                break
        print(f"  Iter OK, got {len(bodies)} bodies", flush=True)
        if bodies:
            b = bodies[0]
            print(f"  First body: {type(b).__name__}", flush=True)
            for m in ("GetExistingBodyID", "AskType", "Mass", "SurfArea"):
                try:
                    v = getattr(b, m)()
                    print(f"    .{m}() = {v}", flush=True)
                except Exception as e:
                    pass
    except Exception as e:
        print(f"  iter FAIL: {e}", flush=True)


if __name__ == "__main__":
    main()
