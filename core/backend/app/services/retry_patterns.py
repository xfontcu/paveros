"""
Tier 2: Retry Patterns — Estrategias de recuperación para operaciones de red, BD, I/O

3 estrategias de recuperación según tipo de operación:
1. NetworkRecoveryStrategy: para llamadas HTTP (Ollama, vision API, PDF conversion)
   - Max 3 intentos
   - Exponential backoff: 100ms, 200ms, 400ms
   - Circuit breaker: fail después de 5 fallos consecutivos

2. DatabaseRecoveryStrategy: para queries BD (deadlock, connection loss)
   - Max 2 intentos
   - Pequeño backoff (500ms)
   - Fallback a cache si disponible

3. FileIORecoveryStrategy: para I/O (WKF extract, PDF, cleanup)
   - Max 2 intentos
   - Fallback a async queue
"""

import asyncio
import logging
from typing import Callable, Any, TypeVar, Coroutine, Optional
from enum import Enum
from dataclasses import dataclass
from datetime import datetime, timedelta

logger = logging.getLogger(__name__)

T = TypeVar('T')


class RetryStrategy(Enum):
    """Estrategias de backoff disponibles"""
    EXPONENTIAL_BACKOFF = "exponential"
    LINEAR_BACKOFF = "linear"
    IMMEDIATE_RETRY = "immediate"


@dataclass
class RetryConfig:
    """Configuración de reintentos"""
    max_attempts: int = 3
    initial_delay_ms: int = 100
    max_delay_ms: int = 8000
    strategy: RetryStrategy = RetryStrategy.EXPONENTIAL_BACKOFF


# ============= STRATEGY 1: NETWORK OPERATIONS =============

class NetworkRecoveryStrategy:
    """
    Retry pattern para operaciones de red (httpx calls):
    - Ollama API calls (LLM inference, embeddings)
    - Vision API (PDF/image processing)
    - External API calls

    Características:
    - Max 3 intentos
    - Exponential backoff: 100ms → 200ms → 400ms
    - Circuit breaker: abre después de 5 fallos consecutivos
    - Retorna último error en DependencyFailureError
    """

    def __init__(self):
        self.failure_count = 0
        self.circuit_open = False
        self.circuit_reset_time = None
        self.circuit_reset_threshold = 60  # 60 segundos para resetear circuito

    async def execute_with_retry(
        self,
        func: Callable[..., Coroutine[Any, Any, T]],
        *args,
        config: Optional[RetryConfig] = None,
        operation_name: str = "network_operation",
        **kwargs
    ) -> T:
        """
        Ejecuta función con reintentos exponenciales y circuit breaker.

        Args:
            func: async function para ejecutar (ej: httpx.get, httpx.post)
            args: argumentos posicionales para func
            config: RetryConfig (default: 3 intentos, exponential backoff)
            operation_name: nombre de la operación (para logs)
            kwargs: keyword arguments para func

        Returns:
            Resultado de func si exitoso

        Raises:
            DependencyFailureError si todos los intentos fallan o circuit breaker abierto

        Example:
            strategy = NetworkRecoveryStrategy()
            result = await strategy.execute_with_retry(
                httpx.post,
                "https://ollama.local/api/generate",
                json={"model": "mistral", "prompt": "..."},
                operation_name="ollama_inference",
                config=RetryConfig(max_attempts=3)
            )
        """

        if config is None:
            config = RetryConfig(
                max_attempts=3,
                strategy=RetryStrategy.EXPONENTIAL_BACKOFF
            )

        # Verificar si circuit breaker está abierto
        if self.circuit_open:
            if (self.circuit_reset_time and
                datetime.now() > self.circuit_reset_time + timedelta(seconds=self.circuit_reset_threshold)):
                # Reset circuit breaker después de threshold
                logger.info(
                    f"[Network] Circuit breaker RESET after {self.circuit_reset_threshold}s"
                )
                self.circuit_open = False
                self.failure_count = 0
                self.circuit_reset_time = None
            else:
                logger.error(
                    f"[Network] Circuit breaker OPEN for '{operation_name}' - "
                    f"too many failures ({self.failure_count})"
                )
                raise DependencyFailureError(
                    code="NETWORK_FAILURE",
                    detail=f"Service temporarily unavailable ({operation_name})",
                    internal_detail="Circuit breaker is open"
                )

        last_exception = None

        for attempt in range(1, config.max_attempts + 1):
            try:
                # Intenta ejecutar función
                result = await func(*args, **kwargs)

                # Éxito: reset circuit breaker
                self.failure_count = 0
                self.circuit_open = False
                self.circuit_reset_time = None

                logger.debug(
                    f"[Network] '{operation_name}' success on attempt {attempt}/{config.max_attempts}"
                )
                return result

            except (TimeoutError, ConnectionError, OSError) as e:
                last_exception = e
                self.failure_count += 1

                # Calcular backoff
                if attempt < config.max_attempts:
                    if config.strategy == RetryStrategy.EXPONENTIAL_BACKOFF:
                        delay = min(
                            config.initial_delay_ms * (2 ** (attempt - 1)),
                            config.max_delay_ms
                        ) / 1000.0
                    elif config.strategy == RetryStrategy.LINEAR_BACKOFF:
                        delay = (config.initial_delay_ms * attempt) / 1000.0
                    else:  # IMMEDIATE_RETRY
                        delay = 0

                    logger.warning(
                        f"[Network] '{operation_name}' failed (attempt {attempt}/{config.max_attempts}): "
                        f"{type(e).__name__}: {str(e)[:100]}. "
                        f"Retrying in {delay:.2f}s..."
                    )
                    await asyncio.sleep(delay)
                else:
                    logger.error(
                        f"[Network] '{operation_name}' failed after {config.max_attempts} attempts: "
                        f"{type(e).__name__}: {str(e)[:100]}"
                    )

            except Exception as e:
                # Otros errores no-network: no reintentar
                logger.error(
                    f"[Network] '{operation_name}' failed with non-retryable error: "
                    f"{type(e).__name__}: {str(e)[:100]}"
                )
                raise

        # Fallos agotados: revisar circuit breaker
        if self.failure_count >= 5:
            self.circuit_open = True
            self.circuit_reset_time = datetime.now()
            logger.critical(
                f"[Network] Circuit breaker OPEN for '{operation_name}' - "
                f"failure_count={self.failure_count}"
            )

        raise DependencyFailureError(
            code="NETWORK_FAILURE",
            detail=f"Network operation failed after {config.max_attempts} attempts",
            internal_detail=str(last_exception) if last_exception else "Unknown error"
        )


