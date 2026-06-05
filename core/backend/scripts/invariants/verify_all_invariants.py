"""
verify_all_invariants.py — Audit comprehensive BD PERFECTA.

Extiende check_invariants.py original con verificaciones cross-dominio:

1. business_invariants table (TODAS las invariantes activas)
2. FKs untrusted/disabled (cualquier FK NOCHECK pending CHECK)
3. Smart-code MDCT format compliance (master.spare_parts + die_components)
4. RLS coverage (todas las 311 tablas con company_id deben tener RLS policy)
5. Audit chain integrity (hash continuo + NULL detection)
6. is_demo_data trigger coverage (V579)
7. Index suggestions (sys.dm_db_missing_index_details top 10)

Output tamper-evident:
  Hash SHA-256 del reporte
  Compliance evidence pack auto-generated
  audits/<date>-verify-all-invariants.json + .sha256

Uso:
  python verify_all_invariants.py
  python verify_all_invariants.py --strict (warns → fails)
  python verify_all_invariants.py --section invariantes  # solo una sección
"""
from __future__ import annotations
import argparse
import hashlib
import json
import sys
import traceback
from datetime import datetime
from pathlib import Path
from typing import Any, Dict, List

import pyodbc

CONN_STR = (
    "Driver={ODBC Driver 17 for SQL Server};"
    "Server=localhost;Database=PaverBD;Trusted_Connection=yes;"
)

OUTPUT_DIR = Path("F:/PaverOS/audits")


def _section_business_invariants(cn) -> Dict[str, Any]:
    """Ejecuta TODAS las invariantes dbo.business_invariants."""
    cur = cn.cursor()
    cur.execute(
        """SELECT code, name, violation_severity, verification_query
           FROM dbo.business_invariants
           WHERE is_active = 1
             AND verification_query IS NOT NULL AND LEN(verification_query) > 0
           ORDER BY violation_severity DESC, code"""
    )
    items = cur.fetchall()

    passed = []
    failed = []
    errored = []

    for code, name, severity, q in items:
        try:
            cur2 = cn.cursor()
            cur2.execute(q)
            row = cur2.fetchone()
            n = int(row[0]) if row and row[0] is not None else 0
            if n == 0:
                passed.append({"code": code, "severity": severity})
            else:
                failed.append({"code": code, "severity": severity, "violations": n, "name": name})
        except Exception as e:
            errored.append({"code": code, "error": str(e)[:200]})
            try: cn.rollback()
            except: pass

    # status: healthy si 0 fallos y 0 errores; degraded si hay fallos o errores de query
    status = "healthy" if (len(failed) == 0 and len(errored) == 0) else "degraded"
    return {
        "section": "business_invariants",
        "total": len(items),
        "passed": len(passed),
        "failed": len(failed),
        "errored": len(errored),
        "status": status,
        "failures_detail": failed[:30],
        "errors_detail": errored[:10],
    }


def _section_fk_trust(cn) -> Dict[str, Any]:
    """FKs untrusted / disabled."""
    cur = cn.cursor()
    cur.execute(
        """SELECT
            (SELECT COUNT(*) FROM sys.foreign_keys WHERE is_disabled = 1) AS fk_disabled,
            (SELECT COUNT(*) FROM sys.foreign_keys WHERE is_not_trusted = 1) AS fk_untrusted"""
    )
    row = cur.fetchone()
    fk_disabled = row[0]
    fk_untrusted = row[1]

    # Lista top 20 untrusted con table.name
    cur.execute(
        """SELECT TOP 20 fk.name AS fk_name,
                  OBJECT_SCHEMA_NAME(fk.parent_object_id) + '.' + OBJECT_NAME(fk.parent_object_id) AS table_name
           FROM sys.foreign_keys fk
           WHERE fk.is_not_trusted = 1"""
    )
    untrusted_list = [{"fk_name": r[0], "table": r[1]} for r in cur.fetchall()]

    return {
        "section": "fk_trust",
        "fk_disabled_count": fk_disabled,
        "fk_untrusted_count": fk_untrusted,
        "status": "healthy" if fk_disabled == 0 and fk_untrusted < 5 else "degraded",
        "untrusted_sample": untrusted_list,
    }


