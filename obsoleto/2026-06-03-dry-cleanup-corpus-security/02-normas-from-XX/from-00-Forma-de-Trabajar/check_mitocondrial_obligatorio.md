---
name: feedback-check-mitocondrial-obligatorio
description: Director 2026-05-24 — comprobación profunda mitocondrial OBLIGATORIA con cada cambio/aportación a BD/frontend/backend. Pre-flight + aplicación + post-flight detallado por capas
metadata: 
  node_type: memory
  type: feedback
  originSessionId: 22a4d20f-b3e7-49f9-b32c-e2d1806723c0
---

# Comprobación profunda mitocondrial obligatoria

**Regla constitucional Director 2026-05-24:**

> *"recuerda hacer una comprobación profunda mitocondrial con cada cambio/aportación que hagas a la DB ya sea en el frontend, backend, etc"*

**Why:** una migración que devuelve `verdict=PASS` puede haber roto algo lateralmente (trigger silencioso, vista en cascada, performance, RLS bypass, concurrencia). El sprint forense mitocondrial 2026-05-24 destapó >90 hallazgos precisamente porque nadie había mirado a nivel celular. Aplicar el mismo rigor en cada cambio futuro.

**How to apply:** Cada migración, cada PR backend, cada commit frontend que toque BD/datos requiere TRES fases con detalle medible:

## Fase 1 — Pre-flight mitocondrial
- Estado exacto pre-cambio (counts, sizes, dependencias, locks pendientes)
- Lista de objetos potencialmente afectados (triggers, vistas, procs, RLS, FKs, índices, computed cols)
- Riesgo + reversibilidad + ventana
- Backup reciente confirmado (<24h)

## Fase 2 — Aplicación
- Atómico TRY/CATCH
- Cabecera SET completa (NOCOUNT/XACT_ABORT/QUOTED_IDENTIFIER/ANSI_NULLS/ANSI_PADDING/ANSI_WARNINGS/CONCAT_NULL_YIELDS_NULL/ARITHABORT ON)
- Idempotente (re-ejecutable sin fallar)
- Cero parches (causa raíz, no síntoma)
- migration_history insertado/actualizado

## Fase 3 — Post-flight mitocondrial profundo
Comprobar SIEMPRE estas 8 capas (no solo verdict PASS):

1. **Invariantes**: `sp_check_all_invariants` total ANTES vs DESPUÉS. Cualquier regresión = fail.
2. **Datos**: rows ANTES vs DESPUÉS en tablas tocadas. Cero pérdidas no intencionadas.
3. **Dependencias**: vistas/procs/triggers que dependen de objetos modificados. Probar al menos 1 sample query.
4. **RLS**: cobertura BLOCK+FILTER intacta para tablas tocadas. INV-RLS-BLOCK-COV PASS.
5. **Performance**: si la migración crea índice/regenera trigger/altera column, medir antes/después en queries hot. Sin regresión > 10%.
6. **Concurrencia**: ningún lock pendiente, ningún deadlock generado, RCSI/snap_iso intactos.
7. **Audit ledger**: la migración misma queda registrada en audit_ledger (triggers DDL si aplica).
8. **Verdict consolidado**: PASS solo si las 8 capas verdes. FAIL si cualquiera roja.

## Reporte estandar a Director tras cada V

```
V<N> MITOCONDRIAL CHECK
- Invariantes ANTES: X/Y → DESPUÉS: X'/Y'
- Datos: N rows tocadas/creadas/eliminadas (esperado/real)
- Dependencias: N vistas + M procs + K triggers verificados → todos OK
- RLS: cobertura intacta (X FILTER + Y BLOCK)
- Performance: query X = <Tms antes / Tms después> [regression: N%]
- Concurrencia: 0 deadlocks, 0 long locks
- Audit ledger: registrado (event_id=...)
- VERDICT FINAL: PASS / FAIL
```

## Aplicable también a frontend/backend

**Backend changes** (FastAPI endpoint, model, schema):
- Pre: pytest existing suite passing, smoke endpoint
- Post: pytest + smoke + el endpoint nuevo + endpoints que comparten dependencias

**Frontend changes** (React component, hook, página):
- Pre: build OK, type-check OK
- Post: build + type-check + render del componente + interacción golden path + edge cases + 2-3 paginas relacionadas (no regresiones laterales)

[[feedback_maxima_bd_perfecta]] [[feedback_cero_parches]] [[feedback_perfection_first]] [[project_paveros_bd_perfecta_epica]]
