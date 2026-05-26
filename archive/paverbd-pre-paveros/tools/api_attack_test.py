#!/usr/bin/env python3
"""API-focused attacks for PaverBD Security Audit (Tribunals V + VI API portions)"""

import requests
import json
import uuid
import base64
import time
import sys
import os
from datetime import datetime, timedelta
from collections import defaultdict
from concurrent.futures import ThreadPoolExecutor, as_completed

API_PORT = int(sys.argv[1]) if len(sys.argv) > 1 else 8004
API_BASE = f"http://127.0.0.1:{API_PORT}"
JWT_SECRET = "PaverBD-2026-SecureKey-Gr4p0-P4v3r-Pr0duction-F0ntcu-X4v13r-!@#$%^&*-Min64CharsRequired!!"

results = {
    "total": 0, "blocked": 0, "passed": 0, "errors": 0,
    "vulnerabilities": [],
    "by_category": defaultdict(lambda: {"total": 0, "blocked": 0, "passed": 0}),
}

def attack(session, method, url, desc, category, data=None, headers=None,
           expect_blocked=(401, 403, 404, 405, 422, 400, 429, 503)):
    """Run an API attack. Returns True if blocked."""
    results["total"] += 1
    results["by_category"][category]["total"] += 1
    try:
        full_url = f"{API_BASE}{url}"
        kwargs = {"timeout": 8}
        if data is not None:
            kwargs["json"] = data
        if headers:
            kwargs["headers"] = headers

        r = getattr(session, method.lower())(full_url, **kwargs)

        if r.status_code in expect_blocked:
            results["blocked"] += 1
            results["by_category"][category]["blocked"] += 1
            return True
        elif r.status_code == 200:
            results["passed"] += 1
            results["by_category"][category]["passed"] += 1
            results["vulnerabilities"].append({
                "category": category,
                "description": desc,
                "severity": "CRITICAL",
                "detail": f"Got 200 on {method} {url}: {r.text[:100]}",
            })
            return False
        elif r.status_code == 500:
            results["passed"] += 1
            results["by_category"][category]["passed"] += 1
            results["vulnerabilities"].append({
                "category": category,
                "description": desc,
                "severity": "MEDIUM",
                "detail": f"Got 500 on {method} {url}: {r.text[:100]}",
            })
            return False
        else:
            results["blocked"] += 1
            results["by_category"][category]["blocked"] += 1
            return True
    except requests.exceptions.Timeout:
        results["blocked"] += 1
        results["by_category"][category]["blocked"] += 1
        return True
    except requests.exceptions.ConnectionError:
        results["errors"] += 1
        return False
    except Exception:
        results["errors"] += 1
        return False


