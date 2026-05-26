"""Smoke programatico del flujo If-Match / 409 / ETag (ADR-014).

Simula 2 navegadores concurrentes editando el mismo recurso.
NO valida el modal frontend (requiere pixels), pero SI valida el contrato
cliente-servidor completo: ETag captura, If-Match injection, 409 con
current_token, 428 si If-Match ausente en strict mode.

Usa httpx contra backend en :8012 + dev-login (modo IMPLEMENTACION).
"""
from __future__ import annotations

import base64
import sys

import httpx


BASE = "http://localhost:8012"
API = f"{BASE}/api/v1"


def login_session() -> httpx.Client:
    """Crear cliente httpx con cookie autenticada via dev-login con retry.

    Backend tiene path-rate-limit en auth/dev-login. Si 429, espera retry-after
    o por defecto 10s y reintenta hasta 5 veces.
    """
    import time
    c = httpx.Client(base_url=BASE, timeout=15.0)
    for attempt in range(1, 6):
        r = c.post(f"{API}/auth/dev-login")
        if r.status_code == 200:
            break
        if r.status_code == 429:
            wait_s = 12 * attempt
            print(f"[WAIT] 429 rate-limit auth_login. Reintento {attempt}/5 en {wait_s}s...")
            time.sleep(wait_s)
            continue
        raise SystemExit(f"dev-login failed: {r.status_code} {r.text}")
    else:
        raise SystemExit("dev-login: 5 reintentos sin exito por rate-limit")
    me = c.get(f"{API}/auth/me")
    if me.status_code != 200:
        raise SystemExit(f"/auth/me failed: {me.status_code}")
    print(f"[OK] Login dev-login. user={me.json().get('email', '?')}")
    return c


def pick_wo(client: httpx.Client) -> str:
    """Localiza una WO activa para usar de cobaya."""
    r = client.get(f"{API}/work-orders/", params={"page": 1, "page_size": 1})
    r.raise_for_status()
    data = r.json()
    if isinstance(data, dict):
        items = data.get("items") or data.get("results") or []
    elif isinstance(data, list):
        items = data
    else:
        raise SystemExit(f"Respuesta /work-orders/ tipo inesperado: {type(data)}")
    if not items:
        raise SystemExit("No hay work_orders disponibles para smoke")
    wo_id = items[0].get("id") or items[0].get("wo_id")
    if not wo_id:
        raise SystemExit(f"work_order sin id: {items[0]}")
    print(f"[OK] WO cobaya: {wo_id}")
    return wo_id


def get_etag(client: httpx.Client, wo_id: str) -> tuple[str, dict]:
    """GET WO devuelve ETag header + body."""
    r = client.get(f"{API}/work-orders/{wo_id}")
    r.raise_for_status()
    etag = r.headers.get("etag") or r.headers.get("ETag")
    if not etag:
        raise SystemExit(f"GET /work-orders/{wo_id} NO devuelve ETag header (regresion ADR-014)")
    print(f"[OK] ETag capturado: {etag[:20]}...")
    return etag, r.json()


def update_wo(client: httpx.Client, wo_id: str, if_match: str | None, description: str) -> httpx.Response:
    """PUT WO con If-Match optional."""
    headers = {"If-Match": if_match} if if_match else {}
    return client.put(
        f"{API}/work-orders/{wo_id}",
        json={"description": description},
        headers=headers,
    )


def test_etag_present(client: httpx.Client, wo_id: str) -> None:
    print("\n=== Test 1: GET devuelve ETag ===")
    etag, _ = get_etag(client, wo_id)
    try:
        bytes_decoded = base64.b64decode(etag)
        if len(bytes_decoded) != 8:
            raise SystemExit(f"ETag debe ser base64 de 8 bytes, son {len(bytes_decoded)}")
    except Exception as e:
        raise SystemExit(f"ETag no es base64 valido: {e}")
    print(f"[PASS] ETag valido base64(8 bytes)")


