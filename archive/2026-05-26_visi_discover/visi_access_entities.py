"""Acceso a los 522 elementos de GetVisibleEntities()[0]."""
import sys
import win32com.client


def main():
    visi = win32com.client.Dispatch("VISICAD.VISIApplication")
    print(f"WKF: {visi.GetWkfFile()}", flush=True)
    ents = visi.GetVisibleEntities()
    arr = ents[0]
    types_arr = ents[1]
    print(f"Entities len: {len(arr)}", flush=True)
    print(f"Types len: {len(types_arr)}", flush=True)

    # Probar varios accesos
    for access in ("item_method", "subscript", "Item"):
        print(f"\n--- Access method: {access} ---", flush=True)
        try:
            if access == "item_method":
                e = arr.Item(0)
            elif access == "subscript":
                e = arr[0]
            elif access == "Item":
                e = arr.Item(1)  # 1-based
            print(f"  [0/1] type: {type(e).__name__} value: {repr(e)[:200]}", flush=True)
            # Si es ID int, probar GetBodyFromID
            if isinstance(e, int):
                body = visi.GetBodyFromID(e)
                print(f"  GetBodyFromID({e}) -> {type(body).__name__}", flush=True)
                if body is not None:
                    for prop in ("Name", "ID", "Type", "TypeName", "Description", "Material"):
                        v = getattr(body, prop, None)
                        if v is not None and not callable(v):
                            print(f"      .{prop} = {repr(v)[:100]}", flush=True)
            break
        except Exception as e:
            print(f"  FAIL: {str(e)[:120]}", flush=True)

    # Probar types_arr
    print(f"\n--- Types[0] ---", flush=True)
    try:
        t = types_arr[0]
        print(f"  [0]: type={type(t).__name__} value={repr(t)[:120]}", flush=True)
    except Exception as e:
        try:
            t = types_arr.Item(0)
            print(f"  Item(0): {repr(t)[:120]}", flush=True)
        except Exception as e2:
            print(f"  FAIL: {e2}", flush=True)


if __name__ == "__main__":
    main()
