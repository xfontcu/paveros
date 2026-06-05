"""Middleware de auditoría - PaverBD v27
Fase 4: Captura mejorada — record_id real de la URL, tabla correcta,
contexto enriquecido con role_code y security_level del JWT.

Campos NOT NULL: company_id, performed_by → se extraen del JWT.
Tablas APPEND ONLY: audit_ledger (protegida por trigger).

CRÍTICO: Fallos de auditoría se LOGUEAN — nunca se silencian."""
import json
import re
import logging
import jwt
from jwt.exceptions import PyJWTError as JWTError
from starlette.middleware.base import BaseHTTPMiddleware
from starlette.requests import Request
from starlette.responses import Response
from app.database import db as global_db
from app.config import settings

logger = logging.getLogger(__name__)

# Regex para extraer UUID de la URL (record_id)
_UUID_RE = re.compile(r"[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}", re.I)

# Mapa de rutas API → tabla real en BD
_ROUTE_TO_TABLE = {
    "dies": "engineering.dies",
    "components": "engineering.die_components",
    "instances": "engineering.component_instances",
    "work-orders": "maintenance.work_orders",
    "stock": "maintenance.stock_movements",
    "dome": "dome_core.system_state",
    "masters": "master",
    "auth": "box00_adn.staff",
    "iot": "maintenance.iot_heartbeats",
    "oee": "maintenance.oee_snapshots",
    "cnc-programs": "engineering.cnc_programs",
    "emergency": "dome_iam.emergency_codes",
    "inspections": "maintenance.dimensional_inspections",
    "phases": "maintenance.of_component_phases",
    "documents": "maintenance.documents",
    "ai": "dome_core.ai_interactions",
    "rrhh": "box00_adn.staff",
    "manufacturing-orders": "maintenance.manufacturing_orders",
    "incidents": "maintenance.incidents",
    "work-cells": "maintenance.work_cells",
}


def _extract_table_and_record(path: str) -> tuple:
    """Extrae nombre de tabla y record_id de la ruta API.

    Ejemplos:
        /api/v1/dies/abc-123 → ('engineering.dies', 'abc-123')
        /api/v1/work-orders/abc/complete → ('maintenance.work_orders', 'abc')
        /api/v1/components/instances/abc/grind → ('engineering.component_instances', 'abc')
    """
    parts = path.strip("/").split("/")
    # /api/v1/{resource}/...
    resource = parts[2] if len(parts) > 2 else "unknown"

    # Caso especial: /components/instances/{id}/action
    if resource == "components" and len(parts) > 3 and parts[3] == "instances":
        table = _ROUTE_TO_TABLE.get("instances", resource)
    else:
        table = _ROUTE_TO_TABLE.get(resource, resource)

    # Buscar UUID en la ruta como record_id
    uuids = _UUID_RE.findall(path)
    record_id = uuids[-1] if uuids else None  # Último UUID = más específico

    return table, record_id


class AuditMiddleware(BaseHTTPMiddleware):
    """Intercepta POST/PUT/DELETE y registra en audit_ledger con datos del JWT."""

    async def dispatch(self, request: Request, call_next):
        response: Response = await call_next(request)

        if request.method in ("POST", "PUT", "DELETE") and response.status_code < 400:
            # Calcular datos del audit AHORA (necesitamos request context vivo)
            staff_id = None
            company_id = None
            role_code = None
            security_level = None
            token = None

            try:
                token = request.cookies.get("access_token")
                if not token:
                    auth_header = request.headers.get("authorization", "")
                    if auth_header.startswith("Bearer "):
                        token = auth_header[7:]

                if token:
                    try:
                        # CVE-2024-33663 hardening (2026-06-03): verify_signature + require exp/iat
                        payload = jwt.decode(
                            token,
                            settings.JWT_SECRET,
                            algorithms=[settings.JWT_ALGORITHM],
                            options={"verify_signature": True, "require": ["exp", "iat"]},
                        )
                        staff_id = payload.get("staff_id")
                        company_id = payload.get("company_id")
                        role_code = payload.get("role_code")
                        security_level = payload.get("security_level")
                    except JWTError:
                        pass

                if staff_id and company_id:
                    table_name, record_id = _extract_table_and_record(str(request.url.path))
                    action = {
                        "POST": "INSERT",
                        "PUT": "UPDATE",
                        "DELETE": "SOFT_DELETE",
                    }.get(request.method, "UPDATE")

                    parts = request.url.path.strip("/").split("/")
                    sub_action = None
                    for p in reversed(parts):
                        if not _UUID_RE.match(p) and p not in ("api", "v1"):
                            sub_action = p
                            break

                    context = {
                        "path": str(request.url.path),
                        "method": request.method,
                        "status_code": response.status_code,
                        "role_code": role_code,
                        "security_level": security_level,
                    }
                    if sub_action and sub_action != table_name.split(".")[-1]:
                        context["action_detail"] = sub_action

                    ip_addr = request.client.host if request.client else None
                    session_ctx = f"API v27 | {role_code or 'unknown'}"
                    method_str = request.method
                    path_str = request.url.path
                    context_json = json.dumps(context, default=str)

                    # Fire-and-forget: INSERT en thread aparte. Antes era sincrono
                    # bloqueando la response al cliente si la BD estaba lenta o el
                    # INSERT colgaba (descubierto 2026-05-19 sesion cierre hilos).
                    # Trade-off conocido IATF: si el INSERT falla post-response,
                    # solo queda en log critical (no dead-letter queue todavia).
                    # Sub-accion ADR-008 categoria C7: dead-letter queue para audit.
                    def _audit_sync():
                        try:
                            # V495 2026-05-26: redirigido a canónica dbo.audit_ledger
                            # vía SP wrapper sp_audit_log_event. maintenance.audit_ledger
                            # quedó deprecada por V430 (40 inserts drift acumulados).
                            global_db.execute_non_query(
                                "EXEC dbo.sp_audit_log_event @company_id=?, @table_name=?, "
                                "@record_id=?, @action=?, @new_values=?, "
                                "@performed_by=?, @ip_address=?, @session_context=?",
                                [
                                    company_id, table_name, record_id, action,
                                    context_json, staff_id, ip_addr, session_ctx,
                                ]
                            )
                        except Exception as exc_inner:
                            logger.critical(
                                "FALLO DE AUDITORIA async - operacion %s %s SIN registro: %s",
                                method_str, path_str, exc_inner,
                                exc_info=True,
                            )

                    import asyncio
                    asyncio.create_task(asyncio.to_thread(_audit_sync))
            except Exception as exc:
                logger.critical(
                    "FALLO DE AUDITORIA preparacion - %s %s SIN registro: %s",
                    request.method, request.url.path, exc,
                    exc_info=True,
                )

        return response
