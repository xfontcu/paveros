#!/usr/bin/env python3
"""
PaverBD Migration Orchestrator
===============================
Scans, tracks, and executes SQL migrations for PaverBD.

Usage:
    python migrate.py status           Show all migrations and their status
    python migrate.py run              Execute all pending migrations in order
    python migrate.py run 092          Execute a specific migration by number
    python migrate.py verify           Run DBCC CHECKDB and report
    python migrate.py rollback         Show rollback policy (not supported)

Server: PAVER-TEC-6, Database: PaverBD, Windows Auth.
"""

import argparse
import glob
import hashlib
import logging
import os
import re
import subprocess
import sys
import time
from datetime import datetime
from pathlib import Path

# ── Paths ─────────────────────────────────────────────────────────────────
BASE_DIR = Path(r"F:\PaverBD\production")
MIGRATION_DIR = BASE_DIR / "database"
LOG_DIR = BASE_DIR / "logs"
LOG_FILE = LOG_DIR / "migrate.log"

# ── SQL Server ────────────────────────────────────────────────────────────
SQL_SERVER = "PAVER-TEC-6"
SQL_DATABASE = "PaverBD"

# ── ANSI Colors ───────────────────────────────────────────────────────────
class C:
    GREEN = "\033[92m"
    RED = "\033[91m"
    YELLOW = "\033[93m"
    CYAN = "\033[96m"
    BOLD = "\033[1m"
    DIM = "\033[2m"
    RESET = "\033[0m"


def setup_logging():
    """Configure file + console logging."""
    LOG_DIR.mkdir(parents=True, exist_ok=True)
    logging.basicConfig(
        level=logging.INFO,
        format="%(asctime)s [%(levelname)s] %(message)s",
        handlers=[
            logging.FileHandler(LOG_FILE, encoding="utf-8"),
            logging.StreamHandler(sys.stdout),
        ],
    )


def run_sqlcmd(sql: str, timeout: int = 300) -> tuple[int, str]:
    """Execute SQL via sqlcmd and return (returncode, output)."""
    cmd = [
        "sqlcmd",
        "-S", SQL_SERVER,
        "-d", SQL_DATABASE,
        "-Q", sql,
        "-W",
        "-s", "|",
        "-b",  # abort on error
    ]
    try:
        result = subprocess.run(
            cmd,
            capture_output=True,
            text=True,
            timeout=timeout,
            encoding="utf-8",
            errors="replace",
        )
        output = result.stdout + result.stderr
        return result.returncode, output.strip()
    except subprocess.TimeoutExpired:
        return 1, "ERROR: sqlcmd timed out"
    except Exception as e:
        return 1, f"ERROR: {e}"


def run_sqlcmd_file(filepath: str, timeout: int = 600) -> tuple[int, str]:
    """Execute a SQL file via sqlcmd and return (returncode, output)."""
    cmd = [
        "sqlcmd",
        "-S", SQL_SERVER,
        "-d", SQL_DATABASE,
        "-i", filepath,
        "-b",
        "-W",
    ]
    try:
        result = subprocess.run(
            cmd,
            capture_output=True,
            text=True,
            timeout=timeout,
            encoding="utf-8",
            errors="replace",
        )
        output = result.stdout + result.stderr
        return result.returncode, output.strip()
    except subprocess.TimeoutExpired:
        return 1, "ERROR: sqlcmd timed out after {}s".format(timeout)
    except Exception as e:
        return 1, f"ERROR: {e}"


def ensure_migration_history_table():
    """Create dbo.migration_history if it does not exist."""
    sql = """
    IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES
                   WHERE TABLE_SCHEMA = 'dbo' AND TABLE_NAME = 'migration_history')
    BEGIN
        CREATE TABLE dbo.migration_history (
            id              INT IDENTITY(1,1) PRIMARY KEY,
            migration_file  VARCHAR(200)  NOT NULL,
            executed_at     DATETIME2     NOT NULL DEFAULT SYSUTCDATETIME(),
            execution_ms    INT           NULL,
            checksum        VARCHAR(64)   NOT NULL,
            status          VARCHAR(20)   NOT NULL DEFAULT 'executed'
        );
        PRINT 'Created dbo.migration_history table.';
    END
    ELSE
        PRINT 'dbo.migration_history already exists.';
    """
    rc, out = run_sqlcmd(f"SET NOCOUNT ON; {sql}")
    if rc != 0:
        print(f"{C.RED}ERROR creating migration_history: {out}{C.RESET}")
        sys.exit(1)
    logging.info(out)


