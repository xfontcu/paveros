# Sesión 2026-05-20 — Cierre Hilo #13 (Erradicación Fase 2)

## Resumen ejecutivo

Cierre del hilo #13 abierto en sesión 2026-05-19. Pendientes de ayer ejecutados, más
1 bug nuevo erradicado (regla cero-parches). Estado BD invariantes:
**59/61 PASS** (de 58/61 al inicio). 2 invariantes restantes son épicas conocidas.

## Acciones ejecutadas

### 1. Diagnóstico invariantes
Estado al inicio sesión: **58/61 PASS** (memoria decía 59/61 → 1 regresión).

Fallos identificados:
- `INV-021` Quantity sin negativos — 5 columnas `*quantity*` sin CHECK ≥ 0
- `INV-034` Backup verified — 0 entries `backup_test_log` success en 7 días
- `INV-DOC-100` Documentation gate — 229 columnas/tablas sin MS_Description

### 2. V386 erradicación INV-021

Migración: `F:/PaverOS/database/migrations/V386_fix_inv021_quantity_check_constraints.sql`

5 CHECK constraints añadidos (WITH CHECK, trusted, INV-032 intacto):

| Tabla.columna | Origen | Constraint |
|---|---|---|
| `maintenance.stock_reservations.quantity_reserved` | V381 (ayer, regresión) | `CK_stock_reservations_quantity_reserved_nonneg` |
| `master.consumable_batches.received_quantity` | V006 (preexistente) | `CK_consumable_batches_received_quantity_nonneg` |
| `master.consumable_movements.quantity` | V006 (preexistente) | `CK_consumable_movements_quantity_nonneg` |
| `master.inter_company_loans.quantity` | V005 (preexistente) | `CK_inter_company_loans_quantity_nonneg` |
| `master.tool_movements.quantity` | V006 (preexistente) | `CK_tool_movements_quantity_nonneg` |

Guardia previa: 0 filas con valores negativos en las 5 tablas → aplicación limpia
sin cleanup. Smoke test post-V386: INV-021 violations 5 → 0 ✅.

### 3. Backend reinicio + smoke dev-login

- Backend reiniciado en puerto 8012, `db:true`, 5 workers
- Smoke `POST /api/v1/auth/dev-login` → HTTP 200
- JWT identificó al Director correctamente: `xfontcuberta@paver.es` / staff_id `006835F4-...`

### 4. Bug nuevo erradicado (cero-parches)

`F:/PaverOS/backend/app/api/routes/auth.py:535` tenía `full_name = "Usuario Implementación"`
**hardcoded** — ignoraba `first_name`/`last_name` reales del staff devuelto por la query.
Rompía trazabilidad IATF y logs auditoría.

Fix aplicado: usar `first_name + " " + last_name` reales con fallback a email/employee_code.
Smoke post-fix: JWT devuelve `full_name: "Xavier Fontcuberta"` ✅.

### 5. Memoria desactualizada corregida

`user_director_credenciales.md` decía:
- "ROL24 Administrador Sistema L5 es el único rol del Director"
- "ROL46 Gestion IT L6 NO está asignado a usuarios reales"

Realidad BD verificada hoy:
- Director tiene **dos assignments activos simultáneamente**:
  - ROL46 Gestion IT **L6** (desde 2026-04-10) ← rol efectivo (devuelto en JWT)
  - ROL24 Admin Sistema L5 (desde 2026-05-08) ← gate dev-login
- `_load_role_and_permissions()` retorna el rol de **mayor security_level** → ROL46 L6
- Existen 4 entries "Xavier Fontcuberta" en `box00_adn.staff`, solo 1 (staff_id `006835F4-...`
  email `paver.es`) tiene roles L5+; los otros 3 son seeds/test sin assignments efectivos

## Estado BD

```
sp_check_all_invariants v5 (dinamico):
  Total:  61
  Passed: 59
  Failed: 2
  - INV-DOC-100  (229 cols sin MS_Description)  — épica V278 gate (ADR-008 cat. F)
  - INV-034      (backup_test_log vacío 7d)     — operacional dev (ADR-008 cat. B)
```

Ambos fallos restantes son **épicas conocidas, no regresiones**. Se cierran en sprints
siguientes según orden ADR-008 (P0→D→A→B→C→F→E).

## Pregunta abierta para Director

`dev-login` actualmente:
1. Filtra `r.security_level = 5` en la query SELECT (comentario: "SOLO L5")
2. Pero `_load_role_and_permissions` retorna el rol efectivo (L6 si existe)
3. JWT lleva L6, no el L5 filtrado

**Decisión pendiente**: ¿`dev-login` debe construir el JWT con (a) el rol L5 que filtró
o (b) el rol efectivo del usuario (potencialmente L6)? Hoy se comporta como (b), pero
el comentario en el código sugiere (a). Sin decisión, dejar como está (es funcional).

## Mini-dictamen Concilio (sign-off)

- 🧠 **Arquitecto BD (Dr. Hernández)**: V386 limpia, las 5 constraints trusted, INV-032
  intacto, INV-021 erradicado. Patrón repetible para futuras tablas con `*quantity*`.
- 🧾 **CFO/Financiero**: IATF §4 satisfecho con CHECK hard en BD. Defensa en profundidad.
- 🔐 **CISO**: `full_name` hardcoded corregido restaura trazabilidad auditoría correcta.
- 🔬 **QA**: 59/61 PASS recuperado. 2 pendientes son épicas no urgentes.
- 🧑‍💼 **PM/Director Técnico**: Hilo #13 cerrable. Próximo hilo: decisión semántica
  dev-login L5/L6 + arranque categoría B ADR-008 (backup verification dev).

## Archivos modificados

```
F:/PaverOS/database/migrations/V386_fix_inv021_quantity_check_constraints.sql  (nuevo)
F:/PaverOS/backend/app/api/routes/auth.py                                       (línea 529-541)
```

## Memoria actualizada

```
.claude/.../memory/user_director_credenciales.md   (L6 + dos assignments + staff_id)
```
