"""INV-DEUDA-TECNICA - Pilar 12 Cero Parches scanner (nightly).

Norma constitucional Pilar 12 Cero Parches (feedback_cero_parches,
Director 2026-05-19 PERMANENTE): solucion de raiz siempre, bug nuevo se
arregla en el hilo actual antes de avanzar.

Este INV:
  - Recorre F:\\PaverOS\\GrupoPaver\\core\\backend\\app\\**\\*.py
  - Recorre F:\\PaverOS\\GrupoPaver\\core\\frontend\\src\\**\\*.{ts,tsx}
  - Recorre F:\\PaverOS\\GrupoPaver\\core\\database\\migrations\\V*.sql (NO archive/)
  - Grep TODO|HACK|FIXME|XXX (palabras estrictas con word boundary)
  - Categoriza cada ocurrencia segun reglas heuristicas:
      * EXEMPT: en docstring template (main_example.py, endpoints_example_integration.py,
                dependencies_rls.py), comentario doc, placeholder UI ("EPI-XXX", "PO-XXX"),
                palabra "TODO" castellano (precedida de "ve "|"hash cubre "|"si "|"todo el "),
                comentario historico (JSDoc explicacion bug pasado)
      * VALIDO: referencia explicita a ADR/ticket/Sprint/Vxxx (futuro definido)
      * REAL:   sin substitute definido, refactor needed
  - Cuenta DEUDA REAL y compara con threshold (default 20)

Salida JSON stdout:
{
  "checked_at": "2026-06-03T18:00:00Z",
  "scanned_files": 234,
  "total_count": 70,
  "deuda_real_count": 12,
  "backend_count": 3,
  "frontend_count": 2,
  "sql_count": 1,
  "threshold": 20,
  "violations": 0,           # 0 = OK (deuda_real <= threshold), 1 = FAIL
  "top20": [{"file": "...", "line": 42, "type": "TODO", "categoria": "REAL", "snippet": "..."}],
  "exit_code": 0
}

Tambien INSERT en ai.deuda_tecnica_history si --persist-db (worker INV usa esta flag).

Exit codes: 0 si deuda_real_count <= threshold, 1 sino.

Uso CI/nightly:
    python backend/scripts/invariants/INV-DEUDA-TECNICA.py --threshold 20
    python backend/scripts/invariants/INV-DEUDA-TECNICA.py --threshold 20 --persist-db
    python backend/scripts/invariants/INV-DEUDA-TECNICA.py --verbose

Author: Sonnet P1-C (Sprint Pilar 12 Cero Parches INFRA - guardarrail)
Date: 2026-06-03
"""
from __future__ import annotations

import argparse
import json
import re
import sys
from datetime import datetime, timezone
from pathlib import Path

# --- Paths -------------------------------------------------------------------
_THIS = Path(__file__).resolve()
# scripts/invariants/INV-DEUDA-TECNICA.py -> ../../ = backend/
_BACKEND_ROOT = _THIS.parent.parent.parent
_CORE_ROOT = _BACKEND_ROOT.parent  # core/
_BACKEND_APP = _BACKEND_ROOT / "app"
_FRONTEND_SRC = _CORE_ROOT / "frontend" / "src"
_DB_MIGRATIONS = _CORE_ROOT / "database" / "migrations"

# --- Patrones ---------------------------------------------------------------
# TODO/HACK/FIXME/XXX con word boundary estricto
_DEUDA_RE = re.compile(r"\b(TODO|HACK|FIXME|XXX)\b")

# --- Patrones EXEMPT heuristicos --------------------------------------------
# 1) Templates documentacion (no codigo prod)
_EXEMPT_FILES = {
    "app/main_example.py",
    "app/api/endpoints_example_integration.py",
    "app/api/dependencies_rls.py",
}

# 2) Placeholder UI tipico (EPI-XXX, PO-2026-XXX, SUP-XXX)
_PLACEHOLDER_UI_RE = re.compile(
    r"""placeholder\s*[=:]\s*["'][^"']*-XXX[^"']*["']""",
    re.IGNORECASE,
)

# 3) "TODO" palabra castellano (no marca-deuda)
#    Patron: precedida por "ve ", "hash cubre ", "si ", "todo el ", "AHORA <X> cataloga "
#    o seguida de " VERDE", " staff", " el payload", " (sin ", " la "
_TODO_CASTELLANO_PATTERNS = [
    r"\bve\s+TODO\b",
    r"\bcubre\s+TODO\b",
    r"\bSi\s+TODO\s+VERDE\b",
    r"\bcataloga\s+TODO\b",
    r"\bTODO\s+el\s+payload",
    r"\bTODO\s+passed",
    r"\bmostraba\s+TODO\b",
    r"\ben\s+lugar\s+de\s+TODO\b",
    r"\bveía\s+TODO\b",
    r"\bve\s+0?\s*rows?\s+en\s+lugar\s+de\s+TODO\b",
]
_TODO_CASTELLANO_RE = re.compile("|".join(_TODO_CASTELLANO_PATTERNS), re.IGNORECASE)

