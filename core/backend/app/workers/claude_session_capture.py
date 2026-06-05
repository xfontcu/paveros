"""
═══════════════════════════════════════════════════════════════════════
 CLAUDE SESSION CAPTURE — Persiste conversaciones Claude Code en BD
 PaverOS V512 (2026-05-27)
═══════════════════════════════════════════════════════════════════════

 Problema que resuelve:
   Director 2026-05-27: "todas las conversaciones y acciones dentro de la BD
   se quedan registradas para que las IAs locales ya estén aprendidas en el
   futuro" (doctrina bootstrap teacher-student).

   Claude Code persiste cada turn en JSONL nativo en
   C:/Users/<user>/.claude/projects/<proyecto>/<session_uuid>.jsonl
   pero esos archivos no se cruzan con la BD para training futuro.

 Solución estructural (cero parches):
   Worker asyncio polling de los .jsonl files:
     1. Scan directory CLAUDE_PROJECTS_DIR cada CAPTURE_INTERVAL_S.
     2. Por cada .jsonl: leer offset desde ai.session_capture_state.
     3. Si file_size > last_offset → parsear líneas nuevas.
     4. Por cada línea con type ∈ {user, assistant, tool_use, tool_result}:
        EXEC ai.sp_capture_session_message (idempotente vía external_message_id).
     5. UPDATE ai.session_capture_state offset + counters.

 Idempotencia:
   external_message_id (UUID del messageId del JSONL) tiene UNIQUE INDEX.
   Re-procesar el mismo .jsonl no duplica rows.

 Configurable env:
   CLAUDE_CAPTURE_ENABLED=true
   CLAUDE_PROJECTS_DIR=C:/Users/xfontcuberta/.claude/projects
   CLAUDE_CAPTURE_INTERVAL_S=30
═══════════════════════════════════════════════════════════════════════
"""

from __future__ import annotations

import asyncio
import json
import logging
import os
import time
from pathlib import Path
from typing import Any, Optional
from uuid import UUID

from app.database import db

logger = logging.getLogger("app.workers.claude_session_capture")


def _env_bool(key: str, default: bool) -> bool:
    val = os.environ.get(key, "").strip().lower()
    if val in ("true", "1", "yes"):
        return True
    if val in ("false", "0", "no"):
        return False
    return default


def _env_int(key: str, default: int) -> int:
    try:
        return int(os.environ.get(key, str(default)))
    except (ValueError, TypeError):
        return default


CLAUDE_CAPTURE_ENABLED: bool = _env_bool("CLAUDE_CAPTURE_ENABLED", True)
CLAUDE_PROJECTS_DIR: Path = Path(os.environ.get(
    "CLAUDE_PROJECTS_DIR",
    r"C:/Users/xfontcuberta/.claude/projects/C--Users-xfontcuberta"
))
CLAUDE_CAPTURE_INTERVAL_S: int = _env_int("CLAUDE_CAPTURE_INTERVAL_S", 30)

_MIN_BACKOFF_S: float = 30.0
_MAX_BACKOFF_S: float = 300.0


def _is_uuid(s: str) -> bool:
    try:
        UUID(s)
        return True
    except (ValueError, TypeError):
        return False


def _extract_text_from_content(content: Any) -> str:
    """JSONL message.content puede ser string o lista de blocks (text/tool_use)."""
    if isinstance(content, str):
        return content
    if isinstance(content, list):
        parts: list[str] = []
        for block in content:
            if isinstance(block, dict):
                btype = block.get("type")
                if btype == "text":
                    parts.append(block.get("text", ""))
                elif btype == "tool_use":
                    name = block.get("name", "?")
                    inp = block.get("input", {})
                    parts.append(f"[tool_use: {name}({json.dumps(inp, ensure_ascii=False)[:300]})]")
                elif btype == "tool_result":
                    parts.append(f"[tool_result: {str(block.get('content', ''))[:300]}]")
        return "\n".join(parts)
    return ""


def _scan_jsonl_files() -> list[Path]:
    if not CLAUDE_PROJECTS_DIR.is_dir():
        return []
    return sorted(CLAUDE_PROJECTS_DIR.glob("*.jsonl"))


def _get_last_offset(file_path: str) -> int:
    try:
        rows = db.execute_query(
            "SELECT last_offset_bytes FROM ai.session_capture_state WHERE file_path = ?",
            [file_path]
        )
        if rows:
            return int(rows[0]["last_offset_bytes"] or 0)
    except Exception as e:
        logger.warning("get_last_offset error %s: %s", file_path, e)
    return 0


def _capture_message_via_sp(
    session_id: str, message_id: str, role: str, content: str,
    model_used: Optional[str] = None,
    tokens_prompt: Optional[int] = None,
    tokens_response: Optional[int] = None,
) -> bool:
    try:
        # Truncar content si excede límite razonable (NVARCHAR(MAX) supports, pero limit memoria)
        if len(content) > 100_000:
            content = content[:100_000] + "\n[...TRUNCATED]"

        db.execute_non_query(
            """
            DECLARE @inserted_id UNIQUEIDENTIFIER;
            EXEC ai.sp_capture_session_message
                @external_session_id=?, @external_message_id=?,
                @role=?, @content=?, @model_used=?,
                @tokens_prompt=?, @tokens_response=?,
                @inserted_message_id=@inserted_id OUTPUT;
            """,
            [session_id, message_id, role, content, model_used,
             tokens_prompt, tokens_response]
        )
        return True
    except Exception as e:
        logger.warning("sp_capture_session_message fallo (msg %s): %s", message_id[:8], str(e)[:200])
        return False


