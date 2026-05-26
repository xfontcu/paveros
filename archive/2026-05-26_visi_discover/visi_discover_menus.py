"""Discovery 4: GetMenuOptionID / ExecMenu para Iso View + Zoom Fit."""
import sys
import io
sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding="utf-8", errors="replace")

import win32com.client
from win32com.client import gencache

visi = gencache.EnsureDispatch("VISICAD.VISIApplication")

print("=== GetMenuOptionID con nombres típicos ===")
candidates = [
    # ES
    "Vista Isométrica", "Vista Isometrica", "Vista isométrica",
    "Isométrica", "Isometrica",
    "Zoom todo", "Zoom Todo", "Encuadrar",
    "Encajar", "Ajustar Vista", "Zoom Total",
    "Vista Iso", "Iso",
    # EN
    "Isometric View", "Isometric", "Iso View",
    "Zoom All", "Zoom Fit", "Zoom Extents", "Fit View", "Fit",
    "Zoom Window",
    # IDs simples para probar
]
for c in candidates:
    try:
        r = visi.GetMenuOptionID(c)
        if r is not None and r != -1:
            print(f"  '{c}' -> ID = {r}")
    except Exception as e:
        pass

print("\n=== GetExtensionMenuOptionID con nombres ===")
for c in candidates:
    try:
        r = visi.GetExtensionMenuOptionID(c)
        if r is not None and r != -1:
            print(f"  '{c}' -> ID = {r}")
    except Exception as e:
        pass

print("\n=== ExecMenu con IDs típicos (1..50, 100..150, 200..250) ===")
# Bucle prudente: solo log si retorna algo distinto de error
for i in list(range(1, 60)) + list(range(100, 160)) + list(range(200, 260)) + list(range(300, 400, 10)):
    try:
        r = visi.ExecMenu(i)
        # ExecMenu seguramente devuelve int (0 OK, distinto fail)
        # No mostramos todos, solo los que devuelven algo no-cero
        if r and r != 0:
            print(f"  ExecMenu({i}) = {r}")
    except Exception as e:
        pass  # silencioso

print("\n=== ViewDirection típicas isométricas ===")
# IVISIVector probable: (X,Y,Z). Iso típico (1,1,1)/sqrt(3)
try:
    vd = visi.ViewDirection
    print(f"  current: X={vd.X if hasattr(vd,'X') else '?'} Y={vd.Y if hasattr(vd,'Y') else '?'} Z={vd.Z if hasattr(vd,'Z') else '?'}")
    print(f"  attrs: {[a for a in dir(vd) if not a.startswith('_')][:15]}")
except Exception as e:
    print(f"  ERR: {e}")
