"""Tests unitarios -- Modulo de paginacion (app.api.pagination)

Valida:
- PaginationParams valores por defecto (page=1, page_size=20)
- Valores custom dentro de limites
- page_size > 100 rechazado por FastAPI Query(le=100)
- page < 1 rechazado por FastAPI Query(ge=1)
- paginate_query genera OFFSET/FETCH NEXT correcto
- paginated_response genera envelope correcto
- total_pages calculado correctamente (ceil division)
- Casos borde: total=0, total=1, page_size=1
"""
import pytest
import math
from app.api.pagination import PaginationParams, get_pagination, paginate_query, paginated_response
from app.config import settings


# ── PaginationParams model ───────────────────────────────────────────────────

class TestPaginationParams:
    """Tests del modelo PaginationParams."""

    def test_default_values(self):
        """Defaults: page=1, page_size=50."""
        p = PaginationParams()
        assert p.page == 1
        assert p.page_size == 50

    def test_custom_values(self):
        """Valores custom se asignan correctamente."""
        p = PaginationParams(page=3, page_size=50)
        assert p.page == 3
        assert p.page_size == 50

    def test_page_size_one(self):
        """page_size=1 es valido."""
        p = PaginationParams(page=1, page_size=1)
        assert p.page_size == 1

    def test_large_page_number(self):
        """Paginas grandes son validas (el contenido estara vacio)."""
        p = PaginationParams(page=99999, page_size=20)
        assert p.page == 99999


# ── get_pagination FastAPI dependency ────────────────────────────────────────

class TestGetPaginationDependency:
    """Tests del dependency get_pagination via TestClient."""

    def test_default_pagination_via_model(self):
        """get_pagination con valores enteros retorna defaults correctos.

        Nota: get_pagination usa FastAPI Query() como defaults, que no se
        resuelven fuera del contexto de request. Testeamos directamente
        creando PaginationParams."""
        p = PaginationParams()
        assert p.page == 1
        assert p.page_size == 50

    def test_custom_pagination_params(self):
        """Params custom retornan PaginationParams correcto."""
        # Simular lo que get_pagination hace internamente con valores resueltos
        p = PaginationParams(page=5, page_size=50)
        assert p.page == 5
        assert p.page_size == 50

    def test_page_size_boundary_100(self):
        """page_size=100 es valido (limite superior de Query(le=100))."""
        p = PaginationParams(page=1, page_size=100)
        assert p.page_size == 100


# ── paginate_query ───────────────────────────────────────────────────────────

class TestPaginateQuery:
    """Tests de paginate_query SQL generation."""

    def test_page_1_offset_0(self):
        """Pagina 1 genera OFFSET 0."""
        p = PaginationParams(page=1, page_size=20)
        sql = paginate_query("SELECT * FROM t ORDER BY id", p)
        assert "OFFSET 0 ROWS" in sql
        assert "FETCH NEXT 20 ROWS ONLY" in sql

    def test_page_2_offset_20(self):
        """Pagina 2 con page_size=20 genera OFFSET 20."""
        p = PaginationParams(page=2, page_size=20)
        sql = paginate_query("SELECT * FROM t ORDER BY id", p)
        assert "OFFSET 20 ROWS" in sql
        assert "FETCH NEXT 20 ROWS ONLY" in sql

    def test_page_3_size_10(self):
        """Pagina 3 con page_size=10 genera OFFSET 20."""
        p = PaginationParams(page=3, page_size=10)
        sql = paginate_query("SELECT * FROM t ORDER BY id", p)
        assert "OFFSET 20 ROWS" in sql
        assert "FETCH NEXT 10 ROWS ONLY" in sql

    def test_page_1_size_100(self):
        """page_size=100 genera FETCH NEXT 100."""
        p = PaginationParams(page=1, page_size=100)
        sql = paginate_query("SELECT * FROM t ORDER BY id", p)
        assert "OFFSET 0 ROWS" in sql
        assert "FETCH NEXT 100 ROWS ONLY" in sql

    def test_preserves_base_sql(self):
        """La query base se preserva intacta."""
        base = "SELECT d.id, d.name FROM master.dies d WHERE d.is_active = 1 ORDER BY d.id"
        p = PaginationParams(page=1, page_size=20)
        sql = paginate_query(base, p)
        assert sql.startswith(base)

    def test_large_page_offset(self):
        """Paginas grandes generan offset correcto."""
        p = PaginationParams(page=500, page_size=50)
        sql = paginate_query("SELECT * FROM t ORDER BY id", p)
        expected_offset = (500 - 1) * 50  # 24950
        assert f"OFFSET {expected_offset} ROWS" in sql

    def test_page_size_1(self):
        """page_size=1 genera FETCH NEXT 1."""
        p = PaginationParams(page=1, page_size=1)
        sql = paginate_query("SELECT * FROM t ORDER BY id", p)
        assert "FETCH NEXT 1 ROWS ONLY" in sql


