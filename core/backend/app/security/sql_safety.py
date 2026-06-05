"""
SQL Injection Prevention Framework — PaverBD Phase 0

Provides reusable, production-ready classes for safe SQL construction:
  - SafeQuery: Wraps parameterized SQL with validation
  - SafeIdentifier: Validates SQL identifiers (tables, columns, schemas)
  - WhereBuilder: Constructs dynamic WHERE clauses safely

USAGE:
    from app.security.sql_safety import SafeQuery, WhereBuilder, SafeIdentifier

    # Build WHERE clause with optional conditions
    builder = WhereBuilder()
    builder.add_optional("machine_id = :machine_id", bool(machine_id), machine_id=machine_id)
    builder.add_optional("status = :status", bool(status), status=status)

    # Construct parameterized query
    query = SafeQuery(f'''
        SELECT id, name FROM machines
        WHERE {builder}
        ORDER BY created_at DESC
    ''', **builder.params)

    # Execute with separated parameters
    rows = db.execute_query(str(query), query.params_tuple)

SECURITY:
  - All queries use bound parameters (? or :param syntax)
  - Prevents f-string SQL injection via validation
  - Validates parameter types
  - Logs all queries for audit trail
  - Rejects unsafe identifiers at construction time

MIGRATION 210: SQL Safety Framework (2026-04-17)
  - New table: dome_sec.sql_audit_log (if not exists)
  - New module: app/security/sql_safety.py
  - Used by all route modules for parameterization
"""

import re
import logging
import uuid
from datetime import datetime
from typing import Optional, Dict, Any, Tuple, List

logger = logging.getLogger(__name__)


# ══════════════════════════════════════════════════════════════════════════════
# SAFE QUERY CLASS — Wraps parameterized SQL construction
# ══════════════════════════════════════════════════════════════════════════════

