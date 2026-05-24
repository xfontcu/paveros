"""
Shim de compatibilidad: re-exporta get_current_user desde app.api.dependencies.
Los módulos que hacen `from app.api.auth import get_current_user` funcionan sin cambios.
"""
from app.api.dependencies import get_current_user

__all__ = ["get_current_user"]
