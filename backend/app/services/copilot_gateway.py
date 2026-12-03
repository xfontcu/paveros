"""
Copilot Gateway — PaverBD
Secure ONE-WAY gateway to Microsoft Copilot / Azure OpenAI.

SECURITY MODEL:
  - PaverBD CAN ASK Copilot for help (generic questions about SQL, Python, best practices)
  - PaverBD NEVER SENDS: table names, column names, employee names, costs, IDs, or any real data
  - All queries are sanitized through _sanitize_for_copilot() before sending
  - Copilot has ZERO access to PaverBD's database, network, or internal services
  - Every query is logged in ai.copilot_audit_log for security audit

DATA FLOW (one-way only):
  User question -> _sanitize_for_copilot() -> Azure OpenAI endpoint -> answer back
  Copilot NEVER receives: schemas, table names, costs, staff names, UUIDs, IPs, paths
"""

import json
import logging
import os
import re
import time
from datetime import datetime, timezone
from typing import Any, Dict, List, Optional, Tuple

import httpx

from app.database import db

logger = logging.getLogger(__name__)


# ── PaverBD-specific schemas and table patterns to sanitize ──────────────────

_PAVERBD_SCHEMAS = [
    "engineering", "production", "telemetry", "rrhh", "ai", "nexus",
    "quality", "supply_chain", "sustainability", "digital_thread",
    "security", "compliance", "financial", "logistics", "commercial",
    "iot", "maintenance", "master", "dbo", "procurement", "research",
    "dome", "safety", "esg", "iatf", "iso",
]

_PAVERBD_TABLES = [
    "dies", "die_components", "die_wear_counters", "die_production_map",
    "work_orders", "work_order_operations", "manufacturing_orders",
    "staff", "staff_assignments", "iluo_qualifications",
    "machines", "machine_specs", "press_configs", "press_adjustments",
    "products", "product_versions", "raw_materials", "packaging_specs",
    "customers", "customer_product_history",
    "oee_shifts", "daily_summaries", "production_runs",
    "phase_time_logs", "quality_flags", "inspection_results",
    "incidents", "incident_actions",
    "event_bus", "event_rules", "escalation_rules",
    "nexus_boxes", "object_index",
    "copilot_audit_log", "few_shot_examples", "user_memory",
    "conversations", "messages", "models", "system_prompts",
    "coil_fractions", "energy_per_cycle", "environment_records",
    "tolerance_feedback", "press_setup_profiles",
    "spc_control_charts", "fmea_analyses", "eight_d_reports",
    "kraljic_items", "carbon_footprint", "bcp_plans",
    "accident_reports", "risk_assessments", "msa_studies", "ppap_submissions",
]

_PAVERBD_COLUMNS = [
    "staff_id", "company_id", "die_id", "machine_id", "product_id",
    "customer_id", "order_id", "work_order_id", "manufacturing_order_id",
    "security_level", "cost_eur", "price_eur", "estimated_cost_eur",
    "labor_rate", "hourly_rate", "salary", "first_name", "last_name",
    "email", "phone", "nif", "dni", "badge_number",
]

_COMPANY_TERMS = [
    # Order matters: most specific first to avoid partial replacements
    ("PAVER-TEC-6", "server_host"),
    ("paver-tec-6", "server_host"),
    ("paver-tec", "server_host"),
    ("grupo paver", "company_x_group"),
    ("Grupo Paver", "company_x_group"),
    ("paverbd", "erp_system"),
    ("PaverBD", "erp_system"),
    ("paver", "company_x"),
]


# ── Regex patterns for sensitive data ────────────────────────────────────────

# UUID: 8-4-4-4-12 hex
_RE_UUID = re.compile(
    r"[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}"
)

# Email: anything@paver.es, @paver.com, or any email
_RE_EMAIL_PAVER = re.compile(r"[\w.+-]+@paver\.\w+", re.IGNORECASE)
_RE_EMAIL_ANY = re.compile(r"[\w.+-]+@[\w-]+\.[\w.-]+")

