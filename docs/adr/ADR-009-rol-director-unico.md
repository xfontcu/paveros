# ADR-009 — Rol Director único (security_level 7, todos los privilegios)

**Status**: proposed_v1
**Date**: 2026-05-20
**Authors**: Director Xavier Fontcuberta (decisión) + Concilio (dictamen) + Opus (redacción)
**Supersedes**: nada
**Related**: ADR-008 (BD Perfecta), [[user-director-credenciales]]

## Contexto

La sesión 2026-05-20 (cierre hilo #13) reveló que el Director Xavier Fontcuberta tenía
**dos `staff_assignments` activos simultáneamente**:

| role_code | role_name | security_level | valid_from |
|---|---|---|---|
| ROL46 | Gestion IT | 6 | 2026-04-10 |
| ROL24 | Administrador Sistema | 5 | 2026-05-08 |

`_load_role_and_permissions()` devolvía el rol de mayor `security_level` → ROL46 L6.
La memoria del Director y el comentario en `auth.py:dev_login` asumían que ROL24 L5
era el rol único y máximo. El comentario del query (`security_level = 5`) y la realidad
operativa (existencia de L6) estaban desincronizados.

Al exponer la inconsistencia al Director, su respuesta literal fue:

> "El único que tiene todos los privilegios soy yo."

## Decisión

Crear un rol **único, nuevo, irrepetible**: `ROL47 Director` con `security_level = 7`
y vinculado a los **100 permisos activos** del catálogo `dome_iam.permissions`.
Asignarlo exclusivamente al staff `006835F4-C0B3-4E04-A417-35DF295F1F5C` (Director).
Desactivar (no borrar) los assignments anteriores ROL24 + ROL46 del Director.

### Características del nuevo rol

- `role_code = 'ROL47'`
- `role_name = 'Director'`
- `security_level = 7` (nuevo nivel, supera L5 Soberano/Admin y L6 Gestion IT)
- 100 permisos asignados explícitamente vía `dome_iam.role_permissions`
- Asignación única: solo el Director real (`006835F4-...`)
- Otros roles preexistentes (ROL01-ROL46) permanecen intactos para cuando se asignen
  a otros usuarios (operarios, supervisores, etc.)

### Impacto en código backend

`F:/PaverOS/backend/app/api/routes/auth.py:511` filtra `r.security_level = 5` para el
gate del dev-login. Al quitarle al Director sus assignments L5/L6 y darle solo L7,
ese filtro devuelve 0 resultados → dev-login rompe.

**Fix asociado**: cambiar `security_level = 5` por `security_level >= 5` (gate
"existe al menos un admin con rango ≥ 5"). Resto del código ya usa `>= 5` (`dome.py`,
`ai_sql_sandbox.py`). Solo `auth.py:511` y `ai_chat.py:1275` (docstring) están en `= 5`.

## Mini-dictamen del Concilio (47 expertos consultados, opinaron 6)

- 🔐 **CISO**: Concentrar 100 permisos en un rol aumenta superficie de compromiso.
  Mitigado por (a) `audit_ledger_hash_chain` activo (INV-016 ✅), (b) Zero-Typing
  norma constitucional, (c) IA ubicua observando cada acción. **Aprobado con
  requisito de auditoría continua.**
- 🧠 **Arquitecto BD (Dr. Hernández)**: Migración limpia. Tabla system-versioned
  preserva histórico de los assignments desactivados. NO usar DELETE. **Aprobado.**
- 🧾 **CFO/Financiero**: Separation of Duties (SoD) violada por diseño. **Aceptable
  solo en fase desarrollo** (BD sin operarios reales, según `[[project-paverbd-estado-real]]`).
  Revisión obligatoria cuando system_mode pase a NORMAL y entren operarios ≥1.
- 📚 **DPO/Legal**: Documentar la decisión vía este ADR + log auditable de cada
  acción del Director. **Aprobado con ADR.**
- 🔬 **QA**: Smoke test post-V387 obligatorio (JWT debe llevar ROL47 L7 y los 100
  permisos). Invariantes 59/61 deben mantenerse. **Aprobado.**
- 🧑‍💼 **PM/Director Técnico**: Coherente con realidad operativa. **Aprobado.**

## Consecuencias

### Positivas

- **Coherencia identidad-rol**: el Director tiene un único rol que refleja su realidad
  operativa única ("único admin real").
- **Eliminación ambigüedad L5/L6**: ya no hay dos assignments simultáneos; el rol
  efectivo del Director queda definido sin recurrir a "rol de mayor nivel".
- **Memoria sincronizada**: `[[user-director-credenciales]]` se simplifica a un solo
  rol (ROL47 L7) con privilegios explícitos.
- **Audit trail explícito**: cada permiso del Director está en `role_permissions`
  (antes implícito vía `security_level`).

### Negativas / riesgos

- **SoD = 0 para el Director**: ningún check-and-balance interno. Mitigado solo por
  audit trail + IA ubicua. Si el Director se equivoca, no hay otro humano que lo pare.
- **Ruptura silenciosa de `auth.py:511`** si la migración se aplica sin el fix
  paralelo (`= 5` → `>= 5`). El plan ejecuta ambos en la misma sesión.
- **Precedente**: futuros roles podrían pedir L7 también. Norma a documentar:
  L7 reservado al Director y solo al Director. Si otra persona necesita "todos los
  privilegios", se evalúa con ADR específico.

### Plan de revisión

Cuando se cumpla **cualquiera** de las condiciones siguientes, este ADR debe
re-evaluarse:

1. `system_state.state_mode` cambia a `'NORMAL'` (sale de IMPLEMENTACION).
2. Número de operarios reales activos (`box00_adn.staff` con assignment L1-L4 activo)
   pasa de 0 a ≥ 1.
3. Más de un humano necesita acceso administrativo regular.

En cualquiera de los tres casos: redactar ADR-009.1 con separación de funciones real
y, potencialmente, desactivar ROL47 fragmentándolo en sub-roles funcionales (auditor,
operador, configurador) con SoD entre ellos.

## Artefactos

- Migración: `F:/PaverOS/database/migrations/V387_rol47_director_unico.sql`
- Fix backend: `F:/PaverOS/backend/app/api/routes/auth.py:511` (`= 5` → `>= 5`)
- Memoria: `[[user-director-credenciales]]` actualizada tras aplicar

## Sign-off

| Rol | Nombre | Voto |
|---|---|---|
| Director | Xavier Fontcuberta | ✅ (respuesta directa 2026-05-20) |
| CISO | Concilio | ✅ con requisito audit |
| Arquitecto BD | Concilio | ✅ |
| CFO | Concilio | ✅ con revisión obligatoria |
| DPO | Concilio | ✅ con este ADR |
| QA | Concilio | ✅ con smoke test |
| PM | Concilio | ✅ |
