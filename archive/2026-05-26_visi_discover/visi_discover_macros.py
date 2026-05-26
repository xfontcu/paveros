"""Discovery 3: métodos de ejecución de comandos VISI (Run/Execute/Command/Iso/Zoom)."""
import sys
import io
sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding="utf-8", errors="replace")

import win32com.client
from win32com.client import gencache

visi = gencache.EnsureDispatch("VISICAD.VISIApplication")

print("=== 1. TODOS los métodos de visi (sin filtro) ===")
all_methods = sorted([a for a in dir(visi) if not a.startswith("_") and not a.endswith("_")])
print(f"Total métodos: {len(all_methods)}")
for m in all_methods:
    print(f"  {m}")

print("\n=== 2. Atributos tipo objeto (sub-interfaces) ===")
for m in all_methods:
    try:
        v = getattr(visi, m)
        if v is not None and not callable(v) and "VISI" in str(type(v)):
            print(f"  visi.{m} = {type(v).__name__}")
    except Exception:
        pass

print("\n=== 3. Probar comandos por nombre típicos CAD ===")
for cmd in ["Iso", "Isometric", "ZoomFit", "ZoomAll", "ZoomExtents", "ViewIso",
            "SetIsometric", "ViewIsometric", "FitView", "ViewFit"]:
    fn = getattr(visi, cmd, None)
    if fn is not None:
        print(f"  visi.{cmd} EXISTS: {type(fn).__name__}")

print("\n=== 4. Probar Execute / RunCommand / RunMacro ===")
for cmd in ["Execute", "Run", "RunCommand", "RunMacro", "ExecuteCommand", "Command"]:
    fn = getattr(visi, cmd, None)
    if fn is not None:
        print(f"  visi.{cmd} EXISTS: {type(fn).__name__}")
