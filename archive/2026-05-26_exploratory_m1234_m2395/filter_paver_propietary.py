"""Filtrar las 45 posiciones Paver propietarias vs 191 normalizadas."""
import sys, io, json, re
from pathlib import Path
from collections import defaultdict
sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding="utf-8", errors="replace")

raw = json.loads(Path(r"F:\Troquel\M-2395_extract_raw.json").read_text(encoding="utf-8"))
components = raw.get("components", [])


def prefix_pos(rf):
    for f in ("Definition", "Nomenclature", "Part Number"):
        v = (rf.get(f) or "").strip()
        m = re.match(r"^(\d{3,4})[_\- ]", v)
        if m:
            return m.group(1)
    return ""


# Keywords que indican NORMALIZADO/proveedor (NO Paver propietario)
NORMAL_KW = [
    "ROYME", "Royme",
    "DIN", "ISO", "DAYTON",
    "Tornillo", "tornillo", "Allen", "TORNILLO",
    "Columna", "columna", "Pillar",
    "Casquillo", "casquillo", "Bush",
    "Pasador", "Pasadores", "PASADOR",
    "Muelle", "muelle", "Molla", "Spring",
    "Nitrogeno", "Nitr", "Gas", "NITRO",
    "Jaula", "Bolas", "BOLAS",
    "BORGWARNER", "Misumi", "MISUMI", "HASCO", "Hasco",
    "Norm", "norm",
    "Stop", "Tope normalizad",
    "Rulina", "RULINA",
    "Arandela", "arandela", "ARANDELA",
    "TELEMECANIQUE", "Telemecanique", "Keyence", "KEYENCE",
    "BRANKAMP", "Brankamp",
    "Distancial", "Cala", "CALA",
    "Mirror",  # duplicados simetricos no son items propietarios independientes
    "RMAC", "RMAO",  # codigos casquillos proveedor
    "Limitador",  # suelen ser comerciales
    "Centrador", "centrador",
    "Regle", "regle",
    "Cilindro", "cilindro",
    "MAT-D",  # codigos material proveedor
    "Distanci", "distanci",
    "Elevador", "elevador",  # suelen ser DAYTON
    "Candela",  # son sensores
]


def is_normalizado(text: str) -> bool:
    if not text:
        return False
    for kw in NORMAL_KW:
        if kw in text:
            return True
    return False


# Filtro: posicion donde NINGUN body de esa posicion tiene keyword normalizado
all_positions = defaultdict(lambda: {"bodies": 0, "is_normalizado_in_any": False,
                                      "descs": set(), "definitions": set()})

for c in components:
    rf = c.get("_raw_fields") or {}
    pos = prefix_pos(rf)
    if not pos:
        continue
    all_positions[pos]["bodies"] += 1
    desc = (rf.get("Descripción") or "")
    defn = (rf.get("Definition") or "")
    nomen = (rf.get("Nomenclature") or "")
    if desc:
        all_positions[pos]["descs"].add(desc)
    if defn:
        all_positions[pos]["definitions"].add(defn[:50])
    full_text = " | ".join([desc, defn, nomen])
    if is_normalizado(full_text):
        all_positions[pos]["is_normalizado_in_any"] = True

# Stats
total_pos = len(all_positions)
norm_pos = sum(1 for p in all_positions.values() if p["is_normalizado_in_any"])
paver_pos = total_pos - norm_pos
norm_bodies = sum(p["bodies"] for p in all_positions.values() if p["is_normalizado_in_any"])
paver_bodies = sum(p["bodies"] for p in all_positions.values() if not p["is_normalizado_in_any"])

print(f"=== Filtro Paver-propietario (excluyendo normalizados) ===")
print(f"  Total posiciones con prefijo:    {total_pos}")
print(f"  Posiciones normalizadas (ROYME/DIN/etc): {norm_pos:>4}   bodies: {norm_bodies}")
print(f"  Posiciones PAVER propietarias:        {paver_pos:>4}   bodies: {paver_bodies}")
print()

# Listar las posiciones Paver propietarias con descripcion + cantidad
print(f"=== Posiciones PAVER propietarias ({paver_pos} en total) ===")
paver_positions = {k: v for k, v in all_positions.items() if not v["is_normalizado_in_any"]}
for pos in sorted(paver_positions.keys()):
    info = paver_positions[pos]
    desc = next(iter(info["descs"]), "")[:35] if info["descs"] else "(sin desc)"
    defn = next(iter(info["definitions"]), "")[:45] if info["definitions"] else ""
    print(f"  {pos:<6} bodies={info['bodies']:>3}  desc='{desc}'  def='{defn}'")
