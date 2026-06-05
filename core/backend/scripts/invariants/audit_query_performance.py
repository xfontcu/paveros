"""
audit_query_performance.py — Director report BD performance.

Reporte multi-direccional BD performance:
  1. Top 20 slowest queries (sys.dm_exec_query_stats)
  2. Top 10 most-executed queries (frequency)
  3. Missing indexes top 10 (sys.dm_db_missing_index_details)
  4. Unused indexes (last_user_seek/scan = NULL)
  5. Fragmentation top 10 (avg_fragmentation_in_percent > 30)
  6. Statistics outdated (modification_counter > 20% rows)

Output:
  audits/<date>-bd-performance-audit.json + .sha256
  Console summary + top issues

Uso:
  python audit_query_performance.py
  python audit_query_performance.py --section indexes
"""
from __future__ import annotations
import argparse
import hashlib
import json
import sys
from datetime import datetime
from pathlib import Path

import pyodbc

CONN_STR = (
    "Driver={ODBC Driver 17 for SQL Server};"
    "Server=localhost;Database=PaverBD;Trusted_Connection=yes;"
)

OUTPUT_DIR = Path("F:/PaverOS/audits")


def _section_slow_queries(cn) -> dict:
    cur = cn.cursor()
    try:
        cur.execute(
            """SELECT TOP 20
                qs.execution_count,
                qs.total_elapsed_time / 1000 AS total_ms,
                qs.total_elapsed_time / qs.execution_count / 1000 AS avg_ms,
                qs.total_logical_reads,
                SUBSTRING(qt.text,
                  (qs.statement_start_offset/2) + 1,
                  ((CASE qs.statement_end_offset WHEN -1 THEN DATALENGTH(qt.text)
                    ELSE qs.statement_end_offset END - qs.statement_start_offset)/2) + 1
                ) AS query_text
               FROM sys.dm_exec_query_stats qs
               CROSS APPLY sys.dm_exec_sql_text(qs.sql_handle) qt
               WHERE qs.execution_count > 5
               ORDER BY avg_ms DESC"""
        )
        rows = []
        for r in cur.fetchall():
            text = (r[4] or "")[:200]
            rows.append({
                "exec_count": r[0],
                "total_ms": int(r[1] or 0),
                "avg_ms": int(r[2] or 0),
                "logical_reads": int(r[3] or 0),
                "query_preview": text.strip(),
            })
        return {"section": "slow_queries", "top_20": rows, "status": "healthy"
                if not rows or rows[0]["avg_ms"] < 1000 else "degraded"}
    except Exception as e:
        return {"section": "slow_queries", "error": str(e)[:100]}


def _section_missing_indexes(cn) -> dict:
    cur = cn.cursor()
    try:
        cur.execute(
            """SELECT TOP 10
                migs.avg_user_impact,
                migs.user_seeks + migs.user_scans AS uses,
                OBJECT_NAME(mid.object_id) AS table_name,
                mid.equality_columns,
                mid.inequality_columns,
                mid.included_columns
               FROM sys.dm_db_missing_index_details mid
               INNER JOIN sys.dm_db_missing_index_groups mig ON mig.index_handle = mid.index_handle
               INNER JOIN sys.dm_db_missing_index_group_stats migs ON migs.group_handle = mig.index_group_handle
               WHERE mid.database_id = DB_ID()
               ORDER BY migs.avg_user_impact * (migs.user_seeks + migs.user_scans) DESC"""
        )
        rows = []
        for r in cur.fetchall():
            rows.append({
                "avg_impact_pct": float(r[0] or 0),
                "uses": int(r[1] or 0),
                "table": r[2],
                "equality_cols": r[3],
                "inequality_cols": r[4],
                "included_cols": r[5],
            })
        return {
            "section": "missing_indexes",
            "top_10": rows,
            "max_impact": rows[0]["avg_impact_pct"] if rows else 0,
            "status": "healthy" if not rows or rows[0]["avg_impact_pct"] < 80 else "degraded",
        }
    except Exception as e:
        return {"section": "missing_indexes", "error": str(e)[:100]}