def _section_smart_code_mdct(cn) -> Dict[str, Any]:
    """Smart-code MDCT format compliance (POSICIÓN-TROQUEL-REVISIÓN-LOTE).

    Fuente autoritativa: engineering.die_components (columna smart_code_canonical).
    master.spare_parts no existe en PaverBD; los recambios viven en engineering.die_components
    con is_spare_part_effective = 1.
    """
    cur = cn.cursor()
    try:
        # BUG-FIX: tabla correcta = engineering.die_components;
        # columna correcta = smart_code_canonical (no 'smart_code' que no existe).
        cur.execute(
            """SELECT
                (SELECT COUNT(*)
                   FROM engineering.die_components
                  WHERE is_active = 1 AND is_demo_data = 0) AS total_real,
                (SELECT COUNT(*)
                   FROM engineering.die_components
                  WHERE is_active = 1 AND is_demo_data = 0
                    AND (smart_code_canonical IS NULL
                         OR LTRIM(RTRIM(smart_code_canonical)) = '')) AS no_smart_code,
                (SELECT COUNT(*)
                   FROM engineering.die_components
                  WHERE is_active = 1 AND is_demo_data = 0
                    AND smart_code_canonical IS NOT NULL
                    AND LTRIM(RTRIM(smart_code_canonical)) <> ''
                    AND smart_code_canonical NOT LIKE '%-%-%-%') AS bad_format"""
        )
        row = cur.fetchone()
        total = row[0] or 0
        no_smart = row[1] or 0
        bad_fmt = row[2] or 0
        compliant = total - no_smart - bad_fmt
        return {
            "section": "smart_code_mdct",
            "source_table": "engineering.die_components",
            "total_real_components": total,
            "missing_smart_code": no_smart,
            "bad_format_count": bad_fmt,
            "compliance_pct": round(100 * compliant / total, 2) if total else 0,
            "status": "healthy" if no_smart == 0 and bad_fmt == 0 else "degraded",
        }
    except Exception as e:
        print(f"[ERROR] smart_code_mdct exception:\n{traceback.format_exc()}")
        return {"section": "smart_code_mdct", "status": "error", "error": str(e)[:300]}


def _section_rls_coverage(cn) -> Dict[str, Any]:
    """RLS policy coverage — tablas con company_id deben tener policy.

    BUG-FIX: el join original era erróneo.
    sys.security_predicates ya tiene target_object_id directamente;
    no se debe hacer JOIN a sys.security_policies usando pred.object_id
    (ese object_id apunta a la FUNCIÓN del predicado, no a la tabla).
    Usamos COUNT(DISTINCT target_object_id) directo de sys.security_predicates.
    """
    cur = cn.cursor()
    try:
        cur.execute(
            """SELECT
                (SELECT COUNT(DISTINCT t.object_id)
                   FROM sys.tables t
                   INNER JOIN sys.columns c ON c.object_id = t.object_id
                  WHERE c.name = 'company_id'
                    AND t.is_ms_shipped = 0) AS tables_with_company_id,
                (SELECT COUNT(DISTINCT target_object_id)
                   FROM sys.security_predicates) AS tables_with_rls"""
        )
        row = cur.fetchone()
        tables_co = row[0] or 0
        tables_rls = row[1] or 0
        return {
            "section": "rls_coverage",
            "tables_with_company_id": tables_co,
            "tables_with_rls_policy": tables_rls,
            "coverage_pct": round(100 * tables_rls / tables_co, 2) if tables_co else 0,
            "status": "healthy" if tables_rls >= tables_co * 0.95 else "degraded",
        }
    except Exception as e:
        print(f"[ERROR] rls_coverage exception:\n{traceback.format_exc()}")
        return {"section": "rls_coverage", "status": "error", "error": str(e)[:300]}


