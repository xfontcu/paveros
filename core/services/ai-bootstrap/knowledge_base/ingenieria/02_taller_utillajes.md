---
type: knowledge_base
category: ingenieria
subcategory: cara_2_taller_utillajes
quality_score: 5
human_validated: true
date: 2026-05-16
session: c847b650-ff5a-412b-b1e4-c1f85a57355b
director_quote: "más el diseño y fabricación de los utillajes de control para las piezas que fabrican los troqueles"
functions_count: 3
related: [[README]], [[03_metrologia_calibracion]], [[08_gaps_bd_ingenieria]]
---

# Cara 2 — Taller de Utillajes de Control

3 funciones de TALLER (no escritorio). Ingeniería tiene CAPACIDAD INDUSTRIAL propia.

## ¿Qué es un utillaje de control?

Un utillaje de control (también llamado **fixture**, **jig**, **gauge**) es un dispositivo mecánico (a veces con elementos ópticos/electrónicos) que:

1. **Sostiene** una pieza estampada en una posición conocida y repetible
2. **Permite medir** cotas críticas de la pieza vs especificación
3. **Detecta** desviaciones (go/no-go o dimensional)
4. **Trazable** a patrones de calibración

### Tipos comunes

| Tipo | Mecanismo | Uso típico |
|---|---|---|
| **Go/No-Go** | Pasador o cavidad con tolerancia | Verificación rápida si cota está en rango |
| **3D para CMM** | Sostiene pieza para Coordinate Measuring Machine | Inspección dimensional completa |
| **Visual con cámaras** | Pieza + cámaras + software visión | Detección visual defectos superficiales |
| **Láser** | Triangulación láser | Medición sin contacto cotas críticas |
| **Sensorizado** | Sensores discretos posición | Inspección automatizada en línea |

## ¿Por qué Ingeniería fabrica utillajes (no Producción)?

1. **Conocimiento de pieza**: el ingeniero que diseñó el troquel conoce las cotas críticas → mejor diseña el utillaje
2. **Capacidad mecanizado**: Ingeniería tiene taller propio (mecanizado, ajuste, pintura)
3. **Calibración inicial**: requiere precisión metrológica (CMM, patrones)
4. **Ciclo IATF 16949 §7.1.5**: MSA obligatorio → debe ser realizado por personal técnico calificado

## Las 3 funciones de Cara 2

### F27.1 — Diseño CAD del utillaje de control

**Input**:
- Plano cliente de la pieza (cotas + tolerancias)
- Plan de control (qué cotas medir, frecuencia, sample size)
- Equipos de medición disponibles (CMM, cámara, láser)

**Output**:
- Plano CAD Step del utillaje
- BOM (componentes utillaje: base, sujeciones, patrones, sensores)
- Plan calibración (cada cuánto, contra qué patrón)

**Habilidades requeridas**: CAD 3D, conocimiento metrología, GD&T, IATF MSA

**IA aplicable** (futuro):
- Generación borrador CAD desde plano pieza + plan control (CAD-AI)
- Verificación que utillaje cubre TODAS las cotas críticas
- Stack: qwen2.5-coder + futuro CAD-AI

**BD destino**: tabla nueva `engineering.control_fixtures` (NO EXISTE, gap crítico)

### F27.2 — Fabricación mecánica del utillaje

**Pasos**:
1. Mecanizado base (CNC)
2. Mecanizado componentes especiales
3. Tratamiento térmico si aplica
4. Ajuste manual (lima, micrómetro)
5. Pintura RAL según convención Páver
6. Marcado identificación (código utillaje)

**Habilidades**: operario mecanizado + ajustador metrólogo

**IA aplicable**:
- Plan mecanizado desde CAD (qwen2.5-coder)
- Detección errores mecanizado con sensor (CV + visión)

**BD destino**: tabla nueva `engineering.fixture_manufacturing_log` con fases + tiempos + costes

### F27.3 — Liberación a Calidad tras MSA

**Pre-requisito**: F27.4 (MSA inicial) debe estar OK

**Workflow**:
1. Ingeniería completa MSA (R&R, bias, linealidad)
2. Si resultado MSA aceptable (R&R < 10% típicamente, según IATF):
   - Genera certificado utillaje
   - Transfiere utillaje a Calidad de empresa correspondiente
3. Si NO aceptable:
   - Vuelve a F27.1 (re-diseño) o F27.2 (re-fabricación)

**Output**:
- Certificado utillaje firmado (Ingeniería + Metrología + Calidad receptora)
- Utillaje físico transferido a planta producción
- Plan calibración registrado (F27.6)

