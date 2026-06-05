# 04-iocs/ - Indicators of Compromise (placeholder)

Esta carpeta acumulara IoCs detectados en el mesh enjambre PaverOS
(hashes maliciosos, IPs sospechosas, patrones de heartbeat anomalo,
firmas cosign rechazadas, intentos break-the-glass fallidos).

## Estado actual: VACIO (2026-06-03)

No hay IoCs registrados todavia. Cuando una caja departamental detecte
anomalia el worker `mesh_anomaly_detector` deberia escribir aqui en
formato STIX 2.1 + cosign-signed, propagacion via NATS al Hub.

## Formato esperado por entrada IoC

Cada IoC = un archivo Markdown con frontmatter YAML + cuerpo:

```yaml
---
ioc_id: <uuid>
detected_at: <iso8601>
caja_origen: <caja_id>
severity: LOW|MEDIUM|HIGH|CRITICAL
type: hash|ip|domain|pattern|cosign-mismatch|btg-fail
indicator: <valor>
ttl_seconds: 86400
cosign_signature: <base64>
referencias:
  - ADR-042 PATRÓN-4
  - INV-MESH-IOC-PROPAGATION
---
```

## Politicas

- IoC propagacion al mesh: <30s (SLA ADR-036).
- IoC retention: 90 dias minimo; eviction si TTL expirado y no re-confirmado.
- Manual override solo Director con doble firma cosign HSM.
- Re-indexado RAG automatico tras escritura (worker `rag_pipeline.py --index`).

## Referencias canonicas

- ADR-036 mesh federated learning bidireccional.
- ADR-042 mesh degraded-mode + offline outbox (6 patrones).
- feedback-enjambre-mesh-aprendizaje-bidireccional-seguridad.
