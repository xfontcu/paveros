"""Helpers compartidos: validación SQL, contexto módulo, detección modelo, llamadas a Ollama, fallback BD.

Mantienen las firmas y comportamiento exactos del ai.py original; movidos aquí intactos para
reutilizar desde los sub-routers (chat, rag, copilot, experts) sin duplicación.
"""
from __future__ import annotations
import logging
import re
import time
from typing import Optional

import httpx

from app.api.error_handler_fixed import catch_api_errors
from app.database import db
from .config import (
    OLLAMA_BASE, OLLAMA_MODEL, OLLAMA_MODEL_EXPERTS,
    OLLAMA_MODEL_72B, _model_cache,
)

logger = logging.getLogger(__name__)


# ── Validación SQL identifier (anti-SQLi en f-string SQL legacy) ─────────────
_SQL_IDENTIFIER_RE = re.compile(r'^[a-zA-Z_][a-zA-Z0-9_.]*$')


@catch_api_errors
def _validate_sql_identifier(name: str, context: str = "identifier") -> str:
    """Valida que `name` sea identificador SQL seguro (schema.table o columna).
    Solo permite alfanuméricos, underscore y punto."""
    if not name or not _SQL_IDENTIFIER_RE.match(name):
        raise ValueError(f"Invalid SQL {context}: {name!r}")
    return name


# ── Auto-detección modelo 72B/7B con cache 5min y backoff exponencial ────────
@catch_api_errors
async def _detect_best_model() -> dict:
    """Detecta el mejor modelo disponible verificando RAM y modelos instalados.
    Retorna dict con model, tier, ram_gb, cached, reason."""
    now = time.time()
    cache = _model_cache

    if (cache["available_model"]
            and (now - cache["last_check"]) < cache["check_interval"]):
        return {
            "model": cache["available_model"],
            "tier": cache["model_tier"],
            "ram_gb": cache["ram_gb"],
            "cached": True,
        }

    result = {"model": OLLAMA_MODEL_EXPERTS, "tier": "7b", "ram_gb": 0, "cached": False, "reason": ""}

    try:
        import psutil
        ram_bytes = psutil.virtual_memory().total
        ram_gb = ram_bytes / (1024 ** 3)
        result["ram_gb"] = round(ram_gb, 1)
        cache["ram_gb"] = round(ram_gb, 1)

        async with httpx.AsyncClient(timeout=5.0) as client:
            resp = await client.get(f"{OLLAMA_BASE}/api/tags")
            resp.raise_for_status()
            models = resp.json().get("models", [])
            model_names = [m.get("name", "") for m in models]

        has_72b = any(c in model_names for c in [
            OLLAMA_MODEL_72B, "paverbd-unified:72b", "qwen2.5:72b"
        ])
        ram_sufficient = ram_gb >= 48.0

        if has_72b and ram_sufficient:
            for candidate in [OLLAMA_MODEL_72B, "paverbd-unified:72b", "qwen2.5:72b"]:
                if candidate in model_names:
                    result["model"] = candidate
                    result["tier"] = "72b"
                    result["reason"] = f"72B disponible ({ram_gb:.0f}GB RAM suficiente)"
                    cache["72b_ready"] = True
                    logger.info("AUTO-DETECT: 72B ACTIVADO — %s (%.1fGB RAM)", candidate, ram_gb)
                    break
        elif has_72b and not ram_sufficient:
            result["reason"] = (
                f"72B instalado pero RAM insuficiente "
                f"({ram_gb:.0f}GB < 48GB necesarios). Usando 7B."
            )
            cache["72b_ready"] = False
            logger.info("AUTO-DETECT: 72B instalado pero no cabe (%.1fGB RAM). Esperando upgrade.", ram_gb)
            for pref in [OLLAMA_MODEL_EXPERTS, "paverbd-experts:7b", OLLAMA_MODEL]:
                if pref in model_names:
                    result["model"] = pref
                    break
        else:
            result["reason"] = "72B no instalado. Usando 7B."
            cache["72b_ready"] = False
            for pref in [OLLAMA_MODEL_EXPERTS, "paverbd-experts:7b", OLLAMA_MODEL]:
                if pref in model_names:
                    result["model"] = pref
                    break

        cache["consecutive_failures"] = 0

    except ImportError:
        result["reason"] = "psutil no disponible, usando deteccion basica"
        try:
            async with httpx.AsyncClient(timeout=5.0) as client:
                resp = await client.get(f"{OLLAMA_BASE}/api/tags")
                resp.raise_for_status()
                models = resp.json().get("models", [])
                model_names = [m.get("name", "") for m in models]
            for pref in [OLLAMA_MODEL_EXPERTS, "paverbd-experts:7b", OLLAMA_MODEL]:
                if pref in model_names:
                    result["model"] = pref
                    break
        except Exception:
            pass
    except (ValueError, TypeError, KeyError, IndexError):
        cache["consecutive_failures"] += 1
        cache["check_interval"] = min(300 * (2 ** cache["consecutive_failures"]), 1800)
        result["reason"] = "Error en datos de deteccion"
        logger.debug("AUTO-DETECT data error (%d consecutivos)", cache["consecutive_failures"])
    except Exception:
        cache["consecutive_failures"] += 1
        cache["check_interval"] = min(300 * (2 ** cache["consecutive_failures"]), 1800)
        result["reason"] = "Error inesperado en deteccion"
        logger.exception("AUTO-DETECT error (%d consecutivos)", cache["consecutive_failures"])

    cache["available_model"] = result["model"]
    cache["model_tier"] = result["tier"]
    cache["last_check"] = now
    return result


