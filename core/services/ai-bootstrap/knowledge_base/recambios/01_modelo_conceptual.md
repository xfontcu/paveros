---
type: knowledge_base
category: recambios
subcategory: modelo_conceptual
quality_score: 5
human_validated: pending
date: 2026-05-16
related: [[README]], [[00_inventario_paverbd_actual]], [[02_disparadores_y_workflows]], [[05_patrones_heredables]]
---

# Modelo conceptual — Recambios en PaverBD/PaverOS

## Smart-Coding V6.4 — Identidad del componente

### Origen
Concilio Digital PaverOS 2026-02-12 (`DEFINICION_DATOS_COMPONENTES.md`):

> "SMART-CODING V6.4 + INPUT ZERO (Del CAD al SQL sin manos)"

### Codificación BD oficial Páver

| Campo | Patrón | Ejemplo | Significado |
|---|---|---|---|
| `die_number` | FK → `engineering.dies` | 2251 | Troquel madre (un componente sin troquel es chatarra — Rol 27) |
| `position_code` | `[A-Z][0-9]{3}` | P101, M204, R001, G102, H003 | Tipo + posición (P=Punzón, M=Matriz, R=Resorte, etc.) — validado regex |
| `revision_code` | `[0-9]{2}` | 00, 01, 02 | Nivel revisión (si cambia geometría, cambia revisión — Rol 15) |
| `component_id` | `NEWID()` auto | UUID | Clave primaria interna (oculta al humano — Rol 4) |

### Codificación oficial MDCT v6.3 (spec contractual proveedores)

> "POSICIÓN-Nº TROQUEL-REVISIÓN-LOTE DE FABRICACIÓN"

### Coexistencia (no contradicción)

- **Smart-Coding V6.4** = formato BD + operación taller interna (Páver)
- **Codificación MDCT** = grabado físico componente + contrato proveedor externo
- **PaverOS debe**: mantener ambas + tabla `master.code_translations` para reconciliación auditable

## 8 Estados del ciclo de vida — MC-17 (heredable PaverOS)

### Vista canónica `engineering.v_component_lifecycle`

| # | event_type | Descripción | Origen evento |
|---|---|---|---|
| 1 | **manufactured** | Componente creado (interno) o recibido (externo) | Compra o fabricación interna |
| 2 | **installed** | Instalado en troquel | Mantenedor monta |
| 3 | **removed** | Retirado del troquel | Mantenedor desmonta (para mantenimiento, scrap, etc.) |
| 4 | **regrind** | Afilado/rectificado en banco | Operario taller ajuste |
| 5 | **replaced** | Sustituido por otro nuevo | Auto-trigger desde install + remove |
| 6 | **inspected** | Inspección dimensional/visual | Calidad o Ingeniería |
| 7 | **repaired** | Reparación profunda (no solo afilar) | Taller utillajes / externo |
| 8 | **scrapped** | Desecho final | Decisión humana + `scrap_reasons` |

### Propiedades del log

- **Immutable + append-only**: triggers bloquean UPDATE/DELETE
- **Hash chain**: cada evento firma con SHA-256 + hash anterior
- **Trazabilidad IATF**: campo `actor_user_id` obligatorio + biometría según evento
- **Vista temporal**: `engineering.v_component_lifecycle` reconstruye historia cronológica de cada instancia

## Cuaderno de vida por instancia física

### Tabla `engineering.component_instances`

| Campo | Tipo | Propósito |
|---|---|---|
| `instance_id` | UNIQUEIDENTIFIER PK | UUID sistema |
| `barcode_id` | NVARCHAR UNIQUE IMMUTABLE | QR físico marcado en componente |
| `spare_part_id` | FK → `spare_part_inventory` | Smart-Code padre |
| `manufactured_at` | DATETIME2 | Fecha fabricación/recepción |
| `current_length_mm` | DECIMAL | Longitud actual (cambia con cada afilado) |
| `minimum_safe_length_mm` | DECIMAL | Límite RUR (si baja de esto, prensa choca) |
| `grinding_count` | INT | Número afilados acumulados |
| `total_strokes_used` | BIGINT | Golpes vida útil consumida |
| `status` | NVARCHAR | Estado vital actual |
| ... | | |

