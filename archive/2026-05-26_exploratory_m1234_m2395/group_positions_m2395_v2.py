"""Más filtros para llegar a 229 / 45."""
import sys, io, json, re
from pathlib import Path
from collections import defaultdict
sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding="utf-8", errors="replace")

raw = json.loads(Path(r"F:\Troquel\M-2395_extract_raw.json").read_text(encoding="utf-8"))
components = raw.get("components", [])


def prefix_pos(rf):
    for field in ("Definition", "Nomenclature", "Part Number"):
        v = (rf.get(field) or "").strip()
        m = re.match(r"^(\d{3,4})[_\- ]", v)
        if m:
            return m.group(1), int(m.group(1))
    return "", 0


# Range filters MDCT 4.3.1
RANGES = {
    "Inferior Placa (1001-1099)":   lambda n: 1001 <= n <= 1099,
    "Inferior Postizo Corte (1100-1199)": lambda n: 1100 <= n <= 1199,
    "Inferior Postizo Doblado (1200-1499)": lambda n: 1200 <= n <= 1499,
    "Inferior Normalizado (1500-1999)": lambda n: 1500 <= n <= 1999,
    "Intermedia Placa (2000-2199)": lambda n: 2000 <= n <= 2199,
    "Intermedia Postizo Doblado (2200-2499)": lambda n: 2200 <= n <= 2499,
    "Intermedia Normalizado (2500-2999)": lambda n: 2500 <= n <= 2999,
    "Superior Placa (3000-3199)":   lambda n: 3000 <= n <= 3199,
    "Superior Punzon (3200-3499)":  lambda n: 3200 <= n <= 3499,
    "Superior Normalizado (3500-3999)": lambda n: 3500 <= n <= 3999,
    "Fuera rangos MDCT": lambda n: n < 1000 or n > 3999,
}

# Conteo por rango (bodies con prefijo)
by_range = defaultdict(lambda: {"bodies": 0, "positions": set()})
for c in components:
    rf = c.get("_raw_fields") or {}
    code, n = prefix_pos(rf)
    if not code:
        continue
    for name, pred in RANGES.items():
        if pred(n):
            by_range[name]["bodies"] += 1
            by_range[name]["positions"].add(code)
            break

print("=== Distribucion bodies por rango MDCT 4.3.1 ===")
print(f"{'Rango':<45} {'Bodies':>8} {'Pos únicas':>12}")
print("-" * 70)
total_b, total_p = 0, set()
for name, info in RANGES.items():
    d = by_range[name]
    print(f"{name:<45} {d['bodies']:>8} {len(d['positions']):>12}")
    total_b += d["bodies"]
    total_p |= d["positions"]
print(f"{'TOTAL':<45} {total_b:>8} {len(total_p):>12}")

# Combinaciones de rangos que pueden dar 229/45
print()
print("=== Combinaciones de rangos buscando 229/45 ===")
combos = [
    ("Recambios (Postizo Corte + Doblado + Punzón)",
        lambda n: (1100<=n<=1499) or (2200<=n<=2499) or (3200<=n<=3499)),
    ("Solo Postizos (Inferior + Intermedia)",
        lambda n: (1100<=n<=1499) or (2200<=n<=2499)),
    ("Postizo Corte Inferior + Punzón Superior",
        lambda n: (1100<=n<=1199) or (3200<=n<=3499)),
    ("Solo Inferior recambios (1100-1499)",
        lambda n: 1100<=n<=1499),
    ("Solo Intermedia recambios (2200-2499)",
        lambda n: 2200<=n<=2499),
    ("Inferior+Intermedia+Superior NO normalizados",
        lambda n: (1001<=n<=1499) or (2000<=n<=2499) or (3000<=n<=3499)),
    ("Solo posiciones del MDCT NO Normalizados (todos)",
        lambda n: (1001<=n<=1499) or (2000<=n<=2499) or (3000<=n<=3499)),
]
for label, pred in combos:
    g = defaultdict(int)
    for c in components:
        rf = c.get("_raw_fields") or {}
        code, n = prefix_pos(rf)
        if code and pred(n):
            g[code] += 1
    mark = "  <<<< 229/45" if (sum(g.values())==229 and len(g)==45) else (
           "  cerca" if (200<=sum(g.values())<=260 and 40<=len(g)<=50) else "")
    print(f"  {label:<55} bodies={sum(g.values()):>5}  pos={len(g):>4}{mark}")

# Hipotesis: agrupacion por subensamble (Conjunto = 'MATRIZ PROGRESIVA')
print()
print("=== Filtro Conjunto MATRIZ PROGRESIVA + Mat + Trat ===")
g = defaultdict(int)
for c in components:
    rf = c.get("_raw_fields") or {}
    code, _ = prefix_pos(rf)
    if not code:
        continue
    if (rf.get("Conjunto") or "").strip().upper() != "MATRIZ PROGRESIVA":
        continue
    if not (rf.get("Material") or "").strip():
        continue
    g[code] += 1
print(f"  bodies={sum(g.values())}  pos_unicas={len(g)}")

# Top posiciones por count para entender estructura
print()
print("=== Top 20 posiciones por count (cuantas instancias por posición) ===")
all_pos = defaultdict(int)
for c in components:
    rf = c.get("_raw_fields") or {}
    code, _ = prefix_pos(rf)
    if code:
        all_pos[code] += 1
top = sorted(all_pos.items(), key=lambda x: -x[1])[:20]
for pos, n in top:
    print(f"  {pos:<6} {n:>4} instancias")

# Histograma counts
print()
print("=== Histograma: cuántas posiciones tienen N instancias ===")
hist = defaultdict(int)
for _, n in all_pos.items():
    hist[n] += 1
for k in sorted(hist.keys())[:25]:
    print(f"  {k:>4} instancias -> {hist[k]:>4} posiciones")
