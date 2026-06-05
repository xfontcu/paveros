---
name: feedback-principio-staff-caja-cupula
description: "Principio constitucional Director 2026-05-24: cada staff activo SIEMPRE vinculado a caja nexus + cúpula cuántica vía empresa+departamento. Excepción solo en SYSTEM_MODE=IMPLEMENTACION"
metadata: 
  node_type: memory
  type: feedback
  originSessionId: 726721de-8f57-4ef7-8b3d-48c64add462a
---

# Principio constitucional staff ↔ caja ↔ cúpula

## Regla

**Cada usuario activo (`box00_adn.staff.is_active=1`) DEBE ser alcanzable vía cadena:**

```
staff.department_id → departments(active) → nexus.boxes(scope_type='department', active) → dome_core.cupula_scopes(active)
```

**Sin excepciones en modo NORMAL.** En SYSTEM_MODE=IMPLEMENTACION sí se permite (seeding/migraciones).

## Why

Director 2026-05-24: "cada usuario tiene que estar siempre por una caja nexus y cúpula cuántica, dependiendo a que empresa y departamento pertenezca". Razones:
- **RLS coherente**: company_id se infiere por la cadena. Sin dept → RLS rompe o filtra mal.
- **Autorización completa**: roles/permisos se asignan via staff_assignments que requieren empresa+depto.
- **Observabilidad audit**: cada acción registrable a empresa+dept+cúpula concreta.
- **Zero-typing**: operario nunca elige su empresa/dept manualmente, viene de su asignación.

## How to apply

Cuando se cree o active un staff:
1. Pedir SIEMPRE `email`, `employee_code`, `first_name`, `last_name`, `company_id`, `department_id`.
2. Validar que `department_id` apunta a un `box00_adn.departments` activo de la `company_id` indicada.
3. Validar que ese `department_id` está vinculado a una `nexus.boxes(scope_type='department', is_active=1)` con `cupula_scope_id` válida (cúpula activa).
4. Solo entonces poner `is_active=1`.

En frontend: formulario "Alta usuario" obliga dropdown empresa → dropdown dept (filtrado por empresa). NUNCA permitir guardar con dept vacío si is_active=1.

## Enforcement BD

- **Trigger preventivo** `box00_adn.TR_staff_dept_required` AFTER INSERT/UPDATE — sólo activo si `dome_core.system_state.state_mode='NORMAL'`.
- **Invariante** `INV-DEPT-STAFF` (severity=critical, categoría=arquitectura) — verification_query nightly cuenta violaciones.

## Source-of-truth del modo

- **env var backend**: `SYSTEM_MODE=NORMAL|IMPLEMENTACION|DEVELOPMENT` (proceso uvicorn).
- **BD**: `dome_core.system_state.state_mode` con `is_active=1`.
- **Ambos deben coincidir.** Cambio de modo: actualizar ambos.

## Excepciones documentadas

Cuentas test `*@paver.local` originalmente sin dept fueron asignadas a "General / Sin asignar" de su empresa (2026-05-24). Esto puede repetirse para cualquier futura cuenta de servicio o test, NUNCA dejar dept NULL en NORMAL.

## Relacionado

- [[project-paveros-estructura-organizativa]] asimetría depts vs empresas
- [[session-2026-05-23-visi-endpoint-bugs]] implementación trigger + invariante + sync system_state
- ADR pendiente: formalizar el principio como ADR-020.
