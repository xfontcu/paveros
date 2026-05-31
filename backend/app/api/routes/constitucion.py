"""Constitution endpoint — sirve CONSTITUCION_PAVER.md desde Hub Cúpula.

Director constitucional: lectura obligatoria al inicio cada sesión.
Endpoint provee acceso programático para que tools/IA validen propuestas.

GET /constitucion           Markdown content + ETag
GET /constitucion/check     Hash + last_modified + cumplimiento check
"""
import hashlib
import os
from pathlib import Path

from fastapi import APIRouter, Depends, HTTPException, Response

from app.api.dependencies import get_current_user
from app.api.error_handler_fixed import catch_api_errors

router = APIRouter()

CONSTITUCION_PATH = Path(os.environ.get(
    "CONSTITUCION_PATH",
    "F:/PaverOS/enjambre/hub/cupula-cuantica/mecanismo-07-constitution-enforcement/CONSTITUCION_PAVER.md"
))


def _file_sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


@router.get("/constitucion", tags=["Constitucion"])
@catch_api_errors
async def constitucion_text(
    current_user: dict = Depends(get_current_user),
):
    """Devuelve contenido Constitution.md (text/markdown)."""
    if not CONSTITUCION_PATH.exists():
        raise HTTPException(404, "Constitution.md no encontrada en hub/cupula-cuantica")
    try:
        content = CONSTITUCION_PATH.read_text(encoding="utf-8")
        etag = _file_sha256(CONSTITUCION_PATH)[:16]
        return Response(
            content=content,
            media_type="text/markdown; charset=utf-8",
            headers={"ETag": etag, "X-Constitucion-Hash": etag},
        )
    except Exception:
        raise HTTPException(500, "Error leyendo Constitution.md")


@router.get("/constitucion/check", tags=["Constitucion"])
@catch_api_errors
async def constitucion_check(
    current_user: dict = Depends(get_current_user),
):
    """Metadata Constitution: hash + last_modified + path + lectura obligatoria."""
    if not CONSTITUCION_PATH.exists():
        return {
            "found": False,
            "path": str(CONSTITUCION_PATH),
            "message": "Constitution.md NO desplegada en hub/cupula-cuantica/mecanismo-07-constitution-enforcement",
        }
    stat = CONSTITUCION_PATH.stat()
    return {
        "found": True,
        "path": str(CONSTITUCION_PATH),
        "size_bytes": stat.st_size,
        "last_modified": stat.st_mtime,
        "sha256": _file_sha256(CONSTITUCION_PATH),
        "lectura_obligatoria": True,
        "alineacion_required_before_propuesta": True,
        "checklist_section": "§8 8 filtros antes cerrar propuesta",
        "directiva_permanente": "Director 2026-05-28 — lectura mental inicio cada sesión",
    }
