"""Discovery completo VISI COM: template fields, view, zoom, isométrica."""
import sys
import io

# Force UTF-8 stdout (Windows cp1252 rompe con cajas Unicode)
sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding="utf-8", errors="replace")

import win32com.client
from win32com.client import gencache

visi = gencache.EnsureDispatch("VISICAD.VISIApplication")
asm = gencache.EnsureDispatch("VISICAD.VISIAssemblyManager")

print("=== 1. asm.GetFields() — fields del template activo ===")
try:
    result = asm.GetFields()
    print(f"  type={type(result).__name__}")
    if isinstance(result, tuple):
        print(f"  tuple len={len(result)}, items={[type(x).__name__ for x in result]}")
        # tipico: (status, names_coll, ...)
        for idx in range(len(result)):
            item = result[idx]
            try:
                cnt = item.Count
                print(f"  result[{idx}] count={cnt}")
                if cnt and cnt < 100:
                    for i in range(1, cnt + 1):
                        try:
                            print(f"    [{i}] {item.Item(i)}")
                        except Exception as e:
                            print(f"    [{i}] ERR {e}")
            except Exception:
                print(f"  result[{idx}] = {item!r}")
except Exception as e:
    print(f"  GetFields() ERROR: {e}")

print("\n=== 2. FindField casos plantilla Recanvis ===")
for fn in ["Material", "Cantidad", "Acabado", "Tratamiento", "Medidas Brutas", "Posicion", "Posición"]:
    try:
        r = asm.FindField(fn)
        print(f"  FindField('{fn}'): {r!r}")
    except Exception as e:
        print(f"  FindField('{fn}'): ERR {e}")

print("\n=== 3. visi sub-objetos ===")
for attr in ["ActiveWorkspace", "Workspace", "ActiveDocument", "MainView", "ActiveView",
             "View", "Camera", "Display", "GUI", "Visi3D", "MainWindow"]:
    try:
        v = getattr(visi, attr, None)
        if v is not None:
            print(f"  visi.{attr} = {type(v).__name__}")
    except Exception as e:
        print(f"  visi.{attr}: ERR {e}")

print("\n=== 4. visi methods (image/save/zoom/isomet/view/fit/extent/render) ===")
methods = sorted([a for a in dir(visi) if any(p in a.lower() for p in
    ["image","save","zoom","isomet","view","fit","extent","render","camera","rotate","orient"])])
for m in methods:
    print(f"  {m}")
