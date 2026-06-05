"""
Biometric Encryption V2 - Secure implementation with random IV.

GDPR Compliance: Art. 9 - Biometric data processing
"""

import os
import logging
import base64
from typing import Tuple, Optional
from datetime import datetime
from cryptography.hazmat.primitives.ciphers.aead import AESGCM
from cryptography.hazmat.primitives.kdf.pbkdf2 import PBKDF2
from cryptography.hazmat.primitives import hashes
from cryptography.hazmat.backends import default_backend


logger = logging.getLogger(__name__)
audit_logger = logging.getLogger("biometric_audit")


class BiometricEncryptionV2:
    """
    Secure biometric encryption with random IV per encryption.
    
    GDPR Art. 9 Compliance:
    - Per-record random IV prevents deterministic ciphertexts
    - AES-256-GCM provides confidentiality + authenticity
    - Key derivation uses strong PBKDF2 parameters
    - Audit trail maintained for access/decryption events
    """

    IV_SIZE = 16
    TAG_SIZE = 16
    KEY_SALT_SIZE = 16
    PBKDF2_ITERATIONS = 100000
    MASTER_KEY_ENV = "BIOMETRIC_MASTER_KEY"
    CURRENT_KEY_VERSION = 1

    def __init__(self, master_key: Optional[bytes] = None):
        if master_key is None:
            env_key = os.getenv(self.MASTER_KEY_ENV)
            if not env_key:
                raise ValueError(f"Master key not provided")
            try:
                master_key = base64.b64decode(env_key)
            except Exception as e:
                raise ValueError(f"Failed to decode: {e}")

        if len(master_key) != 32:
            raise RuntimeError(f"Master key must be 32 bytes")

        self._master_key = master_key

    def _derive_key(
        self,
        empleado_id: int,
        salt: Optional[bytes] = None
    ) -> Tuple[bytes, bytes]:
        if salt is None:
            salt = os.urandom(self.KEY_SALT_SIZE)

        info = f"{empleado_id}:{self.CURRENT_KEY_VERSION}".encode("utf-8")

        kdf = PBKDF2(
            algorithm=hashes.SHA256(),
            length=32,
            salt=salt,
            iterations=self.PBKDF2_ITERATIONS,
            backend=default_backend()
        )

        derived_key = kdf.derive(self._master_key + info)
        return derived_key, salt

    def encrypt(self, template: bytes, empleado_id: int) -> Tuple[str, str, str]:
        if not template:
            raise ValueError("Biometric template cannot be empty")

        try:
            iv = os.urandom(self.IV_SIZE)
            derived_key, salt = self._derive_key(empleado_id)
            cipher = AESGCM(derived_key)
            aad = f"{empleado_id}:{self.CURRENT_KEY_VERSION}".encode("utf-8")
            ciphertext = cipher.encrypt(iv, template, aad)

            actual_ciphertext = ciphertext[:-self.TAG_SIZE]
            auth_tag = ciphertext[-self.TAG_SIZE:]

            ciphertext_b64 = base64.b64encode(actual_ciphertext).decode("utf-8")
            iv_b64 = base64.b64encode(iv).decode("utf-8")
            tag_b64 = base64.b64encode(auth_tag).decode("utf-8")

            audit_logger.info("Biometric encryption successful")
            return ciphertext_b64, iv_b64, tag_b64

        except Exception as e:
            audit_logger.error("Biometric encryption failed")
            raise RuntimeError(f"Encryption failed: {e}")

    def decrypt(
        self,
        ciphertext_b64: str,
        iv_b64: str,
        tag_b64: str,
        empleado_id: int,
        key_version: int = None
    ) -> bytes:
        if key_version is None:
            key_version = self.CURRENT_KEY_VERSION
            
        try:
            ciphertext = base64.b64decode(ciphertext_b64)
            iv = base64.b64decode(iv_b64)
            auth_tag = base64.b64decode(tag_b64)

            if len(iv) != self.IV_SIZE:
                raise ValueError(f"Invalid IV size: {len(iv)}")

            if len(auth_tag) != self.TAG_SIZE:
                raise ValueError(f"Invalid tag size: {len(auth_tag)}")

            derived_key, _ = self._derive_key(empleado_id)
            cipher = AESGCM(derived_key)
            ciphertext_with_tag = ciphertext + auth_tag

            aad = f"{empleado_id}:{key_version}".encode("utf-8")
            plaintext = cipher.decrypt(iv, ciphertext_with_tag, aad)

            audit_logger.info("Biometric decryption successful")
            return plaintext

        except Exception as e:
            if "authentication tag" in str(e).lower():
                audit_logger.warning("Decryption: authentication tag failed")
                raise RuntimeError("Authentication tag verification failed")
            audit_logger.error("Biometric decryption failed")
            raise RuntimeError(f"Decryption failed: {e}")

    def rotate_key(self, new_master_key: bytes) -> None:
        if len(new_master_key) != 32:
            raise RuntimeError(f"Master key must be 32 bytes")
        self._master_key = new_master_key

    def validate_key_version(self, stored_version: int) -> bool:
        return stored_version <= self.CURRENT_KEY_VERSION


def generate_master_key() -> str:
    key = os.urandom(32)
    return base64.b64encode(key).decode("utf-8")


def encrypt_template(
    template: bytes,
    empleado_id: int,
    master_key: Optional[bytes] = None
) -> Tuple[str, str, str]:
    engine = BiometricEncryptionV2(master_key)
    return engine.encrypt(template, empleado_id)


def decrypt_template(
    ciphertext_b64: str,
    iv_b64: str,
    tag_b64: str,
    empleado_id: int,
    master_key: Optional[bytes] = None
) -> bytes:
    engine = BiometricEncryptionV2(master_key)
    return engine.decrypt(ciphertext_b64, iv_b64, tag_b64, empleado_id)
