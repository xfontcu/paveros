"""
PII Encryption Service for GDPR Article 32 Compliance.
"""

import os
import base64
import logging
from typing import Optional
from cryptography.hazmat.primitives.ciphers.aead import AESGCM
from cryptography.hazmat.primitives import hashes
from cryptography.hazmat.primitives.kdf.pbkdf2 import PBKDF2HMAC
from cryptography.hazmat.backends import default_backend

logger = logging.getLogger(__name__)
audit_logger = logging.getLogger("pii_audit")

audit_handler = logging.StreamHandler()
audit_handler.setFormatter(
    logging.Formatter(
        '%(asctime)s - PII_AUDIT - %(levelname)s - %(message)s',
        datefmt='%Y-%m-%d %H:%M:%S'
    )
)
audit_logger.addHandler(audit_handler)
audit_logger.setLevel(logging.INFO)


class PIIEncryptionError(Exception):
    """Exception for PII encryption/decryption failures."""
    pass


class PIIEncryptionService:
    """AES-256-GCM encryption service for PII data at-rest."""

    KEY_SIZE = 32
    IV_SIZE = 12
    TAG_SIZE = 16
    PBKDF2_ITERATIONS = 100000
    SALT_SIZE = 16

    def __init__(self, master_key: Optional[str] = None):
        """Initialize PIIEncryptionService with master key from environment."""
        key_source = master_key or os.environ.get("PII_ENCRYPTION_KEY")

        if not key_source:
            raise PIIEncryptionError(
                "PII_ENCRYPTION_KEY environment variable not set. "
                "Set PII_ENCRYPTION_KEY or pass master_key parameter."
            )

        if len(key_source) < 32:
            raise PIIEncryptionError(
                f"PII_ENCRYPTION_KEY must be at least 32 characters (256 bits). "
                f"Current length: {len(key_source)}"
            )

        self._master_key = key_source.encode('utf-8')
        self._backend = default_backend()

        audit_logger.info(
            f"PIIEncryptionService initialized with {len(key_source)} char key"
        )

    def _derive_key(self, salt: bytes) -> bytes:
        """Derive a 256-bit encryption key from master key using PBKDF2."""
        kdf = PBKDF2HMAC(
            algorithm=hashes.SHA256(),
            length=self.KEY_SIZE,
            salt=salt,
            iterations=self.PBKDF2_ITERATIONS,
            backend=self._backend
        )
        return kdf.derive(self._master_key)

    def encrypt(self, plaintext: str) -> str:
        """Encrypt plaintext PII value using AES-256-GCM."""
        try:
            salt = os.urandom(self.SALT_SIZE)
            iv = os.urandom(self.IV_SIZE)
            derived_key = self._derive_key(salt)
            cipher = AESGCM(derived_key)
            ciphertext = cipher.encrypt(iv, plaintext.encode('utf-8'), None)
            encrypted_data = salt + iv + ciphertext
            encoded = base64.b64encode(encrypted_data).decode('utf-8')

            audit_logger.info(
                f"PII encrypted - type: str, "
                f"output_length: {len(encoded)}, "
                f"salt_rounds: {self.PBKDF2_ITERATIONS}"
            )

            return encoded

        except Exception as e:
            error_msg = f"Encryption failed: {str(e)}"
            logger.error(error_msg)
            raise PIIEncryptionError(error_msg) from e

    def decrypt(self, encrypted: str) -> str:
        """Decrypt AES-256-GCM encrypted PII value."""
        try:
            encrypted_data = base64.b64decode(encrypted)
            salt = encrypted_data[:self.SALT_SIZE]
            iv = encrypted_data[self.SALT_SIZE:self.SALT_SIZE + self.IV_SIZE]
            ciphertext_with_tag = encrypted_data[self.SALT_SIZE + self.IV_SIZE:]

            derived_key = self._derive_key(salt)
            cipher = AESGCM(derived_key)
            plaintext = cipher.decrypt(iv, ciphertext_with_tag, None)

            audit_logger.info(
                f"PII decrypted - type: str, "
                f"input_length: {len(encrypted)}"
            )

            return plaintext.decode('utf-8')

        except Exception as e:
            if "tag" in str(e).lower():
                error_msg = (
                    "Decryption failed: GCM tag verification failed. "
                    "Data may have been tampered with (GDPR Article 32 breach)."
                )
                audit_logger.warning(error_msg)
                raise PIIEncryptionError(error_msg) from e

            error_msg = f"Decryption failed: {str(e)}"
            logger.error(error_msg)
            raise PIIEncryptionError(error_msg) from e


_pii_service: Optional[PIIEncryptionService] = None


def get_encryption_service() -> PIIEncryptionService:
    """Get or create global PIIEncryptionService instance."""
    global _pii_service

    if _pii_service is None:
        _pii_service = PIIEncryptionService()

    return _pii_service


def encrypt_dni(dni: str) -> str:
    """Encrypt DNI (Spanish National ID) field."""
    service = get_encryption_service()
    return service.encrypt(dni)


def decrypt_dni(encrypted_dni: str) -> str:
    """Decrypt DNI field."""
    service = get_encryption_service()
    return service.decrypt(encrypted_dni)


def encrypt_email(email: str) -> str:
    """Encrypt email address field."""
    service = get_encryption_service()
    return service.encrypt(email)


def decrypt_email(encrypted_email: str) -> str:
    """Decrypt email field."""
    service = get_encryption_service()
    return service.decrypt(encrypted_email)


def encrypt_salario(salario: float) -> str:
    """Encrypt salary/financial information field."""
    service = get_encryption_service()
    salario_str = str(salario)
    return service.encrypt(salario_str)


def decrypt_salario(encrypted_salario: str) -> float:
    """Decrypt salary field and convert back to decimal."""
    service = get_encryption_service()
    salario_str = service.decrypt(encrypted_salario)
    try:
        return float(salario_str)
    except ValueError as e:
        raise PIIEncryptionError(
            f"Decrypted salary value is not a valid number: {salario_str}"
        ) from e


def encrypt_user_pii(dni: Optional[str], email: Optional[str],
                     salario: Optional[float]) -> dict:
    """Encrypt all PII fields for a user in one operation."""
    result = {
        'dni_encrypted': None,
        'email_encrypted': None,
        'salario_encrypted': None
    }

    try:
        if dni:
            result['dni_encrypted'] = encrypt_dni(dni)
        if email:
            result['email_encrypted'] = encrypt_email(email)
        if salario is not None:
            result['salario_encrypted'] = encrypt_salario(salario)

        audit_logger.info(
            f"Batch PII encryption completed - "
            f"fields: {sum(1 for v in result.values() if v)}"
        )

        return result

    except PIIEncryptionError as e:
        audit_logger.error(f"Batch encryption failed: {str(e)}")
        raise


def decrypt_user_pii(dni_encrypted: Optional[str],
                     email_encrypted: Optional[str],
                     salario_encrypted: Optional[str]) -> dict:
    """Decrypt all PII fields for a user in one operation."""
    result = {
        'dni': None,
        'email': None,
        'salario': None
    }

    try:
        if dni_encrypted:
            result['dni'] = decrypt_dni(dni_encrypted)
        if email_encrypted:
            result['email'] = decrypt_email(email_encrypted)
        if salario_encrypted:
            result['salario'] = decrypt_salario(salario_encrypted)

        audit_logger.info(
            f"Batch PII decryption completed - "
            f"fields: {sum(1 for v in result.values() if v)}"
        )

        return result

    except PIIEncryptionError as e:
        audit_logger.error(f"Batch decryption failed: {str(e)}")
        raise
