"""
PaverOS Watchdog — 2026-06-01 v2
Monitoriza y reinicia los servicios Windows PaverOS-Backend y PaverOS-Nginx.
Si los servicios no estan instalados, intenta Start-Process como fallback.

Root cause 2026-05-28 02:44:
  El watchdog anterior (watchdog.ps1) monitorizaba puertos 3001/8012 via
  Invoke-WebRequest. Cuando el backend volvio 404 en /health el watchdog
  contabilizo errores consecutivos, activo backoff exponencial hasta 5 min y
  luego entro en rama "backoff > 3 → no reiniciar" quedando congelado.
  Ademas intentaba arrancar procesos detached (Start-Process npm run dev)
  que no sobreviven al watchdog process tree.

Fix:
  - Usa Restart-Service / sc.exe sobre SERVICIOS Windows (PaverOS-Backend,
    PaverOS-Nginx) en lugar de Start-Process de procesos detached.
  - Health check via HTTP GET /health con status 2xx O 4xx (el 404 del
    endpoint /health es un bug de ruta, no ausencia del proceso).
  - Considera el servicio UP si el proceso Windows responde HTTP en cualquier
    2xx/3xx/4xx. Solo DOWN si conexion rechazada (no hay proceso).
  - Loop infinito con try/except amplisimo: cualquier excepcion loggea y
    continua — nunca mata el watchdog.
  - Alerta Windows Event Log si >5 fallos consecutivos por componente.
  - Log propio en F:\PaverOS\GrupoPaver\logs\watchdog.log con rotacion 10 MB.
"""

import os
import sys
import time
import logging
import logging.handlers
import subprocess
import urllib.request
import urllib.error
import socket

# ---------------------------------------------------------------------------
# Logging — fichero rotado 10 MB + consola
# ---------------------------------------------------------------------------
LOG_DIR = r"F:\PaverOS\logs"
os.makedirs(LOG_DIR, exist_ok=True)
LOG_FILE = os.path.join(LOG_DIR, "watchdog.log")

_handler_file = logging.handlers.RotatingFileHandler(
    LOG_FILE, maxBytes=10 * 1024 * 1024, backupCount=3, encoding="utf-8"
)
_handler_file.setFormatter(logging.Formatter("%(asctime)s [%(levelname)s] %(message)s"))

_handler_console = logging.StreamHandler(sys.stdout)
_handler_console.setFormatter(logging.Formatter("%(asctime)s [%(levelname)s] %(message)s"))

logger = logging.getLogger("watchdog")
logger.setLevel(logging.DEBUG)
logger.addHandler(_handler_file)
logger.addHandler(_handler_console)


# ---------------------------------------------------------------------------
# Configuracion componentes
# ---------------------------------------------------------------------------
CHECK_INTERVAL_S = 60
FAIL_THRESHOLD_EVENT_LOG = 5  # disparar Event Log tras N fallos consecutivos

COMPONENTS = [
    {
        "name": "PaverOS-Backend",
        "service": "PaverOS-Backend",
        "url": "http://127.0.0.1:8012/health",
        # fallback si el servicio no esta instalado
        "fallback_cmd": [
            r"F:\PaverOS\GrupoPaver\core\backend\.venv\Scripts\python.exe",
            "-m", "uvicorn", "app.main:app",
            "--host", "127.0.0.1", "--port", "8012",
            "--workers", "1",
            "--limit-concurrency", "1000",
            "--limit-max-requests", "10000",
            "--timeout-keep-alive", "30",
            "--no-server-header",
        ],
        "fallback_cwd": r"F:\PaverOS\backend",
        "start_wait_s": 60,
    },
    {
        "name": "PaverOS-Nginx",
        # Sin URL: Nginx hace 301 :80 -> :443, y urllib falla por cert autofirmado
        # de TLS interno. Usamos solo el check del servicio Windows (sc query).
        # ADR-039 + bug fix 2026-06-01: watchdog reiniciaba Nginx en bucle.
        "service": "PaverOS-Nginx",
        "url": None,
        "fallback_cmd": None,  # Nginx lo gestiona el Experto Redes; sin fallback
        "fallback_cwd": None,
        "start_wait_s": 15,
    },
    {
        "name": "MSSQLSERVER",
        "service": "MSSQLSERVER",
        "url": None,  # SQL Server no se comprueba via HTTP; solo via sc query
        "fallback_cmd": None,
        "fallback_cwd": None,
        "start_wait_s": 20,
    },
]

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

