"""
Profiler dedicado para /api/v1/dies — escala 1/5/50/100 concurrent y
reporta latency p50/p95/p99 + DMV snapshot durante la carga.

Identifica si el bottleneck es:
  - Pool exhaustion (DMV: tasks en waiting RESOURCE_SEMAPHORE).
  - Lock contention (DMV: LCK_M_*).
  - I/O (DMV: PAGEIOLATCH_*).
  - CPU/recompile (DMV: SOS_SCHEDULER_YIELD).
  - RLS slowness (compare con endpoint sin RLS).
"""
from __future__ import annotations
import asyncio
import statistics
import subprocess
import sys
import time

import httpx

API = "http://localhost:8012"
ENDPOINT = "/api/v1/dies?page_size=20"


async def get_token() -> str:
    async with httpx.AsyncClient(base_url=API, timeout=10) as c:
        r = await c.post("/api/v1/auth/dev-login")
        r.raise_for_status()
        return r.json()["access_token"]


async def one_request(client: httpx.AsyncClient) -> tuple[float, int]:
    t0 = time.monotonic()
    try:
        r = await client.get(ENDPOINT)
        elapsed = time.monotonic() - t0
        return elapsed, r.status_code
    except Exception as e:
        return time.monotonic() - t0, -1


async def burst(n_concurrent: int, token: str) -> list[tuple[float, int]]:
    headers = {"Authorization": f"Bearer {token}"}
    async with httpx.AsyncClient(
        base_url=API, headers=headers, timeout=180
    ) as c:
        tasks = [one_request(c) for _ in range(n_concurrent)]
        results = await asyncio.gather(*tasks)
    return results


def dmv_snapshot() -> str:
    """Captura sys.dm_exec_requests + waits actuales."""
    sql = """
    SET NOCOUNT ON;
    SELECT TOP 20
        r.session_id, r.status, r.command,
        r.wait_type, r.wait_time AS wait_ms,
        r.cpu_time, r.total_elapsed_time,
        DB_NAME(r.database_id) AS db
    FROM sys.dm_exec_requests r
    WHERE r.session_id > 50 AND r.session_id <> @@SPID
    ORDER BY r.total_elapsed_time DESC;

    SELECT 'pool_metrics' AS kind,
        (SELECT COUNT(*) FROM sys.dm_exec_sessions WHERE database_id=DB_ID('PaverBD') AND is_user_process=1) AS user_sessions,
        (SELECT COUNT(*) FROM sys.dm_exec_connections WHERE auth_scheme='SQL') AS sql_conns;
    """
    r = subprocess.run(
        ["sqlcmd", "-S", "localhost", "-d", "PaverBD", "-E", "-h-1", "-W", "-Q", sql],
        capture_output=True, text=True, timeout=20, encoding="utf-8", errors="replace",
    )
    return r.stdout if r.returncode == 0 else r.stderr


def report(label: str, results: list[tuple[float, int]]) -> None:
    times = sorted(r[0] for r in results)
    statuses = [r[1] for r in results]
    n = len(times)
    p50 = times[int(n * 0.5)] * 1000
    p95 = times[min(int(n * 0.95), n - 1)] * 1000
    p99 = times[min(int(n * 0.99), n - 1)] * 1000
    mx = max(times) * 1000
    ok = sum(1 for s in statuses if 200 <= s < 400)
    err = sum(1 for s in statuses if s < 0 or s >= 400)
    print(f"  [{label:<12}] n={n} p50={p50:.0f}ms p95={p95:.0f}ms p99={p99:.0f}ms max={mx:.0f}ms ok={ok} err={err}")


async def main() -> int:
    print("=== /dies profiler ===")
    token = await get_token()
    print(f"JWT OK")

    print("\n[STEP 1] Baseline 1 request (warm-up cache)")
    r = await burst(1, token)
    report("warmup", r)
    r = await burst(1, token)
    report("baseline", r)

    print("\n[STEP 2] DMV snapshot ANTES de carga")
    print(dmv_snapshot()[:1500])

    print("\n[STEP 3] Burst 5 concurrent")
    r = await burst(5, token)
    report("5 conc", r)

    print("\n[STEP 4] Burst 50 concurrent")
    r = await burst(50, token)
    report("50 conc", r)

    print("\n[STEP 5] Burst 100 concurrent (con DMV simultáneo)")
    # Lanzar burst + snapshot DMV en mitad
    burst_task = asyncio.create_task(burst(100, token))
    await asyncio.sleep(0.5)  # dejar arrancar
    snap = dmv_snapshot()
    r = await burst_task
    report("100 conc", r)

    print("\n[STEP 6] DMV durante burst 100:")
    print(snap[:2500])

    print("\n[STEP 7] DMV DESPUÉS:")
    print(dmv_snapshot()[:1500])

    return 0


if __name__ == "__main__":
    sys.exit(asyncio.run(main()))
