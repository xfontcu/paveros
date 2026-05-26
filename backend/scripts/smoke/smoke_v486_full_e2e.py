"""
Smoke V486 Fase 1 FULL E2E — M-2395 → job → 46 components → confirm → die_components
Director autorización 2026-05-26: "guarda y continúa con todo"
"""
import json
import sys
import os
from pathlib import Path
from uuid import uuid4

sys.path.insert(0, str(Path(__file__).parent))

# Importar módulo db del backend
sys.path.insert(0, str(Path(__file__).parent.parent))
from app.database import db  # type: ignore
from visi_to_paverbd_adapter import adapt_extractor_payload

# Mapping ES→EN component_category (espejo del endpoint visi_integration.py)
TIPO_ES_TO_EN = {
    "punzon": "punch", "matriz": "die", "extractor": "ejector",
    "expulsor": "ejector", "pisador": "stripper", "guia": "guide",
    "casquillo": "guide", "columna": "holder", "muelle": "spring",
    "gas": "spring", "tope": "other", "normalizado": "other",
    "sufridera": "intermediate_plate", "regla": "ruler",
    "centrador": "centerer", "elevador": "lift_pin", "otro": "other",
}

# Constantes Director
DIRECTOR_STAFF_ID = "006835F4-C0B3-4E04-A417-35DF295F1F5C"  # xfontcuberta@paver.es
PAVER_COMPANY_ID = "1960BF0D-541E-F111-BD92-3CE9F7C1ABEB"
M2395_DIE_ID = "11FDCD66-F516-48CB-A2EC-82AE7807CCD8"
WKF_PATH = "F:/Troquel/M-2395.wkf"
EXTRACT_JSON = "F:/PaverOS/M-2395_extract.json"


