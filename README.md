# PaverOS

[![Status](https://img.shields.io/badge/status-BD%20Perfecta%20Ready-emerald)](audits/2026-05-31-runbook-bd-perfecta.md)
[![Migrations](https://img.shields.io/badge/migrations-V584--V605-blue)](database/migrations/)
[![Tests](https://img.shields.io/badge/tests-133%2F133-green)](backend/tests/)
[![Workers](https://img.shields.io/badge/workers-27-purple)](backend/app/workers/)
[![Enjambre](https://img.shields.io/badge/enjambre-88%20cajas-orange)](enjambre/)

**Última actualización**: 2026-05-31 — Sesión maratón ÉPICA cross-fecha 91 commits.
**Director apply pendiente**: `pwsh -File backend/scripts/maintenance/apply_bd_perfecta.ps1 -ConfirmApply` (~30min).

Ver:
- [CHANGELOG.md](CHANGELOG.md) — Cambios sesión 2026-05-30/31
- [Runbook BD Perfecta](audits/2026-05-31-runbook-bd-perfecta.md) — Apply 8 migraciones V598-V605
- [Estado Final Sesión](audits/2026-05-31-estado-final-sesion.md)
- [Roadmap H1→H2→H3](audits/2026-05-30-roadmap-h1-h2-h3-enjambre.md)
- [ADR Index](docs/adr/README.md) — 37 ADRs

---

**PaverOS** (Paver Operating System) es la plataforma industrial completa del Grupo Páver para la fabricación de matrices y troqueles. Sucede arquitectónicamente al proyecto **PaverBD**, ampliando el alcance de "base de datos" a "sistema operativo industrial integrado": ERP, MES, observabilidad, IA, visión, telemetría y trazabilidad legal.

## Empresas operadas

PaverOS sirve a tres empresas operativas del grupo bajo la matriz **Grupo Páver**:

- **Páver** — matrices y troqueles
- **Fontime** — fabricación complementaria
- **Relem** — componentes

## Horizonte

Este sistema está diseñado para operar con **integridad operativa, normativa y forense durante 50 años**. Cualquier decisión arquitectónica de PaverOS pasa por:

1. Conformidad con las **Biblias de gobierno** (`docs/biblias/`).
2. Firma de los **47 expertos del Concilio** (`docs/concilio/`).
3. Documentación en **ADR (Architecture Decision Record)** numerado (`docs/adr/`).

## Estructura del monorepo

| Carpeta | Contiene | Política |
|---------|----------|----------|
| `docs/` | Documentación canónica viva: Biblias, ADRs, Concilio, runbooks, glosario | Cambios vía ADR. No archivo histórico. |
| `database/` | Migraciones, invariantes, seeds, herramientas SSMS | Una sola BD operativa: `PaverBD`. STAGING efímero on-demand. |
| `backend/` | API FastAPI Python (servir endpoints en runtime) | Sin lógica de migración. Las migraciones van por `database/tools/`. |
| `frontend/` | Aplicación React (UI operativa) | Cada cambio funcional se valida vía SSMS + navegación Frontend. |
| `services/` | Microservicios auxiliares: MQTT bridge, watchdog, workers | Independientes del backend principal. |
| `infrastructure/` | Docker, Nginx, IIS, certificados, despliegue | Reproducible 1:1. |
| `evidence/` | Auditorías, firmas, reportes fechados | Append-only por año/tema. |
| `tooling/` | Scripts CLI de desarrollo | Idempotentes. |
| `archive/` | Material muerto preservado por trazabilidad | Solo lectura. Índice obligatorio. |

## Principios operativos no negociables

1. **SSMS puro para toda operación BD.** Las migraciones, verificaciones y auditorías se hacen por `sqlcmd` o SSMS; nunca via ORM administrativo.
2. **Dual check obligatorio.** Todo cambio se valida por dos vías independientes: SSMS + Frontend funcional.
3. **47 expertos firman.** Ninguna decisión arquitectónica se cierra sin firma explícita de los expertos relevantes del Concilio.
4. **Cero parches.** Si un problema requiere workaround, se redacta ADR explicando por qué (rara vez) o se rediseña.
5. **Una sola BD operativa.** `PaverBD`. STAGING se materializa minutos antes de cada migración y se destruye al cierre — ver [ADR-001](docs/adr/ADR-001-bd-unica-staging-efimero.md).

## Cómo navegar

- **Empezar por aquí**: si eres nuevo, lee `docs/glossary.md` y los ADRs por orden numérico.
- **Auditor IATF/VDA**: ir directo a `evidence/` y `docs/adr/`.
- **Operario/Supervisor**: usar la aplicación en `frontend/`.
- **DBA**: tu hogar es `database/`. Toda migración pasa por `database/tools/deploy.ps1`.

## Sucesión PaverBD → PaverOS

El proyecto previo `F:/PaverBD/` se conserva como archivo histórico tras el big bang documentado en [ADR-002](docs/adr/ADR-002-monorepo-paveros.md). Las decisiones técnicas, migraciones y firmas heredadas se inscriben en `archive/paverbd-pre-paveros/` con índice navegable.
