"""Test acceso a IVISIAssemblyManager para leer propiedades user-defined."""
import sys
import win32com.client
from win32com.client import gencache


def main():
    visi = gencache.EnsureDispatch("VISICAD.VISIApplication")
    print(f"WKF: {visi.GetWkfFile()}", flush=True)
    visi.InitVeroIDData()
    keys, bodies = visi.GetVisibleEntities()
    print(f"Bodies: {len(bodies)}", flush=True)

    # Intentar acceder Assembly Manager
    asm = None
    for method in ("AssemblyManager", "GetAssemblyManager"):
        try:
            v = getattr(visi, method, None)
            if callable(v):
                asm = v()
            else:
                asm = v
            if asm is not None:
                print(f"[OK] {method} -> {type(asm).__name__}", flush=True)
                break
        except Exception as e:
            print(f"  {method} FAIL: {str(e)[:80]}", flush=True)

    if asm is None:
        print("[INFO] No expuesto en visi, intentando Dispatch directo...", flush=True)
        try:
            asm = gencache.EnsureDispatch("VISICAD.VISIAssemblyManager")
            print(f"[OK] Dispatch VISICAD.VISIAssemblyManager -> {type(asm).__name__}", flush=True)
        except Exception as e:
            print(f"[FAIL] Dispatch: {e}", flush=True)
            return 1

    # Probar GetFields y GetFieldsByEntityID con primeros 3 bodies
    print("\n[INFO] Probando GetFields/GetFieldsByEntityID con primeros 3 bodies:", flush=True)
    for i in range(1, 4):
        b = bodies.Item(i)
        if b is None:
            continue
        body_id = b.GetExistingBodyID()
        tag = b.Tag
        print(f"\n  --- body[{i}] body_id={body_id} tag={tag} ---", flush=True)

        # GetFieldsByEntityID(ID) -> (FieldNames, FieldValues)
        for use_id in (body_id, tag):
            try:
                result = asm.GetFieldsByEntityID(use_id)
                print(f"    GetFieldsByEntityID({use_id}) -> {type(result).__name__}: {repr(result)[:200]}", flush=True)
                break  # ok with first that works
            except Exception as e:
                print(f"    GetFieldsByEntityID({use_id}) FAIL: {str(e)[:120]}", flush=True)

        # GetFields(ID) -> nombres
        try:
            result = asm.GetFields(body_id)
            print(f"    GetFields({body_id}) -> {repr(result)[:200]}", flush=True)
        except Exception as e:
            print(f"    GetFields({body_id}) FAIL: {str(e)[:120]}", flush=True)

    # Buscar field "Util Nº" si existe
    print("\n[INFO] FindField('Util Nº'):", flush=True)
    for name in ("Util Nº", "Util No", "UtilNo", "Util N", "Descripción", "Material"):
        try:
            r = asm.FindField(name)
            print(f"  FindField('{name}') -> {r}", flush=True)
        except Exception as e:
            print(f"  FindField('{name}') FAIL: {str(e)[:80]}", flush=True)


if __name__ == "__main__":
    sys.exit(main())
