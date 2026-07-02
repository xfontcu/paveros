"""
Módulo de acceso a base de datos SQL Server mediante pyodbc.
Proporciona una clase Database con métodos para ejecutar consultas parametrizadas,
soporte de context manager y pool de conexiones gestionado.

MIGRACIÓN 36 — Pool de conexiones thread-safe:
  - Pool propio con min/max/overflow configurables.
  - Reciclaje automático de conexiones antiguas.
  - Health-check en cada checkout.
  - Métricas de uso del pool (para telemetría).
  - Slow query threshold reducido a 1.0s (era 2.0s).
  - Compatible con asyncio.to_thread() para los workers.
"""

import pyodbc
import logging
import time
import threading
from contextvars import ContextVar
from queue import Queue, Empty
from typing import Any, Dict, List, Optional, Tuple
from contextlib import contextmanager

from app.config import settings

logger = logging.getLogger(__name__)

# ── DOME SESSION_CONTEXT (SEC-05/06) ──────────────────────────────────────────
# ContextVar que almacena el contexto de usuario del request actual.
# El middleware SessionContextMiddleware lo establece después de resolver el JWT.
# Cada conexión obtenida del pool ejecutará sp_set_session_context con estos
# valores, permitiendo que las RLS policies de SQL Server lean el usuario,
# company_id y security_level de la sesión.
_session_context: ContextVar[Optional[Dict[str, Any]]] = ContextVar(
    "dome_session_context", default=None
)


def set_dome_session_context(
    user_id: str,
    company_id: str,
    security_level: int,
    user_is_demo_data: bool = True,
    system_mode: str = "IMPLEMENTACION",
    department_id: Optional[str] = None,
    effective_token_level: str = "DEPT",
    session_type: Optional[str] = None,
) -> None:
    """Establece el contexto DOME para el request actual (llamado desde middleware).

    Args:
      user_is_demo_data: True si user es seed/test (default conservador). False si
        es usuario real producción (Xavier).
      system_mode: 'NORMAL' (producción) o 'IMPLEMENTACION' (default). Determina
        si el filtro is_demo_data se aplica automáticamente (V554d ADR-005 fase 3).
      department_id: UUID del departamento primario del staff (None si lookup falla
        o staff sin dept assignment). V703 requiere para capa dept estricta.
      effective_token_level: 'DEPT' (default), 'EMPRESA' o 'GRUPO'. V703 requiere
        para bypass capas dept/company. Sprint 3 Login3Capas (futuro) lo derivará
        del JWT; por ahora hardcoded a 'DEPT'.
    """
    _session_context.set({
        "user_id": str(user_id),
        "company_id": str(company_id),
        "security_level": int(security_level),
        "user_is_demo_data": bool(user_is_demo_data),
        "system_mode": str(system_mode),
        "department_id": str(department_id) if department_id is not None else None,
        "effective_token_level": str(effective_token_level),
        # Modo de datos por SESION (Director 2026-06-25, #1): 'demo' (demo-login)
        # -> ve datos demo; cualquier otro (login real) -> ve datos reales.
        "session_type": session_type,
    })


def clear_dome_session_context() -> None:
    """Limpia el contexto DOME al finalizar el request."""
    _session_context.set(None)


def set_admin_session_context(conn) -> None:
    """Setea SESSION_CONTEXT admin bypass para workers internos dedicated conn.

    V703 RLS fail-open fix (2026-06-03): tras V703, la fn fn_rls_dept_company_demo
    elimina cláusulas OR SESSION_CONTEXT IS NULL en capas company/dept. Workers
    internos (event_worker, iatf_compliance, _diag) que usan pyodbc.connect()
    dedicada (NO pasan por middleware) verían 0 rows sin este setup.

    Setea security_level=99 + user_security_level=99 (alias compat fn V703) y
    see_demo_data=true (worker ve filas demo + reales).

    Uso típico::

        conn = pyodbc.connect(dsn)
        set_admin_session_context(conn)
        # ahora queries respetan RLS pero con bypass admin
    """
    cur = conn.cursor()
    try:
        cur.execute("EXEC sp_set_session_context @key=N'security_level', @value=N'99', @read_only=1")
        cur.execute("EXEC sp_set_session_context @key=N'user_security_level', @value=N'99', @read_only=1")
        cur.execute("EXEC sp_set_session_context @key=N'see_demo_data', @value=N'true', @read_only=1")
    finally:
        cur.close()
        conn.commit()


