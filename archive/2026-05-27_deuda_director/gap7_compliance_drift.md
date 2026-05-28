# Deuda Director — gap7_compliance.py drift estructural

**Tarea #35** DEUDA CRITICAL. Forense por Sonnet/Explore 2026-05-27.

## Resumen
- **11 queries SQL** (5 SPs + 6 SELECTs directos)
- **25 cols referenciadas** en código
- **10 cols inexistentes** en BD
- **1 tabla inexistente**: `compliance.audit_reports`

## Drift mapeo

**Tabla `compliance.audit_reports`** ✗ NO EXISTE:
- L296: SELECT FROM compliance.audit_reports
- L343: SELECT FROM compliance.audit_reports
- **Endpoints rotos**: `/compliance-report` y `/compliance-reports`

**Columnas inexistentes en `compliance.audit_ledger`**:

| Col código | Real BD |
|---|---|
| `change_timestamp` | `created_date` |
| `affected_table` | `table_name` |
| `affected_record_id` | `record_id` |
| `column_name` | `changed_columns` |
| `old_value` | `old_values` |
| `new_value` | `new_values` |
| `hash_chain_valid` | NO EXISTE |
| `approval_status` | NO EXISTE |
| `is_sensitive_data` | NO EXISTE |
| `user_email` | NO EXISTE |
| `change_reason` | NO EXISTE |

## Veredicto
**Drift estructural NO superficial**. gap7_service.py diseñado para modelo financiero-compliance con:
- Seguimiento granular por columna (column_name/old_value/new_value)
- Integridad criptográfica (hash_chain_valid)
- Aprobaciones (approval_status)
- Clasificación PII (is_sensitive_data)
- Razón cambio (change_reason)

Schema real `compliance.audit_ledger` (10 cols) es auditoría básica genérica.

## 3 opciones Director

**A) Deprecar GAP7** (~2h):
- Quitar router gap7_compliance del __init__
- Archive backend + frontend
- Pierde feature compliance reporting

**B) Refactor integral** (~2 días):
- CREATE TABLE compliance.audit_reports
- ALTER compliance.audit_ledger ADD 5 cols (hash_chain_valid, approval_status, is_sensitive_data, user_email, change_reason)
- Migrar SPs y reescribir gap7_service.py
- Rename 5 cols existentes (change_timestamp→created_date, etc.) en queries

**C) Superficial (NO recomendada — Sonnet warning RIESGO)**:
- Aliasing en vistas con valores NULL
- Fallará validaciones runtime

## Pendiente SI/NO Director

A o B.
