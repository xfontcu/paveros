# ADR-026 — DevOps Edge: Pipeline Air-gapped Hub-Cajas

- **Status:** `accepted`
- **Fecha:** 2026-05-30
- **Autor:** Opus 4.7 (Concilio Bloque C Experto 32 DevOps + 30 Arquitecto SW + 11 IT Director)
- **Bibliografía**: ADR-025 enjambre · ADR-030 Hub Sync · ADR-031 cert distribution · Concilio GAP-C-2

---

## Contexto

ADR-025 estableció arquitectura enjambre Hub-Cajas air-gapped (sin Internet en operativa). Concilio Bloque C Experto 32 DevOps gap CRÍTICO: ADR-025 define el Canal "modelos" para push de IA, pero **NO documenta el pipeline de despliegue del código** (backend Python + frontend JS build).

Sin pipeline:
- Director no puede actualizar PaverOS en cajas sin Internet
- Bug fix tarda semanas en propagar a 15 cajas
- Rollback de versión rota imposible
- Monitoring cross-caja inexistente
- Alerting si Hub HA falla: solo email vía Internet (paradoja air-gap)

Sin esto el enjambre NO es operativo a largo plazo.

---

## Decisión — Pipeline DevOps Edge completo

### 1. Pipeline de código (USB cosign-firmado)

```
┌───────────────────────────────────────────────────────┐
│ DEV WORKSTATION (Director laptop con Internet)        │
│  ├─ git pull origin main                              │
│  ├─ cd /paveros && ./build-release.sh v2026.6.1       │
│  └─ Output: paveros-release-v2026.6.1.tar.gz          │
└──────────────────────┬────────────────────────────────┘
                       │ cosign sign-blob
┌──────────────────────▼────────────────────────────────┐
│ COSIGN HSM (firma artefacto)                          │
│  ├─ release.tar.gz                                    │
│  ├─ release.tar.gz.cosign.sig                         │
│  ├─ manifest.json (version, checksum, dependencies)   │
│  └─ Copy to USB protegido escritura                   │
└──────────────────────┬────────────────────────────────┘
                       │ sneakernet (USB cosign-firmado)
┌──────────────────────▼────────────────────────────────┐
│ HUB PRIMARY (operario IT recibe USB)                  │
│  ├─ cosign verify-blob release.tar.gz                 │
│  ├─ ./apply-release.sh paveros-release-v2026.6.1.tar.gz│
│  │   - backup_pre_apply()                             │
│  │   - extract to F:/PaverOS/v2026.6.1/                │
│  │   - apply BD migrations V###.sql ordenadas         │
│  │   - smoke E2E (250+ rutas Vite + 30 API endpoints) │
│  │   - if PASS: symlink F:/PaverOS/current → v2026.6.1 │
│  │   - if FAIL: rollback automático a versión previa  │
│  └─ Notify Hub Sync Service "release v2026.6.1 ready" │
└──────────────────────┬────────────────────────────────┘
                       │ Canal "modelos" (NATS + cosign)
┌──────────────────────▼────────────────────────────────┐
│ CAJAS DEPARTAMENTALES (15 cajas H5)                   │
│  ├─ Recibe notify NATS                                │
│  ├─ Solicita pull artefacto Hub (LAN cifrada)         │
│  ├─ cosign verify-blob local                          │
│  ├─ Ventana mantenimiento 02:00-04:00 AM domingo:     │
│  │   - apply-release.sh local                         │
│  │   - smoke E2E caja-local                           │
│  │   - reanuda servicios                              │
│  └─ Ack NATS "v2026.6.1 applied"                      │
└───────────────────────────────────────────────────────┘
```

### 2. Rollback por caja específica

Comando operario IT:
```bash
# Rollback caja Ingeniería a versión N-1
hub-sync rollback --caja=BOX-DEP-20-A8EE3DEA --to=v2026.6.0

# Steps:
# 1. NATS notify caja
# 2. Caja stop services
# 3. symlink current → v2026.6.0 (versión anterior siempre disponible 30 días)
# 4. restore BD migration rollback (V###_down.sql opcional)
# 5. smoke E2E
# 6. resume services
# RTO: ≤ 5 minutos por caja
```

INV-MODEL-VERSION-UNIFORM relajada: permitir excepción empírica si caja específica reporta bug.

### 3. Health dashboard cross-caja

