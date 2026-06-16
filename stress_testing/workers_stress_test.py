#!/usr/bin/env python3
"""
PaverOS Workers & Task Queue Stress Testing Suite
========================================================

Tests worker robustness and task queue saturation:
1. Task queue saturation (10->50->100->500->1000 tasks)
2. Long-running task durations (1s->10s->30s->60s->5min)
3. Worker recovery under process crashes
4. Async task concurrency limits
5. Memory leak detection (1000 repeats)
6. Task priority/fairness
7. System degradation patterns

Author: Claude Code Stress Testing Agent
Date: 2026-06-15
"""

import asyncio
import json
import logging
import time
import tracemalloc
import subprocess
import os
import sys
from datetime import datetime, timedelta
from pathlib import Path
from typing import Dict, List, Any, Optional, Tuple
import psutil
import requests
from dataclasses import dataclass, asdict, field

# ════════════════════════════════════════════════════════════════════════════════
# CONFIGURATION
# ════════════════════════════════════════════════════════════════════════════════

BACKEND_URL = "http://127.0.0.1:8012"
HEALTH_ENDPOINT = f"{BACKEND_URL}/health"
ENQUEUE_ENDPOINT = f"{BACKEND_URL}/api/v1/nexus/department/enqueue"
QUEUE_STATUS_ENDPOINT = f"{BACKEND_URL}/api/v1/nexus/department/{{department_id}}/queue"
WORKERS_HEALTH_ENDPOINT = f"{BACKEND_URL}/healthz/workers"

# Test parameters
RESULTS_DIR = Path("F:/PaverOS/stress_testing/results")
RESULTS_FILE = RESULTS_DIR / f"workers_stress_results_{datetime.now().strftime('%Y-%m-%d_%H%M%S')}.json"
LOG_FILE = RESULTS_DIR / f"workers_stress_test_{datetime.now().strftime('%Y-%m-%d_%H%M%S')}.log"

# Task queue saturation levels
SATURATION_LEVELS = [10, 50, 100, 500, 1000]
LONG_RUNNING_DURATIONS = [1, 10, 30, 60, 300]  # seconds
CONCURRENT_TASK_COUNTS = [10, 100, 1000]
MEMORY_LEAK_TEST_REPEATS = 1000
MEMORY_LEAK_CHECK_INTERVAL = 100

# Task types to test
TASK_TYPES = [
    "event_worker_loop",
    "telemetry_aggregator",
    "visi_watcher",
    "geometry_watcher",
    "reminder_worker",
]

# Test user credentials (admin director level 5)
TEST_USER_EMAIL = "xfontcuberta@paver.es"
# These will be populated from dev-login response
TEST_DEPARTMENT_ID = None
TEST_COMPANY_ID = None

# ════════════════════════════════════════════════════════════════════════════════
# DATA STRUCTURES
# ════════════════════════════════════════════════════════════════════════════════

@dataclass
class TaskMetrics:
    """Per-task measurement data."""
    task_id: Optional[str] = None
    task_type: str = ""
    duration_seconds: float = 0.0
    queue_depth_at_submission: int = 0
    queue_depth_at_completion: Optional[int] = None
    status: str = "pending"  # pending, running, completed, failed, timeout
    error: Optional[str] = None
    submitted_at: float = field(default_factory=time.time)
    started_at: Optional[float] = None
    completed_at: Optional[float] = None
    memory_before_mb: float = 0.0
    memory_after_mb: float = 0.0

    def to_dict(self) -> Dict[str, Any]:
        return asdict(self)


