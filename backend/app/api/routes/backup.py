"""Rutas API para Backup y Restauración - PaverBD
Solo accesible para usuarios L5 (administradores)."""
import os
import re
import sys
import logging
import subprocess
import glob
from datetime import datetime
from typing import Optional
from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel, Field
from app.database import Database, get_db
from app.api.dependencies import require_security_level
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)
router = APIRouter()

BACKUP_DIR = r"F:\PaverBD\backups"
BACKUP_FULL_DIR = os.path.join(BACKUP_DIR, "full")
BACKUP_LOG_DIR = os.path.join(BACKUP_DIR, "log")
TOOLS_DIR = r"F:\PaverOS\tools"
PYTHON = sys.executable  # Same Python running the server — no WinError 2


@catch_api_errors
def _run_tool(script: str, args: list[str], timeout: int = 600) -> dict:
    """Run a tool script with the same Python interpreter."""
    script_path = os.path.join(TOOLS_DIR, script)
    if not os.path.isfile(script_path):
        raise HTTPException(404, f"Script no encontrado: {script_path}")
    try:
        result = subprocess.run(
            [PYTHON, script_path] + args,
            capture_output=True, text=True, timeout=timeout, cwd=TOOLS_DIR,
        )
        return {
            "ok": result.returncode == 0,
            "stdout": result.stdout[-3000:] if result.stdout else "",
            "stderr": result.stderr[-1000:] if result.stderr else "",
            "return_code": result.returncode,
        }
    except subprocess.TimeoutExpired:
        raise HTTPException(504, f"Timeout (>{timeout // 60} min)")
    except (OSError, IOError):
        logger.exception("Script execution: file or subprocess error for %s", script)
        raise HTTPException(500, "Error al ejecutar script de backup")
    except Exception as e:
        logger.exception("Script execution: unexpected error for %s", script)
        raise HTTPException(500, "Error interno ejecutando script de backup")


@router.get("/backups")
@catch_api_errors
def list_backups(current_user: dict = Depends(require_security_level(5))):
    """List available backups with size and date info. L5 only."""

    backups = []

    # Full backups (.bak)
    if os.path.isdir(BACKUP_FULL_DIR):
        for f in sorted(glob.glob(os.path.join(BACKUP_FULL_DIR, "*.bak")), reverse=True):
            stat = os.stat(f)
            backups.append({
                "filename": os.path.basename(f),
                "path": f,
                "type": "full",
                "size_mb": round(stat.st_size / (1024 * 1024), 1),
                "created_at": datetime.fromtimestamp(stat.st_mtime).isoformat(),
            })

    # Zip backups (from backup.py)
    if os.path.isdir(BACKUP_DIR):
        for f in sorted(glob.glob(os.path.join(BACKUP_DIR, "PaverBD_*.zip")), reverse=True):
            stat = os.stat(f)
            btype = "full" if "_full_" in f else "db-only"
            backups.append({
                "filename": os.path.basename(f),
                "path": f,
                "type": btype,
                "size_mb": round(stat.st_size / (1024 * 1024), 1),
                "created_at": datetime.fromtimestamp(stat.st_mtime).isoformat(),
            })

    # Transaction log backups (.trn)
    if os.path.isdir(BACKUP_LOG_DIR):
        for f in sorted(glob.glob(os.path.join(BACKUP_LOG_DIR, "*.trn")), reverse=True)[:20]:
            stat = os.stat(f)
            backups.append({
                "filename": os.path.basename(f),
                "path": f,
                "type": "log",
                "size_mb": round(stat.st_size / (1024 * 1024), 1),
                "created_at": datetime.fromtimestamp(stat.st_mtime).isoformat(),
            })

    return {
        "backups": backups,
        "backup_dir": BACKUP_DIR,
        "total_size_mb": round(sum(b["size_mb"] for b in backups), 1),
    }


