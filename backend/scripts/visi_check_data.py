"""Verifica: ¿datos vacíos en VISI o todos los bodies sin Posición?
Y explora atributos IVISIVector para isométrica."""
import sys, io, json
sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding="utf-8", errors="replace")
import win32com.client
from win32com.client import gencache

visi = gencache.EnsureDispatch("VISICAD.VISIApplication")
asm = gencache.EnsureDispatch("VISICAD.VISIAssemblyManager")

print("=== 1. IVISIVector atributos reales ===")
vd = visi.ViewDirection
attrs = [a for a in dir(vd) if not a.startswith("_")]
print(f"  {attrs}")
# Probar cada uno como propiedad
for a in attrs:
    try:
        v = getattr(vd, a)
        if not callable(v):
            print(f"  vd.{a} = {v!r}")
    except Exception:
        pass

print("\n=== 2. Sampling 200 bodies — Posición no vacía? ===")
keys, bodies = visi.GetVisibleEntities()
total = len(bodies)
print(f"  total bodies: {total}")
pos_filled = 0
material_filled = 0
cantidad_filled = 0
acabado_filled = 0
treat_filled = 0
sample_pos_values = []
for i in range(1, min(total + 1, 201)):
    try:
        b = bodies.Item(i)
        bid = b.GetExistingBodyID()
    except Exception:
        continue
    r = asm.GetFieldsByEntityID(bid)
    if not isinstance(r, tuple) or len(r) < 3:
        continue
    names = r[1]; values = r[2]
    try:
        cnt = names.Count
    except Exception:
        continue
    field_dict = {}
    for j in range(1, cnt + 1):
        try:
            n = str(names.Item(j))
            v = str(values.Item(j)) if values.Item(j) is not None else ""
            field_dict[n] = v.strip()
        except Exception:
            pass
    pos = field_dict.get("Posición", "") or field_dict.get("Posicion", "")
    if pos:
        pos_filled += 1
        if len(sample_pos_values) < 10:
            sample_pos_values.append((i, pos))
    if field_dict.get("Material"): material_filled += 1
    if field_dict.get("Cantidad"): cantidad_filled += 1
    if field_dict.get("Acabado"): acabado_filled += 1
    if field_dict.get("Tratamiento"): treat_filled += 1

print(f"  Posición no vacía: {pos_filled}/200")
print(f"  Material:          {material_filled}/200")
print(f"  Cantidad:          {cantidad_filled}/200")
print(f"  Acabado:           {acabado_filled}/200")
print(f"  Tratamiento:       {treat_filled}/200")
if sample_pos_values:
    print("\n  Sample valores posición no vacía:")
    for i, p in sample_pos_values:
        print(f"    body {i}: '{p}'")

print("\n=== 3. Sample 5 bodies — fields que SÍ tienen valor (todos) ===")
for i in [1, 100, 500, 1500, 2500]:
    if i > total:
        break
    try:
        b = bodies.Item(i)
        bid = b.GetExistingBodyID()
        r = asm.GetFieldsByEntityID(bid)
        names = r[1]; values = r[2]
        cnt = names.Count
        non_empty = []
        for j in range(1, cnt + 1):
            n = str(names.Item(j))
            v = str(values.Item(j)) if values.Item(j) is not None else ""
            if v.strip():
                non_empty.append(f"{n}={v.strip()[:30]}")
        print(f"  body {i} ({len(non_empty)}/{cnt} con valor): {non_empty[:6]}")
    except Exception as e:
        print(f"  body {i}: ERR {e}")
