"""Codifica bodies desde un JSON raw (visi_full_extract output) sin re-extraer.
Usa formato MDCT 4.3.35: Pos-DescCamel-Rev-Troq (4 segmentos sin lote).
"""
import sys, io, json, re
from pathlib import Path
sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding="utf-8", errors="replace")


def to_camel(text: str) -> str:
    if not text:
        return ""
    words = re.split(r"[^A-Za-zÁÉÍÓÚáéíóúÑñ0-9]+", text.strip())
    return "".join(w[:1].upper() + w[1:] for w in words if w)


def suggest_position_mdct(body_idx: int, vol_mm3: float, dims: str, treat: str, mat: str) -> tuple[str, str]:
    if not treat and (mat or "").upper() in ("ST-52", "ST52", "S355"):
        if body_idx <= 2: return f"100{body_idx}", "Placa Inferior"
        if body_idx <= 4: return f"200{body_idx-2}", "Placa Intermedia"
        return f"300{body_idx-4}", "Placa Superior"
    vol_cm3 = (vol_mm3 or 0) / 1000.0
    parts = re.findall(r"[\d.]+", dims or "")
    nums = [float(p) for p in parts[:3]] if parts else [0, 0, 0]
    while len(nums) < 3:
        nums.append(0)
    is_punch_like = max(nums) > 1.6 * min(nums) if min(nums) > 0 else False
    is_thin = min(nums) < 5 if min(nums) > 0 else False
    base = body_idx % 100
    if vol_cm3 < 30 and is_punch_like:
        return f"3{200 + base:03d}"[:4], "Punzón Superior"
    if vol_cm3 < 30:
        return f"1{100 + base:03d}"[:4], "Postizo Corte Inferior"
    if is_thin:
        return f"3{200 + base:03d}"[:4], "Punzón Superior"
    if vol_cm3 < 100:
        return f"1{200 + base:03d}"[:4], "Postizo Doblado Inferior"
    return f"1{100 + base:03d}"[:4], "Postizo Corte Inferior"


def build_smart_code(pos: str, desc: str, rev: str, util_n: str) -> str:
    pos = (pos or "").strip() or "????"
    desc_camel = to_camel(desc) or "_"
    rev_norm = (rev or "").strip()
    if not rev_norm or rev_norm in ("0", "00", "ORIGINAL"):
        rev_norm = "//"
    troq = (util_n or "").strip().replace("M-", "").replace("m-", "") or "????"
    return f"{pos}-{desc_camel}-{rev_norm}-{troq}"