def _service_exists(name: str) -> bool:
    """Comprueba si el servicio Windows existe (sin importar estado)."""
    try:
        r = subprocess.run(
            ["sc", "query", name],
            capture_output=True, text=True, timeout=10
        )
        return r.returncode == 0
    except Exception:
        return False


def _service_running(name: str) -> bool:
    """True si el servicio esta en estado RUNNING."""
    try:
        r = subprocess.run(
            ["sc", "query", name],
            capture_output=True, text=True, timeout=10
        )
        return "RUNNING" in r.stdout
    except Exception:
        return False


def _restart_service(name: str) -> bool:
    """Restart-Service via sc.exe. Retorna True si queda RUNNING."""
    try:
        logger.info("[%s] Ejecutando: sc stop %s", name, name)
        subprocess.run(["sc", "stop", name], capture_output=True, timeout=30)
        time.sleep(3)
        logger.info("[%s] Ejecutando: sc start %s", name, name)
        r = subprocess.run(["sc", "start", name], capture_output=True, timeout=30)
        time.sleep(5)
        if _service_running(name):
            logger.info("[%s] Servicio reiniciado correctamente.", name)
            return True
        logger.warning("[%s] sc start ejecutado pero servicio no RUNNING. rc=%d", name, r.returncode)
        return False
    except Exception as exc:
        logger.error("[%s] Excepcion en _restart_service: %s", name, exc)
        return False


class _NoRedirectHandler(urllib.request.HTTPRedirectHandler):
    """No seguir redirects: 301/302 indica que el servidor RESPONDE, no que sea DOWN."""
    def http_error_301(self, req, fp, code, msg, headers):
        raise urllib.error.HTTPError(req.full_url, code, msg, headers, fp)
    http_error_302 = http_error_301
    http_error_303 = http_error_301
    http_error_307 = http_error_301
    http_error_308 = http_error_301


def _http_alive(url: str, timeout_s: int = 8) -> bool:
    """
    True si el servidor responde HTTP (cualquier codigo 1xx-4xx, incluido 3xx).
    Solo False si la conexion es rechazada/timeout (proceso ausente).
    No sigue redirects: Nginx :80 -> :443 con cert autofirmado romperia urllib.
    """
    if not url:
        return False
    try:
        opener = urllib.request.build_opener(_NoRedirectHandler())
        req = urllib.request.Request(url, method="GET")
        with opener.open(req, timeout=timeout_s) as resp:
            return resp.status < 500
    except urllib.error.HTTPError as e:
        # 3xx/4xx = servidor RESPONDE — consideramos UP
        return e.code < 500
    except (urllib.error.URLError, socket.timeout, ConnectionRefusedError, OSError):
        return False
    except Exception:
        return False


def _start_fallback(comp: dict) -> bool:
    """Arranca proceso fallback si no hay servicio Windows instalado."""
    cmd = comp.get("fallback_cmd")
    if not cmd:
        return False
    # Verificar que el ejecutable existe
    if not os.path.exists(cmd[0]):
        # Intentar python global
        cmd = [sys.executable] + cmd[1:]
    try:
        logger.info("[%s] Fallback Start-Process: %s", comp["name"], " ".join(cmd[:4]))
        subprocess.Popen(
            cmd,
            cwd=comp.get("fallback_cwd"),
            stdout=open(os.path.join(LOG_DIR, f"{comp['name']}-fallback.log"), "a"),
            stderr=subprocess.STDOUT,
            creationflags=0x00000008,  # DETACHED_PROCESS
        )
        return True
    except Exception as exc:
        logger.error("[%s] Excepcion en fallback start: %s", comp["name"], exc)
        return False


def _write_event_log(source: str, message: str, event_id: int = 9001) -> None:
    """Escribe en Windows Event Log Application via PowerShell."""
    try:
        ps_cmd = (
            f"Write-EventLog -LogName Application -Source '{source}' "
            f"-EntryType Error -EventId {event_id} "
            f"-Message '{message}' -ErrorAction SilentlyContinue"
        )
        subprocess.run(
            ["powershell", "-NoProfile", "-Command", ps_cmd],
            capture_output=True, timeout=10
        )
    except Exception:
        pass  # Nunca dejar que falle el watchdog por esto


def _ensure_event_source(source: str) -> None:
    """Registra el source en Event Log si no existe."""
    try:
        ps_cmd = (
            f"if (-not [System.Diagnostics.EventLog]::SourceExists('{source}')) {{"
            f"  [System.Diagnostics.EventLog]::CreateEventSource('{source}', 'Application') "
            f"}}"
        )
        subprocess.run(
            ["powershell", "-NoProfile", "-Command", ps_cmd],
            capture_output=True, timeout=15
        )
    except Exception:
        pass


