"""
normalize_smart_codes.py — Audit + sugerencia smart-codes MDCT spare_parts.

Director constitucional 2026-05-25 [[smart-code-obligatorio]]:
TODO spare_part DEBE tener smart-code MDCT POSICIÓN-TROQUEL-REVISIÓN-LOTE.

Este script:
1. Detecta spare_parts.smart_code NULL o formato inválido
2. Sugiere smart-code reconstruido desde:
   - position_code + die_number + revision_code + lot_id
3. NO modifica BD — output CSV review Director

Uso:
  python normalize_smart_codes.py  # genera CSV
  python normalize_smart_codes.py --apply  # solo si Director firma
"""
from __future__ import annotations
import argparse
import csv
import re
import sys
from datetime import datetime
from pathlib import Path

import pyodbc

CONN_STR = (
    "Driver={ODBC Driver 17 for SQL Server};"
    "Server=localhost;Database=PaverBD;Trusted_Connection=yes;"
)

OUTPUT_DIR = Path("F:/PaverOS/audits")

# MDCT format: POS-DIE-REV-LOT (e.g. A001-M2395-00-L240501)
# Posición: [A-Z0-9][0-9]{3}
# Die: ^[A-Z]-\d+$ formato M-####, F-####, etc.
# Rev: \d{2}
# Lot: L[A-Z0-9]+
MDCT_REGEX = re.compile(r"^[A-Z0-9]\d{3}-[A-Z]-?\d+-\d{2}(-L[A-Z0-9]+)?$")


def _fetch_spare_parts(cn) -> list[dict]:
    cur = cn.cursor()
    cur.execute("""
        SELECT sp.id, sp.smart_code, sp.position_code, sp.revision_code,
               sp.lot_id, d.die_number, sp.is_active, sp.is_demo_data
        FROM master.spare_parts sp
        LEFT JOIN engineering.dies d ON d.id = sp.die_id
        WHERE sp.is_active = 1 AND sp.is_demo_data = 0
    """)
    cols = [c[0] for c in cur.description]
    return [dict(zip(cols, row)) for row in cur.fetchall()]


def _validate_smart_code(code: str | None) -> str:
    """Returns 'valid' / 'null' / 'invalid_format' / 'short'."""
    if not code:
        return "null"
    code = code.strip()
    if not code:
        return "null"
    if len(code) < 8:
        return "short"
    if not MDCT_REGEX.match(code):
        return "invalid_format"
    return "valid"


def _suggest_smart_code(sp: dict) -> str | None:
    """Reconstruye smart-code MDCT desde componentes."""
    pos = (sp.get("position_code") or "").strip().upper()
    die = (sp.get("die_number") or "").strip().upper()
    rev = (sp.get("revision_code") or "00").strip()
    lot = (sp.get("lot_id") or "").strip().upper()

    if not pos or not die:
        return None

    # Normalize rev a 2 dígitos
    try:
        rev = f"{int(rev):02d}"
    except (ValueError, TypeError):
        rev = "00"

    parts = [pos, die, rev]
    if lot and not lot.startswith("L"):
        lot = f"L{lot}"
    if lot:
        parts.append(lot)

    return "-".join(parts)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--apply", action="store_true",
                        help="APPLY UPDATE BD (requiere Director autorización)")
    args = parser.parse_args()

    cn = pyodbc.connect(CONN_STR, timeout=15)

    print("Fetching spare_parts...")
    parts = _fetch_spare_parts(cn)
    print(f"Total spare_parts activos producción: {len(parts)}")

    categorized = {"valid": [], "null": [], "invalid_format": [], "short": []}
    suggestions = []

    for sp in parts:
        status = _validate_smart_code(sp.get("smart_code"))
        categorized[status].append(sp)
        if status != "valid":
            suggested = _suggest_smart_code(sp)
            suggestions.append({
                "id": str(sp["id"]),
                "current_smart_code": sp.get("smart_code") or "",
                "current_status": status,
                "suggested_smart_code": suggested or "<insufficient data>",
                "position_code": sp.get("position_code"),
                "die_number": sp.get("die_number"),
                "revision_code": sp.get("revision_code"),
                "lot_id": sp.get("lot_id"),
            })

    # Output CSV
    OUTPUT_DIR.mkdir(parents=True, exist_ok=True)
    date_str = datetime.now().strftime("%Y-%m-%d")
    csv_path = OUTPUT_DIR / f"{date_str}-smart-code-audit.csv"

    with open(csv_path, "w", newline="", encoding="utf-8") as f:
        if suggestions:
            writer = csv.DictWriter(f, fieldnames=list(suggestions[0].keys()), delimiter=";")
            writer.writeheader()
            writer.writerows(suggestions)

    print(f"\nResumen:")
    for k, v in categorized.items():
        print(f"  {k:20s}: {len(v)}")
    print(f"\nReport CSV: {csv_path}")
    print(f"Suggestions: {len(suggestions)}")

    # Apply (solo si --apply)
    if args.apply and suggestions:
        applied = 0
        cur = cn.cursor()
        for s in suggestions:
            if "<insufficient" in (s["suggested_smart_code"] or ""):
                continue
            try:
                cur.execute(
                    "UPDATE master.spare_parts SET smart_code = ? WHERE id = ?",
                    (s["suggested_smart_code"], s["id"]),
                )
                applied += 1
            except Exception as e:
                print(f"  [FAIL] {s['id']}: {type(e).__name__}")
        cn.commit()
        print(f"\nApplied UPDATE: {applied}/{len(suggestions)}")

    cn.close()
    return 0


if __name__ == "__main__":
    sys.exit(main())
