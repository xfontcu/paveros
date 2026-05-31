# Architecture Decision Records (ADR) — PaverOS

Este directorio almacena las decisiones arquitectónicas del proyecto PaverOS siguiendo el formato **MADR (Markdown Any Decision Records) v4 simplificado** — ver [adr.github.io/madr](https://adr.github.io/madr/).

## ¿Qué es un ADR?

Un ADR es un documento corto que captura una **decisión arquitectónica** importante junto con su **contexto** y **consecuencias**. Es:

- **Inmutable una vez aceptado**: si la decisión cambia, se crea un nuevo ADR que **supersede** al anterior — nunca se edita el original.
- **Append-only por diseño**: el directorio crece, no se comprime.
- **Firmado por el Concilio 47** cuando el alcance lo requiere (decisiones de gobierno, BD canónica, seguridad, compliance).

## Convención de nombres

```
ADR-NNNN-titulo-corto-en-kebab-case.md
```

- `NNNN` = número incremental de 4 dígitos (`0001`, `0002`, …)
- `0000-template.md` es la plantilla — copiar y rellenar para crear un ADR nuevo
- Numeración nunca se reutiliza (incluso si un ADR queda `superseded` o `rejected`)

## Estados (Status)

| Estado | Significado |
|---|---|
| `proposed` | En debate, no aplicado todavía |
| `accepted` | Decisión vigente |
| `deprecated` | Vigente pero desaconsejado para nuevo trabajo |
| `superseded by ADR-NNNN` | Reemplazado por otro ADR |
| `rejected` | Propuesta debatida y descartada (se mantiene como histórico) |

## Índice de ADRs (actualizado 2026-05-30)

### ADRs vigentes (`accepted`)

| ADR | Título | Fecha | Tema |
|---|---|---|---|
| [ADR-001](ADR-001-bd-unica-staging-efimero.md) | BD única staging efímero | 2026-05-16 | Arquitectura BD |
| [ADR-002](ADR-002-monorepo-paveros.md) | Monorepo PaverOS | 2026-05-18 | Estructura repo |
| [ADR-003](ADR-003-consolidacion-4-bds-en-1.md) | Consolidación 4 BDs en 1 (PaverBD) | 2026-05-19 | BD canónica |
| [ADR-004](ADR-004-paveros-recambios-fundacional.md) | PaverOS Recambios fundacional | 2026-05-17 | Fase 1 producto |
| [ADR-005](ADR-005-doble-marca-seed-demo.md) | Doble marca is_catalog_seed/is_demo_data | 2026-05-19 | RLS + visibility |
| [ADR-006](ADR-006-stock-reservations-recovery.md) | stock_reservations recovery V381 | 2026-05-19 | BD bugfix raíz |
| [ADR-007](ADR-007-recovery-model-strategy.md) | Recovery model SIMPLE→FULL strategy | 2026-05-19 | Backup política |
| [ADR-008](ADR-008-bd-perfecta-estrategia-calidad-integral.md) | BD Perfecta — épica calidad integral | 2026-05-19 | Gobernanza |
| [ADR-008.1](ADR-008.1-service-broker-policy.md) | Service Broker policy | 2026-05-19 | Event bus |
| [ADR-008.2](ADR-008.2-recompile-quoted-identifier-massive.md) | Recompile QUOTED_IDENTIFIER masivo | 2026-05-19 | Refactor objetos BD |
| [ADR-008.2.1](ADR-008.2.1-residuales-qi-bugs-funcionales.md) | Residuales QI bugs funcionales | 2026-05-19 | Fix raíz QI |
| [ADR-009](ADR-009-rol-director-unico.md) | ROL47 Director L7 + trigger preventivo | 2026-05-20 | IAM |
| [ADR-010](ADR-010-vulnerabilidades-frontend-y-acceso.md) | Vulnerabilidades frontend + acceso | 2026-05-20 | Seguridad |
| [ADR-011](ADR-011-pool-watchdog-event-worker-leak.md) | Pool watchdog event_worker leak | 2026-05-20 | Concurrencia BD |
| [ADR-012](ADR-012-ai-warmup-worker-precarga-ollama.md) | AI warmup worker precarga Ollama | 2026-05-20 | Performance IA |
| [ADR-013](ADR-013-portabilidad-paveros-todo-en-paveros.md) | Portabilidad PaverOS (todo en F:/PaverOS) | 2026-05-20 | DevOps |
| [ADR-014](ADR-014-concurrency-token-trigger-pattern.md) | Optimistic locking concurrency_token | 2026-05-21 | Concurrencia |
| [ADR-015](ADR-015-frontend-adaptive-architecture.md) | Frontend Adaptive Architecture | 2026-05-21 | Frontend |
| [ADR-016](ADR-016-realtime-semaforico-sse.md) | Realtime semafórico SSE | 2026-05-22 | Realtime |
| [ADR-018](ADR-018-voice-to-data-push-to-talk.md) | Voice-to-data push-to-talk Piper TTS | 2026-05-22 | UX zero-typing |
| [ADR-019](ADR-019-motor-calculo-unificado-schema-calc.md) | Motor cálculo unificado schema calc | 2026-05-22 | Engineering BD |
| [ADR-020](ADR-020-audit-ledger-consolidation.md) | audit_ledger consolidation | 2026-05-23 | Audit |
| [ADR-021](ADR-021-backup-encryption-tde-cert-rotacion.md) | Backup encryption TDE cert rotación | 2026-05-23 | Compliance |
| [ADR-022](ADR-022-always-encrypted-tokenization.md) | Always Encrypted tokenization | 2026-05-23 | Seguridad PII |
| [ADR-025](ADR-025-paveros-enjambre-hub-cajas-airgapped.md) | ⭐ PaverOS Enjambre Hub-Cajas air-gapped | 2026-05-29 | Arquitectura objetivo |
| [ADR-026 (DevOps)](ADR-026-devops-edge-pipeline-airgapped.md) | DevOps Edge pipeline air-gapped | 2026-05-29 | Concilio C |
| [ADR-026 (Temporal)](ADR-026-politica-system-versioning-temporal-tables.md) | Política system-versioning temporal tables | 2026-05-28 | BD política |
| [ADR-027](ADR-027-rto-rpo-hub-ha-bcp-iso22301.md) | RTO ≤60min RPO=0 Hub HA + BCP ISO 22301 | 2026-05-29 | Concilio C |
| [ADR-028](ADR-028-observabilidad-vs-cognicion-director.md) | Observabilidad <30s vs Cognición batch | 2026-05-29 | Concilio D |
| [ADR-029](ADR-029-matriz-replica-cross-caja.md) | Matriz Réplica Cross-Caja | 2026-05-29 | Concilio D |
| [ADR-030](ADR-030-hub-sync-service.md) | Hub Sync Service interno HA | 2026-05-29 | Concilio C |
| [ADR-031](ADR-031-tde-backup-cert-distribution.md) | TDE/Backup cert distribution sneakernet | 2026-05-29 | Concilio C |
| [ADR-032](ADR-032-metricas-bd-level-grafana.md) | Métricas BD-Level Grafana + Prometheus + Loki | 2026-05-30 | SEC-F2-01 |
| [ADR-033](ADR-033-owasp-a1-a10-dr-drill.md) | OWASP A1-A10 + DR drill mensual live | 2026-05-30 | SEC-F2-02 |
| [ADR-034](ADR-034-rls-load-test-plan.md) | RLS Load Test Plan 1K req/s × 10 tenants | 2026-05-30 | SEC-F1-01 |
| [ADR-036](ADR-036-mesh-federated-learning-bidirectional.md) | ⭐ Mesh + Federated Learning + IoC propagation (DIRECTIVA permanente Director) | 2026-05-30 | ADR-025 enjambre objetivo |
| [ADR-037](ADR-037-bd-perfecta-consolidacion-2026-05-31.md) | ⭐ BD Perfecta Consolidación (DIRECTIVA Director 2026-05-31) | 2026-05-31 | ADR-008 + 8 criterios verificables |

### ADRs archivados (`ARCHIVED-`)

| ADR | Título | Notas |
|---|---|---|
| [ARCHIVED-ADR-001](ARCHIVED-ADR-001-vistas-alias-V378-V380.md) | Vistas alias V378/V380 | Decisión histórica 2026-05-15 |
| [ARCHIVED-ADR-002](ARCHIVED-ADR-002-politica-cero-parches.md) | Política cero parches | Codificada en CONSTITUCIÓN §4 |
| [ARCHIVED-ADR-003](ARCHIVED-ADR-003-rediseno-sistema-auditoria.md) | Rediseño audit (16 DT-AUDIT) | Reemplazado por ADR-020 |
| [ARCHIVED-ADR-017](ARCHIVED-ADR-017-numero-reservado-qr-contextual-cv-antifraude.md) | QR contextual CV antifraude | Movido a deuda H3 |

### Notación especial

- **⭐ ADR-025** es la **directiva permanente arquitectónica** firmada por el Director 2026-05-29:
  > "Ahora y siempre vamos a trabajar para conseguir esta arquitectura"

  Toda nueva propuesta debe alinearse con esta directiva (ver [[feedback_alinear_con_enjambre_arquitectura]]).

## Origen de este directorio

Creado el **2026-05-15** durante el debate del Concilio sobre V378/V380, al detectarse el **gap de gobierno G1**: el proyecto no tenía carpeta ADR formal pese a que sí existía jurisprudencia interna de "deudas técnicas documentadas" (ej. `Caja08_GMAO_Biblia.md` sección 7, INV-058 partitioning, H8 deuda intencional).

Este directorio retroactivamente puede acoger ADRs sobre decisiones pasadas si emergen del Concilio (formato `ADR-NNNN-decision-historica-V###.md`).

## Quién puede crear un ADR

- **Cualquier miembro del equipo** puede proponer (`status: proposed`)
- **Aceptación** requiere firma del Concilio relevante: 5+ expertos para decisiones BD canónica, 3+ para decisiones de módulo, voto Director para decisiones de gobierno
- **Director (Xavier Fontcuberta)** tiene voto dirimente formal

## Política de revisión

- Cada ADR `accepted` con fecha objetivo (campo "Drop / sunset date") debe revisarse a 7 días de la fecha
- Invariante recomendado: `INV-XXX` que verifique compliance con ADRs vigentes (futuro)