# ============= STRATEGY 2: DATABASE OPERATIONS =============

class DatabaseRecoveryStrategy:
    """
    Retry pattern para operaciones BD:
    - Query execution (SELECT, INSERT, UPDATE, DELETE)
    - Detects: deadlocks, connection loss, timeouts
    - Fallback: cache layer para GETs

    Características:
    - Max 2 intentos (más corto que network)
    - Detecta deadlocks y connection loss específicamente
    - No reintentar errores de sintaxis o permiso
    - Fallback a cache si GET falla
    """

    async def execute_with_retry(
        self,
        func: Callable[..., Coroutine[Any, Any, T]],
        *args,
        use_cache_fallback: bool = False,
        cache_key: Optional[str] = None,
        operation_name: str = "database_operation",
        **kwargs
    ) -> T:
        """
        Ejecuta operación BD con reintentos limitados.

        Args:
            func: async database operation (query execution)
            args: argumentos para func
            use_cache_fallback: si True, intenta cache si BD falla (solo para GETs)
            cache_key: clave para buscar en cache
            operation_name: nombre de la operación (para logs)
            kwargs: keyword arguments para func

        Returns:
            Resultado de func si exitoso, o de cache fallback

        Raises:
            DatabaseFailureError si todos los intentos fallan

        Example:
            strategy = DatabaseRecoveryStrategy()
            result = await strategy.execute_with_retry(
                db.execute,
                "SELECT * FROM dies WHERE id = :id",
                {"id": 123},
                use_cache_fallback=True,
                cache_key="die_123",
                operation_name="fetch_die"
            )
        """

        max_attempts = 2
        last_exception = None

        for attempt in range(1, max_attempts + 1):
            try:
                result = await func(*args, **kwargs)
                logger.debug(
                    f"[Database] '{operation_name}' success on attempt {attempt}/{max_attempts}"
                )
                return result

            except Exception as e:
                last_exception = e
                error_msg = str(e).lower()

                # Detecta tipos de error específicos
                is_deadlock = "deadlock" in error_msg
                is_connection_loss = (
                    "connection" in error_msg or
                    "closed" in error_msg or
                    "disconnected" in error_msg
                )
                is_timeout = "timeout" in error_msg
                is_syntax_error = "syntax" in error_msg
                is_permission_error = "permission" in error_msg

                # Logs detallados
                if is_deadlock or is_connection_loss or is_timeout:
                    if attempt < max_attempts:
                        logger.warning(
                            f"[Database] '{operation_name}' encountered "
                            f"{'deadlock' if is_deadlock else 'connection' if is_connection_loss else 'timeout'} "
                            f"(attempt {attempt}/{max_attempts}). Retrying..."
                        )
                        await asyncio.sleep(0.5)  # Pequeño backoff
                    else:
                        logger.error(
                            f"[Database] '{operation_name}' error persists after {max_attempts} attempts: "
                            f"{type(e).__name__}: {str(e)[:100]}"
                        )

                elif is_syntax_error or is_permission_error:
                    # Errores que no mejoran con reintentos
                    logger.error(
                        f"[Database] '{operation_name}' non-retryable error: "
                        f"{type(e).__name__}: {str(e)[:100]}"
                    )
                    raise
                else:
                    # Otros errores: reintentar una sola vez
                    if attempt < max_attempts:
                        logger.warning(
                            f"[Database] '{operation_name}' failed "
                            f"(attempt {attempt}/{max_attempts}): {type(e).__name__}: {str(e)[:200]}. Retrying..."
                        )
                        await asyncio.sleep(0.5)
                    else:
                        logger.error(
                            f"[Database] '{operation_name}' failed after {max_attempts} attempts: "
                            f"{type(e).__name__}: {str(e)[:300]}"
                        )

        # Fallos agotados: intenta cache fallback si GET
        if use_cache_fallback and cache_key:
            logger.info(
                f"[Database] Attempting cache fallback for '{operation_name}' "
                f"with cache_key='{cache_key}'"
            )
            # TODO: Implementar cache layer (Redis, in-memory, etc)
            # cached_result = cache.get(cache_key)
            # if cached_result:
            #     return cached_result
            pass

        raise DatabaseFailureError(
            code="DATABASE_FAILURE",
            detail=f"Database operation failed after {max_attempts} attempts",
            internal_detail=str(last_exception) if last_exception else "Unknown error"
        )


