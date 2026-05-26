"""M-2395 — tabla de componentes con smart-code MDCT 4.3.35 al lado."""
import sys, io, json, re
from pathlib import Path
from collections import defaultdict
sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding="utf-8", errors="replace")

raw = json.loads(Path(r"F:\Troquel\M-2395_extract_raw.json").read_text(encoding="utf-8"))
components = raw.get("components", [])

RECANVIS_11 = ["Posición", "Descripción", "Revisión", "Cantidad", "Material",
               "Tratamiento", "Acabado", "Proveedor", "Medidas Brutas",
               "Medidas Netas", "Util Nº"]


def to_camel(text: str) -> str:
    if not text:
        return ""
    words = re.split(r"[^A-Za-zÁÉÍÓÚáéíóúÑñ0-9]+", text.strip())
    return "".join(w[:1].upper() + w[1:] for w in words if w)


def extract_position(rf: dict) -> str:
    """Cascada: Field2 → prefix Definition/Nomenclature/Part Number."""
    v = (rf.get("Posición") or "").strip()
    if v:
        return v
    for f in ("Definition", "Nomenclature", "Part Number"):
        val = (rf.get(f) or "").strip()
        m = re.match(r"^(\d{3,4})[_\- ]", val)
        if m:
            return m.group(1)
    return ""


def extract_description(rf: dict) -> str:
    """Cascada: Descripción → parte non-numérica de Definition."""
    v = (rf.get("Descripción") or "").strip()
    if v:
        return v
    defn = (rf.get("Definition") or "").strip()
    m = re.match(r"^\d+[_\- ]+(.+)$", defn)
    if m:
        return m.group(1)
    return ""


def build_smart_code(pos, desc, rev, util_n):
    pos = (pos or "").strip()
    desc_c = to_camel(desc) or "_"
    rev_n = (rev or "").strip() or "//"
    troq = (util_n or "").strip().replace("M-", "") or "????"
    return f"{pos}-{desc_c}-{rev_n}-{troq}"


# Filtro: ≥3 fields Recanvis (sin Util Nº) — vista Recanvis aproximada
def count_recanvis(rf):
    return sum(1 for f in RECANVIS_11 if f != "Util Nº" and (rf.get(f) or "").strip())


# Agrupar por posición — un body representativo por posición
by_pos = {}
for c in components:
    rf = c.get("_raw_fields") or {}
    n = count_recanvis(rf)
    if n < 3:
        continue
    pos = extract_position(rf)
    if not pos:
        continue
    if pos in by_pos:
        # Mantener el body con más campos rellenos
        if n > by_pos[pos]["n_filled"]:
            by_pos[pos] = {"rf": rf, "n_filled": n, "comp": c}
    else:
        by_pos[pos] = {"rf": rf, "n_filled": n, "comp": c}

# Imprimir tabla
print(f"M-2395 — vista Recanvis (≥3 fields): {len(by_pos)} posiciones únicas\n")
print(f"{'Smart-Code':<48}  {'Material':<8}  {'Trat':<11}  {'Med Netas':<22}  {'Bodies':>6}")
print("-" * 110)

# Contar bodies por posición (todos, no solo representativo)
bodies_per_pos = defaultdict(int)
for c in components:
    rf = c.get("_raw_fields") or {}
    if count_recanvis(rf) >= 3:
        pos = extract_position(rf)
        if pos:
            bodies_per_pos[pos] += 1

for pos in sorted(by_pos.keys()):
    info = by_pos[pos]
    rf = info["rf"]
    desc = extract_description(rf)
    rev = (rf.get("Revisión") or "").strip()
    util_n = (rf.get("Util Nº") or "M-2395").strip()
    mat = (rf.get("Material") or "")[:7]
    trat = (rf.get("Tratamiento") or "")[:10]
    med = (rf.get("Medidas Netas") or "")[:21]
    bodies_count = bodies_per_pos[pos]
    sc = build_smart_code(pos, desc, rev, util_n)
    print(f"{sc:<48}  {mat:<8}  {trat:<11}  {med:<22}  {bodies_count:>6}")