def test_if_match_match_ok(client: httpx.Client, wo_id: str) -> str:
    """PUT con If-Match correcto ->200 OK. Returns nuevo ETag."""
    print("\n=== Test 2: PUT con If-Match correcto ->200 ===")
    etag, body = get_etag(client, wo_id)
    original_desc = body.get("description", "")
    r = update_wo(client, wo_id, etag, f"smoke-test-A {original_desc[:50]}")
    if r.status_code != 200:
        raise SystemExit(f"PUT con If-Match correcto fallo: {r.status_code} {r.text}")
    print(f"[PASS] PUT 200 OK, response={r.text[:80]}")
    # Restore original
    new_etag, _ = get_etag(client, wo_id)
    update_wo(client, wo_id, new_etag, original_desc)
    return new_etag


def test_if_match_stale_409(client: httpx.Client, wo_id: str) -> None:
    """2 clientes: A actualiza, B intenta con ETag stale ->409."""
    print("\n=== Test 3: 2 clientes concurrentes ->409 ===")
    etag_initial, body = get_etag(client, wo_id)
    original_desc = body.get("description", "")

    # Cliente A actualiza primero ->ETag cambia
    r_a = update_wo(client, wo_id, etag_initial, f"smoke-test-cliente-A-{original_desc[:30]}")
    if r_a.status_code != 200:
        raise SystemExit(f"Cliente A PUT fallo: {r_a.status_code} {r_a.text}")
    print(f"[OK] Cliente A PUT 200")

    # Cliente B intenta con ETag stale (el inicial) ->debe ser 409
    r_b = update_wo(client, wo_id, etag_initial, f"smoke-test-cliente-B-{original_desc[:30]}")
    if r_b.status_code != 409:
        raise SystemExit(f"Cliente B esperaba 409, recibio {r_b.status_code} {r_b.text}")
    body_b = r_b.json()
    detail = body_b.get("detail")
    if not isinstance(detail, dict):
        raise SystemExit(f"409 body.detail debe ser dict, es {type(detail)}: {body_b}")
    if "current_token" not in detail:
        raise SystemExit(f"409 body.detail debe incluir current_token: {detail}")
    if detail.get("table") != "maintenance.work_orders":
        raise SystemExit(f"409 table erroneo: {detail.get('table')}")
    print(f"[PASS] Cliente B 409 Conflict + current_token={detail['current_token'][:20]}... + table={detail['table']}")

    # Restore original
    new_etag, _ = get_etag(client, wo_id)
    update_wo(client, wo_id, new_etag, original_desc)
    print(f"[OK] Estado original restaurado")


def test_if_match_missing(client: httpx.Client, wo_id: str) -> None:
    """PUT sin If-Match ->permissive 200 o strict 428."""
    print("\n=== Test 4: PUT sin If-Match (depende de OPTIMISTIC_LOCK_ENFORCEMENT) ===")
    _, body = get_etag(client, wo_id)
    original_desc = body.get("description", "")
    r = update_wo(client, wo_id, None, f"smoke-test-no-ifmatch-{original_desc[:20]}")
    if r.status_code == 428:
        print(f"[PASS] 428 Precondition Required (strict mode activo)")
        detail = r.json().get("detail", {})
        if isinstance(detail, dict) and detail.get("hint"):
            print(f"      hint: {detail['hint'][:80]}")
    elif r.status_code == 200:
        print(f"[PASS] 200 OK (modo permissive — esperado si SYSTEM_MODE != NORMAL)")
        # Restore
        new_etag, _ = get_etag(client, wo_id)
        update_wo(client, wo_id, new_etag, original_desc)
    else:
        raise SystemExit(f"PUT sin If-Match codigo inesperado: {r.status_code} {r.text}")


def main() -> int:
    print("=" * 60)
    print("SMOKE 409/428 ADR-014 — programatico via httpx (sin UI)")
    print("=" * 60)
    client = login_session()
    wo_id = pick_wo(client)
    test_etag_present(client, wo_id)
    test_if_match_match_ok(client, wo_id)
    test_if_match_stale_409(client, wo_id)
    test_if_match_missing(client, wo_id)
    print("\n" + "=" * 60)
    print("SMOKE COMPLETO — 4/4 tests passed")
    print("=" * 60)
    return 0


if __name__ == "__main__":
    sys.exit(main())