@router.get("/backups/status")
@catch_api_errors
def backup_status(
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(5)),
):
    """Get backup status: last backup, scheduled tasks, disk usage. L5 only."""

    # Last full backup from SQL Server metadata
    last_backup = None
    try:
        rows = db.execute_query("""
            SELECT TOP 1
                bs.backup_finish_date,
                bs.backup_size / 1048576 AS size_mb,
                bmf.physical_device_name,
                bs.type AS backup_type
            FROM msdb.dbo.backupset bs
            JOIN msdb.dbo.backupmediafamily bmf ON bs.media_set_id = bmf.media_set_id
            WHERE bs.database_name = 'PaverBD' AND bs.type = 'D'
            ORDER BY bs.backup_finish_date DESC
        """)
        if rows:
            r = rows[0]
            last_backup = {
                "date": str(r.get("backup_finish_date", "")),
                "size_mb": round(float(r.get("size_mb", 0)), 1),
                "file": r.get("physical_device_name", ""),
                "type": "full",
            }
    except (KeyError, TypeError, ValueError):
        logger.warning("Backup status: invalid msdb query result format")
    except Exception as e:
        logger.warning("Backup status: unexpected error reading backup history from msdb: %s", e)

    # Last log backup
    last_log = None
    try:
        rows = db.execute_query("""
            SELECT TOP 1
                bs.backup_finish_date,
                bs.backup_size / 1048576 AS size_mb
            FROM msdb.dbo.backupset bs
            WHERE bs.database_name = 'PaverBD' AND bs.type = 'L'
            ORDER BY bs.backup_finish_date DESC
        """)
        if rows:
            r = rows[0]
            last_log = {
                "date": str(r.get("backup_finish_date", "")),
                "size_mb": round(float(r.get("size_mb", 0)), 1),
                "type": "log",
            }
    except (KeyError, TypeError, ValueError):
        logger.debug("Backup status: invalid log backup query result")
    except Exception as e:
        logger.debug("Backup status: unexpected error reading log backup history")

    # Backup test log (ISO 22301)
    test_history = []
    try:
        rows = db.execute_query("""
            SELECT TOP 10 test_date, test_type, result, backup_size_mb,
                   restore_duration_sec, data_verified, integrity_check
            FROM dome_core.backup_test_log
            ORDER BY test_date DESC
        """)
        test_history = rows
    except (KeyError, TypeError, ValueError):
        logger.debug("Backup status: invalid test log query result")
    except Exception as e:
        logger.debug("Backup status: unexpected error reading test history")

    # Disk space for F:
    disk_free_gb = None
    disk_total_gb = None
    try:
        rows = db.execute_query("""
            SELECT DISTINCT
                vs.volume_mount_point,
                vs.total_bytes / 1073741824 AS total_gb,
                vs.available_bytes / 1073741824 AS free_gb
            FROM sys.master_files mf
            CROSS APPLY sys.dm_os_volume_stats(mf.database_id, mf.file_id) vs
            WHERE vs.volume_mount_point LIKE 'F%'
        """)
        if rows:
            disk_free_gb = round(float(rows[0].get("free_gb", 0)), 1)
            disk_total_gb = round(float(rows[0].get("total_gb", 0)), 1)
    except (KeyError, TypeError, ValueError):
        logger.debug("Backup status: invalid disk space query result")
    except Exception as e:
        logger.debug("Backup status: unexpected error reading disk space")

    # Count files in backup dirs
    full_count = len(glob.glob(os.path.join(BACKUP_FULL_DIR, "*.bak"))) if os.path.isdir(BACKUP_FULL_DIR) else 0
    log_count = len(glob.glob(os.path.join(BACKUP_LOG_DIR, "*.trn"))) if os.path.isdir(BACKUP_LOG_DIR) else 0
    zip_count = len(glob.glob(os.path.join(BACKUP_DIR, "PaverBD_*.zip"))) if os.path.isdir(BACKUP_DIR) else 0

    return {
        "last_full_backup": last_backup,
        "last_log_backup": last_log,
        "test_history": test_history,
        "disk": {
            "free_gb": disk_free_gb,
            "total_gb": disk_total_gb,
        },
        "file_counts": {
            "full": full_count,
            "log": log_count,
            "zip": zip_count,
        },
    }