# ── Selección modelo con preferencia experts vs 32B/72B ─────────────────────
@catch_api_errors
async def _try_ollama_models(prefer_experts: bool = False) -> str:
    """Encuentra el mejor modelo disponible.
    Si 72B y RAM ≥48GB → 72B. Si no, respeta prefer_experts."""
    try:
        detection = await _detect_best_model()
        model = detection["model"]
        tier = detection["tier"]

        if tier == "72b":
            logger.debug("Usando modelo %s (auto-detectado, tier=%s)", model, tier)
            return model

        if prefer_experts:
            async with httpx.AsyncClient(timeout=5.0) as client:
                resp = await client.get(f"{OLLAMA_BASE}/api/tags")
                resp.raise_for_status()
                models = resp.json().get("models", [])
                model_names = [m.get("name", "") for m in models]
            if OLLAMA_MODEL_EXPERTS in model_names:
                return OLLAMA_MODEL_EXPERTS

        return model
    except (ValueError, TypeError, KeyError, IndexError):
        logger.debug("Model detection data error")
    except Exception:
        logger.debug("Model detection fallback")
    return OLLAMA_MODEL_EXPERTS if prefer_experts else OLLAMA_MODEL


# ── Llamadas a Ollama (7B y 32B/72B) + fallback BD ──────────────────────────
@catch_api_errors
async def _call_ollama(messages: list, stream: bool = False,
                       prefer_experts: bool = False) -> str:
    """Llama a Ollama /api/chat. Fallback a respuesta basada en BD si falla."""
    try:
        model = await _try_ollama_models(prefer_experts=prefer_experts)
        async with httpx.AsyncClient(timeout=60.0) as client:
            response = await client.post(
                f"{OLLAMA_BASE}/api/chat",
                json={
                    "model": model,
                    "messages": messages,
                    "stream": False,
                    "options": {"temperature": 0.7, "num_predict": 1024},
                },
            )
            response.raise_for_status()
            data = response.json()
            return data.get("message", {}).get("content", "Sin respuesta del modelo.")
    except (httpx.TimeoutException, httpx.ConnectError, httpx.HTTPError):
        logger.debug("Ollama network error, using fallback")
        return _generate_fallback_response(messages)
    except (ValueError, KeyError):
        logger.debug("Ollama response parse error, using fallback")
        return _generate_fallback_response(messages)
    except Exception:
        logger.warning("Ollama unavailable, using fallback")
        return _generate_fallback_response(messages)


