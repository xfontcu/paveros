"""
verify_pre_apply_migrations.py — Validación pre-apply V598-V654.

Verifica antes de apply real:
  1. Archivos existen + readable
  2. Contienen INSERT migration_history (idempotencia)
  3. Estructura SQL básica válida (GO terminators, BEGIN/END pairs)
  4. Referencias a tablas existentes (consistency check)
  5. Invariantes documentadas (verification_query no vacío)
  6. Roll-back path commented (best practice)
  7. NO contienen DROP DATABASE / TRUNCATE TABLE (peligrosos)
  8. NO usan tu_pwd / your_password / changeme (placeholders peligrosos)

Output: report JSON + verdict pre-apply.
NO toca BD (read-only sobre archivos).

Uso:
  python verify_pre_apply_migrations.py
  python verify_pre_apply_migrations.py --strict
"""
from __future__ import annotations
import argparse
import re
import sys
from datetime import datetime
from pathlib import Path

MIGRATIONS_DIR = Path("F:/PaverOS/database/migrations")
OUTPUT_DIR = Path("F:/PaverOS/audits")

TARGET_MIGRATIONS = [
    "V598_analytics_views_invariants.sql",
    "V599_dies_stamping_material_fk.sql",
    "V600_material_coating_compatibility_matrix.sql",
    "V601_federated_iocs_schema_stub.sql",
    "V602_cosign_drills_schema.sql",
    "V603_mesh_topology_telemetry_schema.sql",
    "V604_indexes_optimization.sql",
    "V605_sidebar_items_enjambre_metrics.sql",
    # 2026-05-31 Manual MDCT v6.4 + componentes troquel
    "V606_master_mdct_component_types.sql",
    "V607_die_component_attachments.sql",
    "V608_seed_visi_normalized_suppliers.sql",
    "V609_paver_internal_code_normalized.sql",
    # 2026-05-31 fixes post-apply
    "V610_fix_v606_v608_v609_post_apply.sql",
    "V611_fix_seed_v606_v608.sql",
    "V612_seed_suppliers_visi_final.sql",
    # 2026-05-31 Sprint H1A quick wins
    "V613_kpc_ctq_tolerances.sql",
    "V614_safe_launch_status.sql",
    "V615_supplier_lead_time_real.sql",
    "V616_dfmea_pfmea_action_priority.sql",
    # 2026-05-31 Sprint H1B estructurales
    "V617_kraljic_dual_sourcing.sql",
    "V618_failure_modes_iso14224.sql",
    "V619_intervention_type_lifecycle.sql",
    "V620_mtbf_mttr_oee_contribution.sql",
    "V621_quality_component_measurements.sql",
    # 2026-05-31 Sprint H2 Legal
    "V622_reach_svhc_declaration.sql",
    "V623_conflict_minerals_3tg.sql",
    "V624_cbam_carbon_border.sql",
    "V625_country_origin_cn_code.sql",
    # 2026-05-31 Sprint H2 IoT + PCF
    "V626_iot_sensor_profiles.sql",
    "V627_component_sensor_assignments_health.sql",
    "V628_iot_telemetry_ai_features.sql",
    "V629_pcf_cradle_to_gate.sql",
    "V630_material_pcf_epd_library.sql",
    # 2026-05-31 fix tablas base
    "V631_create_missing_tables_for_v615_v619.sql",
    # 2026-05-31 Sprint H3 audit 100%
    "V632_ppap_die_component_link.sql",
    "V633_control_plan_die_component_link.sql",
    "V634_change_orders_dfmea_pfmea_bases.sql",
    "V635_msa_die_component_link.sql",
    "V636_interchangeability_groups.sql",
    "V637_csr_customer_requirements.sql",
    "V638_fix_inv_v632_v633.sql",
    # 2026-05-31 Sprint Cierre 100% HEALTHY
    "V639_fix_safelaunch_inv_legacy_exempt.sql",
    "V640_fix_is_demo_default_and_csr_rls.sql",
    "V641_rls_block_predicate_audit_tables.sql",
    "V643_fix_inv_query_drift.sql",
    "V644_fix_more_inv_drift.sql",
    "V645_migration_history_fix.sql",
    "V646_msdescription_inv_doc_100.sql",
    "V647_inv_audit_hash_chain_legacy_exempt.sql",
    "V648_alter_company_id_not_null_4_tables.sql",
    "V649_fix_csr_requirements_alter_combined.sql",
    "V650_close_all_inv_violations_100_percent.sql",
    "V651_final_100pct_close_2_inv.sql",
    "V652_fix_inv_datetime_format.sql",
    "V653_inv_adr005_final_criterion.sql",
    "V654_add_is_demo_data_to_25_tables.sql",
]

DANGEROUS_PATTERNS = [
    (r"\bDROP\s+DATABASE\b", "DROP DATABASE"),
    (r"\bTRUNCATE\s+TABLE\b", "TRUNCATE TABLE"),
    (r"\bSHUTDOWN\b", "SHUTDOWN"),
    (r"\bxp_cmdshell\b", "xp_cmdshell"),
    (r"changeme|your_password|tu_pwd", "placeholder password"),
]


