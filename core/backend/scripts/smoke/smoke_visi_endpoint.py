"""
Smoke test endpoint /api/v1/visi/full-import — sin VISI.

Verifica los 5 bug-fixes 2026-05-23 mediante 3 componentes sintéticos en el
troquel `HAIKU_CLONE_TEST`:

  1. revision_code = f"{version-1:02d}" (espejo MDCT) — no hardcode '00'.
  2. coating_id ← lookup master.coatings (recubrimiento normalizado).
  3. supplier_id + supplier_ref ← lookup master.suppliers.
  4. material_id ← lookup master.materials.
  5. surface_finish_spec ← fallback cuando recubrimiento no matchea coatings.

Tras POST, lee de BD las 3 filas y comprueba que TODAS las columnas relevantes
están pobladas correctamente.

Uso:
    F:\\PaverOS\\backend\\.venv\\Scripts\\python.exe smoke_visi_endpoint.py
"""
from __future__ import annotations

import json
import sys
import time
from pathlib import Path

import requests

API = "http://localhost:8012"
DIE_NUMBER = "HAIKU_CLONE_TEST"


def auth_token() -> str:
    r = requests.post(f"{API}/api/v1/auth/dev-login", timeout=15)
    r.raise_for_status()
    return r.json()["access_token"]


def cleanup_test_components(token: str) -> None:
    """Limpia componentes 999x pre-existentes vía sqlcmd (no hay endpoint
    de delete-by-position). El smoke debe ser idempotente."""
    import subprocess
    cleanup_sql = """
    DELETE FROM engineering.part_analysis
    WHERE component_def_id IN (
        SELECT id FROM engineering.die_components
        WHERE die_id = (SELECT id FROM engineering.dies WHERE die_number = 'HAIKU_CLONE_TEST')
        AND position_code IN ('9991','9992','9993')
    );
    DELETE FROM engineering.die_components
    WHERE die_id = (SELECT id FROM engineering.dies WHERE die_number = 'HAIKU_CLONE_TEST')
    AND position_code IN ('9991','9992','9993');
    """
    r = subprocess.run(
        ["sqlcmd", "-S", "localhost", "-d", "PaverBD", "-E", "-Q", cleanup_sql],
        capture_output=True, text=True, timeout=20,
    )
    if r.returncode != 0:
        print(f"[WARN] cleanup sqlcmd rc={r.returncode}: {r.stderr[:200]}")


def build_payload() -> dict:
    """3 componentes que ejercitan todos los lookups + fallbacks."""
    return {
        "die_number": DIE_NUMBER,
        "source_file": "smoke://synthetic",
        "total_bodies": 3,
        "exported_at": "2026-05-23T10:00:00Z",
        "components": [
            # C1: HAPPY PATH — todos los lookups resuelven.
            {
                "position_code": "9991",
                "tipo_componente": "punzon",
                "material": "1.2379",                    # MAT-1.2379 existe
                "dureza_hrc": 62.0,
                "cantidad": 4,
                "tratamiento_termico": "62 HRC",
                "recubrimiento": "TiAlN",                # COAT-LUMENA
                "proveedor": "FIBRO GmbH",               # SUP-FIBRO (substring)
                "medidas_brutas": "X15 x Y90 x Z85",
                "version": 1,                            # → revision_code='00'
                "bbox_x_mm": 11.6, "bbox_y_mm": 84.7, "bbox_z_mm": 80.0,
                "volumen_cm3": 38.4, "area_total_cm2": 120.0,
                "visi_body_name": "Punzon Silueta SMK",
            },
            # C2: FALLBACKS — coating desconocido, supplier desconocido.
            {
                "position_code": "9992",
                "tipo_componente": "matriz",
                "material": "ALGORITMO_X",               # no match → material_id NULL
                "dureza_hrc": 58.0,
                "cantidad": 1,
                "tratamiento_termico": "Nitrurado",
                "recubrimiento": "XYZ-RARO",             # no match → surface_finish_spec
                "proveedor": "ProveedorInexistenteSL",   # no match → supplier_ref only
                "version": 2,                            # → revision_code='01'
                "bbox_x_mm": 200.0, "bbox_y_mm": 150.0, "bbox_z_mm": 30.0,
                "visi_body_name": "Matriz inferior SMK",
            },
            # C3: COATING NORMALIZADO desde texto VBA — "Balinit Triton" → TiAlN
            # (vía visi_to_paverbd_adapter.normalizar_acabado en pipeline real,
            # aquí simulamos el resultado ya normalizado).
            {
                "position_code": "9993",
                "tipo_componente": "expulsor",
                "material": "D2",                        # match "(D2)" en MAT-1.2379
                "dureza_hrc": None,
                "cantidad": 2,
                "recubrimiento": "DLC",                  # COAT-DLC
                "proveedor": "SUP-DANLY",                # match por code
                "version": 1,
                "visi_body_name": "Expulsor SMK",
            },
        ],
    }


