#!/usr/bin/env bash
# OWASP ZAP baseline scan contra backend en running.
# Requiere docker. Uso: bash zap_baseline.sh http://localhost:8002
set -euo pipefail

TARGET="${1:-http://localhost:8002}"
REPORT="$(dirname "$0")/reports/zap_baseline_$(date +%Y%m%d_%H%M%S).html"
mkdir -p "$(dirname "$REPORT")"

echo "ZAP baseline scan → $TARGET"
docker run --rm --network host \
    -v "$(dirname "$REPORT")":/zap/wrk:rw \
    -t ghcr.io/zaproxy/zaproxy:stable \
    zap-baseline.py \
    -t "$TARGET" \
    -r "$(basename "$REPORT")" \
    -I

echo "Reporte: $REPORT"