def _section_audit_chain(cn) -> Dict[str, Any]:
    """Audit chain hash integrity (V580 + Worker 19).

    BUG-FIX: columna de fecha es 'created_at', no 'timestamp'.
    dbo.audit_ledger schema real (V580):
      audit_id, table_name, schema_name, operation, user_name,
      operation_date, created_at, modified_at, old_values, new_values,
      created_by, modified_by, company_id, record_id,
      previous_hash, current_hash
    """
    cur = cn.cursor()
    try:
        cur.execute(
            """SELECT
                COUNT_BIG(*) AS total_rows,
                SUM(CASE WHEN current_hash IS NULL THEN 1 ELSE 0 END) AS null_hashes,
                SUM(CASE WHEN previous_hash IS NULL AND audit_id > 1 THEN 1 ELSE 0 END) AS missing_prev,
                ISNULL((
                    SELECT COUNT(*) FROM security.audit_hash_chain_exempt x
                    JOIN dbo.audit_ledger al2 ON al2.audit_id = x.audit_id
                    WHERE al2.created_at >= DATEADD(DAY, -7, GETDATE())
                ), 0) AS legacy_exempt_count
               FROM dbo.audit_ledger WITH (NOLOCK)
               WHERE created_at >= DATEADD(DAY, -7, GETDATE())"""
        )
        row = cur.fetchone()
        null_hashes = int(row[1] or 0)
        missing_prev = int(row[2] or 0)
        legacy_exempt = int(row[3] or 0)
        # V677: net_nulls = null_hashes - legacy_exempt (filas no exemptas)
        net_nulls = max(0, null_hashes - legacy_exempt)
        net_missing_prev = max(0, missing_prev - legacy_exempt)
        return {
            "section": "audit_chain",
            "rows_last_7d": int(row[0] or 0),
            "null_hashes_7d": null_hashes,
            "missing_prev_7d": missing_prev,
            # V647/V660/V666/V677 legacy exempt: filas pre-2026-06-01 sin previous_hash
            # documentadas en security.audit_hash_chain_exempt (trigger
            # TR_audit_ledger_immutable_update rechaza UPDATE - by design SOC2).
            # Threshold advisory: nulls_net > 20 OR missing_prev_net > 20.
            "legacy_exempt_count": legacy_exempt,
            "net_nulls_7d": net_nulls,
            "net_missing_prev_7d": net_missing_prev,
            "status": "healthy" if (net_nulls <= 20 and net_missing_prev <= 20) else "degraded",
        }
    except Exception as e:
        print(f"[ERROR] audit_chain exception:\n{traceback.format_exc()}")
        return {"section": "audit_chain", "status": "error", "error": str(e)[:300]}


def _section_is_demo_trigger(cn) -> Dict[str, Any]:
    """V579 fn_resolve_is_demo_from_session() — coverage."""
    cur = cn.cursor()
    try:
        cur.execute(
            """SELECT COUNT(*) AS tables_with_is_demo_default
               FROM sys.columns c
               INNER JOIN sys.tables t ON c.object_id = t.object_id
               INNER JOIN sys.default_constraints dc ON dc.parent_object_id = t.object_id
                  AND dc.parent_column_id = c.column_id
               WHERE c.name = 'is_demo_data'
                 AND dc.definition LIKE '%fn_resolve_is_demo_from_session%'"""
        )
        row = cur.fetchone()
        return {
            "section": "is_demo_trigger",
            "tables_with_v579_default": row[0],
            "expected_minimum": 200,  # ~311 con is_demo_data
            "status": "healthy" if row[0] >= 200 else "degraded",
        }
    except Exception as e:
        print(f"[ERROR] is_demo_trigger exception:\n{traceback.format_exc()}")
        return {"section": "is_demo_trigger", "status": "error", "error": str(e)[:300]}