# ---------------------------------------------------------------------------
# Estado de fallos consecutivos por componente
# ---------------------------------------------------------------------------
_consecutive_failures: dict[str, int] = {c["name"]: 0 for c in COMPONENTS}
_event_log_fired: dict[str, bool] = {c["name"]: False for c in COMPONENTS}


def _check_component(comp: dict) -> None:
    """
    Comprueba un componente. Si cae:
      1. Intenta reiniciar via servicio Windows.
      2. Si el servicio no existe, usa fallback Start-Process.
      3. Si >FAIL_THRESHOLD_EVENT_LOG fallos consecutivos → Event Log.
    """
    name = comp["name"]
    service = comp.get("service")
    url = comp.get("url")

    # ── Determinar si esta UP ──────────────────────────────────────────────
    if url:
        up = _http_alive(url)
    elif service:
        up = _service_running(service)
    else:
        up = True  # sin forma de comprobar → asumimos OK

    if up:
        if _consecutive_failures[name] > 0:
            logger.info("[%s] RECUPERADO tras %d fallos.", name, _consecutive_failures[name])
        _consecutive_failures[name] = 0
        _event_log_fired[name] = False
        return

    # ── Componente DOWN ────────────────────────────────────────────────────
    _consecutive_failures[name] += 1
    n = _consecutive_failures[name]
    logger.warning("[%s] DOWN detectado (fallo #%d).", name, n)

    # ── Reiniciar ──────────────────────────────────────────────────────────
    restarted = False
    if service and _service_exists(service):
        restarted = _restart_service(service)
        if restarted:
            # Esperar readiness
            for _ in range(comp["start_wait_s"] // 2):
                time.sleep(2)
                if (url and _http_alive(url)) or (not url and _service_running(service)):
                    logger.info("[%s] RESTART OK.", name)
                    _consecutive_failures[name] = 0
                    return
            logger.warning("[%s] Servicio reiniciado pero no responde aun.", name)
    else:
        if service:
            logger.warning("[%s] Servicio Windows '%s' no instalado. Usando fallback.", name, service)
        restarted = _start_fallback(comp)
        if restarted:
            logger.info("[%s] Fallback proceso arrancado.", name)

    # ── Alerta Event Log ───────────────────────────────────────────────────
    if n >= FAIL_THRESHOLD_EVENT_LOG and not _event_log_fired[name]:
        msg = (
            f"PaverOS Watchdog: '{name}' ha fallado {n} veces consecutivas. "
            f"Ultima comprobacion: {time.strftime('%Y-%m-%d %H:%M:%S')}. "
            f"Revisar logs: {LOG_DIR}"
        )
        logger.error("[%s] ALERTA Event Log: %s", name, msg)
        _write_event_log("PaverOSWatchdog", msg, event_id=9001)
        _event_log_fired[name] = True


# ---------------------------------------------------------------------------
# Loop principal
# ---------------------------------------------------------------------------

def main() -> None:
    _ensure_event_source("PaverOSWatchdog")
    logger.info("=== PaverOS Watchdog v2 INICIADO (2026-06-01) ===")
    logger.info("Componentes: %s", [c["name"] for c in COMPONENTS])
    logger.info("Intervalo: %ds | Umbral EventLog: %d fallos", CHECK_INTERVAL_S, FAIL_THRESHOLD_EVENT_LOG)

    while True:
        try:
            for comp in COMPONENTS:
                try:
                    _check_component(comp)
                except Exception as exc:
                    # Excepcion en un componente nunca para el watchdog
                    logger.error("[%s] Excepcion inesperada en check: %s", comp["name"], exc, exc_info=True)
        except Exception as exc:
            # Excepcion en el loop externo (muy raro) — loggear y continuar
            logger.critical("Excepcion en loop principal del watchdog: %s", exc, exc_info=True)

        try:
            time.sleep(CHECK_INTERVAL_S)
        except Exception:
            time.sleep(CHECK_INTERVAL_S)


if __name__ == "__main__":
    try:
        main()
    except KeyboardInterrupt:
        logger.info("Watchdog detenido por KeyboardInterrupt.")
    except Exception as exc:
        logger.critical("Watchdog terminado con excepcion fatal: %s", exc, exc_info=True)
        sys.exit(1)
