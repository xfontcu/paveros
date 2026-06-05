# Paver / Ingenieria

Departamento de Paver. Como Relem y Fontime no tienen Ingenieria propia, **consultan** a este departamento cuando necesitan diseno, planos o catalogos. Pero ninguno tiene copia local - todo es consulta directa.

## Subcajas

| Carpeta | Rol |
|---|---|
| `Gestion-Proyectos/` | APQP, gates, hitos por proyecto cliente |
| `Mantenimiento-Troqueles/` | Plan mantenimiento de troqueles (distinto a planta) |
| `Mecanizados/` | HMC, EDM, rectificado, control mecanizado |
| `Recambios/` | Recambios troqueles - 100% poblada (BOM, stock seguridad, kits) |
| `IAs-Locales/` | Flota IAs Paver - 32b + 19 sub-IAs dominio + mesh ADR-036 |

## Que posee (SSoT - solo aqui)

- Disenos y planos VISI + STEP componentes troquel Paver (`engineering.die_component_attachments` V607).
- Paver Know-How material + coating (V609 + priority_rank).
- Codigo Paver interno componentes (PAV-N/F/S-NNNNNN, V609).
- Material estampar - condiciona componentes (V599+V600).
- Catalogo recambios troqueles Paver (BOM, stock seguridad, MTBF).
- Plan mantenimiento troqueles Paver.
- IAs locales Paver (32b nodriza + IAs por dominio).

## Datos vivos en BD

| Tabla | Schema | Concepto |
|---|---|---|
| `die_components` | `engineering` | Componentes troquel |
| `die_component_attachments` | `engineering` | Planos + STEP + VISI |
| `paver_know_how` | `engineering` | Saber-hacer Paver validado |
| `normalized_components` | `master` | Maestro normalizado |
| `paver_internal_code_counter` | `master` | Counter atomico PAV-* |

## Como se consulta desde fuera

- Relem/Produccion fabrica componente Paver: consulta el plano via BD (`engineering.die_component_attachments WHERE component_id = ?`). No copia el archivo a disco Relem.
- Fontime/Produccion fabrica componente Paver: idem.
- Paver/Calidad consulta el diseno para FMEA producto: idem (todo dentro de Paver).

## ⚠️ Actualización 2026-06-02 — modelo IAs locales corregido (Director)

Las normas anteriores (carpeta `IAs-Locales/` con sub-IAs por departamento) **fueron rechazadas y reemplazadas** por el modelo correcto:

- **Cada caja departamental** (incluida ésta) tiene **TODAS las LLM locales** en su carpeta `llm/` + **su propia carpeta de conocimiento** en `conocimiento/`.
- **Stack LLM clónico** entre cajas: idéntico en todas; lo que cambia es la **memoria/conocimiento** propia.
- **Hub `llm-32b/` tiene `paverbd-unified:72b`** + caja conocimiento Hub; se federa **bidireccional** con todas las cajas (Flower/FedProx ADR-036).
- **Las cajas físicas Relem/Fontime corren stack LLM propio**, no "consultan" el master; el aprendizaje colectivo viaja como weights/gradients (no raw data — GDPR).

Carpeta `IAs-Locales/` con 18 sub-IAs por departamento fue movida a `D:\PaverBD\PaverOS\historico\2026-06-02-pre-grupopaver-reorg\from-F-PaverOS\IAs-Locales-modelo-descartado\`.

## Stack LLM de esta caja (Paver/Ingeniería — piloto del Grupo)

Ver `llm/manifest.yaml` para spec completo. Resumen:

### TIER 0 base (obligatorio en cada caja, ADR-036)
| Modelo | Propósito |
|---|---|
| `paverbd-experts:7b-v3.1` | Razonamiento de dominio PaverOS (corpus específico) |
| `paverbd-vision:11b` | Visión planos VISI + STEP + fotos forenses |
| `paverbd-security:8b` ⭐ | Anomaly detection mesh + IoC + validación cosign + respuesta incidente HITL. **Custom** sobre `granite3.1-dense:8b` + corpus security. |
| `llama-guard3:8b` | Capa safety classification (filtrado prompt injection, contenido peligroso) — defensa en profundidad |
| `mistral:7b` | Translator + completion general (es/en/ca/pt) |
| `nomic-embed-text:latest` | Embeddings RAG vector DB local |

### TIER 1 especializado Ingeniería
| Modelo | Propósito |
|---|---|
| `qwen2.5-coder:7b` | Scripts CNC, automatización VISI Python, SQL helpers, debugging |

## Carpeta de conocimiento (caja propia)

```
conocimiento/
├── memoria/                    # histórico operativo dept
├── embeddings-vector-db/       # RAG local (indexado nomic-embed-text)
├── lecciones-aprendidas/       # corpus federable (V366/V376 + ADR-042)
└── security-local/             # réplica mesh del corpus security Hub
```

## Conexión con Hub (federación bidireccional ADR-036)

- **Hub**: `F:\PaverOS\GrupoPaver\llm-32b\` con `paverbd-unified:72b` + `conocimiento-hub/`.
- **Federación**: Flower/FedProx bidireccional. Cajas suben weights → Hub agrega → broadcast a todas las cajas.
- **SLA propagación**: <60 s en LAN (ADR-036 §B).
- **Cero datos crudos** cruzan mesh: solo weights/gradients pseudonimizados (GDPR preserved).
- **Cosign verify obligatorio** en cualquier blob entrante (ADR-031).

## Estado piloto Director 2026-06-02

> "Las llm solo estan en las cajas departamentales, de momento solo vamos a crear la de ingenieria, cuando la tengamos perfectamente definida y conectada a 32b, haremos clones para el resto de departamentos del grupo"

Por tanto:
- Esta caja **Paver/Ingeniería es PILOTO** (única con `llm/` poblada de momento).
- Otras cajas departamentales tienen estructura base (`llm/`, `conocimiento/`, etc.) pero sin modelos cargados.
- Cuando esta caja pase validación + federe bidireccional con Hub → se clona stack al resto.

## Seguridad — principio primordial

> Director 2026-06-02: "recuerda que la seguridad es primordial en este proyecto"

- **Auth 3 capas cascade** (ADR-043): Dept → Empresa → Grupo. Cada token cosign-signed con TTL 8h.
- **`paverbd-security:8b`** modelo dedicado a anomaly detection mesh + IoC + cosign verify.
- **`llama-guard3:8b`** capa safety adicional (defensa profundidad).
- **Corpus security** federado Hub (`llm-32b/conocimiento-hub/security/`) → réplica local (`conocimiento/security-local/`).
- **Outbox offline** (ADR-042 PATRÓN-1): si Hub cae, escrituras críticas en cola cosign-firmada localmente.
- **Break-the-Glass mesh-bound** (ADR-042 PATRÓN-4): solo Rol 1 + biometría + nonce single-use.
- **Log GDPR pre-acceso** (ADR-042 PATRÓN-5): cada acceso a campo sensible exige INSERT en log antes.

## Referencias

- `llm/manifest.yaml` — spec stack LLM + conexiones
- ADR-025 enjambre · ADR-029 matriz réplica · ADR-031 TDE/cosign · ADR-033 OWASP · ADR-036 federated mesh · ADR-042 mesh degraded · ADR-043 GrupoPaver
- Memoria `feedback-ias-locales-bajo-ingenieria` (actualizada 2026-06-02 modelo correcto)
- Memoria `feedback-ia-secundaria-todas-cajas-tier-completo` (TIER 0+1 obligatorio)
- Memoria `feedback-enjambre-mesh-aprendizaje-bidireccional-seguridad` (Flower/FedProx)
