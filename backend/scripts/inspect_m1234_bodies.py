"""Inspeccionar los 6 bodies de M-1234 con TODOS sus campos."""
import sys, io
sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding="utf-8", errors="replace")
sys.path.insert(0, r"F:\PaverOS\backend\scripts")
import visi_full_extract as ext

visi, asm = ext.open_or_reuse(r"F:\Troquel\M-1234.WKF")
_, bodies = visi.GetVisibleEntities()

print(f"{'#':>3} {'Pos':<6} {'Desc':<14} {'Mat':<9} {'Trat':<14} {'Acabado':<10} {'Medidas':<14} {'Qty':>4}")
print("-" * 90)
total_fields = set()
for i in range(1, len(bodies) + 1):
    try:
        b = bodies.Item(i)
        if b is None:
            continue
        comp = ext.extract_component(b, asm, i)
        rf = comp.get("_raw_fields") or {}
        total_fields.update(rf.keys())
        pos = (rf.get("Posición") or "(vacio)")[:5]
        desc = (rf.get("Descripción") or "")[:13]
        mat = (rf.get("Material") or "")[:8]
        trat = (rf.get("Tratamiento") or "")[:13]
        acab = (rf.get("Acabado") or "(vacio)")[:9]
        med = (rf.get("Medidas Netas") or "")[:13]
        qty = comp.get("cantidad") or 1
        print(f"{i:>3} {pos:<6} {desc:<14} {mat:<9} {trat:<14} {acab:<10} {med:<14} {qty:>4}")
    except Exception as e:
        print(f"{i:>3} ERROR {e}")

print("\nCampos UNICOS detectados en VISI para M-1234:")
for f in sorted(total_fields):
    print(f"  - {f!r}")
