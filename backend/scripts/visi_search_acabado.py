"""Busca campo Acabado en TODOS los 3455 bodies + lista TODOS los fields unicos."""
import sys
from win32com.client import gencache


def read_strings(coll):
    out = []
    try:
        cnt = len(coll)
    except Exception:
        cnt = coll.Count
    for i in range(1, cnt + 1):
        try:
            v = coll.Item(i)
            out.append(str(v) if v is not None else "")
        except Exception:
            out.append("")
    return out


def main():
    visi = gencache.EnsureDispatch("VISICAD.VISIApplication")
    visi.InitVeroIDData()
    asm = gencache.EnsureDispatch("VISICAD.VISIAssemblyManager")
    keys, bodies = visi.GetVisibleEntities()
    total = len(bodies)
    print(f"Bodies: {total}", flush=True)

    all_field_names: dict[str, int] = {}  # name -> count
    bodies_with_acabado = []
    by_descripcion: dict[str, list[str]] = {}

    for i in range(1, total + 1):
        try:
            b = bodies.Item(i)
            if b is None:
                continue
            body_id = b.GetExistingBodyID()
            if not body_id:
                continue
            result = asm.GetFieldsByEntityID(body_id)
            if not isinstance(result, tuple) or len(result) < 3:
                continue
            names = read_strings(result[1])
            values = read_strings(result[2])
            descripcion = ""
            acabado_val = ""
            for n, v in zip(names, values):
                if n:
                    all_field_names[n] = all_field_names.get(n, 0) + 1
                low = (n or "").lower()
                if "acab" in low or "finish" in low or "surf" in low or "cant" in low or "quant" in low or "qty" in low:
                    if v.strip():
                        bodies_with_acabado.append({"body_idx": i, "body_id": body_id, "field_name": n, "value": v})
                if "descrip" in low and "PART--DESC" not in (v or ""):
                    descripcion = v
            if descripcion:
                by_descripcion.setdefault(descripcion, []).append(str(body_id))
        except Exception:
            continue
        if i % 500 == 0:
            print(f"  ... {i}/{total}", flush=True)

    print(f"\n=== Fields nombres unicos detectados ({len(all_field_names)}) ===", flush=True)
    for name, cnt in sorted(all_field_names.items(), key=lambda x: -x[1]):
        if name:
            print(f"  {name!r:50} en {cnt} bodies", flush=True)

    print(f"\n=== Bodies con field tipo Acabado/Finish/Surface ({len(bodies_with_acabado)}) ===", flush=True)
    for r in bodies_with_acabado[:10]:
        print(f"  body[{r['body_idx']}] body_id={r['body_id']}", flush=True)
        print(f"    {r['field_name']!r} = {r['value']!r}", flush=True)
    if len(bodies_with_acabado) > 10:
        print(f"  ... y {len(bodies_with_acabado) - 10} mas", flush=True)

    print(f"\n=== Descripciones unicas (componentes distintos) ===", flush=True)
    for desc, ids in sorted(by_descripcion.items(), key=lambda x: -len(x[1]))[:20]:
        print(f"  {desc!r:40} x {len(ids)}", flush=True)


if __name__ == "__main__":
    main()