class CreateBackupRequest(BaseModel):
    mode: str = Field(default="full", pattern=r'^(full|db-only)$')


class RestoreBackupRequest(BaseModel):
    filename: str = Field(..., min_length=1, max_length=260)
    confirm: bool = Field(default=False)


@router.post("/backups/create")
@catch_api_errors
def create_backup(
    body: CreateBackupRequest = CreateBackupRequest(),
    current_user: dict = Depends(require_security_level(5)),
):
    """Trigger a new backup. mode: 'full' (default), 'db-only'. L5 only."""
    mode = body.mode

    r = _run_tool("backup.py", [f"--{mode}"], timeout=600)
    return {
        **r,
        "message": "Backup completado" if r["ok"] else "Error en backup",
        "created_by": current_user.get("staff_id", "system"),
    }


@router.post("/backups/verify")
@catch_api_errors
def verify_backup(current_user: dict = Depends(require_security_level(5))):
    """Verify the latest backup integrity. L5 only."""
    r = _run_tool("backup.py", ["--verify"], timeout=300)
    return {
        **r,
        "message": "Verificacion completada" if r["ok"] else "Verificacion con errores",
        "output": r["stdout"],
        "errors": r["stderr"],
    }


@router.post("/backups/restore")
@catch_api_errors
def restore_backup(
    body: RestoreBackupRequest,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(5)),
):
    """Restore database from a .bak file. L5 only.
    Body: { "filename": "PaverBD_FULL_20260330.bak", "confirm": true }
    """

    filename = body.filename
    confirm = body.confirm

    if not filename:
        raise HTTPException(400, "Se requiere 'filename'")

    # SEC-C01: Validar filename contra SQL injection (solo caracteres seguros)
    if not re.match(r'^[A-Za-z0-9_\-\.]+\.bak$', filename):
        raise HTTPException(400, "Nombre de archivo no valido: solo letras, numeros, guiones y extension .bak")
    if not confirm:
        raise HTTPException(400, "Se requiere 'confirm': true para restaurar")

    # Find the file securely
    found_path = None
    for search_dir in [BACKUP_FULL_DIR, BACKUP_DIR]:
        candidate = os.path.join(search_dir, filename)
        if os.path.realpath(candidate).startswith(os.path.realpath(BACKUP_DIR)):
            if os.path.isfile(candidate):
                found_path = candidate
                break

    if not found_path:
        raise HTTPException(404, f"Backup '{filename}' no encontrado")

    # Only allow .bak files for direct restore
    if not found_path.endswith(".bak"):
        raise HTTPException(400, "Solo se pueden restaurar archivos .bak directamente. Para .zip use restore.py desde consola.")

    size_mb = round(os.path.getsize(found_path) / (1024 * 1024), 1)
    logger.warning(f"RESTORE INICIADO por {current_user.get('staff_id')}: {filename} ({size_mb} MB)")

    try:
        # Use sqlcmd for restore (runs outside Python's DB connection)
        # SEC-C01: Escapar comillas simples en path para prevenir SQL injection
        safe_path = found_path.replace("'", "''")
        restore_sql = f"""
ALTER DATABASE [PaverBD] SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
RESTORE DATABASE [PaverBD] FROM DISK = N'{safe_path}' WITH REPLACE, RECOVERY, STATS = 10;
ALTER DATABASE [PaverBD] SET MULTI_USER;
"""
        result = subprocess.run(
            ["sqlcmd", "-S", "PAVER-TEC-6", "-Q", restore_sql, "-t", "3600"],
            capture_output=True, text=True, timeout=3600,
        )
        success = result.returncode == 0 and "error" not in (result.stderr or "").lower()
        logger.info(f"RESTORE {'OK' if success else 'FALLO'}: {filename}")

        return {
            "ok": success,
            "message": f"Base de datos restaurada desde {filename} ({size_mb} MB)" if success else "Error en la restauracion",
            "output": result.stdout[-3000:] if result.stdout else "",
            "errors": result.stderr[-1000:] if result.stderr else "",
            "restored_by": current_user.get("staff_id", "system"),
            "filename": filename,
            "size_mb": size_mb,
        }
    except subprocess.TimeoutExpired:
        raise HTTPException(504, "Restauracion timeout (>60 min)")
    except (OSError, IOError):
        logger.exception("Backup restore: file or process error")
        raise HTTPException(500, "Error al restaurar backup")
    except Exception as e:
        logger.exception("Backup restore: unexpected error")
        raise HTTPException(500, "Error interno en restauración de backup")


