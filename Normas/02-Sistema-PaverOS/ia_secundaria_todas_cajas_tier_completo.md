---
name: ia-secundaria-todas-cajas-tier-completo
description: "Director 2026-05-30 norma permanente: TODAS las cajas del enjambre deben tener IAs secundarias completas, no solo la especializada de su dominio. Tier 0 base obligatorio en todas + Tier 1 especializadas replicadas en todas + Tier 2 solo Hub (requiere GPU enterprise). Garantiza resiliencia mesh + cross-caja capability."
metadata: 
  node_type: memory
  type: feedback
  originSessionId: ad68cf03-a019-4d29-bffa-34111c00e3d5
---

🧠 IAs secundarias en TODAS las cajas — TIER completo (DIRECTIVA PERMANENTE)

# Norma Director 2026-05-30

Director observó gap en mi propuesta Concilio: limité IAs especializadas a una caja por dominio (e.g. `paverbd-vision` solo en caja-09 calidad). Esto rompe principios ADR-025 + ADR-036.

**Norma**: TODAS las cajas del enjambre deben tener IAs secundarias completas — no solo la especializada de su dominio.

# Por qué (motivación arquitectónica)

1. **Resiliencia air-gapped (ADR-025)**: cada caja opera 100% offline si Hub cae 60min RTO. Si necesita una IA y no la tiene local, está bloqueada.
2. **Federated learning bidireccional (ADR-036)**: TODAS las cajas deben tener IAs base homogéneas para federar weights. Sin homogeneidad → no hay federación.
3. **Cross-caja capability**: si caja-09 cae, caja-16 puede temporalmente leer drawing + detectar problemas (necesita vision).
4. **Mesh capability propagation**: aprendizaje en una caja debe poder aprovechar TODAS las cajas.
5. **PGO** (siguiente compañero): el operario en cualquier caja debe poder hacer cualquier consulta sin depender Hub.
6. **Director firmó arquitectura objetivo 2026-05-29**: "clones espejo Hub-Cajas con A.2 tier IAs (vision+experts en cajas, unified:72b en Hub)" — pero **A.2 NO es restricción, es mínimo**.

# Modelo TIER definitivo

## TIER 0 — Obligatorio TODAS las cajas

Modelos base sin los cuales una caja NO puede considerarse operativa:

| Modelo | Tamaño aprox | Propósito |
|---|---|---|
| `paverbd-experts:7b` | 4-5 GB | Conocimiento general PaverOS, RAG, Q&A operario |
| `paverbd-vision` | 6-8 GB | Detección visual + OCR + QR + drawing analysis |
| `paverbd-security` | 2-3 GB | Anomaly detection + IoC local + behavior analysis |
| `paverbd-translator` | 1-2 GB | i18n offline (es/en/ca/pt) sin depender Hub |
| `embeddings-model` | 1-2 GB | RAG local (FAISS index sobre experts/) |

**Total TIER 0 mínimo: ~15-20 GB disco + capacidad GPU/CPU inference local.**

## TIER 1 — Especializadas, replicadas en TODAS las cajas

Modelos específicos de dominio pero presentes en TODAS las cajas para cross-caja capability:

| Modelo | Caja primaria | Por qué TODAS lo necesitan |
|---|---|---|
| `paverbd-spc-western-electric` | caja-09 calidad | Cualquier caja con sensor puede detectar reglas SPC |
| `paverbd-sku-classifier` | caja-16 recambios | Cualquier caja puede clasificar recambios entrantes |
| `paverbd-wear-prediction` | caja-19 gmao-utillaje | Operario en cualquier caja consulta vida útil |
| `paverbd-msa-gauge-rr` | caja-21 metrología | Instrumentos calibran en cualquier caja |
| `paverbd-failure-prediction` | caja-08 gmao | Cualquier caja con máquina puede predecir fallo |
| `paverbd-mdct-classifier` | caja-15 ingeniería | Smart-code MDCT validable desde cualquier caja |
| `paverbd-drawing-analyzer` | caja-15 ingeniería | Cualquier caja con escáner puede leer plano |
| `paverbd-amfe-rpn-calculator` | caja-09 calidad | FMEA aplicable cualquier proceso |
| `paverbd-kraljic-classifier` | caja-05 compras | Cualquier caja con proveedor puede clasificar |
| `paverbd-tonnage-validator` | caja-10 producción | Cualquier caja con prensa valida tonnage |

**Total TIER 1 mínimo: ~30-50 GB adicionales por caja.**