def check_bd_state() -> dict:
    """Lee directamente de BD las 3 posiciones y devuelve resultado."""
    import subprocess
    sql = """
    SELECT
        dc.position_code, dc.revision_code, dc.component_category, dc.description,
        dc.quantity,
        CAST(dc.material_id AS NVARCHAR(36)) AS material_id,
        CAST(dc.coating_id AS NVARCHAR(36)) AS coating_id,
        CAST(dc.supplier_id AS NVARCHAR(36)) AS supplier_id,
        dc.supplier_ref, dc.hardness_spec, dc.surface_finish_spec,
        dc.bbox_x_mm, dc.bbox_y_mm, dc.bbox_z_mm,
        dc.volume_mm3, dc.surface_area_mm2,
        dc.visi_body_name,
        m.code AS material_code, c.code AS coating_code, s.code AS supplier_code
    FROM engineering.die_components dc
    LEFT JOIN master.materials m ON m.id = dc.material_id
    LEFT JOIN master.coatings c ON c.id = dc.coating_id
    LEFT JOIN master.suppliers s ON s.id = dc.supplier_id
    WHERE dc.die_id = (SELECT id FROM engineering.dies WHERE die_number = 'HAIKU_CLONE_TEST')
    AND dc.position_code IN ('9991','9992','9993')
    ORDER BY dc.position_code
    """
    r = subprocess.run(
        ["sqlcmd", "-S", "localhost", "-d", "PaverBD", "-E", "-h-1", "-W", "-s", "|", "-Q", sql],
        capture_output=True, text=True, timeout=20,
    )
    return {"rc": r.returncode, "stdout": r.stdout, "stderr": r.stderr}


def assert_eq(label: str, actual, expected) -> bool:
    if actual == expected:
        print(f"  [OK]   {label}")
        return True
    print(f"  [FAIL] {label}: esperado={expected!r} actual={actual!r}")
    return False