@catch_api_errors
async def _call_ollama_32b(messages: list, temperature: float = 0.1,
                           max_tokens: int = 2048) -> str:
    """Tareas complejas (gráficos, análisis profundo). Auto-detecta 72B/7B.
    Nombre `_32b` por compat con callers existentes."""
    try:
        detection = await _detect_best_model()
        model = detection["model"]
        tier = detection["tier"]

        if tier == "unknown" or not model:
            async with httpx.AsyncClient(timeout=5.0) as client:
                resp = await client.get(f"{OLLAMA_BASE}/api/tags")
                resp.raise_for_status()
                models = resp.json().get("models", [])
                model_names = [m.get("name", "") for m in models]
            for candidate in [OLLAMA_MODEL_72B, "paverbd-unified:72b",
                              "qwen2.5:72b", "qwen2.5-coder:32b",
                              OLLAMA_MODEL_EXPERTS, OLLAMA_MODEL]:
                if candidate in model_names:
                    model = candidate
                    break
            if not model and model_names:
                model = model_names[0]
            if not model:
                model = OLLAMA_MODEL_EXPERTS

        logger.info("Complex query using model: %s (tier=%s, RAM=%.1fGB)",
                    model, tier, detection.get("ram_gb", 0))

        async with httpx.AsyncClient(timeout=120.0) as client:
            response = await client.post(
                f"{OLLAMA_BASE}/api/chat",
                json={
                    "model": model,
                    "messages": messages,
                    "stream": False,
                    "options": {"temperature": temperature, "num_predict": max_tokens},
                },
            )
            response.raise_for_status()
            data = response.json()
            return data.get("message", {}).get("content", "Sin respuesta del modelo.")
    except (httpx.TimeoutException, httpx.ConnectError, httpx.HTTPError):
        logger.debug("32B model network error, using experts fallback")
        return await _call_ollama(messages, prefer_experts=True)
    except (ValueError, KeyError):
        logger.debug("32B model response parse error, using experts fallback")
        return await _call_ollama(messages, prefer_experts=True)
    except Exception:
        logger.warning("32B model unavailable, using experts fallback")
        return await _call_ollama(messages, prefer_experts=True)


