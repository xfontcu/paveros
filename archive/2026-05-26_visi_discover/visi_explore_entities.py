"""Explora estructura de GetVisibleEntities + GetBodyFromID para Camino B headless."""
import sys
import win32com.client


def main():
    print("[INFO] Conectando VISI...")
    visi = win32com.client.Dispatch("VISICAD.VISIApplication")
    print(f"[OK] wkf actual: {visi.GetWkfFile()}")

    # GetVisibleEntities devuelve tuple de 2 COM objects
    ents = visi.GetVisibleEntities()
    print(f"\n[INFO] GetVisibleEntities() -> {type(ents).__name__}, len={len(ents)}")

    for idx, sub in enumerate(ents):
        print(f"\n=== Sub-element [{idx}] type={type(sub).__name__} ===")
        # Intentar varias formas de extraer datos
        for attr in ("Count", "Length", "size", "__len__"):
            try:
                v = getattr(sub, attr)
                if callable(v):
                    v = v()
                print(f"  .{attr} = {v}")
            except Exception:
                pass
        # Tratarlo como SafeArray (tuple)
        try:
            tup = tuple(sub)
            print(f"  Tuple: len={len(tup)}, first 10: {tup[:10]}")
            # Si son ints, probar GetBodyFromID
            if tup and isinstance(tup[0], int):
                print(f"  IDs detectados. Probando GetBodyFromID con primeros 3:")
                for body_id in tup[:3]:
                    try:
                        body = visi.GetBodyFromID(body_id)
                        print(f"    GetBodyFromID({body_id}) -> {type(body).__name__}")
                        if body is not None:
                            # Listar primeras propiedades
                            for prop in ("Name", "Description", "Type", "ID", "Material"):
                                try:
                                    v = getattr(body, prop, None)
                                    if v is not None and not callable(v):
                                        print(f"      .{prop} = {v}")
                                except Exception:
                                    pass
                    except Exception as e:
                        print(f"    GetBodyFromID({body_id}) FAIL: {e}")
        except Exception as e:
            print(f"  tuple() fallo: {e}")
        # Si es ARRAY de Variants, prueba indexar
        try:
            print(f"  Probando sub[0]: {sub[0]}")
        except Exception as e:
            print(f"  sub[0] fallo: {e}")


if __name__ == "__main__":
    sys.exit(main())
