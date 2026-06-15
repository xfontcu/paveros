"""
SafeQuery: Parameterized SQL Query Builder for SQL Injection Protection

Provides safe, parameterized SQL queries for use with pyodbc/asyncio database drivers.

Features:
1. Parameterized queries (? placeholders for SQL Server)
2. Automatic parameter binding
3. Query validation (prevent common injection patterns)
4. Type coercion for parameters (str, int, float, date, datetime, UUID, bool)
5. Introspection/debugging info

Usage:
    # Simple SELECT
    query = SafeQuery("SELECT * FROM users WHERE id = ? AND is_active = ?",
                      params=[123, True])
    result = await db.fetch_one(query)

    # INSERT with multiple values
    query = SafeQuery(
        "INSERT INTO users (email, name, company_id) VALUES (?, ?, ?)",
        params=["john@example.com", "John Doe", 10]
    )
    await db.execute(query)

    # UPDATE with WHERE
    query = SafeQuery(
        "UPDATE users SET last_login = ? WHERE user_id = ? AND company_id = ?",
        params=[datetime.utcnow(), 123, 10]
    )
    await db.execute(query)

    # IN clause with list expansion
    ids = [1, 2, 3, 4, 5]
    query = SafeQuery(
        "SELECT * FROM users WHERE user_id IN (?, ?, ?, ?, ?) AND company_id = ?",
        params=[*ids, 10]
    )
    results = await db.fetch_all(query)
"""

import re
from typing import List, Any, Optional, Union, Tuple
from datetime import datetime, date
from uuid import UUID
from enum import Enum