### ⚠️ Grieta detectada
**`grinding_offset_mm` NO EXISTE en `component_instances`**. Rol 26 del Concilio 45 lo pidió en Feb 2026. Pendiente añadir en PaverOS.

## Concepto RUR (Reserva de Uso Restante)

> *"Si la longitud baja de `minimum_safe_length_mm`, la prensa choca. ALERTA CRÍTICA."* — Rol 28 Matricero

### Fórmula vida útil física

```
grinding_allowance_mm = nominal_length_mm - minimum_safe_length_mm
afilados_restantes ≈ grinding_allowance_mm / afilado_promedio_mm
```

### Estados derivados de RUR
- **RUR > 50%**: vida útil amplia
- **RUR 20-50%**: vigilar
- **RUR 10-20%**: planificar reposición
- **RUR < 10%**: ALERTA CRÍTICA
- **RUR ≤ 0**: STOP, no instalar (TR_PreventUnsafeInstallation bloquea)

## Taxonomía componentes (PaverOS DEBE definir formalmente)

### Lo que PaverBD tiene hoy
Todo va a `maintenance.spare_part_inventory`. **No hay distinción formal** entre:

- **Recambio**: pieza del troquel que sustituye otra (punzón, sufridera, columna guía, resorte)
- **Consumible**: se gasta cada uso, no se rectifica (aceite, juntas, tornillería estándar)
- **Herramienta**: para mecanizar/montar, no parte del troquel (brocas CNC, llaves)
- **Utillaje de control**: para medir piezas (jig/fixture/gauge)

### ⚠️ Decisión pendiente Director
Ver [[06_decisiones_pendientes]] sección "Taxonomía".

## Relaciones clave (modelo entidad)

```
engineering.dies (troquel)
    ▲
    │ (1:N)
    │
engineering.die_components (definición componentes del troquel)
    ▲
    │ (1:N — instancias físicas del mismo componente lógico)
    │
engineering.component_instances (instancias físicas con barcode únicos)
    │
    ├── maintenance.spare_part_inventory (Smart-Code padre)
    │
    ├── maintenance.component_lifecycle_log (eventos ciclo vida append-only)
    │
    ├── maintenance.sharpening_records (afilados)
    │
    ├── maintenance.spare_part_movements (kardex)
    │
    ├── quality.certificates (IATF)
    │
    └── engineering.component_interchangeable (cross-troquel)
```

## Intercambiabilidad crítica (Rol 27)

> *"A veces un componente del troquel 2251 me sirve para el 2252 si el punzón es el mismo."* — Rol 27

### Tabla `engineering.component_interchangeable` (mig179 — 10 cols nuevas)
- Permite definir: "componente X de troquel A puede usarse en troquel B/C/D"
- Búsqueda por **dimensiones geométricas** (no solo por código)
- Workflow aprobación: requiere validación Ingeniería antes activar

## Manufacturer ID (Rol 29 — origen externo vs interno)

> *"¿Cómo diferenciamos un recambio fabricado por proveedor externo de uno interno?"* — Rol 29

### Atributo obligatorio en cada instancia
- `manufacturer_id` → FK a `master.suppliers` o `engineering.internal_workshops`
- Certificado calidad obligatorio para externos (`quality.certificates` con FK)

## Quality_Hold por defecto (Rol 24)

> *"Implementar Estado 'Quality_Hold' por defecto. Solo Rol 24/8 puede `released_by_quality`."* — Rol 24 IATF

### Workflow propuesto PaverOS
1. Componente entra (manufactured/received) → estado `quality_hold` automático
2. Calidad inspecciona
3. Si OK → `released_by_quality = TRUE` + evento `inspected` con verdict OK
4. Solo entonces puede pasar a `installed`

### Estado actual PaverBD
PENDIENTE verificar si `quality_hold` ya es default en `spare_part_inventory.status`.

Ver también [[02_disparadores_y_workflows]] (cómo se activan eventos), [[04_grietas_y_mejoras_paveros]] (qué falta), [[05_patrones_heredables]] (qué hereda PaverOS).
