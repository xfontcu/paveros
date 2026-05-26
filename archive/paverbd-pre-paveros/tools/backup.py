#!/usr/bin/env python3
"""
PaverBD Automated Backup System
================================
Backs up SQL Server database, config files, and AI Modelfiles.
Compresses into timestamped .zip with retention management.

Usage:
    python backup.py --full        # Full backup (DB + files)
    python backup.py --db-only     # Database backup only
    python backup.py --verify      # Verify last backup (test restore)

Exit codes: 0 = success, 1 = failure
"""

import argparse
import datetime
import glob
import logging
import os
import shutil
import subprocess
import sys
import tempfile
import zipfile
from pathlib import Path

# ─── Paths ──────────────────────────────────────────────────────────
BASE_DIR = Path("F:/PaverBD")
PRODUCTION_DIR = BASE_DIR / "production"
BACKUP_DIR = BASE_DIR / "backups"
LOG_DIR = PRODUCTION_DIR / "logs"
LOG_FILE = LOG_DIR / "backup.log"
AI_DIR = PRODUCTION_DIR / "backend" / "ai"

# ─── SQL Server ─────────────────────────────────────────────────────
SQL_SERVER = "PAVER-TEC-6"
DB_NAME = "PaverBD"

# ─── Retention defaults (overridable via .env) ──────────────────────
DEFAULT_RETENTION_DAILY = 7
DEFAULT_RETENTION_WEEKLY = 4
DEFAULT_RETENTION_MONTHLY = 12


def setup_logging():
    """Configure logging to both file and console."""
    LOG_DIR.mkdir(parents=True, exist_ok=True)
    logger = logging.getLogger("paverbd_backup")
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


def load_env():
    """Load .env file from production directory if it exists."""
    env_file = PRODUCTION_DIR / ".env"
    config = {}
    if env_file.exists():
        for line in env_file.read_text(encoding="utf-8").splitlines():
            line = line.strip()
            if line and not line.startswith("#") and "=" in line:
                key, _, value = line.partition("=")
                config[key.strip()] = value.strip().strip('"').strip("'")
    return config


def get_retention(config):
    """Get retention settings from config or defaults."""
    return {
        "daily": int(config.get("BACKUP_RETENTION_DAILY", DEFAULT_RETENTION_DAILY)),
        "weekly": int(config.get("BACKUP_RETENTION_WEEKLY", DEFAULT_RETENTION_WEEKLY)),
        "monthly": int(config.get("BACKUP_RETENTION_MONTHLY", DEFAULT_RETENTION_MONTHLY)),
    }


def timestamp():
    """Return current timestamp string for filenames."""
    return datetime.datetime.now().strftime("%Y%m%d_%H%M%S")


def backup_database(work_dir, log):
    """
    Back up PaverBD database using sqlcmd BACKUP DATABASE.
    Returns path to .bak file or None on failure.
    """
    bak_file = work_dir / f"PaverBD_{timestamp()}.bak"
    log.info(f"Backing up database {DB_NAME} on {SQL_SERVER}...")

    sql = (
        f"BACKUP DATABASE [{DB_NAME}] "
        f"TO DISK = N'{bak_file}' "
        f"WITH FORMAT, INIT, "
        f"NAME = N'PaverBD-Full-{timestamp()}', "
        f"COMPRESSION, "
        f"STATS = 10;"
    )

    cmd = [
        "sqlcmd",
        "-S", SQL_SERVER,
        "-E",  # Windows Authentication (trusted connection)
        "-Q", sql,
        "-b",  # On error, set ERRORLEVEL
    ]

    try:
        result = subprocess.run(
            cmd,
            capture_output=True,
            text=True,
            timeout=1800,  # 30 min timeout
        )
        if result.returncode != 0:
            log.error(f"sqlcmd failed (exit {result.returncode})")
            log.error(f"STDOUT: {result.stdout}")
            log.error(f"STDERR: {result.stderr}")
            return None

        log.info(f"Database backup completed: {bak_file.name}")
        log.debug(result.stdout)

        if not bak_file.exists():
            log.error("Backup file not found after sqlcmd reported success")
            return None

        size_mb = bak_file.stat().st_size / (1024 * 1024)
        log.info(f"Backup size: {size_mb:.1f} MB")
        return bak_file

    except subprocess.TimeoutExpired:
        log.error("Database backup timed out (30 min limit)")
        return None
    except FileNotFoundError:
        log.error("sqlcmd not found. Is SQL Server command-line tools installed?")
        return None
    except Exception as e:
        log.error(f"Database backup failed: {e}")
        return None


