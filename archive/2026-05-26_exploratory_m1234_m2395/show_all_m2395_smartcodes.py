"""Mostrar todos los componentes M-2395 con posición y smart-code — tabla completa."""
import sys, io, csv
from collections import defaultdict
sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding="utf-8", errors="replace")

# Leer CSV ya generado
csv_path = r"F:\Troquel\M-2395_components_with_position.csv"
rows = []
with open(csv_path, encoding="utf-8-sig", newline="") as f:
    reader = csv.DictReader(f)
    for r in reader:
        rows.append(r)

# Agrupar por smart_code unique
sc_groups = defaultdict(list)
for r in rows:
    sc_groups[r["smart_code"]].append(r)

print(f"═══════════════════════════════════════════════════════════════════════")
print(f"  M-2395 — TODOS los componentes con posición detectable")
print(f"  Total bodies: {len(rows)} · Smart-codes únicos: {len(sc_groups)}")
print(f"═══════════════════════════════════════════════════════════════════════\n")

print(f"{'Smart-Code':<55} {'B':>3} {'Mat':<8} {'Trat':<11} {'Acab':<10} {'Medidas':<20}")
print("-" * 113)

for sc in sorted(sc_groups.keys()):
    items = sc_groups[sc]
    # Tomar primer item con campos rellenos para mostrar
    sample = items[0]
    for it in items:
        if it["material"] or it["tratamiento"] or it["medidas_netas"]:
            sample = it
            break
    mat = sample["material"][:7]
    trat = sample["tratamiento"][:10]
    acab = sample["acabado"][:9] or "-"
    med = sample["medidas_netas"][:19] or "-"
    print(f"{sc:<55} {len(items):>3} {mat:<8} {trat:<11} {acab:<10} {med:<20}")
