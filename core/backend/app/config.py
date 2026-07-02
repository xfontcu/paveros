"""
Configuración central de la aplicación PaverBD.
Usa pydantic-settings para cargar variables de entorno y valores por defecto.
"""

import os
import sys
import logging
from pathlib import Path
from pydantic_settings import BaseSettings
from pydantic import model_validator
from typing import List

logger = logging.getLogger(__name__)

# Raíz del monorepo (GrupoPaver\). config.py vive en:
#   <REPO_ROOT>\core\backend\app\config.py  -> parents[3] = <REPO_ROOT>
# Anclar aquí las rutas relativas las hace independientes del CWD del proceso
# (boot.ps1 / start.bat / NSSM pueden arrancar con CWD distintos).
REPO_ROOT = Path(__file__).resolve().parents[3]

def _resolve_repo_path(value: str) -> str:
    """Resuelve una ruta relativa contra REPO_ROOT; deja las absolutas intactas."""
    if not value:
        return value
    p = Path(value)
    if p.is_absolute():
        return str(p)
    return str((REPO_ROOT / p).resolve())

# Secreto por defecto inseguro — se detecta en startup para bloquear arranque
_INSECURE_DEFAULT_SECRET = "paver-omega-v27-secret-change-in-production"

def _read_env_environment() -> str:
    """Lee ENVIRONMENT desde os.environ o .env (sin depender de pydantic).

    SONNET FIX: Si no hay .env, asumir "development" en lugar de "production"
    para permitir startup sin secretos configurados en local.
    """
    env = os.environ.get("ENVIRONMENT")
    if env:
        return env
    env_file = Path(__file__).parent.parent / ".env"
    if env_file.exists():
        for line in env_file.read_text(encoding="utf-8").splitlines():
            line = line.strip()
            if line.startswith("ENVIRONMENT=") and not line.startswith("#"):
                return line.split("=", 1)[1].strip()
    # Fallback: Si no hay .env, asumir desarrollo local
    logger.warning(".env no encontrado, usando ENVIRONMENT=development (fallback)")
    return "development"