def get_executed_migrations() -> dict[str, dict]:
    """Return dict of {filename: {status, checksum, executed_at, execution_ms}}."""
    sql = """
    SET NOCOUNT ON;
    SELECT migration_file, status, checksum, executed_at, execution_ms
    FROM dbo.migration_history
    ORDER BY id;
    """
    rc, out = run_sqlcmd(sql)
    if rc != 0:
        return {}

    result = {}
    for line in out.splitlines():
        line = line.strip()
        if not line or line.startswith("-") or line.startswith("migration_file"):
            continue
        parts = [p.strip() for p in line.split("|")]
        if len(parts) >= 5:
            result[parts[0]] = {
                "status": parts[1],
                "checksum": parts[2],
                "executed_at": parts[3],
                "execution_ms": parts[4],
            }
    return result


def discover_migrations() -> list[tuple[str, str]]:
    """Find all migration SQL files, return sorted list of (number, filepath)."""
    pattern = str(MIGRATION_DIR / "*_migration_*.sql")
    files = glob.glob(pattern)

    migrations = []
    for f in files:
        basename = os.path.basename(f)
        # Extract leading number: 001, 01, 1, 036, etc.
        match = re.match(r"^(\d+)_migration_", basename)
        if match:
            num = match.group(1)
            migrations.append((num.zfill(3), f, basename))

    # Sort by zero-padded number
    migrations.sort(key=lambda x: x[0])
    return [(num, path, name) for num, path, name in migrations]


def file_checksum(filepath: str) -> str:
    """Compute SHA-256 of a file."""
    sha = hashlib.sha256()
    with open(filepath, "rb") as f:
        for chunk in iter(lambda: f.read(8192), b""):
            sha.update(chunk)
    return sha.hexdigest()


# ── Commands ──────────────────────────────────────────────────────────────

def cmd_status():
    """Show all migrations and their status."""
    ensure_migration_history_table()
    executed = get_executed_migrations()
    migrations = discover_migrations()

    if not migrations:
        print(f"{C.YELLOW}No migration files found in {MIGRATION_DIR}{C.RESET}")
        return

    print(f"\n{C.BOLD}PaverBD Migration Status{C.RESET}")
    print(f"{C.DIM}{'-' * 90}{C.RESET}")
    print(f"  {'#':<5} {'File':<55} {'Status':<12} {'Time (ms)':<10}")
    print(f"{C.DIM}{'-' * 90}{C.RESET}")

    pending_count = 0
    executed_count = 0
    failed_count = 0

    for num, filepath, basename in migrations:
        if basename in executed:
            info = executed[basename]
            status = info["status"]
            ms = info.get("execution_ms", "")
            if status == "executed":
                color = C.GREEN
                icon = "OK"
                executed_count += 1
            elif status == "failed":
                color = C.RED
                icon = "FAIL"
                failed_count += 1
            else:
                color = C.YELLOW
                icon = status.upper()
                pending_count += 1
            print(f"  {color}{num:<5} {basename:<55} {icon:<12} {ms:<10}{C.RESET}")
        else:
            pending_count += 1
            print(f"  {C.YELLOW}{num:<5} {basename:<55} {'PENDING':<12} {'-':<10}{C.RESET}")

    print(f"{C.DIM}{'-' * 90}{C.RESET}")
    print(f"  Total: {len(migrations)} | "
          f"{C.GREEN}Executed: {executed_count}{C.RESET} | "
          f"{C.YELLOW}Pending: {pending_count}{C.RESET} | "
          f"{C.RED}Failed: {failed_count}{C.RESET}")
    print()


def cmd_run(target: str = None):
    """Execute pending migrations (or a specific one)."""
    ensure_migration_history_table()
    executed = get_executed_migrations()
    migrations = discover_migrations()

    if target:
        # Find specific migration
        target_padded = target.zfill(3)
        found = [(n, p, b) for n, p, b in migrations if n == target_padded]
        if not found:
            print(f"{C.RED}Migration {target} not found.{C.RESET}")
            return
        to_run = found
    else:
        # All pending
        to_run = [(n, p, b) for n, p, b in migrations if b not in executed]

    if not to_run:
        print(f"{C.GREEN}All migrations are up to date. Nothing to run.{C.RESET}")
        return

    print(f"\n{C.BOLD}Executing {len(to_run)} migration(s)...{C.RESET}\n")

    for num, filepath, basename in to_run:
        checksum = file_checksum(filepath)

        # Check if already executed (for specific runs)
        if basename in executed and executed[basename]["status"] == "executed":
            stored_checksum = executed[basename]["checksum"]
            if stored_checksum == checksum:
                print(f"  {C.DIM}[{num}] {basename} — already executed (checksum match), skipping.{C.RESET}")
                continue
            else:
                print(f"  {C.YELLOW}[{num}] {basename} — checksum changed! Re-executing...{C.RESET}")

        print(f"  {C.CYAN}[{num}] {basename} — executing...{C.RESET}", end=" ", flush=True)
        logging.info(f"Executing migration: {basename} (checksum: {checksum[:16]}...)")

        start = time.perf_counter()
        rc, output = run_sqlcmd_file(filepath, timeout=600)
        elapsed_ms = int((time.perf_counter() - start) * 1000)

        if rc == 0:
            status = "executed"
            print(f"{C.GREEN}OK ({elapsed_ms}ms){C.RESET}")
            logging.info(f"Migration {basename} completed in {elapsed_ms}ms")
        else:
            status = "failed"
            print(f"{C.RED}FAILED ({elapsed_ms}ms){C.RESET}")
            logging.error(f"Migration {basename} FAILED: {output[:500]}")
            # Print first few lines of error
            error_lines = output.strip().splitlines()[:5]
            for line in error_lines:
                print(f"    {C.RED}{line}{C.RESET}")

        # Record in migration_history
        record_sql = f"""
        SET NOCOUNT ON;
        INSERT INTO dbo.migration_history (migration_file, execution_ms, checksum, status)
        VALUES ('{basename}', {elapsed_ms}, '{checksum}', '{status}');
        """
        run_sqlcmd(record_sql)

        if status == "failed":
            print(f"\n  {C.RED}Stopping due to failure. Fix the migration and re-run.{C.RESET}")
            break

    print()


