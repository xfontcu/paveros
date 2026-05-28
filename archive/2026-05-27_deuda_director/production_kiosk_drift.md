# Deuda Director — production_kiosk.py drift estructural

**Tarea #45**. Verificado 100% con sqlcmd 2026-05-27.

## Archivo afectado
- `backend/app/api/routes/production_kiosk.py` (837 LOC, montado en main.py:648)
- Frontend: `PickToLightPanel.tsx` + `api.ts:2017-` usan endpoints `/api/v1/production-kiosk/*`

## Drift detectado (4 tablas)

| Ref código | Estado BD | Schema esperado código | Schema real |
|---|---|---|---|
| `quality.production_runs` | ✗ NO existe | `of_id`, `status` workflow (inicio_serie→finalizado) | `production.production_runs` (`production_order_id`, sin status) |
| `quality.production_stops` | ✗ NO existe | INSERTs múltiples | `production.micro_stops` (schema distinto: stop_category/cause_detail) |
| `quality.v_production_run_status` | ✗ NO existe | Vista | sin equivalente |
| `quality.v_shift_report` | ✗ NO existe | Vista | sin equivalente |

## Veredicto

**Drift estructural**, NO rename:
- `production_kiosk` diseñado contra modelo de "production_runs con OF + status state-machine + production_stops con justificación"
- BD real implementa `production.production_runs` (run telemetry pure) + `production.micro_stops` (OEE micro-paradas)

Conceptos diferentes. Refactor inline = inventar mapeos peligrosos:
- `of_id` ≠ `production_order_id` (semánticamente similar pero status workflow ausente)
- `quality.production_stops` (justificadas por operario) ≠ `production.micro_stops` (detectadas por telemetry)

## 3 opciones para Director

**A) Crear schema quality + tablas faltantes** (~5h migración V520):
- `quality.production_runs` (OF + status + lifecycle)
- `quality.production_stops` (justificación operario)
- `quality.v_production_run_status` + `quality.v_shift_report`
- production_kiosk.py funciona out-of-box

**B) Refactor production_kiosk a `production.*` con estado en aplicación** (~8h):
- Status workflow se simula en backend (no BD)
- production_stops sin justificación operario (solo telemetry)
- **Pierde** trazabilidad operario→parada

**C) Deprecar production_kiosk + PickToLightPanel** (1h):
- Quitar router montaje
- Frontend muestra "feature no disponible"
- 837 LOC backend + ~200 LOC frontend a archive/

## Pendiente respuesta SI/NO Director

Elegir A, B, o C antes de ejecutar.
