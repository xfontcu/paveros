"""
FASE 6 — Load Testing Suite
Locust-based load testing: 1000 req/s, P95<20ms, CPU<70%, cache>75%
Target: Performance validation under load, bottleneck identification
"""

from locust import HttpUser, task, between, events
from datetime import datetime
import json
import time

# ==============================================================================
# GLOBAL METRICS COLLECTION
# ==============================================================================

class PerformanceMetrics:
    """Collect performance metrics during load test"""
    def __init__(self):
        self.response_times = []
        self.errors = []
        self.p95_latency = 0
        self.p99_latency = 0
        self.error_rate = 0
        self.cache_hits = 0
        self.cache_misses = 0

    def record_response(self, response_time, success=True, cache_hit=False):
        """Record response metric"""
        self.response_times.append(response_time)
        if not success:
            self.errors.append(response_time)
        if cache_hit:
            self.cache_hits += 1
        else:
            self.cache_misses += 1

    def calculate_percentiles(self):
        """Calculate P95, P99 latency"""
        if not self.response_times:
            return

        sorted_times = sorted(self.response_times)
        count = len(sorted_times)

        p95_idx = int(count * 0.95)
        p99_idx = int(count * 0.99)

        self.p95_latency = sorted_times[p95_idx]
        self.p99_latency = sorted_times[p99_idx]
        self.error_rate = (len(self.errors) / count * 100) if count > 0 else 0

    def get_cache_hit_rate(self):
        """Calculate cache hit rate"""
        total = self.cache_hits + self.cache_misses
        if total == 0:
            return 0
        return (self.cache_hits / total) * 100


metrics = PerformanceMetrics()


# ==============================================================================
# SECTION 1: RAMP-UP TEST (10→1000 users)
# ==============================================================================

class RampUpLoadTest(HttpUser):
    """Ramp-up test: gradually increase users from 10 to 1000"""

    wait_time = between(1, 3)

    def on_start(self):
        """Called when user starts"""
        self.company_id = 10
        self.user_id = f"user_{self.company_id}"

    @task(40)
    def list_work_orders(self):
        """GET /api/work-orders - List work orders (RLS filtered)"""
        start = time.time()

        response = self.client.get(
            "/api/work-orders?page=1&page_size=50",
            headers={"X-Company-ID": str(self.company_id)},
            timeout=10
        )

        elapsed = time.time() - start
        cache_hit = response.headers.get("X-Cache") == "HIT"

        if response.status_code == 200:
            metrics.record_response(elapsed, success=True, cache_hit=cache_hit)
        else:
            metrics.record_response(elapsed, success=False, cache_hit=False)

    @task(30)
    def get_work_order_detail(self):
        """GET /api/work-orders/{id} - Get WO detail with joins"""
        start = time.time()

        response = self.client.get(
            "/api/work-orders/1",
            headers={"X-Company-ID": str(self.company_id)},
            timeout=10
        )

        elapsed = time.time() - start
        cache_hit = response.headers.get("X-Cache") == "HIT"

        if response.status_code == 200:
            metrics.record_response(elapsed, success=True, cache_hit=cache_hit)
        else:
            metrics.record_response(elapsed, success=False)

    @task(20)
    def create_work_order(self):
        """POST /api/work-orders - Create work order"""
        start = time.time()

        payload = {
            "description": f"Load test WO {datetime.now().timestamp()}",
            "engineer_id": "eng1",
            "estimated_hours": 4
        }

        response = self.client.post(
            "/api/work-orders",
            json=payload,
            headers={"X-Company-ID": str(self.company_id)},
            timeout=10
        )

        elapsed = time.time() - start

        if response.status_code in [200, 201]:
            metrics.record_response(elapsed, success=True, cache_hit=False)
        else:
            metrics.record_response(elapsed, success=False)

    @task(10)
    def get_dashboard_metrics(self):
        """GET /api/dashboard/metrics - Expensive aggregation query"""
        start = time.time()

        response = self.client.get(
            "/api/dashboard/metrics",
            headers={"X-Company-ID": str(self.company_id)},
            timeout=15
        )

        elapsed = time.time() - start
        cache_hit = response.headers.get("X-Cache") == "HIT"

        if response.status_code == 200:
            metrics.record_response(elapsed, success=True, cache_hit=cache_hit)
        else:
            metrics.record_response(elapsed, success=False)