def cmd_verify():
    """Run DBCC CHECKDB and report results."""
    print(f"\n{C.BOLD}Running DBCC CHECKDB on {SQL_DATABASE}...{C.RESET}")
    print(f"{C.DIM}This may take a few minutes.{C.RESET}\n")

    sql = f"DBCC CHECKDB ('{SQL_DATABASE}') WITH NO_INFOMSGS, ALL_ERRORMSGS;"
    start = time.perf_counter()
    rc, output = run_sqlcmd(sql, timeout=600)
    elapsed = time.perf_counter() - start

    if rc == 0 and ("error" not in output.lower() or "0 errors" in output.lower()
                     or not output.strip()):
        print(f"  {C.GREEN}DBCC CHECKDB completed successfully ({elapsed:.1f}s){C.RESET}")
        if output.strip():
            print(f"  {C.DIM}{output[:200]}{C.RESET}")
        logging.info(f"DBCC CHECKDB OK ({elapsed:.1f}s)")
    else:
        print(f"  {C.RED}DBCC CHECKDB reported issues:{C.RESET}")
        for line in output.splitlines()[:20]:
            print(f"    {C.RED}{line}{C.RESET}")
        logging.error(f"DBCC CHECKDB issues: {output[:500]}")

    # Also show table/view/index counts
    count_sql = """
    SET NOCOUNT ON;
    SELECT
        (SELECT COUNT(*) FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_TYPE='BASE TABLE') AS tables_count,
        (SELECT COUNT(*) FROM INFORMATION_SCHEMA.VIEWS) AS views_count,
        (SELECT COUNT(*) FROM sys.indexes WHERE type > 0) AS indexes_count,
        (SELECT COUNT(*) FROM sys.triggers) AS triggers_count,
        (SELECT COUNT(*) FROM sys.procedures) AS procs_count;
    """
    rc2, out2 = run_sqlcmd(count_sql)
    if rc2 == 0:
        print(f"\n  {C.BOLD}Database Objects:{C.RESET}")
        for line in out2.splitlines():
            line = line.strip()
            if line and not line.startswith("-"):
                print(f"    {line}")

    print()


def cmd_rollback():
    """Show rollback policy."""
    print(f"""
{C.BOLD}{C.RED}ROLLBACK NOT SUPPORTED{C.RESET}

{C.YELLOW}Paver Policy:{C.RESET} Rollback is not supported. The correct approach is:

  1. NEVER patch or create _fix scripts.
  2. Correct the original migration if not yet in production.
  3. If already in production: create the NEXT migration number with the fix.
  4. DROP partial objects + re-run if needed.

This policy ensures a clean, auditable migration history.
See: feedback_no_parches.md
""")


# ── Main ──────────────────────────────────────────────────────────────────

def main():
    parser = argparse.ArgumentParser(
        description="PaverBD Migration Orchestrator",
        formatter_class=argparse.RawDescriptionHelpFormatter,
        epilog="""
Commands:
  status         Show all migrations and their status
  run [N]        Execute all pending migrations (or specific number N)
  verify         Run DBCC CHECKDB
  rollback       Show rollback policy (not supported)
        """,
    )
    parser.add_argument("command", choices=["status", "run", "verify", "rollback"],
                        help="Command to execute")
    parser.add_argument("target", nargs="?", default=None,
                        help="Migration number for 'run' command (e.g., 092)")

    args = parser.parse_args()
    setup_logging()

    logging.info(f"migrate.py {args.command} {args.target or ''}")

    if args.command == "status":
        cmd_status()
    elif args.command == "run":
        cmd_run(args.target)
    elif args.command == "verify":
        cmd_verify()
    elif args.command == "rollback":
        cmd_rollback()


if __name__ == "__main__":
    main()