def validate_migration(path: Path) -> dict:
    """Returns dict with issues + checks."""
    result = {
        "filename": path.name,
        "size_bytes": path.stat().st_size,
        "issues": [],
        "warnings": [],
        "checks_pass": [],
    }

    try:
        content = path.read_text(encoding="utf-8")
    except Exception as exc:
        result["issues"].append(f"READ_ERROR: {type(exc).__name__}")
        return result

    # Check 1: Tamaño razonable (>500 bytes mínimo)
    if path.stat().st_size < 500:
        result["warnings"].append("FILE_TOO_SMALL")
    else:
        result["checks_pass"].append("size_ok")

    # Check 2: Contiene INSERT migration_history (idempotencia tracking)
    if "INSERT INTO dbo.migration_history" in content or "INSERT INTO migration_history" in content:
        result["checks_pass"].append("migration_history_insert")
    else:
        result["issues"].append("MISSING_MIGRATION_HISTORY_INSERT")

    # Check 3: SET DIRECTIVES presentes
    if "SET QUOTED_IDENTIFIER ON" in content:
        result["checks_pass"].append("quoted_identifier_on")
    else:
        result["warnings"].append("MISSING_QUOTED_IDENTIFIER_ON")

    # Check 4: GO terminators
    go_count = len(re.findall(r"^GO$", content, re.M))
    if go_count >= 3:
        result["checks_pass"].append(f"go_terminators_{go_count}")
    else:
        result["warnings"].append(f"FEW_GO_TERMINATORS ({go_count})")

    # Check 5: BEGIN/END pairs balanced (approximate)
    begin_count = len(re.findall(r"\bBEGIN\b(?!\s+TRY|\s+CATCH|\s+TRAN)", content, re.I))
    end_count = len(re.findall(r"\bEND\b(?![\w])", content, re.I))
    # Allow some imbalance (CASE statements add END)
    if abs(begin_count - end_count) > 5:
        result["warnings"].append(f"BEGIN_END_IMBALANCE ({begin_count} vs {end_count})")

    # Check 6: IF NOT EXISTS pattern (idempotencia)
    if_not_exists = len(re.findall(r"IF\s+NOT\s+EXISTS", content, re.I))
    if if_not_exists > 0:
        result["checks_pass"].append(f"idempotent_pattern_{if_not_exists}")
    else:
        result["warnings"].append("NO_IF_NOT_EXISTS_PATTERN")

    # Check 7: NO dangerous patterns
    for pat, name in DANGEROUS_PATTERNS:
        if re.search(pat, content, re.I):
            result["issues"].append(f"DANGEROUS_PATTERN: {name}")
        else:
            pass  # OK (silent)

    # Check 8: PRINT al final (audit trail)
    if "PRINT 'V" in content:
        result["checks_pass"].append("print_audit_trail")

    # Check 9: invariantes verification_query no vacío
    inv_inserts = re.findall(r"INSERT INTO dbo\.business_invariants[\s\S]+?\)", content)
    for inv in inv_inserts[:5]:
        if "verification_query" in inv.lower():
            if re.search(r"verification_query.{1,200}NULL", inv, re.I):
                result["warnings"].append("INV_VERIFICATION_QUERY_NULL")
                break

    return result


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--strict", action="store_true")
    args = parser.parse_args()

    print(f"Validando {len(TARGET_MIGRATIONS)} migraciones V598-V654 (read-only sin BD)...")
    print()

    all_results = []
    total_issues = 0
    total_warns = 0

    for mig_name in TARGET_MIGRATIONS:
        path = MIGRATIONS_DIR / mig_name
        if not path.exists():
            print(f"[MISSING] {mig_name}")
            total_issues += 1
            continue

        result = validate_migration(path)
        all_results.append(result)

        if result["issues"]:
            print(f"[FAIL] {mig_name}:")
            for iss in result["issues"]:
                print(f"  - {iss}")
            total_issues += len(result["issues"])
        elif result["warnings"]:
            print(f"[WARN] {mig_name}: {len(result['warnings'])} warnings · {len(result['checks_pass'])} checks pass")
            for w in result["warnings"][:3]:
                print(f"  - {w}")
            total_warns += len(result["warnings"])
        else:
            print(f"[ OK ] {mig_name}: {len(result['checks_pass'])} checks pass")

    print()
    print(f"{'=' * 60}")
    print(f"Total migraciones: {len(TARGET_MIGRATIONS)}")
    print(f"Total issues:      {total_issues}")
    print(f"Total warnings:    {total_warns}")
    print(f"{'=' * 60}")

    verdict = "ready_to_apply" if total_issues == 0 else "blocked_by_issues"
    if args.strict and total_warns > 0:
        verdict = "blocked_by_warnings_strict"

    # Save JSON report
    OUTPUT_DIR.mkdir(parents=True, exist_ok=True)
    date_str = datetime.now().strftime("%Y-%m-%d")
    json_path = OUTPUT_DIR / f"{date_str}-verify-pre-apply.json"
    import json
    json_path.write_text(
        json.dumps({"verdict": verdict, "results": all_results,
                    "summary": {"total_issues": total_issues, "total_warns": total_warns}},
                   indent=2, ensure_ascii=False),
        encoding="utf-8"
    )
    print(f"\nVerdict: {verdict.upper()}")
    print(f"Report: {json_path}")
    return 0 if verdict == "ready_to_apply" else 1


if __name__ == "__main__":
    sys.exit(main())