# ==============================================================================
# SECTION 2: SUSTAINED LOAD TEST (500 users × 30 min)
# ==============================================================================

class SustainedLoadTest(HttpUser):
    """Sustained load test: constant 500 users for 30 minutes"""

    wait_time = between(2, 5)

    @task(100)
    def mixed_queries(self):
        """Simulate realistic query pattern"""
        endpoints = [
            ("/api/work-orders?page=1", "GET"),
            ("/api/ncrs", "GET"),
            ("/api/cost-estimates", "GET"),
            ("/api/inventory", "GET"),
        ]

        endpoint, method = endpoints[hash(time.time()) % len(endpoints)]

        start = time.time()
        response = self.client.get(endpoint)
        elapsed = time.time() - start

        if response.status_code == 200:
            metrics.record_response(elapsed, success=True)
        else:
            metrics.record_response(elapsed, success=False)


# ==============================================================================
# SECTION 3: SPIKE TEST (2000 req/s instant)
# ==============================================================================

class SpikeTest(HttpUser):
    """Spike test: sudden 10x increase in load"""

    wait_time = between(0.5, 1)

    @task(100)
    def high_frequency_requests(self):
        """Very frequent requests to simulate spike"""
        start = time.time()

        response = self.client.get("/api/work-orders?page=1")

        elapsed = time.time() - start

        if response.status_code == 200:
            metrics.record_response(elapsed, success=True)
        else:
            metrics.record_response(elapsed, success=False)


# ==============================================================================
# SECTION 4: ENDURANCE TEST (200 users × 2 hours)
# ==============================================================================

class EnduranceTest(HttpUser):
    """Endurance test: sustained load over extended period to detect leaks"""

    wait_time = between(3, 7)

    @task(100)
    def long_running_queries(self):
        """Simulate long-running operations"""
        start = time.time()

        response = self.client.get(
            "/api/reports/generate?type=full",
            timeout=30
        )

        elapsed = time.time() - start

        if response.status_code in [200, 202]:  # Sync or async response
            metrics.record_response(elapsed, success=True)
        else:
            metrics.record_response(elapsed, success=False)


# ==============================================================================
# EVENT HANDLERS
# ==============================================================================

@events.test_start.add_listener
def on_test_start(environment, **kwargs):
    """Test start event"""
    print("\n" + "="*80)
    print("LOAD TEST START")
    print(f"Start Time: {datetime.now().strftime('%Y-%m-%d %H:%M:%S')}")
    print("="*80 + "\n")


