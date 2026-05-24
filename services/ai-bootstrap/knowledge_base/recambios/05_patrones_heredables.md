---
type: knowledge_base
category: recambios
subcategory: patrones_heredables
quality_score: 5
human_validated: pending
date: 2026-05-16
director_decision: "queremos mejorar PAverBD en PaverOS" - heredar lo bueno
related: [[README]], [[04_grietas_y_mejoras_paveros]], [[01_modelo_conceptual]]
---

# Patrones heredables de PaverBD → PaverOS

Lo que PaverBD hizo BIEN y PaverOS debe MANTENER.

## Patrón 1 — Smart-Coding V6.4 Molecular

### Por qué heredar
- Identidad única auditable cada componente
- Validación regex automática (`[A-Z][0-9]{3}` posición + `[0-9]{2}` revisión)
- Concilio Digital 2026-02-12 lo aprobó tras debate 45 expertos
- 2+ años de operación sin colisiones

### Componentes del patrón
```sql
-- Smart-Code: composición de 4 partes
die_number      INT NOT NULL FK → engineering.dies
position_code   NVARCHAR(4) NOT NULL CHECK (position_code LIKE '[A-Z][0-9][0-9][0-9]')
revision_code   NVARCHAR(2) NOT NULL CHECK (revision_code LIKE '[0-9][0-9]')
component_id    UNIQUEIDENTIFIER PK DEFAULT NEWID()

-- Computed Smart-Code visible humano
spare_code AS (CONCAT(position_code, '-', revision_code, '-', die_number, '-', lote))
```

### Mejora PaverOS sugerida
Mantener el patrón. **Extender** con:
- Tabla `master.code_translations` para reconciliar Smart-Code ↔ codificación MDCT contractual (POSICIÓN-TROQUEL-REVISIÓN-LOTE)
- Sub-lotes si afilados parciales (Rol 26 lo pidió)

### Doctrina BIBLIA_MECANIZADOS
> *"Token de Vida: el programa CNC es un 'cadáver digital' hasta que un Experto (Rol 26) lo firma mediante biometría geolocalizada."* — BIBLIA_MECANIZADOS sección 3

Mismo principio aplica al Smart-Code: es **inmutable** una vez creado. Cualquier cambio = nueva revisión = nuevo `revision_code`.

## Patrón 2 — Ciclo de vida immutable append-only (MC-17)

### Por qué heredar
- 8 event_types cubren mayoría realidad operativa
- Append-only con triggers INSTEAD OF UPDATE/DELETE
- Hash chain SHA-256 garantiza inmutabilidad (precedente: `security.notary_validations`)
- Vista canónica `engineering.v_component_lifecycle` reconstruye historia

### 8 estados (heredados directamente)
1. `manufactured`
2. `installed`
3. `removed`
4. `regrind`
5. `replaced`
6. `inspected`
7. `repaired`
8. `scrapped`

### Mejora PaverOS sugerida
- Añadir estados pendientes según respuesta Director:
  - `quality_hold` (default tras manufactured/received — propuesta Rol 24)
  - `lent_between_companies` (préstamo cross-empresa Páver/Relem/Fontime)
  - `calibrated` (utillaje de control — Cara 3 Ingeniería)
  - `in_transit_supplier` (enviado a reparación externa)
  - `returned_to_supplier` (devolución por defecto)
  - `reserved` (asignado a OT pero aún no instalado)

### Plantilla reutilizable (patrón TEMPLATE)
El patrón `_lifecycle_log` con 8 event_types + immutable + hash chain es **reutilizable** para:
- `machine_lifecycle_log` (máquinas)
- `tool_lifecycle_log` (herramientas)
- `fixture_lifecycle_log` (utillajes control)
- `material_batch_lifecycle_log` (lotes materia prima)

## Patrón 3 — Blindaje de seguridad (BIBLIA_MECANIZADOS V26)

### Componentes del patrón

#### a) OF (Orden de Fabricación) como eje gravitacional
> *"NADA EXISTE FUERA DE LA OF"* — BIBLIA_MECANIZADOS

Todo movimiento, consumo, instalación, retiro → vinculado a OF.

#### b) Token de Vida (biometría obligatoria)
- Programa CNC = "cadáver digital" hasta firma biométrica + geolocalización
- Aplicable a: cambio recambio, scrap, intercambiabilidad, calibración

#### c) Bio-Frenazo
- Si corrector CNC cambia > 0.05mm fuera protocolo → Caja 01 dispara Alerta Roja
- Aplicable recambios: cambio crítico (ej: punzón) sin OF activa → bloqueo