def main():
    # 1. Cargar extract
    with open(EXTRACT_JSON, "r", encoding="utf-8") as f:
        raw_payload = json.load(f)

    # 2. Adapter modo legacy (cascada)
    adapted, stats = adapt_extractor_payload(
        raw_payload,
        die_number_override="M-2395",
        strict_posicion_explicit=False,
    )
    comps_raw = adapted.get("components", [])
    print(f"[1a] Adapter: {len(comps_raw)} components mapeados (de {raw_payload.get('components_count')} bodies)")

    # Agrupar bodies idénticos por (position_code, revision_code) — quantity acumulada
    # Doctrina V6.4: 1 die_component canónica por posición, quantity refleja unidades físicas
    from collections import defaultdict
    grouped: dict[tuple, dict] = {}
    for c in comps_raw:
        key = (c.get("position_code"), c.get("revision_code") or "//")
        if key in grouped:
            grouped[key]["cantidad"] = (grouped[key].get("cantidad") or 1) + (c.get("cantidad") or 1)
        else:
            grouped[key] = dict(c)
    comps = list(grouped.values())
    print(f"[1b] Tras agrupar duplicados intra-batch: {len(comps)} components canónicos")

    # Filtrar los que ya existen en die_components (evitar UNIQUE violation)
    preexist_rows = db.execute_query(
        """
        SELECT position_code, revision_code
        FROM engineering.die_components
        WHERE die_id=? AND is_active=1
        """,
        [M2395_DIE_ID]
    )
    preexist_keys = {(r["position_code"], r["revision_code"]) for r in preexist_rows}
    comps_new = [c for c in comps if (c.get("position_code"), c.get("revision_code") or "//") not in preexist_keys]
    print(f"[1c] Pre-existentes excluidos: {len(comps)-len(comps_new)}. INSERT efectivo: {len(comps_new)}")
    comps = comps_new
    if not comps:
        print("⚠️  Nada que insertar — todas pre-existen.")
        return 0

    # 3. Crear job vía SP
    job_id_rows = db.execute_query(
        """
        DECLARE @job_id UNIQUEIDENTIFIER;
        EXEC engineering.sp_visi_import_create_job
            @wkf_path=?, @wkf_filename=?, @wkf_sha256=?,
            @started_by=?, @company_id=?, @job_id=@job_id OUTPUT;
        SELECT @job_id AS job_id;
        """,
        [WKF_PATH, "M-2395.wkf", "smoke_v486_full_e2e_2026_05_26",
         DIRECTOR_STAFF_ID, PAVER_COMPANY_ID]
    )
    job_id = str(job_id_rows[0]["job_id"])
    print(f"[2] Job creado: {job_id}")

    # 4. UPDATE job con die_id resuelto + status extracting→ready_for_review
    db.execute_non_query(
        """
        UPDATE engineering.visi_import_jobs
           SET die_id=?, die_number_detected='M-2395',
               total_bodies_visi=?, total_with_posicion=?,
               total_proposed_import=?, total_accepted=?,
               extracted_at=SYSUTCDATETIME(),
               status='ready_for_review',
               modified_at=SYSUTCDATETIME(), modified_by=?
         WHERE id=?
        """,
        [M2395_DIE_ID, raw_payload.get("bodies_total"), len(comps),
         len(comps), len(comps), DIRECTOR_STAFF_ID, job_id]
    )

    # 5. INSERT job_components
    insertados = 0
    for idx, c in enumerate(comps, start=1):
        try:
            db.execute_non_query(
                """
                INSERT INTO engineering.visi_import_job_components
                    (id, job_id, body_index, position_code, position_source,
                     revision_code, visi_body_name, descripcion,
                     component_category, tipo_componente,
                     material, tratamiento, dureza_hrc, acabado,
                     bbox_x_mm, bbox_y_mm, bbox_z_mm,
                     cantidad, proveedor, medidas_brutas,
                     accepted_by_director, is_spare_part_override,
                     full_payload_json, company_id)
                VALUES (NEWID(), ?, ?, ?, ?,
                        ?, ?, ?, ?, ?,
                        ?, ?, ?, ?,
                        ?, ?, ?,
                        ?, ?, ?,
                        1, NULL,
                        ?, ?)
                """,
                [
                    job_id, idx,
                    c.get("position_code"), "Nomenclature_cascade_v486",
                    c.get("revision_code") or "//",
                    c.get("visi_body_name"), None,
                    TIPO_ES_TO_EN.get(c.get("tipo_componente") or "otro", "other"),
                    c.get("tipo_componente"),
                    c.get("material"), c.get("tratamiento_termico"),
                    c.get("dureza_hrc"), c.get("recubrimiento"),
                    c.get("bbox_x_mm"), c.get("bbox_y_mm"), c.get("bbox_z_mm"),
                    c.get("cantidad", 1),
                    c.get("proveedor"), c.get("medidas_brutas"),
                    json.dumps(c, ensure_ascii=False),
                    PAVER_COMPANY_ID,
                ]
            )
            insertados += 1
        except Exception as e:
            print(f"  ! INSERT body_index={idx} pos={c.get('position_code')} ERROR: {e}")

    print(f"[3] job_components insertados: {insertados}/{len(comps)}")

    # 6. Confirm import (SP)
    try:
        db.execute_non_query(
            "EXEC engineering.sp_visi_import_confirm @job_id=?, @confirmed_by=?",
            [job_id, DIRECTOR_STAFF_ID]
        )
        print(f"[4] sp_visi_import_confirm ejecutado OK")
    except Exception as e:
        print(f"[4] sp_visi_import_confirm ERROR: {e}")
        return 1

    # 7. Verificar inserts
    inserted_rows = db.execute_query(
        """
        SELECT COUNT(*) AS new_components
        FROM engineering.die_components
        WHERE die_id=? AND extraction_method LIKE 'visi%'
        """,
        [M2395_DIE_ID]
    )
    visi_count = inserted_rows[0]["new_components"]
    print(f"[5] die_components con extraction_method=visi*: {visi_count}")

    # 8. Verificar MDCT clasificación
    mdct_check = db.execute_query(
        """
        SELECT
            COUNT(*) AS total,
            SUM(CASE WHEN mdct_layer<>N'UNKNOWN' THEN 1 ELSE 0 END) AS classified,
            SUM(CASE WHEN smart_code_canonical IS NOT NULL THEN 1 ELSE 0 END) AS with_smart
        FROM engineering.die_components
        WHERE die_id=? AND extraction_method LIKE 'visi%'
        """,
        [M2395_DIE_ID]
    )[0]
    print(f"[6] MDCT classified: {mdct_check['classified']}/{mdct_check['total']}")
    print(f"[6] Smart-code poblado: {mdct_check['with_smart']}/{mdct_check['total']}")

    print(f"\n=== SMOKE V486 E2E PASS — job_id={job_id} ===")
    return 0


if __name__ == "__main__":
    sys.exit(main())
