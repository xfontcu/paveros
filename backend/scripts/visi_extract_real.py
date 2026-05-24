"""Extracción VISI con findings Agent B: Item 1-based, InitVeroIDData, body.Attribute.Name."""
import sys
import win32com.client
from win32com.client import gencache


def safe_call(obj, name, default=None):
    try:
        m = getattr(obj, name)
        if callable(m):
            return m()
        return m
    except Exception:
        return default


def main():
    print("[INFO] EnsureDispatch VISICAD.VISIApplication", flush=True)
    visi = gencache.EnsureDispatch("VISICAD.VISIApplication")
    print(f"WKF: {visi.GetWkfFile()}", flush=True)

    # Inicializar VeroID search
    try:
        visi.InitVeroIDData()
        print("[OK] InitVeroIDData", flush=True)
    except Exception as e:
        print(f"[WARN] InitVeroIDData: {e}", flush=True)

    # GetVisibleEntities devuelve tuple (key_list, body_list)
    keys, bodies = visi.GetVisibleEntities()
    print(f"Keys: {len(keys)} elementos", flush=True)
    print(f"Bodies: {len(bodies)} elementos", flush=True)

    # === Test 1: Iteración Python (__iter__) ===
    print("\n[TEST 1] for body in bodies (primeros 3):", flush=True)
    count_real = 0
    sample_bodies = []
    try:
        for b in bodies:
            sample_bodies.append(b)
            count_real += 1
            if count_real >= 3:
                break
        print(f"  Iter OK: {len(sample_bodies)} bodies recogidos", flush=True)
    except Exception as e:
        print(f"  Iter FAIL: {e}", flush=True)

    # === Test 2: Item(1) - 1-based ===
    print("\n[TEST 2] bodies.Item(1):", flush=True)
    for idx in (1, 2, 0):
        try:
            b = bodies.Item(idx)
            print(f"  bodies.Item({idx}) -> {type(b).__name__} {repr(b)[:80]}", flush=True)
        except Exception as e:
            print(f"  bodies.Item({idx}) FAIL: {str(e)[:120]}", flush=True)

    # === Test 3: Acceso a body via for + propiedades ===
    if sample_bodies:
        b = sample_bodies[0]
        print(f"\n[TEST 3] Propiedades del primer body (type={type(b).__name__}):", flush=True)
        # Listar metodos disponibles
        for m in ("AskType", "Mass", "SurfArea", "GetExistingBodyID", "Volume"):
            v = safe_call(b, m)
            print(f"  .{m}() = {v}", flush=True)
        # Attribute (que tiene Name)
        try:
            attr = b.Attribute
            print(f"  .Attribute = {type(attr).__name__}", flush=True)
            if attr is not None:
                for prop in ("Name", "SolidID", "ColorIndex", "Type", "Hidden"):
                    v = safe_call(attr, prop)
                    print(f"    attr.{prop} = {repr(v)[:80]}", flush=True)
        except Exception as e:
            print(f"  .Attribute FAIL: {e}", flush=True)

    # === Test 4: Iterar 10 bodies con Item(i) 1-based ===
    print("\n[TEST 4] Iterar 10 bodies via Item(i) 1-based:", flush=True)
    for i in range(1, 11):
        try:
            b = bodies.Item(i)
        except Exception as e:
            print(f"  [{i}] Item() FAIL: {e}", flush=True)
            continue
        if b is None:
            print(f"  [{i}] None", flush=True)
            continue
        type_id = safe_call(b, "AskType", -1)
        body_id = safe_call(b, "GetExistingBodyID", 0)
        attr_name = ""
        try:
            attr = b.Attribute
            if attr is not None:
                attr_name = safe_call(attr, "Name", "") or ""
        except Exception:
            pass
        print(f"  [{i}] type={type_id} body_id={body_id} attr_name='{attr_name}'", flush=True)


if __name__ == "__main__":
    main()
