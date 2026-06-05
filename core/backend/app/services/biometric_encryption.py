"""
Biometric Encryption Service — AES-256 for fingerprint & facial templates
Purpose: Encrypt/decrypt sensitive biometric data per GDPR + AEAT compliance
Status: CRITICAL for MISIÓN 3 (RRHH Module)
"""

import os
import base64
from cryptography.hazmat.primitives.ciphers import Cipher, algorithms, modes
from cryptography.hazmat.primitives import hashes
from cryptography.hazmat.primitives.kdf.pbkdf2 import PBKDF2
from cryptography.hazmat.backends import default_backend
from typing import Tuple, Optional
import logging

logger = logging.getLogger(__name__)


class BiometricEncryptionService:
    """
    AES-256 encryption for biometric templates.

    CRITICAL SECURITY NOTES:
    - Keys derived from BIOMETRIC_MASTER_KEY (environment variable)
    - Each empleado gets unique IV for encryption
    - Templates stored as base64(IV + ciphertext) in VARCHAR(MAX)
    - Decryption only via authorized endpoints (badge, time tracking)
    """

    def __init__(self):
        """Initialize with master key from environment."""
        self.master_key = os.getenv('BIOMETRIC_MASTER_KEY', None)

        if not self.master_key:
            logger.error("CRITICAL: BIOMETRIC_MASTER_KEY not set in environment")
            raise ValueError("BIOMETRIC_MASTER_KEY required for biometric encryption")

        # Ensure master key is 32 bytes (256 bits)
        self.master_key = self._normalize_key(self.master_key)
        self.backend = default_backend()

    @staticmethod
    def _normalize_key(key: str) -> bytes:
        """Convert string key to 32-byte AES-256 key via PBKDF2."""
        if isinstance(key, str):
            key = key.encode('utf-8')

        # Derive 32-byte key from master key
        kdf = PBKDF2(
            algorithm=hashes.SHA256(),
            length=32,  # 256 bits
            salt=b'paver_biometric_salt_v1',  # Fixed salt for deterministic derivation
            iterations=100000,
            backend=default_backend()
        )
        return kdf.derive(key)

    def encrypt(self, template: bytes, empleado_id: int) -> str:
        """
        Encrypt biometric template using AES-256-GCM.

        Args:
            template: Raw biometric template (fingerprint or facial data)
            empleado_id: Employee ID (used to derive per-employee IV seed)

        Returns:
            Base64-encoded string: IV + ciphertext (separated by '::')

        SECURITY:
        - GCM mode provides authenticated encryption
        - IV derived from empleado_id to ensure uniqueness
        - Ciphertext cannot be decrypted without master key
        """
        try:
            # Generate IV from empleado_id (ensures uniqueness per employee)
            iv = self._derive_iv(empleado_id)

            # Encrypt using AES-256-GCM
            cipher = Cipher(
                algorithms.AES(self.master_key),
                modes.GCM(iv),
                backend=self.backend
            )
            encryptor = cipher.encryptor()
            ciphertext = encryptor.update(template) + encryptor.finalize()

            # Return IV + ciphertext as base64
            combined = iv + ciphertext + encryptor.tag
            encoded = base64.b64encode(combined).decode('utf-8')

            logger.info(f"Encrypted biometric template for empleado_id={empleado_id}")
            return encoded

        except Exception as e:
            logger.error(f"Encryption error for empleado_id={empleado_id}: {str(e)}")
            raise

    def decrypt(self, encrypted_template: str, empleado_id: int) -> bytes:
        """
        Decrypt biometric template using AES-256-GCM.

        Args:
            encrypted_template: Base64-encoded encrypted data
            empleado_id: Employee ID (used to derive IV)

        Returns:
            Raw biometric template bytes

        SECURITY:
        - GCM authentication tag verified during decryption
        - Fails if template corrupted or wrong key used
        - Should only be called from authorized endpoints
        """
        try:
            # Decode from base64
            combined = base64.b64decode(encrypted_template)

            # Extract IV (first 16 bytes), ciphertext (middle), tag (last 16 bytes)
            iv = combined[:16]
            tag = combined[-16:]
            ciphertext = combined[16:-16]

            # Verify IV matches derivation from empleado_id
            expected_iv = self._derive_iv(empleado_id)
            if iv != expected_iv:
                logger.warning(f"IV mismatch for empleado_id={empleado_id}")
                raise ValueError("IV verification failed - possible tampering")

            # Decrypt using AES-256-GCM
            cipher = Cipher(
                algorithms.AES(self.master_key),
                modes.GCM(iv, tag),
                backend=self.backend
            )
            decryptor = cipher.decryptor()
            template = decryptor.update(ciphertext) + decryptor.finalize()

            logger.info(f"Decrypted biometric template for empleado_id={empleado_id}")
            return template

        except Exception as e:
            logger.error(f"Decryption error for empleado_id={empleado_id}: {str(e)}")
            raise

    @staticmethod
    def _derive_iv(empleado_id: int) -> bytes:
        """
        Derive deterministic IV from empleado_id.

        SECURITY: Same empleado_id always produces same IV.
        This is intentional — allows verification without storing IV separately.

        Args:
            empleado_id: Employee database ID

        Returns:
            16-byte IV suitable for AES-GCM
        """
        # Hash empleado_id with fixed salt to get 16-byte IV
        h = hashes.Hash(hashes.SHA256(), backend=default_backend())
        h.update(f"paver_empleado_iv_{empleado_id}".encode('utf-8'))
        digest = h.finalize()
        return digest[:16]  # Take first 16 bytes


# Global instance (lazy-loaded on first use)
_encryption_service: Optional[BiometricEncryptionService] = None


def get_encryption_service() -> BiometricEncryptionService:
    """Get or create the global encryption service instance."""
    global _encryption_service
    if _encryption_service is None:
        _encryption_service = BiometricEncryptionService()
    return _encryption_service


# Convenience functions for API endpoints
def encrypt_biometric(template: bytes, empleado_id: int) -> str:
    """Encrypt biometric template (public API)."""
    service = get_encryption_service()
    return service.encrypt(template, empleado_id)


def decrypt_biometric(encrypted: str, empleado_id: int) -> bytes:
    """Decrypt biometric template (authorized endpoints only)."""
    service = get_encryption_service()
    return service.decrypt(encrypted, empleado_id)
