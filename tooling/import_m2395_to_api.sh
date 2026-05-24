#!/bin/bash
# Importar M-2395 a PaverBD via API VISI Import
# Uso: bash import_m2395_to_api.sh

set -e

BACKEND_URL="http://127.0.0.1:8002"
API_V1="${BACKEND_URL}/api/v1"
JSON_FILE="F:/PaverBD/production/imports/m2395_visi_import.json"

echo "=============================================="
echo "M-2395 VISI Import via API"
echo "=============================================="

# Step 1: Obtener JWT token
echo ""
echo "[1/3] Obteniendo JWT token..."
JWT_RESPONSE=$(curl -s -X POST "${API_V1}/auth/dev-login" \
  -H "Content-Type: application/json" \
  -d '{"email":"xfontcuberta@paver.es"}')

JWT_TOKEN=$(echo "$JWT_RESPONSE" | python3 -c "import sys, json; print(json.load(sys.stdin)['access_token'])" 2>/dev/null || echo "")

if [ -z "$JWT_TOKEN" ]; then
  echo "ERROR: No se pudo obtener JWT token"
  exit 1
fi

echo "OK - JWT obtenido"

# Step 2: Verificar backend alive
echo ""
echo "[2/3] Verificando backend..."
LIVENESS=$(curl -s "${API_V1}/health/live" | python3 -c "import sys,json; print(json.load(sys.stdin).get('status','error'))" 2>/dev/null)
if [ "$LIVENESS" != "alive" ]; then
  echo "ERROR: Backend no responde"
  exit 1
fi
echo "OK - Backend vivo"

# Step 3: Importar M-2395
echo ""
echo "[3/3] Importando M-2395..."

IMPORT_RESPONSE=$(curl -s -w "\n%{http_code}" -X POST "${API_V1}/engineering/visi_import" \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer $JWT_TOKEN" \
  -d @"$JSON_FILE")

HTTP_CODE=$(echo "$IMPORT_RESPONSE" | tail -1)
BODY=$(echo "$IMPORT_RESPONSE" | head -n -1)

echo "HTTP Code: $HTTP_CODE"
echo ""
echo "Response:"
echo "$BODY" | python3 -m json.tool 2>/dev/null || echo "$BODY"

if [ "$HTTP_CODE" = "201" ]; then
  echo ""
  echo "=============================================="
  echo "SUCCESS - M-2395 importado correctamente"
  echo "=============================================="
  exit 0
elif [ "$HTTP_CODE" = "400" ]; then
  echo ""
  echo "ERROR - Datos inválidos (400)"
  exit 1
elif [ "$HTTP_CODE" = "403" ]; then
  echo ""
  echo "ERROR - Acceso denegado (403)"
  exit 1
else
  echo ""
  echo "ERROR - HTTP $HTTP_CODE"
  exit 1
fi