class Settings(BaseSettings):
    """Configuración de la aplicación cargada desde variables de entorno o .env."""

    # --- Base de datos SQL Server ---
    # SEC-01 DOME: En producción, configurar DB_USER y DB_PASSWORD con un
    # usuario operativo dedicado (ej: paverbd_app) en lugar de sa o Windows Auth.
    # Este usuario debe tener permisos mínimos necesarios (no db_owner).
    # Crear el login en SQL Server con:
    #   CREATE LOGIN paverbd_app WITH PASSWORD = '<strong_password>';
    #   CREATE USER paverbd_app FOR LOGIN paverbd_app;
    #   -- Asignar solo roles necesarios (db_datareader, db_datawriter, EXECUTE en SPs)
    # Configurar en .env: DB_USER=paverbd_app  DB_PASSWORD=<password>
    DB_SERVER: str = "localhost"
    DB_NAME: str = "PaverBD"
    DB_DRIVER: str = "{ODBC Driver 17 for SQL Server}"
    DB_USER: str = ""
    DB_PASSWORD: str = ""
    DB_QUERY_TIMEOUT: int = 30  # segundos por query
    DB_CONNECTION_TIMEOUT: int = 10  # segundos para conectar
    DB_POOL_MIN_SIZE: int = 20      # Aumentado de 10 (FIX #3)
    DB_POOL_MAX_SIZE: int = 80      # Aumentado de 50 (FIX #3)
    DB_POOL_OVERFLOW: int = 30      # Aumentado de 20 (FIX #3)

    # --- JWT ---
    JWT_SECRET: str = _INSECURE_DEFAULT_SECRET
    JWT_ALGORITHM: str = "HS256"
    JWT_EXPIRE_MINUTES: int = 480  # 8 horas — access token extendido, refresh token 7 días
    JWT_REFRESH_EXPIRE_DAYS: int = 7  # refresh token dura 7 dias (httpOnly cookie)
    JWT_REFRESH_MARGIN_MINUTES: int = 10  # margen para refresh antes de expirar

    # --- CORS ---
    CORS_ORIGINS: List[str] = [
        # Local development
        "http://localhost:3000",
        "http://127.0.0.1:3000",
        "http://localhost:3001",
        "http://127.0.0.1:3001",
        "http://localhost:5173",
        "http://127.0.0.1:5173",
        # Server hostname
        "http://PAVER-TEC-6:3000",
        "http://PAVER-TEC-6:3001",
        "http://PAVER-TEC-6:5173",
        "http://PAVER-TEC-6:8002",
        # Server IP (192.168.0.62)
        "http://192.168.0.62:3000",
        "http://192.168.0.62:3001",
        "http://192.168.0.62:5173",
        "http://192.168.0.62:8002",
        # HTTPS (nginx reverse proxy)
        "https://localhost",
        "https://PAVER-TEC-6",
        "https://127.0.0.1",
        # Production domain
        "https://paverbd.paver.es",
    ]

    # --- Costes operativos ---
    LABOR_RATE_EUR_HOUR: float = 35.0

    # --- SMTP Notificaciones ---
    SMTP_ENABLED: bool = False
    SMTP_HOST: str = "smtp.gmail.com"
    SMTP_PORT: int = 587
    SMTP_USER: str = ""
    SMTP_PASSWORD: str = ""
    SMTP_FROM: str = "noreply@paverbd.com"
    ALERT_RECIPIENTS: str = ""  # CSV de emails: "admin@paver.com,super@paver.com"

    # --- Logging ---
    LOG_LEVEL: str = "INFO"
    LOG_FILE: str = "paverbd.log"

    # --- Almacenamiento de archivos ---
    # SEC-FIX-2026-04-23: Definiciones consolidadas (antes duplicadas en líneas 107-109 y 130-132)
    # Los valores reales están en la sección "Almacenamiento centralizado" más abajo.
    MODELS_3D_DIR: str = "3d-models"
    ALLOWED_3D_FORMATS: List[str] = [".wkf", ".stl", ".step", ".stp"]

    # --- Gestion Documental ---
    DOCUMENTS_DIR: str = "documents"
    MAX_DOCUMENT_SIZE_MB: int = 500

    # --- VISI CAD/CAM File Watcher ---
    VISI_WATCH_PATH: str = "./storage/visi/projects"
    VISI_STORAGE_ROOT: str = "./storage/visi"
    VISI_MAX_IMAGE_SIZE_MB: int = 50
    VISI_STRIP_DESIGNS_PATH: str = "./storage/visi/strip_designs"

    # --- VISI Hexagon Engine Integration ---
    VISI_ROOT: str = r"C:\Hexagon\VISI2025.2"
    VISI_BATCH_CONVERTER: str = r"C:\Hexagon\VISI2025.2\Bin64\BatchConverter.exe"
    VISI_BATCH_CONVERTER_TIMEOUT: int = 180  # seconds
    VISI_BRIDGE_API_KEY: str = ""  # API key para autenticación del bridge macro (OBLIGATORIO en producción)
    PROMETHEUS_API_KEY: str = ""  # API key para Prometheus metrics endpoint (OBLIGATORIO en producción)

    # --- Almacenamiento centralizado de archivos ---
    # Default relativo al repo; override en .env con STORAGE_ROOT=<ruta absoluta>.
    # Se ancla a REPO_ROOT en validate_production_secrets si es relativo.
    STORAGE_ROOT: str = "./storage"
    DOCUMENTS_DIR: str = "documents"
    MAX_UPLOAD_SIZE_MB: int = 500
    MAX_UPLOADS_PENDING_APPROVAL: int = 100
    TEMP_UPLOADS_DIR: str = ".temp_uploads"

    # --- IoT ---
    IOT_API_KEY: str = ""  # OBLIGATORIO en producción

    # --- Demo Login Security ---
    DEMO_API_KEY: str = "Z8Hi9NGKU5R2xWlyspDLXc3bV1JEderP4vTM6kYquIOnwhjSBAma7QztC0oFfg"  # Default para desarrollo. En producción override via .env

    # --- MQTT Broker (Sprint 2) ---
    MQTT_BROKER_HOST: str = "mqtt.local"
    MQTT_BROKER_PORT: int = 1883
    MQTT_USER: str = ""
    MQTT_PASS: str = ""
    MQTT_DISABLED: bool = True  # True = modo dry-run (sin conexión real). Poner False en producción.

    # --- Workers background ---
    WORKERS_ENABLED: bool = True  # False = deshabilitar todos los workers (útil en debug/test). Env: WORKERS_ENABLED=false
    STT_WORKER_ENABLED: bool = False  # Speech-to-text worker (tabla speech.heard_audio debe existir)
    CLAUDE_SESSION_CAPTURE_ENABLED: bool = False  # Claude session capture worker (problemas con ai.conversations model_id NULL)

    # --- Redis (rate limiting distribuido + cache compartido) ---
    REDIS_URL: str = ""  # ej: redis://localhost:6379/0. Vacío => fallback in-memory
    REDIS_RATE_LIMIT_PREFIX: str = "rl:"
    REDIS_CACHE_TTL_SECONDS: int = 300

    # --- WebAuthn (FIDO2) ---
    WEBAUTHN_RP_ID: str = "localhost"  # En prod: paverbd.paver.es
    WEBAUTHN_RP_NAME: str = "PaverBD Industrial"
    WEBAUTHN_ORIGIN: str = "http://localhost:3001"
    WEBAUTHN_CHALLENGE_TTL_SECONDS: int = 120

    # --- OpenTelemetry tracing ---
    OTEL_ENABLED: bool = False
    OTEL_EXPORTER_ENDPOINT: str = "http://localhost:4318/v1/traces"
    OTEL_SERVICE_NAME: str = "paverbd-api"
    OTEL_SAMPLE_RATE: float = 0.1  # 10% sampling en prod

    # --- Logging estructurado JSON (Loki/ELK) ---
    LOG_JSON: bool = False  # True => JSON formatter, False => human readable

    # --- TLS / HTTPS ---
    HTTPS_ENABLED: bool = False  # Activar via .env: HTTPS_ENABLED=true
    CERT_FILE: str = "./certs/paverbd.pem"
    KEY_FILE: str = "./certs/paverbd.key"

    # --- Aplicación ---
    APP_TITLE: str = "PaverBD - API"
    APP_VERSION: str = "1.0.0"
    API_PREFIX: str = "/api/v1"
    DEBUG: bool = False
    ENVIRONMENT: str = "production"  # production | development | staging

    @model_validator(mode="after")
    def validate_production_secrets(self) -> "Settings":
        """Valida que los secretos sean seguros en producción.
        Se ejecuta DESPUÉS de cargar todos los campos (incluido .env).

        SONNET FIX: Raise exceptions en lugar de sys.exit(1) para permitir
        que startup_handler capture y loguee los errores correctamente.
        """
        env = self.ENVIRONMENT
        # JWT_SECRET
        if self.JWT_SECRET == _INSECURE_DEFAULT_SECRET:
            logger.critical(
                "JWT_SECRET usa el valor por defecto inseguro. "
                "Configura JWT_SECRET en .env con un secreto fuerte (>=64 chars)."
            )
            if env == "production":
                raise ValueError("JWT_SECRET es OBLIGATORIO en producción. Configura en .env.")
        if env == "production" and len(self.JWT_SECRET) < 64:
            logger.critical("JWT_SECRET demasiado corto para producción (<64 chars).")
            raise ValueError("JWT_SECRET debe tener >=64 caracteres en producción.")
        elif len(self.JWT_SECRET) < 32:
            logger.warning("JWT_SECRET es demasiado corto (<32 chars). Riesgo de fuerza bruta.")
        # IOT_API_KEY
        if env == "production" and not self.IOT_API_KEY:
            logger.critical("IOT_API_KEY es OBLIGATORIO en producción.")
            raise ValueError("IOT_API_KEY es OBLIGATORIO en .env para producción.")
        # Anclar rutas relativas al REPO_ROOT (independiente del CWD).
        self.VISI_WATCH_PATH = _resolve_repo_path(self.VISI_WATCH_PATH)
        self.VISI_STORAGE_ROOT = _resolve_repo_path(self.VISI_STORAGE_ROOT)
        self.VISI_STRIP_DESIGNS_PATH = _resolve_repo_path(self.VISI_STRIP_DESIGNS_PATH)
        self.STORAGE_ROOT = _resolve_repo_path(self.STORAGE_ROOT)
        self.CERT_FILE = _resolve_repo_path(self.CERT_FILE)
        self.KEY_FILE = _resolve_repo_path(self.KEY_FILE)
        return self

    def get_connection_string(self) -> str:
        """Construye la cadena de conexión pyodbc para SQL Server."""
        base = (
            f"DRIVER={self.DB_DRIVER};"
            f"SERVER={self.DB_SERVER};"
            f"DATABASE={self.DB_NAME};"
        )
        if self.DB_USER and self.DB_PASSWORD:
            base += f"UID={self.DB_USER};PWD={self.DB_PASSWORD};"
        else:
            base += "Trusted_Connection=yes;"
        base += f"Connection Timeout={self.DB_CONNECTION_TIMEOUT};"
        return base

    @property
    def is_production(self) -> bool:
        return self.ENVIRONMENT == "production"

    @property
    def is_development(self) -> bool:
        return self.ENVIRONMENT == "development"

    # Optimistic locking ADR-014 enforcement mode
    OPTIMISTIC_LOCK_ENFORCEMENT: str = "permissive"  # "strict" | "permissive"

    model_config = {
        "env_file": ".env",
        "env_file_encoding": "utf-8",
        "case_sensitive": True,
        "extra": "ignore",
    }


# Instancia global de configuración
settings = Settings()


def get_db_session():
    """Stub de compatibilidad: re-exporta get_db de app.database.
    Los módulos que importan get_db_session desde app.config siguen funcionando."""
    from app.database import get_db
    return get_db()
