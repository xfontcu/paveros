"""M-1234 — mostrar SOLO componentes con campo Posicion rellenado en VISI."""
import sys, io, re
sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding="utf-8", errors="replace")
sys.path.insert(0, r"F:\PaverOS\backend\scripts")
import visi_full_extract as ext


def to_camel(text: str) -> str:
    if not text:
        return ""
    words = re.split(r"[^A-Za-zÁÉÍÓÚáéíóúÑñ0-9]+", text.strip())
    return "".join(w[:1].upper() + w[1:] for w in words if w)


def build_smart_code(pos, desc, rev, util_n):
    pos = (pos or "").strip()
    desc_c = to_camel(desc) or "_"
    rev_n = (rev or "").strip() or "//"
    troq = (util_n or "").strip().replace("M-", "") or "????"
    return f"{pos}-{desc_c}-{rev_n}-{troq}"


visi, asm = ext.open_or_reuse(r"F:\Troquel\M-1234.WKF")
_, bodies = visi.GetVisibleEntities()
total = len(bodies)

print(f"M-1234.WKF — total bodies VISI: {total}\n")

with_pos = []
without_pos = []

for i in range(1, total + 1):
    try:
        b = bodies.Item(i)
        if b is None:
            continue
        comp = ext.extract_component(b, asm, i)
        rf = comp.get("_raw_fields") or {}
        pos = (rf.get("Posición") or "").strip()
        # Cascada: si Field2 vacio, mirar prefijo Definition
        pos_source = "Field2_Posición"
        if not pos:
            for f in ("Definition", "Nomenclature", "Part Number"):
                v = (rf.get(f) or "").strip()
                m = re.match(r"^(\d{3,4})[_\- ]", v)
                if m:
                    pos = m.group(1)
                    pos_source = f"prefix_{f}"
                    break
        info = {
            "idx": comp.get("_index", i),
            "pos": pos,
            "pos_source": pos_source if pos else "(sin posición)",
            "desc": (rf.get("Descripción") or "").strip(),
            "mat": (rf.get("Material") or "").strip(),
            "trat": (rf.get("Tratamiento") or "").strip(),
            "acab": (rf.get("Acabado") or "").strip(),
            "med_netas": (rf.get("Medidas Netas") or "").strip(),
            "med_brutas": (rf.get("Medidas Brutas") or "").strip(),
            "rev": (rf.get("Revisión") or "").strip(),
            "util_n": (rf.get("Util Nº") or "").strip(),
            "cantidad": comp.get("cantidad"),
            "raw_definition": (rf.get("Definition") or "").strip(),
        }
        if pos:
            with_pos.append(info)
        else:
            without_pos.append(info)
    except Exception as e:
        print(f"  ERROR body {i}: {e}")


print(f"╔════════════════════════════════════════════════════════════╗")
print(f"║ Componentes CON posicion:    {len(with_pos):>3}                          ║")
print(f"║ Componentes SIN posicion:    {len(without_pos):>3}                          ║")
print(f"╚════════════════════════════════════════════════════════════╝\n")

if with_pos:
    print("═══ COMPONENTES CON POSICION ═══")
    for c in with_pos:
        sc = build_smart_code(c["pos"], c["desc"], c["rev"], c["util_n"])
        print(f"\n  Body {c['idx']:>2}  Smart-Code: {sc}")
        print(f"    Origen pos     : {c['pos_source']}")
        print(f"    Descripción    : {c['desc'] or '(vacío)'}")
        print(f"    Material       : {c['mat'] or '(vacío)'}")
        print(f"    Tratamiento    : {c['trat'] or '(vacío)'}")
        print(f"    Acabado        : {c['acab'] or '(vacío)'}")
        print(f"    Medidas Netas  : {c['med_netas'] or '(vacío)'}")
        print(f"    Medidas Brutas : {c['med_brutas'] or '(vacío)'}")
        print(f"    Revisión       : {c['rev'] or '// (original)'}")
        print(f"    Cantidad       : {c['cantidad'] or 1}")
else:
    print("⚠ NINGÚN componente tiene Posición rellena en M-1234.WKF")
    print()
    print("═══ COMPONENTES SIN POSICIÓN (para que veas qué tienen) ═══")
    for c in without_pos:
        print(f"\n  Body {c['idx']:>2}")
        print(f"    Descripción    : {c['desc'] or '(vacío)'}")
        print(f"    Material       : {c['mat'] or '(vacío)'}")
        print(f"    Tratamiento    : {c['trat'] or '(vacío)'}")
        print(f"    Medidas Netas  : {c['med_netas'] or '(vacío)'}")
        print(f"    Definition raw : {c['raw_definition'] or '(vacío)'}")