def _update_state(file_path: str, session_id: str, file_size: int,
                  offset: int, lines_added: int, messages_added: int) -> None:
    try:
        db.execute_non_query(
            "EXEC ai.sp_update_capture_state @file_path=?, @external_session_id=?, "
            "@file_size_bytes=?, @last_offset_bytes=?, @lines_processed=?, @messages_inserted=?",
            [file_path, session_id, file_size, offset, lines_added, messages_added]
        )
    except Exception as e:
        logger.error("update_state fallo %s: %s", file_path, str(e)[:200])


def _process_jsonl_file(file_path: Path) -> tuple[int, int]:
    """Procesa un .jsonl desde su último offset.

    Retorna (lines_processed, messages_inserted).
    """
    abs_path = str(file_path.resolve())
    file_size = file_path.stat().st_size
    last_offset = _get_last_offset(abs_path)

    if file_size <= last_offset:
        return (0, 0)

    # Session UUID = filename stem (Claude Code convention)
    session_id_str = file_path.stem
    if not _is_uuid(session_id_str):
        logger.debug("skip non-UUID jsonl: %s", file_path.name)
        return (0, 0)

    lines_processed = 0
    messages_inserted = 0

    new_offset = last_offset
    with file_path.open("rb") as fh:
        fh.seek(last_offset)
        while True:
            line_bytes = fh.readline()
            if not line_bytes:
                break
            new_offset = fh.tell()  # actualizar dentro del with (fix V512c)
            try:
                obj = json.loads(line_bytes.decode("utf-8", errors="replace"))
            except json.JSONDecodeError:
                lines_processed += 1
                continue

            lines_processed += 1

            obj_type = obj.get("type")
            if obj_type not in ("user", "assistant"):
                continue

            msg_uuid = obj.get("uuid") or obj.get("messageId") or obj.get("promptId")
            if not msg_uuid or not _is_uuid(str(msg_uuid)):
                continue

            msg = obj.get("message", {})
            role = msg.get("role") or obj_type
            content = _extract_text_from_content(msg.get("content", ""))
            if not content.strip():
                continue

            usage = msg.get("usage") or {}
            tokens_in = usage.get("input_tokens")
            tokens_out = usage.get("output_tokens")
            model_used = msg.get("model") or obj.get("model")

            if _capture_message_via_sp(
                session_id_str, str(msg_uuid), role[:15], content,
                model_used=model_used, tokens_prompt=tokens_in, tokens_response=tokens_out,
            ):
                messages_inserted += 1

    _update_state(abs_path, session_id_str, file_size, new_offset, lines_processed, messages_inserted)
    if messages_inserted > 0:
        logger.info("capture %s: +%d msgs (+%d lines), offset %d->%d",
                    file_path.name, messages_inserted, lines_processed, last_offset, new_offset)
    return (lines_processed, messages_inserted)


async def claude_session_capture_loop() -> None:
    """Loop asyncio infinito que persiste JSONL Claude Code a ai.messages.

    Procesa TODOS los .jsonl en CLAUDE_PROJECTS_DIR cada ciclo. ETL histórico
    automático en first run (offset=0 para files nuevos).
    """
    if not CLAUDE_CAPTURE_ENABLED:
        logger.info("Claude session capture DESACTIVADO (CLAUDE_CAPTURE_ENABLED=false).")
        return

    if not CLAUDE_PROJECTS_DIR.is_dir():
        logger.warning("CLAUDE_PROJECTS_DIR no existe: %s — worker idle", CLAUDE_PROJECTS_DIR)
        return

    logger.info(
        "Claude session capture iniciado — dir=%s interval=%ds",
        CLAUDE_PROJECTS_DIR, CLAUDE_CAPTURE_INTERVAL_S,
    )

    consecutive_errors: int = 0
    backoff: float = _MIN_BACKOFF_S
    cycle: int = 0

    try:
        while True:
            cycle += 1
            try:
                files = await asyncio.to_thread(_scan_jsonl_files)
                t0 = time.monotonic()
                total_lines = 0
                total_msgs = 0
                for f in files:
                    lines, msgs = await asyncio.to_thread(_process_jsonl_file, f)
                    total_lines += lines
                    total_msgs += msgs

                if total_msgs > 0:
                    logger.info(
                        "Claude capture [ciclo #%d]: %d files, +%d msgs (+%d lines) en %.1fs",
                        cycle, len(files), total_msgs, total_lines, time.monotonic() - t0,
                    )

                consecutive_errors = 0
                backoff = _MIN_BACKOFF_S
                await asyncio.sleep(CLAUDE_CAPTURE_INTERVAL_S)

            except asyncio.CancelledError:
                raise
            except Exception as exc:
                consecutive_errors += 1
                logger.exception("capture loop error ciclo #%d (%d consec): %s",
                                 cycle, consecutive_errors, exc)
                await asyncio.sleep(backoff)
                backoff = min(backoff * 2.0, _MAX_BACKOFF_S)

    except asyncio.CancelledError:
        logger.info("Claude session capture: shutdown limpio.")
        raise