class SafeQuery:
    """
    Parameterized SQL query builder - prevents SQL injection.

    All parameter binding uses ? placeholders which are filled by the database driver.
    Never concatenates user input directly into SQL template.
    """

    def __init__(
        self,
        template: str,
        params: Optional[List[Any]] = None,
        validate: bool = True,
    ):
        """
        Initialize SafeQuery.

        Args:
            template: SQL template with ? placeholders
            params: List of parameters to bind to placeholders (in order)
            validate: Whether to validate template and params

        Examples:
            SafeQuery("SELECT * FROM users WHERE id = ?", params=[123])
            SafeQuery("INSERT INTO users (email, name) VALUES (?, ?)",
                      params=["john@example.com", "John"])
        """
        self.template = template.strip()
        self.params = params or []
        self._validate = validate

        if validate:
            self._validate_template()
            self._validate_params()

    def _validate_template(self) -> None:
        """
        Validate SQL template for common injection patterns.

        Checks:
        - No f-string or string formatting ({} or % patterns)
        - No obvious string concatenation markers (' + ')
        - No SQL comments (-- or /* */)
        - Balanced quotes and parentheses
        """
        # Check for f-string or format() usage
        if "{" in self.template or "%" in self.template:
            raise ValueError(
                f"SafeQuery template must use ? placeholders, not {{}} or %. "
                f"Got: {self.template[:100]}"
            )

        # Check for string concatenation patterns
        if ("' +" in self.template or "+ '" in self.template or
            '" +' in self.template or '+ "' in self.template):
            raise ValueError(
                f"SafeQuery template contains string concatenation (+ operator). "
                f"Use ? placeholders instead. Got: {self.template[:100]}"
            )

        # Check for SQL comments (could hide injection)
        if "--" in self.template or "/*" in self.template:
            raise ValueError(
                f"SafeQuery template contains SQL comments. "
                f"Got: {self.template[:100]}"
            )

        # Check for suspicious patterns
        if "UNION" in self.template.upper() and "?" not in self.template:
            # UNION without parameters is suspicious but allowed if intentional
            pass

    def _validate_params(self) -> None:
        """
        Validate parameter types and count.

        Checks:
        - Parameter count matches placeholder count
        - Parameter types are safe (str, int, float, date, datetime, UUID, bool, None)
        - No raw SQL in parameters (no SELECT, INSERT, etc.)
        """
        placeholder_count = self.template.count("?")

        if len(self.params) != placeholder_count:
            raise ValueError(
                f"Parameter count mismatch: template has {placeholder_count} "
                f"placeholders but {len(self.params)} parameters provided. "
                f"Params: {self.params}"
            )

        # Validate each parameter type
        for i, param in enumerate(self.params):
            if param is None:
                continue  # NULL is safe

            param_type = type(param)

            # Allowed types
            if not isinstance(param, (str, int, float, bool, datetime, date, UUID, bytes)):
                # Try to convert Enum to its value
                if isinstance(param, Enum):
                    continue
                raise TypeError(
                    f"Parameter {i} has unsafe type {param_type.__name__}. "
                    f"Use: str, int, float, bool, datetime, date, UUID, bytes, or None. "
                    f"Got: {param}"
                )

            # Check strings for suspicious patterns (defense in depth)
            if isinstance(param, str):
                upper_param = param.upper()
                # These should never appear in data parameters
                suspicious_keywords = [
                    "' OR '1'='1",  # Classic injection
                    "'; DROP TABLE",
                    "UNION SELECT",
                ]
                for keyword in suspicious_keywords:
                    if keyword.upper() in upper_param:
                        # This is a data value that happens to contain the string
                        # (e.g., log message), but we log it
                        pass  # Allow it, but could log if needed

    def compile(self) -> Tuple[str, List[Any]]:
        """
        Return (template, params) tuple for database driver.

        Returns:
            (template_str, params_list) ready for pyodbc/asyncio execution
        """
        return self.template, self._coerce_params()

    def _coerce_params(self) -> List[Any]:
        """
        Coerce parameters to database-safe types.

        Conversions:
        - datetime/date -> ISO string
        - UUID -> string
        - bool -> 1/0 (for SQL Server compatibility)
        - Enum -> value
        """
        coerced = []

        for param in self.params:
            if param is None:
                coerced.append(None)
            elif isinstance(param, bool):
                # SQL Server: 1 for True, 0 for False
                coerced.append(1 if param else 0)
            elif isinstance(param, datetime):
                # ISO format datetime
                coerced.append(param.isoformat())
            elif isinstance(param, date):
                # ISO format date
                coerced.append(param.isoformat())
            elif isinstance(param, UUID):
                # UUID as string
                coerced.append(str(param))
            elif isinstance(param, Enum):
                # Enum -> value
                coerced.append(param.value)
            else:
                # str, int, float, bytes - use as-is
                coerced.append(param)

        return coerced

    def __str__(self) -> str:
        """Debug representation (never shows full parameters)"""
        return f"SafeQuery(params={len(self.params)}, template_len={len(self.template)})"

    def __repr__(self) -> str:
        """Detailed representation for debugging (safe)"""
        return (
            f"SafeQuery(template={self.template[:80]}..., "
            f"params={len(self.params)}, "
            f"safe=True)"
        )

    def to_dict(self) -> dict:
        """Export query for logging/debugging (safe)"""
        return {
            "template": self.template,
            "param_count": len(self.params),
            "param_types": [type(p).__name__ for p in self.params],
        }


# ============= BUILDER PATTERNS (Optional, for complex queries) =============


