# Deuda Director — production.session_heartbeats adopción 0%

**Tarea #37** (CRITICAL #15). Verificado 100% con sqlcmd 2026-05-27.

## Estado actual

- Tabla `production.session_heartbeats` existe (6 cols: id, session_id, heartbeat_at, source, signal_payload_json, signal_quality)
- **Rows: 0** (nunca usada)
- **0 INSERTs** en backend grep (todo PaverOS)
- Frontend usa `/machines/{id}/heartbeats` → escribe a `maintenance.iot_heartbeats` (telemetría IoT, no session)

## Conceptos confundidos en BD

3 tablas heartbeat distintas:
| Tabla | Propósito | Rows |
|---|---|---|
| `maintenance.iot_heartbeats` | Telemetría sensores hw (spindle_power, vibration) | activa |
| `production.session_heartbeats` | Sesión operario en kiosk (signal_payload_json) | **0** |
| `dome_time.heartbeat` | Heartbeat servidor (uptime monitoring) | activa |

## Veredicto

session_heartbeats es **deuda no implementada** — diseñada para "operario está vivo en kiosk PickToLight" pero nunca conectada con frontend.

## 3 opciones Director

**A) Implementar feature** (~6h):
- Worker frontend: cada 30s POST /production-kiosk/heartbeat
- Backend INSERT INTO production.session_heartbeats
- Alerting: dashboard "operario disconnected" si gap >2min
- Útil para "presencia operario" en planta

**B) DROP tabla** (~30min):
- 0 datos, 0 refs código → safe drop
- Limpia BD

**C) Mantener tabla + INV "table_unused"** (~15min):
- Defensa BD pero deuda visible
- Próxima sesión decidir

## Pendiente SI/NO Director

Elegir A, B, o C antes de ejecutar.