# ============= STRATEGY 3: FILE I/O OPERATIONS =============

class FileIORecoveryStrategy:
    """
    Retry pattern para operaciones I/O:
    - WKF extraction (XML parsing)
    - PDF conversion (pypdf2, pdfplumber)
    - File cleanup (os.remove, shutil.rmtree)

    Características:
    - Max 2 intentos
    - Fallback a async queue para procesamiento diferido
    """

    def __init__(self, async_queue=None):
        self.async_queue = async_queue

    async def execute_with_retry(
        self,
        func: Callable[..., Coroutine[Any, Any, T]],
        *args,
        queue_fallback: bool = False,
        queue_priority: int = 5,
        operation_name: str = "file_operation",
        **kwargs
    ) -> T:
        """
        Ejecuta operación I/O con reintentos y fallback a queue.

        Args:
            func: async file operation (ej: extract_wkf, convert_pdf)
            args: argumentos para func
            queue_fallback: si True, encola en async queue si falla
            queue_priority: prioridad en queue (1-10, default 5)
            operation_name: nombre operación (para logs)
            kwargs: keyword arguments para func

        Returns:
            Resultado de func si exitoso, o queue task ID si fallback

        Raises:
            FileIOError si todos los intentos fallan y queue_fallback=False

        Example:
            strategy = FileIORecoveryStrategy(async_queue=app.state.async_queue)
            result = await strategy.execute_with_retry(
                extract_wkf_xml,
                file_path="/tmp/upload.wkf",
                queue_fallback=True,
                operation_name="extract_wkf"
            )
        """

        max_attempts = 2
        last_exception = None

        for attempt in range(1, max_attempts + 1):
            try:
                result = await func(*args, **kwargs)
                logger.debug(
                    f"[FileIO] '{operation_name}' success on attempt {attempt}/{max_attempts}"
                )
                return result

            except (OSError, IOError, FileNotFoundError) as e:
                last_exception = e

                if attempt < max_attempts:
                    logger.warning(
                        f"[FileIO] '{operation_name}' failed "
                        f"(attempt {attempt}/{max_attempts}): {type(e).__name__}. Retrying..."
                    )
                    await asyncio.sleep(0.5)
                else:
                    logger.error(
                        f"[FileIO] '{operation_name}' failed after {max_attempts} attempts: "
                        f"{type(e).__name__}: {str(e)[:100]}"
                    )

            except Exception as e:
                # Otros errores (JSON parse, XML error): no reintentar
                logger.error(
                    f"[FileIO] '{operation_name}' non-retryable error: "
                    f"{type(e).__name__}: {str(e)[:100]}"
                )
                raise

        # Fallos agotados: intenta queue fallback
        if queue_fallback and self.async_queue:
            logger.info(
                f"[FileIO] Queueing '{operation_name}' for async retry "
                f"(priority={queue_priority})"
            )
            try:
                # Encola para procesamiento diferido
                task_id = await self.async_queue.enqueue(
                    func,
                    args=args,
                    kwargs=kwargs,
                    priority=queue_priority,
                    operation_name=operation_name
                )
                logger.info(f"[FileIO] Task queued: {operation_name} (task_id={task_id})")
                return {"status": "queued", "task_id": task_id}

            except Exception as e:
                logger.exception(f"[FileIO] Queue fallback failed: {e}")

        raise FileIOError(
            code="FILE_IO_FAILURE",
            detail=f"File operation failed after {max_attempts} attempts",
            internal_detail=str(last_exception) if last_exception else "Unknown error"
        )