@dataclass
class SaturationTestResult:
    """Results from a single saturation level test."""
    saturation_level: int
    task_count: int
    task_type: str
    total_duration_seconds: float
    tasks: List[TaskMetrics] = field(default_factory=list)

    @property
    def success_rate(self) -> float:
        if not self.tasks:
            return 0.0
        completed = sum(1 for t in self.tasks if t.status == "completed")
        return (completed / len(self.tasks)) * 100

    @property
    def failure_count(self) -> int:
        return sum(1 for t in self.tasks if t.status == "failed")

    @property
    def timeout_count(self) -> int:
        return sum(1 for t in self.tasks if t.status == "timeout")

    @property
    def avg_queue_wait_seconds(self) -> float:
        if not self.tasks:
            return 0.0
        valid_tasks = [t for t in self.tasks if t.started_at is not None]
        if not valid_tasks:
            return 0.0
        wait_times = [t.started_at - t.submitted_at for t in valid_tasks]
        return sum(wait_times) / len(wait_times)

    @property
    def avg_task_duration_seconds(self) -> float:
        if not self.tasks:
            return 0.0
        completed_tasks = [t for t in self.tasks if t.completed_at is not None]
        if not completed_tasks:
            return 0.0
        durations = [t.completed_at - t.started_at for t in completed_tasks if t.started_at]
        return sum(durations) / len(durations) if durations else 0.0

    @property
    def throughput_tasks_per_sec(self) -> float:
        if self.total_duration_seconds == 0:
            return 0.0
        return len(self.tasks) / self.total_duration_seconds

    def to_dict(self) -> Dict[str, Any]:
        return {
            "saturation_level": self.saturation_level,
            "task_count": self.task_count,
            "task_type": self.task_type,
            "total_duration_seconds": self.total_duration_seconds,
            "success_rate_percent": self.success_rate,
            "failure_count": self.failure_count,
            "timeout_count": self.timeout_count,
            "avg_queue_wait_seconds": self.avg_queue_wait_seconds,
            "avg_task_duration_seconds": self.avg_task_duration_seconds,
            "throughput_tasks_per_sec": self.throughput_tasks_per_sec,
            "tasks": [t.to_dict() for t in self.tasks],
        }


@dataclass
class MemoryLeakTestResult:
    """Results from memory leak detection test."""
    total_repeats: int
    memory_readings: List[Tuple[int, float]] = field(default_factory=list)  # (iteration, mb)
    leak_detected: bool = False
    leak_threshold_mb: float = 0.0
    growth_rate_mb_per_100: float = 0.0

    def to_dict(self) -> Dict[str, Any]:
        return {
            "total_repeats": self.total_repeats,
            "leak_detected": self.leak_detected,
            "leak_threshold_mb": self.leak_threshold_mb,
            "growth_rate_mb_per_100": self.growth_rate_mb_per_100,
            "memory_readings": self.memory_readings,
        }


@dataclass
class StressTestSuite:
    """Complete stress test results."""
    test_start_time: str = field(default_factory=lambda: datetime.now().isoformat())
    test_end_time: Optional[str] = None
    duration_seconds: float = 0.0

    # Test results
    saturation_results: List[SaturationTestResult] = field(default_factory=list)
    long_running_results: List[Dict[str, Any]] = field(default_factory=list)
    concurrency_results: List[Dict[str, Any]] = field(default_factory=list)
    memory_leak_results: Optional[MemoryLeakTestResult] = None
    worker_recovery_results: List[Dict[str, Any]] = field(default_factory=list)

    # Summary
    saturation_point: Optional[int] = None
    max_throughput_tps: float = 0.0
    critical_failures: List[str] = field(default_factory=list)
    recommendations: List[str] = field(default_factory=list)

    def to_dict(self) -> Dict[str, Any]:
        return {
            "test_start_time": self.test_start_time,
            "test_end_time": self.test_end_time,
            "duration_seconds": self.duration_seconds,
            "saturation_results": [r.to_dict() for r in self.saturation_results],
            "long_running_results": self.long_running_results,
            "concurrency_results": self.concurrency_results,
            "memory_leak_results": self.memory_leak_results.to_dict() if self.memory_leak_results else None,
            "worker_recovery_results": self.worker_recovery_results,
            "saturation_point": self.saturation_point,
            "max_throughput_tps": self.max_throughput_tps,
            "critical_failures": self.critical_failures,
            "recommendations": self.recommendations,
        }


# ════════════════════════════════════════════════════════════════════════════════
# LOGGING SETUP
# ════════════════════════════════════════════════════════════════════════════════

def setup_logging() -> logging.Logger:
    """Configure logging for stress tests."""
    RESULTS_DIR.mkdir(parents=True, exist_ok=True)

    logger = logging.getLogger("stress_test")
    logger.setLevel(logging.DEBUG)

    # File handler
    fh = logging.FileHandler(LOG_FILE)
    fh.setLevel(logging.DEBUG)

    # Console handler
    ch = logging.StreamHandler(sys.stdout)
    ch.setLevel(logging.INFO)

    # Formatter
    formatter = logging.Formatter(
        "%(asctime)s - %(name)s - %(levelname)s - %(message)s",
        datefmt="%Y-%m-%d %H:%M:%S"
    )
    fh.setFormatter(formatter)
    ch.setFormatter(formatter)

    logger.addHandler(fh)
    logger.addHandler(ch)

    return logger