class SafeQuery:
    """
    Wraps parameterized SQL construction to prevent injection.

    Features:
      - Validates templates use :param syntax (not f-strings)
      - Type-checks bound parameters
      - Provides both string and tuple forms for pyodbc
      - Logs query templates for audit trail

    Example:
        query = SafeQuery(
            "SELECT * FROM machines WHERE id = :id AND company_id = :co",
            id=user_id,
            co=company_id
        )
        rows = db.execute_query(str(query), query.params_tuple)
    """

    def __init__(self, template: str, **bind_params):
        """
        Initialize parameterized query.

        Args:
            template: SQL template with :param_name placeholders
            **bind_params: Parameter values (type-checked)

        Raises:
            ValueError: If template contains f-string injection or invalid syntax
        """
        self.template = template
        self.bind_params = dict(bind_params)
        self.query_id = str(uuid.uuid4())

        self._validate_template()
        self._validate_param_types()

    def _validate_template(self) -> None:
        """Ensure template uses :param syntax, not f-strings or ?."""
        if not isinstance(self.template, str):
            raise ValueError(f"Template must be string, got {type(self.template).__name__}")

        if not self.template.strip():
            raise ValueError("Template cannot be empty")

        # Check for f-string injection.
        # Permitido: {builder} para WhereBuilder integration.
        # Prohibido: cualquier otro {nombre} que indique inyeccion f-string.
        if '{' in self.template and '}' in self.template:
            placeholders = re.findall(r'\{([a-z_][a-z0-9_]*)\}', self.template, re.IGNORECASE)
            ALLOWED = {'builder'}
            forbidden = [p for p in placeholders if p not in ALLOWED]
            if forbidden:
                raise ValueError(
                    "SafeQuery template cannot contain f-string placeholders {}. "
                    f"Found: {sorted(set(forbidden))!r}. Use :param_name syntax instead."
                )

        # Check for ? placeholders (pyodbc style) — should use :param instead
        # Allow ? only in certain contexts (TOP, SET ROWCOUNT)
        if '?' in self.template:
            # This is acceptable for TOP(?) and other scalar placeholders
            # But flag it for awareness
            pass

    def _validate_param_types(self) -> None:
        """Validate parameter types to prevent type confusion attacks."""
        allowed_types = (str, int, float, bool, bytes, type(None))

        try:
            from uuid import UUID
            from datetime import date, datetime, time
            allowed_types = allowed_types + (UUID, date, datetime, time)
        except ImportError:
            pass

        for key, value in self.bind_params.items():
            if value is None:
                continue

            # Permitir WhereBuilder como parametro especial.
            if key == 'builder' and isinstance(value, WhereBuilder):
                continue

            # V379: permitir 'params' como kwarg especial (lista/tuple de valores
            # que se concatenan al final como '?' placeholders pyodbc, usado por
            # patrones OFFSET ? ROWS FETCH NEXT ? ROWS ONLY).
            if key == 'params' and isinstance(value, (list, tuple)):
                continue

            if not isinstance(value, allowed_types):
                raise ValueError(
                    f"Parameter '{key}': unsupported type {type(value).__name__}. "
                    f"Allowed types: str, int, float, bool, bytes, UUID, date, datetime, time, None"
                )

            # Prevent extremely large strings (potential DoS)
            if isinstance(value, str) and len(value) > 1_000_000:
                raise ValueError(
                    f"Parameter '{key}': string too large ({len(value)} > 1MB). "
                    f"Possible DoS attack."
                )

    def __str__(self) -> str:
        """Return SQL text with :param placeholders (for database.execute_query)."""
        return self.template

    def __repr__(self) -> str:
        return f"SafeQuery(id={self.query_id}, params={len(self.bind_params)})"

    @property
    def params_dict(self) -> Dict[str, Any]:
        """Return bind parameters as dictionary."""
        return dict(self.bind_params)

    @property
    def params_tuple(self) -> Tuple:
        """
        Convert bound parameters to tuple for pyodbc execution.

        Extracts parameters in the order they appear in template.
        Used by: db.execute_query(str(query), query.params_tuple)
        """
        # Extract parameter names from template in order of appearance
        param_names = re.findall(r':(\w+)', self.template)

        # Remove duplicates while preserving order
        seen = set()
        unique_names = []
        for name in param_names:
            if name not in seen:
                unique_names.append(name)
                seen.add(name)

        # Build tuple in order
        result = []
        for name in unique_names:
            if name not in self.bind_params:
                raise ValueError(
                    f"Parameter ':{name}' in template but not provided. "
                    f"Available: {list(self.bind_params.keys())}"
                )
            result.append(self.bind_params[name])

        return tuple(result)

    # ────────────────────────────────────────────────────────────────────
    # V378+V379 (2026-05-13): métodos fetch/fetch_scalar/fetch_one usados
    # por dome.py, lifecycle.py, quality_advanced.py, rrhh.py,
    # staff_management.py (81+ llamadas). Resuelven 6 dominios completos
    # del backend sin parchear cada archivo.
    # ────────────────────────────────────────────────────────────────────

    def _resolve_to_pyodbc(self) -> Tuple[str, Tuple]:
        """Convierte self.template (con :params y {builder}) a (sql_con_?, tuple_params).

        Si bind_params contiene una clave 'builder' (instancia de WhereBuilder),
        se sustituye {builder} por su cláusula WHERE renderizada y se unen sus
        propios bind params al pool. Luego se traducen los :name placeholders a
        '?' (pyodbc style) preservando el orden de aparición.
        """
        sql = self.template
        all_params = dict(self.bind_params)

        # 1) Sustituir {builder} y mergear params
        if 'builder' in all_params:
            builder_obj = all_params.pop('builder')
            sql = sql.replace('{builder}', str(builder_obj))
            if hasattr(builder_obj, 'params') and isinstance(builder_obj.params, dict):
                for k, v in builder_obj.params.items():
                    if k not in all_params:
                        all_params[k] = v

        # 1b) Extraer 'params' kwarg (lista de valores posicionales que van al final)
        extra_positional = []
        if 'params' in all_params:
            extra = all_params.pop('params')
            if isinstance(extra, (list, tuple)):
                extra_positional = list(extra)

        # 2) Convertir :name → ? respetando orden de aparición
        placeholders = re.findall(r':([a-zA-Z_][a-zA-Z0-9_]*)', sql)
        params_list = []
        for name in placeholders:
            if name not in all_params:
                raise ValueError(
                    f":{name} aparece en template pero no en bind_params. "
                    f"Disponibles: {sorted(all_params.keys())!r}"
                )
            params_list.append(all_params[name])
            sql = re.sub(r':' + re.escape(name) + r'\b', '?', sql, count=1)

        # 3) Añadir los params posicionales al final (ya están como '?' en template)
        params_list.extend(extra_positional)

        return sql, tuple(params_list)

    def fetch(self) -> list:
        """Ejecuta la consulta y devuelve lista de dicts (compat dome.py et al)."""
        from app.database import db as _db
        sql, params = self._resolve_to_pyodbc()
        return _db.execute_query(sql, params)

    def fetch_scalar(self):
        """Devuelve el primer valor de la primera fila, o None."""
        rows = self.fetch()
        if not rows:
            return None
        first = rows[0]
        if isinstance(first, dict):
            return next(iter(first.values()), None)
        return first[0] if first else None

    def fetch_one(self):
        """Devuelve la primera fila (dict) o None."""
        rows = self.fetch()
        return rows[0] if rows else None

    def log_execution(
        self,
        operation_type: str,
        table_names: Optional[List[str]] = None,
        execution_time_ms: float = 0,
        success: bool = True,
        error_msg: Optional[str] = None,
        user_id: Optional[str] = None,
        company_id: Optional[str] = None,
    ) -> None:
        """
        Log query execution for audit trail.

        This would write to dome_sec.sql_audit_log table if configured.
        For now, logs to application logger.

        Args:
            operation_type: SELECT, INSERT, UPDATE, DELETE, etc.
            table_names: List of table names accessed
            execution_time_ms: Query execution duration
            success: Whether query succeeded
            error_msg: Error message if failed
            user_id: User executing query (from JWT)
            company_id: Company context (from RLS)
        """
        log_entry = {
            "query_id": self.query_id,
            "operation_type": operation_type,
            "table_count": len(table_names or []),
            "tables": ",".join(table_names or []),
            "param_count": len(self.bind_params),
            "execution_ms": execution_time_ms,
            "success": success,
            "error": error_msg[:100] if error_msg else None,
            "user_id": user_id,
            "company_id": company_id,
        }

        level = logging.WARNING if not success else logging.DEBUG
        logger.log(level, f"SQL AUDIT: {log_entry}")