#### d) Triggers blindaje (Spec v1.5)
- `TR_PreventUnsafeInstallation`: bloquea install si `current_length_mm < minimum_safe_length_mm`
- `TR_ValidateScrap`: exige razón en `scrap_reasons` antes de scrap final

#### e) MIC (Código Integridad)
Cada cambio crítico genera MIC (hash + biometría + geolocalización + timestamp) — append-only.

### Mejora PaverOS sugerida
Mantener el patrón ENTERO. Extender con:
- Encriptación adjuntos planos (Rol 3 propuso)
- Edge caching local en terminales planta (Rol 6 propuso)

## Patrón 4 — Intercambiabilidad cross-troquel

### Por qué heredar
- Tabla `engineering.component_interchangeable` con 10 cols (mig179)
- Workflow aprobación Ingeniería antes activar
- Búsqueda dimensional (no solo código)

### Estructura
```
componente_origen: troquel A, posición P101
componente_destino: troquel B, posición P101
relacion: equivalente | sustituto_emergencia | mejorado
aprobado_por: ingeniero (rol 13/15)
aprobado_at: DATETIME2
restricciones: NVARCHAR (ej: "solo si chapa < 2mm")
```

### Mejora PaverOS sugerida
- Vincular con embeddings dimensionales (cuando Qdrant esté operativo)
- IA propone candidatos similares por geometría → ingeniero aprueba

## Patrón 5 — Auto-consume desde OF

### Por qué heredar
- `production.downtime_events.spare_related = TRUE` + FK `spare_part_id` (mig179)
- Endpoint `POST /spare_parts/auto-consume`
- Reconciliación al cerrar OF (esperado vs real)

### Mejora PaverOS sugerida
- Trigger conciliación automática al cierre OF
- Si discrepancia → ticket ACR automático (Análisis Causa Raíz — BIBLIA_MECANIZADOS sec 7)
- Sugerencia IA causa más probable (mistral + paverbd-experts)

## Patrón 6 — Costing dinámico (Motor HERMES)

### Por qué heredar
- `cost_total_live_eur` COMPUTED column en `spare_part_inventory`
- Recalculo en tiempo real cuando cambian componentes coste
- Margen OF actualizado al instante (BIBLIA_MECANIZADOS sec 4)

### Mejora PaverOS sugerida
- Mantener COMPUTED columns para costes
- Añadir `cost_per_stroke` calculado dinámicamente desde MC-15 + MC-19 + lifecycle

## Patrón 7 — HITL "IA propone, humano decide"

### Por qué heredar
- Norma constitucional [[normas-oro-paveros]]
- `ai.action_proposals` + `ai.proposal_approvals` (existe)
- HITL obligatorio en reorder MC-43 (Roles 9/25/27)
- Drift detection `few_shot_drift_log` (mig147)

### Aplicación recambios
- IA propone:
  - Predicción wear (MC-42)
  - Draft purchase order (MC-43)
  - Sugerencia scrap (Weibull)
  - Ajuste Min-Max
  - Intercambiabilidad candidatos
- Humano decide siempre (Roles concretos según tipo decisión)

## Síntesis: PaverOS hereda y mejora

| Patrón | Hereda | Mejora añadida |
|---|---|---|
| 1. Smart-Coding V6.4 | ✅ Completo | Reconciliación con MDCT + sub-lotes afilado |
| 2. Ciclo vida MC-17 | ✅ 8 estados | +N estados según Director |
| 3. Blindaje seguridad | ✅ Completo | Encriptación + Edge cache |
| 4. Intercambiabilidad | ✅ Tabla + workflow | Embeddings dimensionales |
| 5. Auto-consume OF | ✅ Completo | Trigger conciliación + ACR IA |
| 6. Costing dinámico HERMES | ✅ Completo | `cost_per_stroke` derivado |
| 7. HITL IA propone | ✅ Completo | Drift detection mejorado |

## Documentos heredables como base PaverOS

| Doc PaverBD | Función PaverOS |
|---|---|
| BIBLIA_MECANIZADOS_V26 | Doctrina operativa heredada |
| BIBLIA_MANTENIMIENTO_TROQUELES_V26 | Doctrina mantenimiento heredada |
| MDCT v6.3 | Contrato proveedor |
| Spec_Recambios_Troqueles.txt v1.5 | Schema base recambios |
| Motores MC-17, MC-42, MC-43 | Patrones cálculo |
| DEFINICION_DATOS_COMPONENTES.md | Smart-Coding V6.4 spec |

Ver también [[04_grietas_y_mejoras_paveros]] (qué NO heredar — antipatrones), [[06_decisiones_pendientes]] (Director decide ambigüedades).
