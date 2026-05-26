"""VISI extractor seguro — itera GetBodyFromID con rango limitado.

NO toca backend (no mata procesos python externos).
NO depende de SafeArrays raros.
Limita pruebas a 100 IDs primero para validar approach.
"""
import sys
import json
import time
import win32com.client


def safe_attr(obj, name, default=None):
    try:
        return getattr(obj, name)
    except Exception:
        return default


def main():
    print("[INFO] Conectando VISI activo...", flush=True)
    # Reusar instancia si existe
    try:
        visi = win32com.client.GetActiveObject("VISICAD.VISIApplication")
        print("[OK] Reusando instancia VISI activa", flush=True)
    except Exception:
        print("[INFO] No hay VISI activo, arranco nueva instancia...", flush=True)
        visi = win32com.client.Dispatch("VISICAD.VISIApplication")
        print("[OK] VISI arrancada", flush=True)

    wkf = visi.GetWkfFile()
    print(f"[INFO] WKF actual: {wkf}", flush=True)

    target = "F:\\Troquel\\M-2395.wkf"
    if not wkf or "M-2395" not in str(wkf):
        print(f"[INFO] Cargando {target}...", flush=True)
        visi.OpenFile(target, 0)
        time.sleep(3)
        wkf = visi.GetWkfFile()
        print(f"[OK] Cargado: {wkf}", flush=True)

    # Descubrir rango IDs: probar 1, 10, 100, 1000, 10000
    print("\n[INFO] Sondeo rango IDs:", flush=True)
    found_ids = []
    for probe_id in [1, 10, 50, 100, 500, 1000, 5000, 8000, 8143, 10000]:
        try:
            body = visi.GetBodyFromID(probe_id)
            if body is not None:
                found_ids.append(probe_id)
                print(f"  ID {probe_id}: BODY OK ({type(body).__name__})", flush=True)
            else:
                print(f"  ID {probe_id}: None", flush=True)
        except Exception as e:
            print(f"  ID {probe_id}: ERR {str(e)[:80]}", flush=True)

    if not found_ids:
        print("\n[FAIL] Ningún ID válido encontrado en muestreo", flush=True)
        return 1

    # Inspeccionar el primer body válido
    first_id = found_ids[0]
    print(f"\n[INFO] Inspeccionando body ID={first_id}:", flush=True)
    body = visi.GetBodyFromID(first_id)
    # Listar 30 props
    props_listed = 0
    for name in sorted(set(dir(body))):
        if name.startswith("_"):
            continue
        try:
            v = getattr(body, name)
            if callable(v):
                continue
            s = repr(v)
            if len(s) > 100:
                s = s[:100] + "..."
            print(f"  .{name} = {s}", flush=True)
            props_listed += 1
            if props_listed >= 30:
                break
        except Exception:
            continue

    # Lista de métodos del body
    print(f"\n[INFO] Métodos body (primeros 40):", flush=True)
    method_count = 0
    for name in sorted(set(dir(body))):
        if name.startswith("_"):
            continue
        try:
            v = getattr(body, name)
            if callable(v):
                print(f"  .{name}()", flush=True)
                method_count += 1
                if method_count >= 40:
                    break
        except Exception:
            continue

    return 0


if __name__ == "__main__":
    sys.exit(main())
