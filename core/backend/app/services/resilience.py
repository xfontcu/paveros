"""
Circuit Breaker y mecanismos de resilencia para SQL Server y dependencias.
Previene cascadas de fallos cuando SQL Server cae o está saturado.
"""

import asyncio
import time
import logging
from enum import Enum
from functools import wraps
from datetime import datetime, timedelta
from typing import Callable, Any, Optional

logger = logging.getLogger(__name__)


class CircuitState(Enum):
    """Estados del circuit breaker."""
    CLOSED = "CLOSED"  # Funcionando normalmente
    OPEN = "OPEN"  # Falló demasiadas veces, rechaza requests
    HALF_OPEN = "HALF_OPEN"  # Intentando recuperarse


class CircuitBreakerSQL:
    """
    Circuit breaker para conexiones SQL Server.

    Patrón:
    - CLOSED (normal) -> falla N veces -> OPEN (rechaza rápido)
    - OPEN -> espera timeout -> HALF_OPEN (prueba conexión)
    - HALF_OPEN -> éxito -> CLOSED, o falla -> OPEN
    """

    def __init__(
        self,
        name: str = "SQL",
        failure_threshold: int = 5,
        recovery_timeout: int = 60,
        expected_exception: Exception = Exception
    ):
        self.name = name
        self.failure_threshold = failure_threshold
        self.recovery_timeout = recovery_timeout
        self.expected_exception = expected_exception

        self.failures = 0
        self.last_failure_time: Optional[datetime] = None
        self.state = CircuitState.CLOSED
        self.success_count = 0

    def call(self, func: Callable, *args: Any, **kwargs: Any) -> Any:
        """
        Ejecuta una función con lógica de circuit breaker.

        Args:
            func: Función a ejecutar
            *args, **kwargs: Argumentos para func

        Returns:
            Resultado de func

        Raises:
            Exception: Si circuit está OPEN o func falla
        """
        if self.state == CircuitState.OPEN:
            # Verificar si timeout de recuperación ha pasado
            elapsed = (datetime.now() - self.last_failure_time).total_seconds()
            if elapsed > self.recovery_timeout:
                logger.info(
                    f"[{self.name}] CircuitBreaker pasando a HALF_OPEN "
                    f"(timeout={self.recovery_timeout}s)"
                )
                self.state = CircuitState.HALF_OPEN
                self.success_count = 0
            else:
                logger.warning(
                    f"[{self.name}] CircuitBreaker OPEN - rechazando request "
                    f"({int(elapsed)}s / {self.recovery_timeout}s)"
                )
                raise Exception(
                    f"{self.name} temporarily unavailable (circuit open)"
                )

        try:
            result = func(*args, **kwargs)

            # Si estábamos en HALF_OPEN y funciona, volver a CLOSED
            if self.state == CircuitState.HALF_OPEN:
                self.success_count += 1
                if self.success_count >= 2:
                    logger.info(f"[{self.name}] CircuitBreaker restaurado a CLOSED")
                    self.state = CircuitState.CLOSED
                    self.failures = 0

            return result

        except self.expected_exception as e:
            # Registrar fallo
            self.failures += 1
            self.last_failure_time = datetime.now()

            # Si hemos superado el threshold, abrir el circuit
            if self.failures >= self.failure_threshold:
                if self.state != CircuitState.OPEN:
                    logger.error(
                        f"[{self.name}] CircuitBreaker ABIERTO "
                        f"({self.failures} fallos, threshold={self.failure_threshold})"
                    )
                self.state = CircuitState.OPEN

            # Si estábamos en HALF_OPEN, volvemos a OPEN
            if self.state == CircuitState.HALF_OPEN:
                logger.warning(f"[{self.name}] CircuitBreaker regresó a OPEN (falló en recovery)")
                self.state = CircuitState.OPEN

            logger.error(
                f"[{self.name}] Error (fallos={self.failures}, "
                f"state={self.state.value}): {type(e).__name__}: {str(e)[:100]}"
            )
            raise

    def reset(self):
        """Reset manual del circuit breaker (post-incident)."""
        logger.info(f"[{self.name}] CircuitBreaker reset manual")
        self.state = CircuitState.CLOSED
        self.failures = 0
        self.last_failure_time = None
        self.success_count = 0

    def get_status(self) -> dict:
        """Retorna status actual del circuit."""
        return {
            "name": self.name,
            "state": self.state.value,
            "failures": self.failures,
            "threshold": self.failure_threshold,
            "last_failure": self.last_failure_time.isoformat() if self.last_failure_time else None,
        }