def backup_config_files(work_dir, log):
    """Back up configuration files (.env, settings, docker-compose, flyway)."""
    config_dir = work_dir / "config"
    config_dir.mkdir(exist_ok=True)
    copied = 0

    config_patterns = [
        PRODUCTION_DIR / ".env",
        PRODUCTION_DIR / ".env.example",
        PRODUCTION_DIR / "docker-compose.yml",
        PRODUCTION_DIR / "flyway.conf",
        PRODUCTION_DIR / "ecosystem.config.js",
        PRODUCTION_DIR / "start.bat",
        PRODUCTION_DIR / "stop.bat",
        PRODUCTION_DIR / "setup.bat",
    ]

    for src in config_patterns:
        if src.exists():
            dst = config_dir / src.name
            shutil.copy2(src, dst)
            log.debug(f"  Config: {src.name}")
            copied += 1

    # Also grab any .json config in production root
    for json_file in PRODUCTION_DIR.glob("*.json"):
        dst = config_dir / json_file.name
        shutil.copy2(json_file, dst)
        log.debug(f"  Config: {json_file.name}")
        copied += 1

    log.info(f"Config files backed up: {copied} files")
    return copied


def backup_ai_files(work_dir, log):
    """Back up Ollama Modelfiles and AI assets."""
    ai_backup_dir = work_dir / "ai"
    ai_backup_dir.mkdir(exist_ok=True)
    copied = 0

    if not AI_DIR.exists():
        log.warning(f"AI directory not found: {AI_DIR}")
        return 0

    for item in AI_DIR.iterdir():
        if item.is_file():
            dst = ai_backup_dir / item.name
            shutil.copy2(item, dst)
            log.debug(f"  AI: {item.name}")
            copied += 1

    # Also check for subdirectories (models, etc.)
    for item in AI_DIR.iterdir():
        if item.is_dir():
            dst = ai_backup_dir / item.name
            shutil.copytree(item, dst, dirs_exist_ok=True)
            sub_count = sum(1 for _ in item.rglob("*") if _.is_file())
            log.debug(f"  AI dir: {item.name}/ ({sub_count} files)")
            copied += sub_count

    log.info(f"AI/Modelfiles backed up: {copied} files")
    return copied


def create_zip(work_dir, backup_type, log):
    """
    Compress work_dir contents into a timestamped zip in BACKUP_DIR.
    Returns path to zip file or None on failure.
    """
    BACKUP_DIR.mkdir(parents=True, exist_ok=True)
    ts = timestamp()
    zip_name = f"PaverBD_{backup_type}_{ts}.zip"
    zip_path = BACKUP_DIR / zip_name

    log.info(f"Compressing backup to {zip_name}...")

    try:
        with zipfile.ZipFile(zip_path, "w", zipfile.ZIP_DEFLATED, compresslevel=6) as zf:
            for root, dirs, files in os.walk(work_dir):
                for file in files:
                    file_path = Path(root) / file
                    arcname = file_path.relative_to(work_dir)
                    zf.write(file_path, arcname)

        size_mb = zip_path.stat().st_size / (1024 * 1024)
        log.info(f"Backup compressed: {zip_name} ({size_mb:.1f} MB)")
        return zip_path

    except Exception as e:
        log.error(f"Failed to create zip: {e}")
        return None


