"""Tests para app/core/logging_json.py — formato Loki/ELK compatible."""
import json
import logging
import io


def test_json_formatter_basic():
    """Una línea de log debe ser JSON parsable con campos requeridos."""
    from app.core.logging_json import JsonFormatter
    formatter = JsonFormatter()
    record = logging.LogRecord(
        name="test", level=logging.INFO, pathname="test.py", lineno=10,
        msg="Hello %s", args=("world",), exc_info=None,
    )
    output = formatter.format(record)
    parsed = json.loads(output)
    assert parsed["level"] == "INFO"
    assert parsed["logger"] == "test"
    assert parsed["message"] == "Hello world"
    assert "@timestamp" in parsed
    assert "service" in parsed
    assert "env" in parsed


def test_json_formatter_exception():
    """Exceptions deben incluirse en el campo 'exception'."""
    from app.core.logging_json import JsonFormatter
    formatter = JsonFormatter()
    try:
        raise ValueError("test_error")
    except ValueError:
        import sys
        record = logging.LogRecord(
            name="t", level=logging.ERROR, pathname="t.py", lineno=1,
            msg="err", args=(), exc_info=sys.exc_info(),
        )
    output = formatter.format(record)
    parsed = json.loads(output)
    assert parsed["level"] == "ERROR"
    assert "exception" in parsed
    assert "ValueError" in parsed["exception"]
    assert "test_error" in parsed["exception"]


def test_json_formatter_extra_fields():
    """Campos extra pasados como extra={} deben serializarse."""
    from app.core.logging_json import JsonFormatter
    formatter = JsonFormatter()
    record = logging.LogRecord(
        name="t", level=logging.INFO, pathname="t.py", lineno=1,
        msg="m", args=(), exc_info=None,
    )
    # Simular log.info(..., extra={"user_id": "abc"})
    record.user_id = "abc-123"
    record.request_id = "req-456"
    output = formatter.format(record)
    parsed = json.loads(output)
    assert parsed["user_id"] == "abc-123"
    assert parsed["request_id"] == "req-456"


def test_json_formatter_non_serializable_extra():
    """Campos no serializables deben caer a repr() sin romper."""
    from app.core.logging_json import JsonFormatter
    formatter = JsonFormatter()
    record = logging.LogRecord(
        name="t", level=logging.INFO, pathname="t.py", lineno=1,
        msg="m", args=(), exc_info=None,
    )
    class NonSerializable:
        def __repr__(self): return "<NonSerializable>"
    record.weird = NonSerializable()
    output = formatter.format(record)
    parsed = json.loads(output)
    assert parsed["weird"] == "<NonSerializable>"