class DeadLetterQueue:
    """
    Cola de "letra muerta" para eventos que fallan múltiples veces.
    Registra eventos problemáticos para análisis posterior sin bloquear el flujo.
    """

    def __init__(self, db_connection, max_retries: int = 5):
        self.db = db_connection
        self.max_retries = max_retries

    def should_move_to_dead_letter(self, event_id: str, retry_count: int) -> bool:
        """Determina si un evento debe moverse a dead-letter queue."""
        return retry_count >= self.max_retries

    def record_dead_letter_event(
        self,
        event_id: str,
        event_type: str,
        error_message: str,
        retry_count: int
    ):
        """
        Registra un evento que falló permanentemente.

        Args:
            event_id: ID del evento fallido
            event_type: Tipo de evento (ej: 'part_analyzed', 'quality_check')
            error_message: Mensaje del último error
            retry_count: Número de reintentos realizados
        """
        try:
            query = """
            INSERT INTO nexus.dead_letter_queue
                (event_id, event_type, error_message, retry_count, recorded_at)
            VALUES (?, ?, ?, ?, GETDATE())
            """
            self.db.execute_query(query, [event_id, event_type, error_message[:500], retry_count])
            logger.error(
                f"Evento {event_id} (tipo={event_type}) movido a dead-letter "
                f"(retries={retry_count})"
            )
        except Exception as e:
            logger.error(f"Error registrando dead-letter: {e}")

    def get_dead_letter_events(self, limit: int = 100) -> list:
        """Obtiene eventos en dead-letter para análisis."""
        try:
            query = """
            SELECT TOP ?
                event_id, event_type, error_message, retry_count, recorded_at
            FROM nexus.dead_letter_queue
            ORDER BY recorded_at DESC
            """
            rows = self.db.fetch(query, [limit])
            return rows
        except Exception as e:
            logger.error(f"Error leyendo dead-letter: {e}")
            return []