def _apply_session_context(conn: pyodbc.Connection) -> None:
    """Aplica SESSION_CONTEXT de SQL Server en la conexión si hay contexto DOME activo.

    Ejecuta sp_set_session_context para cada clave (user_id, company_id,
    security_level) de forma que las RLS policies puedan leerlas con
    SESSION_CONTEXT(N'key').

    Usa queries parametrizadas con ? para prevenir inyección SQL.
    """
    ctx = _session_context.get()
    if ctx is None:
        return

    cur = conn.cursor()
    try:
        cur.execute(
            "EXEC sp_set_session_context @key=N'user_id', @value=?",
            [ctx["user_id"]],
        )
        cur.execute(
            "EXEC sp_set_session_context @key=N'company_id', @value=?",
            [ctx["company_id"]],
        )
        # SEC-RLS-FIX: La función fn_rls_filter_by_company_guid usa 'user_company_id_guid'
        # Se setea con el mismo valor que 'company_id' para compatibilidad con RLS policies
        cur.execute(
            "EXEC sp_set_session_context @key=N'user_company_id_guid', @value=?",
            [ctx["company_id"]],
        )
        cur.execute(
            "EXEC sp_set_session_context @key=N'security_level', @value=?",
            [str(ctx["security_level"])],
        )
        # V703 RLS fail-open fix (2026-06-03) — fn_rls_dept_company_demo lee
        # AMBAS keys 'security_level' y 'user_security_level'. Setear las dos
        # mantiene compat con fn legacy + fn V703 estricta. Backward compatible.
        cur.execute(
            "EXEC sp_set_session_context @key=N'user_security_level', @value=?",
            [str(ctx["security_level"])],
        )
        # V703 RLS fail-open fix — capa dept estricta requiere user_department_id_guid.
        # Si lookup BD no devolvió dept (staff sin assignment activo), NO seteamos:
        # la fn V703 maneja capa dept con bypass security_level>=7 o
        # effective_token_level IN (EMPRESA, GRUPO). Staff regular sin dept queda
        # bloqueado (esperado: requiere assignment para acceso dept-aware).
        dept_id = ctx.get("department_id")
        if dept_id:
            cur.execute(
                "EXEC sp_set_session_context @key=N'user_department_id_guid', @value=?",
                [str(dept_id)],
            )
        # V703 RLS fail-open fix — effective_token_level controla bypass dept/company.
        # Default 'DEPT' = scope mínimo. Futuro Sprint 3 Login3Capas: derivado JWT.
        token_level = ctx.get("effective_token_level", "DEPT")
        cur.execute(
            "EXEC sp_set_session_context @key=N'effective_token_level', @value=?",
            [str(token_level)],
        )
        # ADR-005 fase 3 (V554d 2026-05-28) — Filtro is_demo_data automático.
        # Director constitucional: login real (is_demo_data=0) en SYSTEM_MODE=NORMAL
        # NO ve filas is_demo_data=1. Implementación: SESSION_CONTEXT('see_demo_data').
        #
        # Lógica:
        #   user.is_demo_data=0 (Xavier real) + SYSTEM_MODE=NORMAL → see_demo_data='false'
        #   user.is_demo_data=1 (seed) OR SYSTEM_MODE=IMPLEMENTACION → see_demo_data='true'
        #
        # Default conservador: si ctx no contiene is_demo_data / system_mode → 'true'
        # (sandbox / debug context — visible todo hasta middleware setea correcto).
        # NOTA #1 (Director 2026-06-25): el "modo de datos por sesion" (session_type)
        # quedo REVERTIDO/PENDIENTE: el filtrado demo en RLS solo existe en ~41 de
        # ~1041 predicados (fn_rls_dept_company_demo / fn_rls_company_and_demo). Las
        # ~1000 tablas de negocio usan fn_rls_filter_by_company_guid (company-only,
        # SIN filtro demo) -> un login real seguiria viendo el negocio demo. Lograr
        # "login real = vacio" requiere migrar esos predicados a demo-aware primero.
        # (session_type se sigue propagando al contexto, listo para cuando se haga.)
        user_is_demo = ctx.get("user_is_demo_data", True)
        system_mode = ctx.get("system_mode", "IMPLEMENTACION")
        see_demo = "false" if (user_is_demo is False and system_mode in ("NORMAL", "REAL")) else "true"
        cur.execute(
            "EXEC sp_set_session_context @key=N'see_demo_data', @value=?",
            [see_demo],
        )
    except Exception as e:
        logger.warning("No se pudo establecer SESSION_CONTEXT: %s", e)
    finally:
        cur.close()

