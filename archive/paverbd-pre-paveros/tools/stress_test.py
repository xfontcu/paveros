"""
PaverBD Stress Test: 150 Concurrent Users + 94 Machine Telemetry Streams
"""
import concurrent.futures
import time
import urllib.request
import urllib.error
import json
import sys

BASE = "http://127.0.0.1:8005"

def simulate_user(user_id):
    """Simulate one user session: login + 5 API calls"""
    try:
        # Login
        login_data = json.dumps({"username": "admin"}).encode()
        req = urllib.request.Request(
            f"{BASE}/api/v1/auth/dev-login",
            data=login_data,
            headers={"Content-Type": "application/json"}
        )
        r = urllib.request.urlopen(req, timeout=15)
        if r.status != 200:
            return f"User {user_id}: LOGIN FAILED ({r.status})", True

        token_data = json.loads(r.read())
        token = token_data.get("access_token", "")
        headers = {"Authorization": f"Bearer {token}"}

        # 5 typical API calls
        endpoints = [
            "/api/v1/work-orders/?page_size=10",
            "/api/v1/dies/?page_size=10",
            "/api/v1/spare-parts/?page_size=10",
            "/api/v1/manufacturing-orders/?page_size=10",
            "/api/v1/machines/?page_size=10",
        ]

        results = []
        for ep in endpoints:
            try:
                req = urllib.request.Request(f"{BASE}{ep}", headers=headers)
                start_t = time.time()
                resp = urllib.request.urlopen(req, timeout=20)
                elapsed = time.time() - start_t
                results.append(f"{resp.status}:{elapsed:.2f}s")
            except Exception as e:
                results.append(f"ERR:{str(e)[:30]}")

        has_error = any("ERR" in r for r in results)
        return f"User {user_id}: {'PARTIAL' if has_error else 'OK'} [{', '.join(results)}]", has_error
    except Exception as e:
        return f"User {user_id}: EXCEPTION {str(e)[:50]}", True

def simulate_telemetry(machine_id):
    """Simulate telemetry stream: login + 1 GET per machine"""
    try:
        # Login first
        login_data = json.dumps({"username": "admin"}).encode()
        login_req = urllib.request.Request(
            f"{BASE}/api/v1/auth/dev-login",
            data=login_data,
            headers={"Content-Type": "application/json"}
        )
        lr = urllib.request.urlopen(login_req, timeout=15)
        token = json.loads(lr.read()).get("access_token", "")

        req = urllib.request.Request(
            f"{BASE}/api/v1/machines/?page_size=1",
            headers={"Authorization": f"Bearer {token}"}
        )
        start_t = time.time()
        r = urllib.request.urlopen(req, timeout=15)
        elapsed = time.time() - start_t
        return f"Machine {machine_id}: {r.status} ({elapsed:.2f}s)", False
    except Exception as e:
        return f"Machine {machine_id}: ERR {str(e)[:30]}", True

# Run stress test
print("=" * 60)
print("STRESS TEST: 150 Users + 94 Machines")
print(f"Target: {BASE}")
print("=" * 60)

start = time.time()

with concurrent.futures.ThreadPoolExecutor(max_workers=50) as executor:
    # Launch 150 user simulations
    user_futures = {executor.submit(simulate_user, i): f"user_{i}" for i in range(150)}
    # Launch 94 telemetry simulations
    machine_futures = {executor.submit(simulate_telemetry, i): f"machine_{i}" for i in range(94)}

    all_futures = {**user_futures, **machine_futures}

    results = []
    errors = 0
    user_times = []
    machine_times = []

    for f in concurrent.futures.as_completed(all_futures):
        result, is_error = f.result()
        if is_error:
            errors += 1
            print(f"  FAIL: {result}")
        results.append(result)

elapsed = time.time() - start

# Parse response times from results
for r in results:
    if "OK [" in r or "PARTIAL [" in r:
        # Extract times from user results
        parts = r.split("[")[1].rstrip("]").split(", ")
        for p in parts:
            if ":" in p and "ERR" not in p:
                try:
                    t = float(p.split(":")[1].rstrip("s"))
                    user_times.append(t)
                except:
                    pass
    elif "Machine" in r and "ERR" not in r:
        try:
            t = float(r.split("(")[1].rstrip("s)"))
            machine_times.append(t)
        except:
            pass

print(f"\n{'=' * 60}")
print(f"RESULTS:")
print(f"  Total simulations: {len(results)} (150 users + 94 machines)")
print(f"  Successful: {len(results) - errors}")
print(f"  Errors: {errors}")
print(f"  Error rate: {errors/len(results)*100:.1f}%")
print(f"  Total time: {elapsed:.1f}s")
if user_times:
    print(f"  User API calls: {len(user_times)} total")
    print(f"    Avg response: {sum(user_times)/len(user_times)*1000:.0f}ms")
    print(f"    Min response: {min(user_times)*1000:.0f}ms")
    print(f"    Max response: {max(user_times)*1000:.0f}ms")
    print(f"    P95 response: {sorted(user_times)[int(len(user_times)*0.95)]*1000:.0f}ms")
if machine_times:
    print(f"  Machine telemetry: {len(machine_times)} responses")
    print(f"    Avg response: {sum(machine_times)/len(machine_times)*1000:.0f}ms")
print(f"{'=' * 60}")

# Exit with error code if >10% failure
sys.exit(1 if errors/len(results) > 0.1 else 0)
