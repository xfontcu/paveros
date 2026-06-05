"""Structured JSON logging para shipping a Loki/ELK.
Activar via LOG_JSON=true en .env. Formato compatible con Loki labels y Elastic Common Schema."""
from __future__ import annotations
import json
import logging
import sys
import time
import traceback
from typing import Any
from app.config import settings


class JsonFormatter(logging.Formatter):
    def format(self, record: logging.LogRecord) -> str:
        payload: dict[str, Any] = {
            "@timestamp": time.strftime("%Y-%m-%dT%H:%M:%S", time.gmtime(record.created))
                          + f".{int(record.msecs):03d}Z",
            "level": record.levelname,
            "logger": record.name,
            "message": record.getMessage(),
            "service": settings.OTEL_SERVICE_NAME,
            "env": settings.ENVIRONMENT,
        }
        if record.exc_info:
            payload["exception"] = "".join(traceback.format_exception(*record.exc_info))
        if record.stack_info:
            payload["stack"] = record.stack_info
        for k, v in record.__dict__.items():
            if k in ("args","asctime","created","exc_info","exc_text","filename","funcName",
                     "levelname","levelno","lineno","module","msecs","message","msg",
                     "name","pathname","process","processName","relativeCreated",
                     "stack_info","thread","threadName"):
                continue
            try:
                json.dumps(v)
                payload[k] = v
            except Exception:
                payload[k] = repr(v)
        return json.dumps(payload, ensure_ascii=False)


def setup_json_logging() -> bool:
    if not settings.LOG_JSON:
        return False
    root = logging.getLogger()
    for h in list(root.handlers):
        root.removeHandler(h)
    handler = logging.StreamHandler(sys.stdout)
    handler.setFormatter(JsonFormatter())
    root.addHandler(handler)
    root.setLevel(settings.LOG_LEVEL)
    logging.getLogger("uvicorn.access").handlers = [handler]
    return True
