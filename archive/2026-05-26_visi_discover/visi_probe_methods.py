"""Prueba métodos VISI buscando enumeracion de bodies."""
import sys
import win32com.client


def main():
    visi = win32com.client.GetActiveObject("VISICAD.VISIApplication") if False else win32com.client.Dispatch("VISICAD.VISIApplication")
    print(f"WKF: {visi.GetWkfFile()}", flush=True)

    # Probar metodos sin args
    no_arg_methods = [
        "ReadVISIFileInfo", "GetLatestMergedBodies", "GetLatestMergedDBKeys",
        "DrawAllSolids", "UpdateSolidsOnScreen",
    ]
    for m in no_arg_methods:
        try:
            r = getattr(visi, m)()
            print(f"\n{m}() -> {type(r).__name__}", flush=True)
            if r is None:
                continue
            if isinstance(r, (tuple, list)):
                print(f"  len: {len(r)}", flush=True)
                for i, item in enumerate(r[:3]):
                    print(f"  [{i}]: type={type(item).__name__} repr={repr(item)[:120]}", flush=True)
            else:
                print(f"  value: {repr(r)[:200]}", flush=True)
        except Exception as e:
            print(f"\n{m}() FAIL: {str(e)[:100]}", flush=True)

    # Probar ReadVISIFileInfo con path
    print(f"\n=== ReadVISIFileInfo con path ===", flush=True)
    try:
        r = visi.ReadVISIFileInfo("F:/Troquel/M-2395.wkf")
        print(f"  -> {type(r).__name__}: {repr(r)[:500]}", flush=True)
    except Exception as e:
        print(f"  FAIL: {e}", flush=True)

    # GetVisibleEntities - estructura segura
    print(f"\n=== GetVisibleEntities deep inspect ===", flush=True)
    try:
        r = visi.GetVisibleEntities()
        print(f"  Top type: {type(r).__name__}", flush=True)
        if isinstance(r, (tuple, list)):
            print(f"  Top len: {len(r)}", flush=True)
            for idx, item in enumerate(r):
                print(f"\n  [{idx}] type: {type(item).__name__}", flush=True)
                # Es probablemente tuple de ints o tuple de COMObjects
                if isinstance(item, (tuple, list)):
                    print(f"      Sub-len: {len(item)}", flush=True)
                    print(f"      First 5: {item[:5]}", flush=True)
                    print(f"      Types: {[type(x).__name__ for x in item[:5]]}", flush=True)
                else:
                    print(f"      Not iterable directly", flush=True)
    except Exception as e:
        print(f"  FAIL: {e}", flush=True)


if __name__ == "__main__":
    main()
