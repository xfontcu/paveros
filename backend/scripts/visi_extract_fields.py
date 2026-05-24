"""Extrae fields completos de un body via IVISIAssemblyManager."""
import sys
import win32com.client
from win32com.client import gencache


def read_strings_coll(coll):
    """Lee IVISIStringsCollection a lista Python."""
    out = []
    try:
        cnt = len(coll) if hasattr(coll, '__len__') else 0
    except Exception:
        cnt = 0
    if cnt == 0:
        try:
            cnt = coll.Count
        except Exception:
            return out
    for i in range(1, cnt + 1):
        try:
            v = coll.Item(i)
            out.append(str(v) if v is not None else "")
        except Exception:
            out.append("<ERR>")
    return out


def main():
    visi = gencache.EnsureDispatch("VISICAD.VISIApplication")
    visi.InitVeroIDData()
    asm = gencache.EnsureDispatch("VISICAD.VISIAssemblyManager")
    keys, bodies = visi.GetVisibleEntities()
    print(f"Bodies: {len(bodies)}", flush=True)

    # Primeros 5 bodies - listar TODOS sus fields
    print("\n[INFO] Fields completos primeros 5 bodies:", flush=True)
    for i in range(1, 6):
        b = bodies.Item(i)
        if b is None:
            continue
        body_id = b.GetExistingBodyID()
        print(f"\n--- body[{i}] body_id={body_id} type={b.AskType()} ---", flush=True)

        result = asm.GetFieldsByEntityID(body_id)
        # result = (status, FieldNames, FieldValues)
        status, names_coll, values_coll = result[0], result[1], result[2]
        names = read_strings_coll(names_coll)
        values = read_strings_coll(values_coll)
        print(f"  status={status}, fields_count={len(names)}", flush=True)
        for name, val in zip(names, values):
            if val and val.strip():  # solo si tiene valor
                print(f"    {name!r:30} = {val!r}", flush=True)


if __name__ == "__main__":
    main()
