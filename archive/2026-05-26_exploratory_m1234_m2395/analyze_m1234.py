"""Análisis M-1234 con pipeline V479 strict."""
import sys, io
sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding="utf-8", errors="replace")

sys.path.insert(0, r"F:\PaverOS\backend\scripts")
import visi_full_extract as ext
from visi_to_paverbd_adapter import adapt_extractor_payload

wkf = r"F:\Troquel\M-1234.WKF"
print(f"[1/3] EXTRACT abriendo {wkf}...")
visi, asm = ext.open_or_reuse(wkf)
keys, bodies = visi.GetVisibleEntities()
total = len(bodies)
print(f"  bodies total: {total}")

components_raw = []
for i in range(1, total + 1):
    try:
        b = bodies.Item(i)
        if b is None:
            continue
        comp = ext.extract_component(b, asm, i)
        components_raw.append(comp)
    except Exception:
        continue
print(f"  components extraidos: {len(components_raw)}")

# Detectar util_n
util_n_detected = ""
for c in components_raw:
    un = (c.get("util_n") or "").strip()
    if un:
        util_n_detected = un
        break
print(f"  Util N detectado: {util_n_detected or '(ninguno)'}")

# Adapter strict
raw_payload = {
    "wkf_file": wkf,
    "die_number": util_n_detected or "UNKNOWN",
    "bodies_total": total,
    "components_count": len(components_raw),
    "components": components_raw,
}

print("\n[2/3] ADAPT strict_posicion_explicit=True ...")
adapted, stats = adapt_extractor_payload(
    raw_payload,
    die_number_override=util_n_detected,
    strict_posicion_explicit=True,
)
print(f"  importables: {stats['importable']}/{stats['total_raw']}")
print(f"  skipped_by_reason: {stats['skipped_by_reason']}")
print(f"  proveedores: {stats['proveedores_detectados']}")
print(f"  fuera_plantilla_unique: {stats['fuera_plantilla_unique']}")

print("\n[3/3] Componentes que cumplen filtro strict Posicion explicita:")
items = adapted.get("components", [])
if not items:
    print("  (ninguno)")
for c in items[:50]:
    print(
        f"  pos={c.get('position_code')} | tipo={c.get('tipo_componente')} | "
        f"mat={c.get('material') or '-'} | tratamiento={c.get('tratamiento_termico') or '-'} | "
        f"acabado={c.get('recubrimiento') or '-'} | "
        f"bbox=({c.get('bbox_x_mm') or '-'},{c.get('bbox_y_mm') or '-'},{c.get('bbox_z_mm') or '-'}) | "
        f"cant={c.get('cantidad') or 1} | name={c.get('visi_body_name') or '-'}"
    )

# Bonus: cuantos bodies tienen Posicion (vacia o no)
print("\n[BONUS] Estadistica campo Posicion en VISI:")
with_pos = 0
empty_pos = 0
no_field = 0
sample_pos_filled = []
for c in components_raw:
    rf = c.get("_raw_fields") or {}
    if "Posición" in rf:
        if (rf["Posición"] or "").strip():
            with_pos += 1
            if len(sample_pos_filled) < 10:
                sample_pos_filled.append((c.get("_index"), rf["Posición"]))
        else:
            empty_pos += 1
    else:
        no_field += 1
print(f"  bodies con Posicion rellena : {with_pos}")
print(f"  bodies con Posicion vacia   : {empty_pos}")
print(f"  bodies SIN campo Posicion   : {no_field}")
if sample_pos_filled:
    print("  Sample valores rellenos:")
    for idx, val in sample_pos_filled:
        print(f"    body {idx}: '{val}'")

# Sample raw_fields para ver TODOS los campos que devuelve VISI
print("\n[BONUS 2] Sample _raw_fields del body 1:")
if components_raw:
    rf = components_raw[0].get("_raw_fields") or {}
    for k, v in rf.items():
        v_str = (str(v) or "")[:80]
        print(f"    {k!r}: {v_str!r}")