Endpoint Hub `:8013/sync/cluster-status`:
```json
{
  "hub_primary": {
    "version": "v2026.6.1",
    "ag_status": "synchronized",
    "uptime_hours": 720.5
  },
  "hub_secondary": { ... },
  "cajas": [
    {
      "box_id": "BOX-DEP-20-...",
      "department": "Ingeniería",
      "version": "v2026.6.1",
      "replication_lag_seconds": 0.8,
      "last_heartbeat": "2026-05-30T14:35:00Z",
      "status": "healthy"
    },
    ...
  ],
  "alerts": [
    {
      "severity": "warning",
      "caja": "BOX-DEP-30-...",
      "message": "Replication lag 45s",
      "since": "2026-05-30T14:30:00Z"
    }
  ]
}
```

Frontend Vite ruta `/admin/cluster-status` con Grafana embed (proxy) si Grafana desplegado.

### 4. Alerting out-of-band (Hub HA dual fails)

Paradoja air-gap: si Hub HA cae (ambos), ¿cómo alertar al Director si no hay Internet?

**Solución**: gateway GSM físico instalado en Hub primary (módem 4G industrial):
- Si script `hub_health.sh` detecta failover dual fallido → SMS al Director
- SMS contiene timestamp + razón + token verificación
- Backup gateway GSM en Hub secondary

Coste hardware: ~600€/gateway × 2 = 1.200€.

### 5. Schema migrations versionado

Cada release lleva su set de migraciones:
- `paveros-release-v2026.6.1.tar.gz/migrations/V594_xxx.sql`
- Hub Sync Coordinator (ADR-030) aplica en orden + ack cajas

Rollback DB: SOLO si V###_down.sql existe. Si no existe:
- Director autoriza restore from backup (RTO ~30 min)
- O continue con migración hacia adelante (corregir bug en v2026.6.2)

### 6. CI local (sin GitHub Actions / Internet)

Dev workstation Director:
- `./build-release.sh`:
  - npm test frontend
  - python -m pytest backend
  - tsc --noEmit
  - py_compile backend completo
  - Tar.gz output
  - cosign sign
- Output: tar.gz listo USB

NO requiere Internet ni CI cloud.

---

## Consecuencias

### Positivas
1. **Despliegue reproducible**: cualquier operario IT con run-book aplica release
2. **Rollback por caja**: bug específico no afecta resto cajas
3. **Health dashboard centralizado**: cluster visible 1 click
4. **Alerting out-of-band**: SMS gateway resuelve paradoja air-gap
5. **CI local**: sin dependencia cloud
6. **Cero downtime ventana mantenimiento**: rolling per caja domingo 02-04 AM

### Negativas / Mitigación

| Trade-off | Mitigación |
|---|---|
| Despliegue manual sneakernet costoso | Solo 1 vez por release (mensual típico) |
| Coste hardware GSM gateway 1.2K€ | Aceptable: continuidad operativa Director |
| Rollback DB sin V_down.sql limitado | Backup pre-apply automático en `apply-release.sh` |
| Ventana mantenimiento domingo 02-04 AM | Acordado convenio operarios + único tiempo bajo uso |

---

## Plan implementación

### H2 (diseño + scripts)
1. ✅ ADR-026 (este archivo)
2. `tooling/release/build-release.sh` (próximo sprint)
3. `tooling/release/apply-release.sh` (próximo sprint)
4. `tooling/release/rollback.sh` (próximo sprint)
5. POC cosign sign + verify pipeline local

### H3 POC (hardware real)
6. GSM gateway instalado Hub primary
7. Smoke release v2026.6.1 → 1 caja Ingeniería POC
8. Drill rollback caja → versión anterior < 5min
9. Drill SMS Hub HA dual fail

### H4 escalado
10. 5 cajas con pipeline activo
11. Health dashboard Grafana con datos reales
12. Run-book operario IT impreso + entrenamiento

---

## Firma

**Director Xavier Fontcuberta** firma 2026-05-30.

**Concilio**: Experto 32 DevOps · 30 Arquitecto SW · 11 IT Director · 31 DBA.

**ADRs**: ADR-025 enjambre · ADR-027 RTO/RPO · ADR-029 matriz · ADR-030 Hub Sync · ADR-031 cert distribution.

**Cierre Concilio Bloque C** (4/4 gaps cerrados):
- #85 Hub Sync ✅ (ADR-030)
- #86 TDE/Backup cert ✅ (ADR-031)
- #87 DevOps Edge ✅ (este ADR-026)
- #88 Balance energético ← próximo