def copy_offsite(zip_path, config, log):
    """Copy backup zip to offsite path if configured."""
    offsite = config.get("BACKUP_OFFSITE_PATH", "").strip()
    if not offsite:
        log.debug("No BACKUP_OFFSITE_PATH configured, skipping offsite copy")
        return True

    offsite_dir = Path(offsite)
    try:
        offsite_dir.mkdir(parents=True, exist_ok=True)
        dst = offsite_dir / zip_path.name
        log.info(f"Copying to offsite: {offsite_dir}")
        shutil.copy2(zip_path, dst)
        log.info(f"Offsite copy complete: {dst}")
        return True
    except Exception as e:
        log.error(f"Offsite copy failed: {e}")
        return False


def classify_backup(filename):
    """
    Classify a backup file as daily/weekly/monthly based on its timestamp.
    Returns (date, category) tuple.
    """
    # Extract date from filename: PaverBD_full_20260325_143000.zip
    parts = filename.stem.split("_")
    try:
        date_str = parts[2]  # YYYYMMDD
        dt = datetime.datetime.strptime(date_str, "%Y%m%d").date()
    except (IndexError, ValueError):
        return None, "daily"

    # First day of month = monthly
    if dt.day == 1:
        return dt, "monthly"
    # Monday (weekday 0) = weekly
    if dt.weekday() == 0:
        return dt, "weekly"
    # Everything else = daily
    return dt, "daily"


def apply_retention(config_env, log):
    """
    Apply retention policy: keep last N daily, N weekly, N monthly backups.
    Deletes older backups that exceed retention limits.
    """
    retention = get_retention(config_env)
    log.info(
        f"Applying retention: {retention['daily']}d / "
        f"{retention['weekly']}w / {retention['monthly']}m"
    )

    if not BACKUP_DIR.exists():
        return

    backups = sorted(BACKUP_DIR.glob("PaverBD_*.zip"), reverse=True)
    if not backups:
        return

    # Classify all backups
    buckets = {"daily": [], "weekly": [], "monthly": []}
    for bp in backups:
        dt, category = classify_backup(bp)
        if dt is not None:
            buckets[category].append(bp)
        else:
            buckets["daily"].append(bp)

    deleted = 0
    for category, limit_key in [
        ("daily", "daily"),
        ("weekly", "weekly"),
        ("monthly", "monthly"),
    ]:
        limit = retention[limit_key]
        to_delete = buckets[category][limit:]
        for old_backup in to_delete:
            try:
                old_backup.unlink()
                log.info(f"  Deleted ({category}, over {limit}): {old_backup.name}")
                deleted += 1
            except Exception as e:
                log.warning(f"  Could not delete {old_backup.name}: {e}")

    if deleted:
        log.info(f"Retention cleanup: {deleted} old backup(s) removed")
    else:
        log.info("Retention cleanup: nothing to remove")


def verify_backup(log):
    """
    Verify the most recent backup by:
    1. Checking zip integrity
    2. Verifying .bak file exists inside
    3. Running RESTORE VERIFYONLY against the .bak
    """
    backups = sorted(BACKUP_DIR.glob("PaverBD_*.zip"), reverse=True)
    if not backups:
        log.error("No backups found to verify")
        return False

    latest = backups[0]
    log.info(f"Verifying backup: {latest.name}")

    # 1. Check zip integrity
    try:
        with zipfile.ZipFile(latest, "r") as zf:
            bad = zf.testzip()
            if bad:
                log.error(f"Corrupt file in zip: {bad}")
                return False
        log.info("  ZIP integrity: OK")
    except Exception as e:
        log.error(f"  ZIP integrity check failed: {e}")
        return False

    # 2. Check for .bak file
    bak_found = False
    with zipfile.ZipFile(latest, "r") as zf:
        for name in zf.namelist():
            if name.endswith(".bak"):
                bak_found = True
                bak_name = name
                break

    if not bak_found:
        log.warning("  No .bak file in backup (may be config-only backup)")
        return True

    log.info(f"  Database backup found: {bak_name}")

    # 3. Extract .bak to temp and run RESTORE VERIFYONLY
    with tempfile.TemporaryDirectory(prefix="paverbd_verify_") as tmp:
        tmp_path = Path(tmp)
        with zipfile.ZipFile(latest, "r") as zf:
            zf.extract(bak_name, tmp_path)

        bak_path = tmp_path / bak_name
        sql = f"RESTORE VERIFYONLY FROM DISK = N'{bak_path}';"

        cmd = ["sqlcmd", "-S", SQL_SERVER, "-E", "-Q", sql, "-b"]
        try:
            result = subprocess.run(cmd, capture_output=True, text=True, timeout=600)
            if result.returncode == 0:
                log.info("  RESTORE VERIFYONLY: OK - backup is valid")
                return True
            else:
                log.error(f"  RESTORE VERIFYONLY failed: {result.stderr}")
                return False
        except FileNotFoundError:
            log.warning("  sqlcmd not found, skipping RESTORE VERIFYONLY")
            return True
        except Exception as e:
            log.error(f"  Verify failed: {e}")
            return False


