"""Servicio de naming y contexto para archivos centralizados."""
import logging
import hashlib
import re
import os
import mimetypes
from pathlib import Path
from typing import Optional, Tuple, Dict, Any
from datetime import datetime
from uuid import UUID
from fastapi import UploadFile
from pydantic import BaseModel

logger = logging.getLogger(__name__)

class FileContextDto(BaseModel):
    die_id: Optional[UUID] = None
    die_code: Optional[str] = None
    document_type: str
    entity_type: str
    entity_id: UUID
    work_order_id: Optional[UUID] = None
    uploader_name: str
    uploader_id: UUID
    mime_type: str
    file_size_bytes: int
    file_hash_sha256: str
    original_filename: str
    file_extension: str
    company_id: UUID  # FIX: Changed from int to UUID

class FileNamingService:
    def __init__(self, db):
        self.db = db

    def extract_context_from_request(
        self,
        file: UploadFile,
        entity_type: str,
        entity_id: UUID,
        document_type: str,
        current_user: Dict[str, Any],
        file_content: bytes,
        file_size: int,
    ) -> FileContextDto:
        """Extrae contexto de archivo (requiere que el contenido se lea antes en async context).

        Args:
            file: UploadFile object
            entity_type: tipo entidad (die, component, work_order, etc.)
            entity_id: UUID de la entidad
            document_type: tipo documento (inspection, drawing, etc.)
            current_user: diccionario usuario desde JWT
            file_content: contenido del archivo (bytes)
            file_size: tamaño en bytes
        """
        # Calculate file hash
        file_hash = hashlib.sha256(file_content).hexdigest()

        # Extract file info
        mime_type = file.content_type or mimetypes.guess_type(file.filename or "")[0] or "application/octet-stream"
        original_filename = file.filename or "documento"
        file_extension = original_filename.split(".")[-1].lower() if "." in original_filename else ""

        die_id = None
        die_code = None

        # Try to extract die_id and die_code from entity relationships
        try:
            if entity_type == "die":
                rows = self.db.execute_query(
                    "SELECT id, code FROM engineering.dies WHERE id = ?",
                    (str(entity_id),)
                )
                if rows:
                    die_id = UUID(rows[0]["id"])
                    die_code = rows[0]["code"]
            elif entity_type == "component":
                rows = self.db.execute_query(
                    "SELECT die_id FROM engineering.component_definitions WHERE id = ?",
                    (str(entity_id),)
                )
                if rows and rows[0].get("die_id"):
                    die_id = UUID(rows[0]["die_id"])
                    die_rows = self.db.execute_query(
                        "SELECT code FROM engineering.dies WHERE id = ?",
                        (str(die_id),)
                    )
                    if die_rows:
                        die_code = die_rows[0]["code"]
        except Exception as e:
            logger.warning("Error extracting die context: %s", str(e))

        company_id = current_user.get("company_id")
        if isinstance(company_id, str):
            try:
                company_id = UUID(company_id)
            except:
                logger.warning("Invalid company_id: %s", company_id)
                company_id = UUID("00000000-0000-0000-0000-000000000000")

        return FileContextDto(
            die_id=die_id,
            die_code=die_code,
            document_type=document_type,
            entity_type=entity_type,
            entity_id=entity_id,
            uploader_name=current_user.get("username", "unknown"),
            uploader_id=UUID(current_user.get("staff_id", "")),
            mime_type=mime_type,
            file_size_bytes=file_size,
            file_hash_sha256=file_hash,
            original_filename=original_filename,
            file_extension=file_extension,
            company_id=company_id,
        )

    def generate_suggested_filename(
        self, context: FileContextDto, current_user: Dict[str, Any]
    ) -> str:
        parts = []
        if context.die_code:
            parts.append(context.die_code)
        else:
            entity_part = f"{context.entity_type}-{str(context.entity_id)[:8]}"
            parts.append(entity_part)

        doc_type = context.document_type.upper().replace(" ", "_").replace("-", "_")
        parts.append(doc_type)

        username = context.uploader_name.upper()
        parts.append(username)

        now = datetime.now()
        timestamp = now.strftime("%Y%m%d-%H%M")
        parts.append(timestamp)

        name_without_ext = "-".join(parts)
        ext = context.file_extension.lower() if context.file_extension else "bin"
        suggested = f"{name_without_ext}.{ext}"

        return self.sanitize_filename(suggested)

    def sanitize_filename(self, filename: str) -> str:
        """Sanitiza filename removiendo acentos, caracteres inválidos, previniendo path traversal."""
        # Prevent path traversal with Path().name
        filename = str(Path(filename).name)

        if not filename or filename == ".":
            return "documento.bin"

        # Remove accents
        accents_map = {
            "á": "a", "é": "e", "í": "i", "ó": "o", "ú": "u", "ñ": "n",
            "Á": "A", "É": "E", "Í": "I", "Ó": "O", "Ú": "U", "Ñ": "N",
        }
        for accent, replacement in accents_map.items():
            filename = filename.replace(accent, replacement)

        # Remove invalid characters for NTFS/Windows
        invalid_chars = r'[\\/:*?"<>|]'
        filename = re.sub(invalid_chars, "", filename)
        filename = re.sub(r"\s+", " ", filename).strip()

        # Enforce 255 char limit (Windows/NTFS)
        if len(filename) > 255:
            if "." in filename:
                name, ext = filename.rsplit(".", 1)
                name = name[:255 - len(ext) - 1]
                filename = f"{name}.{ext}"
            else:
                filename = filename[:255]

        if not filename or filename == ".":
            return "documento.bin"

        return filename

    def validate_filename(self, filename: str) -> Tuple[bool, Optional[str]]:
        """Valida filename contra reglas de seguridad y formato."""
        if not filename:
            return False, "Filename cannot be empty"

        # Prevent path traversal
        if ".." in filename or filename.startswith("/") or filename.startswith("\\"):
            return False, "Filename contains path traversal characters"

        if len(filename) > 255:
            return False, "Filename exceeds 255 characters"

        invalid_chars = r'[\\/:*?"<>|]'
        if re.search(invalid_chars, filename):
            return False, "Filename contains invalid characters"

        if "." not in filename:
            return False, "Filename must include extension"

        # Ensure only the filename, not a path
        safe_name = str(Path(filename).name)
        if safe_name != filename:
            return False, "Filename cannot contain path separators"

        return True, None
