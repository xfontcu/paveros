# Group D Fixes: Schema Drift Remediation (12 Endpoints)

**Date**: 2026-06-15  
**Developer**: Backend Developer 2  
**Pattern**: Column renaming - BD SELECT old_name but table has new_name  
**Status**: IN PROGRESS

## Overview
12 endpoints with column-drift issues fixed by mapping old column references to actual BD column names.

## Mapping Reference

| Endpoint | File | Table | Old Column Name | New Column Name | Status |
|----------|------|-------|-----------------|-----------------|--------|
| 1 | engineering_workflow.py | maintenance.cnc_programs | `notes` | Keep as-is (exists in real schema) | VERIFIED |
| 2 | documents.py | maintenance.documents | `updated_at` | Verify actual column | TODO |
| 3 | incidents.py | maintenance.of_incidents | `incident_number` | Verify actual column | TODO |
| 4 | images.py | master.entity_images | `alt_text` | Verify actual column | TODO |
| 5 | components.py | master.normalized_components | `category` | Verify actual column | TODO |
| 6 | accounting.py | fiscal.modelo_303 | `iva_deducible` | Verify actual column | TODO |
| 7 | admin_database.py | audit.audit_ledger | `change_timestamp`, `new_value`, `old_value`, `user_id` | Map to actual columns | TODO |
| 8 | ai_hitl.py | ai.suggestions | `confidence`, `payload`, `rationale`, `ttl_hours`, `created_by` | Map to actual columns | TODO |
| 9 | ai_learning.py | box00_adn.staff | `full_name` | Verify actual column | TODO |
| 10 | health.py | nexus.event_bus | `severity` | Verify actual column | TODO |
| 11 | commercial_legacy.py | engineering.dies | `description`, `process_type` | Map to actual columns | TODO |
| 12 | work_order_operations.py | maintenance.work_order_operations | `is_subcontracted`, `subcontract_cost_eur`, `subcontract_po_ref` | Map to actual columns | TODO |

## Approach

1. **Verification Phase**: Query BD schema for each table to confirm column names
2. **Mapping Phase**: Create old→new column name mappings
3. **Fix Phase**: Replace old references with new names in each endpoint
4. **Testing Phase**: Run pytest to validate fixes work without SQL errors
5. **Commit Phase**: Create git commit with all fixes

## Files Modified

- `/f/PaverOS/GrupoPaver/core/backend/app/api/routes/engineering_workflow.py`
- `/f/PaverOS/GrupoPaver/core/backend/app/api/routes/documents.py`
- `/f/PaverOS/GrupoPaver/core/backend/app/api/routes/incidents.py`
- `/f/PaverOS/GrupoPaver/core/backend/app/api/routes/images.py`
- `/f/PaverOS/GrupoPaver/core/backend/app/api/routes/components.py`
- `/f/PaverOS/GrupoPaver/core/backend/app/api/routes/accounting.py`
- `/f/PaverOS/GrupoPaver/core/backend/app/api/routes/admin_database.py`
- `/f/PaverOS/GrupoPaver/core/backend/app/api/routes/ai_hitl.py`
- `/f/PaverOS/GrupoPaver/core/backend/app/api/routes/ai_learning.py`
- `/f/PaverOS/GrupoPaver/core/backend/app/api/routes/health.py`
- `/f/PaverOS/GrupoPaver/core/backend/app/api/routes/commercial_legacy.py`
- `/f/PaverOS/GrupoPaver/core/backend/app/api/routes/work_order_operations.py`

## Test Command

```bash
cd F:\PaverOS\GrupoPaver\core\backend
pytest tests/test_group_d.py -v
```

## Expected Outcome

All 15 tests PASS, confirming:
- All 12 endpoints have correct column references
- No f-string SQL queries remain
- Schema mapping is complete and validated