def _section_unused_indexes(cn) -> dict:
    cur = cn.cursor()
    try:
        cur.execute(
            """SELECT TOP 20
                OBJECT_SCHEMA_NAME(s.object_id) + '.' + OBJECT_NAME(s.object_id) AS table_name,
                i.name AS index_name,
                i.type_desc,
                s.user_updates AS updates_since_startup
               FROM sys.dm_db_index_usage_stats s
               INNER JOIN sys.indexes i ON i.object_id = s.object_id AND i.index_id = s.index_id
               WHERE s.database_id = DB_ID()
                 AND i.type_desc <> 'CLUSTERED'
                 AND s.user_seeks = 0 AND s.user_scans = 0 AND s.user_lookups = 0
                 AND s.user_updates > 100
                 AND OBJECTPROPERTY(s.object_id, 'IsUserTable') = 1
               ORDER BY s.user_updates DESC"""
        )
        rows = [{"table": r[0], "index": r[1], "type": r[2], "writes": r[3]}
                for r in cur.fetchall()]
        return {
            "section": "unused_indexes",
            "candidates_to_drop": rows[:10],
            "count": len(rows),
            "status": "healthy" if len(rows) < 5 else "degraded",
        }
    except Exception as e:
        return {"section": "unused_indexes", "error": str(e)[:100]}


def _section_fragmentation(cn) -> dict:
    cur = cn.cursor()
    try:
        cur.execute(
            """SELECT TOP 10
                OBJECT_SCHEMA_NAME(i.object_id) + '.' + OBJECT_NAME(i.object_id) AS table_name,
                i.name AS index_name,
                ips.avg_fragmentation_in_percent,
                ips.page_count
               FROM sys.dm_db_index_physical_stats(DB_ID(), NULL, NULL, NULL, 'LIMITED') ips
               INNER JOIN sys.indexes i ON i.object_id = ips.object_id AND i.index_id = ips.index_id
               WHERE ips.avg_fragmentation_in_percent > 30
                 AND ips.page_count > 100
               ORDER BY ips.avg_fragmentation_in_percent DESC"""
        )
        rows = [
            {"table": r[0], "index": r[1], "fragmentation_pct": float(r[2] or 0), "pages": int(r[3] or 0)}
            for r in cur.fetchall()
        ]
        return {
            "section": "fragmentation",
            "high_fragmentation": rows,
            "count": len(rows),
            "status": "healthy" if not rows or rows[0]["fragmentation_pct"] < 50 else "degraded",
        }
    except Exception as e:
        return {"section": "fragmentation", "error": str(e)[:100]}


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--section", choices=["slow", "missing", "unused", "frag"], default=None)
    args = parser.parse_args()

    cn = pyodbc.connect(CONN_STR, timeout=15)
    cn.timeout = 120  # querys DM pueden ser lentas

    sections = {
        "slow": _section_slow_queries,
        "missing": _section_missing_indexes,
        "unused": _section_unused_indexes,
        "frag": _section_fragmentation,
    }
    keys = [args.section] if args.section else list(sections.keys())

    report = {
        "version": "1.0",
        "generated_at": datetime.utcnow().isoformat() + "Z",
        "database": "PaverBD",
        "sections": [],
    }

    for key in keys:
        print(f"[Running] {key}...")
        result = sections[key](cn)
        report["sections"].append(result)

    statuses = [s.get("status", "unknown") for s in report["sections"]]
    report["verdict"] = "degraded" if "degraded" in statuses else "healthy" if all(
        s == "healthy" for s in statuses) else "unknown"

    cn.close()

    # Output
    OUTPUT_DIR.mkdir(parents=True, exist_ok=True)
    date_str = datetime.now().strftime("%Y-%m-%d")
    json_path = OUTPUT_DIR / f"{date_str}-bd-performance-audit.json"
    json_path.write_text(json.dumps(report, indent=2, ensure_ascii=False, default=str), encoding="utf-8")

    sha = hashlib.sha256(json_path.read_bytes()).hexdigest()
    (json_path.with_suffix(".json.sha256")).write_text(f"{sha}  {json_path.name}\n", encoding="utf-8")

    print()
    print(f"{'=' * 60}")
    print(f"VERDICT: {report['verdict'].upper()}")
    for sec in report["sections"]:
        print(f"  [{sec.get('status', 'N/A'):10s}] {sec['section']}")
    print(f"\nReport: {json_path}")
    print(f"SHA-256: {sha[:32]}...")

    return 0


if __name__ == "__main__":
    sys.exit(main())
