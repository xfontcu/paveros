"""
Middleware auth - stubs preexistentes faltantes en codebase.

NOTA: Este módulo es referenciado por gap10_digital_thread.py, gap11_oee_analytics.py
y maintenance_reports.py pero NO existía en el codebase original. Se crea aquí
como stub mínimo para desbloquear los imports. La implementación real debería
unificarse con `app.api.dependencies.get_current_user` que es la fuente de verdad.

TODO: refactor mover los gap10/11 + maintenance_reports a usar
`app.api.dependencies.get_current_user` en lugar de `verify_token` y eliminar
este stub.
"""

from typing import Optional
from dataclasses import dataclass
from fastapi import Depends, Request

# Importar la implementación real para encadenar
from app.api.dependencies import get_current_user


@dataclass
class RLSContext:
    """Contexto RLS multi-tenant — stub mínimo compatible con uso en gap10/gap11.

    Atributos esperados por los routers que lo consumen:
    - user_id: UUID del usuario autenticado
    - company_id: tenant aislado por RLS
    - security_level: 1-5 (1=user, 5=super_admin)
    - email: identificador legible
    """
    user_id: str
    company_id: Optional[str] = None
    security_level: int = 1
    email: Optional[str] = None
    role: Optional[str] = None


async def verify_token(
    request: Request,
    current_user=Depends(get_current_user)
) -> RLSContext:
    """Verifica el JWT token y devuelve RLSContext.

    Stub que reutiliza get_current_user (la implementación real). El RLSContext
    se construye a partir del payload del JWT que get_current_user ya parsea.
    """
    # current_user es el dict devuelto por get_current_user (decoded JWT).
    # OJO (2026-06-24): get_current_user devuelve la clave de identidad como
    # `staff_id`, NO `user_id`; y el rol como `role_code`. Tomar `user_id`
    # directamente dejaba RLSContext.user_id="" (auditoría vacía, Biblia 5).
    # Fallback encadenado staff_id -> user_id para robustez.
    if isinstance(current_user, dict):
        return RLSContext(
            user_id=str(current_user.get("staff_id") or current_user.get("user_id", "")),
            company_id=current_user.get("company_id"),
            security_level=int(current_user.get("security_level", 1)),
            email=current_user.get("email"),
            role=current_user.get("role") or current_user.get("role_code")
        )
    # Si get_current_user devuelve un objeto con atributos
    return RLSContext(
        user_id=str(getattr(current_user, "user_id", "") or getattr(current_user, "id", "")),
        company_id=getattr(current_user, "company_id", None),
        security_level=int(getattr(current_user, "security_level", 1) or 1),
        email=getattr(current_user, "email", None),
        role=getattr(current_user, "role", None)
    )


__all__ = ["verify_token", "RLSContext"]