class HealthChecker:
    """Verifica salud de dependencias críticas."""

    def __init__(self, db_connection):
        self.db = db_connection

    def check_database(self) -> dict:
        """Verifica conexión a SQL Server."""
        try:
            result = self.db.fetch("SELECT 1 AS ok")
            return {
                "status": "ok",
                "database": "SQL Server",
                "response_time_ms": 0
            }
        except Exception as e:
            return {
                "status": "error",
                "database": "SQL Server",
                "error": str(e)[:100]
            }

    def check_tempdb_space(self) -> dict:
        """Verifica espacio disponible en TempDB."""
        try:
            query = """
            SELECT
                CAST(SUM(size) / 128.0 AS NUMERIC(10,2)) AS total_mb,
                CAST(SUM(FILEPROPERTY(name, 'SpaceUsed')) / 128.0 AS NUMERIC(10,2)) AS used_mb
            FROM tempdb.dbo.sysfiles
            """
            row = self.db.fetch(query)
            if row:
                used_mb = row[0][1]
                total_mb = row[0][0]
                pct_used = (used_mb / total_mb * 100) if total_mb > 0 else 0

                status = "ok" if pct_used < 80 else "warning" if pct_used < 95 else "critical"

                return {
                    "status": status,
                    "tempdb_used_mb": used_mb,
                    "tempdb_total_mb": total_mb,
                    "tempdb_pct_used": round(pct_used, 1)
                }
        except Exception as e:
            return {
                "status": "error",
                "error": str(e)[:100]
            }

        return {"status": "unknown"}

    def check_transaction_log(self) -> dict:
        """Verifica uso del transaction log."""
        try:
            query = """
            SELECT
                name,
                CAST(size * 8 / 1024.0 AS NUMERIC(10,2)) AS size_mb,
                CAST(FILEPROPERTY(name, 'SpaceUsed') * 8 / 1024.0 AS NUMERIC(10,2)) AS used_mb
            FROM sys.database_files
            WHERE type_desc = 'LOG'
            """
            rows = self.db.fetch(query)
            if rows:
                used_mb = rows[0][2]
                size_mb = rows[0][1]
                pct_used = (used_mb / size_mb * 100) if size_mb > 0 else 0

                status = "ok" if pct_used < 80 else "warning" if pct_used < 95 else "critical"

                return {
                    "status": status,
                    "log_size_mb": size_mb,
                    "log_used_mb": used_mb,
                    "log_pct_used": round(pct_used, 1)
                }
        except Exception as e:
            return {
                "status": "error",
                "error": str(e)[:100]
            }

        return {"status": "unknown"}

    def check_connection_pool(self, db_pool) -> dict:
        """Verifica estado del connection pool."""
        try:
            return {
                "status": "ok",
                "pool_size": getattr(db_pool, 'size', lambda: 0)(),
                "pool_checked_out": getattr(db_pool, 'checked_out', lambda: 0)(),
                "pool_available": getattr(db_pool, 'checkedin', lambda: 0)()
            }
        except Exception as e:
            return {
                "status": "error",
                "error": str(e)[:100]
            }

    def get_all_checks(self, db_pool=None) -> dict:
        """Ejecuta todos los health checks."""
        return {
            "database": self.check_database(),
            "tempdb": self.check_tempdb_space(),
            "transaction_log": self.check_transaction_log(),
            "connection_pool": self.check_connection_pool(db_pool) if db_pool else {"status": "skipped"}
        }


def with_circuit_breaker(circuit: CircuitBreakerSQL):
    """Decorador para envolver funciones con circuit breaker."""
    def decorator(func: Callable) -> Callable:
        @wraps(func)
        async def async_wrapper(*args, **kwargs):
            return await circuit.call(lambda: func(*args, **kwargs))

        @wraps(func)
        def sync_wrapper(*args, **kwargs):
            return circuit.call(func, *args, **kwargs)

        # Retornar versión síncrona o asíncrona según func
        if asyncio.iscoroutinefunction(func):
            return async_wrapper
        return sync_wrapper

    return decorator


# Instancia global de circuit breaker para SQL
sql_circuit_breaker = CircuitBreakerSQL(
    name="SQL Server",
    failure_threshold=5,
    recovery_timeout=60
)

# Instancia global para dead-letter queue
dead_letter_queue: Optional[DeadLetterQueue] = None

# Instancia global para health checks
health_checker: Optional[HealthChecker] = None


def init_resilience(db_connection):
    """Inicializa servicios de resilencia con la conexión BD."""
    global dead_letter_queue, health_checker

    # Crear tabla dead_letter_queue si no existe
    try:
        create_table_query = """
        IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES
                       WHERE TABLE_SCHEMA = 'nexus' AND TABLE_NAME = 'dead_letter_queue')
        BEGIN
            CREATE TABLE nexus.dead_letter_queue (
                id BIGINT PRIMARY KEY IDENTITY(1,1),
                event_id NVARCHAR(MAX) NOT NULL,
                event_type NVARCHAR(100) NOT NULL,
                error_message NVARCHAR(MAX),
                retry_count INT DEFAULT 0,
                recorded_at DATETIME2 DEFAULT GETDATE(),
                INDEX IX_dlq_type (event_type),
                INDEX IX_dlq_date (recorded_at DESC)
            )
        END
        """
        db_connection.execute_non_query(create_table_query)
        logger.info("Dead-letter queue table verificada")
    except Exception as e:
        logger.warning(f"Error creando dead-letter queue: {e}")

    dead_letter_queue = DeadLetterQueue(db_connection)
    health_checker = HealthChecker(db_connection)
    logger.info("Resilencia inicializada (circuit breaker + dead-letter queue + health checks)")
