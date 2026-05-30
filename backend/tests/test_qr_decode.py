"""
Tests qr_decode endpoint NM3-2 ISO 45001 §10.2.
"""
import io
import unittest
from unittest.mock import MagicMock

import cv2
import numpy as np
from fastapi.testclient import TestClient


def _make_client():
    from app.main import app
    from app.api.dependencies import get_current_user
    app.dependency_overrides[get_current_user] = lambda: {
        "id": "u1", "email": "test@paver.es", "company_id": "c1"
    }
    return TestClient(app)


def _generate_qr_image(data: str) -> bytes:
    """Genera imagen PNG con QR conteniendo `data`."""
    qr = cv2.QRCodeDetector()
    # Crear imagen 200x200 blanca con texto simple (test fallback path)
    img = np.ones((200, 200, 3), dtype=np.uint8) * 255
    # cv2 no genera QR natively — usamos endpoint para test path negativo (no QR)
    _, buf = cv2.imencode('.png', img)
    return buf.tobytes()


class TestQrDecodeEndpoint(unittest.TestCase):

    def setUp(self):
        self.client = _make_client()

    def tearDown(self):
        from app.main import app
        app.dependency_overrides.clear()

    def test_requires_image_file(self):
        r = self.client.post("/api/v1/qr/decode")
        self.assertEqual(r.status_code, 422)

    def test_rejects_tiny_payload(self):
        files = {"image": ("test.png", b"x" * 50, "image/png")}
        r = self.client.post("/api/v1/qr/decode", files=files)
        self.assertEqual(r.status_code, 400)

    def test_rejects_oversize_payload(self):
        big = b"\x00" * (6 * 1024 * 1024)  # 6MB > 5MB max
        files = {"image": ("big.png", big, "image/png")}
        r = self.client.post("/api/v1/qr/decode", files=files)
        # 413 (payload too large) o 400 (corrupted) son aceptables
        self.assertIn(r.status_code, (413, 400))

    def test_blank_image_returns_qr_not_found(self):
        # Imagen blanca 200x200 sin QR → 422 QR_NOT_FOUND
        img = np.ones((200, 200, 3), dtype=np.uint8) * 255
        _, buf = cv2.imencode('.png', img)
        files = {"image": ("blank.png", buf.tobytes(), "image/png")}
        r = self.client.post("/api/v1/qr/decode", files=files)
        self.assertEqual(r.status_code, 422)
        body = r.json()
        self.assertEqual(body["detail"]["code"], "QR_NOT_FOUND")


if __name__ == "__main__":
    unittest.main()
