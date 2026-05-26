"""Re-extraer M-2395 EN VIVO desde VISI (sin usar JSON cache). Verificar Posición field2."""
import sys, io, re
from collections import defaultdict
sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding="utf-8", errors="replace")
sys.path.insert(0, r"F:\PaverOS\backend\scripts")
import visi_full_extract as ext

visi, asm = ext.open_or_reuse(r"F:\Troquel\M-2395.wkf")
_, bodies = visi.GetVisibleEntities()
total = len(bodies)

print(f"M-2395 — re-extraccion EN VIVO  (no usa JSON cache)")
print(f"Total bodies VISI: {total}\n")

with_posicion_field2 = []
without_posicion = []
errores = 0
total_metadata = 0

for i in range(1, total + 1):
    try:
        b = bodies.Item(i)
        if b is None:
            continue
        bid = b.GetExistingBodyID()
        if not bid:
            continue
        result = asm.GetFieldsByEntityID(bid)
        if not isinstance(result, tuple) or len(result) < 3:
            continue
        names = result[1]
        values = result[2]
        cnt = names.Count
        fields = {}
        for j in range(1, cnt + 1):
            try:
                n = str(names.Item(j))
                v = str(values.Item(j)) if values.Item(j) is not None else ""
                fields[n] = v.strip()
            except Exception:
                pass
        total_metadata += 1
        pos_field2 = fields.get("Posición", "").strip()
        if pos_field2:
            desc = fields.get("Descripción", "").strip()
            mat = fields.get("Material", "").strip()
            with_posicion_field2.append({
                "body_idx": i, "body_id": bid, "pos": pos_field2,
                "desc": desc, "mat": mat,
                "trat": fields.get("Tratamiento", "").strip(),
                "acab": fields.get("Acabado", "").strip(),
                "med": fields.get("Medidas Netas", "").strip(),
                "util_n": fields.get("Util Nº", "").strip(),
            })
        else:
            without_posicion.append(i)
    except Exception as e:
        errores += 1

print(f"Total con metadata extraída : {total_metadata}")
print(f"Con campo Posición rellenado: {len(with_posicion_field2)}")
print(f"Sin campo Posición           : {len(without_posicion)}")
print(f"Errores                       : {errores}")

if with_posicion_field2:
    print(f"\n═══ Primeros 50 componentes con campo Posición ═══")
    pos_unique = sorted(set(c["pos"] for c in with_posicion_field2))
    print(f"Posiciones únicas (Field2): {len(pos_unique)}")
    print(f"Sample posiciones: {pos_unique[:30]}")
    print()
    print(f"{'Idx':>5} {'Pos':<8} {'Descripcion':<25} {'Mat':<8} {'Trat':<12} {'Acab':<10} {'Medidas':<22}")
    print("-" * 100)
    for c in with_posicion_field2[:50]:
        print(f"{c['body_idx']:>5} {c['pos']:<8} {c['desc'][:24]:<25} {c['mat'][:7]:<8} {c['trat'][:11]:<12} {c['acab'][:9]:<10} {c['med'][:21]:<22}")
else:
    print("\n⚠ NO hay bodies con campo Posición Field2 Recanvis rellenado en M-2395 ahora mismo")
