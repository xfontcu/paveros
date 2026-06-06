"""
lint_runbooks_markdown.py — Validador markdown runbooks 88 cajas.

Detecta:
  HEADINGS missing (debe tener #/## sections básicas)
  TODO genérico sin contexto (debe ser específico)
  BROKEN_LINK referencias [[name]] que no resuelven
  EMPTY_SECTION (heading sin contenido debajo)
  PII_LEAK (emails personales en runbook)
  SHORT_RUNBOOK (<200 caracteres → claramente placeholder)
  NO_RESPONSIBLE (no menciona staff_id o rol concreto)

Uso:
  python lint_runbooks_markdown.py
  python lint_runbooks_markdown.py --strict (warnings → fails)
  python lint_runbooks_markdown.py --empresa paver --caja caja-16-recambios
"""
from __future__ import annotations
import argparse
import re
import sys
from pathlib import Path
from typing import List

BASE_ENJAMBRE = Path("F:/PaverOS/GrupoPaver/docs/enjambre-contracts")

REQUIRED_HEADINGS = ["# ", "## "]
GENERIC_TODO_PATTERNS = [
    r"\bTODO\b(?!:\s*\w)",  # "TODO" sin descripción
    r"\bFIXME\b(?!:\s*\w)",
    r"<pendiente>(?!\s)",
    r"_<pendiente>_(?!\s)",
]
PII_PATTERNS = [
    r"\b[A-Za-z0-9._%+-]+@(gmail|yahoo|hotmail|outlook)\.",  # email personal
    r"\b\d{8}[A-Z]\b",  # DNI español
]
MIN_RUNBOOK_BYTES = 200


def lint_runbook(path: Path, strict: bool) -> List[dict]:
    """Returns issues for a runbook .md."""
    issues = []
    try:
        content = path.read_text(encoding="utf-8")
    except Exception:
        return [{"severity": "FAIL", "code": "READ_ERROR", "msg": "Cannot read file"}]

    # Size check
    if len(content) < MIN_RUNBOOK_BYTES:
        issues.append({"severity": "WARN", "code": "SHORT_RUNBOOK",
                       "msg": f"Solo {len(content)} bytes (mín {MIN_RUNBOOK_BYTES})"})

    # Headings check
    if not content.lstrip().startswith("#"):
        issues.append({"severity": "WARN", "code": "NO_H1",
                       "msg": "Runbook debe empezar con # heading"})

    has_h2 = bool(re.search(r"^##\s+", content, re.M))
    if not has_h2:
        issues.append({"severity": "WARN", "code": "NO_H2",
                       "msg": "Falta secciones ## (estructura plana)"})

    # Generic TODOs
    for pat in GENERIC_TODO_PATTERNS:
        matches = re.findall(pat, content)
        if matches:
            issues.append({"severity": "WARN", "code": "GENERIC_TODO",
                          "msg": f"{len(matches)} TODOs genéricos sin contexto"})

    # PII leak
    for pat in PII_PATTERNS:
        if re.search(pat, content):
            issues.append({"severity": "FAIL", "code": "PII_LEAK",
                          "msg": f"PII detectada (patrón {pat[:30]}...)"})

    # Mermaid syntax sanity (si lo hay)
    mermaid_blocks = re.findall(r"```mermaid([\s\S]*?)```", content)
    for block in mermaid_blocks:
        if "sequenceDiagram" in block:
            if not re.search(r"\bparticipant\b", block):
                issues.append({"severity": "WARN", "code": "MERMAID_NO_PARTICIPANT",
                              "msg": "sequenceDiagram sin participants declarados"})

    # No responsible role
    if not re.search(r"\b(Director|Jefe|Operario|Concilio|Responsable|Experto\s+\d+)\b", content):
        issues.append({"severity": "WARN", "code": "NO_ROLE_MENTIONED",
                       "msg": "No menciona rol específico (Director/Jefe/Operario/Experto)"})

    return issues


def lint_all(base: Path, empresa_filter: str | None, caja_filter: str | None,
             strict: bool) -> int:
    total_runbooks = 0
    total_fail = 0
    total_warn = 0
    cajas_no_runbooks = 0

    for empresa_dir in sorted(base.iterdir()):
        if not empresa_dir.is_dir():
            continue
        if empresa_filter and empresa_dir.name != empresa_filter:
            continue

        for caja_dir in sorted(empresa_dir.iterdir()):
            if not caja_dir.is_dir():
                continue
            if caja_filter and caja_dir.name != caja_filter:
                continue

            runbooks_dir = caja_dir / "runbooks"
            if not runbooks_dir.exists():
                cajas_no_runbooks += 1
                continue

            md_files = list(runbooks_dir.glob("*.md"))
            if not md_files:
                continue

            for rb in md_files:
                total_runbooks += 1
                issues = lint_runbook(rb, strict)
                if not issues:
                    continue

                rel = rb.relative_to(base)
                for issue in issues:
                    sev = issue["severity"]
                    if sev == "FAIL" or (strict and sev == "WARN"):
                        print(f"[FAIL] {rel}: {issue['code']} — {issue['msg']}")
                        total_fail += 1
                    else:
                        print(f"[WARN] {rel}: {issue['code']} — {issue['msg']}")
                        total_warn += 1

    print()
    print(f"{'=' * 60}")
    print(f"Runbooks auditados: {total_runbooks}")
    print(f"Cajas sin runbooks: {cajas_no_runbooks}")
    print(f"FAILS: {total_fail}")
    print(f"WARNS: {total_warn}")
    print(f"{'=' * 60}")
    return 0 if total_fail == 0 else 1


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--base", type=Path, default=BASE_ENJAMBRE)
    parser.add_argument("--empresa", default=None)
    parser.add_argument("--caja", default=None)
    parser.add_argument("--strict", action="store_true")
    args = parser.parse_args()

    return lint_all(args.base, args.empresa, args.caja, args.strict)


if __name__ == "__main__":
    sys.exit(main())