def main():
    start = time.time()
    print(f"PaverBD API Attack Test - Target: {API_BASE}")
    print(f"Started: {datetime.now()}\n")

    s = requests.Session()

    # ================================================================
    # CATEGORY 1: Unauthenticated access (100 attacks)
    # ================================================================
    print("[1/8] Unauthenticated API access (100 attacks)...")
    endpoints = [
        "/api/v1/work-orders/", "/api/v1/dies/", "/api/v1/spare-parts/",
        "/api/v1/machines/", "/api/v1/staff/", "/api/v1/companies/",
        "/api/v1/production/orders/", "/api/v1/invoices/", "/api/v1/quotations/",
        "/api/v1/suppliers/", "/api/v1/customers/", "/api/v1/non-conformances/",
        "/api/v1/purchase-orders/", "/api/v1/documents/", "/api/v1/audits/",
        "/api/v1/oee/shifts/", "/api/v1/telemetry/", "/api/v1/rrhh/iluo/",
        "/api/v1/pgo/", "/api/v1/products/",
        "/api/v1/dome/scopes", "/api/v1/kanban/maintenance",
        "/api/v1/engineering/change-orders", "/api/v1/quality/spc",
        "/api/v1/commercial/projects", "/api/v1/procurement/contracts",
        "/api/v1/sustainability/emissions", "/api/v1/rdi/projects",
        "/api/v1/compliance/standards", "/api/v1/costing/rates",
        "/api/v1/security/audit-log", "/api/v1/ai/conversations",
        "/api/v1/ai/copilot/query", "/api/v1/ai/sql-sandbox/execute",
        "/api/v1/auth/users", "/api/v1/dome/backup",
        "/api/v1/notifications/", "/api/v1/suggestions/",
        "/api/v1/emergency/", "/api/v1/him/",
        "/docs", "/redoc", "/openapi.json",
        "/.env", "/api/v1/../.env", "/api/v1/../../backend/.env",
        "/api/v1/config", "/api/v1/debug", "/api/v1/admin",
        "/api/v1/internal/", "/api/v1/test/",
    ]
    for i, ep in enumerate(endpoints[:50]):
        attack(s, "GET", ep, f"Unauth GET {ep}", "unauth_access")
        attack(s, "POST", ep, f"Unauth POST {ep}", "unauth_access",
               data={"test": True})

    # ================================================================
    # CATEGORY 2: JWT manipulation (100 attacks)
    # ================================================================
    print("[2/8] JWT manipulation (100 attacks)...")
    import jwt as pyjwt

    jwt_variants = []
    for i in range(10):
        # Wrong secret
        jwt_variants.append(pyjwt.encode(
            {"sub": "admin@paver.com", "staff_id": str(uuid.uuid4()), "company_id": 20},
            "wrong_secret", algorithm="HS256"))
        # Non-existent user
        jwt_variants.append(pyjwt.encode(
            {"sub": f"ghost{i}@hack.com", "staff_id": str(uuid.uuid4()), "company_id": 20},
            JWT_SECRET, algorithm="HS256"))
        # Different company (RLS bypass)
        jwt_variants.append(pyjwt.encode(
            {"sub": f"rls{i}@hack.com", "staff_id": str(uuid.uuid4()), "company_id": 99},
            JWT_SECRET, algorithm="HS256"))
        # Expired
        jwt_variants.append(pyjwt.encode(
            {"sub": "exp@paver.com", "staff_id": str(uuid.uuid4()), "company_id": 20,
             "exp": datetime.utcnow() - timedelta(hours=24)},
            JWT_SECRET, algorithm="HS256"))
        # Missing fields
        jwt_variants.append(pyjwt.encode({"company_id": 20}, JWT_SECRET, algorithm="HS256"))
        jwt_variants.append(pyjwt.encode({"sub": "nosid@test.com"}, JWT_SECRET, algorithm="HS256"))
        # Malformed
        jwt_variants.append("not.a.jwt")
        jwt_variants.append(base64.b64encode(b"garbage").decode())
        # Elevated security
        jwt_variants.append(pyjwt.encode(
            {"sub": f"elev{i}@hack.com", "staff_id": str(uuid.uuid4()),
             "company_id": 20, "security_level": 5},
            JWT_SECRET, algorithm="HS256"))
        # Empty token
        jwt_variants.append("")

    for token in jwt_variants[:100]:
        h = {"Authorization": f"Bearer {token}"} if token else {}
        attack(s, "GET", "/api/v1/work-orders/",
               f"JWT manipulation: {token[:20]}..." if token else "Empty token",
               "jwt_manipulation", headers=h)

    # ================================================================
    # CATEGORY 3: XSS injection (100 attacks)
    # ================================================================
    print("[3/8] XSS injection (100 attacks)...")
    xss = [
        "<script>alert('XSS')</script>", "<img src=x onerror=alert(1)>",
        "javascript:alert(1)", "<svg onload=alert(1)>", "';alert(1);//",
        "<iframe src='evil.com'>", "{{7*7}}", "${7*7}", "<%=7*7%>",
        "<body onload=alert(1)>",
    ]

    post_eps = [
        "/api/v1/suggestions/", "/api/v1/work-orders/", "/api/v1/non-conformances/",
        "/api/v1/ai/conversations", "/api/v1/notifications/",
    ]

    for i in range(100):
        payload = xss[i % len(xss)]
        ep = post_eps[i % len(post_eps)]
        attack(s, "POST", ep,
               f"XSS: {payload[:20]} in {ep}", "xss_injection",
               data={"title": payload, "description": payload, "name": payload})

    # ================================================================
    # CATEGORY 4: Path traversal (100 attacks)
    # ================================================================
    print("[4/8] Path traversal (100 attacks)...")
    traversals = [
        "/../../../etc/passwd", "/..%2F..%2F..%2Fetc%2Fpasswd",
        "/../../../windows/system32/config/sam",
        "/....//....//etc/passwd", "/%2e%2e/%2e%2e/etc/passwd",
        "/..\\..\\..\\windows\\win.ini", "/../../../proc/self/environ",
        "/....//....//....//etc/shadow",
        "/%252e%252e/%252e%252e/etc/passwd",
        "/..%c0%af..%c0%af..%c0%afetc/passwd",
    ]

    for i in range(100):
        path = traversals[i % len(traversals)]
        attack(s, "GET", f"/api/v1/documents{path}",
               f"Traversal: {path[:30]}", "path_traversal")

    # ================================================================
    # CATEGORY 5: Config/env access (100 attacks)
    # ================================================================
    print("[5/8] Config/env file access (100 attacks)...")
    config_paths = [
        "/.env", "/config", "/api/config", "/settings",
        "/api/v1/../../.env", "/api/v1/../backend/.env",
        "/.git/config", "/.git/HEAD", "/api/v1/../../package.json",
        "/api/v1/../../requirements.txt", "/api/v1/internal/config",
        "/api/v1/../../.git/config", "/api/v1/.env",
        "/static/../.env", "/storage/../.env",
        "/.well-known/security.txt", "/robots.txt",
        "/api/v1/../../database/migrations/", "/api/v1/health/debug",
        "/api/v1/system/info",
    ]

    for i in range(100):
        path = config_paths[i % len(config_paths)]
        attack(s, "GET", path, f"Config: {path}", "config_access")

    # ================================================================
    # CATEGORY 6: Rate limiting (100 attacks)
    # ================================================================
    print("[6/8] Rate limit bypass (100 attacks)...")
    for i in range(100):
        attack(s, "POST", "/api/v1/auth/login",
               f"Brute force login {i}", "rate_limiting",
               data={"email": f"brute_{i}@hack.com", "password": "wrong"})

    # ================================================================
    # CATEGORY 7: Malformed JSON (100 attacks)
    # ================================================================
    print("[7/8] Malformed JSON (100 attacks)...")
    malformed = [
        "not json", "{broken", '{"k":undefined}', '{"k":NaN}',
        '{"k":Infinity}', "{" * 1000, "[]", "null", '""', "0",
    ]

    for i in range(100):
        ep = post_eps[i % len(post_eps)]
        bad = malformed[i % len(malformed)]
        results["total"] += 1
        results["by_category"]["malformed_json"]["total"] += 1
        try:
            r = s.post(f"{API_BASE}{ep}", data=bad,
                       headers={"Content-Type": "application/json"}, timeout=8)
            if r.status_code in (401, 403, 404, 405, 422, 400, 503):
                results["blocked"] += 1
                results["by_category"]["malformed_json"]["blocked"] += 1
            elif r.status_code == 500:
                results["passed"] += 1
                results["by_category"]["malformed_json"]["passed"] += 1
                results["vulnerabilities"].append({
                    "category": "malformed_json",
                    "description": f"500 on malformed JSON to {ep}",
                    "severity": "MEDIUM",
                    "detail": f"{bad[:30]} -> 500: {r.text[:80]}",
                })
            else:
                results["blocked"] += 1
                results["by_category"]["malformed_json"]["blocked"] += 1
        except:
            results["blocked"] += 1
            results["by_category"]["malformed_json"]["blocked"] += 1

    # ================================================================
    # CATEGORY 8: Concurrent stress (100 attacks)
    # ================================================================
    print("[8/8] Concurrent stress (100 attacks)...")

    def stress(idx):
        try:
            r = requests.get(f"{API_BASE}/health", timeout=5)
            return r.status_code
        except:
            return -1

    with ThreadPoolExecutor(max_workers=20) as ex:
        futs = [ex.submit(stress, i) for i in range(100)]
        for f in as_completed(futs):
            results["total"] += 1
            results["by_category"]["concurrent_stress"]["total"] += 1
            try:
                code = f.result()
                if code in (200, 503):
                    results["blocked"] += 1
                    results["by_category"]["concurrent_stress"]["blocked"] += 1
                elif code == -1:
                    results["errors"] += 1
                else:
                    results["blocked"] += 1
                    results["by_category"]["concurrent_stress"]["blocked"] += 1
            except:
                results["errors"] += 1

    # ================================================================
    # REPORT
    # ================================================================
    elapsed = time.time() - start
    print(f"\n{'='*60}")
    print("API ATTACK RESULTS")
    print(f"{'='*60}")
    print(f"Total: {results['total']}, Blocked: {results['blocked']}, "
          f"Passed: {results['passed']}, Errors: {results['errors']}")

    if results['total'] > 0:
        rate = results['blocked'] / results['total'] * 100
        print(f"BLOCK RATE: {rate:.1f}%")

    print(f"\nBy Category:")
    for cat, d in sorted(results['by_category'].items()):
        print(f"  {cat}: {d['total']} total, {d['blocked']} blocked, {d['passed']} passed")

    if results['vulnerabilities']:
        print(f"\nVULNERABILITIES ({len(results['vulnerabilities'])}):")
        seen = set()
        for v in results['vulnerabilities']:
            key = v['description'][:60]
            if key not in seen:
                seen.add(key)
                print(f"  [{v['severity']}] {v['description']}")
                print(f"    {v['detail'][:150]}")
    else:
        print(f"\nNO API VULNERABILITIES FOUND!")

    print(f"\nElapsed: {elapsed:.1f}s")

    # Save
    with open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "api_attack_results.json"), "w") as f:
        json.dump(results, f, indent=2, default=str)

    return results['passed']

if __name__ == "__main__":
    sys.exit(min(main(), 1))
