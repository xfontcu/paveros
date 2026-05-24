#!/bin/bash
# Haiku Test Runner — VERSIÓN CORREGIDA
# Problema original: paths Windows en bash causan problemas
# Solución: convertir a rutas Unix-style y simplificar

BACKEND_URL="http://127.0.0.1"
BACKEND_PORT="8012"
API_V1="${BACKEND_URL}:${BACKEND_PORT}/api/v1"

echo "========================================"
echo "HAIKU TEST RUNNER v1.1 (FIXED)"
echo "========================================"
echo ""

# Step 1: Get JWT Token
echo "[1/4] Obtaining JWT token..."
JWT_RESPONSE=$(curl -s -X POST "${API_V1}/auth/dev-login" \
  -H "Content-Type: application/json" \
  -d '{"email":"xfontcuberta@paver.es"}' 2>/dev/null)

JWT_TOKEN=$(echo "$JWT_RESPONSE" | python3 -c "import sys, json;
try:
    data = json.load(sys.stdin)
    print(data.get('access_token', ''))
except:
    print('')" 2>/dev/null)

if [ -z "$JWT_TOKEN" ]; then
  echo "ERROR: Could not obtain JWT token"
  echo "Response: $JWT_RESPONSE"
  exit 1
fi

TOKEN_SHORT="${JWT_TOKEN:0:20}..."
echo "OK - JWT obtained: $TOKEN_SHORT"
echo ""

# Step 2: Health Check
echo "[2/4] Backend health checks..."

# Liveness
LIVE=$(curl -s "${API_V1}/health/live" 2>/dev/null | python3 -c "import sys,json; print(json.load(sys.stdin).get('status','offline'))" 2>/dev/null)
if [ "$LIVE" = "alive" ]; then
  echo "✓ Liveness: alive"
else
  echo "✗ Liveness: failed"
  exit 1
fi

# Readiness
READY=$(curl -s -H "Authorization: Bearer $JWT_TOKEN" "${API_V1}/health/ready" 2>/dev/null | python3 -c "import sys,json; print(json.load(sys.stdin).get('status','offline'))" 2>/dev/null)
if [ "$READY" = "ready" ] || [ "$READY" = "degraded" ]; then
  echo "✓ Readiness: $READY"
else
  echo "✗ Readiness: failed"
  exit 1
fi

echo ""
echo "[3/4] Executing core tests..."
echo ""

TESTS_PASSED=0
TESTS_FAILED=0

# TEST 2.1: /health without auth
echo -n "TEST 2.1 (/health no auth): "
HTTP_CODE=$(curl -s -o /dev/null -w "%{http_code}" "${API_V1}/health" 2>/dev/null)
if [ "$HTTP_CODE" = "403" ]; then
  echo "PASS (403)"
  ((TESTS_PASSED++))
else
  echo "FAIL ($HTTP_CODE, expected 403)"
  ((TESTS_FAILED++))
fi

# TEST 2.2: /health with auth
echo -n "TEST 2.2 (/health with auth): "
HTTP_CODE=$(curl -s -o /dev/null -w "%{http_code}" -H "Authorization: Bearer $JWT_TOKEN" "${API_V1}/health" 2>/dev/null)
if [ "$HTTP_CODE" = "200" ]; then
  echo "PASS (200)"
  ((TESTS_PASSED++))
else
  echo "FAIL ($HTTP_CODE, expected 200)"
  ((TESTS_FAILED++))
fi

# TEST 2.3: /health/live (liveness)
echo -n "TEST 2.3 (/health/live): "
START=$(date +%s%N)
HTTP_CODE=$(curl -s -o /dev/null -w "%{http_code}" "${API_V1}/health/live" 2>/dev/null)
END=$(date +%s%N)
DURATION_MS=$(( (END - START) / 1000000 ))
if [ "$HTTP_CODE" = "200" ] && [ "$DURATION_MS" -lt "100" ]; then
  echo "PASS (200, ${DURATION_MS}ms)"
  ((TESTS_PASSED++))
else
  echo "FAIL ($HTTP_CODE, ${DURATION_MS}ms)"
  ((TESTS_FAILED++))
fi

# TEST 2.4: /health/ready
echo -n "TEST 2.4 (/health/ready): "
HTTP_CODE=$(curl -s -o /dev/null -w "%{http_code}" "${API_V1}/health/ready" 2>/dev/null)
if [ "$HTTP_CODE" = "200" ]; then
  echo "PASS (200)"
  ((TESTS_PASSED++))
else
  echo "FAIL ($HTTP_CODE)"
  ((TESTS_FAILED++))
fi

# TEST 2.5: /metrics without API key
echo -n "TEST 2.5 (/metrics no key): "
HTTP_CODE=$(curl -s -o /dev/null -w "%{http_code}" "${API_V1}/health/metrics" 2>/dev/null)
if [ "$HTTP_CODE" = "403" ]; then
  echo "PASS (403)"
  ((TESTS_PASSED++))
else
  echo "FAIL ($HTTP_CODE, expected 403)"
  ((TESTS_FAILED++))
fi

echo ""
echo "[4/4] Summary"
echo "========================================"
echo "Tests Passed: $TESTS_PASSED / 5"
echo "Tests Failed: $TESTS_FAILED / 5"
echo "========================================"

if [ $TESTS_FAILED -eq 0 ]; then
  echo "SUCCESS - All tests passed!"
  exit 0
else
  echo "FAILURE - Some tests failed"
  exit 1
fi
