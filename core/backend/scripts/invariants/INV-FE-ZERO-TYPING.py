"""INV-FE-ZERO-TYPING — Frontend Zero-Typing violations scanner (nightly).

Norma constitucional Pilar 2 Zero-Typing (feedback_zero_typing_constitutional,
Director 2026-05-16): empleados NUNCA escriben texto libre, solo seleccionan
desde tablas maestras / dropdown / QR / biometria / IoT.

Este INV:
  - Recorre F:\\PaverOS\\GrupoPaver\\core\\frontend\\src\\**\\*.tsx
  - Grep <Input ...> antd y <input type="text" ...> HTML nativo
  - Aplica las MISMAS exclusiones que la eslint rule paveros/no-text-input-zero-typing:
      1. type IN {password, number, date, datetime-local, email, file, checkbox,
         radio, search, hidden, color, range, time, tel, url, month, week}
      2. data-zerotyping-exempt="<razon>" presente
      3. // eslint-disable-next-line paveros/no-text-input-zero-typing en linea previa
      4. NO se valida Form.Item padre (limitacion regex sin AST). Si caso
         legitimo, anadir data-zerotyping-exempt="search-form-item".
  - Cuenta violations y compara con threshold parametrizable (default 50)

Salida JSON stdout:
{
  "checked_at": "2026-06-03T18:00:00Z",
  "scanned_files": 234,
  "violation_count": 217,
  "threshold": 50,
  "violations": 1,           # 0 = OK, 1 = FAIL
  "list_top20": [{"file": "src/pages/X.tsx", "line": 42, "snippet": "<Input ..>"}, ...],
  "exit_code": 1
}

Tambien INSERT en ai.fe_zero_typing_history si --persist-db (worker INV usa esta flag).

Exit codes: 0 si violation_count <= threshold, 1 sino.

Uso CI/nightly:
    python backend/scripts/invariants/INV-FE-ZERO-TYPING.py --threshold 50
    python backend/scripts/invariants/INV-FE-ZERO-TYPING.py --threshold 50 --persist-db
    python backend/scripts/invariants/INV-FE-ZERO-TYPING.py --verbose

Author: Sonnet Z06 (Sprint Pilar 2 Zero-Typing INFRA - guardarrail)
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
# scripts/invariants/INV-FE-ZERO-TYPING.py -> ../../ = backend/
_BACKEND_ROOT = _THIS.parent.parent.parent
# core/backend/ -> ../frontend/src
_FRONTEND_SRC = _BACKEND_ROOT.parent / "frontend" / "src"

# --- Patrones ---------------------------------------------------------------
# antd <Input ...>  (mayuscula, seguido espacio o /> o > o salto linea)
_ANTD_INPUT_RE = re.compile(r"<Input\b([^>]*?)/?>", re.DOTALL)
# <input type="text" ...>  HTML nativo
_HTML_INPUT_RE = re.compile(r"<input\b([^>]*?)/?>", re.DOTALL)

# Atributo type="xxx"
_TYPE_ATTR_RE = re.compile(r"""\btype\s*=\s*["']([^"']+)["']""")
# data-zerotyping-exempt="xxx"
_EXEMPT_ATTR_RE = re.compile(r"""data-zerotyping-exempt\s*=\s*["']([^"']+)["']""")

# Tipos NO texto libre (whitelist mismas que eslint rule)
_ALLOWED_TYPES = {
    "password", "number", "date", "datetime-local", "email", "file",
    "checkbox", "radio", "search", "hidden", "color", "range", "time",
    "tel", "url", "month", "week",
}

# Comentario disable en linea previa (ESLint estandar)
_DISABLE_COMMENT_RE = re.compile(
    r"//\s*eslint-disable-next-line\s+paveros/no-text-input-zero-typing"
)


def _is_exempt(match_text: str, prev_line: str, is_antd: bool) -> bool:
    """Aplica las 4 reglas excepcion.

    Fix Sonnet P1-A 2026-06-03: el ramo `type="text"` y antd-no-text devolvian
    return False inmediato saltandose la check 2 (data-zerotyping-exempt) y la
    check 3 (eslint-disable-next-line), contradiciendo el docstring del modulo.
    Ahora type="text" no devuelve False directo, sino que sigue evaluando las
    reglas 2 y 3 (mismo comportamiento que `data-zerotyping-exempt` esperado).
    """
    # 1) type allowed
    m = _TYPE_ATTR_RE.search(match_text)
    if m:
        t = m.group(1).strip().lower()
        if t in _ALLOWED_TYPES:
            return True
        # type custom no-text (antd) o type="text" explicito:
        # NO retornar False aqui — seguir a chequear reglas 2 y 3.
    else:
        # No hay type=
        # <input> sin type es ambiguo (default texto pero usuario podria intentar)
        # decision: para <input> nativo SIN type, NO disparar (ambiguo)
        if not is_antd:
            return True
        # <Input> antd sin type: default es text -> NO exempt
        # (continuar a chequear data-zerotyping-exempt)

    # 2) data-zerotyping-exempt presente
    if _EXEMPT_ATTR_RE.search(match_text):
        return True

    # 3) Comentario disable en linea previa
    if _DISABLE_COMMENT_RE.search(prev_line):
        return True

    return False


def _scan_file(path: Path) -> list[dict]:
    """Devuelve lista de violations para 1 fichero."""
    try:
        content = path.read_text(encoding="utf-8")
    except (OSError, UnicodeDecodeError):
        return []
    lines = content.splitlines()
    violations: list[dict] = []

    # Map char-offset -> line number (1-based) y prev line
    def char_to_line(offset: int) -> int:
        return content.count("\n", 0, offset) + 1

    for is_antd, regex in ((True, _ANTD_INPUT_RE), (False, _HTML_INPUT_RE)):
        for m in regex.finditer(content):
            full = m.group(0)
            line_no = char_to_line(m.start())
            prev_line = lines[line_no - 2] if line_no >= 2 else ""
            if _is_exempt(full, prev_line, is_antd):
                continue
            snippet = full.strip().replace("\n", " ")[:140]
            violations.append({
                "file": str(path.relative_to(_FRONTEND_SRC.parent)),
                "line": line_no,
                "snippet": snippet,
                "kind": "antd" if is_antd else "html",
            })
    return violations


def scan(threshold: int) -> dict:
    if not _FRONTEND_SRC.exists():
        return {
            "checked_at": datetime.now(timezone.utc).isoformat(),
            "error": f"frontend src no existe: {_FRONTEND_SRC}",
            "scanned_files": 0,
            "violation_count": 0,
            "threshold": threshold,
            "violations": 1,
            "list_top20": [],
            "exit_code": 1,
        }

    all_violations: list[dict] = []
    scanned = 0
    for tsx in _FRONTEND_SRC.rglob("*.tsx"):
        # Ignorar carpetas de tests y mocks (no production code)
        rel_parts = set(tsx.relative_to(_FRONTEND_SRC).parts)
        if rel_parts & {"__tests__", "test", "tests", "mocks", "__mocks__"}:
            continue
        scanned += 1
        all_violations.extend(_scan_file(tsx))

    count = len(all_violations)
    result = {
        "checked_at": datetime.now(timezone.utc).isoformat(),
        "scanned_files": scanned,
        "violation_count": count,
        "threshold": threshold,
        "violations": 1 if count > threshold else 0,
        "list_top20": all_violations[:20],
        "exit_code": 1 if count > threshold else 0,
    }
    return result


def _persist_db(result: dict) -> None:
    """INSERT en ai.fe_zero_typing_history (solo si V713 aplicada).

    Worker INV usa esta flag. Si BD no disponible o tabla no existe, log warn
    y continua (no rompe el run del INV).
    """
    try:
        # Permitir ejecucion directa (sin -m)
        if str(_BACKEND_ROOT) not in sys.path:
            sys.path.insert(0, str(_BACKEND_ROOT))
        from app.database import db  # type: ignore
    except Exception as e:  # noqa: BLE001
        sys.stderr.write(f"[WARN] persist-db skip: no se pudo importar app.database ({e})\n")
        return

    try:
        db.execute_non_query(
            "INSERT INTO ai.fe_zero_typing_history "
            "(violation_count, threshold, violations_list, scanned_files) "
            "VALUES (?, ?, ?, ?)",
            (
                result["violation_count"],
                result["threshold"],
                json.dumps(result["list_top20"], ensure_ascii=False),
                result["scanned_files"],
            ),
        )
    except Exception as e:  # noqa: BLE001
        sys.stderr.write(f"[WARN] persist-db falla (tabla ai.fe_zero_typing_history no existe?): {e}\n")


def main() -> int:
    p = argparse.ArgumentParser(description="INV-FE-ZERO-TYPING scanner")
    p.add_argument("--threshold", type=int, default=50,
                   help="violations > threshold => fail (default 50)")
    p.add_argument("--persist-db", action="store_true",
                   help="INSERT en ai.fe_zero_typing_history (requiere V713 aplicada)")
    p.add_argument("--verbose", action="store_true",
                   help="imprimir top20 detallado")
    args = p.parse_args()

    result = scan(args.threshold)

    # JSON principal a stdout (worker INV parsea esto)
    print(json.dumps(result, ensure_ascii=False, indent=2))

    if args.verbose and result.get("list_top20"):
        sys.stderr.write("\nTOP 20 violations:\n")
        for v in result["list_top20"]:
            sys.stderr.write(f"  {v['file']}:{v['line']}  [{v['kind']}]  {v['snippet']}\n")

    if args.persist_db:
        _persist_db(result)

    return int(result["exit_code"])


if __name__ == "__main__":
    sys.exit(main())
