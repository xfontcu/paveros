"""ADR-043 implementación — RLSContextMiddleware ampliado con department_id.

SKELETON — NO APLICAR. Propuesta para Sprint 2.

Reemplaza (en coexistencia) a app/middleware/session_context.py.
Diferencia clave: lee 3 cookies cascade y setea 7 claves SESSION_CONTEXT:

    user_id               (legacy)
    user_company_id_guid  (legacy, ADR-005)
    user_department_id_guid (NUEVO — ADR-043)
    user_security_level   (legacy)
    effective_token_level (NUEVO — DEPT|EMPRESA|GRUPO)
    see_demo_data         (legacy, ADR-005)
    system_mode           (legacy)

Las funciones RLS (V554 fn_demo_filter + V664 fn_rls_dept_company_demo)
leen estas claves para aplicar el filtro 4-dimensional.
"""
from __future__ import annotations

import logging
from typing import Optional

from starlette.middleware.base import BaseHTTPMiddleware
from starlette.requests import Request
from starlette.responses import Response

# Stub imports — Sprint 2 cablear:
# from app.security.auth_3_capas import TokenVerifier, AuthLevel
# from app.database import set_dome_session_context_v2, clear_dome_session_context

logger = logging.getLogger(__name__)


class RLSContextDeptMiddleware(BaseHTTPMiddleware):
    """Middleware que lee cookies cascade (dept/empresa/grupo) y setea
    SESSION_CONTEXT en SQL Server para RLS 4-dimensional.

    Coexiste con SessionContextMiddleware legacy durante Sprint 4 rollout.
    """

    async def dispatch(self, request: Request, call_next) -> Response:
        try:
            self._set_cascade_context(request)
        except Exception as e:
            logger.debug("RLSContextDept: no se pudo resolver cascade: %s", e)

        try:
            response = await call_next(request)
            return response
        finally:
            # clear_dome_session_context()
            pass

    def _set_cascade_context(self, request: Request) -> None:
        """Lee 3 cookies, verifica firmas + chain, setea SESSION_CONTEXT."""
        # 1. Cookies httpOnly emitidas por endpoints login-dept/upgrade-*
        token_dept_jwt = request.cookies.get("access_token_dept")
        token_empresa_jwt = request.cookies.get("access_token_empresa")
        token_grupo_jwt = request.cookies.get("access_token_grupo")

        if not token_dept_jwt:
            return  # request anónimo — endpoints públicos como /auth/login-dept

        # 2. Verificar capa 1 (DEPT)
        # token_dept = TokenVerifier.verify_dept(token_dept_jwt)
        # if not token_dept:
        #     return  # token inválido — endpoints protegidos lanzarán 401

        # 3. Verificar capa 2 (EMPRESA) con chain
        token_empresa = None
        # if token_empresa_jwt:
        #     token_empresa = TokenVerifier.verify_empresa(
        #         token_empresa_jwt, expected_dept_jti=token_dept.jti
        #     )

        # 4. Verificar capa 3 (GRUPO) con chain
        token_grupo = None
        # if token_grupo_jwt and token_empresa:
        #     token_grupo = TokenVerifier.verify_grupo(
        #         token_grupo_jwt, expected_empresa_jti=token_empresa.jti
        #     )

        # 5. Nivel efectivo = mayor capa verificada
        # effective_level = TokenVerifier.effective_level(
        #     token_dept, token_empresa, token_grupo
        # )

        # 6. Setear request.state para decorator @requires_token_level
        # request.state.effective_token_level = effective_level.name
        # request.state.token_dept = token_dept
        # request.state.token_empresa = token_empresa
        # request.state.token_grupo = token_grupo

        # 7. Setear SESSION_CONTEXT en SQL Server
        # set_dome_session_context_v2(
        #     user_id=token_dept.staff_id,
        #     user_company_id_guid=token_dept.company_id,
        #     user_department_id_guid=token_dept.department_id,
        #     user_security_level=(token_empresa.security_level if token_empresa else 1),
        #     effective_token_level=effective_level.name,
        #     see_demo_data=self._compute_see_demo_data(token_dept.staff_id),
        #     system_mode=self._get_system_mode(),
        # )
        logger.warning("STUB _set_cascade_context — sin firma ni context real")

    def _compute_see_demo_data(self, staff_id: str) -> str:
        """Equivalente al _get_session_extras de session_context.py legacy.
        Lee dome_iam.users.is_demo_data + system_state.state_mode.

        ADR-005: si usuario.is_demo_data=0 + system_mode=NORMAL → 'false' (ve solo reales)
        """
        return "false"  # STUB

    def _get_system_mode(self) -> str:
        """SELECT TOP 1 state_mode FROM dome_core.system_state WHERE is_active=1."""
        return "IMPLEMENTACION"  # STUB


__all__ = ["RLSContextDeptMiddleware"]
