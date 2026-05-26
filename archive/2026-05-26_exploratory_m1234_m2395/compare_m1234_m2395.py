"""Comparar M-1234 y M-2395 con el MISMO filtro Recanvis ≥3 fields."""
import sys, io, json, re
from pathlib import Path
from collections import defaultdict
sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding="utf-8", errors="replace")
sys.path.insert(0, r"F:\PaverOS\backend\scripts")
import visi_full_extract as ext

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


def count_recanvis(rf):
    return sum(1 for f in RECANVIS_11 if f != "Util Nº" and (rf.get(f) or "").strip())


def analyze(wkf_path: str, raw_json: str | None = None):
    print(f"═══════════════════════════════════════════════════════════════")
    print(f"  {Path(wkf_path).name}")
    print(f"═══════════════════════════════════════════════════════════════")

    if raw_json and Path(raw_json).is_file():
        data = json.loads(Path(raw_json).read_text(encoding="utf-8"))
        components = data.get("components", [])
        total = data.get("bodies_total", len(components))
    else:
        visi, asm = ext.open_or_reuse(wkf_path)
        _, bodies = visi.GetVisibleEntities()
        total = len(bodies)
        components = []
        for i in range(1, total + 1):
            try:
                b = bodies.Item(i)
                if b is None:
                    continue
                components.append(ext.extract_component(b, asm, i))
            except Exception:
                pass

    print(f"Total bodies VISI: {total}")
    print(f"Components con metadata: {len(components)}")

    # Distribución bodies por # fields Recanvis rellenados
    fields_hist = defaultdict(int)
    for c in components:
        rf = c.get("_raw_fields") or {}
        n = count_recanvis(rf)
        fields_hist[n] += 1
    print(f"\nHistograma fields Recanvis rellenos (sin Util Nº):")
    for k in sorted(fields_hist.keys()):
        bar = "█" * min(50, fields_hist[k] // max(1, max(fields_hist.values())//50))
        print(f"  {k} fields: {fields_hist[k]:>5} bodies  {bar}")

    # Filtro mismo: ≥3 fields Recanvis
    by_pos = defaultdict(int)
    for c in components:
        rf = c.get("_raw_fields") or {}
        if count_recanvis(rf) >= 3:
            pos = prefix_pos(rf)
            if pos:
                by_pos[pos] += 1

    n_bodies = sum(by_pos.values())
    print(f"\nFiltro ≥3 fields Recanvis: {n_bodies} bodies / {len(by_pos)} posiciones únicas")
    print()


analyze(r"F:\Troquel\M-1234.WKF")
print()
analyze(r"F:\Troquel\M-2395.wkf", raw_json=r"F:\Troquel\M-2395_extract_raw.json")