# ── Contexto de módulo (datos BD reales) ─────────────────────────────────────
@catch_api_errors
def _get_module_context(module: str, entity_id: Optional[str] = None) -> str:
    """Obtiene contexto real de la BD para el módulo especificado.
    Soporta: dies, work-orders, stock, manufacturing-orders, incidents, oee, machines, dashboard."""
    context_parts: list[str] = []
    try:
        if module == "dies":
            if entity_id:
                rows = db.execute_query(
                    "SELECT TOP 1 d.die_number, d.description, d.status, d.current_strokes, d.max_strokes, "
                    "d.location, d.material_grade "
                    "FROM engineering.dies d WHERE d.id = ?", [entity_id]
                )
                if rows:
                    r = rows[0]
                    context_parts.append(
                        f"Troquel: {r['die_number']} | Estado: {r['status']} | "
                        f"Golpes: {r['current_strokes']}/{r['max_strokes']} | "
                        f"Ubicacion: {r['location']} | Material: {r['material_grade']}"
                    )
            else:
                rows = db.execute_query(
                    "SELECT status, COUNT(*) as cnt FROM engineering.dies GROUP BY status"
                )
                context_parts.append("Distribucion troqueles: " + ", ".join(
                    f"{r['status']}={r['cnt']}" for r in rows
                ))

        elif module == "work-orders":
            rows = db.execute_query(
                "SELECT status, COUNT(*) as cnt FROM maintenance.work_orders WHERE is_active = 1 GROUP BY status"
            )
            context_parts.append("OTs por estado: " + ", ".join(
                f"{r['status']}={r['cnt']}" for r in rows
            ))
            overdue = db.execute_query(
                "SELECT COUNT(*) as cnt FROM engineering.dies "
                "WHERE next_maintenance_due < CAST(SYSDATETIME() AS DATE) "
                "AND status = 'active' AND is_active = 1"
            )
            if overdue and overdue[0]['cnt'] > 0:
                context_parts.append(f"Troqueles con mantenimiento vencido: {overdue[0]['cnt']}")

        elif module == "stock":
            rows = db.execute_query(
                "SELECT dc.position_code, dc.component_category, "
                "sl.available_quantity, dc.min_stock_level, d.die_number "
                "FROM maintenance.stock_levels sl "
                "JOIN engineering.die_components dc ON dc.id = sl.component_def_id "
                "JOIN engineering.dies d ON d.id = dc.die_id "
                "WHERE dc.min_stock_level > 0 AND sl.available_quantity < dc.min_stock_level"
            )
            if rows:
                context_parts.append(f"Alertas stock ({len(rows)} items bajo minimo):")
                for r in rows[:10]:
                    context_parts.append(
                        f"  - {r['position_code']} ({r['component_category']}) en {r['die_number']}: "
                        f"{r['available_quantity']}/{r['min_stock_level']}"
                    )
            else:
                context_parts.append("No hay alertas de stock. Todos los niveles OK.")

        elif module == "manufacturing-orders":
            rows = db.execute_query(
                "SELECT status, COUNT(*) as cnt FROM maintenance.manufacturing_orders WHERE is_active=1 GROUP BY status"
            )
            context_parts.append("OFs por estado: " + ", ".join(
                f"{r['status']}={r['cnt']}" for r in rows
            ))

        elif module == "incidents":
            rows = db.execute_query(
                "SELECT severity, COUNT(*) as cnt FROM maintenance.of_incidents "
                "WHERE status NOT IN ('closed','resolved') AND is_active=1 GROUP BY severity"
            )
            if rows:
                context_parts.append("Incidencias abiertas: " + ", ".join(
                    f"{r['severity']}={r['cnt']}" for r in rows
                ))
            else:
                context_parts.append("No hay incidencias abiertas.")

        elif module == "oee":
            rows = db.execute_query(
                "SELECT TOP 5 pl.name as press_line_name, s.availability_pct, s.performance_pct, "
                "s.quality_pct, s.oee_pct, s.snapshot_date, s.shift "
                "FROM maintenance.oee_snapshots s "
                "JOIN engineering.press_lines pl ON pl.id = s.press_line_id "
                "ORDER BY s.snapshot_date DESC, s.shift DESC"
            )
            if rows:
                context_parts.append("Ultimos registros OEE:")
                for r in rows:
                    context_parts.append(
                        f"  - {r['press_line_name']} ({r['snapshot_date']}, turno {r['shift']}): "
                        f"OEE={r['oee_pct']:.1f}% "
                        f"(D={r['availability_pct']:.1f}% R={r['performance_pct']:.1f}% C={r['quality_pct']:.1f}%)"
                    )

        elif module == "machines":
            rows = db.execute_query(
                "SELECT category, status, COUNT(*) as cnt "
                "FROM master.machines WHERE is_active = 1 GROUP BY category, status ORDER BY category"
            )
            if rows:
                context_parts.append("Parque de maquinaria:")
                by_cat: dict = {}
                for r in rows:
                    cat = r['category']
                    if cat not in by_cat:
                        by_cat[cat] = []
                    by_cat[cat].append(f"{r['status']}={r['cnt']}")
                for cat, stats in by_cat.items():
                    context_parts.append(f"  - {cat}: {', '.join(stats)}")
            alerts = db.execute_query(
                "SELECT "
                "(SELECT COUNT(*) FROM master.machines m WHERE m.is_active=1 AND m.status='active' "
                " AND EXISTS(SELECT 1 FROM maintenance.machine_maintenance_log ml WHERE ml.machine_id=m.id AND ml.is_active=1 "
                "   HAVING DATEDIFF(HOUR, MAX(ml.performed_at), SYSDATETIME()) > m.maintenance_interval_hours)) as maint_due, "
                "(SELECT COUNT(*) FROM maintenance.machine_calibrations mc "
                " JOIN master.machines m2 ON m2.id=mc.machine_id WHERE mc.is_active=1 "
                " AND mc.next_calibration_date < CAST(SYSDATETIME() AS DATE)) as calib_due"
            )
            if alerts and alerts[0]:
                a = alerts[0]
                if a.get('maint_due', 0) > 0:
                    context_parts.append(f"⚠️ {a['maint_due']} maquinas con mantenimiento pendiente")
                if a.get('calib_due', 0) > 0:
                    context_parts.append(f"⚠️ {a['calib_due']} maquinas con calibracion vencida")

        elif module == "dashboard" or module == "general":
            summary = db.execute_query(
                "SELECT "
                "(SELECT COUNT(*) FROM engineering.dies WHERE status='active' AND is_active=1) as active_dies, "
                "(SELECT COUNT(*) FROM maintenance.work_orders WHERE status NOT IN ('completed','cancelled') AND is_active=1) as open_wos, "
                "(SELECT COUNT(*) FROM engineering.dies WHERE next_maintenance_due < CAST(SYSDATETIME() AS DATE) AND status='active' AND is_active=1) as overdue, "
                "(SELECT COUNT(*) FROM maintenance.stock_levels sl JOIN engineering.die_components dc ON dc.id=sl.component_def_id WHERE dc.min_stock_level>0 AND sl.available_quantity<dc.min_stock_level) as stock_alerts, "
                "(SELECT COUNT(*) FROM master.machines WHERE status='active' AND is_active=1) as active_machines, "
                "(SELECT COUNT(*) FROM master.machines m WHERE m.is_active=1 AND m.status='active' "
                " AND EXISTS(SELECT 1 FROM maintenance.machine_maintenance_log ml WHERE ml.machine_id=m.id AND ml.is_active=1 "
                "   HAVING DATEDIFF(HOUR, MAX(ml.performed_at), SYSDATETIME()) > m.maintenance_interval_hours)) as machine_maint_alerts"
            )
            if summary:
                s = summary[0]
                context_parts.append(
                    f"Resumen: {s['active_dies']} troqueles activos, "
                    f"{s['open_wos']} OTs abiertas ({s['overdue']} mto. vencidos), "
                    f"{s['stock_alerts']} alertas stock, "
                    f"{s.get('active_machines', 0)} maquinas activas ({s.get('machine_maint_alerts', 0)} alertas mto.)"
                )

    except (ValueError, TypeError, KeyError, IndexError):
        logger.debug("Context gathering data error for %s", module)
        context_parts.append(f"(No se pudo obtener contexto de {module})")
    except Exception:
        logger.warning("Context gathering error for %s", module)
        context_parts.append(f"(No se pudo obtener contexto de {module})")

    return "\n".join(context_parts) if context_parts else ""


