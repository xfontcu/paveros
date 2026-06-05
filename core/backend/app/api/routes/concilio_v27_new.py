"""DEPRECATED — Compatibility shim. Reexporta el router consolidado desde concilio_v27.

La versión "_new" anterior no aplicaba RLS ni hardening de SQL injection. Toda nueva
importación debe usar `from app.api.routes.concilio_v27 import router`. Este módulo se
mantiene solo para no romper imports legacy y emite DeprecationWarning en runtime.
"""
import warnings

warnings.warn(
    "app.api.routes.concilio_v27_new ha sido consolidado en concilio_v27. "
    "Actualiza tus imports a 'from app.api.routes.concilio_v27 import router'.",
    DeprecationWarning,
    stacklevel=2,
)

from app.api.routes.concilio_v27 import router  # noqa: E402, F401

__all__ = ["router"]