def run_backup(mode, log):
    """
    Execute backup in the specified mode.
    Returns zip path on success, None on failure.
    """
    config = load_env()
    start_time = datetime.datetime.now()
    log.info("=" * 60)
    log.info(f"PaverBD Backup Started - Mode: {mode}")
    log.info(f"Server: {SQL_SERVER} | Database: {DB_NAME}")
    log.info("=" * 60)

    with tempfile.TemporaryDirectory(prefix="paverbd_backup_") as tmp:
        work_dir = Path(tmp)
        success = True

        # Database backup
        if mode in ("full", "db-only"):
            bak_path = backup_database(work_dir, log)
            if bak_path is None:
                log.error("Database backup FAILED")
                success = False

        # Config + AI files
        if mode == "full":
            backup_config_files(work_dir, log)
            backup_ai_files(work_dir, log)

        # Write backup metadata
        meta = work_dir / "backup_meta.txt"
        meta.write_text(
            f"PaverBD Backup\n"
            f"Date: {start_time.isoformat()}\n"
            f"Mode: {mode}\n"
            f"Server: {SQL_SERVER}\n"
            f"Database: {DB_NAME}\n"
            f"Host: {os.environ.get('COMPUTERNAME', 'unknown')}\n",
            encoding="utf-8",
        )

        if not success:
            log.error("Backup completed with errors")
            return None

        # Compress
        zip_path = create_zip(work_dir, mode, log)
        if zip_path is None:
            return None

    # Offsite copy
    copy_offsite(zip_path, config, log)

    # Retention cleanup
    apply_retention(config, log)

    elapsed = (datetime.datetime.now() - start_time).total_seconds()
    log.info(f"Backup completed successfully in {elapsed:.1f}s")
    log.info(f"File: {zip_path}")
    return zip_path


def main():
    parser = argparse.ArgumentParser(
        description="PaverBD Automated Backup System",
        formatter_class=argparse.RawDescriptionHelpFormatter,
        epilog=(
            "Examples:\n"
            "  python backup.py --full      Full backup (DB + config + AI)\n"
            "  python backup.py --db-only   Database backup only\n"
            "  python backup.py --verify    Verify most recent backup\n"
        ),
    )
    group = parser.add_mutually_exclusive_group(required=True)
    group.add_argument("--full", action="store_true", help="Full backup (DB + config + AI files)")
    group.add_argument("--db-only", action="store_true", help="Database backup only")
    group.add_argument("--verify", action="store_true", help="Verify most recent backup integrity")

    args = parser.parse_args()
    log = setup_logging()

    try:
        if args.verify:
            ok = verify_backup(log)
            sys.exit(0 if ok else 1)
        elif args.full:
            result = run_backup("full", log)
        elif args.db_only:
            result = run_backup("db-only", log)
        else:
            result = None

        sys.exit(0 if result else 1)

    except Exception as e:
        log.exception(f"Unhandled error: {e}")
        sys.exit(1)


if __name__ == "__main__":
    main()
