# Deuda Director — ETL 377 rows audit_ledger cross-schema

**Tarea #36**. Forense Sonnet/Explore 2026-05-27.

## Recuento verificado

| Schema | Rows | Última inserción | Estado |
|---|---|---|---|
| `dbo.audit_ledger` | 5,620,846 | 2026-05-27 (hoy) | ✓ Canónica + V517 inmutable |
| `maintenance.audit_ledger` | 375 | 2026-05-25 | ETL stale |
| `audit.audit_ledger` | 2 | 2026-04-20 | Stub histórico |
| `compliance.audit_ledger` | 0 | NULL | Nunca usado |

**Total drift = 377 rows** (375+2 fuera de canónica).

## Schemas diferentes (no es simple ETL)

- **dbo.audit_ledger** (canónica): 16 cols, IATF SR-1.2, hash_chain inmutable (V517)
- **maintenance.audit_ledger**: 18 cols, UUID-based, ip_address + integrity_hash, 14 triggers activos
- **audit.audit_ledger**: 13 cols, entity-based (no row_id)
- **compliance.audit_ledger**: 10 cols, gap7-modelo (cols mencionadas en #35)

## Flujo escritura actual

```
backend → sp_audit_log_event() → dbo.audit_ledger  (único punto entrada)

PARALELO (legacy triggers):
  14 triggers BD → maintenance.audit_ledger (prod_orders, mfg_orders, machines)
  3 SPs        → audit.audit_ledger (apply_gdpr, approve_drawing, set_context)
```

## 3 opciones Director (recomendado Sonnet: A)

**A) Redirigir triggers maintenance→dbo** (~1 semana):
- 14 triggers → INSERT a dbo.audit_ledger con `source_schema` column
- DROP compliance.audit_ledger (0 impacto)
- 377 rows quedan en tablas legacy como anexos read-only
- Cero riesgo, máximo impacto operacional

**B) Migrar 377 rows + DROP 3 vacías** (~2-3 semanas):
- IDENTITY offset para audit_id conflicts
- Validación integridad post-migración
- Deprecate audit/maintenance/compliance schemas audit_ledger

**C) Mantener tal cual + SLA divergente** (no recomendado):
- 3 schemas = 3 políticas retención
- Reports inconsistentes
- Auditoría fragmentada

## Pendiente SI/NO Director

A, B o C.