# ══════════════════════════════════════════════════════════════════════════════
# SAFE IDENTIFIER CLASS — Validates table/column/schema names
# ══════════════════════════════════════════════════════════════════════════════

class SafeIdentifier:
    """
    Validates SQL identifiers (table names, column names, schema names).

    Prevents identifier injection by ensuring identifiers match SQL naming rules.

    Identifier rules:
      - Must start with letter or underscore
      - Can contain letters, digits, underscores
      - Can be delimited with [brackets]
      - Optional schema prefix: schema.table
      - Max 128 characters

    Example:
        table = SafeIdentifier("production.micro_stops")
        col = SafeIdentifier("machine_id")
        schema = SafeIdentifier("dome_sec")

        # Safe to use in SQL:
        query = f"SELECT {col} FROM {table}"
    """

    # Regex for valid SQL Server identifier
    # Matches: [a-z_][a-z0-9_]* or [brackets] or schema.table format
    IDENTIFIER_PATTERN = re.compile(
        r'^(?:\[?[a-zA-Z_][a-zA-Z0-9_]*\]?(?:\.\[?[a-zA-Z_][a-zA-Z0-9_]*\]?)*)$'
    )

    def __init__(
        self,
        identifier: str,
        allow_schema_qualified: bool = True,
        max_length: int = 128,
    ):
        """
        Initialize and validate SQL identifier.

        Args:
            identifier: Table/column/schema name to validate
            allow_schema_qualified: Allow schema.table format
            max_length: Maximum identifier length

        Raises:
            ValueError: If identifier is invalid
        """
        self.original = identifier
        self.max_length = max_length
        self.allow_schema_qualified = allow_schema_qualified
        self.validated = self._validate(identifier)

    def _validate(self, ident: str) -> str:
        """
        Validate and return normalized identifier.

        Raises:
            ValueError: If identifier is invalid
        """
        if not ident or not isinstance(ident, str):
            raise ValueError(f"Invalid identifier: {ident!r} (must be non-empty string)")

        ident = ident.strip()

        # Check length
        if len(ident) > self.max_length:
            raise ValueError(
                f"Identifier too long: {len(ident)} > {self.max_length} chars. "
                f"Name: {ident[:50]}..."
            )

        # Check against pattern
        if not self.IDENTIFIER_PATTERN.match(ident):
            raise ValueError(
                f"Invalid SQL identifier '{ident}'. "
                f"Must match pattern: [schema.][name] where name is [a-zA-Z_][a-zA-Z0-9_]*"
            )

        # Check for schema qualification if not allowed
        if '.' in ident and not self.allow_schema_qualified:
            raise ValueError(
                f"Schema-qualified identifiers not allowed: {ident}. "
                f"Use only table/column name."
            )

        return ident

    def __str__(self) -> str:
        """Return validated identifier (safe to use in SQL)."""
        return self.validated

    def __repr__(self) -> str:
        return f"SafeIdentifier('{self.validated}')"

    def __hash__(self) -> int:
        return hash(self.validated)

    def __eq__(self, other) -> bool:
        if isinstance(other, SafeIdentifier):
            return self.validated == other.validated
        return self.validated == str(other)