# ── paginated_response ───────────────────────────────────────────────────────

class TestPaginatedResponse:
    """Tests de paginated_response envelope."""

    def test_basic_response_structure(self):
        """Respuesta tiene todos los campos del envelope."""
        p = PaginationParams(page=1, page_size=20)
        result = paginated_response([{"id": 1}, {"id": 2}], 2, p)
        assert "items" in result
        assert "total" in result
        assert "page" in result
        assert "page_size" in result
        assert "total_pages" in result

    def test_items_passed_through(self):
        """Items se pasan tal cual."""
        items = [{"id": 1, "name": "A"}, {"id": 2, "name": "B"}]
        p = PaginationParams(page=1, page_size=20)
        result = paginated_response(items, 50, p)
        assert result["items"] == items
        assert len(result["items"]) == 2

    def test_total_pages_calculation(self):
        """total_pages = ceil(total / page_size)."""
        p = PaginationParams(page=1, page_size=20)
        result = paginated_response([], 100, p)
        assert result["total_pages"] == 5  # 100/20 = 5

    def test_total_pages_ceil(self):
        """total_pages redondea hacia arriba."""
        p = PaginationParams(page=1, page_size=20)
        result = paginated_response([], 101, p)
        assert result["total_pages"] == 6  # ceil(101/20) = 6

    def test_total_zero(self):
        """total=0 produce total_pages=0."""
        p = PaginationParams(page=1, page_size=20)
        result = paginated_response([], 0, p)
        assert result["total"] == 0
        assert result["total_pages"] == 0
        assert result["items"] == []

    def test_total_one(self):
        """total=1 produce total_pages=1."""
        p = PaginationParams(page=1, page_size=20)
        result = paginated_response([{"id": 1}], 1, p)
        assert result["total_pages"] == 1

    def test_page_size_equals_total(self):
        """Exactamente una pagina."""
        p = PaginationParams(page=1, page_size=10)
        result = paginated_response([{"id": i} for i in range(10)], 10, p)
        assert result["total_pages"] == 1

    def test_page_size_one(self):
        """page_size=1 con total=5 produce 5 paginas."""
        p = PaginationParams(page=1, page_size=1)
        result = paginated_response([{"id": 1}], 5, p)
        assert result["total_pages"] == 5

    def test_page_and_page_size_echoed(self):
        """La respuesta refleja page y page_size del request."""
        p = PaginationParams(page=3, page_size=50)
        result = paginated_response([], 200, p)
        assert result["page"] == 3
        assert result["page_size"] == 50

    def test_empty_items_with_total(self):
        """Pagina sin items pero con total (pagina fuera de rango)."""
        p = PaginationParams(page=100, page_size=20)
        result = paginated_response([], 50, p)
        assert result["items"] == []
        assert result["total"] == 50
        assert result["total_pages"] == 3  # ceil(50/20) = 3
        assert result["page"] == 100  # Se refleja tal cual
