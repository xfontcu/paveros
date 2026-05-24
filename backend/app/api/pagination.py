"""
Global pagination utilities for PaverBD API.

Provides a FastAPI dependency and helper functions so any list endpoint
can return paginated results with a consistent envelope.

Usage in a router:
    from app.api.pagination import PaginationParams, get_pagination, paginate_query, paginated_response

    @router.get("/items")
    async def list_items(pagination: PaginationParams = Depends(get_pagination)):
        count_sql = "SELECT COUNT(*) AS total FROM myschema.items WHERE is_active = 1"
        total = db.execute_scalar(count_sql)
        base_sql = "SELECT * FROM myschema.items WHERE is_active = 1 ORDER BY id"
        rows = db.execute_query(paginate_query(base_sql, pagination))
        return paginated_response(rows, total, pagination)

Default: page=1, page_size=50, max_page_size=200
"""

from fastapi import Query
from pydantic import BaseModel


class PaginationParams(BaseModel):
    """Validated pagination parameters."""
    page: int = 1
    page_size: int = 50

    @property
    def offset(self) -> int:
        """Calculate SQL OFFSET from page and page_size."""
        return (self.page - 1) * self.page_size

    @property
    def limit(self) -> int:
        """Alias for page_size, useful for SQL FETCH NEXT."""
        return self.page_size

    @property
    def sql_clause(self) -> str:
        """Return the SQL Server OFFSET/FETCH clause.

        Usage::

            base_sql = "SELECT * FROM t WHERE x=1 ORDER BY id"
            full_sql = f"{base_sql} {pagination.sql_clause}"
        """
        return f"OFFSET {self.offset} ROWS FETCH NEXT {self.page_size} ROWS ONLY"


def get_pagination(
    page: int = Query(1, ge=1, description="Pagina"),
    page_size: int = Query(50, ge=1, le=200, description="Resultados por pagina (max 200)"),
) -> PaginationParams:
    """FastAPI dependency that extracts and validates pagination query params."""
    return PaginationParams(page=page, page_size=page_size)


def paginate_query(base_sql: str, params: PaginationParams) -> str:
    """Append OFFSET/FETCH NEXT to a SQL query.

    IMPORTANT: ``base_sql`` must already contain an ORDER BY clause,
    otherwise SQL Server will raise an error.
    """
    return f"{base_sql} {params.sql_clause}"


def paginated_response(items: list, total: int, params: PaginationParams) -> dict:
    """Build a standard paginated response envelope.

    Returns::

        {
            "items": [...],
            "total": 142,
            "page": 2,
            "page_size": 50,
            "total_pages": 3
        }
    """
    return {
        "items": items,
        "total": total,
        "page": params.page,
        "page_size": params.page_size,
        "total_pages": (total + params.page_size - 1) // params.page_size,
    }
