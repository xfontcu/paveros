"""Agrupacion por posicion con criterios Paver para llegar a las 229 / 45."""
import sys, io, json, re
from pathlib import Path
from collections import defaultdict
sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding="utf-8", errors="replace")

raw = json.loads(Path(r"F:\Troquel\M-2395_extract_raw.json").read_text(encoding="utf-8"))
components = raw.get("components", [])


def prefix_pos(rf: dict) -> str:
    """Extrae prefijo numerico de Definition (4 digitos)."""
    for field in ("Definition", "Nomenclature", "Part Number"):
        v = (rf.get(field) or "").strip()
        m = re.match(r"^(\d{3,4})[_\- ]", v)
        if m:
            return m.group(1)
    return ""


# Agrupacion 1: TODOS con prefijo
group_all = defaultdict(list)
for c in components:
    rf = c.get("_raw_fields") or {}
    pos = prefix_pos(rf)
    if pos:
        group_all[pos].append(c)

print(f"GRUPO 1 — Todos con prefijo: {sum(len(v) for v in group_all.values())} bodies en {len(group_all)} posiciones unicas")
print()

# Filtros progresivos para llegar a "229 / 45"
filters = [
    ("solo Material rellenado", lambda c: (c.get("_raw_fields", {}).get("Material") or "").strip()),
    ("Material 1.2379", lambda c: (c.get("_raw_fields", {}).get("Material") or "").strip() == "1.2379"),
    ("Tratamiento rellenado", lambda c: (c.get("_raw_fields", {}).get("Tratamiento") or "").strip()),
    ("Medidas Netas rellenadas", lambda c: (c.get("_raw_fields", {}).get("Medidas Netas") or "").strip()),
    ("Mat + Tratamiento", lambda c: (c.get("_raw_fields", {}).get("Material") or "").strip() and (c.get("_raw_fields", {}).get("Tratamiento") or "").strip()),
    ("Mat + Trat + Medidas Netas", lambda c: (c.get("_raw_fields", {}).get("Material") or "").strip() and (c.get("_raw_fields", {}).get("Tratamiento") or "").strip() and (c.get("_raw_fields", {}).get("Medidas Netas") or "").strip()),
    ("Descripción rellenada", lambda c: (c.get("_raw_fields", {}).get("Descripción") or "").strip()),
    ("Revisión rellenada", lambda c: (c.get("_raw_fields", {}).get("Revisión") or "").strip()),
    ("Mat + Trat + Med + Desc", lambda c:
        (c.get("_raw_fields", {}).get("Material") or "").strip()
        and (c.get("_raw_fields", {}).get("Tratamiento") or "").strip()
        and (c.get("_raw_fields", {}).get("Medidas Netas") or "").strip()
        and (c.get("_raw_fields", {}).get("Descripción") or "").strip()),
    ("Mat + Trat + Med + Desc + Rev", lambda c:
        (c.get("_raw_fields", {}).get("Material") or "").strip()
        and (c.get("_raw_fields", {}).get("Tratamiento") or "").strip()
        and (c.get("_raw_fields", {}).get("Medidas Netas") or "").strip()
        and (c.get("_raw_fields", {}).get("Descripción") or "").strip()
        and (c.get("_raw_fields", {}).get("Revisión") or "").strip()),
]

print(f"{'Filtro':<40} {'Bodies':>8} {'Posiciones únicas':>20}")
print("-" * 75)
for label, pred in filters:
    g = defaultdict(int)
    n = 0
    for c in components:
        rf = c.get("_raw_fields") or {}
        pos = prefix_pos(rf)
        if pos and pred(c):
            g[pos] += 1
            n += 1
    mark = "  <<< 229/45 buscado" if (n == 229 and len(g) == 45) else (
           "  ~ cerca" if (200 <= n <= 260 and 40 <= len(g) <= 50) else "")
    print(f"{label:<40} {n:>8} {len(g):>20}{mark}")
