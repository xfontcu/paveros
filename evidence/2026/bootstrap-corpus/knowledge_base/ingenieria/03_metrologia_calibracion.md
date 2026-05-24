---
type: knowledge_base
category: ingenieria
subcategory: cara_3_metrologia_calibracion
quality_score: 5
human_validated: true
date: 2026-05-16
session: c847b650-ff5a-412b-b1e4-c1f85a57355b
iatf_clause: IATF 16949 §7.1.5
functions_count: 4
related: [[README]], [[02_taller_utillajes]], [[08_gaps_bd_ingenieria]]
---

# Cara 3 — Metrología y Calibración

4 funciones de metrología obligatorias para cumplir IATF 16949.

## Marco normativo

**IATF 16949 §7.1.5 (Monitoring and measuring resources)**:
- §7.1.5.1 — Determination and resources
- §7.1.5.1.1 — Measurement System Analysis (MSA)
- §7.1.5.2 — Measurement traceability
- §7.1.5.3 — Calibration verification records

**ISO/IEC 17025** — Requisitos generales para laboratorios calibración

**Implicación**: si Ingeniería fabrica utillajes (Cara 2), DEBE ejecutar MSA + calibración periódica + trazabilidad a patrones. NO es opcional.

## Las 4 funciones de Cara 3

### F27.4 — MSA inicial (Measurement System Analysis)

**Cuándo**: tras fabricar utillaje (F27.2), antes de liberarlo a Calidad (F27.3)

**Componentes del MSA**:

| Análisis | Qué mide | Criterio típico aceptación |
|---|---|---|
| **R&R** (Repeatability & Reproducibility) | Variabilidad medidor + operador | R&R < 10% tolerancia (aceptable < 30%) |
| **Bias** | Desviación sistemática vs patrón | Significancia estadística (t-test) |
| **Linealidad** | Bias varía a lo largo del rango | Pendiente regresión ≈ 0 |
| **Estabilidad** | Drift en el tiempo | Carta control X-R |
| **Discriminación** | Resolución vs tolerancia | ≥ 10:1 |

**Procedimiento típico R&R**:
1. Seleccionar 10 piezas (representativas del rango producción)
2. 3 operadores miden cada pieza 3 veces (orden aleatorio)
3. ANOVA: separar varianza Repeatability + Reproducibility + Part-to-Part
4. Calcular %R&R vs tolerancia

**Output**: certificado MSA firmado + dossier estadístico

**IA aplicable**: cálculo ANOVA automatizado (qwen2.5-coder) + interpretación resultado + recomendación aceptar/rechazar

**BD destino**: tabla nueva `metrology.msa_studies` (NO EXISTE)

### F27.5 — Calibración periódica

**Frecuencia típica**:
- Utillajes críticos (SC, CC en plan control): anual o semestral
- Utillajes estándar: anual
- Patrones (referencias): bianual o cuando defina ISO 17025

**Procedimiento**:
1. Verificar utillaje contra patrón certificado
2. Registrar mediciones
3. Calcular desviación vs tolerancia permitida
4. Decisión:
   - PASS → certificado nuevo + próxima fecha calibración
   - CONDITIONAL → uso restringido + plan corrección
   - FAIL → retirar utillaje, F27.7 (reparación o renovación)

**Trazabilidad obligatoria** (ISO/IEC 17025):
- Patrón usado (con su propio certificado calibración trazable a referencia nacional)
- Técnico que ejecutó
- Condiciones ambientales (temperatura, humedad — pueden afectar)
- Resultado dimensional

**IA aplicable**: recordatorios automáticos + reglas vencimiento + dashboard "utillajes próximos a vencer calibración" + generación borrador certificado

**BD destino**: `maintenance.calibration_results` YA EXISTE pero solo para máquinas. Refactor necesario para soportar utillajes (ver [[08_gaps_bd_ingenieria]]).

### F27.6 — Plan de calibración por utillaje

**Cuándo**: tras MSA inicial OK (F27.4)

**Contenido del plan**:
- Frecuencia calibración
- Patrón a usar
- Procedimiento detallado (cómo medir)
- Criterios aceptación/rechazo
- Responsable (rol, no persona)
- Acciones si FAIL

**BD destino**: tabla nueva `metrology.calibration_plans` (NO EXISTE)

**IA aplicable**: generación borrador plan desde tipo utillaje + criticidad pieza + recomendación frecuencia basada en estabilidad esperada

### F27.7 — Reparación / renovación / retirada utillaje

**Triggers**:
- Calibración FAIL (F27.5)
- Daño físico reportado por Calidad usuaria
- Obsolescencia (pieza cliente discontinuada)
- Fin vida útil (basado en horas uso o golpes)

