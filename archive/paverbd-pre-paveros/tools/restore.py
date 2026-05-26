#!/usr/bin/env python3
"""
PaverBD Restore System
=======================
Restores database and files from a backup zip created by backup.py.

Usage:
    python restore.py                          # List available backups
    python restore.py F:\\PaverBD\\backups\\PaverBD_full_20260325_020000.zip
    python restore.py --latest                 # Restore most recent backup

Exit codes: 0 = success, 1 = failure
"""

import argparse
import datetime
import logging
import os
import subprocess
import sys
import tempfile
import zipfile
from pathlib import Path

# ─── Paths ──────────────────────────────────────────────────────────
BASE_DIR = Path("F:/PaverBD")
BACKUP_DIR = BASE_DIR / "backups"
LOG_DIR = BASE_DIR / "production" / "logs"
LOG_FILE = LOG_DIR / "backup.log"

# ─── SQL Server ─────────────────────────────────────────────────────
SQL_SERVER = "PAVER-TEC-6"
DB_NAME = "PaverBD"


def setup_logging():
    """Configure logging to both file and console."""
    LOG_DIR.mkdir(parents=True, exist_ok=True)
    logger = logging.getLogger("paverbd_restore")
    logger.setLevel(logging.DEBUG)

    fmt = logging.Formatter(
        "%(asctime)s [%(levelname)-7s] %(message)s",
        datefmt="%Y-%m-%d %H:%M:%S",
    )

    fh = logging.FileHandler(LOG_FILE, encoding="utf-8")
    fh.setLevel(logging.DEBUG)
    fh.setFormatter(fmt)
    logger.addHandler(fh)

    ch = logging.StreamHandler(sys.stdout)
    ch.setLevel(logging.INFO)
    ch.setFormatter(fmt)
    logger.addHandler(ch)

    return logger


def list_backups():
    """List all available backups with details."""
    if not BACKUP_DIR.exists():
        print("\n  No backups directory found.")
        return []

    backups = sorted(BACKUP_DIR.glob("PaverBD_*.zip"), reverse=True)
    if not backups:
        print("\n  No backups found.")
        return []

    print("\n  Available PaverBD Backups")
    print("  " + "=" * 70)
    print(f"  {'#':<4} {'Date':<22} {'Type':<10} {'Size':>10}  {'Filename'}")
    print("  " + "-" * 70)

    for i, bp in enumerate(backups, 1):
        size_mb = bp.stat().st_size / (1024 * 1024)
        mtime = datetime.datetime.fromtimestamp(bp.stat().st_mtime)
        date_str = mtime.strftime("%Y-%m-%d %H:%M:%S")

        # Detect type from filename
        if "_full_" in bp.name:
            btype = "full"
        elif "_db-only_" in bp.name:
            btype = "db-only"
        else:
            btype = "unknown"

        print(f"  {i:<4} {date_str:<22} {btype:<10} {size_mb:>8.1f} MB  {bp.name}")

    print("  " + "-" * 70)
    print(f"  Total: {len(backups)} backup(s)\n")
    return backups


def inspect_zip(zip_path, log):
    """Inspect backup zip contents and return info dict."""
    info = {"bak_files": [], "config_files": [], "ai_files": [], "meta": None}

    with zipfile.ZipFile(zip_path, "r") as zf:
        for name in zf.namelist():
            if name.endswith(".bak"):
                info["bak_files"].append(name)
            elif name.startswith("config/"):
                info["config_files"].append(name)
            elif name.startswith("ai/"):
                info["ai_files"].append(name)
            elif name == "backup_meta.txt":
                info["meta"] = zf.read(name).decode("utf-8")

    return info


def confirm_restore(zip_path, info, log):
    """Show restore plan and ask for confirmation."""
    print("\n  Restore Plan")
    print("  " + "=" * 50)
    print(f"  Backup file: {zip_path.name}")

    if info["meta"]:
        for line in info["meta"].strip().splitlines():
            print(f"    {line}")

    print()
    if info["bak_files"]:
        print(f"  Database restore: {len(info['bak_files'])} .bak file(s)")
        for bak in info["bak_files"]:
            print(f"    - {bak}")
    else:
        print("  Database restore: No .bak files (config-only backup)")

    if info["config_files"]:
        print(f"  Config files: {len(info['config_files'])} file(s)")
    if info["ai_files"]:
        print(f"  AI/Modelfiles: {len(info['ai_files'])} file(s)")

    print()
    print("  WARNING: Restoring the database will OVERWRITE the current PaverBD database.")
    print("  All existing data will be replaced with the backup contents.")
    print()

    answer = input("  Type 'YES' to proceed with restore: ").strip()
    if answer != "YES":
        log.info("Restore cancelled by user")
        print("\n  Restore cancelled.")
        return False
    return True


