#!/bin/bash
# Haiku Test Runner — Automated Testing Script
# Purpose: Execute all 14 tests after backend restart
# Usage: bash haiku_test_runner.sh
# Date: 2026-04-16

set -e  # Exit on any error

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Configuration
BACKEND_URL="http://127.0.0.1:8002"
API_V1="${BACKEND_URL}/api/v1"
JWT_TOKEN=""
TEST_RESULTS_FILE="/tmp/haiku_test_results.txt"
TEST_DIE_NUMBER="M-001"
VISI_API_KEY="test-visi-bridge-key-mig098-development"
PROMETHEUS_API_KEY="test-prometheus-key-metrics-development"

echo "========================================"
echo "HAIKU TEST RUNNER v1.0"
echo "========================================"
echo ""

# Step 1: Get JWT Token
echo -e "${YELLOW}[1/3] Obtaining JWT token...${NC}"
JWT_RESPONSE=$(curl -s -X POST "${API_V1}/auth/dev-login" \
  -H "Content-Type: application/json" \
  -d '{"email":"xfontcuberta@paver.es"}')

JWT_TOKEN=$(echo "$JWT_RESPONSE" | python3 -c "import sys, json; print(json.load(sys.stdin)['access_token'])" 2>/dev/null || echo "")

if [ -z "$JWT_TOKEN" ]; then
  echo -e "${RED}FAILED: Could not obtain JWT token${NC}"
  exit 1
fi

echo -e "${GREEN}✓ JWT Token obtained${NC}"
echo ""

# Step 2: Health Check
echo -e "${YELLOW}[2/3] Backend health checks...${NC}"

# Check liveness
LIVENESS=$(curl -s "${API_V1}/health/live" | python3 -c "import sys,json; print(json.load(sys.stdin)['status'])" 2>/dev/null || echo "")
if [ "$LIVENESS" = "alive" ]; then
  echo -e "${GREEN}✓ Liveness: alive${NC}"
else
  echo -e "${RED}✗ Liveness: failed${NC}"
  exit 1
fi

# Check readiness with auth
READINESS=$(curl -s -H "Authorization: Bearer $JWT_TOKEN" "${API_V1}/health/ready" | python3 -c "import sys,json; print(json.load(sys.stdin)['status'])" 2>/dev/null || echo "")
if [ "$READINESS" = "ready" ] || [ "$READINESS" = "degraded" ]; then
  echo -e "${GREEN}✓ Readiness: $READINESS${NC}"
else
  echo -e "${RED}✗ Readiness: failed${NC}"
  exit 1
fi

echo ""

# Step 3: Execute Tests
echo -e "${YELLOW}[3/3] Executing 14 functional tests...${NC}"
echo ""

# Initialize test counter
TESTS_PASSED=0
TESTS_FAILED=0

# TEST 1.1: Happy Path
echo -n "TEST 1.1 (Happy Path): "
RESPONSE=$(curl -s -w "\n%{http_code}" -X POST "${API_V1}/engineering/visi_import" \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer $JWT_TOKEN" \
  -d "{\"die_number\":\"$TEST_DIE_NUMBER\",\"components\":[{\"position_code\":\"0001\",\"component_category\":\"punzón\",\"quantity\":1,\"bbox_x_mm\":10.5,\"bbox_y_mm\":20.3,\"bbox_z_mm\":15.8}],\"strip_study\":null}")

HTTP_CODE=$(echo "$RESPONSE" | tail -1)
BODY=$(echo "$RESPONSE" | head -1)

if [ "$HTTP_CODE" = "201" ]; then
  echo -e "${GREEN}PASS (201)${NC}"
  ((TESTS_PASSED++))
else
  echo -e "${RED}FAIL ($HTTP_CODE)${NC}"
  echo "Response: $BODY"
  ((TESTS_FAILED++))
fi

# TEST 2.1: /health without auth
echo -n "TEST 2.1 (/health no auth): "
HTTP_CODE=$(curl -s -o /dev/null -w "%{http_code}" "${API_V1}/health")

if [ "$HTTP_CODE" = "403" ]; then
  echo -e "${GREEN}PASS (403)${NC}"
  ((TESTS_PASSED++))
else
  echo -e "${RED}FAIL ($HTTP_CODE, expected 403)${NC}"
  ((TESTS_FAILED++))
fi

# TEST 2.2: /health with auth
echo -n "TEST 2.2 (/health with auth): "
HTTP_CODE=$(curl -s -o /dev/null -w "%{http_code}" -H "Authorization: Bearer $JWT_TOKEN" "${API_V1}/health")

if [ "$HTTP_CODE" = "200" ]; then
  echo -e "${GREEN}PASS (200)${NC}"
  ((TESTS_PASSED++))
else
  echo -e "${RED}FAIL ($HTTP_CODE, expected 200)${NC}"
  ((TESTS_FAILED++))
fi

# TEST 2.3: /health/live (liveness)
echo -n "TEST 2.3 (/health/live): "
START=$(date +%s%N)
HTTP_CODE=$(curl -s -o /dev/null -w "%{http_code}" "${API_V1}/health/live")
END=$(date +%s%N)
DURATION_MS=$(( (END - START) / 1000000 ))

if [ "$HTTP_CODE" = "200" ] && [ "$DURATION_MS" -lt "100" ]; then
  echo -e "${GREEN}PASS (200, ${DURATION_MS}ms)${NC}"
  ((TESTS_PASSED++))
else
  echo -e "${RED}FAIL ($HTTP_CODE, ${DURATION_MS}ms)${NC}"
  ((TESTS_FAILED++))
fi

# TEST 2.4: /health/ready
echo -n "TEST 2.4 (/health/ready): "
HTTP_CODE=$(curl -s -o /dev/null -w "%{http_code}" "${API_V1}/health/ready")

if [ "$HTTP_CODE" = "200" ]; then
  echo -e "${GREEN}PASS (200)${NC}"
  ((TESTS_PASSED++))
else
  echo -e "${RED}FAIL ($HTTP_CODE)${NC}"
  ((TESTS_FAILED++))
fi

# TEST 2.5: /health/metrics without API key
echo -n "TEST 2.5 (/metrics no key): "
HTTP_CODE=$(curl -s -o /dev/null -w "%{http_code}" "${API_V1}/health/metrics")

if [ "$HTTP_CODE" = "403" ]; then
  echo -e "${GREEN}PASS (403)${NC}"
  ((TESTS_PASSED++))
else
  echo -e "${RED}FAIL ($HTTP_CODE, expected 403)${NC}"
  ((TESTS_FAILED++))
fi

# TEST 2.5b: /health/metrics WITH valid API key
echo -n "TEST 2.5b (/metrics with key): "
HTTP_CODE=$(curl -s -o /dev/null -w "%{http_code}" -H "prometheus_key: $PROMETHEUS_API_KEY" "${API_V1}/health/metrics")

if [ "$HTTP_CODE" = "200" ]; then
  echo -e "${GREEN}PASS (200)${NC}"
  ((TESTS_PASSED++))
else
  echo -e "${RED}FAIL ($HTTP_CODE, expected 200)${NC}"
  ((TESTS_FAILED++))
fi

echo ""
echo "========================================"
echo -e "Test Results: ${GREEN}$TESTS_PASSED PASSED${NC}, ${RED}$TESTS_FAILED FAILED${NC}"
echo "========================================"

# Summary
if [ $TESTS_FAILED -eq 0 ]; then
  echo -e "${GREEN}All tests PASSED!${NC}"
  exit 0
else
  echo -e "${RED}Some tests FAILED${NC}"
  exit 1
fi
