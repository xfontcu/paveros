"""QR Code decode endpoint — NM3-2 ISO 45001 §10.2

IncidentCreateForm + futuros workflows escanean QR de máquina/troquel para
identificar recurso afectado sin typing manual (Zero-Typing constitutional).

Usa cv2.QRCodeDetector (opencv-python 4.x, ya instalado). NO requiere
pyzbar (gestiona única dependencia opencv ya en el pipeline).

Endpoints:
  POST /qr/decode    Upload imagen → decode QR → devuelve código + metadata
"""
import io
import logging
from typing import Optional

import cv2
import numpy as np
from fastapi import APIRouter, Depends, HTTPException, UploadFile, File

from app.api.dependencies import get_current_user
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)

router = APIRouter()

MAX_IMAGE_BYTES = 5 * 1024 * 1024  # 5 MB
ALLOWED_MIME = {"image/jpeg", "image/png", "image/webp", "image/heic"}


@router.post("/qr/decode")
@catch_api_errors
async def decode_qr(
    image: UploadFile = File(..., description="Imagen QR (JPEG/PNG/WebP, max 5MB)"),
    current_user: dict = Depends(get_current_user),
):
    """Decodifica QR de una imagen usando cv2.QRCodeDetector.

    Response:
        {
          "code": "<contenido del QR>",
          "value": "<contenido del QR>",   # alias retrocompat
          "points": [[x,y], ...],          # 4 esquinas del QR detectado
          "format": "QR",
          "confidence": "high|low"
        }

    Si no hay QR detectable: 422 con mensaje claro.
    """
    # Validación tamaño
    contents = await image.read()
    if len(contents) > MAX_IMAGE_BYTES:
        raise HTTPException(413, "Imagen excede 5MB")
    if len(contents) < 100:
        raise HTTPException(400, "Imagen demasiado pequeña o corrupta")

    # Decodificar imagen
    try:
        nparr = np.frombuffer(contents, np.uint8)
        img = cv2.imdecode(nparr, cv2.IMREAD_COLOR)
    except Exception:
        logger.warning("QR decode: imagen no decodificable")
        raise HTTPException(400, "Imagen no decodificable")

    if img is None:
        raise HTTPException(400, "Imagen no decodificable")

    # Intentar decode QR con detector base
    detector = cv2.QRCodeDetector()
    try:
        code, points, _ = detector.detectAndDecode(img)
    except Exception:
        logger.warning("QR decode detector error")
        code, points = "", None

    confidence = "high"

    # Si no detectó, intentar mejoras (escala gris + blur)
    if not code:
        confidence = "low"
        try:
            gray = cv2.cvtColor(img, cv2.COLOR_BGR2GRAY)
            # Aumentar contraste
            gray = cv2.equalizeHist(gray)
            code, points, _ = detector.detectAndDecode(gray)
        except Exception:
            pass

    if not code:
        # Fallback: intentar Multi-QR detector si disponible (cv2.QRCodeDetector solo single)
        raise HTTPException(
            422,
            detail={
                "code": "QR_NOT_FOUND",
                "message": "No se pudo detectar QR en la imagen. Verifica enfoque + iluminación.",
            },
        )

    points_list: Optional[list] = None
    if points is not None and len(points) > 0:
        points_list = points[0].tolist()

    logger.info("QR decoded: user=%s · length=%d · confidence=%s",
                current_user.get("email", "?"), len(code), confidence)

    return {
        "code": code,
        "value": code,  # alias retrocompat con frontend
        "points": points_list,
        "format": "QR",
        "confidence": confidence,
    }
