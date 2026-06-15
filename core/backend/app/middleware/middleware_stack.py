"""
Middleware Stack Orchestrator — 3-Layer Architecture

Refactors 14+ middleware layers into a clean 3-layer model with explicit
execution order and dependency documentation.

Layer 1 (INPUT):     Request validation/sanitization — FIRST to execute
Layer 2 (AUTH):      Authentication, authorization, session context — RLS setup
Layer 3 (OUTPUT):    Response handling, auditing, caching — LAST to execute

Execution order (LIFO — last added = first to dispatch):
  1. ErrorHandlerMiddleware (L3) — outermost, catches all exceptions
  2. CacheMiddleware (L3)
  3. AuditMiddleware (L3)
  4. CSRFMiddleware (L2)
  5. SessionContextMiddleware (L2) — CRITICAL: must run before route handlers
  6. AuthMiddleware (L2)
  7. RateLimitMiddleware (L1/opt)
  8. SanitizeMiddleware (L1)
  [route handlers execute here with full RLS context]

Rationale:
  - INPUT layer cleans/validates before auth (fail fast on malformed requests)
  - AUTH layer sets security context (user_id, company_id, RLS in SESSION_CONTEXT)
  - OUTPUT layer handles errors, logs, caches responses (safe to audit)
"""

import logging
from enum import Enum
from typing import List, Callable, Any
from fastapi import FastAPI
from starlette.middleware.base import BaseHTTPMiddleware

logger = logging.getLogger(__name__)


class MiddlewareLayer(Enum):
    """Middleware execution layer classification."""
    INPUT = "input"         # Request sanitization/validation — first
    AUTH = "auth"           # Authentication/authorization — middle
    OUTPUT = "output"       # Response handling/auditing — last


class MiddlewareConfig:
    """Single middleware registration with metadata."""

    def __init__(
        self,
        middleware_class: type[BaseHTTPMiddleware],
        layer: MiddlewareLayer,
        name: str,
        required: bool = True,
        enabled: bool = True,
        depends_on: List[str] = None,
        documentation: str = ""
    ):
        self.middleware_class = middleware_class
        self.layer = layer
        self.name = name
        self.required = required
        self.enabled = enabled
        self.depends_on = depends_on or []
        self.documentation = documentation

    def __repr__(self) -> str:
        return f"<MiddlewareConfig {self.name} ({self.layer.value})>"