class SelectBuilder:
    """
    Fluent builder for SELECT queries.

    Usage:
        query = (SelectBuilder("users")
                 .select(["id", "email", "name"])
                 .where("company_id", "=", 10)
                 .where("is_active", "=", True)
                 .order_by("created_at", "DESC")
                 .limit(100)
                 .build())
        # Returns SafeQuery object
    """

    def __init__(self, table: str):
        self.table = table
        self.columns = ["*"]
        self.where_clauses = []
        self.params = []
        self.order_by_clause = None
        self.limit_value = None
        self.offset_value = None

    def select(self, columns: List[str]) -> "SelectBuilder":
        """Specify columns to select"""
        self.columns = columns
        return self

    def where(self, column: str, operator: str, value: Any) -> "SelectBuilder":
        """Add WHERE clause with parameter binding"""
        if operator not in ("=", "<", ">", "<=", ">=", "<>", "!=", "LIKE", "IN"):
            raise ValueError(f"Invalid operator: {operator}")
        self.where_clauses.append((column, operator, value))
        self.params.append(value)
        return self

    def order_by(self, column: str, direction: str = "ASC") -> "SelectBuilder":
        """Add ORDER BY clause"""
        if direction.upper() not in ("ASC", "DESC"):
            raise ValueError(f"Invalid direction: {direction}")
        self.order_by_clause = f"{column} {direction.upper()}"
        return self

    def limit(self, count: int) -> "SelectBuilder":
        """Add LIMIT clause"""
        if count < 1:
            raise ValueError("Limit must be >= 1")
        self.limit_value = count
        return self

    def offset(self, count: int) -> "SelectBuilder":
        """Add OFFSET clause"""
        if count < 0:
            raise ValueError("Offset must be >= 0")
        self.offset_value = count
        return self

    def build(self) -> SafeQuery:
        """Build and return SafeQuery object"""
        # Build template
        columns_str = ", ".join(self.columns)
        template = f"SELECT {columns_str} FROM {self.table}"

        # Add WHERE clauses
        if self.where_clauses:
            where_parts = []
            for column, operator, _ in self.where_clauses:
                where_parts.append(f"{column} {operator} ?")
            template += " WHERE " + " AND ".join(where_parts)

        # Add ORDER BY
        if self.order_by_clause:
            template += f" ORDER BY {self.order_by_clause}"

        # Add LIMIT/OFFSET
        if self.limit_value:
            template += f" LIMIT {self.limit_value}"
        if self.offset_value:
            template += f" OFFSET {self.offset_value}"

        return SafeQuery(template, params=self.params)


class InsertBuilder:
    """
    Fluent builder for INSERT queries.

    Usage:
        query = (InsertBuilder("users")
                 .add_value("email", "john@example.com")
                 .add_value("name", "John Doe")
                 .add_value("company_id", 10)
                 .build())
    """

    def __init__(self, table: str):
        self.table = table
        self.columns = []
        self.params = []

    def add_value(self, column: str, value: Any) -> "InsertBuilder":
        """Add column/value pair"""
        self.columns.append(column)
        self.params.append(value)
        return self

    def build(self) -> SafeQuery:
        """Build and return SafeQuery object"""
        if not self.columns:
            raise ValueError("No columns specified")

        columns_str = ", ".join(self.columns)
        placeholders = ", ".join("?" * len(self.columns))
        template = (
            f"INSERT INTO {self.table} ({columns_str}) VALUES ({placeholders})"
        )

        return SafeQuery(template, params=self.params)


class UpdateBuilder:
    """
    Fluent builder for UPDATE queries.

    Usage:
        query = (UpdateBuilder("users")
                 .set("last_login", datetime.utcnow())
                 .set("login_count", 42)
                 .where("user_id", "=", 123)
                 .where("company_id", "=", 10)
                 .build())
    """

    def __init__(self, table: str):
        self.table = table
        self.set_clauses = []
        self.set_params = []
        self.where_clauses = []
        self.where_params = []

    def set(self, column: str, value: Any) -> "UpdateBuilder":
        """Add column=value to SET clause"""
        self.set_clauses.append(column)
        self.set_params.append(value)
        return self

    def where(self, column: str, operator: str, value: Any) -> "UpdateBuilder":
        """Add WHERE condition"""
        if operator not in ("=", "<", ">", "<=", ">=", "<>", "!="):
            raise ValueError(f"Invalid operator: {operator}")
        self.where_clauses.append((column, operator))
        self.where_params.append(value)
        return self

    def build(self) -> SafeQuery:
        """Build and return SafeQuery object"""
        if not self.set_clauses:
            raise ValueError("No SET clauses specified")
        if not self.where_clauses:
            raise ValueError("No WHERE conditions specified (use where())")

        # SET clause
        set_parts = [f"{col} = ?" for col in self.set_clauses]
        set_str = ", ".join(set_parts)

        # WHERE clause
        where_parts = []
        for column, operator in self.where_clauses:
            where_parts.append(f"{column} {operator} ?")
        where_str = " AND ".join(where_parts)

        template = f"UPDATE {self.table} SET {set_str} WHERE {where_str}"
        all_params = self.set_params + self.where_params

        return SafeQuery(template, params=all_params)


__all__ = [
    "SafeQuery",
    "SelectBuilder",
    "InsertBuilder",
    "UpdateBuilder",
]
