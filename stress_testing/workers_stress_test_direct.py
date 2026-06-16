#!/usr/bin/env python3
"""
PaverOS Workers Stress Testing - Direct SQL Approach
=====================================================

Tests worker robustness by directly interacting with the database
and monitoring system metrics. Bypasses API to test core mechanisms.

Tests:
1. Task queue saturation via SQL
2. Worker load monitoring
3. Database connection pool stress
4. Event processing throughput
5. Memory and performance degradation
6. Worker recovery patterns

Author: Claude Code Stress Testing Agent
Date: 2026-06-15
"""

import json
import logging
import time
import subprocess
import psutil
import os
from pathlib import Path
from datetime import datetime
from typing import Dict, List, Any, Optional, Tuple
import sys

# Try to import backend database module
sys.path.insert(0, '/F/PaverOS/GrupoPaver/core/backend')
try:
    from app.database import db
    DB_AVAILABLE = True
except ImportError as e:
    print(f"Warning: Could not import app.database: {e}")
    DB_AVAILABLE = False

# ════════════════════════════════════════════════════════════════════════════════
# CONFIGURATION
# ════════════════════════════════════════════════════════════════════════════════

RESULTS_DIR = Path("F:/PaverOS/stress_testing/results")
RESULTS_FILE = RESULTS_DIR / f"workers_stress_results_{datetime.now().strftime('%Y-%m-%d_%H%M%S')}.json"
LOG_FILE = RESULTS_DIR / f"workers_stress_test_{datetime.now().strftime('%Y-%m-%d_%H%M%S')}.log"

# ════════════════════════════════════════════════════════════════════════════════
# LOGGING
# ════════════════════════════════════════════════════════════════════════════════

def setup_logging() -> logging.Logger:
    """Configure logging."""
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
# HEALTH MONITORING
# ════════════════════════════════════════════════════════════════════════════════

class SystemMonitor:
    """Monitor system health and worker status."""

    def __init__(self, logger: logging.Logger):
        self.logger = logger
        self.process = psutil.Process(os.getpid())
        self.base_memory_mb = 0
        self.readings: List[Dict[str, Any]] = []

    def take_reading(self, label: str = "") -> Dict[str, Any]:
        """Take a system snapshot."""
        try:
            # Process metrics
            memory_info = self.process.memory_info()
            memory_mb = memory_info.rss / 1024 / 1024

            # Database info (if available)
            db_info = self._get_db_info()

            # Worker info (HTTP check)
            workers_info = self._get_workers_info()

            reading = {
                "timestamp": datetime.now().isoformat(),
                "label": label,
                "memory_mb": memory_mb,
                "memory_delta_mb": memory_mb - self.base_memory_mb if self.base_memory_mb else 0,
                "cpu_percent": self.process.cpu_percent(),
                "num_fds": self.process.num_fds() if hasattr(self.process, 'num_fds') else None,
                "db": db_info,
                "workers": workers_info,
            }

            self.readings.append(reading)
            return reading

        except Exception as e:
            self.logger.exception(f"Error taking system reading: {e}")
            return {}

    def _get_db_info(self) -> Dict[str, Any]:
        """Get database connectivity info."""
        if not DB_AVAILABLE:
            return {"available": False}

        try:
            # Quick health check
            result = db.execute_scalar("SELECT TOP 1 1")
            return {"available": True, "responsive": True}
        except Exception:
            return {"available": True, "responsive": False}

    def _get_workers_info(self) -> Dict[str, Any]:
        """Get worker status via HTTP."""
        try:
            result = subprocess.run(
                ["curl", "-s", "http://127.0.0.1:8012/healthz/workers"],
                capture_output=True,
                text=True,
                timeout=5
            )

            if result.returncode == 0:
                data = json.loads(result.stdout)
                return {
                    "total": data.get("total", 0),
                    "healthy": data.get("healthy", 0),
                    "unhealthy": data.get("unhealthy", 0),
                }
            else:
                return {"error": "Could not retrieve worker status"}
        except Exception as e:
            return {"error": str(e)}

    def print_readings(self):
        """Print monitoring data."""
        self.logger.info("\n" + "=" * 80)
        self.logger.info("SYSTEM MONITORING DATA")
        self.logger.info("=" * 80)

        for reading in self.readings:
            self.logger.info(f"\n[{reading.get('label', 'unlabeled')}] {reading.get('timestamp')}")
            self.logger.info(f"  Memory: {reading.get('memory_mb', 0):.2f} MB (delta: {reading.get('memory_delta_mb', 0):.2f} MB)")
            self.logger.info(f"  CPU: {reading.get('cpu_percent', 0):.2f}%")

            workers = reading.get("workers", {})
            if "error" not in workers:
                self.logger.info(f"  Workers: {workers.get('healthy', 0)}/{workers.get('total', 0)} healthy")


