# Runbook — Operación diaria Caja-16 Recambios

**Caja**: paver/caja-16-recambios
**Frecuencia**: diaria
**Responsable ejecución**: Jefe de Recambios + operarios autorizados L3+
**Última revisión**: 2026-05-30 por Experto 19 Recambios

## Inicio jornada (07:00)

1. **Healthcheck caja**
   ```
   curl http://localhost:8443/api/v1/health
   ```
   Esperado: `{"status":"healthy", "models_loaded":9, "mesh_peers":6, "lag_hub_ms":<500}`

2. **Verificar mesh peers UP**
   ```powershell
   .\scripts\check_mesh_peers.ps1
   ```
   Si algún peer DOWN → notify pero NO bloquea (degraded mode OK)

3. **Revisar action_items abiertas asignadas**
   - Open `GET /knowledge/action-items?assigned_to_me=true&status=open`
   - Priorizar P0/P1 antes empezar operaciones rutinarias

4. **KPIs nocturno**
   - `spare_consumption_velocity` última 24h
   - `wear_class_a_stock_safety_ratio` (alert si < 1.0)
   - `reorder_drafts_pending_count`

## Operativa durante jornada

### Recepción lote recambios (cuando llega proveedor)

Ver runbook específico: `recepcion-lote-recambios.md`.

### Salida stock para OT mantenimiento

1. Operario escanea QR componente desde mobile/tablet
2. `paverbd-vision` decodifica QR + sugiere smart-code
3. Operario confirma + selecciona OT destino
4. Sistema valida smart-code via caja-15
5. Reserva stock + log audit_ledger
6. Imprime etiqueta lote con hash chain

### Predicción consumo (consulta planificación)

```
GET /api/v1/spare-parts/wear-prediction/{die_id}?horizon_days=30
```

Output: lista componentes con confidence + cycles_remaining estimados.

Si confidence >= 75% → planificación auto reserva preventiva.

## Cierre jornada (17:00)

1. **Verificar invariantes**
   ```
   POST /api/v1/health/invariants/run
   ```
   Esperado: 5/5 INV-CAJA-16-* PASS.

2. **Backup local hourly**
   Automático via cronjob. Verificar último éxito:
   ```powershell
   Get-ChildItem F:/PaverOS/enjambre/paver/caja-16-recambios/datos-locales/backups/ | Sort LastWriteTime -Desc | Select -First 1
   ```

3. **Cerrar action_items completadas** (manual revisión)

4. **Pre-fed-learning sync** (si flag enabled)
   - Sample size local del día: log "N samples accumulated"

## Nocturno (automatizado 02:00-04:00)

- `02:00` — Backup full encrypted
- `02:30` — gdpr_retention_enforcer (purga PII vencido)
- `03:00` — Federated training local (paverbd-sku-classifier)
- `03:30` — Upload gradients al Hub (mesh canal "federated")
- `04:00` — Pull modelo agregado nuevo (si Hub broadcast) + cosign verify + replace

## Alertas que requieren acción inmediata

| Alerta | Acción |
|---|---|
| `wear_class_a_stock_safety_ratio < 1.0` | Runbook `incidente-stock-critico-componente-A.md` |
| Hub down >5min | Runbook `incidente-hub-down-rto-60min.md` |
| Cosign verify failed | Stop pull modelos + alert SecOps |
| Mesh peer quarantined | Audit ledger + Director notif |
| Invariante INV-CAJA-16-* FAIL | Pause operaciones + investigate |
