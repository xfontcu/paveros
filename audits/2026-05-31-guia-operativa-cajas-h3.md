# Guía Operativa Cajas Físicas H3 — PaverOS Enjambre

**Audiencia**: jefes departamento + operarios mantenimiento TI + Director
**Última revisión**: 2026-05-31 por Experto 30 Arquitecto + 32 DevOps + 18 GMAO

---

## 1. Boot inicial caja física

Pre-requisitos: mini-PC industrial (Ryzen 7/i7) · 32-64 GB RAM · SSD NVMe 256+ GB · GPU RTX 4070+ · USB sealed Director cosign keys.

Procedure: Director presente → unseal USB → `pull_tier0_models.ps1` → cosign verify → `pull_tier1_models.ps1` → `boot.ps1` → smoke E2E.

## 2. Operación diaria

- **07:00**: healthcheck + action_items + KPIs nocturno + mesh peers
- **Durante**: tablet zero-typing + IA local <500ms + mesh propagation <60s
- **17:00**: invariantes + backup verified + action items cierre
- **Nocturno**: 02:00 backup full encrypted → 03:00 federated training → 04:00 pull modelo agregado + cosign verify

## 3. Troubleshooting

| Síntoma | Acción |
|---|---|
| Hub unreachable >5min | Runbook hub-down (modo degraded OK) |
| Mesh peer fails | Check peer specific + quarantine auto si >10min |
| Modelo IA verify fail | NEVER use unverified · rollback + alert SecOps P0 |
| SQL lag >30s | Fallback cache_hot local |
| GPU OOM | Reduce quantization · unload TIER 1 menos usado |
| Disk full >90% | Purge logs >30d + backups >72h |

## 4. Escalada incidentes

| Severity | Tiempo | Decisión |
|---|---|---|
| P0 CRITICAL | <15min | Director + onsite |
| P1 HIGH | <1h | Jefe departamento |
| P2 MEDIUM | <4h | Operario senior |
| P3 LOW | <1día | Operario L3+ |

Chain: Operario → Runbook → Jefe dept → Director → Auditor externo.

## 5. DR Drill mensual (ISO 22301 §8.5)

7 tipos rotativos: DB_BACKUP_RESTORE · HUB_FAILOVER · CAJA_FAILOVER_GEMELA · NETWORK_MESH_SPLIT · IOC_PROPAGATION · GDPR_SUBJECT_RIGHTS · CYBER_TABLETOP.

Procedure: pre-drill autorización → execution con cronómetro RTO → post-drill insert `compliance.dr_drills` + evidence pack.

3 drills consecutivos FAIL → escalada Concilio + revisión ADR-027.

## 6. Mantenimiento preventivo

- **Mensual**: hardware physical · SSD SMART · UPS test · cleanup logs
- **Trimestral**: rotación cosign keys (ADR-031) · modelos IA update · hardware lifecycle
- **Anual**: TDE certs renewal · audit externo TISAX+IATF · hardware refresh

## 7. Compliance evidence

```bash
python scripts/maintenance/export_evidence_pack.py --empresa paver --caja caja-XX
```

Output: ZIP firmado SHA-256 + metadata JSON cosign-signed.

## 8. KPIs objetivo

| KPI | Target | Crítico |
|---|---|---|
| Uptime mensual | 99.5% | <99% |
| Inference p95 | <500ms | <2000ms |
| Hub mesh latency | <50ms | <500ms |
| Audit chain breaks | 0 | >0 ALERT |
| DR drill cumplimiento | 12/12 meses | <10 |

## 9. Onboarding operario

1. Lectura: Constitución + esta guía + runbooks específicos + Biblias dominio
2. Práctica: 1 sem shadowing + 1 drill participación + smoke E2E
3. Verificación: ILUO matrix Director firma (caja-29 formación)

## Referencias

- ADR-025/027/031/033/036
- enjambre/paver/caja-16-recambios/runbooks/ (referencia)
- Worker 24 drill_scheduler · Worker 23 cosign_rotation_monitor
