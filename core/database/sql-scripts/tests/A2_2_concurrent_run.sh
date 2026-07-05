#!/usr/bin/env bash
# ============================================================================
# A2_2_concurrent_run.sh — SEMANA 2 / EQUIPO A / A2.2 (test concurrente)
# 6 sesiones SQL simultaneas (deptos 201-206, 8 POs nuevas cada una, stagger
# 100 ms entre lanzamientos) contra sync.sp_merge_production_orders.
# Criterio: 6/6 rc=0 merged=8, 48 POs insertadas, SIN deadlock (Msg 1205).
# Uso: bash A2_2_concurrent_run.sh [servidor]   (defecto: localhost)
# Notas Git Bash (MSYS): (1) los sqlcmd en background requieren stdin
# </dev/null; (2) -i debe recibir ruta RELATIVA — una ruta absoluta POSIX
# (/f/...) corrompe el parsing de argumentos de sqlcmd ODBC ("-E y -U/-P
# se excluyen mutuamente").
# ============================================================================
set -u
SRV="${1:-localhost}"
DIR="$(cd "$(dirname "$0")" && pwd)"
OUT="$(mktemp -d)"
cd "$DIR" || exit 1

echo "== Carga de 48 POs inbound (deptos 201-206 x 8, numeracion unica) =="
sqlcmd -S "$SRV" -E -d PaverBD_STAGING -I -b -Q "
SET NOCOUNT ON;
-- Reintento seguro: solo se carga el lote de un depto si no tiene pendientes;
-- la numeracion continua desde el total historico del depto (po_number unico).
DECLARE @staff UNIQUEIDENTIFIER = (SELECT TOP 1 id FROM box00_adn.staff WHERE is_active = 1 ORDER BY id),
        @c     UNIQUEIDENTIFIER = '1960BF0D-541E-F111-BD92-3CE9F7C1ABEB',
        @die   UNIQUEIDENTIFIER = (SELECT TOP 1 id FROM engineering.dies WHERE is_active = 1 ORDER BY id);
;WITH d AS (SELECT TOP (6) 200 + ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS depto FROM sys.all_objects),
      n AS (SELECT TOP (8) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS n FROM sys.all_objects)
INSERT INTO sync.production_orders_inbound
    (source_depto_id, po_id, po_number, row_version, depto_modified_at, die_id,
     quantity_ordered, quantity_produced, quantity_scrap, status, notes, company_id, created_by)
SELECT d.depto, NEWID(),
       CONCAT('SYNCT-K', d.depto, '-',
              (SELECT COUNT(*) FROM sync.production_orders_inbound p WHERE p.source_depto_id = d.depto) + n.n),
       1, '2026-07-16T10:00:00', @die, 25, 0, 0, 'planificada',
       N'SYNC-TEST-A22 concurrente', @c, @staff
FROM d CROSS JOIN n
WHERE NOT EXISTS (SELECT 1 FROM sync.production_orders_inbound p
                  WHERE p.source_depto_id = d.depto AND p.processed_at IS NULL);
DECLARE @pend INT = (SELECT COUNT(*) FROM sync.production_orders_inbound
                     WHERE source_depto_id BETWEEN 201 AND 206 AND processed_at IS NULL);
IF @pend <> 48 THROW 60295, N'Concurrente: el lote pendiente no quedo en 48.', 1;
PRINT CONCAT('pendientes=', @pend);" -W || { echo "FAIL: carga inbound"; exit 1; }

CENTRAL_BEFORE=$(sqlcmd -S "$SRV" -E -d PaverBD_STAGING -I -h -1 -W -Q "SET NOCOUNT ON; SELECT COUNT(*) FROM production.production_orders WHERE po_number LIKE 'SYNCT-K%';" | tr -d '[:space:]')
echo "POs SYNCT-K en central antes: $CENTRAL_BEFORE"

echo "== Lanzando 6 sesiones (stagger 100 ms) =="
PIDS=()
for i in 0 1 2 3 4 5; do
  DEPTO=$((201 + i))
  STAGMS=$((i * 100))
  sqlcmd -S "$SRV" -E -d PaverBD_STAGING -I -b \
    -v DEPTO="$DEPTO" STAGMS="$STAGMS" \
    -i A2_2_concurrent_session.sql -W \
    </dev/null >"$OUT/depto_$DEPTO.log" 2>&1 &
  PIDS+=($!)
done

FAILS=0
for p in "${PIDS[@]}"; do wait "$p" || FAILS=$((FAILS + 1)); done

echo "== Salidas de sesion =="
cat "$OUT"/depto_*.log

if grep -qE '1205|deadlock|interbloqueo' "$OUT"/depto_*.log; then
  echo "FAIL: deadlock detectado (Msg 1205)"; exit 1
fi
if [ "$FAILS" -ne 0 ]; then
  echo "FAIL: $FAILS sesiones con error"; exit 1
fi

echo "== Validacion final en BD =="
sqlcmd -S "$SRV" -E -d PaverBD_STAGING -I -b -v BEFORE="$CENTRAL_BEFORE" -Q "
SET NOCOUNT ON;
IF EXISTS (SELECT 1 FROM sync.production_orders_inbound
           WHERE source_depto_id BETWEEN 201 AND 206 AND processed_at IS NULL)
    THROW 60296, N'Concurrente: quedaron inbound pendientes.', 1;
IF (SELECT COUNT(*) FROM production.production_orders WHERE po_number LIKE 'SYNCT-K%') - \$(BEFORE) <> 48
    THROW 60297, N'Concurrente: central no crecio exactamente en 48 POs.', 1;
IF (SELECT COUNT(*) FROM sync.production_orders_inbound
    WHERE source_depto_id BETWEEN 201 AND 206 AND merge_action <> 'INSERTED_NEW') > 0
    THROW 60298, N'Concurrente: alguna fila no quedo INSERTED_NEW.', 1;
PRINT 'PASS CONCURRENTE: 6 sesiones simultaneas, +48 POs, sin deadlock';" -W || exit 1

echo "A2.2 CONCURRENTE: PASS"
