"""Discovery 2: asm methods + GetFields con param + ViewDirection setter."""
import sys
import io
sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding="utf-8", errors="replace")

import win32com.client
from win32com.client import gencache

visi = gencache.EnsureDispatch("VISICAD.VISIApplication")
asm = gencache.EnsureDispatch("VISICAD.VISIAssemblyManager")

print("=== 1. TODOS los métodos de asm (AssemblyManager) ===")
all_asm = sorted([a for a in dir(asm) if not a.startswith("_")])
for m in all_asm:
    print(f"  {m}")

print("\n=== 2. asm.GetFields(0)... probar parámetros ===")
# Probar diferentes parámetros, GetFields necesita algo
import pythoncom
for arg in [0, 1, 2, "Recanvis", -1, "Default"]:
    try:
        r = asm.GetFields(arg)
        if isinstance(r, tuple):
            print(f"  GetFields({arg!r}): tuple len={len(r)}")
            for idx, item in enumerate(r):
                try:
                    cnt = item.Count
                    sample = []
                    for i in range(1, min(cnt + 1, 6)):
                        try:
                            sample.append(str(item.Item(i)))
                        except Exception:
                            pass
                    print(f"    [{idx}] count={cnt} sample={sample}")
                except Exception:
                    print(f"    [{idx}] = {item!r}")
        else:
            print(f"  GetFields({arg!r}) = {r!r}")
    except Exception as e:
        print(f"  GetFields({arg!r}) ERROR: {str(e)[:200]}")

print("\n=== 3. ViewDirection (getter + setter) ===")
try:
    vd = visi.ViewDirection
    print(f"  ViewDirection getter = {vd!r}")
except Exception as e:
    print(f"  ViewDirection getter ERR: {e}")

# Probar setter como propiedad y como método
for view_code in [1, 2, 3, 4, 5, 6, 7, 8]:  # típicos: TOP/FRONT/RIGHT/ISOMETRIC
    try:
        visi.ViewDirection = view_code
        print(f"  ViewDirection = {view_code} OK")
    except Exception as e:
        try:
            r = visi.ViewDirection(view_code)
            print(f"  ViewDirection({view_code}) call OK: {r}")
        except Exception as e2:
            pass

print("\n=== 4. asm.LoadAssemblyTreeFromXMLFile docstring ===")
for method_name in ["LoadAssemblyTreeFromXMLFile", "LoadDatabaseFromXMLFile",
                    "SaveCurrentAssemblyTreeToXMLFile", "SaveDatabaseToXMLFile"]:
    try:
        m = getattr(asm, method_name)
        print(f"  {method_name}: {m.__doc__ or '(no doc)'}")
    except Exception as e:
        print(f"  {method_name}: ERR {e}")
