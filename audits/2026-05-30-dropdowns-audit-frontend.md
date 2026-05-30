# Auditoría dropdowns frontend PaverOS — 2026-05-30

**Tarea #44** Concilio: identificar dropdowns potencialmente vacíos que bloqueen operario.
**Agente**: Sonnet Explore (read-only)
**Alcance**: 107 páginas + 19 componentes con `<select>` o `<DropdownWithAddButton>`

---

## Resumen ejecutivo

| Categoría | Count | Definición |
|---|---|---|
| **CRÍTICO** | ~98 | `<select>` sin fallback + sin botón add inline |
| **MEDIO** | 4 | `DropdownWithAddButton` pero sin mensaje "no hay X" |
| **OK** | 0 | Ningún dropdown con AMBOS fallback + add |

Solo 4 archivos usan `DropdownWithAddButton` actualmente:
- `CncProgramList.tsx`
- `DieDetail.tsx`
- `ExternalProjectCreate.tsx`
- `HimInterventions.tsx`

**Causa raíz**: 103/107 archivos usan `<select>` nativos sin protección de "lista vacía".

---

## Top 20 dropdowns CRÍTICOS

| Archivo | Línea | Dropdown | Fuente items | Bloqueante? |
|---|---|---|---|---|
| `IncidentList.tsx` | 136 | statusFilter | Hardcoded enum | NO (filtro) |
| `IncidentList.tsx` | 148 | severityFilter | Hardcoded enum | NO (filtro) |
| `AuditPortal.tsx` | 225 | statusFilter | Hardcoded enum | NO (filtro) |
| `AuditPortal.tsx` | 569 | selectedAuditId | API query | **SÍ** (vacío bloquea) |
| `AuditPortal.tsx` | 582 | typeFilter | Hardcoded enum | NO |
| `AuditPortal.tsx` | 594 | statusFilter | Hardcoded enum | NO |
| `AuditPortal.tsx` | 754 | typeFilter | Hardcoded enum | NO |
| `AuditPortal.tsx` | 882 | auditor_type | Hardcoded enum | NO |
| `AuditPortal.tsx` | 901 | staff_id | API query staffList | **SÍ** |
| `ComponentNew.tsx` | 188 | die_id | API query diesData | **SÍ** |
| `ComponentNew.tsx` | 208 | component_category | Hardcoded enum | NO |
| `ComponentNew.tsx` | 259 | material_id | API query materialsData | **SÍ** |
| `ControlPlanEditor.tsx` | 351 | char_type | Hardcoded enum | NO |
| `ControlPlanEditor.tsx` | 410 | sample_frequency | Hardcoded enum | NO |
| `QuotationCreate.tsx` | 147 | quotation_type | Hardcoded enum | NO |
| `IncidentList.tsx` | 299 | nested form | Form state context | varía |
| `DieDetail.tsx` | 393 | maintenance type | API query | **SÍ** |
| `DieDetail.tsx` | 534 | status filter | API query | NO |
| `DieDetail.tsx` | 1082 | role assignment | API query | **SÍ** |
| `WarehouseInventory.tsx` | 231 | status | Hardcoded enum | NO |

**Bloqueantes reales** (lista vacía = operario no puede continuar form): ~30-40 casos críticos del subset.

---

## Distinción enum vs API

### Hardcoded enums (no necesitan fallback)
- statusFilter / severityFilter / typeFilter etc. — la BD CHECK constraint garantiza opciones fijas
- Si el enum cambia en BD → /enum-values endpoint actualizado (V-579 ya implementado)
- **Acción**: convertir a `useEnumValues` hook (single source of truth BD)

### API-driven (necesitan fallback OR add inline)
- die_id, material_id, supplier_id, staff_id, customer_id — pueden estar vacíos
- **Acción primaria**: añadir `<DropdownWithAddButton>` con `addModalTitle` y `onAdd`
- **Acción secundaria**: si no se puede añadir desde frontend (entidad física), mostrar message "Sin X disponible — contactar Director / ir a /master-data"

---

## Plan de acción recomendado

### Sprint corto (1-2 días)

1. **Fix bloqueantes top 10** (operario no puede continuar):
   - `AuditPortal.tsx` line 569 selectedAuditId
   - `ComponentNew.tsx` die_id + material_id (ya cierre #124 cubre via Wizard)
   - `DieDetail.tsx` maintenance type + role assignment
   - Patrón: fallback message + redirect a master

2. **Migrar enums a useEnumValues hook** (single source BD):
   - statusFilter / severityFilter / typeFilter / char_type etc.
   - Ya existe hook `useEnumValues` (V-579), solo extender uso

### Sprint medio (3-5 días)

3. **Migrar dropdowns API a `DropdownWithAddButton`**:
   - Top 30 casos críticos
   - Sonnet refactor masivo por bloques temáticos

4. **Estandar UI fallback empty**:
   - Componente reusable `<EmptyDropdownNotice path="/master-data" entity="dies" />`

### Sprint largo (1+ semana)

5. **Auditoría completa** los 103 archivos restantes
6. **Tests UI** con datos vacíos (simulando master data fresh install)

---

## Mitigantes existentes

- 4 archivos ya usan `DropdownWithAddButton` — pattern adopción debe extenderse
- `V581` UPDATE marcó catálogos universales (`is_demo_data=0`) — Director real ya ve press_lines (32 reales), process_types, etc.
- En SYSTEM_MODE=NORMAL con catálogos seedeados, los dropdowns API NO están vacíos en producción
- **Riesgo real**: solo en sandbox / fresh install / nuevo customer onboarding

---

## Cumplimiento normativo

- **PGO (Principio Generosidad Operativa)**: facilitar al siguiente compañero. Dropdown vacío sin pista = mala UX
- **Zero-Typing constitucional**: ya cumplido (dropdown vs free text), pero dropdown vacío rompe el modelo
- **ISO 9001 §7.5.3** información documentada accesible: messages claros cuando data master incompleto

---

## Referencias

- Tarea #43 (S7.2) ya creó patrón `DropdownWithAddButton`
- Tarea #44 (esta) generó este inventario
- Tarea #74 (F5) aplicó DropdownWithAddButton a top 10 páginas → 4 archivos completados, queda backlog

**Pendiente decisión Director**: priorización subset (top 30 bloqueantes) o refactor masivo Sonnet (~100 archivos en bloques temáticos).
