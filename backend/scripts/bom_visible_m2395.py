"""Filtrar bodies con IsSolidEntityVisibleInBOM=True (vista BOM real VISI).
Replica el filtro que Director ve en Assembly Manager.
"""
import sys, io, re
from collections import defaultdict
sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding="utf-8", errors="replace")
sys.path.insert(0, r"F:\PaverOS\backend\scripts")
import visi_full_extract as ext

visi, asm = ext.open_or_reuse(r"F:\Troquel\M-2395.wkf")
_, bodies = visi.GetVisibleEntities()
total = len(bodies)
print(f"Total bodies VISI: {total}\n")

visible_in_bom = 0
not_visible = 0
not_visible_no_id = 0
position_count = defaultdict(int)
errors = 0

for i in range(1, total + 1):
    try:
        b = bodies.Item(i)
        if b is None:
            continue
        bid = b.GetExistingBodyID()
        if not bid:
            not_visible_no_id += 1
            continue
        is_bom = asm.IsSolidEntityVisibleInBOM(bid)
        if is_bom:
            visible_in_bom += 1
            # Extraer posición del Definition/Nomenclature/Part Number prefix
            try:
                _, names, values = asm.GetFieldsByEntityID(bid)
                fields = {}
                cnt = names.Count
                for j in range(1, cnt + 1):
                    n = str(names.Item(j))
                    v = str(values.Item(j)) if values.Item(j) is not None else ""
                    fields[n] = v.strip()
                for field in ("Definition", "Nomenclature", "Part Number"):
                    val = fields.get(field, "")
                    m = re.match(r"^(\d{3,4})[_\- ]", val)
                    if m:
                        position_count[m.group(1)] += 1
                        break
            except Exception:
                pass
        else:
            not_visible += 1
    except Exception:
        errors += 1
        continue

print(f"╔══════════════════════════════════════╗")
print(f"║ Bodies VISIBLES en BOM: {visible_in_bom:>5}        ║")
print(f"║ Posiciones únicas:       {len(position_count):>5}        ║")
print(f"╚══════════════════════════════════════╝")
print()
print(f"  bodies NO visibles BOM:       {not_visible}")
print(f"  bodies sin body_id:           {not_visible_no_id}")
print(f"  errors:                       {errors}")
print()

if visible_in_bom > 0:
    print(f"Top 15 posiciones con más instancias (BOM filtrado):")
    top = sorted(position_count.items(), key=lambda x: -x[1])[:15]
    for pos, n in top:
        print(f"  {pos:<6} {n:>4} instancias")

    print()
    print("Sample 25 posiciones únicas:")
    for pos in sorted(position_count.keys())[:25]:
        print(f"  {pos}", end="")
        if pos != sorted(position_count.keys())[24] and pos != sorted(position_count.keys())[-1]:
            print(",", end=" ")
    print()
