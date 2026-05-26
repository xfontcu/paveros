"""M-2395: tabla COMPLETA de los 253 smart-codes con todas las columnas."""
import sys, io, csv
from collections import defaultdict
sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding="utf-8", errors="replace")

csv_path = r"F:\Troquel\M-2395_components_with_position.csv"
rows = []
with open(csv_path, encoding="utf-8-sig", newline="") as f:
    for r in csv.DictReader(f):
        rows.append(r)

# Agrupar por smart_code (cuenta bodies + suma cantidad + agrega mejor sample)
sc_groups = defaultdict(lambda: {"bodies": 0, "cantidad_total": 0,
                                  "material": "", "tratamiento": "",
                                  "acabado": "", "medidas_netas": "",
                                  "medidas_brutas": ""})
for r in rows:
    g = sc_groups[r["smart_code"]]
    g["bodies"] += 1
    try:
        g["cantidad_total"] += int(r.get("cantidad") or 0)
    except (TypeError, ValueError):
        pass
    # Toma primer valor no-vacío para cada campo
    for fld in ("material", "tratamiento", "acabado", "medidas_netas", "medidas_brutas"):
        if not g[fld] and (r.get(fld) or "").strip():
            g[fld] = r.get(fld).strip()

print(f"M-2395 — TODOS los smart-codes ({len(sc_groups)})\n")
print(f"{'#':>3}  {'Smart-Code':<55} {'Bodies':>6} {'Cant':>6} {'Material':<9} {'Tratamiento':<12} {'Acabado':<14} {'Medidas Netas':<22}")
print("-" * 135)
for idx, sc in enumerate(sorted(sc_groups.keys()), 1):
    g = sc_groups[sc]
    mat = g["material"][:8] or "-"
    trat = g["tratamiento"][:11] or "-"
    acab = g["acabado"][:13] or "-"
    med = g["medidas_netas"][:21] or "-"
    print(f"{idx:>3}  {sc:<55} {g['bodies']:>6} {g['cantidad_total']:>6} {mat:<9} {trat:<12} {acab:<14} {med:<22}")
