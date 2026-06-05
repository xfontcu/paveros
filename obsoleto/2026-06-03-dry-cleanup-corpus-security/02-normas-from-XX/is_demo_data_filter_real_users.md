---
name: feedback-is-demo-data-filter-real-users
description: REGLA CONSTITUCIONAL Director 2026-05-28 — usuarios reales (is_demo_data=0) que hacen login en SYSTEM_MODE=NORMAL DEBEN ver solo filas is_demo_data=0. Las filas seed (is_demo_data=1) son INVISIBLES para login real. Cualquier conclusión "sistema funciona al 100%" debe distinguir entre "vista sandbox/admin que ve todo" y "vista real Director que ve 0 hasta operativa". Implementación pendiente RLS + middleware + frontend filter.
metadata:
  node_type: memory
  type: feedback
  originSessionId: c2e3285f-0d19-4554-bbb6-a54103926d26
---

**Regla constitucional (Director 2026-05-28)**:

> "Recuerda que en modo implementación los datos no son reales. Cuando entras con login no se ven los datos inventados, solo ves datos reales."

Cuando un **usuario real** (`is_demo_data=0` en `dome_iam.users`) hace login en sesión con `SYSTEM_MODE=NORMAL`:

- **NO ve** filas con `is_demo_data=1` en CUALQUIER tabla operativa.
- Solo ve filas `is_demo_data=0` (datos reales producción).

En PaverOS hoy 2026-05-28 solo Xavier Fontcuberta (`xfontcuberta@paver.es`, staff `006835F4-...`) es real. **Todos los demás usuarios, todas las piezas, troqueles, OFs, etc son seed** (`is_demo_data=1` por V532 DEFAULT).

Por tanto cuando Director hace login real en NORMAL, ve la BD **vacía operativamente** (0 die_components, 0 spare_part_inventory, 0 work_orders, ...) hasta que se marquen filas reales `is_demo_data=0`.

**Why**: ADR-005 (memoria `project_paveros_two_mark_seeds.md` 2026-05-19) declaró doble marca seed/demo con matriz visibilidad 4 estados (auth × system_mode). V531+V532 (sesión 2026-05-28) añadieron las columnas físicamente pero **NO implementaron el filtro** (verificado: 0 referencias en backend/app, 0 en frontend, 0 security_policies con predicate is_demo_data). Sistema sigue mostrando todo a todos.

**How to apply**:

1. **CUALQUIER conclusión** sobre "estado funcional" debe distinguir 2 vistas:
   - **Vista sandbox/admin** (sin filtro): cuenta TODOS los registros (seed + real).
   - **Vista real Director** (filtra `is_demo_data=0`): cuenta solo reales.

   Ejemplo memoria correcta:
   > "Gestión recambios 100% funcional con 1192 die_components (todos seed implementación).
   >  Vista real Director: 0 piezas hasta marcar reales."

   Ejemplo memoria incorrecta (no hacer):
   > "Gestión recambios 100% funcional con 1192 piezas." [omite contexto seed]

2. **Antes de declarar invariante PASS** que cuente filas operativas: confirmar si la query filtra `is_demo_data=0`. Si no, el invariante mide modo implementación, no realidad operativa.

3. **Antes de presentar gráfica/dashboard al Director**: aclarar si datos mostrados son seed o reales.

4. **Implementación pendiente** (V554+ sesión dedicada):
   - **RLS expansion**: añadir FILTER PREDICATE `[is_demo_data]=0 OR SESSION_CONTEXT(N'see_demo_data')=N'true'` a las 311 tablas con `is_demo_data` (V532). Vista admin/dev set SESSION_CONTEXT see_demo_data='true', vista real default='false'.
   - **Backend SessionContextMiddleware**: setear `see_demo_data` según `user.is_demo_data` y `SYSTEM_MODE`:
     - user.is_demo_data=0 + SYSTEM_MODE=NORMAL → SESSION_CONTEXT('see_demo_data')='false' (ve solo reales)
     - user.is_demo_data=1 OR SYSTEM_MODE=IMPLEMENTACION → SESSION_CONTEXT('see_demo_data')='true' (ve todo)
   - **Frontend toggle**: switch UI "ver datos demo" para admin (Rol 25 Soberano) — visible solo si rol lo permite.
   - **Reformular invariantes** que cuentan filas: añadir filtro is_demo_data=0 si miden realidad operativa, mantener sin filtro si miden integridad estructural.

5. **Matriz visibilidad ADR-005 (referencia)**:

| user.is_demo_data | system_mode | Filas visibles |
|---|---|---|
| 1 (seed user) | cualquiera | TODO (incluye demo) |
| 0 (real) | IMPLEMENTACION | TODO (incluye demo, con badge) |
| 0 (real) | NORMAL | Solo is_demo_data=0 (modo producción) |
| anonymous | NORMAL | Solo is_demo_data=0 + is_catalog_seed=1 |

**Origen**: Director 2026-05-28 corrigió mi conclusión "gestión recambios 100% funcional". Forense Sonnet 2026-05-28 verificó implementación pendiente.

Conecta con: [[project_paveros_two_mark_seeds]], [[CONSTITUCION-PAVEROS-OPERATIVA]] (§2.6 3 Universos REAL/TEST/SIMULATION), [[session_2026_05_28_marathon_bd_99pct]] (V531+V532 columnas añadidas pero sin filter), [[user_director_credenciales]] (Xavier único real).
