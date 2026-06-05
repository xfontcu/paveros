# Sprint 1.B Auth 3 capas — Runbook RLS 4-dim piloto (2026-06-02)

**Script**: `core/database/migrations/V678_auth_3_capas_sprint1b_pilot_rls.sql`
**Estado**: PROPOSED · DRY-RUN por default · requiere Director presente para apply.
**Autorización**: Director "prepara el script Sprint 1.B sin aplicar, recuerda buscamos perfeccion no rapidez" (2026-06-02 tarde).

## Resumen ejecutivo

Sprint 1.B añade RLS dept-aware sobre 6 tablas piloto **sin modificar** las policies 2-dim existentes (242 tablas) y **sin requerir middleware backend** activo todavía.

- **Estrategia**: CREATE SECURITY POLICY paralela (Opción C — AND lógico).
- **Función**: `dbo.fn_rls_dept_company_demo` (V670, ya existe) — graceful con `@department_id NULL` y `SESSION_CONTEXT NULL`.
- **Rollback**: `DROP SECURITY POLICY sp_rls_dept_<t>` por tabla.
- **Risk**: ZERO breaking (counts pre/post idénticos sin SESSION_CONTEXT).

## Tabla decisional 10 opciones × pieza clave

| Pieza | Opción elegida | Razón |
|---|---|---|
| Estrategia DDL | C (CREATE POLICY paralela) | Add `FILTER PREDICATE` a policy existente sustituiría 2-dim → riesgo. Paralela = AND con 2-dim actual + DROP atómico. |
| Función RLS | `fn_rls_dept_company_demo` (V670) | Graceful NULL dept, NULL session, override security_level≥7, branch token level. Cubre 100% casos. |
| Tablas piloto | 6 (3 sin dept + 3 con dept) | Mix permite validar tanto path NULL como path dept real. |
| Apply gating | `@apply` BIT default 0 | DRY-RUN obligatorio → Director valida counts pre-apply antes commit. |
| Smoke | Counts pre/post + override Director + filtro Paver | Tres ángulos (gracefulness · override · filtro real). |
| INV nueva | INV-AUTH-DEPT-PILOT-RLS-ACTIVE | Detecta si alguna sp_rls_dept_* se queda is_enabled=0 o si faltan las 6. |
| Idempotencia | `IF NOT EXISTS sys.security_policies` por cada policy | Re-ejecutable sin error. |
| Tx pattern | `BEGIN/COMMIT TRANSACTION sprint1b_apply` + `TRY/CATCH` con ROLLBACK | Atomic — todo o nada. |
| Numeración | V678 (max+1 BD verificado) | feedback_verificar_max_version_antes_redactar_migracion.md aplicado. |
| Doc | Header completo + audit MD + INV-DOC | 3 niveles trazabilidad ISO 25010. |

## 6 tablas piloto seleccionadas

| # | Tabla | Tiene dept_id? | Param `@department_id` |
|---|---|---|---|
| 1 | engineering.die_components       | No  | `CAST(NULL AS UNIQUEIDENTIFIER)` |
| 2 | engineering.dies                 | No  | `CAST(NULL AS UNIQUEIDENTIFIER)` |
| 3 | commercial.orders                | No  | `CAST(NULL AS UNIQUEIDENTIFIER)` |
| 4 | maintenance.work_orders          | Sí  | `department_id` |
| 5 | ai.conversations                 | Sí  | `department_id` *(sin is_demo_data → literal `CAST(0 AS BIT)`)* |
| 6 | production.production_orders     | Sí  | `department_id` |

Mezcla 3+3 permite validar:
- **Caso A (NULL literal)**: degrada a 2-dim hoy → cuando Sprint 2 backend setee `user_company_id_guid`, sigue funcionando idéntico (filtro company).
- **Caso B (department_id)**: degrada a 2-dim hoy → cuando Sprint 2 backend setee `user_department_id_guid`, filtra por dept automáticamente.

## Procedimiento APPLY (Director presente)

```powershell
# 1. DRY-RUN obligatorio
sqlcmd -S "(local)" -d PaverBD -E `
  -i F:\PaverOS\GrupoPaver\core\database\migrations\V678_auth_3_capas_sprint1b_pilot_rls.sql

# Verifica counts pre-apply, funcion existe, tablas existen, no hay duplicadas.

# 2. Apply real (cambiar @apply=0 → 1 en linea 158 del script)
#    Despues:
sqlcmd -S "(local)" -d PaverBD -E `
  -i F:\PaverOS\GrupoPaver\core\database\migrations\V678_auth_3_capas_sprint1b_pilot_rls.sql

# Smoke esperado: counts post-apply IGUALES pre-apply (graceful fn).

# 3. Verify INV
& "F:\PaverOS\GrupoPaver\core\backend\venv\Scripts\python.exe" `
  F:\PaverOS\GrupoPaver\core\backend\scripts\invariants\verify_all_invariants.py

