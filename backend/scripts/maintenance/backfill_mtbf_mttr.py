"""
backfill_mtbf_mttr.py — V620 / ISO 55000 / IATF §8.5.1
=========================================================
Worker de backfill para calcular MTBF (Mean Time Between Failure) y MTTR
(Mean Time To Repair) por componente de troquel desde datos históricos.

ORIGEN DE DATOS:
  - engineering.component_lifecycle_log  (V619: intervention_type, actual_duration_min)
  - engineering.component_instances      (total_strokes por instancia)
  - engineering.die_components           (destino: mtbf_strokes_nominal, mttr_minutes_nominal,
                                          last_mtbf_calculation)

DEFINICIONES:
  MTBF (strokes): promedio de golpes entre fallos correctivos consecutivos.
                  Usa total_strokes de la instancia activa en el momento del evento.
                  Intervalo = strokes_en_fallo_N  -  strokes_en_fallo_(N-1)
                  Si no hay instancia asociada, usa el order serial (1, 2, 3...) como
                  proxy de intervalos unitarios (no se descarta el evento, se marca).

  MTTR (minutos): promedio de actual_duration_min en eventos 'corrective'.

FILTROS:
  - Solo componentes activos (is_active = 1 en die_components).
  - Mínimo 2 eventos correctivos para calcular MTBF (necesita al menos 1 intervalo).
  - Mínimo 1 evento correctivo con actual_duration_min NOT NULL para MTTR.
  - Outliers MTBF: clip al percentil 95 (P95) de todos los intervalos del componente.

MODOS:
  --dry-run  (default)  Calcula, muestra tabla + CSV, NO modifica BD.
  --apply               Ejecuta UPDATE + registra last_mtbf_calculation.

SALIDA CSV:
  F:/PaverOS/backend/scripts/maintenance/reports/mtbf_mttr_backfill_<timestamp>.csv

IATF §8.5.1 TPM KPI controlado:
  INV-LIFECYCLE-INTERVENTION-PREVENTIVE-RATIO (ratio MP/(MP+MC) >= 0.60 en 90 días)

Uso:
  python backfill_mtbf_mttr.py [--dry-run] [--apply] [--db-server SERVER] [--db-name DB]
  python backfill_mtbf_mttr.py --dry-run
  python backfill_mtbf_mttr.py --apply
"""

import argparse
import csv
import math
import os
import sys
import traceback
from datetime import datetime, timezone
from pathlib import Path
from typing import Optional

try:
    import pyodbc
except ImportError:
    print("ERROR: pyodbc no instalado. Ejecuta: pip install pyodbc", file=sys.stderr)
    sys.exit(1)

# Forzar UTF-8 en stdout/stderr para evitar UnicodeEncodeError en terminales
# Windows con codepage cp1252 (caracteres especiales en mensajes).
if hasattr(sys.stdout, "reconfigure"):
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")
if hasattr(sys.stderr, "reconfigure"):
    sys.stderr.reconfigure(encoding="utf-8", errors="replace")


# ---------------------------------------------------------------------------
# Constantes
# ---------------------------------------------------------------------------

SCRIPT_VERSION = "V620"
MIN_CORRECTIVE_EVENTS = 2          # mínimo para calcular MTBF (necesita >=1 intervalo)
MIN_DURATION_EVENTS = 1            # mínimo para calcular MTTR
P95_PERCENTILE = 0.95              # percentil para clip de outliers MTBF
REPORTS_DIR = Path(__file__).parent / "reports"


# ---------------------------------------------------------------------------
# Queries SQL — parametrizadas, sin f-strings (norma SEC-F0-01 PaverOS)
# ---------------------------------------------------------------------------

# Todos los die_components activos con al menos una instancia
# Nota: component_instances usa component_def_id → die_components.id (FK fk_component_instances_def)
# El identificador humano del componente = die_number_cache + '/' + position_code + '-' + revision_code
QUERY_ACTIVE_COMPONENTS = """
SELECT
    dc.id                                                   AS die_component_id,
    ISNULL(dc.die_number_cache, '') + '/'
        + dc.position_code + '-' + dc.revision_code         AS component_code,
    dc.description                                          AS description,
    dc.mtbf_strokes_nominal                                 AS current_mtbf,
    dc.mttr_minutes_nominal                                 AS current_mttr,
    dc.last_mtbf_calculation                                AS last_calc
FROM engineering.die_components dc
WHERE dc.is_active = 1
  AND EXISTS (
      SELECT 1
      FROM engineering.component_instances ci
      WHERE ci.component_def_id = dc.id
  )
ORDER BY dc.id
"""

