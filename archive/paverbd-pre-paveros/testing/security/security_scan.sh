#!/usr/bin/env bash
# Security scan local — ejecutar antes de cada release
# Uso: bash testing/security/security_scan.sh
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
REPORT_DIR="$ROOT/testing/security/reports"
mkdir -p "$REPORT_DIR"
TS=$(date +%Y%m%d_%H%M%S)

echo "═══ PaverBD Security Scan — $TS ═══"

echo "→ Bandit (SAST Python)"
bandit -r "$ROOT/backend/app" -ll -ii --skip B101,B601 \
    -f json -o "$REPORT_DIR/bandit_$TS.json" || echo "  (Bandit issues detectados — revisar)"

echo "→ pip-audit (dependencies)"
pip-audit -r "$ROOT/backend/requirements.txt" \
    --format json --output "$REPORT_DIR/pip_audit_$TS.json" || echo "  (vulnerable deps)"

echo "→ npm audit"
( cd "$ROOT/frontend" && npm audit --json > "$REPORT_DIR/npm_audit_$TS.json" || true )

echo "→ Semgrep OWASP Top 10"
semgrep --config p/owasp-top-ten --config p/python --config p/typescript \
    --config p/react --json --output "$REPORT_DIR/semgrep_$TS.json" "$ROOT" || true

echo "→ Trivy (filesystem)"
trivy fs --severity HIGH,CRITICAL --format json \
    --output "$REPORT_DIR/trivy_$TS.json" "$ROOT" || true

echo "→ Gitleaks (secretos commiteados)"
gitleaks detect --source "$ROOT" --report-format json \
    --report-path "$REPORT_DIR/gitleaks_$TS.json" --no-banner || echo "  (secretos detectados)"

echo ""
echo "═══ Resumen ═══"
ls -la "$REPORT_DIR" | tail -10

echo ""
echo "✓ Scan completado. Revisar reports en $REPORT_DIR"