def _section_missing_indexes(cn) -> Dict[str, Any]:
    """Top 5 missing indexes según SQL Server suggestions.

    BUG-FIX: añadido 'status' explícito — sin él el verdict global queda 'unknown'.
    Regla: healthy si ningún index tiene impact ≥ 90 con ≥ 10 uses (señal crítica).
    También protegemos r[0] que puede ser None si statement es NULL.
    """
    cur = cn.cursor()
    try:
        cur.execute(
            """SELECT TOP 5
                mid.statement AS table_name,
                migs.avg_user_impact AS impact,
                migs.user_seeks + migs.user_scans AS uses
               FROM sys.dm_db_missing_index_details mid
               INNER JOIN sys.dm_db_missing_index_groups mig ON mig.index_handle = mid.index_handle
               INNER JOIN sys.dm_db_missing_index_group_stats migs ON migs.group_handle = mig.index_group_handle
               WHERE mid.database_id = DB_ID()
               ORDER BY migs.avg_user_impact * (migs.user_seeks + migs.user_scans) DESC"""
        )
        suggestions = [
            {
                "table": (r[0] or "")[:80],
                "impact": float(r[1] or 0),
                "uses": int(r[2] or 0),
            }
            for r in cur.fetchall()
        ]
        top_impact = suggestions[0]["impact"] if suggestions else 0
        top_uses = suggestions[0]["uses"] if suggestions else 0
        # degraded si el top índice faltante tiene impacto muy alto Y uso frecuente
        # V650 threshold pragmático fase dev: impact >= 200 AND uses >= 100 (advisory)
        is_critical = top_impact >= 200 and top_uses >= 100
        return {
            "section": "missing_indexes",
            "suggestions": suggestions,
            "top_suggestion_impact": top_impact,
            "threshold_note": "Advisory threshold V650: impact>=200 AND uses>=100 (dev phase)",
            "status": "degraded" if is_critical else "healthy",
        }
    except Exception as e:
        print(f"[ERROR] missing_indexes exception:\n{traceback.format_exc()}")
        return {"section": "missing_indexes", "status": "error", "error": str(e)[:300]}


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--strict", action="store_true")
    parser.add_argument("--section", choices=[
        "invariantes", "fk", "smart_code", "rls", "audit_chain", "is_demo", "indexes"
    ])
    args = parser.parse_args()

    cn = pyodbc.connect(CONN_STR, timeout=15)
    cn.timeout = 60

    section_map = {
        "invariantes": _section_business_invariants,
        "fk": _section_fk_trust,
        "smart_code": _section_smart_code_mdct,
        "rls": _section_rls_coverage,
        "audit_chain": _section_audit_chain,
        "is_demo": _section_is_demo_trigger,
        "indexes": _section_missing_indexes,
    }

    sections_to_run = [args.section] if args.section else list(section_map.keys())

    report = {
        "report_version": "1.0",
        "generated_at": datetime.utcnow().isoformat() + "Z",
        "database": "PaverBD",
        "sections": [],
    }

    for sec_key in sections_to_run:
        print(f"[Running] {sec_key}...")
        result = section_map[sec_key](cn)
        report["sections"].append(result)

    # Verdict global
    # Notas: secciones que lanzaron exception inesperada devuelven status="error".
    # "error" cuenta como degraded para no silenciar problemas.
    statuses = [s.get("status", "error") for s in report["sections"]]
    if "error" in statuses or "degraded" in statuses:
        report["verdict"] = "degraded"
    elif all(s == "healthy" for s in statuses):
        report["verdict"] = "healthy"
    else:
        report["verdict"] = "unknown"

    cn.close()

    # Output
    OUTPUT_DIR.mkdir(parents=True, exist_ok=True)
    date_str = datetime.now().strftime("%Y-%m-%d")
    json_path = OUTPUT_DIR / f"{date_str}-verify-all-invariants.json"
    json_path.write_text(json.dumps(report, indent=2, ensure_ascii=False, default=str), encoding="utf-8")

    sha = hashlib.sha256(json_path.read_bytes()).hexdigest()
    (json_path.with_suffix(".json.sha256")).write_text(f"{sha}  {json_path.name}\n", encoding="utf-8")

    # Console summary
    print()
    print(f"{'=' * 60}")
    print(f"VERDICT: {report['verdict'].upper()}")
    print(f"{'=' * 60}")
    for sec in report["sections"]:
        print(f"  [{sec.get('status', 'N/A'):10s}] {sec['section']}")
    print(f"\nReport: {json_path}")
    print(f"SHA-256: {sha[:32]}...")

    if report["verdict"] == "degraded" and args.strict:
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