def main() -> int:
    print("=" * 60)
    print("Smoke endpoint /full-import — fix bugs 2026-05-23")
    print("=" * 60)

    # 1. Auth
    print("\n[1] Autenticando (dev-login)...")
    token = auth_token()
    print(f"    JWT obtenido ({len(token)} chars)")

    # 2. Cleanup previo (idempotencia)
    print("\n[2] Cleanup componentes 999x pre-existentes...")
    cleanup_test_components(token)

    # 3. POST
    print("\n[3] POST /api/v1/visi/full-import...")
    payload = build_payload()
    t0 = time.time()
    r = requests.post(
        f"{API}/api/v1/visi/full-import",
        headers={"Authorization": f"Bearer {token}"},
        json=payload, timeout=60,
    )
    elapsed = time.time() - t0
    if r.status_code not in (200, 201):
        print(f"[FAIL] HTTP {r.status_code}: {r.text[:500]}")
        return 2
    result = r.json()
    print(f"    HTTP {r.status_code} en {elapsed:.2f}s")
    print(f"    imported={result.get('imported')}, skipped={result.get('skipped')}")

    # 4. Lectura BD
    print("\n[4] Verificando estado BD...")
    state = check_bd_state()
    if state["rc"] != 0:
        print(f"[FAIL] sqlcmd error: {state['stderr']}")
        return 3
    print(state["stdout"])

    # Parsear filas
    rows = []
    for line in state["stdout"].splitlines():
        if "|" not in line or "filas afectadas" in line:
            continue
        cols = line.split("|")
        rows.append(cols)

    if len(rows) != 3:
        print(f"[FAIL] esperaba 3 filas, encontradas {len(rows)}")
        return 4

    # Mapear por position_code
    by_pos = {r[0]: r for r in rows}
    # Columnas: 0=position, 1=revision, 2=category, 3=description, 4=quantity,
    # 5=material_id, 6=coating_id, 7=supplier_id, 8=supplier_ref, 9=hardness, 10=surf_finish,
    # 11=bbox_x, 12=bbox_y, 13=bbox_z, 14=volume_mm3, 15=surface_area_mm2, 16=visi_body_name,
    # 17=material_code, 18=coating_code, 19=supplier_code

    print("\n[5] Asserts...")
    ok = True

    # C1 happy path
    c1 = by_pos.get("9991")
    if c1:
        ok &= assert_eq("9991 revision_code='00'", c1[1], "00")
        ok &= assert_eq("9991 component_category", c1[2], "punch")
        ok &= assert_eq("9991 quantity=4", c1[4], "4")
        ok &= assert_eq("9991 material_code=MAT-1.2379", c1[17], "MAT-1.2379")
        ok &= assert_eq("9991 coating_code=COAT-LUMENA", c1[18], "COAT-LUMENA")
        ok &= assert_eq("9991 supplier_code=SUP-FIBRO", c1[19], "SUP-FIBRO")
        ok &= assert_eq("9991 supplier_ref='FIBRO GmbH'", c1[8], "FIBRO GmbH")
        ok &= assert_eq("9991 hardness_spec='62 HRC'", c1[9], "62 HRC")
    else:
        print("[FAIL] 9991 no encontrado en BD")
        ok = False

    # C2 fallbacks
    c2 = by_pos.get("9992")
    if c2:
        ok &= assert_eq("9992 revision_code='01' (version=2)", c2[1], "01")
        ok &= assert_eq("9992 component_category=die", c2[2], "die")
        ok &= assert_eq("9992 material_id NULL", c2[5], "NULL")
        ok &= assert_eq("9992 coating_id NULL", c2[6], "NULL")
        ok &= assert_eq("9992 supplier_id NULL", c2[7], "NULL")
        ok &= assert_eq("9992 supplier_ref='ProveedorInexistenteSL'", c2[8], "ProveedorInexistenteSL")
        ok &= assert_eq("9992 surface_finish_spec='XYZ-RARO'", c2[10], "XYZ-RARO")
    else:
        print("[FAIL] 9992 no encontrado en BD")
        ok = False

    # C3 substring matches
    c3 = by_pos.get("9993")
    if c3:
        ok &= assert_eq("9993 revision_code='00'", c3[1], "00")
        ok &= assert_eq("9993 component_category=ejector", c3[2], "ejector")
        ok &= assert_eq("9993 quantity=2", c3[4], "2")
        ok &= assert_eq("9993 coating_code=COAT-DLC", c3[18], "COAT-DLC")
        ok &= assert_eq("9993 supplier_code=SUP-DANLY", c3[19], "SUP-DANLY")
        # 'D2' encuentra MAT-D2 (existe literal en master.materials).
        # Nota: BD tiene duplicación MAT-D2 + MAT-1.2379 para mismo acero
        # (TODO ADR-019 BD perfecta: deduplicar materials maestros).
        ok &= assert_eq("9993 material_code=MAT-D2 (literal)", c3[17], "MAT-D2")
    else:
        print("[FAIL] 9993 no encontrado en BD")
        ok = False

    print("\n" + "=" * 60)
    print(f"{'✅ TODO PASA' if ok else '❌ HAY FAILS'}")
    print("=" * 60)

    # Cleanup tras smoke (mantener BD limpia)
    print("\n[6] Cleanup post-smoke...")
    cleanup_test_components(token)
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
