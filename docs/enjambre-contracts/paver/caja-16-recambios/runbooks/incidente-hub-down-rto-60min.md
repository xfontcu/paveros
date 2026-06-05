# Runbook — Hub down (degraded mode, RTO 60min)

**Severidad**: P1 — operación continúa degraded
**Caja**: paver/caja-16-recambios
**RTO target**: 60min (ADR-027)
**Última revisión**: 2026-05-30 por Experto 11 ISO 22301 + 30 Arquitecto SW

## Síntomas

- Healthcheck reporta `mesh.hub_reachable: false`
- API GET /api/v1/health/hub devuelve 503 o timeout
- Loki forwarder cola encolada (alertas Grafana)

## Detección automática

Worker `health_monitor` poll 30s. Si 3 checks consecutivos fail:
- Estado caja → `degraded_mode_hub_offline`
- Audit ledger registra evento `HUB_UNREACHABLE`
- Alert P1 a Director

## Acción inmediata (primeros 5min)

1. **NO PANIQUEAR** — la caja opera independientemente air-gapped (ADR-025)
2. Verificar red local: `ping hub.paveros.local`
3. Verificar VPN mesh: `wg show wg0`
4. Si red local OK pero Hub no responde:
   - Es problema del Hub (no de caja-16)
   - Esperar fallback Hub HA activa-pasiva (ADR-027)

## Operación en modo degraded

Funcionalidad que SIGUE operativa (sin Hub):

✅ CRUD spare_parts local (réplica RO + cache_hot)
✅ Predicciones IA (modelos locales TIER 0+1)
✅ Smart-code validation cross-caja (peer-to-peer mesh)
✅ Reorder drafts (queue local, sync cuando Hub vuelva)
✅ Audit ledger LOCAL (sqlite buffer, sync diferido)
✅ Mesh peers directos (caja-15/17/19/05/08 alcanzables)

Funcionalidad SUSPENDIDA:

❌ Push telemetría a Grafana central
❌ Federated learning uploads
❌ Hash chain verify cross-caja (caja-16 local OK)
❌ Backup full a storage central (local OK)
❌ IoC threat intel updates del Hub

## Si Hub no vuelve en 30min

5. Activar protocolo **Hub-down formularios papel** (ADR-027):
   - Operario llena formulario `BCP-FORM-01` físico
   - Director custodia formularios offsite
   - Cuando Hub vuelve, transcribir + audit_ledger

6. Notificar caja-05 Compras + caja-19 GMAO que están en degraded
   (via mesh peer directo, no via Hub)

7. Pausar Federated Learning training nocturno hasta Hub UP

## Recuperación cuando Hub vuelve

1. Mesh canal "control" recibe `enjambre.hub.heartbeat.up`
2. Worker `hub_sync_recovery` activado:
   - Push audit_ledger LOCAL buffer → Hub
   - Push telemetría encolada
   - Pull missed model updates + verify cosign
3. Audit ledger registra `HUB_RECOVERED + sync_delta_seconds=X`
4. Director notificado: "Hub recovered. Sync delta: X seg. Drift: Y rows"
5. Volver modo `healthy`

## Post-incidente

- Análisis root cause Hub down (responsabilidad Caja-27 TI Aplicaciones)
- Si >60min → trigger ADR-027 RTO breach + escalada Director
- Lecciones aprendidas → `compliance/incidents/<date>-hub-down.md`
- Si recurrente → revisar Hub HA activa-pasiva config

## Escalación

| Tiempo Hub-down | Acción |
|---|---|
| 0-5min | Auto-detect + alert P1 |
| 5-30min | Modo degraded sin acción Director |
| 30-60min | Activar formularios papel BCP-FORM-01 |
| >60min | RTO breach — Director investigación + DR drill review |
| >2h | Activar caja gemela `relem/caja-16` como fallback (ADR-029) |