@events.test_stop.add_listener
def on_test_stop(environment, **kwargs):
    """Test stop event - calculate and print results"""
    print("\n" + "="*80)
    print("LOAD TEST COMPLETE - FINAL RESULTS")
    print("="*80)

    metrics.calculate_percentiles()

    print(f"\nPerformance Metrics:")
    print(f"  Total Requests: {len(metrics.response_times)}")
    print(f"  Successful: {len(metrics.response_times) - len(metrics.errors)}")
    print(f"  Failed: {len(metrics.errors)}")
    print(f"  Error Rate: {metrics.error_rate:.2f}%")

    print(f"\nLatency (milliseconds):")
    print(f"  Min: {min(metrics.response_times)*1000:.2f}ms")
    print(f"  Avg: {sum(metrics.response_times)/len(metrics.response_times)*1000:.2f}ms")
    print(f"  P95: {metrics.p95_latency*1000:.2f}ms  [Target: <20ms]  {'✓ PASS' if metrics.p95_latency < 0.020 else '✗ FAIL'}")
    print(f"  P99: {metrics.p99_latency*1000:.2f}ms")
    print(f"  Max: {max(metrics.response_times)*1000:.2f}ms")

    print(f"\nCache Performance:")
    hit_rate = metrics.get_cache_hit_rate()
    print(f"  Cache Hits: {metrics.cache_hits}")
    print(f"  Cache Misses: {metrics.cache_misses}")
    print(f"  Hit Rate: {hit_rate:.2f}%  [Target: >75%]  {'✓ PASS' if hit_rate > 75 else '✗ FAIL'}")

    print(f"\nSLA Compliance:")
    print(f"  P95 < 20ms: {'✓ PASS' if metrics.p95_latency < 0.020 else '✗ FAIL'}")
    print(f"  Error Rate < 0.1%: {'✓ PASS' if metrics.error_rate < 0.1 else '✗ FAIL'}")
    print(f"  Cache Hit Rate > 75%: {'✓ PASS' if hit_rate > 75 else '✗ FAIL'}")

    print("\n" + "="*80 + "\n")


@events.quitting.add_listener
def on_quit(environment, **kwargs):
    """Test quit - generate report"""
    report = {
        "timestamp": datetime.now().isoformat(),
        "total_requests": len(metrics.response_times),
        "total_errors": len(metrics.errors),
        "error_rate_percent": metrics.error_rate,
        "p95_latency_ms": metrics.p95_latency * 1000,
        "p99_latency_ms": metrics.p99_latency * 1000,
        "cache_hit_rate_percent": metrics.get_cache_hit_rate(),
        "sla_p95_pass": metrics.p95_latency < 0.020,
        "sla_error_rate_pass": metrics.error_rate < 0.1,
        "sla_cache_hit_pass": metrics.get_cache_hit_rate() > 75,
    }

    # Write report to file
    with open("load_test_report.json", "w") as f:
        json.dump(report, f, indent=2)

    print("\n✓ Load test report saved to load_test_report.json")


# ==============================================================================
# EXECUTION INSTRUCTIONS
# ==============================================================================

"""
LOAD TEST EXECUTION CHECKLIST:

1. RAMP-UP TEST (10→1000 users, 10 min):
   Command: locust -f test_load_testing_2026_04_24.py --host=http://127.0.0.1:8012 \
            --headless -u 1000 -r 100 -t 10m --class RampUpLoadTest
   Expected: P95 < 20ms, Error Rate < 0.1%, Cache Hit > 75%

2. SUSTAINED LOAD TEST (500 users, 30 min):
   Command: locust -f test_load_testing_2026_04_24.py --host=http://127.0.0.1:8012 \
            --headless -u 500 -r 50 -t 30m --class SustainedLoadTest
   Expected: Latency stable, no memory leaks, connection pool < 48/50

3. SPIKE TEST (2000 req/s instant):
   Command: locust -f test_load_testing_2026_04_24.py --host=http://127.0.0.1:8012 \
            --headless -u 2000 -r 200 -t 10m --class SpikeTest
   Expected: Recovery time < 30s, error rate spike < 5%

4. ENDURANCE TEST (200 users, 2 hours):
   Command: locust -f test_load_testing_2026_04_24.py --host=http://127.0.0.1:8012 \
            --headless -u 200 -r 20 -t 120m --class EnduranceTest
   Expected: No memory growth, connection pool stable, CPU < 70%

SUCCESS CRITERIA (GATE 11):
- [ ] P95 latency < 20ms at 1000 req/s
- [ ] Error rate < 0.1% at peak
- [ ] Cache hit rate > 75%
- [ ] CPU < 70% sustained
- [ ] Memory stable (no leaks detected)
- [ ] Connection pool < 48/50
- [ ] Recovery time < 30s on spike
"""

if __name__ == "__main__":
    print("Load testing suite created. Use locust CLI to execute tests.")