# ── Fallback BD (cuando Ollama no responde) ──────────────────────────────────
@catch_api_errors
def _generate_fallback_response(messages: list) -> str:
    """Genera respuesta basada en BD cuando Ollama no está disponible."""
    context_parts: list[str] = []
    for msg in messages:
        if msg["role"] == "system" and "Contexto" in msg.get("content", ""):
            context_parts.append(msg["content"])

    try:
        summary = db.execute_query(
            "SELECT "
            "(SELECT COUNT(*) FROM engineering.dies WHERE status='active' AND is_active=1) as active_dies, "
            "(SELECT COUNT(*) FROM engineering.dies WHERE is_active=1) as total_dies, "
            "(SELECT COUNT(*) FROM maintenance.work_orders WHERE status NOT IN ('completed','cancelled') AND is_active=1) as open_wos, "
            "(SELECT COUNT(*) FROM engineering.dies WHERE next_maintenance_due < CAST(SYSDATETIME() AS DATE) AND status='active' AND is_active=1) as overdue_wos, "
            "(SELECT COUNT(*) FROM maintenance.stock_levels sl JOIN engineering.die_components dc ON dc.id=sl.component_def_id WHERE dc.min_stock_level>0 AND sl.available_quantity<dc.min_stock_level) as stock_alerts, "
            "(SELECT COUNT(*) FROM maintenance.manufacturing_orders WHERE status IN ('draft','active') AND is_active=1) as active_ofs, "
            "(SELECT COUNT(*) FROM master.machines WHERE status='active' AND is_active=1) as active_machines"
        )
        s = summary[0] if summary else {}

        response = f"""📊 **Informe del Sistema PaverBD** (datos en tiempo real)

🔧 **Troqueles**: {s.get('active_dies', 0)} activos de {s.get('total_dies', 0)} total
📋 **Ordenes de Trabajo**: {s.get('open_wos', 0)} abiertas"""
        if s.get('overdue_wos', 0) > 0:
            response += f" (⚠️ {s['overdue_wos']} vencidas)"
        response += f"""
🏭 **Ordenes Fabricacion**: {s.get('active_ofs', 0)} activas
📦 **Stock**: {s.get('stock_alerts', 0)} alertas de minimo
⚙️ **Maquinaria**: {s.get('active_machines', 0)} maquinas activas"""

        if context_parts:
            response += "\n\n📌 **Detalle del modulo**:\n" + "\n".join(
                c.replace("Contexto del modulo ", "").replace("Contexto actual del modulo ", "")
                for c in context_parts
            )

        response += "\n\n💡 _Respuesta generada con datos reales de BD. Para analisis avanzado con IA, activa Ollama con un modelo Qwen2.5._"
        return response

    except (ValueError, TypeError, KeyError, IndexError):
        logger.debug("Fallback generation: data error")
        return "⚠️ Error en generacion de respuesta."
    except Exception:
        logger.warning("Fallback generation: unexpected error")
        return "⚠️ IA local no disponible y no se pudieron obtener datos del sistema."
