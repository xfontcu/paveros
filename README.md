# PaverOS

[![Status](https://img.shields.io/badge/status-autoevaluacion_interna-yellow)](audits/)
[![INV](https://img.shields.io/badge/checks_internos-188-lightgrey)](database/invariants/)
[![Migrations](https://img.shields.io/badge/Migrations-V654-blue)](database/migrations/)
[![Bug Hunt](https://img.shields.io/badge/Bugs-52%2F52_fixed-brightgreen)](audits/)
[![Certificacion](https://img.shields.io/badge/IATF_16949-no_certificado-lightgrey)](docs/adr/ADR-039-correccion-afirmaciones-cumplimiento.md)
[![Pydantic](https://img.shields.io/badge/Pydantic-V2_migrated-blue)](backend/)
[![Workers](https://img.shields.io/badge/workers-27-purple)](backend/app/workers/)
[![Enjambre](https://img.shields.io/badge/enjambre-88%20cajas-orange)](enjambre/)

---

## Sesion 2026-05-31 — Estado interno (no certificado)

> **Aviso**: las cifras de esta sección son autoevaluación interna de checks automatizados. **PaverOS no está certificado** en IATF 16949, TISAX, ISO 27001 ni en ninguna otra norma, y ningún control se considera cumplido hasta tener evidencia verificada por un tercero. Ver [ADR-039](docs/adr/ADR-039-correccion-afirmaciones-cumplimiento.md).

**Última actualización**: 2026-05-31 — Sesión de cierre post-épica V606-V654.

| Métrica | Valor |
|---------|-------|
| Migraciones aplicadas sesión | 49 (V606–V654) |
| Migraciones totales acumuladas | V654 |
| Checks internos automatizados | 188 (7 secciones) · última ejecución en verde |
| Bugs encontrados / arreglados | **52/52 (100%)** |
| Commits sesión | ~160 |
| Pydantic V2 migración | Completada |

### Cobertura normas audit-ready

| Norma | Ambito | Estado (autoevaluación interna, no verificado externamente) |
|-------|--------|--------|
| IATF 16949 | Calidad automotriz integral | Implementado · sin verificación externa |
| VDA 6.3 | Auditoría proceso VDA | Implementado · sin verificación externa |
| AIAG-VDA PFMEA | Análisis modo fallo y efecto | Implementado · sin verificación externa |
| ISO 14224 | Datos fiabilidad y mantenimiento | Implementado · sin verificación externa |
| ISO 14067 | Huella de carbono producto (PCF) | Implementado · sin verificación externa |
| ISO 17025 | Competencia laboratorios / metrología | Implementado · sin verificación externa |
| ISO 13374 | Monitorización condición maquinaria | Implementado · sin verificación externa |
| REACH | Sustancias peligrosas | Implementado · sin verificación externa |
| Conflict Minerals 3TG | Minerales de conflicto (EU 2017/821) | Implementado · sin verificación externa |
| CBAM 2026 | Mecanismo ajuste carbono UE | Implementado · sin verificación externa |
| Kraljic Matrix | Segmentación estratégica compras | Implementado · sin verificación externa |

### Referencias sesión

- [CHANGELOG.md](CHANGELOG.md) — Histórico cambios acumulado
- [Estado Final Sesión](audits/2026-05-31-estado-final-sesion.md)
- [Roadmap H1→H2→H3](audits/2026-05-30-roadmap-h1-h2-h3-enjambre.md)
- [ADR Index](docs/adr/README.md) — 37 ADRs

---

### Historial de sesiones destacadas

| Fecha | Hito | Migraciones | INV |
|-------|------|-------------|-----|
| 2026-05-31 | Cierre interno de checks — 52 bugs · 11 normas audit-ready · Pydantic V2 | V606–V654 | 188/188 |
| 2026-05-30/31 | Maratón épica cross-fecha — 91 commits · 12 ADRs · 27 workers · 88 cajas enjambre | V584–V605 | 133/133 |
| 2026-05-29 | Wizard IATF · BCP ISO 22301 · MySessions GDPR · PCF Export ISO 14067 | V584–V590 | 134/137 |
| 2026-05-28 | Constitución operativa · ADR-005 fase 3 E2E · 151/151 PASS | V528–V554 | 151/151 |
| 2026-05-24 | Forense mitocondrial · 45 migraciones · 22 motores calc.* · 5 workers IA | V416–V465 | 132/136 |
| 2026-05-22 | Fase A-H · ADR-014 optimistic lock · 17 N+1 refactor · 66/66 PASS | V401–V407 | 66/66 |
| 2026-05-20 | BD Perfecta 61/61 · ROL47 Director L7 · ADR-009/010/011 | V386–V394 | 61/61 |
| 2026-05-17 | Fase 1 Recambios COMPLETO PROD | V381–V385 | — |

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