# Eventos correctivos de un componente ordenados cronológicamente.
# Se une con component_instances para capturar total_strokes en el momento
# del evento. El join es:
#   lifecycle_log.component_instance_id → component_instances.id
# y la instancia apunta al componente definitorio via component_def_id.
#
# Nota: lifecycle_log.die_component_id referencia die_components.id directamente,
# por eso el filtro WHERE usa ese campo.
QUERY_CORRECTIVE_EVENTS = """
SELECT
    lcl.id                          AS event_id,
    lcl.die_component_id            AS die_component_id,
    lcl.event_at                    AS event_at,
    lcl.actual_duration_min         AS actual_duration_min,
    lcl.component_instance_id       AS component_instance_id,
    ci.total_strokes                AS strokes_at_event
FROM engineering.component_lifecycle_log lcl
LEFT JOIN engineering.component_instances ci
    ON ci.id = lcl.component_instance_id
WHERE lcl.die_component_id = ?
  AND lcl.intervention_type = 'corrective'
  AND lcl.is_active = 1
ORDER BY lcl.event_at ASC, lcl.id ASC
"""

# UPDATE columnas MTBF/MTTR + timestamp en die_components
QUERY_UPDATE_COMPONENT = """
UPDATE engineering.die_components
SET
    mtbf_strokes_nominal  = ?,
    mttr_minutes_nominal  = ?,
    last_mtbf_calculation = SYSUTCDATETIME()
WHERE id = ?
  AND is_active = 1
"""

# Conteo de componentes con suficiente data (validación pre-apply)
QUERY_COUNT_WITH_DATA = """
SELECT COUNT(DISTINCT lcl.die_component_id) AS total
FROM engineering.component_lifecycle_log lcl
WHERE lcl.intervention_type = 'corrective'
GROUP BY lcl.die_component_id
HAVING COUNT(*) >= ?
"""


# ---------------------------------------------------------------------------
# Conexión BD
# ---------------------------------------------------------------------------

def get_connection(server: str, db_name: str) -> "pyodbc.Connection":
    conn_str = (
        f"DRIVER={{ODBC Driver 17 for SQL Server}};"
        f"SERVER={server};"
        f"DATABASE={db_name};"
        f"Trusted_Connection=yes;"
    )
    try:
        conn = pyodbc.connect(conn_str, autocommit=False)
        return conn
    except Exception as exc:
        print(f"ERROR: No se pudo conectar a {server}/{db_name}: {exc}", file=sys.stderr)
        sys.exit(1)


# ---------------------------------------------------------------------------
# Cálculo estadístico
# ---------------------------------------------------------------------------

def percentile(values: list[float], p: float) -> float:
    """Percentil p (0-1) de una lista de floats. Método interpolación lineal."""
    if not values:
        return 0.0
    sorted_vals = sorted(values)
    n = len(sorted_vals)
    if n == 1:
        return sorted_vals[0]
    idx = p * (n - 1)
    lo = int(math.floor(idx))
    hi = int(math.ceil(idx))
    if lo == hi:
        return sorted_vals[lo]
    frac = idx - lo
    return sorted_vals[lo] * (1 - frac) + sorted_vals[hi] * frac


def clip_outliers(values: list[float], p_threshold: float = P95_PERCENTILE) -> tuple[list[float], list[float]]:
    """
    Separa valores en [ok, outliers] usando clip al percentil p_threshold.
    Los outliers (> P95) se excluyen del promedio MTBF pero se reportan.
    """
    if len(values) < 2:
        return values, []
    p95_val = percentile(values, p_threshold)
    ok = [v for v in values if v <= p95_val]
    outliers = [v for v in values if v > p95_val]
    return ok, outliers


