"""
Backfill script — sugerir engineering.dies.stamping_material_id para dies históricos
con stamping_material_id NULL (post-V599).

Director 2026-05-30: troquel sin material a estampar declarado no puede entrar
producción NORMAL. Este script:

1. Detecta dies con stamping_material_id IS NULL · is_active=1 · is_demo_data=0
2. Aplica heurísticas para sugerir stamping_material_family:
   a) customer + part_type del cliente histórico (acero galv automoción → GALVANIZED)
   b) component metallurgy (>50% componentes con steel D2+TiAlN → cliente HSS/inox)
   c) die_number patterns (M-2### Modín=cobre, F-#### Fontime=acero, etc.)
   d) typical_thickness_max_mm de strip_designs históricas
3. Genera CSV review con die_id + die_number + sugerencia + confianza + rationale
4. NO modifica BD — solo propone. Director decide qué backfill aplicar.

Uso:
    cd F:/PaverOS/backend
    python scripts/maintenance/suggest_stamping_material_for_dies.py
    # Output: F:/PaverOS/audits/2026-05-30-stamping-material-suggestions.csv

Patrón ROOT CAUSE: backfill manual con asistencia heurística > big bang automático
(zero-typing + Director valida antes de cambiar 1000+ filas).
"""
from __future__ import annotations
import csv
import sys
from datetime import datetime
from pathlib import Path
from typing import Any, Dict, List, Optional

import pyodbc


CONN_STR = (
    "Driver={ODBC Driver 17 for SQL Server};"
    "Server=localhost;Database=PaverBD;Trusted_Connection=yes;"
)

OUTPUT_DIR = Path(__file__).resolve().parents[3] / "audits"
OUTPUT_FILE = OUTPUT_DIR / f"{datetime.now().strftime('%Y-%m-%d')}-stamping-material-suggestions.csv"


def _fetch_dies_without_material(cn: pyodbc.Connection) -> List[Dict[str, Any]]:
    """Dies que necesitan backfill (NULL stamping_material_id en producción NORMAL)."""
    cur = cn.cursor()
    cur.execute("""
        SELECT d.id, d.die_number, d.die_name, d.customer_id, d.company_id,
               d.created_at, d.is_active, d.is_demo_data
        FROM engineering.dies d
        WHERE d.is_active = 1
          AND d.is_demo_data = 0
          AND (d.stamping_material_id IS NULL)
        ORDER BY d.created_at DESC
    """)
    cols = [c[0] for c in cur.description]
    return [dict(zip(cols, row)) for row in cur.fetchall()]


def _fetch_component_metallurgy(cn: pyodbc.Connection, die_id: str) -> Dict[str, int]:
    """Distribución material+coating de componentes del die. Pista material estampado."""
    cur = cn.cursor()
    cur.execute("""
        SELECT
          ISNULL(dc.material_grade, 'UNKNOWN') AS steel_grade,
          ISNULL(dc.coating_type, 'NONE') AS coating,
          COUNT(*) AS n
        FROM engineering.die_components dc
        WHERE dc.die_id = ?
          AND dc.is_active = 1
        GROUP BY dc.material_grade, dc.coating_type
    """, [die_id])
    return {f"{r[0]}+{r[1]}": r[2] for r in cur.fetchall()}


def _fetch_customer_name(cn: pyodbc.Connection, customer_id: Optional[str]) -> Optional[str]:
    if not customer_id:
        return None
    cur = cn.cursor()
    cur.execute(
        "SELECT TOP 1 name FROM master.customers WHERE id = ?",
        [customer_id]
    )
    row = cur.fetchone()
    return row[0] if row else None


