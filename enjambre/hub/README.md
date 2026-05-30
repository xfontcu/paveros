# Hub Central PaverOS

**Generado**: 2026-05-30
**Estado**: `empty` (esqueleto)
**HA**: activa-pasiva (ADR-027 RTO ≤60min RPO=0)

## Subcomponentes

- `cupula-cuantica/` — 16 mecanismos constitucionales
- `modelos-ia/` — modelos compartidos enjambre (paverbd-experts, unified:72b, vision)
- `sync-service/` — Hub Sync Service interno (ADR-030)
- `backups/` — backups encriptados AES-256 (ADR-031)
- `observabilidad/` — Grafana + Prometheus + Loki (ADR-032)

## Mesh role (ADR-036)

Hub coordina pero no monopoliza:
- Cajas hablan peer-to-peer entre sí
- Hub broadcast actualizaciones (modelos + reglas + IoC)
- Federated learning aggregator (FedProx)

Si Hub cae: mesh sigue degraded but operational.

---
_Generado por scaffold_enjambre_folders.py 2026-05-30_