class MiddlewareStack:
    """
    Orchestrates middleware registration in correct order with dependency tracking.

    Usage:
        stack = MiddlewareStack()
        stack.register(SanitizeMiddleware, MiddlewareLayer.INPUT, "sanitize", ...)
        stack.register(AuthMiddleware, MiddlewareLayer.AUTH, "auth", ...)
        stack.apply(app)

    The stack automatically:
      - Groups middleware by layer (INPUT, AUTH, OUTPUT)
      - Registers OUTPUT layer first (executes last due to LIFO)
      - Validates dependency order
      - Logs execution plan
    """

    def __init__(self):
        self.middleware: dict[str, MiddlewareConfig] = {}
        self._execution_order: List[str] = []

    def register(
        self,
        middleware_class: type[BaseHTTPMiddleware],
        layer: MiddlewareLayer,
        name: str,
        required: bool = True,
        enabled: bool = True,
        depends_on: List[str] = None,
        documentation: str = ""
    ) -> "MiddlewareStack":
        """Register a middleware with metadata.

        Args:
            middleware_class: The middleware class (subclass of BaseHTTPMiddleware)
            layer: Which layer this middleware belongs to (INPUT/AUTH/OUTPUT)
            name: Unique identifier (used in depends_on)
            required: If True, stack will error if not registered
            enabled: If False, middleware won't be applied
            depends_on: List of middleware names that must run BEFORE this one
            documentation: Description of middleware purpose and side effects

        Returns:
            Self for chaining
        """
        config = MiddlewareConfig(
            middleware_class=middleware_class,
            layer=layer,
            name=name,
            required=required,
            enabled=enabled,
            depends_on=depends_on or [],
            documentation=documentation
        )
        self.middleware[name] = config
        return self

    def apply(self, app: FastAPI, skip_missing: bool = False) -> None:
        """
        Apply all registered middleware to FastAPI app in correct order.

        Execution order (applied in REVERSE):
          1. OUTPUT layer middleware (outermost — runs last in request chain)
          2. AUTH layer middleware (middle)
          3. INPUT layer middleware (innermost — runs first)

        Args:
            app: FastAPI application instance
            skip_missing: If True, don't error on missing dependencies

        Raises:
            ValueError: If dependencies are not satisfied or circular dependency exists
        """
        # Validate dependencies
        self._validate_dependencies(skip_missing)

        # Compute execution order (LIFO, so register in reverse)
        self._execution_order = self._compute_execution_order()

        # Log plan
        self._log_execution_plan()

        # Apply in reverse order (OUTPUT → AUTH → INPUT)
        # because FastAPI/Starlette applies LIFO (last registered = first executed)
        for layer in [MiddlewareLayer.OUTPUT, MiddlewareLayer.AUTH, MiddlewareLayer.INPUT]:
            for name in self._execution_order:
                config = self.middleware[name]
                if config.layer == layer and config.enabled:
                    logger.info(f"Applying middleware: {name} ({layer.value})")
                    app.add_middleware(config.middleware_class)

    def _validate_dependencies(self, skip_missing: bool = False) -> None:
        """Ensure all dependencies exist and are acyclic.

        Raises:
            ValueError: If dependency not found or circular dependency exists
        """
        for name, config in self.middleware.items():
            if not config.enabled:
                continue

            for dep in config.depends_on:
                if dep not in self.middleware:
                    if not skip_missing and config.required:
                        raise ValueError(
                            f"Middleware '{name}' depends on '{dep}' which is not registered"
                        )
                    logger.warning(f"Middleware '{name}' depends on missing '{dep}'")

        # Check for cycles (simple DFS)
        visited: set[str] = set()
        rec_stack: set[str] = set()

        def visit(name: str) -> None:
            if name in rec_stack:
                raise ValueError(f"Circular dependency detected involving '{name}'")
            if name in visited:
                return
            visited.add(name)
            rec_stack.add(name)
            config = self.middleware.get(name)
            if config:
                for dep in config.depends_on:
                    if dep in self.middleware and self.middleware[dep].enabled:
                        visit(dep)
            rec_stack.remove(name)

        for name in self.middleware:
            if name not in visited and self.middleware[name].enabled:
                visit(name)

    def _compute_execution_order(self) -> List[str]:
        """Topological sort based on depends_on edges.

        Returns middleware names in dependency order (dependencies first).
        """
        visited: set[str] = set()
        order: List[str] = []

        def visit(name: str) -> None:
            if name in visited:
                return
            visited.add(name)
            config = self.middleware.get(name)
            if config and config.enabled:
                for dep in config.depends_on:
                    if dep in self.middleware:
                        visit(dep)
                order.append(name)

        for name in self.middleware:
            if self.middleware[name].enabled:
                visit(name)

        return order

    def _log_execution_plan(self) -> None:
        """Log the execution plan for debugging."""
        logger.info("=" * 70)
        logger.info("MIDDLEWARE EXECUTION PLAN")
        logger.info("=" * 70)

        for layer in [MiddlewareLayer.OUTPUT, MiddlewareLayer.AUTH, MiddlewareLayer.INPUT]:
            logger.info(f"\nLayer: {layer.value.upper()}")
            logger.info("-" * 70)
            for name in self._execution_order:
                config = self.middleware[name]
                if config.layer == layer and config.enabled:
                    deps_str = f" → depends_on: {config.depends_on}" if config.depends_on else ""
                    logger.info(f"  {name}{deps_str}")
                    if config.documentation:
                        for line in config.documentation.split("\n"):
                            logger.info(f"    {line}")

        logger.info("\n" + "=" * 70)
        logger.info("Execution order (DISPATCH):")
        logger.info("-" * 70)
        for i, name in enumerate(reversed(self._execution_order), 1):
            config = self.middleware[name]
            if config.enabled:
                logger.info(f"  {i}. {name} ({config.layer.value})")
        logger.info("=" * 70)

    def get_config(self, name: str) -> MiddlewareConfig:
        """Get configuration for a registered middleware."""
        return self.middleware.get(name)

    def enable(self, name: str) -> "MiddlewareStack":
        """Enable a middleware."""
        if name in self.middleware:
            self.middleware[name].enabled = True
        return self

    def disable(self, name: str) -> "MiddlewareStack":
        """Disable a middleware."""
        if name in self.middleware:
            self.middleware[name].enabled = False
        return self

    def is_enabled(self, name: str) -> bool:
        """Check if a middleware is enabled."""
        config = self.middleware.get(name)
        return config.enabled if config else False