# Pilar 2 ZeroTyping comments => EXEMPT (cubierto por INV-FE-ZERO-TYPING separado)
_ZEROTYPING_COMMENT_RE = re.compile(r"TODO\s+ZeroTyping", re.IGNORECASE)

# --- Patrones VALIDO --------------------------------------------------------
# Referencia explicita a ADR/Vxxx/Sprint/ticket
_VALIDO_PATTERNS = [
    r"\bADR-\d{2,3}\b",
    r"\bV\d{3,4}\b(?!\s*VERDE)",  # V713, V714, etc. (no "VERDE" castellano)
    r"\bSprint\s+\d",
    r"\bP[01]-[A-D]\b",  # P0-A, P1-D etc Sprint refs
    r"\bcuando\s+(exista|se\s+cree|esté|este|los\s+componentes|migren|este\s+disponible)",
    r"\bcuando\s+/[a-z/]+",  # "cuando /paveros/companies" etc
    r"\bfuture\s+feature\b",
    r"\bQ[1-4]\s+202[6-9]",
    r"\bfuturo\b",
    r"@dnd-kit",
    r"html5-qrcode",
    r"\bPilar\s+\d",  # Pilar 2/12 epica
    r"\bpr[oó]xima\s+(migraci[oó]n|sesi[oó]n|sprint)",
    r"\bproximo\s+(sprint|Q[1-4])",
]
_VALIDO_RE = re.compile("|".join(_VALIDO_PATTERNS), re.IGNORECASE)


def _categorize(file_rel: str, line_text: str, prev_line: str, next_line: str) -> str:
    """Categoriza una ocurrencia TODO/HACK/FIXME.

    Returns: 'EXEMPT' | 'VALIDO' | 'REAL'
    """
    # 1) Files template => EXEMPT
    file_norm = file_rel.replace("\\", "/")
    for exempt_path in _EXEMPT_FILES:
        if file_norm.endswith(exempt_path):
            return "EXEMPT"

    # 2) Placeholder UI (XXX en "EPI-XXX")
    if _PLACEHOLDER_UI_RE.search(line_text):
        return "EXEMPT"

    # 3) TODO castellano (palabra natural)
    if _TODO_CASTELLANO_RE.search(line_text):
        return "EXEMPT"

    # 3b) TODO ZeroTyping comments (cubierto INV-FE-ZERO-TYPING separado)
    if _ZEROTYPING_COMMENT_RE.search(line_text):
        return "EXEMPT"

    # 3c) Self-reference INV scanner (V715, INV-DEUDA-TECNICA.py contienen
    #     literales "TODO/HACK/FIXME" como parte de descripcion - no son deuda)
    if file_norm.endswith("V715_inv_deuda_tecnica.sql"):
        return "EXEMPT"
    if "INV-DEUDA-TECNICA.py" in file_norm:
        return "EXEMPT"

    # 3d) Castellano "en TODO el/la <noun>" (suma total de X en TODO el die)
    if re.search(r"\ben\s+TODO\s+(el|la|los|las)\s+", line_text, re.IGNORECASE):
        return "EXEMPT"

    # 4) [TODO] o "TODO" registro audit (V577 N'TODO REGISTRADO', V418 historico)
    if "TODO REGISTRADO" in line_text or "[TODO]" in line_text:
        return "EXEMPT"

    # 5) Cero parches meta-comment (V425 "Cero parches: migracion real, no TODO")
    if "no TODO" in line_text or "no comentario" in line_text:
        return "EXEMPT"

    # 6) Referencia explicita a Vxxx/ADR/Sprint => VALIDO
    if _VALIDO_RE.search(line_text):
        return "VALIDO"

    # 7) Mock + endpoint backend pendiente => REAL (deuda)
    if "mock" in line_text.lower() and "endpoint" in line_text.lower():
        return "REAL"
    if "endpoint" in line_text.lower() and ("missing" in line_text.lower() or "no existe" in line_text.lower()):
        return "REAL"

    # 8) Cache/refactor sin ticket => REAL
    if any(kw in line_text.lower() for kw in ["implementar cache", "refactor mover", "rate_limit"]):
        return "REAL"

    # 9) Password placeholder Director-action => REAL (compliance)
    if "password placeholder" in line_text.lower() or "TODO Director" in line_text:
        return "REAL"

    # 10) Default: si no hay referencia explicita Vxxx => REAL (sin substitute)
    return "REAL"


def _scan_file(path: Path, root: Path) -> list[dict]:
    """Devuelve lista de ocurrencias en 1 fichero."""
    try:
        content = path.read_text(encoding="utf-8")
    except (OSError, UnicodeDecodeError):
        return []
    lines = content.splitlines()
    results: list[dict] = []
    rel = str(path.relative_to(root))

    for idx, line in enumerate(lines, start=1):
        for m in _DEUDA_RE.finditer(line):
            tipo = m.group(1)
            prev_line = lines[idx - 2] if idx >= 2 else ""
            next_line = lines[idx] if idx < len(lines) else ""
            categoria = _categorize(rel, line, prev_line, next_line)
            snippet = line.strip()[:160]
            results.append({
                "file": rel,
                "line": idx,
                "type": tipo,
                "categoria": categoria,
                "snippet": snippet,
            })
    return results