def restore_database(zip_path, info, log):
    """Extract .bak and restore database using sqlcmd."""
    if not info["bak_files"]:
        log.info("No database backup in zip, skipping DB restore")
        return True

    bak_name = info["bak_files"][0]
    log.info(f"Restoring database from: {bak_name}")

    with tempfile.TemporaryDirectory(prefix="paverbd_restore_") as tmp:
        tmp_path = Path(tmp)

        # Extract .bak
        log.info("Extracting .bak file...")
        with zipfile.ZipFile(zip_path, "r") as zf:
            zf.extract(bak_name, tmp_path)
        bak_path = tmp_path / bak_name

        size_mb = bak_path.stat().st_size / (1024 * 1024)
        log.info(f"Extracted: {size_mb:.1f} MB")

        # First get logical file names from backup
        filelist_sql = f"RESTORE FILELISTONLY FROM DISK = N'{bak_path}';"
        cmd = ["sqlcmd", "-S", SQL_SERVER, "-E", "-Q", filelist_sql, "-b", "-W"]

        try:
            result = subprocess.run(cmd, capture_output=True, text=True, timeout=120)
            if result.returncode != 0:
                log.error(f"RESTORE FILELISTONLY failed: {result.stderr}")
                return False
            log.debug(f"File list:\n{result.stdout}")
        except Exception as e:
            log.error(f"Could not read backup file list: {e}")
            return False

        # Set database to single-user mode to kick out other connections
        log.info("Setting database to SINGLE_USER mode...")
        single_sql = (
            f"IF DB_ID('{DB_NAME}') IS NOT NULL "
            f"ALTER DATABASE [{DB_NAME}] SET SINGLE_USER WITH ROLLBACK IMMEDIATE;"
        )
        cmd_single = ["sqlcmd", "-S", SQL_SERVER, "-E", "-Q", single_sql, "-b"]
        subprocess.run(cmd_single, capture_output=True, text=True, timeout=60)

        # Restore with REPLACE
        log.info("Restoring database (this may take several minutes)...")
        restore_sql = (
            f"RESTORE DATABASE [{DB_NAME}] "
            f"FROM DISK = N'{bak_path}' "
            f"WITH REPLACE, RECOVERY, STATS = 5;"
        )
        cmd_restore = [
            "sqlcmd", "-S", SQL_SERVER, "-E", "-Q", restore_sql, "-b",
        ]

        try:
            result = subprocess.run(
                cmd_restore, capture_output=True, text=True, timeout=3600
            )
            if result.returncode != 0:
                log.error(f"RESTORE DATABASE failed: {result.stderr}")
                # Try to set back to multi-user
                multi_sql = f"ALTER DATABASE [{DB_NAME}] SET MULTI_USER;"
                subprocess.run(
                    ["sqlcmd", "-S", SQL_SERVER, "-E", "-Q", multi_sql, "-b"],
                    capture_output=True, text=True, timeout=30,
                )
                return False

            log.info("Database restored successfully")
            log.debug(result.stdout)

        except subprocess.TimeoutExpired:
            log.error("Database restore timed out (1 hour limit)")
            return False
        except Exception as e:
            log.error(f"Database restore failed: {e}")
            return False

        # Set back to multi-user
        log.info("Setting database to MULTI_USER mode...")
        multi_sql = f"ALTER DATABASE [{DB_NAME}] SET MULTI_USER;"
        subprocess.run(
            ["sqlcmd", "-S", SQL_SERVER, "-E", "-Q", multi_sql, "-b"],
            capture_output=True, text=True, timeout=30,
        )

    return True


