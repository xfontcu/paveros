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

## Índice de ADRs

| ADR | Título | Status | Fecha decisión | Concilio |
|---|---|---|---|---|
| [ADR-001](ADR-001-vistas-alias-V378-V380.md) | Vistas alias V378/V380 — compat backend | `accepted` (Opción A — revertir) | 2026-05-15 | Voto Director: A. Plan: V379 backend fix + V383 drop. Firma textual literal del Director |
| [ADR-002](ADR-002-politica-cero-parches.md) | Política "cero parches" del proyecto PaverOS | `accepted` | 2026-05-15 | Firmado Director — codifica preferencia + cierra gap G2. Firma textual literal |
| [ADR-003](ADR-003-rediseno-sistema-auditoria.md) | Rediseño sistema de auditoría (16 deudas DT-AUDIT-01..16) | `superseded` (pendiente ADR-005) | 2026-05-15 firmado / 2026-05-15 revocado | Información incompleta: no detecté `nexus.change_log` (canónica oficial 15-abr) ni los ~25 tablas audit "olvidadas" antes de redactar. Director revoca con cita "sí, plan D". ADR-005 pendiente próxima sesión tras exploración exhaustiva |

**Firma textual del Director (sesión 2026-05-15) — válida para los 3 ADRs:**
> *"Firmo ADR-001 opción A, ADR-002, ADR-003 oleadas 1-4"*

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
