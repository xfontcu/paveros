# ADR-030 — Hub Sync Service (diseño interno, HA propio)

- **Status:** `accepted`
- **Fecha:** 2026-05-30
- **Autor:** Opus 4.7 (Concilio Forense Bloque C Experto 30 Arquitecto SW + 32 DevOps)
- **Bibliografía**: ADR-025 enjambre · ADR-027 RTO/RPO · ADR-029 matriz cross-caja · `concilio-46-expertos-enjambre.md` GAP-C-1

---

## Contexto

ADR-025 menciona "Hub Sync Service" como componente que orquesta:
- Canal "modelos" (Hub → cajas): push binarios IA firmados cosign
- Canal "datos" (Hub → cajas): réplica RO via Always On AG
- Canal "telemetría inversa" (cajas → Hub): NATS payload firmado HMAC

Concilio Bloque C 2026-05-29 Experto 30 SW + 32 DevOps gap CRÍTICO: ADR-025 NO define la arquitectura interna del Hub Sync Service. Si cae, las cajas dejan de recibir modelos actualizados y la telemetría inversa se acumula. Es **SPOF de 2º nivel** dentro del Hub HA.

---

## Decisión

### Arquitectura HA activa-pasiva DENTRO del Hub

El Hub HA (2 unidades en edificios distintos según ADR-025) ya tiene HA físico para SQL Server. El Hub Sync Service debe tener su propio HA **activa-pasiva** dentro del Hub primario y standby en secundario:

```
┌─────────────────────────────────────────────────────┐
│  HUB PRIMARY (edificio A)                            │
│  ┌─────────────────────────────────────┐            │
│  │ SQL Server Always On AG primary     │            │
│  └─────────────────────────────────────┘            │
│  ┌─────────────────────────────────────┐            │
│  │ Hub Sync Service ACTIVE             │            │
│  │  ├─ NATS broker (modelos + telem)   │            │
│  │  ├─ AG replication monitor          │            │
│  │  ├─ cosign attestation pipeline     │            │
│  │  ├─ schema migration coordinator    │            │
│  │  └─ health check API :8013          │            │
│  └─────────────────────────────────────┘            │
└──────────┬──────────────────────────────────────────┘
           │ heartbeat 5s + replicación estado NATS
┌──────────▼──────────────────────────────────────────┐
│  HUB SECONDARY (edificio B)                          │
│  ┌─────────────────────────────────────┐            │
│  │ SQL Server Always On AG secondary    │            │
│  └─────────────────────────────────────┘            │
│  ┌─────────────────────────────────────┐            │
│  │ Hub Sync Service STANDBY            │            │
│  │  └─ Mismo stack, idle hasta failover│            │
│  └─────────────────────────────────────┘            │
└─────────────────────────────────────────────────────┘
```

### Componentes internos del Hub Sync Service

1. **NATS broker cluster** (2 nodos primary+standby con JetStream persistente)
   - Topics:
     - `paveros.models.v1.{caja_id}` (push modelos)
     - `paveros.replication.v1.{caja_id}.status` (estado AG)
     - `paveros.telemetry.v1.{caja_id}.events` (telemetría inversa)
     - `paveros.health.v1.cluster` (heartbeat cajas)
   - Persistencia JetStream: ventana 7 días eventos (retención auditoría)

2. **AG Replication Monitor** (Python worker)
   - Check cada 10s: `SELECT * FROM sys.dm_hadr_database_replica_states`
   - Marca `nexus.boxes.replication_lag_seconds` en BD
   - Si lag > 60s en caja específica: alerta + escalado a Director
   - Si lag > 300s: marca caja `degraded` (UI muestra warning)

3. **cosign Attestation Pipeline** (subprocess)
   - Verificación firma cada binario antes de push a caja
   - Llave pública distribuida en HSM físico Hub
   - Llave privada NUNCA sale del HSM (firmas dentro del HSM)