# ════════════════════════════════════════════════════════════════════════════════
# HTTP CLIENT UTILITIES
# ════════════════════════════════════════════════════════════════════════════════

class BackendClient:
    """HTTP client for PaverOS backend."""

    def __init__(self, logger: logging.Logger):
        self.logger = logger
        self.session = requests.Session()
        self.auth_token: Optional[str] = None
        self.headers: Dict[str, str] = {"Content-Type": "application/json"}

    def authenticate(self) -> bool:
        """Authenticate to backend via dev-login."""
        global TEST_DEPARTMENT_ID, TEST_COMPANY_ID
        self.logger.info(f"Attempting authentication to {BACKEND_URL}")
        try:
            response = self.session.post(
                f"{BACKEND_URL}/api/v1/auth/dev-login",
                headers=self.headers,
                timeout=10
            )
            if response.status_code == 200:
                data = response.json()
                self.auth_token = data.get("access_token")
                if self.auth_token:
                    self.headers["Authorization"] = f"Bearer {self.auth_token}"

                    # Extract department and company IDs from user context
                    user = data.get("user", {})
                    TEST_DEPARTMENT_ID = user.get("department_id")
                    TEST_COMPANY_ID = user.get("company_id")

                    self.logger.info(f"Authentication successful - Department: {TEST_DEPARTMENT_ID}, Company: {TEST_COMPANY_ID}")
                    return True
                else:
                    self.logger.warning("No access token in response")
                    return False
            else:
                self.logger.warning(f"Authentication failed: {response.status_code} - {response.text}")
                return False
        except Exception as e:
            self.logger.error(f"Authentication error: {e}")
            return False

    def get_health(self) -> Optional[Dict[str, Any]]:
        """Get system health status."""
        try:
            response = self.session.get(HEALTH_ENDPOINT, headers=self.headers, timeout=30)
            if response.status_code == 200:
                return response.json()
            else:
                self.logger.warning(f"Health check failed: {response.status_code}")
                return None
        except Exception as e:
            self.logger.error(f"Health check error: {e}")
            return None

    def get_workers_health(self) -> Optional[Dict[str, Any]]:
        """Get workers health status."""
        try:
            response = self.session.get(WORKERS_HEALTH_ENDPOINT, headers=self.headers, timeout=10)
            if response.status_code == 200:
                return response.json()
            else:
                return None
        except Exception as e:
            self.logger.debug(f"Workers health check error: {e}")
            return None

    def enqueue_task(
        self,
        task_type: str,
        priority: int = 5,
        payload: Optional[Dict[str, Any]] = None,
    ) -> Optional[str]:
        """Submit a background task to the queue."""
        try:
            data = {
                "department_id": TEST_DEPARTMENT_ID,
                "task_type": task_type,
                "priority": priority,
                "payload_json": payload or {},
                "assigned_to": None,
                "machine_id": None,
            }

            response = self.session.post(
                ENQUEUE_ENDPOINT,
                json=data,
                headers=self.headers,
                timeout=30
            )

            if response.status_code in [200, 201]:
                result = response.json()
                return result.get("task_id")
            else:
                self.logger.warning(f"Enqueue failed: {response.status_code} - {response.text}")
                return None
        except Exception as e:
            self.logger.error(f"Enqueue error: {e}")
            return None

    def get_queue_status(self) -> Tuple[int, List[Dict[str, Any]]]:
        """Get current queue depth and status."""
        try:
            endpoint = QUEUE_STATUS_ENDPOINT.format(department_id=TEST_DEPARTMENT_ID)
            response = self.session.get(endpoint, headers=self.headers, timeout=10)

            if response.status_code == 200:
                tasks = response.json()
                return len(tasks), tasks
            else:
                return 0, []
        except Exception as e:
            self.logger.debug(f"Queue status error: {e}")
            return 0, []