## TIER 2 — Solo Hub (requiere GPU enterprise + dataset global)

Modelos que TÉCNICAMENTE no caben en cajas o requieren visión global:

| Modelo | Razón centralizada |
|---|---|
| `unified:72b` | 50+ GB · necesita GPU enterprise (NVIDIA A100 / H100) |
| `audit_anomaly_aggregator` | Vista cross-empresa (Pàver+Relem+Fontime) — requiere centralización GDPR-controlled |
| `concilio-46-orchestrator` | Modelo orquestador de 46 expertos, requiere recursos Hub |
| `federated-aggregator-fedprox` | Por definición agregador centraliza weights de cajas |

**TIER 2 NO replicado en cajas. Solo Hub.**

# Capacidad hardware H3 implicada

Cada caja física H3:
- **Disco**: 100-150 GB SSD mínimo (TIER 0 + TIER 1 + datos locales)
- **RAM**: 32-64 GB (inferencia múltiples modelos)
- **GPU**: RTX 4070 / RTX 4080 12-16 GB VRAM (Ollama inference)
- **CPU**: 8-16 cores

Hub central:
- **Disco**: 1-2 TB SSD (modelos TIER 0+1+2 + federated weights history)
- **RAM**: 128+ GB
- **GPU**: A100 / H100 enterprise 40+ GB VRAM (para unified:72b)
- **Réplica HA activa-pasiva** (ADR-027)

# Aplicar a memoria existente

- [[paveros-arquitectura-enjambre-objetivo]] (A.2 tier IAs ya documentado)
- [[enjambre-mesh-aprendizaje-bidireccional-seguridad]] (federated requiere homogeneidad)

Esta directiva COMPLETA y MATIZA esos dos: A.2 era el mínimo de partida, pero **arquitectura final** requiere TIER 0+1 completos en todas las cajas.

# Implicaciones para propuesta cajas folder

Subdir `modelos-ia/` en cada caja debe contener:

```
modelos-ia/
├── manifest.yaml             Lista TODOS los modelos TIER 0 + TIER 1
├── tier0/                    Manifests + cosign de los 5 base
│   ├── paverbd-experts-7b.cosign
│   ├── paverbd-vision.cosign
│   ├── paverbd-security.cosign
│   ├── paverbd-translator.cosign
│   └── embeddings-model.cosign
├── tier1/                    Manifests + cosign de las 10+ especializadas
│   ├── paverbd-spc-western-electric.cosign
│   ├── paverbd-sku-classifier.cosign
│   ├── ...
│   └── paverbd-tonnage-validator.cosign
├── prompts/                  Prompts versionados (puede ser caja-específico el USO, no el modelo)
└── fine_tuning_corpus/       Corpus específico caja (FedProx local training)
```

Los **blobs** físicos viven en `hub/modelos-ia/blobs/` (no se commit a git por tamaño). Las cajas pull los blobs via canal "modelos" del mesh + verifican cosign hash antes de cargar.

# Aplicación inmediata (decisión Director)

- [ ] Aprobar TIER 0 + TIER 1 obligatorios en TODAS las cajas
- [ ] Aprobar TIER 2 restringido Hub (GPU enterprise)
- [ ] Estimar coste hardware H3 actualizado (Δ vs propuesta original 230-315 K€)
- [ ] Actualizar audits/2026-05-30-concilio-46-expertos-contenido-cajas-enjambre.md
- [ ] Actualizar propuesta enjambre folders #130 con manifest TIER

# Cómo aplicar (norma permanente)

Toda futura propuesta arquitectónica relacionada con IA debe verificar:

1. ¿Distingue TIER 0 / 1 / 2 explícitamente?
2. ¿TIER 0 + TIER 1 marcados como obligatorios en TODAS las cajas?
3. ¿TIER 2 justificado por qué NO puede vivir en cajas?
4. ¿Federated learning protocol soporta los modelos seleccionados?
5. ¿Mesh propaga actualizaciones modelos TIER 0+1 a todas <60s SLA?

Si falla cualquier check → STOP + redesign.

# Sin caducidad

Directiva permanente desde 2026-05-30 sin caducidad explícita Director.

# Referencias

- [[paveros-arquitectura-enjambre-objetivo]]
- [[enjambre-mesh-aprendizaje-bidireccional-seguridad]]
- ADR-025 enjambre objetivo
- ADR-036 mesh + federated learning + IoC
- audits/2026-05-30-concilio-46-expertos-contenido-cajas-enjambre.md (a actualizar)
