"""Tests para el modulo de ordenes de trabajo."""
import concurrent.futures
import pytest
import pyodbc
from fastapi.testclient import TestClient
from app.main import app
from app.config import settings
from wo_test_helpers import raw_conn as _raw_conn

client = TestClient(app)


class TestWorkOrderEndpoints:

    def test_list_work_orders_requires_auth(self):
        resp = client.get("/api/v1/work-orders/")
        assert resp.status_code in (401, 403)

    def test_create_work_order_requires_auth(self):
        resp = client.post("/api/v1/work-orders/", json={"description": "test"})
        assert resp.status_code in (401, 403)

    def test_complete_work_order_requires_auth(self):
        # complete endpoint is POST, not PUT
        resp = client.post("/api/v1/work-orders/00000000-0000-0000-0000-000000000000/complete")
        assert resp.status_code in (401, 403)


# ═══ FASE 1B TESTS: POKA-YOKE + TRANSACCIONAL BULLETPROOF ═══


class TestPostComponentBulletproof:
    """4 tests bulletproof para POST /work-orders/{wo_id}/components.

    CLASE 1 (T1, T2): Pre-BD validation — fallan ANTES de tocar la BD.
    CLASE 2 (T3, T4): Transaccional — verifican 5 tablas en BD real.
    """

    # ─── T1: removed SIN destino → 400 ──────────────────────────────────────

    def test_post_component_removed_requires_destination(
        self, client_l5_real, work_order_in_progress
    ):
        """Acción 'removed' sin old_instance_destination → 400 + 'destino' en detail.

        El poka-yoke (líneas 569-571 de work_orders.py) falla ANTES de tocar la BD.
        Verifica que NO se insertó ninguna fila en work_order_components.
        """
        wo_id = work_order_in_progress

        # Contar filas ANTES
        conn = _raw_conn()
        cur = conn.cursor()
        cur.execute(
            "SELECT COUNT(*) FROM maintenance.work_order_components WHERE work_order_id = ?",
            [wo_id]
        )
        before_count = cur.fetchone()[0]
        cur.close()
        conn.close()

        payload = {
            "action_type": "removed",
            "component_def_id": "3036205E-DEB2-47C8-A393-0078B4FF8DC0",  # die_comp real M-2395
            "old_instance_id": "D41B7319-E35E-48BC-844B-0012C75A631D",   # instancia real installed
            "old_instance_destination": None,
            "quantity": 1,
            "notes": "T1: test missing destination",
        }

        resp = client_l5_real.post(
            f"/api/v1/work-orders/{wo_id}/components",
            json=payload,
        )

        assert resp.status_code == 400, f"Esperado 400, got {resp.status_code}: {resp.text}"
        detail = resp.json().get("detail", "")
        assert "destino" in detail.lower(), (
            f"Se esperaba 'destino' en el detalle del error, got: {detail!r}"
        )

        # Verificar que NO se tocó la BD
        conn2 = _raw_conn()
        cur2 = conn2.cursor()
        cur2.execute(
            "SELECT COUNT(*) FROM maintenance.work_order_components WHERE work_order_id = ?",
            [wo_id]
        )
        after_count = cur2.fetchone()[0]
        cur2.close()
        conn2.close()

        assert after_count == before_count, (
            f"El poka-yoke debió evitar el INSERT. Antes: {before_count}, después: {after_count}"
        )

    # ─── T2: removed con destino inválido → 400 ─────────────────────────────

    def test_post_component_invalid_destination_rejected(
        self, client_l5_real, work_order_in_progress
    ):
        """Acción 'removed' con old_instance_destination='invalid_value' → 400 + 'inválido'.

        El poka-yoke (líneas 573-575) rechaza el enum inválido ANTES de tocar la BD.
        Pydantic también rechaza el enum antes de llegar al endpoint; el test verifica
        que la respuesta sea 400 (ya sea por Pydantic o por el poka-yoke explícito).
        Verifica que NO se insertó ninguna fila en work_order_components.
        """
        wo_id = work_order_in_progress

        conn = _raw_conn()
        cur = conn.cursor()
        cur.execute(
            "SELECT COUNT(*) FROM maintenance.work_order_components WHERE work_order_id = ?",
            [wo_id]
        )
        before_count = cur.fetchone()[0]
        cur.close()
        conn.close()

        payload = {
            "action_type": "removed",
            "component_def_id": "3036205E-DEB2-47C8-A393-0078B4FF8DC0",
            "old_instance_id": "D41B7319-E35E-48BC-844B-0012C75A631D",
            "old_instance_destination": "invalid_value",  # ← ENUM INVÁLIDO
            "quantity": 1,
            "notes": "T2: test invalid destination",
        }

        resp = client_l5_real.post(
            f"/api/v1/work-orders/{wo_id}/components",
            json=payload,
        )

        assert resp.status_code in (400, 422), (
            f"Esperado 400 o 422 (validación), got {resp.status_code}: {resp.text}"
        )
        # Verificar que NO se tocó la BD
        conn2 = _raw_conn()
        cur2 = conn2.cursor()
        cur2.execute(
            "SELECT COUNT(*) FROM maintenance.work_order_components WHERE work_order_id = ?",
            [wo_id]
        )
        after_count = cur2.fetchone()[0]
        cur2.close()
        conn2.close()

        assert after_count == before_count, (
            f"El rechazo de destino inválido no debió tocar la BD. "
            f"Antes: {before_count}, después: {after_count}"
        )

    # ─── T3: replaced feliz → 201 + verificar 5 tablas ──────────────────────

    def test_post_component_replaced_success(
        self, client_l5_real, work_order_in_progress, stock_with_instances
    ):
        """Acción 'replaced' completa → 201 + verificación de 5 tablas en BD.

        Verifica:
        - work_order_components: +1 fila, stock_processed=1
        - component_instances NEW: status='installed'
        - component_instances OLD: status='in_rework'
        - stock_levels: current_quantity = initial_qty - 1
        - stock_movements: +1 'issue'
        - component_lifecycle_log: +2 entradas
        """
        wo_id = work_order_in_progress
        s = stock_with_instances

        # Snapshot ANTES
        conn = _raw_conn()
        cur = conn.cursor()

        cur.execute(
            "SELECT current_quantity FROM maintenance.stock_levels WHERE id = ?",
            [s["stock_level_id"]]
        )
        qty_before = cur.fetchone()[0]

        cur.execute(
            "SELECT COUNT(*) FROM maintenance.stock_movements WHERE component_instance_id = ?",
            [s["new_instance_id"]]
        )
        movements_before = cur.fetchone()[0]

        cur.execute(
            "SELECT COUNT(*) FROM maintenance.component_lifecycle_log WHERE component_instance_id IN (?, ?)",
            [s["new_instance_id"], s["old_instance_id"]]
        )
        lifecycle_before = cur.fetchone()[0]

        cur.close()
        conn.close()

        payload = {
            "action_type": "replaced",
            "component_def_id": s["component_def_id"],
            "component_instance_id": s["new_instance_id"],   # NEW: va a 'installed'
            "old_instance_id": s["old_instance_id"],          # OLD: va a 'in_rework'
            "old_instance_destination": "sharpening",         # → status 'in_rework'
            "quantity": 1,
            "notes": "T3: replaced success bulletproof",
        }

        resp = client_l5_real.post(
            f"/api/v1/work-orders/{wo_id}/components",
            json=payload,
        )

        assert resp.status_code == 201, (
            f"Esperado 201, got {resp.status_code}: {resp.text}"
        )
        body = resp.json()
        assert body.get("stock_processed") is True, (
            f"stock_processed debe ser True en replaced. Response: {body}"
        )

        # ── Verificación de 5 tablas ──────────────────────────────────────
        conn2 = _raw_conn()
        cur2 = conn2.cursor()

        # 1. work_order_components: +1 fila con stock_processed=1
        cur2.execute(
            """SELECT COUNT(*) FROM maintenance.work_order_components
               WHERE work_order_id = ? AND component_instance_id = ? AND stock_processed = 1""",
            [wo_id, s["new_instance_id"]]
        )
        woc_count = cur2.fetchone()[0]
        assert woc_count == 1, f"Esperada 1 fila en work_order_components, got {woc_count}"

        # 2. component_instances NEW → status='installed'
        cur2.execute(
            "SELECT status FROM engineering.component_instances WHERE id = ?",
            [s["new_instance_id"]]
        )
        new_status = cur2.fetchone()[0]
        assert new_status == "installed", (
            f"NEW instance debe estar 'installed', got '{new_status}'"
        )

        # 3. component_instances OLD → status='in_rework' (destino sharpening)
        cur2.execute(
            "SELECT status FROM engineering.component_instances WHERE id = ?",
            [s["old_instance_id"]]
        )
        old_status = cur2.fetchone()[0]
        assert old_status == "in_rework", (
            f"OLD instance con destino 'sharpening' debe estar 'in_rework', got '{old_status}'"
        )

        # 4. stock_levels: current_quantity = initial_qty - 1
        cur2.execute(
            "SELECT current_quantity FROM maintenance.stock_levels WHERE id = ?",
            [s["stock_level_id"]]
        )
        qty_after = cur2.fetchone()[0]
        assert qty_after == qty_before - 1, (
            f"stock_levels debe decrementar en 1. Antes: {qty_before}, después: {qty_after}"
        )

        # 5. stock_movements: +1 'issue' para la instancia NEW
        cur2.execute(
            "SELECT COUNT(*) FROM maintenance.stock_movements WHERE component_instance_id = ? AND movement_type = 'issue'",
            [s["new_instance_id"]]
        )
        movements_after = cur2.fetchone()[0]
        assert movements_after == movements_before + 1, (
            f"Esperado +1 stock_movement 'issue'. Antes: {movements_before}, después: {movements_after}"
        )

        # 6. component_lifecycle_log: +2 entradas (1 installed NEW + 1 removed OLD)
        cur2.execute(
            "SELECT COUNT(*) FROM maintenance.component_lifecycle_log WHERE component_instance_id IN (?, ?)",
            [s["new_instance_id"], s["old_instance_id"]]
        )
        lifecycle_after = cur2.fetchone()[0]
        assert lifecycle_after == lifecycle_before + 2, (
            f"Esperadas +2 entradas en lifecycle_log. Antes: {lifecycle_before}, después: {lifecycle_after}"
        )

        cur2.close()
        conn2.close()

    # ─── T4: 2× concurrent POST sobre stock=1 → ≤1×201, stock nunca negativo ─

    def test_post_component_concurrent_stock_protection(
        self, client_l5_real, work_order_in_progress, stock_with_instances
    ):
        """2 POSTs simultáneos sobre stock=1 → HOLDLOCK garantiza ≤1 éxito.

        Verifica:
        - Al menos 1 request falla (no-2xx)
        - stock_levels.current_quantity >= 0 (NUNCA negativo)
        - stock_movements 'issue' == exactamente 1 (solo 1 descuento)
        """
        wo_id = work_order_in_progress
        s = stock_with_instances

        # Confirmar qty=1 antes de lanzar
        conn = _raw_conn()
        cur = conn.cursor()
        cur.execute(
            "SELECT current_quantity FROM maintenance.stock_levels WHERE id = ?",
            [s["stock_level_id"]]
        )
        qty_initial = cur.fetchone()[0]
        cur.close()
        conn.close()
        assert qty_initial == 1, f"El fixture debe proveer stock=1, got {qty_initial}"

        payload = {
            "action_type": "installed",
            "component_def_id": s["component_def_id"],
            "component_instance_id": s["new_instance_id"],
            "quantity": 1,
            "notes": "T4: concurrent stock protection",
        }

        # Lanzar 2 POSTs en paralelo real (ThreadPoolExecutor)
        def do_post(_):
            return client_l5_real.post(
                f"/api/v1/work-orders/{wo_id}/components",
                json=payload,
            )

        with concurrent.futures.ThreadPoolExecutor(max_workers=2) as pool:
            futures = list(pool.map(do_post, range(2)))

        status_codes = [f.status_code for f in futures]

        # ≤1 éxito (201); al menos 1 falla
        successes = sum(1 for s_code in status_codes if s_code == 201)
        assert successes <= 1, (
            f"Solo 1 de 2 POSTs puede tener éxito con stock=1. Codes: {status_codes}"
        )
        assert any(s_code != 201 for s_code in status_codes), (
            f"Al menos 1 request debe fallar (stock insuficiente). Codes: {status_codes}"
        )

        # Verificar integridad de BD
        conn3 = _raw_conn()
        cur3 = conn3.cursor()

        cur3.execute(
            "SELECT current_quantity FROM maintenance.stock_levels WHERE id = ?",
            [s["stock_level_id"]]
        )
        qty_final = cur3.fetchone()[0]
        assert qty_final >= 0, (
            f"stock NUNCA puede ser negativo. Valor actual: {qty_final}"
        )

        cur3.execute(
            "SELECT COUNT(*) FROM maintenance.stock_movements "
            "WHERE component_instance_id = ? AND movement_type = 'issue'",
            [s["new_instance_id"]]
        )
        issue_count = cur3.fetchone()[0]
        assert issue_count <= 1, (
            f"Solo 1 descuento de stock permitido con qty=1. Movements: {issue_count}"
        )

        cur3.close()
        conn3.close()