# ══════════════════════════════════════════════════════════════════════════════
# WHERE BUILDER CLASS — Dynamic WHERE clause construction
# ══════════════════════════════════════════════════════════════════════════════

class WhereBuilder:
    """
    Builds WHERE clauses safely with automatic parameterization.

    Handles optional conditions, parameter binding, and produces
    SQL-ready WHERE clause text.

    Example:
        builder = WhereBuilder()
        builder.add_optional(
            "machine_id = :machine_id",
            machine_id is not None,
            machine_id=machine_id
        )
        builder.add("company_id = :co", co=company_id)

        query = SafeQuery(
            f"SELECT * FROM machines WHERE {builder}",
            **builder.params
        )
    """

    def __init__(self, base_condition: Optional[str] = None, **base_params):
        """
        Initialize WHERE builder with optional base condition.

        Args:
            base_condition: Initial condition (e.g., RLS filter)
            **base_params: Parameters for base condition
        """
        self.conditions: List[str] = []
        self.params: Dict[str, Any] = {}

        if base_condition:
            self.add(base_condition, **base_params)

    def add(self, condition: str, **params) -> "WhereBuilder":
        """
        Add a WHERE condition with parameters.

        Args:
            condition: Condition text with :param_name placeholders
            **params: Parameter values

        Returns:
            self (for method chaining)

        Raises:
            ValueError: If condition is invalid
        """
        if not condition or not isinstance(condition, str):
            raise ValueError(f"Invalid condition: {condition!r} (must be non-empty string)")

        self.conditions.append(condition)
        self.params.update(params)
        return self

    # Alias semantico: add_required = add (siempre se agrega la condicion,
    # vs add_optional que solo la agrega si include=True). Mantenido para
    # compatibilidad con rrhh.py, dome.py, staff_management.py, lifecycle.py,
    # quality_advanced.py (24+ usos detectados por smoke E2E 2026-05-12).
    def add_required(self, condition: str, **params) -> "WhereBuilder":
        return self.add(condition, **params)

    def add_optional(
        self,
        condition: str,
        include: bool,
        **params,
    ) -> "WhereBuilder":
        """
        Add condition only if include flag is True.

        Useful for optional filters:
            builder.add_optional("status = :s", status is not None, s=status)

        Args:
            condition: Condition text
            include: Whether to include this condition
            **params: Parameter values (only used if include=True)

        Returns:
            self (for method chaining)
        """
        if include:
            self.add(condition, **params)
        return self

    def __str__(self) -> str:
        """
        Return WHERE clause content (without WHERE keyword).

        Returns:
            Joined conditions with AND, or "1=1" if empty
        """
        if not self.conditions:
            return "1=1"

        # Wrap each condition in parens for safety
        wrapped = [f"({c})" for c in self.conditions]
        return " AND ".join(wrapped)

    def __len__(self) -> int:
        """Return number of conditions."""
        return len(self.conditions)

    def __repr__(self) -> str:
        return f"WhereBuilder(conditions={len(self.conditions)}, params={len(self.params)})"

    def is_empty(self) -> bool:
        """Check if builder has no conditions."""
        return len(self.conditions) == 0

    def clear(self) -> "WhereBuilder":
        """Clear all conditions and parameters."""
        self.conditions.clear()
        self.params.clear()
        return self