**Decisión**:
- **Reparar**: si coste < 40% utillaje nuevo + posible recuperar
- **Renovar**: si reparación no viable + pieza aún en producción
- **Retirar**: si pieza cliente discontinuada o cambio diseño profundo

**Trazabilidad**: cada decisión debe quedar registrada en append-only para auditoría IATF

**BD destino**: `engineering.control_fixtures.lifecycle_status` con histórico cambios

## Equipamiento metrología típico

| Equipo | Función |
|---|---|
| **CMM** (Coordinate Measuring Machine) | Mediciones 3D alta precisión |
| **Calibres certificados** | Patrones de longitud |
| **Bloques patrón** | Referencias dimensionales |
| **Termo-higrómetro** | Control condiciones ambientales |
| **Mesa de granito** | Superficie referencia |
| **Microscopio metrológico** | Mediciones ópticas |
| **Software** | GD&T, ANOVA, R&R automatizado |

## Workflow CRÍTICO calibración

```
1. Sistema detecta utillaje próximo vencer (30 días antes)
       ↓
2. Genera ticket calibración → bandeja Metrología
       ↓
3. Metrología agenda + ejecuta calibración (F27.5)
       ↓
4. Resultado:
   ├── PASS → registro nuevo certificado, próxima fecha
   ├── CONDITIONAL → restricción uso + alerta Calidad
   └── FAIL → retirar utillaje + ticket F27.7 reparación/renovación
       ↓
5. Si retirado → notificación inmediata a TODAS las empresas que lo usan
       ↓
6. Trazabilidad completa append-only para IATF
```

## Casos de uso IA en Cara 3

### Caso 1 — Alerta predictiva calibración
- IA detecta drift estadístico antes que calibración formal falle
- Stack: `ai.predictions` + análisis tendencia mediciones SPC
- HITL: metrólogo decide adelantar calibración

### Caso 2 — Generación dossier MSA
- Tras ejecutar R&R, IA genera borrador certificado + interpretación
- Stack: qwen2.5-coder (ANOVA) + paverbd-experts (interpretación + recomendación)
- HITL: metrólogo firma certificado

### Caso 3 — Reconciliación cross-empresa
- Cada empresa puede usar el mismo utillaje en momentos distintos
- IA reconcilia uso + detecta si calibración entre usos
- Stack: queries periódicas + `ai.causal_patterns`

### Caso 4 — Análisis impacto fallo calibración
- Si utillaje FAIL retroactivamente, ¿qué piezas medidas entre última cal OK y ahora son sospechosas?
- IA cross-referencia: ventana temporal × piezas inspeccionadas × calidad lote
- Stack: paverbd-unified:72b para query complejo
- HITL: Calidad decide bloqueo lotes sospechosos

## Gaps BD para Cara 3

Ver [[08_gaps_bd_ingenieria]] sección "Calibración y MSA".

Gaps principales:
1. `maintenance.calibration_results` solo soporta máquinas (FK rígido a `engineering.machines`)
2. NO existe `metrology.msa_studies`
3. NO existe `metrology.calibration_plans`
4. NO existe `metrology.calibration_standards` (catálogo patrones trazables)

**Refactor propuesto** (cuando Director apruebe ADR):

```sql
-- Abstracción "asset calibrable" (Modelo γ del Concilio)
CREATE TABLE metrology.calibratable_assets (
    id UNIQUEIDENTIFIER PK,
    asset_type NVARCHAR(20) CHECK IN ('machine','fixture','gauge','sensor'),
    asset_ref_id UNIQUEIDENTIFIER, -- FK polimórfico a engineering.machines O engineering.control_fixtures O ...
    asset_code NVARCHAR(50) UNIQUE,
    calibration_plan_id UNIQUEIDENTIFIER FK metrology.calibration_plans,
    last_calibration_id UNIQUEIDENTIFIER,
    next_due_date DATE,
    is_active BIT DEFAULT 1,
    ...
);

-- Migrar maintenance.calibration_results
-- a metrology.calibration_records con FK a calibratable_assets.id
```

## "Ley del Vínculo de Calibración" (perdida)

Agente Sonnet detectó referencia en docs legacy a una norma "Ley del Vínculo de Calibración" y "Caja 05" que NO está digitalizada.

**Acción pendiente**: rescatar antes de redactar ADR. Puede ser norma constitucional anterior sobre obligatoriedad vínculo utillaje ↔ pieza ↔ calibración trazable.

Ver [[../../../sessions/2026-05-16_opus_session.md]] para contexto del descubrimiento.