def calculate_mtbf_mttr(
    events: list[dict],
) -> dict:
    """
    Calcula MTBF y MTTR desde una lista de eventos correctivos ordenados.

    Parámetros
    ----------
    events : lista de dicts con claves:
        - event_id
        - event_at
        - actual_duration_min  (puede ser None)
        - strokes_at_event     (puede ser None si no hay instancia ligada)

    Retorna
    -------
    dict con:
        - mtbf_raw           : lista de intervalos en strokes (o None si sin strokes)
        - mtbf_clean         : lista sin outliers
        - mtbf_outliers      : lista de outliers
        - mtbf_avg           : promedio MTBF (int redondeado) o None
        - mtbf_used_proxy    : True si se usaron intervalos unitarios en lugar de strokes
        - mttr_values        : lista de duraciones válidas
        - mttr_avg           : promedio MTTR (int redondeado) o None
        - n_events           : total eventos correctivos
        - skipped_reason     : motivo de skip o None
    """
    result = {
        "mtbf_raw": [],
        "mtbf_clean": [],
        "mtbf_outliers": [],
        "mtbf_avg": None,
        "mtbf_used_proxy": False,
        "mttr_values": [],
        "mttr_avg": None,
        "n_events": len(events),
        "skipped_reason": None,
    }

    if len(events) < MIN_CORRECTIVE_EVENTS:
        result["skipped_reason"] = f"solo {len(events)} evento(s) correctivo(s) — mínimo {MIN_CORRECTIVE_EVENTS}"
        return result

    # --- MTBF ---
    strokes_list = [e["strokes_at_event"] for e in events]
    has_strokes = all(s is not None for s in strokes_list)

    if has_strokes:
        # Intervalos reales entre fallos consecutivos en strokes
        intervals = []
        for i in range(1, len(events)):
            delta = strokes_list[i] - strokes_list[i - 1]
            # Un delta negativo o cero indica anomalía de datos (reset de contador,
            # recambio de instancia sin actualizar strokes). Se descarta el intervalo.
            if delta > 0:
                intervals.append(float(delta))
        result["mtbf_used_proxy"] = False
    else:
        # Sin strokes: usamos intervalos unitarios como proxy (1 golpe entre eventos).
        # Esto no es un MTBF en strokes válido para producción, pero permite registrar
        # que el componente tiene actividad correctiva. Se marca mtbf_used_proxy=True.
        intervals = [1.0] * (len(events) - 1)
        result["mtbf_used_proxy"] = True

    result["mtbf_raw"] = intervals

    if not intervals:
        result["skipped_reason"] = "todos los intervalos de strokes son inválidos (<=0 o negativos)"
        return result

    clean, outliers = clip_outliers(intervals, P95_PERCENTILE)
    result["mtbf_clean"] = clean
    result["mtbf_outliers"] = outliers

    if clean:
        result["mtbf_avg"] = max(1, round(sum(clean) / len(clean)))

    # --- MTTR ---
    durations = [
        e["actual_duration_min"]
        for e in events
        if e["actual_duration_min"] is not None and e["actual_duration_min"] > 0
    ]
    result["mttr_values"] = durations

    if len(durations) >= MIN_DURATION_EVENTS:
        result["mttr_avg"] = max(1, round(sum(durations) / len(durations)))

    return result


# ---------------------------------------------------------------------------
# Lógica principal
# ---------------------------------------------------------------------------

def fetch_active_components(cursor: "pyodbc.Cursor") -> list[dict]:
    cursor.execute(QUERY_ACTIVE_COMPONENTS)
    cols = [d[0] for d in cursor.description]
    return [dict(zip(cols, row)) for row in cursor.fetchall()]


def fetch_corrective_events(cursor: "pyodbc.Cursor", die_component_id: str) -> list[dict]:
    cursor.execute(QUERY_CORRECTIVE_EVENTS, (die_component_id,))
    cols = [d[0] for d in cursor.description]
    return [dict(zip(cols, row)) for row in cursor.fetchall()]


