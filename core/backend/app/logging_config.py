"""
Centralized logging configuration for PaverBD.
Structured JSON logging for production, human-readable for development.
"""
import logging
import logging.handlers
import json
import sys
from datetime import datetime, timezone


class JSONFormatter(logging.Formatter):
    """Structured JSON log formatter for centralized log aggregation."""

    def format(self, record):
        log_entry = {
            "timestamp": datetime.now(timezone.utc).isoformat(),
            "level": record.levelname,
            "logger": record.name,
            "message": record.getMessage(),
            "module": record.module,
            "function": record.funcName,
            "line": record.lineno,
        }
        if record.exc_info and record.exc_info[0]:
            log_entry["exception"] = self.formatException(record.exc_info)
        return json.dumps(log_entry, ensure_ascii=False)


def setup_logging(debug: bool = False, log_file: str = "paverbd.log"):
    """Configure application-wide logging."""
    root = logging.getLogger()
    root.setLevel(logging.DEBUG if debug else logging.INFO)

    # Forzar UTF-8 en stdout/stderr: Windows usa cp1252 por defecto y los mensajes
    # con caracteres como '→' provocaban UnicodeEncodeError en el StreamHandler
    # ("--- Logging error ---" en health_monitor). reconfigure() es seguro en 3.7+.
    for _stream in (sys.stdout, sys.stderr):
        try:
            _stream.reconfigure(encoding="utf-8", errors="replace")
        except Exception:
            pass

    # Clear existing handlers
    root.handlers.clear()

    # Console handler (human-readable in dev, JSON in prod)
    console = logging.StreamHandler(sys.stdout)
    if debug:
        console.setFormatter(logging.Formatter(
            "%(asctime)s [%(levelname)s] %(name)s: %(message)s",
            datefmt="%H:%M:%S"
        ))
    else:
        console.setFormatter(JSONFormatter())
    console.setLevel(logging.DEBUG if debug else logging.INFO)
    root.addHandler(console)

    # File handler with rotation (always JSON)
    file_handler = logging.handlers.RotatingFileHandler(
        log_file, maxBytes=50*1024*1024, backupCount=10, encoding="utf-8"
    )
    file_handler.setFormatter(JSONFormatter())
    file_handler.setLevel(logging.INFO)
    root.addHandler(file_handler)

    # Suppress noisy loggers
    logging.getLogger("uvicorn.access").setLevel(logging.WARNING)
    logging.getLogger("httpx").setLevel(logging.WARNING)

    return root