4. **Schema Migration Coordinator**
   - Aplicación ordenada migraciones V###.sql:
     1. Hub primary aplica + COMMIT
     2. Hub secondary recibe vía AG sync
     3. Hub Sync envía notify a cajas: "schema vYYY available"
     4. Cajas validan checksum local vs notified
     5. Cajas marcan `ready_for_reads=1` en `nexus.boxes` cuando schema OK
   - **Bloqueo**: si una caja NO marca ready_for_reads en 5min, alerta + Director decide rollback
   - Tabla `dome_core.schema_migrations_status`:
     ```sql
     CREATE TABLE dome_core.schema_migrations_status (
         migration_version VARCHAR(10) NOT NULL,
         caja_id UNIQUEIDENTIFIER NOT NULL,
         status VARCHAR(20) CHECK (status IN ('pending','applied','failed','skipped')),
         applied_at DATETIME2,
         checksum VARCHAR(64),
         PRIMARY KEY (migration_version, caja_id)
     );
     ```

5. **Health Check API** (`:8013/sync/health`)
   - Endpoint público dentro Hub LAN: dashboard DevOps consulta
   - Métricas: AG status, NATS queue depth, cosign keys validity, schema migration backlog

### Failover automático activa-pasiva

```yaml
# config/hub_sync_failover.yaml
trigger: heartbeat_missing > 30_seconds
  steps:
    - 1: STANDBY recibe heartbeat de PRIMARY cada 5s vía NATS replicado
    - 2: Si pierde 6 heartbeats consecutivos (30s): STANDBY toma rol ACTIVE
    - 3: STANDBY anuncia "new_primary" via paveros.health.v1.cluster
    - 4: Cajas reciben anuncio, actualizan endpoint NATS broker primary
    - 5: PRIMARY anterior (si revive) entra modo STANDBY automáticamente
  rto: ≤ 60 seconds
  rpo: 0 (JetStream persistente replica messages)
```

### Patrón schema migration crítico

```mermaid
sequenceDiagram
    Director->>Hub Sync: apply V594.sql
    Hub Sync->>Hub Primary SQL: BEGIN TRAN + V594
    Hub Primary SQL->>Hub Secondary SQL: AG sync (commit dual)
    Hub Sync->>Hub Primary SQL: COMMIT (AG confirmed both)
    Hub Sync->>NATS: publish schema.v594.available
    par Caja Ingeniería
        Caja Ingeniería SQL->>Caja Ingeniería: validar checksum local
        Caja Ingeniería->>NATS: ack schema.v594.applied
    and Caja Producción
        Caja Producción SQL->>Caja Producción: validar checksum
        Caja Producción->>NATS: ack schema.v594.applied
    end
    Hub Sync->>nexus.boxes: UPDATE ready_for_reads=1 (todas confirmaron)
```

---

## Consecuencias

### Positivas
1. **Cero SPOF 2º nivel**: failover 60s automático
2. **Schema migration controlado**: cero divergencias entre cajas
3. **NATS JetStream**: 7 días retención auditoría mensajes
4. **HSM cosign**: llave privada nunca expuesta
5. **Health check API**: dashboard DevOps visible
6. **Compatible drill ADR-027**: RTO total ≤ 60min cumplido

### Negativas / Mitigación

| Trade-off | Mitigación |
|---|---|
| NATS broker requiere DevOps expertise | Documentación + run-book + Sonnet onboarding |
| HSM físico Hub coste hardware | Ya incluido ADR-025 (~10K€ HSM industrial) |
| Failover 60s puede perder hasta 6 mensajes telemetría | JetStream persistente recupera al reconectar |
| Schema migrations bloqueante por caja lenta | Timeout 5min + Director decisión rollback manual |

---

## Plan implementación

### H2 (diseño antes hardware)
1. ✅ ADR-030 (este archivo)
2. POC NATS cluster 2 nodos (Docker local)
3. POC cosign firma + verificación binario
4. Validación schema migration coordinator con 1 Hub + 1 caja simulada

### H3 POC (hardware real)
5. Deploy Hub primary + secondary en 2 máquinas físicas distintas (edificios)
6. Drill failover NATS: STANDBY toma rol en ≤ 60s
7. Smoke schema migration V001 → V592 desde cero a 1 caja

### H4 escalado
8. 5 cajas departamentales + drill cross-caja
9. Métricas Grafana (ADR-026 DevOps Edge)

---

## Firma

**Director Xavier Fontcuberta** firma 2026-05-30. Sin sunset.

**Concilio**: Experto 30 Arquitecto SW · 32 DevOps · 11 IT Director · 31 DBA.

**ADRs relacionados**: ADR-025 · ADR-026 (pending DevOps Edge) · ADR-027 RTO/RPO · ADR-029 matriz cross-caja.
