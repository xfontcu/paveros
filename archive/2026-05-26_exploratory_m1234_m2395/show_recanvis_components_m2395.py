"""Mostrar los componentes que pasan filtro Recanvis (≥3 fields) — los más cercanos a tus 45/229.
Imprime tabla legible: posición, descripción, material, tratamiento, acabado, medidas, cantidad."""
import sys, io, json, re
from pathlib import Path
from collections import defaultdict
sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding="utf-8", errors="replace")

raw = json.loads(Path(r"F:\Troquel\M-2395_extract_raw.json").read_text(encoding="utf-8"))
components = raw.get("components", [])

RECANVIS_11 = ["Posición", "Descripción", "Revisión", "Cantidad", "Material",
               "Tratamiento", "Acabado", "Proveedor",
               "Medidas Brutas", "Medidas Netas", "Util Nº"]


def prefix_pos(rf):
    for f in ("Definition", "Nomenclature", "Part Number"):
        v = (rf.get(f) or "").strip()
        m = re.match(r"^(\d{3,4})[_\- ]", v)
        if m:
            return m.group(1)
    return ""


def count_recanvis_filled(rf, exclude_util=True):
    return sum(1 for f in RECANVIS_11 if (not exclude_util or f != "Util Nº")
               and (rf.get(f) or "").strip())


# Agrupar por posición con bodies que cumplen ≥3 fields Recanvis
by_pos = defaultdict(lambda: {"bodies": [], "desc": "", "mat": "", "trat": "",
                               "med_netas": "", "med_brutas": "", "acab": "", "rev": "",
                               "cant_total": 0, "definition_first": ""})

for c in components:
    rf = c.get("_raw_fields") or {}
    pos = prefix_pos(rf)
    if not pos:
        continue
    n_filled = count_recanvis_filled(rf, exclude_util=True)
    if n_filled < 3:
        continue
    g = by_pos[pos]
    g["bodies"].append(c)
    # Captar primer valor no-vacío de cada campo
    for fkey, gkey in [("Descripción", "desc"), ("Material", "mat"),
                       ("Tratamiento", "trat"), ("Medidas Netas", "med_netas"),
                       ("Medidas Brutas", "med_brutas"), ("Acabado", "acab"),
                       ("Revisión", "rev")]:
        v = (rf.get(fkey) or "").strip()
        if v and not g[gkey]:
            g[gkey] = v
    if not g["definition_first"]:
        g["definition_first"] = (rf.get("Definition") or "").strip()
    qty = c.get("cantidad") or 1
    g["cant_total"] += qty

# Print tabla
print(f"COMPONENTES VISI M-2395 con ≥3 fields Recanvis = {sum(len(g['bodies']) for g in by_pos.values())} bodies / {len(by_pos)} posiciones únicas")
print()
print(f"{'Pos':<5} {'Descripción':<24} {'Material':<10} {'Tratamiento':<14} {'Acabado':<10} {'Medidas Netas':<22} {'Bodies':>6} {'Cant':>5}")
print("-" * 120)
for pos in sorted(by_pos.keys()):
    g = by_pos[pos]
    desc = (g["desc"] or g["definition_first"].split("_", 1)[-1] if g["definition_first"] else "(sin desc)")[:23]
    print(f"{pos:<5} {desc:<24} {g['mat'][:9]:<10} {g['trat'][:13]:<14} {g['acab'][:9]:<10} {g['med_netas'][:21]:<22} {len(g['bodies']):>6} {g['cant_total']:>5}")