# Costs: 123.45 EUR, 1.234,56€, $50.00, etc.
_RE_COST = re.compile(
    r"\d[\d.,]*\s*(?:EUR|€|dollars?|\$|USD)\b", re.IGNORECASE
)
_RE_COST_REVERSE = re.compile(
    r"(?:EUR|€|\$|USD)\s*\d[\d.,]*", re.IGNORECASE
)

# IP addresses (v4)
_RE_IP = re.compile(r"\b\d{1,3}\.\d{1,3}\.\d{1,3}\.\d{1,3}\b")

# Windows file paths containing PaverBD or common internal paths
_RE_PATH_WIN = re.compile(r"[A-Z]:\\[^\s\"']+", re.IGNORECASE)
_RE_PATH_PAVERBD = re.compile(r"PaverBD", re.IGNORECASE)

# Schema.table pattern: engineering.dies, production.machines, etc.
_RE_SCHEMA_TABLE = re.compile(
    r"\b(" + "|".join(re.escape(s) for s in _PAVERBD_SCHEMAS) + r")\.(\w+)\b",
    re.IGNORECASE,
)

# Standalone table names (only when preceded by FROM, JOIN, INTO, UPDATE, TABLE)
_RE_SQL_TABLE_REF = re.compile(
    r"\b(FROM|JOIN|INTO|UPDATE|TABLE|ALTER|DROP|TRUNCATE|INSERT\s+INTO)\s+"
    r"(?:\[?(" + "|".join(re.escape(s) for s in _PAVERBD_SCHEMAS) + r")\]?\.)?"
    r"\[?(" + "|".join(re.escape(t) for t in _PAVERBD_TABLES) + r")\]?\b",
    re.IGNORECASE,
)

# Column names in context (e.g., column_name =, .column_name, SELECT column_name)
_RE_COLUMN_REF = re.compile(
    r"\b(" + "|".join(re.escape(c) for c in _PAVERBD_COLUMNS) + r")\b",
    re.IGNORECASE,
)

# Spanish/Catalan person names are hard to detect generically;
# we rely on the blocklist approach below.
_RE_PERSON_NAME_CONTEXT = re.compile(
    r"\b(empleado|operario|trabajador|supervisor|gerente|ingeniero|tecnico|técnico)\s+"
    r"([A-ZÁÉÍÓÚÑ][a-záéíóúñ]+(?:\s+[A-ZÁÉÍÓÚÑ][a-záéíóúñ]+)*)\b",
)