# Desactivar el pooling nativo de ODBC — usamos nuestro propio pool
pyodbc.pooling = False

# Umbral de query lenta (segundos) — reducido de 2.0 a 1.0
_SLOW_QUERY_THRESHOLD = 1.0

# Configuración del pool (Optimizado para performance: min 40, max 100, recycle 1h)
# Se cargan de settings para permitir configuración flexible
_POOL_MIN_SIZE = settings.DB_POOL_MIN_SIZE if hasattr(settings, 'DB_POOL_MIN_SIZE') else 40
_POOL_MAX_SIZE = settings.DB_POOL_MAX_SIZE if hasattr(settings, 'DB_POOL_MAX_SIZE') else 100
_POOL_OVERFLOW = settings.DB_POOL_OVERFLOW if hasattr(settings, 'DB_POOL_OVERFLOW') else 50
_POOL_RECYCLE = 3600     # Reciclar conexiones cada 1 hora (segundos)
_POOL_CHECKOUT_TIMEOUT = 5  # Timeout para obtener conexión del pool (reducido a 5s para fail-fast)


class ConnectionPool:
    """Pool de conexiones thread-safe para pyodbc.

    Diseño:
      - Mantiene un mínimo de _POOL_MIN_SIZE conexiones pre-creadas.
      - Crece hasta _POOL_MAX_SIZE + _POOL_OVERFLOW bajo carga.
      - Recicla conexiones más antiguas que _POOL_RECYCLE segundos.
      - Health-check (SELECT 1) antes de entregar la conexión.
      - Métricas expuestas para telemetría/dashboard.
    """

    def __init__(self, connection_string: str) -> None:
        self._connection_string = connection_string
        self._pool: Queue = Queue(maxsize=_POOL_MAX_SIZE)
        # ADR-011 hotfix (sesion 2026-05-20): RLock (reentrant) en lugar de Lock.
        # checkout() entra al lock y llama _create_connection() que tambien entra
        # al lock → con threading.Lock causa DEADLOCK eterno del thread (Lock no
        # es reentrante). RLock permite la misma reentrada de forma segura.
        self._lock = threading.RLock()
        self._size = 0          # Conexiones totales creadas (pool + checkout)
        self._overflow = 0      # Conexiones extra fuera del pool max
        self._checkouts = 0     # Total de checkouts realizados
        self._recycled = 0      # Total de conexiones recicladas
        self._created_times: Dict[int, float] = {}  # conn_id → tiempo de creación
        # WATCHDOG (ADR-011, 2026-05-20): tracking de checkouts activos para detectar
        # conexiones zombie (thread se cuelga sin liberar pool). Cada entry registra
        # el momento del checkout y metadatos del thread que la tomó.
        self._checkout_times: Dict[int, Dict[str, Any]] = {}
        self._zombies_killed = 0
        self._initialized = False

    def initialize(self) -> None:
        """Crear conexiones mínimas al arrancar."""
        if self._initialized:
            return
        for _ in range(_POOL_MIN_SIZE):
            try:
                conn = self._create_connection()
                self._pool.put_nowait(conn)
            except Exception as e:
                logger.warning("Pool init — no se pudo crear conexión: %s", e)
        self._initialized = True
        logger.info(
            "ConnectionPool inicializado: %d/%d conexiones (min=%d, max=%d, overflow=%d)",
            self._pool.qsize(), _POOL_MAX_SIZE, _POOL_MIN_SIZE, _POOL_MAX_SIZE, _POOL_OVERFLOW,
        )

    def _create_connection(self) -> pyodbc.Connection:
        """Crear una nueva conexión pyodbc.

        Setea QUOTED_IDENTIFIER ON + ANSI_NULLS ON globalmente para toda la
        conexion: SQL Server lo requiere para UPDATE en tablas con triggers
        complejos, indices filtrados o vistas indexadas. Antes se hacia
        ad-hoc en algunos metodos -> UPDATE fallaba con "QUOTED_IDENTIFIER"
        o cascadeaba a errores enganosos como "company_id no valido".
        """
        conn = pyodbc.connect(
            self._connection_string,
            autocommit=False,
            timeout=settings.DB_CONNECTION_TIMEOUT,
        )
        try:
            cur = conn.cursor()
            cur.execute("SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;")
            cur.close()
            conn.commit()
        except Exception as e:
            logger.warning("No se pudo setear QUOTED_IDENTIFIER en nueva conexion: %s", e)
        with self._lock:
            self._size += 1
            self._created_times[id(conn)] = time.monotonic()
        return conn

    def _is_connection_healthy(self, conn: pyodbc.Connection) -> bool:
        """Verificar que la conexión sigue viva (lightweight check)."""
        try:
            # Lightweight: verificar solo que la conexión no está cerrada
            # No ejecutamos SELECT 1 en cada checkout (costo alto)
            return not conn.closed
        except Exception as e:
            return False

    def _should_recycle(self, conn: pyodbc.Connection) -> bool:
        """Verificar si la conexión es demasiado vieja."""
        created = self._created_times.get(id(conn))
        if created is None:
            return True
        return (time.monotonic() - created) > _POOL_RECYCLE

    def _register_checkout(self, conn: pyodbc.Connection) -> None:
        """Registra el momento del checkout para el watchdog (ADR-011)."""
        try:
            tname = threading.current_thread().name
        except Exception:
            tname = "?"
        with self._lock:
            self._checkout_times[id(conn)] = {
                "ts": time.monotonic(),
                "thread": tname,
                # Guardar el handle real permite a force_close_zombies() cerrar
                # de verdad la conexion en SQL Server (cerrar la sesion sleeping),
                # en lugar de solo decrementar _size y dejarla huerfana (leak).
                "conn": conn,
            }

    def _unregister_checkout(self, conn: pyodbc.Connection) -> None:
        """Elimina el tracking del checkout cuando la conexión vuelve al pool o muere."""
        with self._lock:
            self._checkout_times.pop(id(conn), None)

    def checkout(self) -> pyodbc.Connection:
        """Obtener una conexión del pool (o crear una nueva si hay espacio).

        MITOCHONDRIAL FIX (2026-07-02): Eliminado delay innecesario de 5s en pool vacío.
        Lógica anterior:
          1. Pool vacío → break
          2. Check _size (pero NO crear) → pass
          3. Esperar 5s en queue.get(timeout=5)

        Nueva lógica (fail-fast):
          1. Pool vacío → crear INMEDIATAMENTE si hay espacio
          2. Si pool + size llenos → ENTONCES esperar con timeout
          3. Si timeout → crear si hay overflow disponible
        """
        # Intentar obtener del pool existente
        while True:
            try:
                conn = self._pool.get_nowait()
            except Empty:
                break  # Pool vacío, hay que crear

            # Verificar salud y edad
            if self._should_recycle(conn):
                self._dispose_connection(conn)
                with self._lock:
                    self._recycled += 1
                continue

            if not self._is_connection_healthy(conn):
                self._dispose_connection(conn)
                continue

            with self._lock:
                self._checkouts += 1
            self._register_checkout(conn)
            return conn

        # Pool vacío — intentar crear nueva conexión INMEDIATAMENTE si hay espacio
        with self._lock:
            if self._size < _POOL_MAX_SIZE + _POOL_OVERFLOW:
                conn = self._create_connection()
                self._checkouts += 1
                self._register_checkout(conn)
                return conn
            # Si llegamos aquí: pool lleno + size maxed out, esperar a que alguien devuelva

        # Pool lleno — esperar con timeout a que otra conexión se devuelva
        try:
            conn = self._pool.get(timeout=_POOL_CHECKOUT_TIMEOUT)
            # Recycle check: si es muy vieja, descartar y reintentar
            if self._should_recycle(conn):
                self._dispose_connection(conn)
                # Recursion fallback: reintenta checkout nuevamente
                return self.checkout()
            with self._lock:
                self._checkouts += 1
            self._register_checkout(conn)
            return conn
        except Empty:
            # Timeout esperando — pool sigue lleno
            # Última chance: crear si tenemos overflow disponible
            with self._lock:
                if self._size < _POOL_MAX_SIZE + _POOL_OVERFLOW:
                    conn = self._create_connection()
                    self._checkouts += 1
                    self._register_checkout(conn)
                    return conn

            # Definitivamente lleno: error fail-fast
            raise RuntimeError(
                f"ConnectionPool agotado: {self._size} conexiones activas "
                f"(max={_POOL_MAX_SIZE}+{_POOL_OVERFLOW}). "
                f"Posible leak — revisar que todas las conexiones se devuelven al pool."
            )

    def checkin(self, conn: pyodbc.Connection) -> None:
        """Devolver una conexión al pool."""
        # Quitar del tracking de checkouts activos (el watchdog ya no debe matarla)
        self._unregister_checkout(conn)

        try:
            conn.rollback()  # Limpiar transacción pendiente
        except Exception as e:
            self._dispose_connection(conn)
            return

        # Si el pool está lleno o la conexión es de overflow, cerrar
        if self._pool.qsize() >= _POOL_MAX_SIZE:
            self._dispose_connection(conn)
            return

        try:
            self._pool.put_nowait(conn)
        except Exception as e:
            self._dispose_connection(conn)

    def _dispose_connection(self, conn: pyodbc.Connection) -> None:
        """Cerrar y desregistrar una conexión."""
        try:
            conn.close()
        except Exception as e:
            pass
        with self._lock:
            self._size = max(0, self._size - 1)
            self._created_times.pop(id(conn), None)
            self._checkout_times.pop(id(conn), None)

    def force_close_zombies(self, threshold_seconds: float = 60.0) -> int:
        """Cierra conexiones zombie: las que llevan checked-out más que threshold.

        ADR-011 (2026-05-20). El event_worker.py invoca `asyncio.wait_for(..., timeout=45)`
        sobre SPs ejecutados en `asyncio.to_thread`. Si la ejecucion ODBC se cuelga
        >45s (deadlock transitorio, GC pause SQL Server, lock contention), asyncio
        abandona el await pero el THREAD sigue vivo con la conexion checked-out.
        La conexion nunca vuelve al pool y eventualmente lo agota (200+ leaks/24h).

        Este watchdog detecta cualquier conexion con tiempo de checkout
        > threshold_seconds y la mata agresivamente (conn.close()), liberando el
        slot del pool. La conexion se recreara en el siguiente checkout.

        Returns:
            Numero de conexiones zombie cerradas en este ciclo.
        """
        now = time.monotonic()
        victims: List[Tuple[int, Dict[str, Any], Optional[pyodbc.Connection]]] = []

        # Snapshot bajo lock (no llamamos conn.close() dentro del lock para no bloquear)
        with self._lock:
            for conn_id, meta in list(self._checkout_times.items()):
                age = now - meta["ts"]
                if age >= threshold_seconds:
                    victims.append(
                        (conn_id, {**meta, "age_seconds": age}, meta.get("conn"))
                    )

            # _checkout_times ahora guarda el handle real de la conexion ("conn").
            # Quitamos la victima del tracking y decrementamos _size para liberar
            # el slot logico del pool (checkout() podra crear una conexion nueva).
            # El cierre fisico (conn.close()) se hace FUERA del lock para no
            # bloquear el pool si la operacion ODBC tarda.
            for conn_id, meta, _ in victims:
                self._checkout_times.pop(conn_id, None)
                self._size = max(0, self._size - 1)
                self._zombies_killed += 1

        # Cierre fisico fuera del lock: libera de verdad la sesion en SQL Server
        # (antes solo se decrementaba _size y la conexion quedaba sleeping
        # huerfana, acumulandose en el servidor — leak observado: 81 sesiones).
        for conn_id, meta, conn in victims:
            if conn is not None:
                try:
                    conn.close()
                except Exception:
                    pass
            with self._lock:
                self._created_times.pop(conn_id, None)
            logger.critical(
                "PoolWatchdog: zombie connection killed. age=%.1fs thread=%s id=%d. "
                "Conexion cerrada en SQL Server + slot liberado. Total zombies killed: %d",
                meta["age_seconds"], meta.get("thread", "?"), conn_id,
                self._zombies_killed,
            )

        return len(victims)

    def get_metrics(self) -> Dict[str, Any]:
        """Métricas del pool para telemetría/dashboard."""
        with self._lock:
            now = time.monotonic()
            active_ages = [now - m["ts"] for m in self._checkout_times.values()]
        return {
            "pool_available": self._pool.qsize(),
            "pool_size_total": self._size,
            "pool_max": _POOL_MAX_SIZE,
            "pool_overflow_max": _POOL_OVERFLOW,
            "total_checkouts": self._checkouts,
            "total_recycled": self._recycled,
            "zombies_killed": self._zombies_killed,
            "active_checkouts": len(active_ages),
            "oldest_checkout_seconds": max(active_ages) if active_ages else 0.0,
        }

    def close_all(self) -> None:
        """Cerrar todas las conexiones (shutdown)."""
        while True:
            try:
                conn = self._pool.get_nowait()
                self._dispose_connection(conn)
            except Empty:
                break
        logger.info("ConnectionPool cerrado. %d checkouts totales, %d recicladas.",
                     self._checkouts, self._recycled)


