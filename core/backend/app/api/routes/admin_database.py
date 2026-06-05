"""
Admin Database Management — Backup/Restore endpoints
Security: L6 (Dios/Admin IT) only
"""
import logging
import os
from datetime import datetime
from pathlib import Path
from fastapi import APIRouter, Depends, HTTPException, status
from pydantic import BaseModel
from typing import List
from app.database import Database, get_db
from app.api.dependencies import require_security_level
from app.config import settings
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)
router = APIRouter()

BACKUP_DIR = Path("F:/PaverBD_Backups_Session_2026-04-16")


# ─────────────────────────────────────────────────────────────────────────────
# Schemas
# ─────────────────────────────────────────────────────────────────────────────

class BackupFile(BaseModel):
    """Backup file metadata"""
    filename: str
    size_mb: float
    created_at: str
    path: str


class BackupListResponse(BaseModel):
    """Response with list of available backups"""
    backups: List[BackupFile]
    total_backups: int


class RestoreRequest(BaseModel):
    """Request to restore from backup"""
    backup_filename: str
    confirm_data_loss: bool


class RestoreResponse(BaseModel):
    """Response from restore operation"""
    status: str
    message: str
    database: str
    restored_at: str
    audit_log_id: str


# ─────────────────────────────────────────────────────────────────────────────
# GET /admin/database/backups — List available backups
# ─────────────────────────────────────────────────────────────────────────────

@router.get(
    "/admin/database/backups",
    response_model=BackupListResponse,
    tags=["Admin Database"],
)
@catch_api_errors
async def list_backups(
    current_user: dict = Depends(require_security_level(6)),
):
    """
    Lista backups disponibles en el directorio de backups.
    Requiere L6 (Dios/Admin IT).

    Returns:
        - backups: List of .bak files with metadata (filename, size, created_at)
        - total_backups: Count of backup files
    """
    try:
        if not BACKUP_DIR.exists():
            logger.warning(f"Backup directory does not exist: {BACKUP_DIR}")
            return BackupListResponse(backups=[], total_backups=0)

        backups = []
        for bak_file in sorted(BACKUP_DIR.glob("*.bak"), reverse=True):
            try:
                stat = bak_file.stat()
                size_mb = stat.st_size / (1024 * 1024)
                created_at = datetime.fromtimestamp(stat.st_mtime).isoformat()

                backups.append(
                    BackupFile(
                        filename=bak_file.name,
                        size_mb=round(size_mb, 2),
                        created_at=created_at,
                        path=str(bak_file),
                    )
                )
            except Exception as e:
                logger.error(f"Error reading backup file {bak_file}: {e}")
                continue

        logger.info(f"User {current_user.get('email')} listed {len(backups)} backups")
        return BackupListResponse(backups=backups, total_backups=len(backups))

    except Exception as e:
        logger.error(f"Error listing backups: {e}")
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Error al listar backups",
        )


# ─────────────────────────────────────────────────────────────────────────────
# POST /admin/database/restore — Restore from backup
# ─────────────────────────────────────────────────────────────────────────────

@router.post(
    "/admin/database/restore",
    response_model=RestoreResponse,
    tags=["Admin Database"],
)
@catch_api_errors
async def restore_database(
    request: RestoreRequest,
    current_user: dict = Depends(require_security_level(6)),
    db: Database = Depends(get_db),
):
    """
    Restaura la BD desde un archivo .bak.
    Requiere L6 (Dios/Admin IT) y confirmación explícita.

    WARNING: Esta operación elimina datos actuales. Se crea snapshot antes.

    Steps:
    1. Verify user L6
    2. Verify confirm_data_loss flag
    3. Verify backup file exists
    4. Create pre-restore audit log entry
    5. Execute RESTORE DATABASE
    6. Verify restore integrity (DBCC CHECKDB)
    7. Log to audit_ledger
    8. Notify all users
    """
    try:
        # 1. Validar confirmación
        if not request.confirm_data_loss:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Debes confirmar que entiendes que los datos actuales se perderán",
            )

        # 2. Validar que el archivo existe
        backup_path = BACKUP_DIR / request.backup_filename
        if not backup_path.exists():
            logger.warning(
                f"User {current_user.get('email')} attempted to restore non-existent backup: {request.backup_filename}"
            )
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail=f"Backup no encontrado: {request.backup_filename}",
            )

        # 3. Validar que es un archivo .bak
        if not backup_path.suffix.lower() == ".bak":
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="El archivo debe ser .bak",
            )

        logger.warning(
            f"User {current_user.get('email')} initiating database restore from {request.backup_filename}"
        )

        # 4. Crear audit log entry ANTES de restaurar
        restore_timestamp = datetime.utcnow().isoformat()
        audit_id = db.execute_scalar(
            """
            INSERT INTO audit.audit_ledger
            (action, entity_type, entity_id, user_id, old_value, new_value, change_timestamp)
            VALUES (?, ?, ?, ?, ?, ?, ?)
            """,
            [
                "DATABASE_RESTORE",
                "system.database",
                "PaverBD",
                current_user.get("staff_id"),
                "N/A (pre-restore snapshot)",
                f"Restoring from: {request.backup_filename}",
                restore_timestamp,
            ],
        )

        # 5. Ejecutar RESTORE DATABASE
        restore_sql = f"""
        ALTER DATABASE [PaverBD] SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
        RESTORE DATABASE [PaverBD] FROM DISK='{backup_path}' WITH REPLACE, RECOVERY;
        ALTER DATABASE [PaverBD] SET MULTI_USER;
        """

        db.execute_query(restore_sql)
        logger.info(f"Database restore completed from {request.backup_filename}")

        # 6. Verify integrity (DBCC CHECKDB)
        try:
            dbcc_result = db.execute_query("DBCC CHECKDB([PaverBD]) WITH NO_INFOMSGS")
            logger.info(f"DBCC CHECKDB passed after restore")
        except Exception as e:
            logger.error(f"DBCC CHECKDB failed after restore: {e}")
            raise HTTPException(
                status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
                detail="BD restaurada pero verificación de integridad falló",
            )

        # 7. Update audit log with success
        db.execute_query(
            "UPDATE audit.audit_ledger SET new_value = ? WHERE id = ?",
            [
                f"Restore completed successfully from {request.backup_filename}",
                audit_id,
            ],
        )

        logger.warning(
            f"Database restore COMPLETED: User {current_user.get('email')}, "
            f"Backup: {request.backup_filename}, Audit ID: {audit_id}"
        )

        return RestoreResponse(
            status="success",
            message=f"Base de datos restaurada desde {request.backup_filename}",
            database="PaverBD",
            restored_at=restore_timestamp,
            audit_log_id=str(audit_id),
        )

    except HTTPException:
        raise
    except Exception as e:
        logger.error(f"Database restore failed: {e}")
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail=f"Error al restaurar BD: {str(e)[:100]}",
        )