def run_backfill(
    conn: "pyodbc.Connection",
    dry_run: bool,
    verbose: bool = True,
    quiet: bool = False,
) -> dict:
    """
    Ejecuta el backfill MTBF/MTTR.
    Devuelve dict con estadísticas agregadas y lista de resultados por componente.
    """
    cursor = conn.cursor()
    now_str = datetime.now(timezone.utc).strftime("%Y%m%d_%H%M%S")

    print(f"\n{'='*72}")
    print(f"  BACKFILL MTBF / MTTR — {SCRIPT_VERSION} / ISO 55000 / IATF §8.5.1")
    print(f"  Modo   : {'DRY-RUN (solo lectura)' if dry_run else 'APPLY (escritura en BD)'}")
    print(f"  Inicio : {datetime.now(timezone.utc).isoformat()}")
    print(f"{'='*72}\n")

    # 1. Cargar componentes activos con instancias
    components = fetch_active_components(cursor)
    print(f"  Componentes activos con instancias: {len(components)}")

    if not components:
        print("\n[OK] No hay componentes activos con instancias. Nada que calcular.")
        return {
            "total_components": 0,
            "with_enough_data": 0,
            "skipped_no_events": 0,
            "skipped_insufficient": 0,
            "updated": 0,
            "all_mtbf": [],
            "all_mttr": [],
            "total_outliers": 0,
            "rows": [],
        }

    # 2. Procesar cada componente
    rows = []                   # resultados para CSV
    all_mtbf_values: list[float] = []
    all_mttr_values: list[float] = []
    total_outliers = 0
    skipped_no_events = 0
    skipped_insufficient = 0
    components_with_data = 0

    # Cabecera de tabla resumen en pantalla (suprimida en modo --quiet para SKIP masivos)
    table_header_printed = False

    def _ensure_header():
        nonlocal table_header_printed
        if not table_header_printed:
            print(f"\n  {'comp_code':<18} {'desc':<30} {'n_ev':>5} {'MTBF':>8} {'MTTR':>6} {'outliers':>8} {'estado'}")
            print(f"  {'-'*18} {'-'*30} {'-'*5} {'-'*8} {'-'*6} {'-'*8} {'-'*22}")
            table_header_printed = True

    for comp in components:
        comp_id    = comp["die_component_id"]
        comp_code  = comp["component_code"] or str(comp_id)[:8]
        desc       = (comp["description"] or "")[:30]

        # 2a. Obtener eventos correctivos
        events = fetch_corrective_events(cursor, comp_id)

        if not events:
            skipped_no_events += 1
            status = "SKIP — sin eventos"
            if not quiet:
                _ensure_header()
                print(f"  {comp_code:<18} {desc:<30} {'0':>5} {'—':>8} {'—':>6} {'—':>8} {status}")
            rows.append(_make_row(comp, events=[], calc=None, status="skip_no_events"))
            continue

        # 2b. Calcular MTBF/MTTR
        calc = calculate_mtbf_mttr(events)

        if calc["skipped_reason"]:
            skipped_insufficient += 1
            status = f"SKIP — {calc['skipped_reason']}"
            if not quiet:
                _ensure_header()
                print(f"  {comp_code:<18} {desc:<30} {len(events):>5} {'—':>8} {'—':>6} {'—':>8} {status}")
            rows.append(_make_row(comp, events=events, calc=calc, status="skip_insufficient"))
            continue

        # 2c. Componente con data suficiente — siempre se muestra (independiente de --quiet)
        components_with_data += 1
        n_outliers = len(calc["mtbf_outliers"])
        total_outliers += n_outliers
        proxy_mark = " [proxy]" if calc["mtbf_used_proxy"] else ""

        if calc["mtbf_avg"] is not None:
            all_mtbf_values.append(float(calc["mtbf_avg"]))
        if calc["mttr_avg"] is not None:
            all_mttr_values.append(float(calc["mttr_avg"]))

        mtbf_str = f"{calc['mtbf_avg']:,}" if calc["mtbf_avg"] else "NULL"
        mttr_str = f"{calc['mttr_avg']}" if calc["mttr_avg"] else "NULL"
        status = f"OK{proxy_mark}"
        _ensure_header()
        print(f"  {comp_code:<18} {desc:<30} {len(events):>5} {mtbf_str:>8} {mttr_str:>6} {n_outliers:>8} {status}")

        rows.append(_make_row(comp, events=events, calc=calc, status="ok"))

        # 2d. APPLY: UPDATE en BD
        if not dry_run and (calc["mtbf_avg"] is not None or calc["mttr_avg"] is not None):
            try:
                cursor.execute(
                    QUERY_UPDATE_COMPONENT,
                    (calc["mtbf_avg"], calc["mttr_avg"], comp_id),
                )
            except Exception as exc:
                conn.rollback()
                print(
                    f"\n  [ERROR] UPDATE falló para die_component_id={comp_id}: {exc}",
                    file=sys.stderr,
                )
                traceback.print_exc()
                sys.exit(2)

    # 3. COMMIT / DRY-RUN
    updated_count = components_with_data  # todos los con_data reciben UPDATE si --apply

    if dry_run:
        print(f"\n  [DRY-RUN] No se ha modificado ningún dato en la BD.")
        print(f"  Usa --apply para ejecutar los UPDATE.")
    else:
        try:
            conn.commit()
            print(f"\n  [COMMIT] Transacción confirmada. {updated_count} componentes actualizados.")
        except Exception as exc:
            conn.rollback()
            print(f"\n  [ROLLBACK] Error en commit: {exc}", file=sys.stderr)
            sys.exit(2)

    # 4. Exportar CSV
    csv_path = _write_csv(rows, now_str)
    print(f"\n  CSV exportado -> {csv_path}")

    return {
        "total_components": len(components),
        "with_enough_data": components_with_data,
        "skipped_no_events": skipped_no_events,
        "skipped_insufficient": skipped_insufficient,
        "updated": updated_count if not dry_run else 0,
        "all_mtbf": all_mtbf_values,
        "all_mttr": all_mttr_values,
        "total_outliers": total_outliers,
        "rows": rows,
        "csv_path": str(csv_path),
    }


# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

def _make_row(comp: dict, events: list[dict], calc: Optional[dict], status: str) -> dict:
    """Construye una fila para el CSV a partir del resultado del cálculo."""
    n_events = len(events) if events else 0
    n_corrective = n_events  # ya son todos correctivos

    if calc is None:
        return {
            "die_component_id":   comp["die_component_id"],
            "component_code":     comp["component_code"],
            "description":        comp["description"],
            "n_corrective_events": n_corrective,
            "mtbf_intervals_raw": "",
            "mtbf_intervals_clean": "",
            "mtbf_outliers":      "",
            "mtbf_avg_strokes":   "",
            "mtbf_proxy":         "",
            "mttr_durations":     "",
            "mttr_avg_min":       "",
            "current_mtbf":       comp["current_mtbf"],
            "current_mttr":       comp["current_mttr"],
            "last_calc":          comp["last_calc"],
            "status":             status,
        }

    return {
        "die_component_id":    comp["die_component_id"],
        "component_code":      comp["component_code"],
        "description":         comp["description"],
        "n_corrective_events": n_corrective,
        "mtbf_intervals_raw":  ";".join(str(int(v)) for v in calc["mtbf_raw"]),
        "mtbf_intervals_clean": ";".join(str(int(v)) for v in calc["mtbf_clean"]),
        "mtbf_outliers":       ";".join(str(int(v)) for v in calc["mtbf_outliers"]),
        "mtbf_avg_strokes":    calc["mtbf_avg"] if calc["mtbf_avg"] is not None else "",
        "mtbf_proxy":          "1" if calc["mtbf_used_proxy"] else "0",
        "mttr_durations":      ";".join(str(v) for v in calc["mttr_values"]),
        "mttr_avg_min":        calc["mttr_avg"] if calc["mttr_avg"] is not None else "",
        "current_mtbf":        comp["current_mtbf"],
        "current_mttr":        comp["current_mttr"],
        "last_calc":           comp["last_calc"],
        "status":              status,
    }


def _write_csv(rows: list[dict], timestamp: str) -> Path:
    """Escribe el CSV de resultados y devuelve la ruta."""
    REPORTS_DIR.mkdir(parents=True, exist_ok=True)
    path = REPORTS_DIR / f"mtbf_mttr_backfill_{timestamp}.csv"

    fieldnames = [
        "die_component_id",
        "component_code",
        "description",
        "n_corrective_events",
        "mtbf_intervals_raw",
        "mtbf_intervals_clean",
        "mtbf_outliers",
        "mtbf_avg_strokes",
        "mtbf_proxy",
        "mttr_durations",
        "mttr_avg_min",
        "current_mtbf",
        "current_mttr",
        "last_calc",
        "status",
    ]

    with open(path, "w", newline="", encoding="utf-8-sig") as fh:
        writer = csv.DictWriter(fh, fieldnames=fieldnames)
        writer.writeheader()
        writer.writerows(rows)

    return path


# ---------------------------------------------------------------------------
# Informe final (5 líneas ejecutivas)
# ---------------------------------------------------------------------------

