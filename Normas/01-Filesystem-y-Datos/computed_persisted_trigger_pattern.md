---
name: computed-persisted-trigger-pattern
description: "Cuando una tabla tiene SYSTEM_VERSIONING + RLS + functions/views SCHEMABOUND, COMPUTED PERSISTED es imposible — usar columnas normales + TRIGGER (patrón V477/V478d)"
metadata: 
  node_type: memory
  type: feedback
  originSessionId: 22a4d20f-b3e7-49f9-b32c-e2d1806723c0
---

**Regla**: Si quieres una columna derivada en tabla `die_components`-like (system-versioned + RLS predicate + funciones SCHEMABINDING que la referencian), NO uses `ADD col AS expr PERSISTED`. Bloquea por 3 capas:

1. SYSTEM_VERSIONING activo bloquea ALTER ADD COMPUTED (error 13724)
2. SCHEMABOUND functions/views bloquean SET SYSTEM_VERSIONING = OFF (error 3729)
3. RLS SECURITY_POLICY también bloquea (error 3729)

**Why**: Sesión 2026-05-25 V478→V478b→V478c→V478d (4 intentos). El intento COMPUTED PERSISTED chocó contra `calc.fn_die_spare_parts_needed`, `engineering.v_components_mdct_classified`, `dbo.sp_rls_engineering_die_components` — cascada destructiva insegura. Solución V478d: columnas normales + TRIGGER patrón V477.

**How to apply**: Para columna derivada en tabla compleja:
1. `ADD col BIT NULL` (columna normal, no computed)
2. `UPDATE inicial` para poblar valores existentes
3. `CREATE TRIGGER AFTER INSERT, UPDATE` con `UPDATE(col_origen)` guard
4. Trigger lee de `dc` (tabla actual) **NO de `inserted`** cuando otro trigger escribe antes (snapshot pre-cambios)
5. `sp_settriggerorder First/Last` si necesitas garantizar orden con otros triggers

Pattern probado: V477 (mdct_classify First) + V478d (spare_part_classify Last) cooperan correctamente.

Ver también [[paveros-bd-perfecta-epica]] · [[session-2026-05-25-mdct-visi-v474-v479]]