def main():
    raw_path = Path(sys.argv[1] if len(sys.argv) > 1 else r"F:\Troquel\M-2395_extract_raw.json")
    if not raw_path.is_file():
        print(f"[FAIL] no existe {raw_path}")
        return 1

    data = json.loads(raw_path.read_text(encoding="utf-8"))
    util_n_doc = data.get("die_number", "")
    components = data.get("components", [])
    print(f"Archivo: {raw_path.name}")
    print(f"Troquel: {util_n_doc}")
    print(f"Total bodies: {data.get('bodies_total', '?')}, components extraidos: {len(components)}")
    print()

    # Estadísticas de campos Recanvis rellenos
    stats = {"posicion": 0, "descripcion": 0, "revision": 0,
             "material": 0, "tratamiento": 0, "acabado": 0,
             "medidas_netas": 0, "util_n": 0}
    for c in components:
        rf = c.get("_raw_fields") or {}
        if (rf.get("Posición") or "").strip(): stats["posicion"] += 1
        if (rf.get("Descripción") or "").strip(): stats["descripcion"] += 1
        if (rf.get("Revisión") or "").strip(): stats["revision"] += 1
        if (rf.get("Material") or "").strip(): stats["material"] += 1
        if (rf.get("Tratamiento") or "").strip(): stats["tratamiento"] += 1
        if (rf.get("Acabado") or "").strip(): stats["acabado"] += 1
        if (rf.get("Medidas Netas") or "").strip(): stats["medidas_netas"] += 1
        if (rf.get("Util Nº") or "").strip(): stats["util_n"] += 1

    print("=== POBLAMIENTO CAMPOS RECANVIS ===")
    total = len(components)
    for k, v in stats.items():
        pct = v * 100.0 / total if total else 0
        print(f"  {k:<14} {v:>5}/{total} ({pct:.1f}%)")
    print()

    # === MODO REAL: cascada para encontrar posición ===
    # 1. Field2 Posición (oficial Recanvis)
    # 2. Prefijo numérico de Definition / Nomenclature / Part Number (real Paver)
    # 3. Prefijo de Artículo
    def extract_position(rf: dict) -> tuple[str, str]:
        """Devuelve (codigo_posicion, fuente). Cascada real Paver."""
        v = (rf.get("Posición") or "").strip()
        if v:
            return v, "Posición_Recanvis"
        for field in ("Definition", "Nomenclature", "Part Number", "Artículo"):
            val = (rf.get(field) or "").strip()
            if not val:
                continue
            m = re.match(r"^\s*(\d{3,4})[_\- ]", val)
            if m:
                return m.group(1), f"prefix_{field}"
        return "", "(no_detectable)"

    pos_sources = {}
    pos_unique_codes = set()
    for c in components:
        rf = c.get("_raw_fields") or {}
        code, src = extract_position(rf)
        pos_sources[src] = pos_sources.get(src, 0) + 1
        if code:
            pos_unique_codes.add(code)

    print()
    print("=== POSICION DETECTADA (cascada Paver real) ===")
    for src, n in sorted(pos_sources.items(), key=lambda x: -x[1]):
        print(f"  {src:<25} {n:>5} bodies")
    print(f"  TOTAL POSICIONES UNICAS: {len(pos_unique_codes)}")
    print()

    # Sample 25 codificaciones con cascada real
    print("=== SAMPLE 25 SMART-CODES (cascada real) ===")
    print(f"{'#':>4}  {'Smart-Code':<55}  {'Origen pos':<22}")
    print("-" * 90)
    seen_codes = set()
    for i, c in enumerate(components, 1):
        rf = c.get("_raw_fields") or {}
        pos_code, src = extract_position(rf)
        if not pos_code:
            continue
        desc_raw = (rf.get("Descripción") or "").strip()
        # Si vacio, fallback a parte non-numerica de Definition
        if not desc_raw:
            defn = (rf.get("Definition") or "").strip()
            m = re.match(r"^\d+[_\- ]+(.+)$", defn)
            if m:
                desc_raw = m.group(1)
        rev = (rf.get("Revisión") or "").strip()
        util_n = (rf.get("Util Nº") or util_n_doc).strip()
        sc = build_smart_code(pos_code, desc_raw, rev, util_n)
        if sc in seen_codes:
            continue
        seen_codes.add(sc)
        print(f"{i:>4}  {sc:<55}  {src:<22}")
        if len(seen_codes) >= 25:
            break

    # Distribución por sub-categoría sugerida
    print()
    print("=== DISTRIBUCION SUB-CATEGORIAS SUGERIDAS (todos los components) ===")
    cat_count = {}
    for c in components:
        rf = c.get("_raw_fields") or {}
        mat = (rf.get("Material") or "").strip()
        treat = (rf.get("Tratamiento") or "").strip()
        med = (rf.get("Medidas Netas") or "").strip()
        vol = c.get("volume") or 0
        _, subcat = suggest_position_mdct(c.get("_index", 1), vol, med, treat, mat)
        cat_count[subcat] = cat_count.get(subcat, 0) + 1
    for cat, n in sorted(cat_count.items(), key=lambda x: -x[1]):
        print(f"  {cat:<32} {n:>5}")


if __name__ == "__main__":
    main()
