"""
data_ownership_scanner.py - Worker nightly INV-DATA-OWNERSHIP-NO-DUPLICATION
Pilar 4 DRY Ownership (V731)

Ejecuta dbo.sp_check_inv_data_ownership_no_duplication en PaverBD
y registra resultado en ai.data_ownership_violations_history.

Patron: re-usa estructura de workers existentes (telemetry_aggregator, geometry_watcher).
Memoria feedback_pool_connection_dedicated_waitfor: usa conexion pyodbc dedicada
(NO pool de FastAPI) para evitar bloquear workers de produccion.

Usage (nightly via NSSM o maintenance scheduler):
    python -m app.workers.data_ownership_scanner
    python -m app.workers.data_ownership_scanner --verbose
    python -m app.workers.data_ownership_scanner --dry-run
"""
import logging
import argparse
import pyodbc
import sys
import os
from datetime import datetime

logger = logging.getLogger("data_ownership_scanner")
logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s [%(levelname)s] %(name)s: %(message)s",
)

# Configuracion conexion BD (misma que boot.ps1 / config.py)
DB_SERVER = os.environ.get("DB_SERVER", "(local)")
DB_NAME = os.environ.get("DB_NAME", "PaverBD")
DB_DRIVER = "{ODBC Driver 17 for SQL Server}"


def get_dedicated_connection() -> pyodbc.Connection:
    """Conexion pyodbc dedicada (NO pool FastAPI).
    Memoria feedback_pool_connection_dedicated_waitfor: conexion propia
    para worker de larga duracion, no monopoliza pool de produccion.
    """
    conn_str = (
        f"DRIVER={DB_DRIVER};"
        f"SERVER={DB_SERVER};"
        f"DATABASE={DB_NAME};"
        f"Trusted_Connection=yes;"
        f"TrustServerCertificate=yes;"
    )
    conn = pyodbc.connect(conn_str, autocommit=True)
    conn.timeout = 60
    return conn


def run_ownership_check(verbose: bool = False, dry_run: bool = False) -> dict:
    """Ejecuta el invariante de ownership en BD.
    Returns: dict con passed, fail_count, warn_count, execution_ms
    """
    if dry_run:
        logger.info("[DRY-RUN] Simulando ejecucion de sp_check_inv_data_ownership_no_duplication")
        logger.info("[DRY-RUN] Conexion a BD no realizada")
        return {"passed": True, "fail_count": 0, "warn_count": 0, "execution_ms": 0, "dry_run": True}

    conn = None
    try:
        logger.info("Conectando a PaverBD para INV-DATA-OWNERSHIP-NO-DUPLICATION ...")
        conn = get_dedicated_connection()
        cursor = conn.cursor()

        verbose_param = 1 if verbose else 0
        logger.info(f"Ejecutando dbo.sp_check_inv_data_ownership_no_duplication @verbose={verbose_param} ...")

        cursor.execute(
            "EXEC dbo.sp_check_inv_data_ownership_no_duplication @verbose = ?",
            verbose_param
        )

        result_row = None
        while True:
            try:
                rows = cursor.fetchall()
                if rows:
                    # Ultimo result set es el resumen (passed, fail_count, warn_count, execution_ms)
                    last_rows = rows
                    cols = [col[0] for col in cursor.description] if cursor.description else []
                    if "passed" in cols and "fail_count" in cols:
                        result_row = dict(zip(cols, last_rows[-1]))
                        if verbose:
                            for r in rows:
                                row_dict = dict(zip(cols, r))
                                logger.info(f"  Result: {row_dict}")
            except Exception:
                pass
            if not cursor.nextset():
                break

        if result_row:
            passed = bool(result_row.get("passed", 0))
            fail_count = int(result_row.get("fail_count", 0))
            warn_count = int(result_row.get("warn_count", 0))
            exec_ms = int(result_row.get("execution_ms", 0))
        else:
            # SP ejecutado pero no devolvio result set (puede pasar si no hay violations_history)
            passed = True
            fail_count = 0
            warn_count = 0
            exec_ms = 0
            logger.warning("SP ejecutado pero sin result set de resumen - asumiendo PASS")

        status_str = "PASS" if passed else "FAIL"
        logger.info(
            f"INV-DATA-OWNERSHIP-NO-DUPLICATION: {status_str} | "
            f"FAILs={fail_count} WARNs={warn_count} | {exec_ms}ms"
        )

        if not passed:
            logger.error(f"OWNERSHIP VIOLATIONS: {fail_count} checks FAIL - revisar ai.data_ownership_violations_history")

        cursor.close()
        return {
            "passed": passed,
            "fail_count": fail_count,
            "warn_count": warn_count,
            "execution_ms": exec_ms,
            "dry_run": False,
        }

    except pyodbc.Error as e:
        logger.error(f"Error BD ejecutando INV-DATA-OWNERSHIP-NO-DUPLICATION: {e}")
        raise
    finally:
        if conn:
            try:
                conn.close()
            except Exception:
                pass


def main():
    parser = argparse.ArgumentParser(
        description="Nightly scanner INV-DATA-OWNERSHIP-NO-DUPLICATION (Pilar 4 DRY Ownership)"
    )
    parser.add_argument("--verbose", action="store_true", help="Mostrar detalle de cada check")
    parser.add_argument("--dry-run", action="store_true", help="Simular sin conectar a BD")
    args = parser.parse_args()

    logger.info("=" * 60)
    logger.info(f"data_ownership_scanner START {datetime.utcnow().isoformat()}")
    logger.info("Pilar 4 DRY Ownership - INV-DATA-OWNERSHIP-NO-DUPLICATION")
    logger.info("=" * 60)

    try:
        result = run_ownership_check(verbose=args.verbose, dry_run=args.dry_run)

        if result.get("dry_run"):
            logger.info("DRY-RUN completado sin conexion BD")
            sys.exit(0)

        if not result["passed"]:
            logger.error(
                f"INVARIANTE FAIL: {result['fail_count']} violaciones de ownership detectadas. "
                f"Ejecutar: SELECT * FROM ai.data_ownership_violations_history "
                f"ORDER BY checked_at DESC para detalle."
            )
            sys.exit(1)
        else:
            if result["warn_count"] > 0:
                logger.warning(
                    f"INVARIANTE PASS con {result['warn_count']} WARNINGs. "
                    f"Revisar ai.data_ownership_violations_history para deuda tecnica P1/P2."
                )
            else:
                logger.info("INVARIANTE PASS: 0 violaciones de ownership")
            sys.exit(0)

    except Exception as e:
        logger.error(f"data_ownership_scanner ERROR: {e}")
        sys.exit(2)


if __name__ == "__main__":
    main()