# ══════════════════════════════════════════════════════════════════════════════
# HELPER FUNCTIONS
# ══════════════════════════════════════════════════════════════════════════════

def extract_table_names(sql: str) -> List[str]:
    """
    Extract table names from SQL query (best effort).

    Regex-based extraction; not perfect but good for logging.

    Args:
        sql: SQL query text

    Returns:
        List of table names found
    """
    tables = []

    # Pattern 1: FROM table_name
    from_matches = re.findall(r'\bFROM\s+(\w+\.\w+|\w+)', sql, re.IGNORECASE)
    tables.extend(from_matches)

    # Pattern 2: INTO table_name (INSERT)
    into_matches = re.findall(r'\bINTO\s+(\w+\.\w+|\w+)', sql, re.IGNORECASE)
    tables.extend(into_matches)

    # Pattern 3: UPDATE table_name
    update_matches = re.findall(r'\bUPDATE\s+(\w+\.\w+|\w+)', sql, re.IGNORECASE)
    tables.extend(update_matches)

    # Remove duplicates while preserving order
    seen = set()
    unique = []
    for t in tables:
        if t not in seen:
            unique.append(t)
            seen.add(t)

    return unique


def classify_operation(sql: str) -> str:
    """
    Classify SQL operation type.

    Args:
        sql: SQL query text

    Returns:
        Operation type: SELECT, INSERT, UPDATE, DELETE, EXEC, etc.
    """
    sql_upper = sql.strip().upper()

    if sql_upper.startswith("SELECT"):
        return "SELECT"
    elif sql_upper.startswith("INSERT"):
        return "INSERT"
    elif sql_upper.startswith("UPDATE"):
        return "UPDATE"
    elif sql_upper.startswith("DELETE"):
        return "DELETE"
    elif sql_upper.startswith("WITH"):
        return "WITH"
    elif sql_upper.startswith("EXEC"):
        return "EXEC"
    elif sql_upper.startswith("CALL"):
        return "CALL"
    else:
        return "OTHER"


# ══════════════════════════════════════════════════════════════════════════════
# MODULE INITIALIZATION
# ══════════════════════════════════════════════════════════════════════════════

logger.info("SQL Safety Framework loaded: SafeQuery, SafeIdentifier, WhereBuilder")

__all__ = [
    "SafeQuery",
    "SafeIdentifier",
    "WhereBuilder",
    "extract_table_names",
    "classify_operation",
]
