"""Prueba GetQuantityBySolidEntity + GetValueBySolidEntity2 con muchas variantes de Acabado."""
import sys
from win32com.client import gencache


def main():
    visi = gencache.EnsureDispatch("VISICAD.VISIApplication")
    visi.InitVeroIDData()
    asm = gencache.EnsureDispatch("VISICAD.VISIAssemblyManager")
    keys, bodies = visi.GetVisibleEntities()
    total = len(bodies)
    print(f"Bodies: {total}", flush=True)

    # Primeros 5 bodies con Cantidad
    print("\n=== TEST 1: GetQuantityBySolidEntity primeros 10 bodies ===", flush=True)
    for i in range(1, 11):
        b = bodies.Item(i)
        if b is None:
            continue
        body_id = b.GetExistingBodyID()
        try:
            qty = asm.GetQuantityBySolidEntity(body_id)
            print(f"  body[{i}] body_id={body_id} -> Quantity={qty}", flush=True)
        except Exception as e:
            print(f"  body[{i}] FAIL: {str(e)[:80]}", flush=True)

    # Probar FindField con muchas variantes Acabado
    print("\n=== TEST 2: FindField buscando 'Acabado' (índice >= 0 = existe) ===", flush=True)
    variantes_acabado = [
        "Acabado", "ACABADO", "Acabado superficial", "Acabado Superficial",
        "Surface", "Surface Finish", "Finish", "Surface_Finish",
        "Rugosidad", "Roughness", "Ra", "Surface Roughness",
        "Acabados", "Texture",
    ]
    encontrados_acabado = []
    for nombre in variantes_acabado:
        try:
            idx = asm.FindField(nombre)
            status = "FOUND" if idx >= 0 else "no"
            if idx >= 0:
                encontrados_acabado.append((nombre, idx))
            print(f"  {nombre!r:30} -> idx={idx} ({status})", flush=True)
        except Exception as e:
            print(f"  {nombre!r:30} FAIL: {str(e)[:60]}", flush=True)

    # Probar GetValueBySolidEntity2 con los encontrados
    print("\n=== TEST 3: GetValueBySolidEntity2 (FindFields que funcionaron) ===", flush=True)
    if encontrados_acabado:
        for nombre, _ in encontrados_acabado:
            print(f"\n  --- {nombre!r} ---", flush=True)
            for i in [1, 2, 3, 4, 5, 50, 100, 500]:
                b = bodies.Item(i)
                if b is None: continue
                body_id = b.GetExistingBodyID()
                try:
                    val = asm.GetValueBySolidEntity2(body_id, nombre)
                    if val and str(val).strip() not in ('', '0', '-1'):
                        print(f"    body[{i}] body_id={body_id} -> {val!r}", flush=True)
                except Exception as e:
                    pass
    else:
        print("  No se encontró FindField match. Probando Quantity en muestra mayor:", flush=True)

    # Cantidad estadísticas
    print("\n=== TEST 4: Quantity stats todos los bodies ===", flush=True)
    qty_stats: dict[int, int] = {}
    qty_nonzero = 0
    for i in range(1, total + 1):
        b = bodies.Item(i)
        if b is None: continue
        body_id = b.GetExistingBodyID()
        if not body_id: continue
        try:
            qty = asm.GetQuantityBySolidEntity(body_id)
            if qty and qty != 0:
                qty_nonzero += 1
                qty_stats[qty] = qty_stats.get(qty, 0) + 1
        except Exception:
            continue
    print(f"  Bodies con Quantity > 0: {qty_nonzero}/{total}", flush=True)
    print(f"  Distribucion quantity:", flush=True)
    for q in sorted(qty_stats.keys(), reverse=True)[:20]:
        print(f"    qty={q}: {qty_stats[q]} bodies", flush=True)


if __name__ == "__main__":
    main()