def restore_files(zip_path, info, log):
    """Restore config and AI files from zip (with user confirmation per category)."""
    restored = 0

    if info["config_files"]:
        print(f"\n  Config files to restore ({len(info['config_files'])}):")
        for f in info["config_files"]:
            print(f"    - {f}")
        answer = input("  Restore config files? (y/N): ").strip().lower()
        if answer == "y":
            config_dest = Path("F:/PaverBD/production")
            with zipfile.ZipFile(zip_path, "r") as zf:
                for name in info["config_files"]:
                    # config/filename.ext -> production/filename.ext
                    filename = Path(name).name
                    dest = config_dest / filename
                    with zf.open(name) as src, open(dest, "wb") as dst:
                        dst.write(src.read())
                    log.info(f"  Restored config: {filename}")
                    restored += 1

    if info["ai_files"]:
        print(f"\n  AI/Modelfiles to restore ({len(info['ai_files'])}):")
        for f in info["ai_files"]:
            print(f"    - {f}")
        answer = input("  Restore AI files? (y/N): ").strip().lower()
        if answer == "y":
            ai_dest = Path("F:/PaverBD/production/backend/ai")
            ai_dest.mkdir(parents=True, exist_ok=True)
            with zipfile.ZipFile(zip_path, "r") as zf:
                for name in info["ai_files"]:
                    filename = Path(name).name
                    dest = ai_dest / filename
                    with zf.open(name) as src, open(dest, "wb") as dst:
                        dst.write(src.read())
                    log.info(f"  Restored AI: {filename}")
                    restored += 1

    return restored


def run_restore(zip_path, log):
    """Execute full restore from a backup zip."""
    start_time = datetime.datetime.now()
    log.info("=" * 60)
    log.info(f"PaverBD Restore Started")
    log.info(f"Source: {zip_path}")
    log.info("=" * 60)

    # Validate zip
    if not zip_path.exists():
        log.error(f"Backup file not found: {zip_path}")
        return False

    try:
        with zipfile.ZipFile(zip_path, "r") as zf:
            bad = zf.testzip()
            if bad:
                log.error(f"Corrupt file in backup: {bad}")
                return False
    except zipfile.BadZipFile:
        log.error("Invalid or corrupt zip file")
        return False

    # Inspect contents
    info = inspect_zip(zip_path, log)

    # Confirm
    if not confirm_restore(zip_path, info, log):
        return False

    # Restore database
    db_ok = restore_database(zip_path, info, log)
    if not db_ok:
        log.error("Database restore FAILED")
        return False

    # Restore files
    restore_files(zip_path, info, log)

    elapsed = (datetime.datetime.now() - start_time).total_seconds()
    log.info(f"Restore completed successfully in {elapsed:.1f}s")

    # Quick verification
    log.info("Running quick verification...")
    verify_sql = (
        f"SELECT COUNT(*) AS table_count "
        f"FROM [{DB_NAME}].INFORMATION_SCHEMA.TABLES "
        f"WHERE TABLE_TYPE = 'BASE TABLE';"
    )
    cmd = ["sqlcmd", "-S", SQL_SERVER, "-E", "-Q", verify_sql, "-b", "-W", "-h", "-1"]
    try:
        result = subprocess.run(cmd, capture_output=True, text=True, timeout=30)
        if result.returncode == 0:
            count = result.stdout.strip().split("\n")[0].strip()
            log.info(f"Verification: {count} tables found in restored database")
    except Exception:
        log.warning("Quick verification skipped")

    return True


def main():
    parser = argparse.ArgumentParser(
        description="PaverBD Restore System",
        formatter_class=argparse.RawDescriptionHelpFormatter,
        epilog=(
            "Examples:\n"
            "  python restore.py                     List available backups\n"
            '  python restore.py path\\to\\backup.zip   Restore from specific backup\n'
            "  python restore.py --latest             Restore most recent backup\n"
        ),
    )
    parser.add_argument(
        "backup_path",
        nargs="?",
        help="Path to backup zip file",
    )
    parser.add_argument(
        "--latest",
        action="store_true",
        help="Restore from the most recent backup",
    )

    args = parser.parse_args()
    log = setup_logging()

    try:
        if args.latest:
            backups = sorted(BACKUP_DIR.glob("PaverBD_*.zip"), reverse=True)
            if not backups:
                print("\n  No backups found.")
                sys.exit(1)
            zip_path = backups[0]
            print(f"\n  Latest backup: {zip_path.name}")
        elif args.backup_path:
            zip_path = Path(args.backup_path).resolve()
        else:
            # No arguments: list backups
            list_backups()
            sys.exit(0)

        ok = run_restore(zip_path, log)
        sys.exit(0 if ok else 1)

    except KeyboardInterrupt:
        log.info("Restore interrupted by user")
        sys.exit(1)
    except Exception as e:
        log.exception(f"Unhandled error: {e}")
        sys.exit(1)


if __name__ == "__main__":
    main()