def _suggest_family(
    die: Dict[str, Any],
    component_metallurgy: Dict[str, int],
    customer_name: Optional[str],
) -> Dict[str, Any]:
    """Devuelve {family, confidence, rationale}.

    Heurísticas (cumulativas):
      H1 die_number prefix (M-#### Pàver/Modín, F-#### Fontime, R-#### Relem)
      H2 customer name pattern (automoción → galv, navale → inox)
      H3 component steel+coating distribution (DLC → ALUMINIUM, AlTiCrN → GALVANIZED/HSS)
      H4 fallback ALUMINIUM (más común histórico Páver)
    """
    rationale_parts = []
    candidates = {}

    die_number = (die.get("die_number") or "").upper()
    die_name = (die.get("die_name") or "").upper()
    cust = (customer_name or "").upper()

    # H3 — component metallurgy strongest signal
    for combo, n in component_metallurgy.items():
        if "DLC" in combo:
            candidates["ALUMINIUM"] = candidates.get("ALUMINIUM", 0) + n * 3
            rationale_parts.append(f"H3 DLC×{n} → ALUMINIUM")
        elif "ALTICRN" in combo or "AlTiCrN" in combo:
            candidates["GALVANIZED"] = candidates.get("GALVANIZED", 0) + n * 2
            candidates["HSS_DP"] = candidates.get("HSS_DP", 0) + n * 2
            rationale_parts.append(f"H3 AlTiCrN×{n} → GALVANIZED/HSS")
        elif "CRN" in combo:
            candidates["COPPER"] = candidates.get("COPPER", 0) + n * 1
            candidates["BRASS"] = candidates.get("BRASS", 0) + n * 1
            rationale_parts.append(f"H3 CrN×{n} → COPPER/BRASS")
        elif "TIALN" in combo or "TiAlN" in combo:
            candidates["STAINLESS"] = candidates.get("STAINLESS", 0) + n * 2
            candidates["HSS_DP"] = candidates.get("HSS_DP", 0) + n * 1
            rationale_parts.append(f"H3 TiAlN×{n} → STAINLESS/HSS")
        elif "TICN" in combo or "TiCN" in combo:
            candidates["CARBON_STEEL"] = candidates.get("CARBON_STEEL", 0) + n * 2
            rationale_parts.append(f"H3 TiCN×{n} → CARBON_STEEL")
        elif "TIN" in combo or "TiN" in combo:
            candidates["CARBON_STEEL"] = candidates.get("CARBON_STEEL", 0) + n * 2
            rationale_parts.append(f"H3 TiN×{n} → CARBON_STEEL")

    # H2 — customer
    if any(kw in cust for kw in ("AUTOMOTIVE", "AUTOMOCION", "MERCEDES", "BMW", "SEAT", "VOLKSWAGEN")):
        candidates["GALVANIZED"] = candidates.get("GALVANIZED", 0) + 5
        candidates["HSS_DP"] = candidates.get("HSS_DP", 0) + 3
        rationale_parts.append("H2 customer automoción → GALVANIZED/HSS")
    if "NAVAL" in cust or "MARINA" in cust:
        candidates["STAINLESS"] = candidates.get("STAINLESS", 0) + 5
        rationale_parts.append("H2 customer naval → STAINLESS")
    if "ELECTRIC" in cust or "ELECTRO" in cust:
        candidates["COPPER"] = candidates.get("COPPER", 0) + 3
        rationale_parts.append("H2 customer eléctrico → COPPER")

    # H1 — die_number patterns
    if die_number.startswith("M-"):
        candidates["CARBON_STEEL"] = candidates.get("CARBON_STEEL", 0) + 2
        rationale_parts.append("H1 M-#### → CARBON_STEEL (default Modín/Pàver)")
    if "INOX" in die_name or "AISI" in die_name:
        candidates["STAINLESS"] = candidates.get("STAINLESS", 0) + 4
        rationale_parts.append("H1 die_name menciona inox/AISI")
    if "ALU" in die_name or "ALUMINIO" in die_name:
        candidates["ALUMINIUM"] = candidates.get("ALUMINIUM", 0) + 4
        rationale_parts.append("H1 die_name menciona aluminio")

    # H4 fallback
    if not candidates:
        candidates["CARBON_STEEL"] = 1
        rationale_parts.append("H4 fallback CARBON_STEEL (sin pistas)")

    # Ganador
    winner = max(candidates.items(), key=lambda kv: kv[1])
    family, score = winner
    total = sum(candidates.values()) or 1
    confidence_pct = round((score / total) * 100, 1)

    return {
        "suggested_family": family,
        "confidence_pct": confidence_pct,
        "alternatives": ", ".join(f"{k}={v}" for k, v in sorted(candidates.items(), key=lambda kv: -kv[1])[:3]),
        "rationale": " | ".join(rationale_parts[:5]),
    }


def main() -> int:
    print(f"Conectando a PaverBD...")
    cn = pyodbc.connect(CONN_STR, timeout=15)
    cn.timeout = 60

    print("Detectando dies sin stamping_material_id...")
    dies = _fetch_dies_without_material(cn)
    print(f"  → {len(dies)} dies activos producción NORMAL sin material declarado.")

    if not dies:
        print("Nada que sugerir.")
        return 0

    OUTPUT_DIR.mkdir(parents=True, exist_ok=True)
    print(f"Escribiendo sugerencias → {OUTPUT_FILE}")

    with open(OUTPUT_FILE, "w", newline="", encoding="utf-8") as f:
        writer = csv.writer(f, delimiter=";")
        writer.writerow([
            "die_id", "die_number", "die_name", "customer_name",
            "suggested_family", "confidence_pct", "alternatives", "rationale",
            "die_created_at"
        ])

        for i, die in enumerate(dies, 1):
            die_id = str(die["id"])
            component_metal = _fetch_component_metallurgy(cn, die_id)
            customer_name = _fetch_customer_name(cn, die.get("customer_id"))
            suggestion = _suggest_family(die, component_metal, customer_name)

            writer.writerow([
                die_id,
                die.get("die_number") or "",
                die.get("die_name") or "",
                customer_name or "",
                suggestion["suggested_family"],
                suggestion["confidence_pct"],
                suggestion["alternatives"],
                suggestion["rationale"],
                die.get("created_at"),
            ])

            if i % 50 == 0:
                print(f"  procesados {i}/{len(dies)}...")

    print(f"\nCompleto. {len(dies)} sugerencias en {OUTPUT_FILE}")
    print("\nSiguiente paso: Director revisa CSV + acepta/edita + aplica:")
    print("  UPDATE engineering.dies SET stamping_material_id = ? WHERE id = ?")
    print("(NO se modifica BD desde este script)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
