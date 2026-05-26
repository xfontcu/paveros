"""
Claude → 32B Real-Time Knowledge Sync

Observa el archivo de conversacion de Claude Code en tiempo real
y alimenta a la IA 32B con cada accion importante.

Uso: python claude_realtime_sync.py
(Ejecutar en background mientras Claude Code esta activo)
"""
import os
import sys
import time
import json
import subprocess
import re
import hashlib
from datetime import datetime
from pathlib import Path

# Config
CLAUDE_PROJECTS_DIR = Path(r"C:\Users\xfontcuberta\.claude\projects\F--")
SQLCMD = "sqlcmd"
SERVER = "PAVER-TEC-6"
DB = "PaverBD"
POLL_INTERVAL = 5  # seconds
SEEN_HASHES = set()

def sql_exec(query: str):
    """Execute SQL via sqlcmd."""
    try:
        subprocess.run(
            [SQLCMD, "-S", SERVER, "-d", DB, "-I", "-W", "-h", "-1", "-Q", query],
            capture_output=True, text=True, timeout=15
        )
    except Exception:
        pass


def log_to_32b(event: str, category: str = "claude_realtime"):
    """Send a real-time event to the 32B's knowledge."""
    safe = event.replace("'", "''")[:500]
    ts = datetime.now().strftime("%Y-%m-%d %H:%M:%S")

    sql = f"""
    SET QUOTED_IDENTIFIER ON;
    DECLARE @admin_id UNIQUEIDENTIFIER = (SELECT TOP 1 id FROM box00_adn.staff WHERE email = 'admin@paver.com');

    -- Add as few-shot example for permanent learning
    INSERT INTO ai.few_shot_examples (category, user_input, ideal_response, context_tags, quality_score)
    VALUES (
        '{category}',
        'Que cambios se hicieron el {datetime.now().strftime("%Y-%m-%d")}?',
        N'[{ts}] {safe}',
        'claude,realtime,{datetime.now().strftime("%Y%m%d")},{category}',
        0.90
    );

    -- Update rolling real-time log in user_memory
    IF EXISTS (SELECT 1 FROM ai.user_memory WHERE staff_id = @admin_id AND context_key = 'claude_realtime_log')
        UPDATE ai.user_memory
        SET context_value = LEFT(N'[{ts}] {safe}' + CHAR(10) + context_value, 8000),
            usage_count = usage_count + 1,
            last_used_at = SYSUTCDATETIME()
        WHERE staff_id = @admin_id AND context_key = 'claude_realtime_log';
    ELSE
        INSERT INTO ai.user_memory (staff_id, memory_type, context_key, context_value)
        VALUES (@admin_id, 'session_log', 'claude_realtime_log', N'[{ts}] {safe}');
    """
    sql_exec(sql)
    print(f"  [{ts}] {event[:100]}")


def extract_actions_from_jsonl(filepath: Path, last_pos: int) -> tuple[list[str], int]:
    """Read new entries from Claude conversation .jsonl and extract key actions."""
    actions = []
    current_pos = last_pos

    try:
        with open(filepath, 'r', encoding='utf-8', errors='ignore') as f:
            f.seek(last_pos)
            for line in f:
                current_pos = f.tell()
                line = line.strip()
                if not line:
                    continue

                try:
                    entry = json.loads(line)
                except json.JSONDecodeError:
                    continue

                # Extract significant actions
                action = extract_action(entry)
                if action:
                    h = hashlib.md5(action.encode()).hexdigest()
                    if h not in SEEN_HASHES:
                        SEEN_HASHES.add(h)
                        actions.append(action)
    except (FileNotFoundError, PermissionError):
        pass

    return actions, current_pos


def extract_action(entry: dict) -> str | None:
    """Extract a meaningful action from a Claude conversation entry."""

    # Tool use entries (most valuable)
    if entry.get("type") == "assistant" and entry.get("message"):
        msg = entry["message"]
        content = msg.get("content", [])
        if isinstance(content, list):
            for block in content:
                if isinstance(block, dict) and block.get("type") == "tool_use":
                    tool = block.get("name", "")
                    inp = block.get("input", {})

                    # File writes
                    if tool == "Write":
                        path = inp.get("file_path", "")
                        fname = os.path.basename(path)
                        return f"Archivo creado: {fname} en {os.path.dirname(path)}"

                    # File edits
                    if tool == "Edit":
                        path = inp.get("file_path", "")
                        fname = os.path.basename(path)
                        old = (inp.get("old_string", ""))[:80]
                        return f"Archivo editado: {fname} - cambio: {old}..."

                    # Bash commands (SQL, migrations, etc.)
                    if tool == "Bash":
                        cmd = inp.get("command", "")[:200]
                        desc = inp.get("description", "")
                        if "sqlcmd" in cmd or "migration" in cmd.lower():
                            return f"SQL ejecutado: {desc or cmd[:100]}"
                        if "pip install" in cmd:
                            return f"Paquete instalado: {cmd}"
                        if "ollama" in cmd:
                            return f"Ollama: {desc or cmd[:100]}"
                        if desc:
                            return f"Comando: {desc}"

                    # Agent launches
                    if tool == "Agent":
                        desc = inp.get("description", "")
                        prompt_start = (inp.get("prompt", ""))[:150]
                        return f"Agente lanzado: {desc} - {prompt_start}"

    # User messages (to understand context)
    if entry.get("type") == "human" and entry.get("message"):
        msg = entry["message"]
        content = msg.get("content", "")
        if isinstance(content, str) and len(content) > 10:
            # Only capture substantial user messages
            text = content[:200].strip()
            if not text.startswith("<") and not text.startswith("{"):  # Skip system/json
                return f"Usuario pidio: {text}"
        elif isinstance(content, list):
            for block in content:
                if isinstance(block, dict) and block.get("type") == "text":
                    text = block.get("text", "")[:200].strip()
                    if text and not text.startswith("<"):
                        return f"Usuario pidio: {text}"

    return None


def find_latest_conversation() -> Path | None:
    """Find the most recent .jsonl conversation file."""
    jsonl_files = list(CLAUDE_PROJECTS_DIR.glob("*.jsonl"))
    if not jsonl_files:
        return None
    return max(jsonl_files, key=lambda f: f.stat().st_mtime)


def main():
    print("=" * 60)
    print("  Claude → 32B Real-Time Knowledge Sync")
    print(f"  Watching: {CLAUDE_PROJECTS_DIR}")
    print(f"  Polling every {POLL_INTERVAL}s")
    print("  Ctrl+C to stop")
    print("=" * 60)

    conv_file = find_latest_conversation()
    if not conv_file:
        print("  [WARN] No conversation file found. Waiting...")
    else:
        print(f"  [OK] Watching: {conv_file.name}")

    last_pos = conv_file.stat().st_size if conv_file else 0
    last_file = conv_file
    events_synced = 0

    try:
        while True:
            # Check for new/changed conversation file
            current_file = find_latest_conversation()
            if current_file != last_file:
                print(f"  [NEW] Conversation: {current_file.name if current_file else 'none'}")
                last_file = current_file
                last_pos = 0

            if current_file:
                actions, new_pos = extract_actions_from_jsonl(current_file, last_pos)
                if actions:
                    for action in actions:
                        log_to_32b(action)
                        events_synced += 1
                last_pos = new_pos

            time.sleep(POLL_INTERVAL)

    except KeyboardInterrupt:
        print(f"\n  [DONE] {events_synced} events synced to 32B")


if __name__ == "__main__":
    main()