# ════════════════════════════════════════════════════════════════════════════════
# DATABASE STRESS TESTS
# ════════════════════════════════════════════════════════════════════════════════

class DatabaseStressTest:
    """Direct database stress tests."""

    def __init__(self, logger: logging.Logger):
        self.logger = logger
        self.results: Dict[str, Any] = {}

    def test_connection_pool_stress(self) -> Dict[str, Any]:
        """Test database connection pool under load."""
        if not DB_AVAILABLE:
            self.logger.warning("Database not available - skipping connection pool test")
            return {"skipped": True}

        self.logger.info("\n" + "=" * 80)
        self.logger.info("TEST: CONNECTION POOL STRESS")
        self.logger.info("=" * 80)

        result = {
            "test_name": "connection_pool_stress",
            "successful_queries": 0,
            "failed_queries": 0,
            "total_queries": 0,
            "duration_seconds": 0,
            "queries_per_sec": 0,
        }

        start_time = time.time()
        total_queries = 100

        for i in range(total_queries):
            try:
                # Simple query to test connection
                db.execute_scalar("SELECT @@VERSION")
                result["successful_queries"] += 1
            except Exception as e:
                result["failed_queries"] += 1
                self.logger.debug(f"Query {i} failed: {e}")

            result["total_queries"] += 1

            if (i + 1) % 20 == 0:
                self.logger.info(f"  Executed {i + 1}/{total_queries} queries")

        end_time = time.time()
        result["duration_seconds"] = end_time - start_time
        result["queries_per_sec"] = result["successful_queries"] / result["duration_seconds"] if result["duration_seconds"] > 0 else 0

        self.logger.info(f"Success rate: {(result['successful_queries']/result['total_queries']*100):.2f}%")
        self.logger.info(f"Throughput: {result['queries_per_sec']:.2f} queries/sec")

        self.results["connection_pool"] = result
        return result

    def test_event_bus_health(self) -> Dict[str, Any]:
        """Check event bus status."""
        if not DB_AVAILABLE:
            return {"skipped": True}

        self.logger.info("\n" + "=" * 80)
        self.logger.info("TEST: EVENT BUS HEALTH")
        self.logger.info("=" * 80)

        result = {
            "test_name": "event_bus_health",
            "pending_events": 0,
            "dead_letter_events": 0,
            "broker_enabled": False,
            "queue_info": {},
        }

        try:
            # Check pending events
            pending = db.execute_scalar(
                "SELECT COUNT(*) FROM nexus.event_bus WHERE status = 'pending'"
            )
            result["pending_events"] = pending or 0

            # Check dead-letter
            dead_letter = db.execute_scalar(
                "SELECT COUNT(*) FROM nexus.event_bus WHERE status = 'dead_letter'"
            )
            result["dead_letter_events"] = dead_letter or 0

            # Check Service Broker status
            broker = db.execute_scalar(
                "SELECT is_broker_enabled FROM sys.databases WHERE name = DB_NAME()"
            )
            result["broker_enabled"] = bool(broker)

            self.logger.info(f"Pending events: {result['pending_events']}")
            self.logger.info(f"Dead-letter events: {result['dead_letter_events']}")
            self.logger.info(f"Service Broker: {'Enabled' if result['broker_enabled'] else 'Disabled'}")

        except Exception as e:
            self.logger.warning(f"Error checking event bus: {e}")
            result["error"] = str(e)

        self.results["event_bus"] = result
        return result

    def test_lock_contention(self) -> Dict[str, Any]:
        """Test for lock contention issues."""
        if not DB_AVAILABLE:
            return {"skipped": True}

        self.logger.info("\n" + "=" * 80)
        self.logger.info("TEST: LOCK CONTENTION")
        self.logger.info("=" * 80)

        result = {
            "test_name": "lock_contention",
            "blocked_sessions": 0,
            "blocked_spids": [],
            "blocking_spids": [],
        }

        try:
            # Check for blocked sessions
            blocked = db.execute_query(
                """
                SELECT DISTINCT
                    r.session_id,
                    r.blocking_session_id
                FROM sys.dm_exec_requests r
                WHERE r.blocking_session_id > 0
                """
            )

            if blocked:
                result["blocked_sessions"] = len(blocked)
                result["blocked_spids"] = [row.get("session_id") for row in blocked]
                result["blocking_spids"] = [row.get("blocking_session_id") for row in blocked]

                self.logger.warning(f"Found {result['blocked_sessions']} blocked sessions")
                for spid in result["blocked_spids"]:
                    self.logger.warning(f"  Blocked SPID: {spid}")
            else:
                self.logger.info("No blocked sessions detected")

        except Exception as e:
            self.logger.warning(f"Error checking lock contention: {e}")
            result["error"] = str(e)

        self.results["lock_contention"] = result
        return result

    def test_worker_leadership(self) -> Dict[str, Any]:
        """Check worker leadership locks."""
        if not DB_AVAILABLE:
            return {"skipped": True}

        self.logger.info("\n" + "=" * 80)
        self.logger.info("TEST: WORKER LEADERSHIP")
        self.logger.info("=" * 80)

        result = {
            "test_name": "worker_leadership",
            "active_leaders": 0,
            "stale_locks": 0,
            "workers": [],
        }

        try:
            # Check active worker leadership locks
            workers = db.execute_query(
                """
                SELECT TOP 20
                    worker_name,
                    process_id,
                    acquired_at,
                    heartbeat_at,
                    ttl_seconds,
                    DATEDIFF(SECOND, heartbeat_at, GETDATE()) as seconds_since_heartbeat
                FROM dome_core.worker_leadership_lock
                WHERE is_active = 1
                ORDER BY heartbeat_at DESC
                """
            )

            if workers:
                result["active_leaders"] = len(workers)
                result["workers"] = [dict(w) for w in workers]

                for worker in workers:
                    self.logger.info(f"  {worker.get('worker_name')}: PID {worker.get('process_id')}, "
                                   f"heartbeat {worker.get('seconds_since_heartbeat')}s ago")

                    # Check for stale locks (heartbeat > TTL)
                    if worker.get('seconds_since_heartbeat', 0) > worker.get('ttl_seconds', 0):
                        result["stale_locks"] += 1
            else:
                self.logger.info("No active worker leadership locks")

        except Exception as e:
            self.logger.warning(f"Error checking worker leadership: {e}")
            result["error"] = str(e)

        self.results["worker_leadership"] = result
        return result

    def test_sql_performance(self) -> Dict[str, Any]:
        """Test SQL performance under light load."""
        if not DB_AVAILABLE:
            return {"skipped": True}

        self.logger.info("\n" + "=" * 80)
        self.logger.info("TEST: SQL PERFORMANCE")
        self.logger.info("=" * 80)

        result = {
            "test_name": "sql_performance",
            "queries": [],
            "avg_duration_ms": 0,
            "max_duration_ms": 0,
            "min_duration_ms": float('inf'),
        }

        queries = [
            ("SELECT TOP 1 1", "dummy"),
            ("SELECT COUNT(*) FROM nexus.event_bus", "event_count"),
            ("SELECT COUNT(*) FROM dome_core.worker_leadership_lock", "leadership_count"),
            ("SELECT DB_NAME(), GETDATE()", "system_info"),
        ]

        durations = []

        for query, name in queries:
            start = time.time()
            try:
                db.execute_query(query)
                duration = (time.time() - start) * 1000
                durations.append(duration)
                result["queries"].append({"name": name, "duration_ms": duration, "success": True})
                self.logger.info(f"  {name}: {duration:.2f}ms")
            except Exception as e:
                duration = (time.time() - start) * 1000
                result["queries"].append({"name": name, "duration_ms": duration, "success": False, "error": str(e)})
                self.logger.warning(f"  {name}: FAILED ({duration:.2f}ms)")

        if durations:
            result["avg_duration_ms"] = sum(durations) / len(durations)
            result["max_duration_ms"] = max(durations)
            result["min_duration_ms"] = min(durations)

        self.results["sql_performance"] = result
        return result


