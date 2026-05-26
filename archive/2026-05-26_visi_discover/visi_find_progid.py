"""
Encontrar ProgID o moniker de VISI corriendo via Running Object Table (ROT)
y registry. VISI puede registrar en HKCU o solo en ROT.
"""
import sys
import pythoncom
import win32com.client


def from_rot():
    """Iterar Running Object Table para ver todos los COM objects activos."""
    print("=== Running Object Table ===")
    try:
        rot = pythoncom.GetRunningObjectTable()
        ctx = pythoncom.CreateBindCtx(0)
        monikers = rot.EnumRunning()
        count = 0
        candidates = []
        for moniker in monikers:
            try:
                name = moniker.GetDisplayName(ctx, None)
                count += 1
                # Filter VISI / Hexagon / CAD
                if any(k in name.lower() for k in ("visi", "hexagon", "cad", "trotec")):
                    candidates.append(name)
                    print(f"  [CANDIDATO] {name}")
                else:
                    # Mostrar todos para diagnostico (limitado)
                    if count <= 20:
                        print(f"  {name}")
            except Exception as e:
                pass
        print(f"\nTotal ROT entries: {count}")
        print(f"Candidatos VISI: {len(candidates)}")
        return candidates
    except Exception as e:
        print(f"  ROT ERR: {e}", file=sys.stderr)
        return []


def from_registry_hkcu():
    """Listar HKCU\\Software\\Classes para ProgIDs VISI."""
    import winreg
    print("\n=== HKCU\\Software\\Classes (ProgIDs con 'visi' o 'hexagon') ===")
    found = []
    try:
        key = winreg.OpenKey(winreg.HKEY_CURRENT_USER, r"Software\Classes")
        i = 0
        while True:
            try:
                name = winreg.EnumKey(key, i)
                if any(k in name.lower() for k in ("visi", "hexagon")):
                    found.append(name)
                    print(f"  {name}")
                i += 1
            except OSError:
                break
        winreg.CloseKey(key)
    except Exception as e:
        print(f"  ERR: {e}", file=sys.stderr)

    print("\n=== HKLM\\SOFTWARE\\Classes (ProgIDs con 'visi') ===")
    try:
        key = winreg.OpenKey(winreg.HKEY_LOCAL_MACHINE, r"SOFTWARE\Classes")
        i = 0
        while True:
            try:
                name = winreg.EnumKey(key, i)
                if "visi" in name.lower() or "hexagon" in name.lower():
                    found.append(name)
                    print(f"  {name}")
                i += 1
                if i > 5000:
                    break
            except OSError:
                break
        winreg.CloseKey(key)
    except Exception as e:
        print(f"  ERR: {e}", file=sys.stderr)
    return found


def try_connect(name):
    """Intentar conectar a candidato por display name (file moniker)."""
    try:
        rot = pythoncom.GetRunningObjectTable()
        ctx = pythoncom.CreateBindCtx(0)
        monikers = rot.EnumRunning()
        for m in monikers:
            try:
                n = m.GetDisplayName(ctx, None)
                if name in n:
                    obj = rot.GetObject(m)
                    disp = win32com.client.Dispatch(obj.QueryInterface(pythoncom.IID_IDispatch))
                    print(f"\n[OK] Conectado a '{n}'")
                    print(f"  Type: {type(disp).__name__}")
                    # Listar primeros 30 props
                    cnt = 0
                    for prop in dir(disp):
                        if prop.startswith("_"):
                            continue
                        try:
                            v = getattr(disp, prop)
                            if callable(v):
                                continue
                            print(f"  .{prop} = {repr(v)[:100]}")
                            cnt += 1
                            if cnt >= 30:
                                break
                        except Exception:
                            pass
                    return True
            except Exception:
                pass
    except Exception as e:
        print(f"  connect ERR: {e}", file=sys.stderr)
    return False


def main():
    candidates_rot = from_rot()
    candidates_reg = from_registry_hkcu()

    for c in candidates_rot:
        # Probar conectar por file moniker (path) o por nombre
        if try_connect(c):
            return 0
    return 1


if __name__ == "__main__":
    sys.exit(main())