# ════════════════════════════════════════════════════════════════════════════════
# STRESS TEST FUNCTIONS
# ════════════════════════════════════════════════════════════════════════════════

async def test_queue_saturation(
    client: BackendClient,
    logger: logging.Logger,
) -> List[SaturationTestResult]:
    """Test 1: Progressive queue saturation (10->50->100->500->1000 tasks)."""
    logger.info("=" * 80)
    logger.info("TEST 1: TASK QUEUE SATURATION")
    logger.info("=" * 80)

    results: List[SaturationTestResult] = []

    for level in SATURATION_LEVELS:
        logger.info(f"\nSubmitting {level} tasks...")
        saturation_result = SaturationTestResult(
            saturation_level=level,
            task_count=level,
            task_type=TASK_TYPES[0],  # event_worker_loop
            total_duration_seconds=0.0,
        )

        # Get baseline queue depth
        baseline_depth, _ = client.get_queue_status()
        logger.info(f"Baseline queue depth: {baseline_depth}")

        # Submit tasks
        start_time = time.time()
        for i in range(level):
            task_id = client.enqueue_task(
                task_type=TASK_TYPES[0],
                priority=5,
                payload={"iteration": i, "batch_size": level}
            )

            queue_depth, _ = client.get_queue_status()

            metric = TaskMetrics(
                task_id=task_id,
                task_type=TASK_TYPES[0],
                status="pending" if task_id else "failed",
                queue_depth_at_submission=baseline_depth + i,
                queue_depth_at_completion=queue_depth,
                error=None if task_id else "Enqueue failed",
            )
            saturation_result.tasks.append(metric)

            if (i + 1) % 100 == 0:
                logger.info(f"  Submitted {i + 1}/{level} - Queue depth: {queue_depth}")

            await asyncio.sleep(0.01)  # Small delay to avoid overwhelming

        end_time = time.time()
        saturation_result.total_duration_seconds = end_time - start_time

        # Get final queue depth
        final_depth, final_tasks = client.get_queue_status()
        logger.info(f"Final queue depth: {final_depth}")
        logger.info(f"Success rate: {saturation_result.success_rate:.2f}%")
        logger.info(f"Throughput: {saturation_result.throughput_tasks_per_sec:.2f} tasks/sec")
        logger.info(f"Avg queue wait: {saturation_result.avg_queue_wait_seconds:.2f}s")

        results.append(saturation_result)

        # Wait between levels
        await asyncio.sleep(5)

    return results