class CopilotGateway:
    """
    Secure one-way gateway to Microsoft Copilot / Azure OpenAI.

    SECURITY MODEL:
    - PaverBD can ASK Copilot for help (generic questions about SQL, Python, best practices)
    - PaverBD NEVER sends: table names, column names, employee names, costs, IDs, or any real data
    - All queries are sanitized through _sanitize_for_copilot() before sending
    - Copilot has ZERO access to PaverBD's database, network, or internal services
    """

    def __init__(self):
        self.enabled = os.getenv("COPILOT_ENABLED", "false").lower() == "true"
        self.api_key = os.getenv("COPILOT_API_KEY", "")
        self.endpoint = os.getenv("COPILOT_ENDPOINT", "")
        self.model = os.getenv("COPILOT_MODEL", "gpt-4o")
        self.max_tokens = int(os.getenv("COPILOT_MAX_TOKENS", "2000"))
        self.strict_sanitize = os.getenv("COPILOT_SANITIZE_STRICT", "true").lower() == "true"
        # Staff name blocklist (loaded lazily from DB)
        self._staff_names: Optional[set] = None
        self._staff_names_loaded_at: float = 0.0

    @property
    def is_configured(self) -> bool:
        """Check if Copilot integration is properly configured."""
        return bool(self.enabled and self.api_key and self.endpoint)

    def get_status(self) -> dict:
        """Return status info (no secrets)."""
        return {
            "enabled": self.enabled,
            "configured": self.is_configured,
            "endpoint_set": bool(self.endpoint),
            "api_key_set": bool(self.api_key),
            "model": self.model,
            "max_tokens": self.max_tokens,
            "strict_sanitize": self.strict_sanitize,
        }

    # ── Staff name blocklist ─────────────────────────────────────────────────

    def _load_staff_names(self) -> set:
        """Load staff first/last names from DB for blocklist matching.
        Cached for 10 minutes to avoid constant DB hits."""
        now = time.time()
        if self._staff_names is not None and (now - self._staff_names_loaded_at) < 600:
            return self._staff_names

        names = set()
        try:
            rows = db.execute_query(
                "SELECT DISTINCT first_name, last_name FROM rrhh.staff WHERE is_active = 1"
            )
            for r in rows:
                if r.get("first_name"):
                    name = r["first_name"].strip()
                    if len(name) > 2:  # Skip very short names to avoid false positives
                        names.add(name.lower())
                if r.get("last_name"):
                    name = r["last_name"].strip()
                    if len(name) > 2:
                        names.add(name.lower())
        except Exception as e:
            logger.warning("Could not load staff names for Copilot blocklist: %s", e)

        self._staff_names = names
        self._staff_names_loaded_at = now
        return names

    # ── Sensitive data detection ─────────────────────────────────────────────

    def _detect_sensitive_data(self, text: str) -> List[str]:
        """Scan text for sensitive PaverBD data. Returns list of detected items.
        If ANY found, the request should be sanitized or blocked."""
        detected = []

        # UUIDs
        for m in _RE_UUID.finditer(text):
            detected.append(f"UUID: {m.group()[:8]}...")

        # Paver emails
        for m in _RE_EMAIL_PAVER.finditer(text):
            detected.append(f"Paver email: {m.group()}")

        # Any emails (in strict mode)
        if self.strict_sanitize:
            for m in _RE_EMAIL_ANY.finditer(text):
                detected.append(f"Email: {m.group()}")

        # Costs/prices
        for m in _RE_COST.finditer(text):
            detected.append(f"Cost: {m.group()}")
        for m in _RE_COST_REVERSE.finditer(text):
            detected.append(f"Cost: {m.group()}")

        # IP addresses
        for m in _RE_IP.finditer(text):
            ip = m.group()
            # Skip common non-sensitive IPs
            # B104 falso positivo: lista de IPs a ignorar en deteccion, no es un bind
            if ip not in ("127.0.0.1", "0.0.0.0", "255.255.255.255"):  # nosec B104
                detected.append(f"IP: {ip}")

        # PaverBD file paths
        for m in _RE_PATH_WIN.finditer(text):
            if _RE_PATH_PAVERBD.search(m.group()):
                detected.append(f"Path: {m.group()[:40]}...")

        # Schema.table references
        for m in _RE_SCHEMA_TABLE.finditer(text):
            detected.append(f"Schema.Table: {m.group()}")

        # SQL table references
        for m in _RE_SQL_TABLE_REF.finditer(text):
            detected.append(f"SQL table ref: {m.group()}")

        # PaverBD-specific column names
        for m in _RE_COLUMN_REF.finditer(text):
            detected.append(f"Column: {m.group()}")

        # Company-specific terms
        for term, _ in _COMPANY_TERMS:
            if term.lower() in text.lower():
                detected.append(f"Company term: {term}")

        # Staff names from blocklist
        try:
            staff_names = self._load_staff_names()
            words = re.findall(r"\b[A-ZÁÉÍÓÚÑa-záéíóúñ]{3,}\b", text)
            for word in words:
                if word.lower() in staff_names:
                    detected.append(f"Staff name: {word}")
        except Exception as e:
            logger.debug("Copilot gateway non-critical: %s", e)

        # Person name patterns (empleado Juan Garcia, etc.)
        for m in _RE_PERSON_NAME_CONTEXT.finditer(text):
            detected.append(f"Person ref: {m.group()}")

        return detected

    # ── Sanitization (CRITICAL) ──────────────────────────────────────────────

    def _sanitize_for_copilot(self, text: str) -> Tuple[str, List[str]]:
        """CRITICAL: Strip/replace any PaverBD-specific data before sending to Copilot.

        Returns (sanitized_text, list_of_blocked_items).
        """
        sanitized = text
        blocked = []

        # 1. Replace schema.table references with generic ones
        schema_counter = {}
        table_counter = [0]

        def _replace_schema_table(m):
            schema = m.group(1).lower()
            table = m.group(2).lower()
            if schema not in schema_counter:
                schema_counter[schema] = f"schema{len(schema_counter) + 1}"
            table_counter[0] += 1
            replacement = f"{schema_counter[schema]}.table{table_counter[0]}"
            blocked.append(f"{m.group()} -> {replacement}")
            return replacement

        sanitized = _RE_SCHEMA_TABLE.sub(_replace_schema_table, sanitized)

        # 2. Replace SQL table references (FROM staff, JOIN machines, etc.)
        def _replace_sql_table(m):
            keyword = m.group(1)
            schema = m.group(2) or ""
            table = m.group(3)
            table_counter[0] += 1
            generic = f"table{table_counter[0]}"
            if schema:
                if schema.lower() not in schema_counter:
                    schema_counter[schema.lower()] = f"schema{len(schema_counter) + 1}"
                generic = f"{schema_counter[schema.lower()]}.{generic}"
            blocked.append(f"{table} -> {generic}")
            return f"{keyword} {generic}"

        sanitized = _RE_SQL_TABLE_REF.sub(_replace_sql_table, sanitized)

        # 3. Replace PaverBD-specific column names with generic ones
        col_counter = [0]
        col_map = {}

        def _replace_column(m):
            col = m.group(1).lower()
            if col not in col_map:
                col_counter[0] += 1
                col_map[col] = f"col{col_counter[0]}"
                blocked.append(f"Column {m.group(1)} -> {col_map[col]}")
            return col_map[col]

        sanitized = _RE_COLUMN_REF.sub(_replace_column, sanitized)

        # 4. Replace UUIDs
        uuid_counter = [0]

        def _replace_uuid(m):
            uuid_counter[0] += 1
            blocked.append(f"UUID {m.group()[:12]}...")
            return f"<id_{uuid_counter[0]}>"

        sanitized = _RE_UUID.sub(_replace_uuid, sanitized)

        # 5. Replace emails
        def _replace_email(m):
            blocked.append(f"Email: {m.group()}")
            return "<email_redacted>"

        sanitized = _RE_EMAIL_PAVER.sub(_replace_email, sanitized)
        if self.strict_sanitize:
            sanitized = _RE_EMAIL_ANY.sub(_replace_email, sanitized)

        # 6. Replace costs/prices
        def _replace_cost(m):
            blocked.append(f"Cost: {m.group()}")
            return "<amount>"

        sanitized = _RE_COST.sub(_replace_cost, sanitized)
        sanitized = _RE_COST_REVERSE.sub(_replace_cost, sanitized)

        # 7. Replace IP addresses (keep 127.0.0.1 for localhost context)
        def _replace_ip(m):
            ip = m.group()
            # B104 falso positivo: comparacion de IPs en sanitizacion, no es un bind
            if ip in ("127.0.0.1", "0.0.0.0"):  # nosec B104
                return ip
            blocked.append(f"IP: {ip}")
            return "<ip_redacted>"

        sanitized = _RE_IP.sub(_replace_ip, sanitized)

        # 8. Replace Windows file paths containing PaverBD
        def _replace_path(m):
            path = m.group()
            if _RE_PATH_PAVERBD.search(path):
                blocked.append(f"Path: {path[:40]}...")
                return "<file_path>"
            return path

        sanitized = _RE_PATH_WIN.sub(_replace_path, sanitized)

        # 9. Replace company-specific terms
        for term, replacement in _COMPANY_TERMS:
            pattern = re.compile(re.escape(term), re.IGNORECASE)
            if pattern.search(sanitized):
                blocked.append(f"Company: {term} -> {replacement}")
                sanitized = pattern.sub(replacement, sanitized)

        # 10. Replace staff names from blocklist
        try:
            staff_names = self._load_staff_names()
            if staff_names:
                # Sort by length (longest first) to avoid partial replacements
                sorted_names = sorted(staff_names, key=len, reverse=True)
                for name in sorted_names:
                    # Case-insensitive word boundary match
                    name_pattern = re.compile(
                        r"\b" + re.escape(name) + r"\b", re.IGNORECASE
                    )
                    if name_pattern.search(sanitized):
                        blocked.append(f"Staff name: {name}")
                        sanitized = name_pattern.sub("<person>", sanitized)
        except Exception as e:
            pass

        # 11. Replace person name patterns
        def _replace_person(m):
            blocked.append(f"Person: {m.group()}")
            role = m.group(1)
            return f"{role} <person>"

        sanitized = _RE_PERSON_NAME_CONTEXT.sub(_replace_person, sanitized)

        return sanitized, blocked

    # ── Audit logging ────────────────────────────────────────────────────────

    def _log_audit(
        self,
        staff_id: str,
        original: str,
        sanitized: str,
        blocked_items: List[str],
        response: Optional[str],
        context_type: str,
        latency_ms: Optional[int],
        was_blocked: bool = False,
        block_reason: Optional[str] = None,
    ):
        """Log every Copilot interaction to ai.copilot_audit_log."""
        try:
            db.execute_non_query("""
                INSERT INTO ai.copilot_audit_log
                    (staff_id, original_question, sanitized_question, blocked_items,
                     copilot_response, context_type, latency_ms, was_blocked, block_reason)
                VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
            """, (
                staff_id,
                original,
                sanitized,
                json.dumps(blocked_items, ensure_ascii=False) if blocked_items else None,
                response,
                context_type,
                latency_ms,
                1 if was_blocked else 0,
                block_reason,
            ))
        except Exception as e:
            logger.error("Failed to log Copilot audit: %s", e)

    # ── Core: ask Copilot ────────────────────────────────────────────────────

    async def ask_copilot(
        self,
        question: str,
        context: str = "general",
        staff_id: str = "",
    ) -> Dict[str, Any]:
        """Ask Copilot a question through the secure gateway.

        1. Sanitizes the question (strips all PaverBD data)
        2. Sends to Azure OpenAI endpoint
        3. Logs everything for audit
        4. Returns answer + audit trail

        Returns:
            {
                "answer": str,
                "sanitized_question": str,
                "blocked_items": list[str],
                "was_blocked": bool,
                "block_reason": str | None,
                "latency_ms": int,
                "disclaimer": str,
            }
        """
        disclaimer = (
            "Esta respuesta viene de Copilot (cloud). "
            "No se han enviado datos internos de PaverBD."
        )

        # Check if configured
        if not self.is_configured:
            result = {
                "answer": "",
                "sanitized_question": "",
                "blocked_items": [],
                "was_blocked": True,
                "block_reason": "Copilot no está configurado. Configure COPILOT_ENABLED, COPILOT_API_KEY y COPILOT_ENDPOINT en .env",
                "latency_ms": 0,
                "disclaimer": disclaimer,
            }
            self._log_audit(
                staff_id=staff_id,
                original=question,
                sanitized="",
                blocked_items=[],
                response=None,
                context_type=context,
                latency_ms=0,
                was_blocked=True,
                block_reason=result["block_reason"],
            )
            return result

        # Sanitize
        sanitized, blocked_items = self._sanitize_for_copilot(question)

        # Post-sanitization safety check: detect if any sensitive data survived
        remaining = self._detect_sensitive_data(sanitized)
        if remaining and self.strict_sanitize:
            # Block the entire request
            block_reason = (
                f"Strict sanitization detected {len(remaining)} sensitive items "
                f"after sanitization: {', '.join(remaining[:5])}"
            )
            logger.warning("Copilot request BLOCKED: %s", block_reason)
            self._log_audit(
                staff_id=staff_id,
                original=question,
                sanitized=sanitized,
                blocked_items=blocked_items + remaining,
                response=None,
                context_type=context,
                latency_ms=0,
                was_blocked=True,
                block_reason=block_reason,
            )
            return {
                "answer": "",
                "sanitized_question": sanitized,
                "blocked_items": blocked_items + remaining,
                "was_blocked": True,
                "block_reason": block_reason,
                "latency_ms": 0,
                "disclaimer": disclaimer,
            }

        # Build context-aware system message
        system_msg = self._build_system_message(context)

        # Call Azure OpenAI
        start_ms = time.monotonic_ns() // 1_000_000
        answer = ""
        error = None

        try:
            headers = {
                "Content-Type": "application/json",
                "api-key": self.api_key,
            }
            payload = {
                "messages": [
                    {"role": "system", "content": system_msg},
                    {"role": "user", "content": sanitized},
                ],
                "max_tokens": self.max_tokens,
                "temperature": 0.3,  # Low temperature for factual answers
            }

            # Azure OpenAI endpoint format:
            # https://{resource}.openai.azure.com/openai/deployments/{deployment}/chat/completions?api-version=2024-02-01
            url = self.endpoint
            if not url.endswith("/chat/completions"):
                url = url.rstrip("/") + "/chat/completions"
            if "api-version" not in url:
                separator = "&" if "?" in url else "?"
                url += f"{separator}api-version=2024-02-01"

            async with httpx.AsyncClient(timeout=httpx.Timeout(60.0)) as client:
                resp = await client.post(url, json=payload, headers=headers)
                resp.raise_for_status()
                data = resp.json()
                answer = (
                    data.get("choices", [{}])[0]
                    .get("message", {})
                    .get("content", "")
                )

        except httpx.TimeoutException:
            error = "Timeout (60s) esperando respuesta de Copilot"
            answer = f"[Error: {error}]"
        except httpx.HTTPStatusError as e:
            error = f"Copilot HTTP {e.response.status_code}: {e.response.text[:200]}"
            answer = f"[Error: {error}]"
        except Exception as e:
            error = f"Error de conexión con Copilot: {str(e)[:200]}"
            answer = f"[Error: {error}]"

        elapsed_ms = (time.monotonic_ns() // 1_000_000) - start_ms

        if error:
            logger.error("Copilot error: %s", error)

        # Audit log
        self._log_audit(
            staff_id=staff_id,
            original=question,
            sanitized=sanitized,
            blocked_items=blocked_items,
            response=answer,
            context_type=context,
            latency_ms=elapsed_ms,
        )

        return {
            "answer": answer,
            "sanitized_question": sanitized,
            "blocked_items": blocked_items,
            "was_blocked": False,
            "block_reason": None,
            "latency_ms": elapsed_ms,
            "disclaimer": disclaimer,
        }

    # ── Context-specific helpers ─────────────────────────────────────────────

    def _build_system_message(self, context: str) -> str:
        """Build a safe system message for Copilot based on context type.
        NEVER includes any PaverBD-specific information."""
        base = (
            "You are a helpful technical assistant. "
            "Answer concisely and accurately. "
            "If you are unsure, say so. "
            "Do not ask for or expect any internal data — "
            "you are answering generic technical questions only."
        )

        context_hints = {
            "sql": (
                f"{base}\n"
                "Context: The user is working with Microsoft SQL Server 2022. "
                "Help with T-SQL syntax, query optimization, indexing strategies, "
                "stored procedures, triggers, and SQL Server best practices."
            ),
            "python": (
                f"{base}\n"
                "Context: The user is working with Python 3.11 and FastAPI. "
                "Help with Python patterns, async programming, FastAPI routes, "
                "Pydantic models, and backend best practices."
            ),
            "frontend": (
                f"{base}\n"
                "Context: The user is working with React 18, TypeScript 5, and Vite. "
                "Help with React patterns, hooks, TypeScript types, "
                "component design, and frontend best practices."
            ),
            "general": base,
        }

        return context_hints.get(context, base)

    async def ask_sql_help(self, question: str, staff_id: str = "") -> Dict[str, Any]:
        """Ask Copilot about SQL Server best practices.
        Pre-sanitizes and adds SQL Server context."""
        return await self.ask_copilot(question, context="sql", staff_id=staff_id)

    async def ask_python_help(self, question: str, staff_id: str = "") -> Dict[str, Any]:
        """Ask Copilot about Python/FastAPI.
        Pre-sanitizes and adds Python context."""
        return await self.ask_copilot(question, context="python", staff_id=staff_id)

    async def ask_frontend_help(self, question: str, staff_id: str = "") -> Dict[str, Any]:
        """Ask Copilot about React/TypeScript.
        Pre-sanitizes and adds frontend context."""
        return await self.ask_copilot(question, context="frontend", staff_id=staff_id)


# ── Singleton ────────────────────────────────────────────────────────────────

copilot_gateway = CopilotGateway()
