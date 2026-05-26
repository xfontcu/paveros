"""
Mega-simulación 100 sesiones concurrentes contra prod PaverBD.

Cada sesión simula un operador/técnico realista:
  - dev-login → obtiene JWT
  - secuencia de 8 GETs típicos (dashboard, dies, components, spare-parts,
    work-orders, telemetry dashboard, kanban, sidebar)
  - 1 ciclo sustained ~60s con sleeps aleatorios 200-1500ms entre requests

Reporta: latency p50/p95/p99, throughput RPS, errores por endpoint, pool BD.

NOTA: usa el token del Director (única cuenta real). 100 sesiones distintas
HTTPX pool, todas con mismo JWT. Stress test del backend/pool/audit,
no test multi-tenant (que requeriría 100 staff reales).

Uso:
    python F:\\PaverOS\\backend\\scripts\\mega_simulation.py
    python F:\\PaverOS\\backend\\scripts\\mega_simulation.py --users 100 --duration 60
"""
from __future__ import annotations
import argparse
import asyncio
import json
import statistics
import sys
import time
from collections import defaultdict
from random import uniform

import httpx


API = "http://localhost:8012"

# Endpoints típicos lectura — todos auth requerido, lecturas frecuentes.
READ_ENDPOINTS = [
    # Canónicas verificadas 2026-05-23 contra backend para evitar 307 redirects:
    # endpoints con `@router.get("/")` bajo prefix → con trailing slash
    # endpoints con `@router.get("/xxx")` específico → sin trailing slash
    "/api/v1/dies/",
    "/api/v1/components/",
    "/api/v1/spare-parts/",
    "/api/v1/work-orders/",
    "/api/v1/telemetry/dashboard",
    "/api/v1/ui/sidebar/",
    "/api/v1/companies",
]


async def get_token() -> str:
    async with httpx.AsyncClient(base_url=API, timeout=10) as c:
        r = await c.post("/api/v1/auth/dev-login")
        r.raise_for_status()
        return r.json()["access_token"]


async def session_loop(
    user_idx: int,
    token: str,
    duration_s: float,
    metrics: dict,
) -> None:
    headers = {"Authorization": f"Bearer {token}"}
    end_at = time.monotonic() + duration_s
    iteration = 0
    async with httpx.AsyncClient(base_url=API, headers=headers, timeout=15) as c:
        while time.monotonic() < end_at:
            ep = READ_ENDPOINTS[iteration % len(READ_ENDPOINTS)]
            t0 = time.monotonic()
            try:
                r = await c.get(ep)
                elapsed = time.monotonic() - t0
                metrics["latencies"][ep].append(elapsed)
                metrics["status_counts"][(ep, r.status_code)] += 1
                if r.status_code >= 400:
                    metrics["errors"].append((ep, r.status_code, r.text[:120]))
            except Exception as e:
                metrics["latencies"][ep].append(time.monotonic() - t0)
                metrics["errors"].append((ep, "EXC", str(e)[:120]))
                metrics["status_counts"][(ep, "EXC")] += 1
            iteration += 1
            await asyncio.sleep(uniform(0.2, 1.5))


async def pool_metrics() -> dict | None:
    """Llama al endpoint de health/pool si existe. Skip silencioso si no."""
    try:
        async with httpx.AsyncClient(base_url=API, timeout=5) as c:
            r = await c.get("/api/v1/health/pool")
            if r.status_code == 200:
                return r.json()
    except Exception:
        pass
    return None


async def run(n_users: int, duration_s: float) -> int:
    print(f"=== MEGA-SIMULACIÓN ===", flush=True)
    print(f"Users: {n_users}", flush=True)
    print(f"Duration: {duration_s}s", flush=True)
    print(f"Endpoints: {len(READ_ENDPOINTS)}", flush=True)
    print()

    print("[1] Auth dev-login...", flush=True)
    token = await get_token()
    print(f"    JWT OK ({len(token)} chars)", flush=True)

    print("[2] Pool BEFORE...", flush=True)
    pool_before = await pool_metrics()
    if pool_before:
        print(f"    {pool_before}", flush=True)

    print(f"[3] Lanzando {n_users} sesiones concurrentes...", flush=True)
    metrics = {
        "latencies": defaultdict(list),
        "status_counts": defaultdict(int),
        "errors": [],
    }
    start = time.monotonic()
    tasks = [asyncio.create_task(session_loop(i, token, duration_s, metrics)) for i in range(n_users)]
    await asyncio.gather(*tasks)
    total_elapsed = time.monotonic() - start

    print(f"[4] Pool AFTER...", flush=True)
    pool_after = await pool_metrics()
    if pool_after:
        print(f"    {pool_after}", flush=True)

    # --- Cálculo métricas ---
    print()
    print("=" * 70)
    print(f"RESULTADOS — {total_elapsed:.1f}s total")
    print("=" * 70)

    total_reqs = sum(len(v) for v in metrics["latencies"].values())
    total_errors = sum(1 for _, st in [(e[0], e[1]) for e in metrics["errors"]])
    rps = total_reqs / total_elapsed if total_elapsed else 0
    err_pct = (total_errors / total_reqs * 100) if total_reqs else 0

    print(f"Total requests:  {total_reqs}")
    print(f"Total errors:    {total_errors} ({err_pct:.2f}%)")
    print(f"Throughput:      {rps:.1f} RPS")
    print()

    print(f"{'Endpoint':<35} {'count':>7} {'p50_ms':>8} {'p95_ms':>8} {'p99_ms':>8} {'max_ms':>8}")
    print("-" * 80)
    for ep in sorted(metrics["latencies"].keys()):
        lat = sorted(metrics["latencies"][ep])
        n = len(lat)
        if not n:
            continue
        p50 = lat[int(n * 0.5)] * 1000
        p95 = lat[min(int(n * 0.95), n - 1)] * 1000
        p99 = lat[min(int(n * 0.99), n - 1)] * 1000
        mx = max(lat) * 1000
        print(f"{ep:<35} {n:>7} {p50:>8.1f} {p95:>8.1f} {p99:>8.1f} {mx:>8.1f}")
    print()

    # Status codes
    print("Status codes:")
    by_status = defaultdict(int)
    for (ep, st), cnt in metrics["status_counts"].items():
        by_status[st] += cnt
    for st in sorted(by_status.keys(), key=str):
        print(f"  {st}: {by_status[st]}")

    # Errors sample
    if metrics["errors"]:
        print()
        print(f"Errors sample (primeros 5 de {len(metrics['errors'])}):")
        for e in metrics["errors"][:5]:
            print(f"  - {e}")

    print()
    return 0 if err_pct < 5 else 1


def main() -> int:
    p = argparse.ArgumentParser()
    p.add_argument("--users", type=int, default=100)
    p.add_argument("--duration", type=float, default=60)
    args = p.parse_args()
    return asyncio.run(run(args.users, args.duration))


if __name__ == "__main__":
    sys.exit(main())