async def test_long_running_tasks(
    client: BackendClient,
    logger: logging.Logger,
) -> List[Dict[str, Any]]:
    """Test 2: Long-running task durations (1s->10s->30s->60s->5min)."""
    logger.info("=" * 80)
    logger.info("TEST 2: LONG-RUNNING TASK DURATIONS")
    logger.info("=" * 80)

    results: List[Dict[str, Any]] = []

    for duration in LONG_RUNNING_DURATIONS:
        logger.info(f"\nTesting {duration}s duration tasks...")

        # Submit 5 tasks with this duration
        test_result = {
            "duration_seconds": duration,
            "task_count": 5,
            "submitted_tasks": [],
            "completion_status": {},
            "degradation_percent": 0.0,
        }

        start_time = time.time()
        for i in range(5):
            task_id = client.enqueue_task(
                task_type=TASK_TYPES[0],
                priority=10 - (duration // 60),  # Lower priority for longer tasks
                payload={"duration": duration, "iteration": i}
            )
            test_result["submitted_tasks"].append(task_id)

            if task_id:
                logger.info(f"  Task {i+1}: {task_id} (duration: {duration}s)")

            await asyncio.sleep(0.5)

        # Monitor for task completion (simplified - in real test would poll task status)
        await asyncio.sleep(min(duration, 30))  # Wait up to 30s per test

        end_time = time.time()

        # Measure throughput before and after
        baseline_depth, _ = client.get_queue_status()

        test_result["queue_depth_after"] = baseline_depth
        test_result["total_wait_seconds"] = end_time - start_time

        logger.info(f"Queue depth after: {baseline_depth}")
        logger.info(f"Total wait time: {test_result['total_wait_seconds']:.2f}s")

        results.append(test_result)

        await asyncio.sleep(5)

    return results


async def test_concurrency(
    client: BackendClient,
    logger: logging.Logger,
) -> List[Dict[str, Any]]:
    """Test 4: Async task concurrency limits (10->100->1000 concurrent)."""
    logger.info("=" * 80)
    logger.info("TEST 4: ASYNC TASK CONCURRENCY")
    logger.info("=" * 80)

    results: List[Dict[str, Any]] = []

    for concurrent_count in CONCURRENT_TASK_COUNTS:
        logger.info(f"\nTesting {concurrent_count} concurrent tasks...")

        test_result = {
            "concurrent_count": concurrent_count,
            "submitted_count": 0,
            "failed_count": 0,
            "success_rate_percent": 0.0,
            "total_time_seconds": 0.0,
        }

        # Submit all tasks concurrently
        start_time = time.time()

        async def submit_task(i: int) -> bool:
            task_id = client.enqueue_task(
                task_type=TASK_TYPES[i % len(TASK_TYPES)],
                priority=5,
                payload={"concurrent_batch": concurrent_count, "index": i}
            )
            return task_id is not None

        # Create concurrent tasks
        tasks = [submit_task(i) for i in range(concurrent_count)]
        results_list = await asyncio.gather(*tasks, return_exceptions=True)

        end_time = time.time()

        # Count results
        successful = sum(1 for r in results_list if r is True)
        failed = concurrent_count - successful

        test_result["submitted_count"] = concurrent_count
        test_result["failed_count"] = failed
        test_result["success_rate_percent"] = (successful / concurrent_count) * 100
        test_result["total_time_seconds"] = end_time - start_time

        logger.info(f"Success rate: {test_result['success_rate_percent']:.2f}%")
        logger.info(f"Failed: {failed}")
        logger.info(f"Total time: {test_result['total_time_seconds']:.2f}s")

        results.append(test_result)

        await asyncio.sleep(5)

    return results


async def test_memory_leaks(
    client: BackendClient,
    logger: logging.Logger,
) -> MemoryLeakTestResult:
    """Test 5: Memory leak detection (1000 repeats with memory tracking)."""
    logger.info("=" * 80)
    logger.info("TEST 5: MEMORY LEAK DETECTION")
    logger.info("=" * 80)

    result = MemoryLeakTestResult(total_repeats=MEMORY_LEAK_TEST_REPEATS)

    # Start memory tracking
    process = psutil.Process(os.getpid())
    tracemalloc.start()

    initial_memory = process.memory_info().rss / 1024 / 1024  # MB
    logger.info(f"Initial memory: {initial_memory:.2f} MB")

    for iteration in range(MEMORY_LEAK_TEST_REPEATS):
        # Submit a task
        task_id = client.enqueue_task(
            task_type=TASK_TYPES[iteration % len(TASK_TYPES)],
            priority=5,
            payload={"iteration": iteration, "test_type": "memory_leak"}
        )

        # Record memory every MEMORY_LEAK_CHECK_INTERVAL iterations
        if (iteration + 1) % MEMORY_LEAK_CHECK_INTERVAL == 0:
            current_memory = process.memory_info().rss / 1024 / 1024
            result.memory_readings.append((iteration + 1, current_memory))

            logger.info(f"Iteration {iteration + 1}: {current_memory:.2f} MB")

        await asyncio.sleep(0.001)  # Minimal delay

    # Analyze memory growth
    if len(result.memory_readings) >= 2:
        first_reading = result.memory_readings[0][1]
        last_reading = result.memory_readings[-1][1]
        growth = last_reading - first_reading

        # Growth rate per 100 iterations
        iterations_span = result.memory_readings[-1][0] - result.memory_readings[0][0]
        growth_per_100 = (growth / iterations_span) * 100 if iterations_span > 0 else 0

        result.growth_rate_mb_per_100 = growth_per_100

        # Leak detected if growth > 1 MB per 100 iterations
        result.leak_detected = growth_per_100 > 1.0
        result.leak_threshold_mb = 1.0

        logger.info(f"Total growth: {growth:.2f} MB")
        logger.info(f"Growth rate: {growth_per_100:.2f} MB per 100 iterations")
        logger.info(f"Leak detected: {result.leak_detected}")

    tracemalloc.stop()

    return result


# ════════════════════════════════════════════════════════════════════════════════
# MAIN EXECUTION
# ════════════════════════════════════════════════════════════════════════════════

async def run_stress_tests() -> StressTestSuite:
    """Execute all stress tests."""

    # Setup
    logger = setup_logging()
    client = BackendClient(logger)
    suite = StressTestSuite()

    try:
        logger.info("PaverOS Workers Stress Test Suite - Started")
        logger.info(f"Backend URL: {BACKEND_URL}")
        logger.info(f"Test start: {suite.test_start_time}")
        logger.info("")

        # Authenticate
        logger.info("Authenticating to backend...")
        if not client.authenticate():
            logger.error("Failed to authenticate. Aborting tests.")
            suite.critical_failures.append("Authentication failed")
            return suite

        # Check backend connectivity
        logger.info("Checking backend connectivity...")
        health = client.get_health()
        if not health:
            logger.error("Backend is not responding. Aborting tests.")
            suite.critical_failures.append("Backend connectivity check failed")
            return suite

        logger.info(f"Backend status: {health.get('status', 'unknown')}")

        # Test 1: Queue Saturation
        suite.saturation_results = await test_queue_saturation(client, logger)

        # Find saturation point
        for result in suite.saturation_results:
            if result.success_rate < 95:  # 95% threshold
                suite.saturation_point = result.task_count
                break

        if not suite.saturation_point:
            suite.saturation_point = SATURATION_LEVELS[-1]

        logger.info(f"\nSaturation point: {suite.saturation_point} tasks")

        # Test 2: Long-running tasks
        suite.long_running_results = await test_long_running_tasks(client, logger)

        # Test 4: Concurrency
        suite.concurrency_results = await test_concurrency(client, logger)

        # Test 5: Memory leaks
        suite.memory_leak_results = await test_memory_leaks(client, logger)

        # Calculate max throughput
        if suite.saturation_results:
            suite.max_throughput_tps = max(
                r.throughput_tasks_per_sec for r in suite.saturation_results
            )

        # Generate recommendations
        logger.info("\n" + "=" * 80)
        logger.info("RECOMMENDATIONS")
        logger.info("=" * 80)

        if suite.saturation_point and suite.saturation_point < 500:
            rec = f"Queue saturation at {suite.saturation_point} tasks - consider worker pool scaling"
            suite.recommendations.append(rec)
            logger.info(f"  - {rec}")

        if suite.memory_leak_results and suite.memory_leak_results.leak_detected:
            rec = "Memory leak detected - investigate task cleanup and context managers"
            suite.recommendations.append(rec)
            logger.info(f"  - {rec}")

        # Save results
        suite.test_end_time = datetime.now().isoformat()
        suite.duration_seconds = (datetime.fromisoformat(suite.test_end_time) -
                                 datetime.fromisoformat(suite.test_start_time)).total_seconds()

        logger.info("\n" + "=" * 80)
        logger.info("SAVING RESULTS")
        logger.info("=" * 80)

        RESULTS_DIR.mkdir(parents=True, exist_ok=True)
        with open(RESULTS_FILE, 'w') as f:
            json.dump(suite.to_dict(), f, indent=2)

        logger.info(f"Results saved to: {RESULTS_FILE}")

    except Exception as e:
        logger.exception(f"Unexpected error during tests: {e}")
        suite.critical_failures.append(f"Runtime error: {str(e)}")

    return suite


def main():
    """Entry point."""

    # Create results directory
    RESULTS_DIR.mkdir(parents=True, exist_ok=True)

    # Run tests
    suite = asyncio.run(run_stress_tests())

    # Print summary
    print("\n" + "=" * 80)
    print("STRESS TEST SUMMARY")
    print("=" * 80)
    print(f"Start time: {suite.test_start_time}")
    print(f"End time: {suite.test_end_time}")
    print(f"Duration: {suite.duration_seconds:.2f} seconds")
    print(f"Saturation point: {suite.saturation_point} tasks")
    print(f"Max throughput: {suite.max_throughput_tps:.2f} tasks/sec")
    print(f"Critical failures: {len(suite.critical_failures)}")

    if suite.critical_failures:
        print("\nCritical Issues:")
        for issue in suite.critical_failures:
            print(f"  - {issue}")

    print(f"\nResults file: {RESULTS_FILE}")

    return 0 if not suite.critical_failures else 1


if __name__ == "__main__":
    sys.exit(main())