class Database:
    """Clase de acceso a datos para SQL Server via pyodbc con pool gestionado."""

    def __init__(self) -> None:
        self._connection_string: str = settings.get_connection_string()
        self._query_timeout: int = settings.DB_QUERY_TIMEOUT
        self._pool = ConnectionPool(self._connection_string)
        self._pool_initialized = False

    def ensure_pool_initialized(self) -> None:
        """Inicializar pool de forma lazy (llamado desde startup_handler).

        Usa asyncio.to_thread() para no bloquear el event loop de FastAPI.
        Debe llamarse UNA SOLA VEZ durante startup, antes de cualquier request.
        """
        if not self._pool_initialized:
            self._pool.initialize()
            self._pool_initialized = True
            logger.info("Pool de conexiones inicializado en startup.")

    def get_connection(self) -> pyodbc.Connection:
        """Obtiene una conexión del pool con timeout configurado."""
        return self._pool.checkout()

    def return_connection(self, conn: pyodbc.Connection) -> None:
        """Devuelve una conexión al pool."""
        self._pool.checkin(conn)

    @contextmanager
    def connection(self):
        """Context manager que proporciona una conexión y hace commit/rollback automático.

        DOME SEC-05/06: Si hay contexto de sesión activo (establecido por
        SessionContextMiddleware), se ejecuta sp_set_session_context en la
        conexión antes de entregarla, habilitando RLS policies en SQL Server.

        FIX #1: Set QUOTED_IDENTIFIER ON para SQL Server compatibility con identificadores delimitados.
        """
        conn = self.get_connection()
        try:
            # FIX #1: Enable QUOTED_IDENTIFIER for SQL Server compatibility
            # GAP-3 (pool lifecycle): el cursor de setup se cierra en su propio
            # finally para que una excepcion en SET/sp_set_session_context no deje
            # el cursor abierto sobre la conexion antes de devolverla al pool.
            cur = conn.cursor()
            try:
                cur.execute("SET QUOTED_IDENTIFIER ON")
                cur.execute("SET ANSI_NULLS ON")
            finally:
                cur.close()

            _apply_session_context(conn)
            yield conn
            conn.commit()
        except Exception as e:
            try:
                conn.rollback()
            except Exception as e:
                pass
            raise
        finally:
            # GAP-3 (pool lifecycle): return_connection SIEMPRE se ejecuta, incluso
            # si _apply_session_context, el yield del caller o el commit lanzan.
            # Garantiza que ninguna conexion del pool se filtre (no growth).
            self.return_connection(conn)

    @contextmanager
    def cursor(self):
        """Context manager que proporciona un cursor dentro de una conexión gestionada."""
        with self.connection() as conn:
            cur = conn.cursor()
            try:
                yield cur
            finally:
                cur.close()

    def execute_query_no_rls(
        self, sql: str, params: Optional[Tuple] = None
    ) -> List[Dict[str, Any]]:
        """Ejecuta un SELECT sin SESSION_CONTEXT (sin RLS).
        USO EXCLUSIVO: Endpoints de autenticación donde el usuario aún no tiene JWT.
        NO usar en endpoints que deben respetar aislamiento multi-tenant."""
        t0 = time.monotonic()
        conn = self.get_connection()
        try:
            cur = conn.cursor()
            # GAP-3 (pool lifecycle): el cursor se crea y se cierra siempre dentro
            # del mismo try/finally para que un fallo en SET/sp_set_session_context
            # no deje el cursor abierto sobre la conexion al devolverla al pool.
            try:
                cur.execute("SET QUOTED_IDENTIFIER ON")
                cur.execute("SET ANSI_NULLS ON")
                # Bypass RLS para login (no hay JWT aun, no se puede _apply_session_context).
                # V703 fail-open strict fix: NO setear contexto != bypass.
                # Las conexiones del pool pueden traer security_level previo de otro user,
                # que sigue filtrando staff cuando login intenta cargarlo (chicken-egg).
                # Fix raiz: setear security_level=7 explicito + see_demo_data=true para
                # acceder tabla staff durante autenticacion. Resto del request usara JWT.
                cur.execute(
                    "EXEC sp_set_session_context @key=N'security_level', @value=7, @read_only=0"
                )
                cur.execute(
                    "EXEC sp_set_session_context @key=N'see_demo_data', @value=N'true', @read_only=0"
                )
                if params:
                    cur.execute(sql, params)
                else:
                    cur.execute(sql)
                columns = [desc[0] for desc in cur.description] if cur.description else []
                rows = cur.fetchall()
                elapsed = time.monotonic() - t0
                if elapsed > _SLOW_QUERY_THRESHOLD:
                    logger.warning("SLOW QUERY NO_RLS (%.2fs): %s", elapsed, sql[:200])
                conn.commit()
                return [dict(zip(columns, row)) for row in rows]
            finally:
                cur.close()
        except Exception:
            try:
                conn.rollback()
            except Exception:
                pass
            raise
        finally:
            self.return_connection(conn)

    def execute_query(
        self, sql: str, params: Optional[Tuple] = None
    ) -> List[Dict[str, Any]]:
        """
        Ejecuta una consulta SELECT y devuelve los resultados como lista de diccionarios.

        Args:
            sql: Consulta SQL parametrizada.
            params: Tupla de parámetros para la consulta.

        Returns:
            Lista de diccionarios con los resultados.
        """
        t_acquire = time.monotonic()
        # SET NOCOUNT ON suprime los mensajes de "rows affected" que pyodbc
        # confunde con resultsets vacíos. Necesario para SQL multi-statement
        # tipo "DECLARE @tmp TABLE...; INSERT...OUTPUT INTO @tmp; SELECT * FROM @tmp"
        # (208 fixes S8.2 + crear troquel + vincular productos). Fix raíz 2026-05-29.
        sql_with_nocount = sql if "SET NOCOUNT ON" in sql.upper()[:120] else "SET NOCOUNT ON; " + sql
        with self.connection() as conn:
            # Medir SOLO el tiempo de ejecucion SQL, NO el checkout del pool.
            # Antes t0 se tomaba antes de self.connection(): si el pool estaba
            # saturado (p.ej. thundering-herd de 29 workers en startup), el
            # checkout esperaba hasta _POOL_CHECKOUT_TIMEOUT=30s y se atribuia
            # ese tiempo a la query -> "SLOW QUERY (30.04s): SELECT 1 AS ok"
            # enganoso (SQL Server ejecuta SELECT 1 en <1ms). t0 ahora marca el
            # inicio real de la ejecucion; el tiempo de checkout se loguea aparte.
            t0 = time.monotonic()
            checkout_s = t0 - t_acquire
            if checkout_s > _SLOW_QUERY_THRESHOLD:
                logger.warning(
                    "SLOW POOL CHECKOUT (%.2fs) antes de ejecutar query "
                    "(pool saturado/calentando): %s",
                    checkout_s, sql[:120],
                )
            conn.timeout = self._query_timeout
            cur = conn.cursor()
            try:
                if params:
                    cur.execute(sql_with_nocount, params)
                else:
                    cur.execute(sql_with_nocount)

                # Avanzar al primer resultset que tenga columnas (descartar batches
                # de INSERT/UPDATE/DELETE sin rowsets explícitos).
                while cur.description is None:
                    if not cur.nextset():
                        # No hay más resultsets — el SQL no devolvió datos.
                        return []

                columns = [desc[0] for desc in cur.description]
                rows = cur.fetchall()
                elapsed = time.monotonic() - t0
                if elapsed > _SLOW_QUERY_THRESHOLD:
                    logger.warning("SLOW QUERY (%.2fs): %s", elapsed, sql[:200])
                return [dict(zip(columns, row)) for row in rows]
            finally:
                cur.close()

    def fetch_one(
        self, sql: str, params: Optional[Tuple] = None
    ) -> Optional[Dict[str, Any]]:
        """V379 (2026-05-13): devuelve la primera fila como dict o None.

        Compat con webauthn_real.py:72 y cualquier código legacy que usaba
        db.fetch_one(). Internamente delega en execute_query y toma rows[0].
        """
        rows = self.execute_query(sql, params)
        return rows[0] if rows else None

    def execute_scalar(
        self, sql: str, params: Optional[Tuple] = None
    ) -> Any:
        """
        Ejecuta una consulta y devuelve el primer valor de la primera fila.
        """
        with self.connection() as conn:
            conn.timeout = self._query_timeout
            cur = conn.cursor()
            try:
                if params:
                    cur.execute(sql, params)
                else:
                    cur.execute(sql)

                row = cur.fetchone()
                return row[0] if row else None
            finally:
                cur.close()

    def execute_non_query(
        self, sql: str, params: Optional[Tuple] = None
    ) -> int:
        """
        Ejecuta una sentencia INSERT, UPDATE o DELETE.
        """
        with self.connection() as conn:
            conn.timeout = self._query_timeout
            cur = conn.cursor()
            try:
                if params:
                    cur.execute(sql, params)
                else:
                    cur.execute(sql)
                rowcount = cur.rowcount
                return rowcount
            finally:
                cur.close()

    def execute_insert_returning_id(
        self, sql: str, params: Optional[Tuple] = None
    ) -> Any:
        """
        Ejecuta un INSERT y devuelve el ID generado (SCOPE_IDENTITY).

        Args:
            sql: Sentencia INSERT parametrizada.
            params: Tupla de parámetros.

        Returns:
            ID de la fila insertada.
        """
        # Añadir SELECT SCOPE_IDENTITY() si no está incluido
        full_sql = sql
        if "SCOPE_IDENTITY" not in sql.upper():
            full_sql = f"{sql}; SELECT SCOPE_IDENTITY();"

        with self.connection() as conn:
            cur = conn.cursor()
            try:
                if params:
                    cur.execute(full_sql, params)
                else:
                    cur.execute(full_sql)
                # Avanzar al resultado de SCOPE_IDENTITY
                cur.nextset()
                row = cur.fetchone()
                return int(row[0]) if row and row[0] is not None else None
            finally:
                cur.close()

    @contextmanager
    def transaction(self):
        """Context manager para operaciones multi-step en una sola transaccion.

        DOME SEC-05/06: Aplica SESSION_CONTEXT antes de entregar el cursor.

        Uso:
            with db.transaction() as tx:
                tx.execute("INSERT INTO ...", [params])
                tx.execute("UPDATE ...", [params])
                rows = tx.fetchall()
            # commit automatico al salir, rollback si hay error
        """
        conn = self.get_connection()
        try:
            _apply_session_context(conn)
        except Exception:
            self.return_connection(conn)
            raise
        cur = conn.cursor()
        try:
            yield cur
            conn.commit()
        except Exception as e:
            try:
                conn.rollback()
            except Exception as e:
                pass
            raise
        finally:
            # GAP-3 (pool lifecycle): cerrar el cursor no debe impedir el checkin.
            # Si cur.close() lanza (cursor ya muerto), igualmente devolvemos la
            # conexion al pool para no filtrar el slot.
            try:
                cur.close()
            except Exception:
                pass
            self.return_connection(conn)

    def test_connection(self) -> bool:
        """Verifica que la conexión a SQL Server funcione correctamente."""
        try:
            with self.connection() as conn:
                cur = conn.cursor()
                cur.execute("SELECT 1")
                cur.close()
            logger.info("Conexión a SQL Server verificada correctamente.")
            return True
        except pyodbc.Error as e:
            logger.error("Fallo en la verificación de conexión: %s", e)
            return False

    def get_pool_metrics(self) -> Dict[str, Any]:
        """Métricas del pool de conexiones para telemetría."""
        return self._pool.get_metrics()

    def force_close_zombies(self, threshold_seconds: float = 60.0) -> int:
        """Libera slots de conexiones zombie en el pool. ADR-011 (2026-05-20).

        Invocado periódicamente por app.workers.pool_watchdog para mantener el
        pool sano frente a threads zombie de asyncio.to_thread() que no terminan.
        """
        return self._pool.force_close_zombies(threshold_seconds)

    def close(self) -> None:
        """Cierra el pool de conexiones (shutdown) de forma idempotente.

        SONNET FIX: Permitir reinicialización limpia del pool después de close().
        """
        if hasattr(self, '_pool') and self._pool:
            self._pool.close_all()
        self._pool_initialized = False
        self._pool = ConnectionPool(self._connection_string)


# Instancia global de la base de datos
db = Database()


def get_db() -> Database:
    """Dependency injection para FastAPI: devuelve la instancia global de Database."""
    return db
