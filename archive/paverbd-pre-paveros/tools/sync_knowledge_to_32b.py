"""
Sincroniza conocimiento de sesiones Claude → IA local 32B en tiempo real.

Uso:
  python sync_knowledge_to_32b.py --entry "Migracion 094: Copilot audit log creada"
  python sync_knowledge_to_32b.py --file session_notes.md
  python sync_knowledge_to_32b.py --scan-memory  (escanea todos los .md de memory/)

Se puede llamar desde Claude Code durante la conversacion para que
la 32B tenga el conocimiento actualizado en tiempo real.
"""
import argparse
import subprocess
import os
import sys
import json
from datetime import datetime

SQLCMD = "sqlcmd"
SERVER = "PAVER-TEC-6"
DB = "PaverBD"
MEMORY_DIR = r"C:\Users\xfontcuberta\.claude\projects\F--\memory"
KNOWLEDGE_FILE = r"F:\PaverBD\production\backend\ai\knowledge_history.md"
MODEL_ID_QUERY = "SELECT id FROM ai.models WHERE model_name = 'paverbd-it:32b'"


def sql_exec(query: str) -> str:
    """Execute SQL via sqlcmd and return output."""
    result = subprocess.run(
        [SQLCMD, "-S", SERVER, "-d", DB, "-I", "-W", "-h", "-1", "-Q", query],
        capture_output=True, text=True, timeout=30
    )
    return result.stdout.strip()


def add_knowledge_entry(entry: str, category: str = "session_update"):
    """Add a single knowledge entry to the 32B's few-shot examples."""
    # Escape single quotes for SQL
    safe_entry = entry.replace("'", "''")
    timestamp = datetime.now().strftime("%Y-%m-%d %H:%M")

    sql = f"""
    SET QUOTED_IDENTIFIER ON;
    INSERT INTO ai.few_shot_examples (category, user_input, ideal_response, context_tags, quality_score)
    VALUES (
        '{category}',
        'Que se hizo en la sesion de {timestamp}?',
        '{safe_entry}',
        'session,claude,update,{datetime.now().strftime("%Y%m%d")}',
        1.00
    );
    """
    sql_exec(sql)
    print(f"  [OK] Entry added: {entry[:80]}...")


def update_knowledge_prompt():
    """Recompile the full knowledge_history prompt from all memory files."""
    if not os.path.isdir(MEMORY_DIR):
        print(f"  [WARN] Memory dir not found: {MEMORY_DIR}")
        return

    entries = []
    entries.append(f"# CONOCIMIENTO PAVERBD - Actualizado {datetime.now().strftime('%Y-%m-%d %H:%M')}")
    entries.append("")

    # Read all session files
    for f in sorted(os.listdir(MEMORY_DIR)):
        if f.endswith('.md') and f != 'MEMORY.md':
            path = os.path.join(MEMORY_DIR, f)
            with open(path, 'r', encoding='utf-8', errors='ignore') as fh:
                content = fh.read()
                # Extract first 500 chars as summary
                summary = content[:500].replace('\n', ' ').strip()
                entries.append(f"## {os.path.splitext(f)[0]}")
                entries.append(summary)
                entries.append("")

    full_text = '\n'.join(entries)

    # Save to file
    with open(KNOWLEDGE_FILE, 'w', encoding='utf-8') as fh:
        fh.write(full_text)
    print(f"  [OK] Knowledge file updated: {len(full_text)} bytes")

    # Update in DB (truncate to fit in system prompt)
    db_text = full_text[:8000].replace("'", "''")
    model_id = sql_exec(MODEL_ID_QUERY)
    if model_id:
        sql = f"""
        SET QUOTED_IDENTIFIER ON;
        IF EXISTS (SELECT 1 FROM ai.system_prompts WHERE model_id = '{model_id}' AND prompt_name = 'knowledge_history')
            UPDATE ai.system_prompts
            SET prompt_text = N'{db_text}',
                version = version + 1,
                updated_at = SYSUTCDATETIME()
            WHERE model_id = '{model_id}' AND prompt_name = 'knowledge_history';
        ELSE
            INSERT INTO ai.system_prompts (model_id, prompt_name, prompt_text)
            VALUES ('{model_id}', 'knowledge_history', N'{db_text}');
        SELECT 'UPDATED v' + CAST(version AS VARCHAR) FROM ai.system_prompts
        WHERE model_id = '{model_id}' AND prompt_name = 'knowledge_history';
        """
        result = sql_exec(sql)
        print(f"  [OK] DB prompt updated: {result}")


def add_realtime_event(event_text: str):
    """Add a real-time event that the 32B can see immediately in user_memory."""
    safe = event_text.replace("'", "''")
    timestamp = datetime.now().strftime("%Y-%m-%d %H:%M:%S")

    # Use a special staff_id for "system" events (Claude sessions)
    sql = f"""
    SET QUOTED_IDENTIFIER ON;
    DECLARE @admin_id UNIQUEIDENTIFIER = (SELECT TOP 1 id FROM box00_adn.staff WHERE email = 'admin@paver.com');

    -- Upsert into user_memory as a rolling log
    IF EXISTS (SELECT 1 FROM ai.user_memory WHERE staff_id = @admin_id AND context_key = 'claude_realtime_log')
        UPDATE ai.user_memory
        SET context_value = LEFT(N'[{timestamp}] {safe}' + CHAR(10) + context_value, 4000),
            usage_count = usage_count + 1,
            last_used_at = SYSUTCDATETIME()
        WHERE staff_id = @admin_id AND context_key = 'claude_realtime_log';
    ELSE
        INSERT INTO ai.user_memory (staff_id, memory_type, context_key, context_value)
        VALUES (@admin_id, 'session_log', 'claude_realtime_log', N'[{timestamp}] {safe}');

    PRINT 'Realtime event logged';
    """
    sql_exec(sql)
    print(f"  [RT] {timestamp}: {event_text[:80]}")


def main():
    parser = argparse.ArgumentParser(description="Sync Claude knowledge to 32B AI")
    parser.add_argument('--entry', type=str, help='Single knowledge entry to add')
    parser.add_argument('--file', type=str, help='File with knowledge entries (one per line)')
    parser.add_argument('--scan-memory', action='store_true', help='Recompile from all memory files')
    parser.add_argument('--realtime', type=str, help='Add real-time event (visible immediately)')
    args = parser.parse_args()

    if args.entry:
        add_knowledge_entry(args.entry)
    elif args.file:
        with open(args.file, 'r', encoding='utf-8') as f:
            for line in f:
                line = line.strip()
                if line:
                    add_knowledge_entry(line)
    elif args.scan_memory:
        update_knowledge_prompt()
    elif args.realtime:
        add_realtime_event(args.realtime)
    else:
        parser.print_help()


if __name__ == '__main__':
    main()
