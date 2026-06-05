"""
install_macro_com.py — Instalar Paver_Visi_Hotkey.bas en VISI activo via COM.

Requiere VISI corriendo + acceso COM al VBE project.
Si AccessVBOM no permitido por security setting, fallback: imprimir
instrucciones para Director.

Uso:
    python F:/PaverOS/GrupoPaver/core/tooling/visi/install_macro_com.py
"""

import sys
from pathlib import Path

import pythoncom  # type: ignore
import win32com.client
from win32com.client import gencache

BAS_PATH = Path(r"F:\PaverOS\GrupoPaver\core\tooling\visi\Paver_Visi_Hotkey.bas")


def main() -> int:
    if not BAS_PATH.is_file():
        print(f"FATAL: no existe {BAS_PATH}")
        return 1

    try:
        visi = gencache.EnsureDispatch("VISICAD.VISIApplication")
        print("VISI COM conectado OK")
    except Exception as e:
        print(f"VISI COM fallo: {e}")
        return 1

    # Estrategia A: visi.Application.VBE.VBProjects (estándar Office)
    print("\n--- Estrategia A: visi.VBE.VBProjects ---")
    try:
        vbe = visi.VBE
        print(f"VBE OK: {vbe}")
        projects = vbe.VBProjects
        print(f"VBProjects count: {projects.Count}")
        for i in range(1, projects.Count + 1):
            p = projects.Item(i)
            print(f"  Project[{i}]: Name={p.Name} FileName={p.FileName}")
        if projects.Count > 0:
            target = projects.Item(1)
            print(f"\nImportando {BAS_PATH} a project {target.Name}...")
            imp = target.VBComponents.Import(str(BAS_PATH))
            print(f"OK Imported component: {imp.Name}")
            return 0
    except AttributeError as e:
        print(f"VBE no disponible vía esta API: {e}")
    except Exception as e:
        print(f"Estrategia A error: {type(e).__name__}: {e}")

    # Estrategia B: visi.Application.VBE
    print("\n--- Estrategia B: visi.Application.VBE ---")
    try:
        app = visi.Application
        vbe = app.VBE
        print(f"App.VBE OK: {vbe}")
    except Exception as e:
        print(f"Estrategia B error: {type(e).__name__}: {e}")

    # Estrategia C: instanciar VISIScript.Application
    print("\n--- Estrategia C: VISIScript.Application ---")
    try:
        scr = win32com.client.Dispatch("VISIScript.Application")
        print(f"VISIScript OK: {scr}")
    except Exception as e:
        print(f"VISIScript no disponible: {e}")

    print("\n*** NO se pudo importar la macro automáticamente vía COM. ***")
    print("Fallback: Director debe hacer manualmente:")
    print("  1. VISI -> Alt+F11 (VBA Editor)")
    print(f"  2. File -> Import File -> {BAS_PATH}")
    print("  3. Tools -> Customize -> Keyboard -> asignar Ctrl+Shift+P")
    return 2


if __name__ == "__main__":
    sys.exit(main())