@router.post("/backups/quick")
@catch_api_errors
def quick_backup(
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(5)),
):
    """Quick SQL-native full backup (no Python script needed). L5 only."""

    os.makedirs(BACKUP_FULL_DIR, exist_ok=True)
    ts = datetime.now().strftime("%Y%m%d_%H%M%S")
    bak_file = os.path.join(BACKUP_FULL_DIR, f"PaverBD_FULL_{ts}.bak")

    try:
        backup_sql = f"""
BACKUP DATABASE [PaverBD] TO DISK = N'{bak_file}'
WITH COMPRESSION, CHECKSUM, STATS = 10, NAME = N'PaverBD Full Backup {ts}';
RESTORE VERIFYONLY FROM DISK = N'{bak_file}';
"""
        result = subprocess.run(
            ["sqlcmd", "-S", "PAVER-TEC-6", "-Q", backup_sql, "-t", "600"],
            capture_output=True, text=True, timeout=600,
        )
        size_mb = round(os.path.getsize(bak_file) / (1024 * 1024), 1) if os.path.isfile(bak_file) else 0
        success = result.returncode == 0 and os.path.isfile(bak_file)
        logger.info(f"Quick backup {'OK' if success else 'FALLO'}: {bak_file} ({size_mb} MB) by {current_user.get('staff_id')}")
        return {
            "ok": success,
            "message": f"Backup creado y verificado: {os.path.basename(bak_file)} ({size_mb} MB)" if success else "Error en backup",
            "filename": os.path.basename(bak_file),
            "size_mb": size_mb,
            "stdout": result.stdout[-2000:] if result.stdout else "",
        }
    except subprocess.TimeoutExpired:
        raise HTTPException(504, "Backup timeout (>10 min)")
    except (OSError, IOError):
        logger.exception("Quick backup: file or process error")
        raise HTTPException(500, "Error al crear backup")
    except Exception as e:
        logger.exception("Quick backup: unexpected error")
        raise HTTPException(500, "Error interno al crear backup")


@router.delete("/backups/{filename}")
@catch_api_errors
def delete_backup(
    filename: str,
    current_user: dict = Depends(require_security_level(5)),
):
    """Delete a specific backup file. L5 only."""

    found_path = None
    for search_dir in [BACKUP_FULL_DIR, BACKUP_LOG_DIR, BACKUP_DIR]:
        candidate = os.path.join(search_dir, filename)
        if os.path.realpath(candidate).startswith(os.path.realpath(BACKUP_DIR)):
            if os.path.isfile(candidate):
                found_path = candidate
                break

    if not found_path:
        raise HTTPException(404, f"Archivo '{filename}' no encontrado en directorio de backups")

    try:
        size_mb = round(os.path.getsize(found_path) / (1024 * 1024), 1)
        os.remove(found_path)
        logger.info(f"Backup eliminado por {current_user.get('staff_id')}: {filename} ({size_mb} MB)")
        return {"ok": True, "message": f"Eliminado {filename} ({size_mb} MB)"}
    except (OSError, IOError):
        logger.exception("Delete backup: file system error for %s", filename)
        raise HTTPException(500, "Error al eliminar archivo")
    except Exception as e:
        logger.exception("Delete backup: unexpected error for %s", filename)
        raise HTTPException(500, "Error interno al eliminar backup")
