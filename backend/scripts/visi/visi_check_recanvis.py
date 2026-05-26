"""Check encoding + estado template activo VISI."""
import sys, io
sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding="utf-8", errors="replace")
import win32com.client
from win32com.client import gencache
asm = gencache.EnsureDispatch("VISICAD.VISIAssemblyManager")
visi = gencache.EnsureDispatch("VISICAD.VISIApplication")

print("=== 1. FindField — variantes encoding ===")
variants = [
    "Posicion", "Posición", "POSICION", "POSICIÓN",
    "Material", "MATERIAL",
    "Cantidad", "CANTIDAD",
    "Acabado",
    "Util Nº", "UtilN", "Util N", "Util No",
    "Proveedor", "PROVEEDOR",
    "Cliente", "Artículo", "Articulo",
    "Description", "Definition", "Source",  # los que sí existían antes
]
for v in variants:
    try:
        r = asm.FindField(v)
        mark = "OK" if r >= 0 else ""
        print(f"  FindField({v!r:35}) -> {r:>4} {mark}")
    except Exception as e:
        print(f"  FindField({v!r:35}) ERR {str(e)[:80]}")

print("\n=== 2. ViewDirection setter prueba isométrica ===")
try:
    vd = visi.ViewDirection
    print(f"  current: {vd!r}")
    print(f"  X={getattr(vd,'X','?')} Y={getattr(vd,'Y','?')} Z={getattr(vd,'Z','?')}")
    # Set isométrica via X/Y/Z setters
    try:
        vd.X = -1.0
        vd.Y = -1.0
        vd.Z = 1.0
        print(f"  AFTER set X=-1 Y=-1 Z=1: X={vd.X} Y={vd.Y} Z={vd.Z}")
        # Forzar reasignación al objeto
        visi.ViewDirection = vd
        print(f"  visi.ViewDirection = vd OK")
        visi.RebuildGraphics()
        print(f"  RebuildGraphics OK")
    except Exception as e:
        print(f"  set X/Y/Z err: {e}")
except Exception as e:
    print(f"  ViewDirection ERR: {e}")

print("\n=== 3. GetMenuOptionID (pasivo, no ejecuta) ===")
for n in ["Isometric", "ViewIsometric", "Iso", "Zoom Fit", "ZoomFit",
         "Zoom All", "Encajar", "Vista Iso", "View Iso"]:
    try:
        rid = visi.GetMenuOptionID(n)
        if rid is not None and rid > 0:
            print(f"  GetMenuOptionID({n!r:20}) -> ID {rid}")
    except Exception as e:
        pass