**BD destino**:
- `engineering.control_fixtures.status = 'released_to_quality'`
- `metrology.msa_studies` con resultado OK
- `quality.calibration_records` con primer registro

## Implicaciones organizativas

Cara 2 implica que Ingeniería tiene:

- **Personal técnico de oficina** (diseñadores CAD)
- **Personal operario de taller** (mecanizado, ajuste, pintura)
- **Personal metrólogo** (calibración inicial, MSA)

**Estimación headcount Cara 2** (pendiente confirmar):
- 1-2 diseñadores
- 2-4 operarios taller
- 1 metrólogo (puede ser compartido con Cara 3)

## Equipamiento típico

| Equipo | Uso |
|---|---|
| **CNC** (mecanizado) | Fabricación bases utillajes |
| **Fresadora manual** | Ajustes finos |
| **Pulidora** | Acabado superficial Ra<0.8 |
| **Horno tratamiento térmico** | Templado/revenido (puede ser subcontratado) |
| **Cabina pintura** | RAL según convención (1021 amarillo móviles, 3001 rojo fijos) |
| **Marcadora láser/electroquímica** | Código utillaje indeleble |

## Workflow end-to-end utillaje de control (consolidado)

```
1. Cliente OEM envía plano pieza
       ↓
2. Calidad redacta Plan de Control (qué cotas críticas, frecuencia)
       ↓
3. Ingeniería recibe Plan de Control + plano pieza
       ↓
4. F27.1 — Diseña utillaje CAD
       ↓
5. F27.2 — Fabrica utillaje en taller
       ↓
6. F27.4 — MSA inicial (R&R, bias, linealidad) ← Cara 3 metrología
       ↓
7. MSA OK?
   ├── SÍ → F27.3 Libera a Calidad de empresa
   └── NO → vuelve a F27.1 o F27.2
       ↓
8. F27.6 — Plan calibración periódica activado ← Cara 3
       ↓
9. Calidad de empresa USA utillaje en producción
       ↓
10. F27.5 — Calibración periódica (anual típicamente) ← Cara 3
       ↓
11. F27.7 — Reparación / renovación / retirada si degrada ← Cara 3
```

## Casos de uso IA en Cara 2

### Caso 1 — Sugerencia diseño utillaje desde pieza
- Input: plano cliente + plan control
- IA propone: tipo utillaje (go/no-go vs 3D vs visual), componentes principales, plano preliminar
- Stack: paverbd-experts + qwen2.5-coder + (futuro) CAD-AI
- HITL: diseñador valida/edita CAD final

### Caso 2 — Detección errores mecanizado
- Sensores discretos en CNC + cámara
- IA detecta desviación cota durante mecanizado
- Stack: llama3.2-vision + sensores + reglas
- HITL: operario decide continuar/abortar

### Caso 3 — Predicción tiempo fabricación utillaje
- IA estima horas mecanizado + ajuste basado en complejidad CAD + histórico utillajes similares
- Stack: paverbd-experts + RAG histórico
- Output: plazo entrega calibrado

## Gaps BD para Cara 2 (críticos)

Ver [[08_gaps_bd_ingenieria]] sección "Utillajes de control".

Gap principal: NO EXISTE tabla `engineering.control_fixtures`. La función F27 entera (3 sub-funciones) NO está modelada en BD.

Tabla requerida (propuesta):

```sql
-- PROPUESTA (cuando Director apruebe ADR formal)
CREATE TABLE engineering.control_fixtures (
    id UNIQUEIDENTIFIER PK DEFAULT NEWSEQUENTIALID(),
    fixture_code NVARCHAR(50) NOT NULL UNIQUE,
    fixture_type NVARCHAR(20) NOT NULL CHECK (fixture_type IN ('go_no_go','cmm_3d','visual','laser','sensorized')),
    target_part_id UNIQUEIDENTIFIER FK engineering.products,
    target_die_id UNIQUEIDENTIFIER FK engineering.dies,
    cad_file_path NVARCHAR(500),
    cad_sha256 NVARCHAR(64),
    design_status NVARCHAR(20) CHECK IN ('draft','approved','superseded'),
    manufacturing_status NVARCHAR(20) CHECK IN ('not_started','in_progress','completed','failed'),
    msa_status NVARCHAR(20) CHECK IN ('pending','passed','failed'),
    released_to_quality_at DATETIME2,
    released_to_quality_by UNIQUEIDENTIFIER FK master.users,
    current_location NVARCHAR(100),
    is_shared BIT DEFAULT 1, -- Modelo B (asimetría RLS)
    ...
);
```

Ver también [[03_metrologia_calibracion]] (Cara 3 MSA + calibración) y [[08_gaps_bd_ingenieria]] (plan creación tablas).
