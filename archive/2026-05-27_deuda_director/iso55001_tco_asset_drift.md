# Deuda Director — ISO 55001 / TCO activos drift 6 tablas

**Tarea #39** (CRITICAL #40). Verificado 100% sqlcmd 2026-05-27.

## Problema

6 tablas representan el mismo concepto "activo industrial" en 6 schemas distintos sin canonicalización ni FK común:

| Tabla | Schema | Cols | Concepto |
|---|---|---|---|
| `engineering.dies` | engineering | 40 | Troqueles (activo principal) |
| `master.machines` | master | 62 | Máquinas (prensa, CMM, etc.) |
| `master.asset_lifecycle` | master | 24 | Ciclo de vida abstracto |
| `maintenance.asset_register` | maintenance | 21 | Registro mantenimiento |
| `maintenance.asset_condition_assessments` | maintenance | 16 | Evaluación de condición |
| `costing.gct_assets` | costing | 15 | GCT activos (financiero) |

## Implicación ISO 55001

ISO 55001 (Asset Management Systems) requiere:
- **Asset register único** (cláusula 6.2.1)
- **Lifecycle tracking** consistente (cláusula 9.1.2)
- **TCO calculable** end-to-end (cláusula 6.2.2)

Estado actual: TCO solo en vista `costing.v_die_tco` (1 tipo activo). Resto activos sin TCO calculable.

## 4 opciones Director

**A) Schema canonical `asset.*`** (~3 semanas migración masiva):
- CREATE asset.master (id, asset_type, status)
- FK desde 6 tablas existentes → asset.master.id
- VIEW asset.v_tco unificada (todos los tipos)
- Rompe muchos endpoints (refactor amplio)

**B) Vista canonical `master.v_assets`** (~3 días):
- UNION ALL de 6 tablas con cols comunes (id, type, name, status, company_id)
- Sin tocar FK existentes
- Compatible backwards
- Lectura sí, escritura por dominio

**C) Solo `costing.v_tco_canonical`** (~1 semana):
- Vista TCO para los 6 tipos
- No canonicaliza pero da reporting
- Cumple ISO 55001 cláusula 9.1.2 mínimo

**D) Documentar como deuda + sprint dedicado Q3** (~30min):
- INV-ASSET-DRIFT marca 6 tablas
- Próxima oportunidad refactor

## Pendiente SI/NO Director

A, B, C o D.