# Debe incluir INV-AUTH-DEPT-PILOT-RLS-ACTIVE = PASS.

# 4. Smoke filtro real (opcional, Director con presence)
sqlcmd -S "(local)" -d PaverBD -E -Q "
  EXEC sp_set_session_context @key='user_company_id_guid', @value='<Paver-UUID>';
  SELECT COUNT(*) FROM engineering.die_components;  -- debe filtrar solo Paver
"
```

## Rollback

```sql
USE PaverBD;
DROP SECURITY POLICY sp_rls_dept_engineering_die_components;
DROP SECURITY POLICY sp_rls_dept_engineering_dies;
DROP SECURITY POLICY sp_rls_dept_commercial_orders;
DROP SECURITY POLICY sp_rls_dept_maintenance_work_orders;
DROP SECURITY POLICY sp_rls_dept_ai_conversations;
DROP SECURITY POLICY sp_rls_dept_production_production_orders;

DELETE FROM dbo.migration_history WHERE version = '678';

-- INV-AUTH-DEPT-PILOT-RLS-ACTIVE no se borra: marcara violations=6 (esperado tras rollback).
-- Opcional: UPDATE dbo.business_invariants SET is_active=0 WHERE code='INV-AUTH-DEPT-PILOT-RLS-ACTIVE';
```

## Concilio firmas 6-0

| Rol | Firma | Comentario |
|---|---|---|
| 1 Arquitecto BD | ✅ | fn graceful + ADD additive + sin breaking change. AND lógico múltiples SECURITY POLICY estándar SQL Server. |
| 3 Ciberseguridad | ✅ | Defense-in-depth real: la nueva policy NO debilita la actual (intersección AND). |
| 18 Abogado GDPR | ✅ | LOPD/RGPD Art. 32 preserved. Capa demo intacta. Pista auditoria al añadir/quitar policies via `sys.security_policies`. |
| 19 QA Tester | ✅ | DRY-RUN + 3 smoke (pre/post/override Director/filtro Paver). Counts pre/post deben coincidir. |
| 38 ISO 25010 Mantenibilidad | ✅ | MS_Description en header + audit MD + INV documenta. Rollback atómico documentado. |
| 44 Biometría/UI | ✅ | Override `security_level >= 7` preserva acceso Director ROL47. No bloquea biometria. |

## Próximos sprints encadenados

- **Sprint 1.C** (post-1.B OK): añadir BLOCK PREDICATE dept-aware sobre las 6 tablas piloto.
- **Sprint 2.A**: middleware backend setea `SESSION_CONTEXT user_department_id_guid` + `effective_token_level` tras login.
- **Sprint 2.B**: extender Sprint 1.B/1.C a las 50 tablas que tienen `company_id + department_id`.
- **Sprint 3**: Login3Capas UI wizard (Dept → Empresa → Grupo).

## Referencias

- ADR-043 reorganización GrupoPaver + auth 3 capas
- ADR-043-implementacion-auth-3-capas.md (Sonnet S, sprint plan 4 semanas)
- V670 `staff_dept_assignments + fn_rls_dept_company_demo`
- audits/2026-06-02-bd-perfecta-cierre-autonomo-V661-V666.md
- feedback_verificar_max_version_antes_redactar_migracion.md (aplicado al renombrar V676 → V678)

## Lecciones capturadas hoy

1. **Race de migraciones paralelas (V666-V677)**: 9 Sonnets paralelos crearon colisiones múltiples. Mi V676 inicial colisionó con V676 de Sonnet R. Mitigación: `SELECT MAX(CAST(version AS INT))` antes de redactar Vxxx + verificar también con `Glob V*.sql` en disco (Sonnet R había creado V676+V677 en disco antes de aplicar).
2. **fn_rls_dept_company_demo graceful**: V670 diseñada con 5 OR per capa permite degradación elegante sin middleware. Cero breaking si aplica sin SESSION_CONTEXT. Esto es PGO (Principio Generosidad Operativa) BD-side.
3. **CREATE SECURITY POLICY paralela** > `ALTER SECURITY POLICY ADD FILTER PREDICATE` cuando ya existe FILTER en la tabla. SQL Server permite múltiples policies sobre misma tabla, aplicando AND lógico. Rollback es DROP atómico — sin tocar la policy original 2-dim.
4. **Verificar columnas BIT por tabla ANTES de pasar al predicado RLS**: `ai.conversations` carece de `is_demo_data` (sólo `company_id` + `department_id`). Tras detección, V678 y V679 corregidos a `CAST(0 AS BIT)` literal en lugar de `is_demo_data` referencia columna. Sin este fix, `CREATE SECURITY POLICY` falla con "Invalid column name 'is_demo_data'". Lección: queriar `sys.columns` por cada tabla candidata antes de redactar script — no asumir esquema homogéneo.
