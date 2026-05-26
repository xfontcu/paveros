"""Búsqueda exhaustiva M-2395: TODOS los components con posicion detectable.
Genera tabla completa con smart-code para cada uno + guarda CSV."""
import sys, io, json, re, csv
from pathlib import Path
from collections import defaultdict
sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding="utf-8", errors="replace")

raw = json.loads(Path(r"F:\Troquel\M-2395_extract_raw.json").read_text(encoding="utf-8"))
components = raw.get("components", [])


def to_camel(text: str) -> str:
    if not text:
        return ""
    words = re.split(r"[^A-Za-zÁÉÍÓÚáéíóúÑñ0-9]+", text.strip())
    return "".join(w[:1].upper() + w[1:] for w in words if w)[:60]


def extract_position(rf: dict) -> tuple[str, str]:
    """Cascada: Field2 → prefix Definition/Nomenclature/Part Number → Articulo."""
    v = (rf.get("Posición") or "").strip()
    if v:
        return v, "Field2_Posicion"
    for f in ("Definition", "Nomenclature", "Part Number"):
        val = (rf.get(f) or "").strip()
        m = re.match(r"^(\d{3,4})[_\- ]", val)
        if m:
            return m.group(1), f"prefix_{f}"
    art = (rf.get("Artículo") or "").strip()
    m = re.match(r"^(\d{3,4})[_\- ]", art)
    if m:
        return m.group(1), "prefix_Articulo"
    return "", ""


def extract_description(rf: dict) -> str:
    """Cascada Descripcion → parte non-num de Definition → Nomenclature → Articulo."""
    v = (rf.get("Descripción") or "").strip()
    if v:
        return v
    for f in ("Definition", "Nomenclature", "Part Number"):
        val = (rf.get(f) or "").strip()
        m = re.match(r"^\d+[_\- ]+(.+)$", val)
        if m:
            return m.group(1).strip()
    return ""


def build_smart_code(pos, desc, rev, util_n):
    pos = (pos or "").strip()
    desc_c = to_camel(desc) or "_"
    rev_n = (rev or "").strip()
    if rev_n in ("", "0", "00", "ORIGINAL"):
        rev_n = "//"
    troq = (util_n or "").strip().replace("M-", "").replace("m-", "") or "????"
    return f"{pos}-{desc_c}-{rev_n}-{troq}"


# Agrupar por smart_code (única identidad)
all_rows = []
unique_positions = set()
position_sources = defaultdict(int)

for c in components:
    rf = c.get("_raw_fields") or {}
    pos, src = extract_position(rf)
    if not pos:
        continue
    unique_positions.add(pos)
    position_sources[src] += 1
    desc = extract_description(rf)
    rev = (rf.get("Revisión") or "").strip()
    util_n = (rf.get("Util Nº") or "M-2395").strip()
    sc = build_smart_code(pos, desc, rev, util_n)
    all_rows.append({
        "body_idx": c.get("_index"),
        "smart_code": sc,
        "position_code": pos,
        "position_source": src,
        "description": desc,
        "revision": rev or "//",
        "die_number": util_n,
        "material": (rf.get("Material") or "").strip(),
        "tratamiento": (rf.get("Tratamiento") or "").strip(),
        "acabado": (rf.get("Acabado") or "").strip(),
        "medidas_netas": (rf.get("Medidas Netas") or "").strip(),
        "medidas_brutas": (rf.get("Medidas Brutas") or "").strip(),
        "cantidad": c.get("cantidad") or 1,
        "proveedor": (rf.get("Proveedor") or "").strip(),
        "cliente": (rf.get("Cliente") or "").strip(),
        "conjunto": (rf.get("Conjunto") or "").strip(),
    })

# Stats
print(f"═══ M-2395 — TODOS los componentes con posición detectable ═══")
print(f"  Total bodies con metadata    : {len(components)}")
print(f"  Bodies con posición          : {len(all_rows)}")
print(f"  Posiciones únicas            : {len(unique_positions)}")
print(f"  Fuentes de posición:")
for src, n in sorted(position_sources.items(), key=lambda x: -x[1]):
    print(f"     {src:<25} {n:>5} bodies")
print()

# Agrupar por smart_code para ver únicos
sc_groups = defaultdict(list)
for r in all_rows:
    sc_groups[r["smart_code"]].append(r)
print(f"  Smart-codes únicos           : {len(sc_groups)}")
print()

# Guardar CSV completo
csv_path = Path(r"F:\Troquel\M-2395_components_with_position.csv")
with csv_path.open("w", encoding="utf-8-sig", newline="") as f:
    writer = csv.DictWriter(f, fieldnames=list(all_rows[0].keys()))
    writer.writeheader()
    writer.writerows(all_rows)
print(f"  CSV completo guardado: {csv_path}")
print(f"  ({len(all_rows)} filas)")
print()

# Mostrar primeras 60 smart-codes únicos
print(f"═══ Primeros 60 smart-codes únicos ═══")
print(f"{'Smart-Code':<55} {'Bodies':>6} {'Material':<8} {'Trat':<11}")
print("-" * 90)
for sc in sorted(sc_groups.keys())[:60]:
    rows = sc_groups[sc]
    sample = rows[0]
    print(f"{sc:<55} {len(rows):>6} {sample['material'][:7]:<8} {sample['tratamiento'][:10]:<11}")

# Tambien export TXT legible
txt_path = Path(r"F:\Troquel\M-2395_smart_codes.txt")
with txt_path.open("w", encoding="utf-8") as f:
    f.write(f"M-2395 — Smart-Codes MDCT 4.3.35 generados\n")
    f.write(f"Total components con posicion: {len(all_rows)} / Posiciones unicas: {len(unique_positions)}\n")
    f.write(f"Smart-codes unicos: {len(sc_groups)}\n\n")
    for sc in sorted(sc_groups.keys()):
        rows = sc_groups[sc]
        sample = rows[0]
        f.write(f"{sc}\n")
        f.write(f"   bodies: {len(rows)}, material: {sample['material']}, "
                f"tratamiento: {sample['tratamiento']}, "
                f"medidas: {sample['medidas_netas']}, "
                f"acabado: {sample['acabado']}\n\n")
print(f"\n  TXT legible guardado: {txt_path}")