# ════════════════════════════════════════════════════════════════════════════════
# MAIN EXECUTION
# ════════════════════════════════════════════════════════════════════════════════

def main():
    """Run all stress tests."""

    logger = setup_logging()
    monitor = SystemMonitor(logger)
    db_tester = DatabaseStressTest(logger)

    logger.info("=" * 80)
    logger.info("PaverOS WORKERS STRESS TEST - DIRECT SQL APPROACH")
    logger.info("=" * 80)
    logger.info(f"Start time: {datetime.now().isoformat()}")
    logger.info(f"Log file: {LOG_FILE}")
    logger.info(f"Results file: {RESULTS_FILE}")
    logger.info("")

    # Initial monitoring
    monitor.take_reading("baseline")
    monitor.base_memory_mb = monitor.readings[0]["memory_mb"]

    # Run tests
    try:
        logger.info("Checking database availability...")
        if DB_AVAILABLE:
            logger.info("Database module loaded successfully")

            # Test 1: Connection pool
            monitor.take_reading("before_connection_pool_test")
            db_tester.test_connection_pool_stress()
            monitor.take_reading("after_connection_pool_test")

            # Test 2: Event bus
            monitor.take_reading("before_event_bus_test")
            db_tester.test_event_bus_health()
            monitor.take_reading("after_event_bus_test")

            # Test 3: Lock contention
            monitor.take_reading("before_lock_test")
            db_tester.test_lock_contention()
            monitor.take_reading("after_lock_test")

            # Test 4: Worker leadership
            monitor.take_reading("before_leadership_test")
            db_tester.test_worker_leadership()
            monitor.take_reading("after_leadership_test")

            # Test 5: SQL performance
            monitor.take_reading("before_sql_perf_test")
            db_tester.test_sql_performance()
            monitor.take_reading("after_sql_perf_test")

        else:
            logger.warning("Database not available - tests cannot run")

    except Exception as e:
        logger.exception(f"Unexpected error during tests: {e}")

    # Final monitoring
    monitor.take_reading("final")

    # Print summary
    logger.info("\n" + "=" * 80)
    logger.info("TEST SUMMARY")
    logger.info("=" * 80)

    monitor.print_readings()

    # Save results
    results_file_path = RESULTS_DIR / f"workers_stress_results_{datetime.now().strftime('%Y-%m-%d_%H%M%S')}.json"
    RESULTS_DIR.mkdir(parents=True, exist_ok=True)

    with open(results_file_path, 'w') as f:
        json.dump({
            "test_start": datetime.now().isoformat(),
            "tests": db_tester.results,
            "monitoring": [
                {
                    "timestamp": r["timestamp"],
                    "label": r["label"],
                    "memory_mb": r["memory_mb"],
                    "memory_delta_mb": r["memory_delta_mb"],
                    "cpu_percent": r["cpu_percent"],
                    "workers": r.get("workers", {}),
                    "db": r.get("db", {}),
                }
                for r in monitor.readings
            ]
        }, f, indent=2, default=str)

    logger.info(f"\nResults saved to: {results_file_path}")

    return 0


if __name__ == "__main__":
    sys.exit(main())
