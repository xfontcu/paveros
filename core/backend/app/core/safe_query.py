"""SafeQuery: helpers para construir SQL parametrizado y prevenir SQL injection.
Sustituye f-string SQL en routers legacy.

Patrones soportados:
- WHERE IN (?, ?, ?) con expansión automática
- ORDER BY col seguro (allowlist de columnas)
- LIMIT / OFFSET seguros (cast a int)
- LIKE con escape de caracteres especiales
"""
from __future__ import annotations
import re
from typing import Any, Iterable

# Identificador SQL válido: letras, dígitos, underscore, máximo 128 chars
_IDENT_RE = re.compile(r"^[A-Za-z_][A-Za-z0-9_]{0,127}$")
_ASC_DESC_RE = re.compile(r"^(asc|desc)$", re.IGNORECASE)


def safe_identifier(name: str) -> str:
    """Valida que `name` sea un identificador SQL legítimo. Raise ValueError si no."""
    if not isinstance(name, str) or not _IDENT_RE.match(name):
        raise ValueError(f"Identificador SQL invalido: {name!r}")
    return name


def safe_qualified(*parts: str) -> str:
    """Para schema.table.column. Cada parte se valida individualmente."""
    return ".".join(f"[{safe_identifier(p)}]" for p in parts)


def safe_order_by(col: str, direction: str = "ASC", allowed_cols: Iterable[str] = ()) -> str:
    """Devuelve `[col] DIR` validado contra allowlist."""
    if allowed_cols and col not in allowed_cols:
        raise ValueError(f"Columna no permitida para ORDER BY: {col}")
    safe_identifier(col)
    if not _ASC_DESC_RE.match(direction):
        raise ValueError(f"Dirección ORDER BY invalida: {direction}")
    return f"[{col}] {direction.upper()}"


def safe_limit(n: Any, max_value: int = 10000) -> int:
    """Cast seguro de LIMIT con cap."""
    try:
        v = int(n)
    except (TypeError, ValueError):
        raise ValueError(f"LIMIT invalido: {n!r}")
    if v < 0:
        raise ValueError("LIMIT no puede ser negativo")
    return min(v, max_value)


def in_clause(values: list[Any]) -> tuple[str, list[Any]]:
    """Devuelve ('?, ?, ?', [v1, v2, v3]) para WHERE col IN (...).
    Si values está vacío, devuelve ('NULL', []) que produce WHERE col IN (NULL) (no match)."""
    if not values:
        return ("NULL", [])
    placeholders = ", ".join(["?"] * len(values))
    return (placeholders, list(values))


def like_escape(pattern: str) -> str:
    """Escapa caracteres LIKE especiales (%, _) en pattern de usuario.
    Uso: WHERE name LIKE ? ESCAPE '\\'"""
    if pattern is None:
        return ""
    return pattern.replace("\\", "\\\\").replace("%", "\\%").replace("_", "\\_")