def scan(threshold: int) -> dict:
    all_results: list[dict] = []
    scanned = 0

    # Backend Python (app/)
    backend_results: list[dict] = []
    if _BACKEND_APP.exists():
        for py in _BACKEND_APP.rglob("*.py"):
            rel_parts = set(py.relative_to(_BACKEND_APP).parts)
            if rel_parts & {"__pycache__", "tests", "__tests__"}:
                continue
            scanned += 1
            backend_results.extend(_scan_file(py, _CORE_ROOT))

    # Frontend (src/)
    frontend_results: list[dict] = []
    if _FRONTEND_SRC.exists():
        for ts in list(_FRONTEND_SRC.rglob("*.tsx")) + list(_FRONTEND_SRC.rglob("*.ts")):
            rel_parts = set(ts.relative_to(_FRONTEND_SRC).parts)
            if rel_parts & {"__tests__", "test", "tests", "mocks", "__mocks__", "node_modules"}:
                continue
            scanned += 1
            frontend_results.extend(_scan_file(ts, _CORE_ROOT))

    # SQL active (NO archive/)
    sql_results: list[dict] = []
    if _DB_MIGRATIONS.exists():
        for sql in _DB_MIGRATIONS.glob("V*.sql"):
            scanned += 1
            sql_results.extend(_scan_file(sql, _CORE_ROOT))

    all_results = backend_results + frontend_results + sql_results

    # Counts por categoria
    real_results = [r for r in all_results if r["categoria"] == "REAL"]
    backend_real = sum(1 for r in backend_results if r["categoria"] == "REAL")
    frontend_real = sum(1 for r in frontend_results if r["categoria"] == "REAL")
    sql_real = sum(1 for r in sql_results if r["categoria"] == "REAL")

    total = len(all_results)
    real_count = len(real_results)

    result = {
        "checked_at": datetime.now(timezone.utc).isoformat(),
        "scanned_files": scanned,
        "total_count": total,
        "deuda_real_count": real_count,
        "backend_count": backend_real,
        "frontend_count": frontend_real,
        "sql_count": sql_real,
        "threshold": threshold,
        "violations": 1 if real_count > threshold else 0,
        "top20": real_results[:20],
        "exit_code": 1 if real_count > threshold else 0,
    }
    return result


def _persist_db(result: dict) -> None:
    """INSERT en ai.deuda_tecnica_history (solo si V715 aplicada).

    Worker INV usa esta flag. Si BD no disponible o tabla no existe, log warn
    y continua (no rompe el run del INV).
    """
    try:
        if str(_BACKEND_ROOT) not in sys.path:
            sys.path.insert(0, str(_BACKEND_ROOT))
        from app.database import db  # type: ignore
    except Exception as e:  # noqa: BLE001
        sys.stderr.write(f"[WARN] persist-db skip: no se pudo importar app.database ({e})\n")
        return

    try:
        db.execute_non_query(
            "INSERT INTO ai.deuda_tecnica_history "
            "(deuda_real_count, total_count, threshold, top20_json, scanned_files, "
            " backend_count, frontend_count, sql_count) "
            "VALUES (?, ?, ?, ?, ?, ?, ?, ?)",
            (
                result["deuda_real_count"],
                result["total_count"],
                result["threshold"],
                json.dumps(result["top20"], ensure_ascii=False),
                result["scanned_files"],
                result["backend_count"],
                result["frontend_count"],
                result["sql_count"],
            ),
        )
    except Exception as e:  # noqa: BLE001
        sys.stderr.write(
            f"[WARN] persist-db falla (tabla ai.deuda_tecnica_history no existe?): {e}\n"
        )


def main() -> int:
    p = argparse.ArgumentParser(description="INV-DEUDA-TECNICA scanner (Pilar 12 Cero Parches)")
    p.add_argument("--threshold", type=int, default=20,
                   help="deuda_real_count > threshold => fail (default 20)")
    p.add_argument("--persist-db", action="store_true",
                   help="INSERT en ai.deuda_tecnica_history (requiere V715 aplicada)")
    p.add_argument("--verbose", action="store_true",
                   help="imprimir top20 REAL detallado")
    args = p.parse_args()

    result = scan(args.threshold)

    print(json.dumps(result, ensure_ascii=False, indent=2))

    if args.verbose and result.get("top20"):
        sys.stderr.write("\nTOP 20 DEUDA REAL:\n")
        for v in result["top20"]:
            sys.stderr.write(f"  {v['file']}:{v['line']}  [{v['type']}]  {v['snippet']}\n")

    if args.persist_db:
        _persist_db(result)

    return int(result["exit_code"])


if __name__ == "__main__":
    sys.exit(main())