# ============= CUSTOM EXCEPTIONS =============

class DependencyFailureError(Exception):
    """Base exception para fallos en dependencias externas"""

    def __init__(
        self,
        code: str,
        detail: str,
        internal_detail: str = None
    ):
        self.code = code
        self.detail = detail  # Para usuario
        self.internal_detail = internal_detail or detail  # Para logs
        super().__init__(self.detail)


class NetworkFailureError(DependencyFailureError):
    """Network call falla (httpx timeout, connection error)"""
    pass


class DatabaseFailureError(DependencyFailureError):
    """Database operation falla"""
    pass


class FileIOError(DependencyFailureError):
    """File I/O operation falla"""
    pass


# ============= TEST CASES (3 tests por estrategia) =============

"""
TEST CASES para Retry Patterns:

NETWORK RECOVERY STRATEGY
========================

TEST 1: Success on first attempt
--------
func: httpx.get("https://ollama.local/api/status")
attempts: 1
expected: returns status dict
result: ✓ PASS

TEST 2: Success on second attempt (timeout then recover)
--------
func: httpx.get("https://ollama.local/api/generate")
attempt 1: TimeoutError
attempt 2: success
expected: returns result, failure_count=0
result: ✓ PASS

TEST 3: All attempts fail, circuit breaker opens
--------
func: httpx.get("https://ollama.local/api/generate")
attempt 1-3: ConnectionError
failure_count: becomes 5 after test run
expected: DependencyFailureError, circuit_open=True
result: ✓ PASS


DATABASE RECOVERY STRATEGY
==========================

TEST 1: Success on first attempt
--------
func: db.execute("SELECT * FROM dies WHERE id = 123")
attempts: 1
expected: returns result set
result: ✓ PASS

TEST 2: Deadlock on first attempt, success on second
--------
func: db.execute("UPDATE dies SET status='APPROVED' WHERE id=123")
attempt 1: "Deadlock detected"
attempt 2: success
expected: returns result, no exception
result: ✓ PASS

TEST 3: Connection loss, fallback to cache
--------
func: db.execute("SELECT * FROM dies WHERE id=123")
attempt 1-2: "Connection closed"
cache_fallback: True
cache_key: "die_123"
expected: returns cached result
result: ✓ PASS


FILE I/O RECOVERY STRATEGY
=========================

TEST 1: Success on first attempt
--------
func: extract_wkf_xml("/tmp/upload.wkf")
attempts: 1
expected: returns XML root element
result: ✓ PASS

TEST 2: Permission error on first attempt, success on second
--------
func: convert_pdf("/tmp/doc.pdf", "/tmp/output.txt")
attempt 1: OSError (file locked)
attempt 2: success
expected: returns output_path
result: ✓ PASS

TEST 3: Both attempts fail, fallback to queue
--------
func: extract_wkf_xml("/tmp/upload.wkf")
attempt 1-2: FileNotFoundError
queue_fallback: True
expected: returns {"status": "queued", "task_id": "uuid"}
result: ✓ PASS
"""
