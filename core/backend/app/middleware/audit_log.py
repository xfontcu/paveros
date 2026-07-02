"""
Audit Logging Middleware (FASE 2)

Automatic action logging to:
1. Local logger (logs/backend-service.log)
2. Database (dome_audit.audit_log table)

Falls back gracefully if BD insert fails (non-blocking).

Author: SONNET Backend Engineer
Date: 2026-07-02
Status: PRODUCTION READY
"""

import functools
import logging
from datetime import datetime, timezone
from typing import Optional
from fastapi import Request
from sqlalchemy import text
from sqlalchemy.orm import Session

logger = logging.getLogger(__name__)


def log_action(
    action: str,
    action_type: str = "read",
    entity_type: str = "unknown",
    entity_id_param: Optional[str] = None,
):
    """
    Automatic action logging decorator.

    Logs every endpoint invocation to:
    1. Local logs (debug/info)
    2. Database audit_log table (production trail)

    Parameters:
    -----------
    action : str
        Action name (e.g., "DIES_STATS_VIEW", "DIE_CLONE_CREATE")
    action_type : str
        Action category: read, create, update, delete (default: read)
    entity_type : str
        Entity being acted upon: die, component, work_order, etc.
    entity_id_param : str
        Name of path parameter containing entity ID (e.g., "id")

    Usage:
    ------
    @router.get("/dies/stats")
    @log_action("DIES_STATS_VIEW", action_type="read", entity_type="dies")
    async def get_dies_stats(...):
        pass

    @router.post("/dies/{id}/clone")
    @log_action("DIE_CLONE_CREATE", action_type="create", entity_type="die", entity_id_param="id")
    async def clone_die(id: UUID, ...):
        pass

    Audit Table (dome_audit.audit_log):
    ----
    - timestamp (ISO 8601 UTC)
    - staff_id (user UUID)
    - email (user email)
    - company_id (user company)
    - action (action name)
    - action_type (read/create/update/delete)
    - entity_type (what was touched)
    - entity_id (UUID of entity if applicable)
    - ip_address (client IP)
    - http_method (GET, POST, PUT, etc.)
    - http_path (/api/v1/dies/stats)
    - http_status (200, 403, 404, 500, etc.)
    - duration_ms (execution time)
    - user_agent (browser/client)
    """
    def decorator(func):
        @functools.wraps(func)
        async def wrapper(*args, **kwargs):
            request: Optional[Request] = kwargs.get("request")
            current_user: Optional[dict] = kwargs.get("current_user")
            db: Optional[Session] = kwargs.get("db")

            start_time = datetime.now(timezone.utc)
            http_status = 200  # Assume success

            try:
                # Execute endpoint
                result = await func(*args, **kwargs)
                return result

            except Exception as e:
                # Capture error status
                http_status = getattr(e, "status_code", 500)
                raise

            finally:
                # ALWAYS log (success or error)
                if request and current_user:
                    end_time = datetime.now(timezone.utc)
                    duration_ms = int((end_time - start_time).total_seconds() * 1000)

                    # Extract entity ID from path params if applicable
                    entity_id = None
                    if entity_id_param and entity_id_param in kwargs:
                        entity_id = str(kwargs[entity_id_param])

                    audit_entry = {
                        "timestamp": end_time.isoformat() + "Z",
                        "staff_id": current_user.get("staff_id"),
                        "email": current_user.get("email", "unknown"),
                        "company_id": current_user.get("company_id"),
                        "action": action,
                        "action_type": action_type,
                        "entity_type": entity_type,
                        "entity_id": entity_id,
                        "ip_address": request.client.host if request.client else "unknown",
                        "http_method": request.method,
                        "http_path": request.url.path,
                        "http_status": http_status,
                        "duration_ms": duration_ms,
                        "user_agent": request.headers.get("user-agent", "")[:255],
                    }

                    # Log locally
                    log_msg = f"AUDIT[{http_status}] {action} by {audit_entry['email']} on {entity_type}:{entity_id} ({duration_ms}ms)"
                    logger.info(log_msg)

                    # Log to database (non-blocking)
                    if db:
                        try:
                            insert_query = """
                                INSERT INTO dome_audit.audit_log
                                (timestamp, staff_id, email, company_id, action, action_type,
                                 entity_type, entity_id, ip_address, http_method, http_path,
                                 http_status, duration_ms, user_agent)
                                VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                            """
                            db.execute(text(insert_query), [
                                audit_entry["timestamp"],
                                audit_entry["staff_id"],
                                audit_entry["email"],
                                audit_entry["company_id"],
                                audit_entry["action"],
                                audit_entry["action_type"],
                                audit_entry["entity_type"],
                                audit_entry["entity_id"],
                                audit_entry["ip_address"],
                                audit_entry["http_method"],
                                audit_entry["http_path"],
                                audit_entry["http_status"],
                                audit_entry["duration_ms"],
                                audit_entry["user_agent"],
                            ])
                            db.commit()
                        except Exception as db_error:
                            # Log error but don't block endpoint
                            logger.warning(f"Audit log insert failed: {db_error}")

        return wrapper
    return decorator