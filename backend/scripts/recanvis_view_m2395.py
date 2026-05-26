"""Replicar vista Recanvis VISI: bodies con AL MENOS uno de los 11 OnTable=1 rellenado."""
import sys, io, json, re
from pathlib import Path
from collections import defaultdict
sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding="utf-8", errors="replace")

raw = json.loads(Path(r"F:\Troquel\M-2395_extract_raw.json").read_text(encoding="utf-8"))
components = raw.get("components", [])

# 11 fields OnTable=1 de plantilla Recanvis MDCT 4.3.35
RECANVIS_11 = [
    "Posición", "Descripción", "Revisión", "Cantidad", "Material",
    "Tratamiento", "Acabado", "Proveedor",
    "Medidas Brutas", "Medidas Netas", "Util Nº",
]


def prefix_pos(rf):
    for f in ("Definition", "Nomenclature", "Part Number"):
        v = (rf.get(f) or "").strip()
        m = re.match(r"^(\d{3,4})[_\- ]", v)
        if m:
            return m.group(1)
    return ""


def has_any_recanvis(rf):
    """True si AL MENOS uno de los 11 fields OnTable=1 está rellenado."""
    return any((rf.get(f) or "").strip() for f in RECANVIS_11)


def has_any_recanvis_except_utiln(rf):
    """11 fields menos Util Nº (que casi todos lo tienen como metadata global)."""
    return any((rf.get(f) or "").strip() for f in RECANVIS_11 if f != "Util Nº")


# Hipotesis 1: AL MENOS uno de los 11
print("=== Hipótesis 1: Bodies con AL MENOS uno de los 11 OnTable=1 (incluye Util Nº) ===")
hit_pos = defaultdict(int)
n_total = 0
for c in components:
    rf = c.get("_raw_fields") or {}
    if has_any_recanvis(rf):
        n_total += 1
        pos = prefix_pos(rf)
        if pos:
            hit_pos[pos] += 1
print(f"  bodies: {n_total}, posiciones únicas (con prefijo Definition): {len(hit_pos)}")
print()

# Hipotesis 2: al menos uno EXCEPTO Util Nº (que es metadata documento)
print("=== Hipótesis 2: AL MENOS uno de los 10 (excluyendo Util Nº) ===")
hit_pos2 = defaultdict(int)
n_total2 = 0
for c in components:
    rf = c.get("_raw_fields") or {}
    if has_any_recanvis_except_utiln(rf):
        n_total2 += 1
        pos = prefix_pos(rf)
        if pos:
            hit_pos2[pos] += 1
print(f"  bodies: {n_total2}, posiciones únicas: {len(hit_pos2)}")
print()

# Hipotesis 3: 2+ fields (más estricto)
print("=== Hipótesis 3: 2+ fields Recanvis rellenados (excluyendo Util Nº) ===")
hit_pos3 = defaultdict(int)
n_total3 = 0
for c in components:
    rf = c.get("_raw_fields") or {}
    n_filled = sum(1 for f in RECANVIS_11 if f != "Util Nº" and (rf.get(f) or "").strip())
    if n_filled >= 2:
        n_total3 += 1
        pos = prefix_pos(rf)
        if pos:
            hit_pos3[pos] += 1
print(f"  bodies: {n_total3}, posiciones únicas: {len(hit_pos3)}")
print()

# Hipotesis 4: campos críticos Páver (Material + Tratamiento o Medidas Netas)
print("=== Hipótesis 4: Material rellenado (componentes Paver-fabricados) ===")
hit_pos4 = defaultdict(int)
n_total4 = 0
for c in components:
    rf = c.get("_raw_fields") or {}
    if (rf.get("Material") or "").strip():
        n_total4 += 1
        pos = prefix_pos(rf)
        if pos:
            hit_pos4[pos] += 1
print(f"  bodies: {n_total4}, posiciones únicas: {len(hit_pos4)}")
print()

# Hipotesis 5: AL MENOS 3 fields Recanvis (excluyendo Util Nº)
for thresh in (2, 3, 4, 5):
    print(f"=== Hipótesis: ≥{thresh} fields Recanvis (excluyendo Util Nº) ===")
    hit = defaultdict(int)
    n = 0
    for c in components:
        rf = c.get("_raw_fields") or {}
        n_filled = sum(1 for f in RECANVIS_11 if f != "Util Nº" and (rf.get(f) or "").strip())
        if n_filled >= thresh:
            n += 1
            pos = prefix_pos(rf)
            if pos:
                hit[pos] += 1
    mark = "  <<<< 229/45" if (n == 229 and len(hit) == 45) else (
           "  ~cerca" if (200 <= n <= 260 and 40 <= len(hit) <= 50) else "")
    print(f"  bodies: {n}, posiciones únicas: {len(hit)}{mark}")