def print_summary(result: dict, dry_run: bool) -> None:
    all_mtbf = result.get("all_mtbf", [])
    all_mttr = result.get("all_mttr", [])

    avg_mtbf = round(sum(all_mtbf) / len(all_mtbf)) if all_mtbf else None
    avg_mttr = round(sum(all_mttr) / len(all_mttr)) if all_mttr else None
    mtbf_str = f"{avg_mtbf:,} strokes" if avg_mtbf is not None else "n/a (sin data)"
    mttr_str = f"{avg_mttr} min" if avg_mttr is not None else "n/a (sin data)"

    print(f"\n{'='*72}")
    print(f"  RESUMEN {'(DRY-RUN — sin cambios BD)' if dry_run else '(APLICADO — BD actualizada)'}")
    print(f"  1. Componentes con suficiente data : {result['with_enough_data']} "
          f"(de {result['total_components']} activos con instancias; "
          f"skip sin eventos={result['skipped_no_events']}, "
          f"skip insuficiente={result['skipped_insufficient']})")
    print(f"  2. MTBF avg detectado              : {mtbf_str}")
    print(f"  3. MTTR avg detectado              : {mttr_str}")
    print(f"  4. Outliers P95 detectados         : {result['total_outliers']} intervalo(s) recortado(s)")
    print(f"  5. Archivos creados                : {result.get('csv_path', 'n/a')}")
    print(f"{'='*72}\n")

    # Nota IATF compliance
    print(f"  IATF §8.5.1 — INV-LIFECYCLE-INTERVENTION-PREVENTIVE-RATIO")
    print(f"  Verificar ratio MP/(MP+MC) >= 0.60 en últimos 90 días con:")
    print(f"    SELECT CAST(SUM(CASE WHEN intervention_type IN "
          f"('preventive','predictive','condition_based') THEN 1 ELSE 0 END) AS DECIMAL(10,4))")
    print(f"    / COUNT(*) AS ratio_preventive")
    print(f"    FROM engineering.component_lifecycle_log")
    print(f"    WHERE intervention_type IN ('corrective','preventive','predictive','condition_based')")
    print(f"    AND created_at >= DATEADD(DAY, -90, SYSUTCDATETIME());")
    print()


# ---------------------------------------------------------------------------
# CLI
# ---------------------------------------------------------------------------

def main() -> None:
    parser = argparse.ArgumentParser(
        description=(
            f"Backfill MTBF/MTTR en engineering.die_components ({SCRIPT_VERSION}).\n"
            "ISO 55000 / IATF §8.5.1 TPM KPI."
        ),
        formatter_class=argparse.RawDescriptionHelpFormatter,
        epilog=__doc__,
    )

    mode = parser.add_mutually_exclusive_group()
    mode.add_argument(
        "--dry-run",
        dest="dry_run",
        action="store_true",
        default=True,
        help="(default) Calcula MTBF/MTTR y exporta CSV sin modificar la BD.",
    )
    mode.add_argument(
        "--apply",
        dest="dry_run",
        action="store_false",
        help="Ejecuta los UPDATE en engineering.die_components.",
    )
    parser.add_argument(
        "--db-server",
        default=os.environ.get("DB_SERVER", "localhost"),
        help="SQL Server host (default: localhost o $DB_SERVER).",
    )
    parser.add_argument(
        "--db-name",
        default=os.environ.get("DB_NAME", "PaverBD"),
        help="Nombre de la base de datos (default: PaverBD o $DB_NAME).",
    )
    parser.add_argument(
        "--verbose",
        action="store_true",
        default=True,
        help="Muestra tabla detallada por componente (default: sí).",
    )
    parser.add_argument(
        "--quiet",
        action="store_true",
        default=False,
        help=(
            "Suprime filas SKIP en pantalla (útil cuando hay cientos de componentes sin datos). "
            "Los componentes con data calculada y el CSV completo siempre se producen."
        ),
    )

    args = parser.parse_args()

    print(f"\n[{datetime.now(timezone.utc).isoformat()}] backfill_mtbf_mttr.py {SCRIPT_VERSION}")
    print(f"  Servidor  : {args.db_server}")
    print(f"  BD        : {args.db_name}")
    print(f"  MTBF mín  : {MIN_CORRECTIVE_EVENTS} eventos correctivos")
    print(f"  P95 clip  : outliers > percentil {int(P95_PERCENTILE * 100)} excluidos del promedio")
    if args.quiet:
        print(f"  Modo quiet: filas SKIP no se muestran en pantalla (el CSV es completo)")

    conn = get_connection(args.db_server, args.db_name)

    try:
        result = run_backfill(
            conn,
            dry_run=args.dry_run,
            verbose=args.verbose,
            quiet=args.quiet,
        )
        print_summary(result, dry_run=args.dry_run)
    finally:
        conn.close()


if __name__ == "__main__":
    main()
