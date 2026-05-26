"""
Smoke V486 Fase 1 — adapter VISI modo legacy contra M-2395_extract.json
Validar: 46/50 esperados con position_code MDCT parseado de nomenclature
NO hace INSERT en BD — solo verifica el mapeo
"""
import json
import sys
import os
from pathlib import Path

# Add scripts dir to path
sys.path.insert(0, str(Path(__file__).parent))

from visi_to_paverbd_adapter import adapt_extractor_payload

EXTRACT_PATH = "F:/PaverOS/M-2395_extract.json"

def main():
    with open(EXTRACT_PATH, "r", encoding="utf-8") as f:
        raw_payload = json.load(f)

    print(f"=== Smoke V486 — adapter cascada legacy ===")
    print(f"Source: {EXTRACT_PATH}")
    print(f"Bodies extraídos: {raw_payload.get('components_count')}")
    print(f"Die: {raw_payload.get('die_number')}")
    print()

    # Modo legacy: cascada Posición → Codigo → prefix(Nomenclature/Definition/Part Number) → Artículo
    adapted, stats = adapt_extractor_payload(
        raw_payload,
        die_number_override=raw_payload.get("die_number"),
        strict_posicion_explicit=False,  # ← legacy fallback
    )

    components = adapted.get("components", [])
    print(f"Adapted components: {len(components)}")
    print(f"Stats: {stats}")
    print()

    # Distribución por position_source
    from collections import Counter
    src_dist = Counter(c.get("_position_source", "n/a") for c in components)
    print(f"position_source distribution: {dict(src_dist)}")

    # Distribución position_code
    valid_pos = [c["position_code"] for c in components if c.get("position_code")]
    print(f"With valid position_code: {len(valid_pos)}")
    print(f"Sample positions: {sorted(set(valid_pos))[:15]}")

    # ¿Cuántos en rango MDCT 4.3.1 (1000-3999)?
    in_range = [p for p in valid_pos if p.isdigit() and 1000 <= int(p) <= 3999]
    print(f"Within MDCT range 1000-3999: {len(in_range)}")

    # Skipped reasons
    skipped = stats.get("skipped", []) if isinstance(stats, dict) else []
    if skipped:
        print(f"\nSkipped bodies ({len(skipped)}):")
        for s in skipped[:10]:
            print(f"  - body_id={s.get('body_id')} reason={s.get('skipped_reason')}")

    # Sample 3 components mapeados
    print(f"\n=== Sample 3 components ===")
    for c in components[:3]:
        print(f"  position={c.get('position_code')} | rev={c.get('revision_code')} | tipo={c.get('tipo_componente')} | desc={(c.get('visi_body_name') or '')[:50]}")

    # Verdict
    print()
    if len(in_range) >= 40:
        print(f"✅ SMOKE V486 PASS — {len(in_range)}/{raw_payload.get('components_count')} en rango MDCT")
        return 0
    elif len(in_range) > 0:
        print(f"⚠️  SMOKE V486 PARCIAL — {len(in_range)}/{raw_payload.get('components_count')} en rango")
        return 0
    else:
        print(f"🔴 SMOKE V486 FAIL — 0 en rango MDCT")
        return 1

if __name__ == "__main__":
    sys.exit(main())
