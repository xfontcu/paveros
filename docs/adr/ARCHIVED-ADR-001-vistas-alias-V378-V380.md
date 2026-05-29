# ADR-001 — Vistas alias V378/V380 (compat backend transitorio)

- **Status:** `accepted` — **VOTO DIRECTOR 2026-05-15 (firma textual): OPCIÓN A — REVERTIR**
- **Firma textual del Director (cita literal sesión 2026-05-15):** *"Firmo ADR-001 opción A, ADR-002, ADR-003 oleadas 1-4"*
- **Fecha propuesta:** 2026-05-15
- **Fecha aplicación migraciones (de facto):** V378 = 2026-05-13 01:36, V380 = 2026-05-13 01:40
- **Autor(es):** Opus 4.7 (síntesis de 3 rounds del Concilio 47)
- **Concilio relevante:** Arquitecto BD, Ciberseguridad Industrial, Backend Dev (#10), IATF 16949, Escriba Documentación, Logística (#9), Sostenibilidad, Director (voto dirimente pendiente)
- **Drop / sunset date:** **POR DEFINIR** — depende de la decisión final entre A / B / C+

> ✅ **DECISIÓN FINAL — OPCIÓN A (REVERTIR) — Director 2026-05-15**
>
> Plan de cierre:
> 1. **V379 backend fix completo**: refactor de ~150 líneas en ~20 archivos backend Python para usar nombres canónicos (`box00_adn.staff` en lugar de `rrhh.staff`, `dome_iam.users + box00_adn.staff` en lugar de `auth.users`, eliminar referencias a columnas placeholder `accounting.asiento.total_debe/total_haber`, `banking.cuenta_bancaria.titular/estado`, `accounting.plan_cuentas.is_active/tipo_cuenta/grupo_cuenta`, `engineering.cam_executions` en lugar de `cam_programs_pew`)
> 2. **Smoke E2E completo** del backend refactorizado (3 ciclos verdes obligatorios — exigencia rol #10 Backend Dev del Concilio)
> 3. **V383 DROP**: vistas alias `rrhh.staff`, `auth.users`, `engineering.cam_programs_pew` + columnas placeholder añadidas por V378
> 4. **Verificación post-V383**: invariante INV-XXX que confirma que los nombres no canónicos NO existen en BD
>
> **Coherencia con ADR-002**: opción A es la única que cumple "cero parches" — corrige causa raíz (backend mal escrito) en lugar de adaptarse al síntoma.
>
> **Implementación**: planificada para sesión específica con OK explícito por cada migración/refactor. NO aplicar V383 antes de smoke E2E verde 3 ciclos.

## Contexto y problema

Tras smoke E2E nocturno del 12-may, se detectaron **~78 endpoints con error 500** por **10 patrones de bug** en backend Python (10 archivos, ~150+ líneas afectadas). El backend espera nombres de tablas y columnas que **no son canónicos** en la BD:

| Lo que el backend espera (no canon) | Lo que es canon en BD |
|---|---|
| `rrhh.staff` | `box00_adn.staff` |
| `rrhh.staff.full_name` | `first_name + ' ' + last_name` (computed) |
| `auth.users` | `dome_iam.users` ⋈ `box00_adn.staff` |
| `accounting.asiento.total_debe` | (no existía — añadida con DEFAULT 0) |
| `accounting.asiento.total_haber` | (no existía — añadida con DEFAULT 0) |
| `banking.cuenta_bancaria.titular` | (no existía) |
| `banking.cuenta_bancaria.estado` | (no existía) |
| `accounting.plan_cuentas.is_active/tipo_cuenta/grupo_cuenta` | (no existían) |
| `engineering.cam_programs_pew` | `engineering.cam_executions` |

Se aplicó **V378** (vistas alias + columnas placeholder) y **V380** (vista alias `cam_programs_pew`) como solución transitoria. **V379** (corregir backend) se planeó en comentario pero **nunca se aplicó** — los patrones P3, P4, P5, P8 quedaron abiertos.

**Cuantificación blast radius backend** (sesión 2026-05-15):
- 114 referencias a 11 nombres no canónicos en ~20 archivos backend
- `full_name` solo: 195 usos en 8+ archivos
- P3 parcial (métodos en `sql_safety.py:250-266` y `database.py:419` existen, falta implementación en `rrhh.py:114`)
- P4 (JOIN bug en `rrhh.py`) sin resolver
- P5 (`next_maintenance_strokes`) ya resuelto en V377
- P8 (`customer_part_number`) 15 refs sin resolver

## Decision drivers

1. **Preferencia personal del Director "cero parches"** (registrada en memoria Opus `feedback_perfection_paveros.md` — no es regla escrita del corpus)
2. **Patrón formal del corpus**: `Caja08_GMAO_Biblia.md` sección 7 — "Deudas Técnicas Documentadas" + jurisprudencia interna (DT-GMAO-01..05, INV-058, H8)
3. **Coste real refactor backend**: ~150+ líneas en ~20 archivos
4. **Voto Concilio 2º round**: 5A / 2C / 0B (5 expertos votan revertir, 2 votan híbrido transitorio, 0 votan ratificar permanente)
5. **Veto implícito** de Arquitecto BD + Ciberseguridad contra ratificación permanente
6. **Gap de gobierno detectado**: no existía carpeta ADR formal → este es el primer ADR del proyecto (creado para cerrar G1)

## Opciones consideradas

1. **A puro — Revertir V378/V380 + completar V379**: corregir backend Python (~150 líneas en 20 archivos), después V383 dropea vistas alias y columnas placeholder. BD perfectamente canónica.
2. **B puro — Ratificar V378/V380 como permanentes**: aceptar dual-canonical (BD soporta nombres canónicos Y los del backend). Revoca preferencia "cero parches" como regla. Sin V379.
3. **C+ formal — Híbrido documentado como Deuda Técnica** (patrón Caja08 §7): documentar V378/V380 como `DT-V378` / `DT-V380` con causa raíz, responsable, versión destino V379. Backend fix arranca en paralelo. V383 condicional a smoke E2E verde 3 ciclos. Compatible con preferencia "cero parches" siempre que la fecha de cierre se cumpla.

## Decisión

**[PENDIENTE VOTO DIRECTOR]**

Esta sección se completará cuando el Director (Xavier Fontcuberta) emita voto formal en próxima sesión. El Concilio recomienda **C+ formal** por mayoría operativa, pero la opción B no está formalmente prohibida por el corpus (solo por preferencia personal).

## Consecuencias previstas por opción

### Si se elige A
- **Positivas**: BD perfectamente canónica, sin deuda técnica nueva
- **Negativas**: ~150 líneas backend a refactorizar, posible inestabilidad frontend durante el refactor, requiere coordinación de despliegue
- **Deuda generada**: ninguna nueva (cierra deuda V378/V380)

### Si se elige B
- **Positivas**: cero coste backend, decisión definitiva
- **Negativas**: revoca preferencia "cero parches" como regla, dual-canonical permanente, Concilio operativo (5/7) en desacuerdo, columnas placeholder sin trigger calculador (`total_debe DEFAULT 0` sin nadie que lo mantenga consistente)
- **Deuda generada**: dual-canonical permanente con riesgo de divergencia BD↔código

### Si se elige C+
- **Positivas**: compatible con preferencia "cero parches" + corpus formal + jurisprudencia interna; cierra G1 (creando este ADR)
- **Negativas**: requiere disciplina de cumplir fecha de cierre, V379 con owner asignado y SLA
- **Deuda generada**: `DT-V378` y `DT-V380` con plan de cierre formal en V383

## Verificación / Compliance

Hasta voto Director, este ADR no es enforced. Una vez aceptada una opción:

- **A**: invariante INV-061 que verifique que vistas alias `rrhh.staff`, `auth.users`, `cam_programs_pew` y columnas placeholder NO existen
- **B**: invariante INV-061 que verifique consistencia dual-canonical (ej. trigger que mantiene `total_debe = SUM(linea_asiento.debe)` cuando `linea_asiento` se cree)
- **C+**: invariante INV-061 que falle 7 días antes de la fecha de cierre, INV-062 que falle al pasar la fecha sin haber aplicado V383

## Más información

- **Sesión origen**: `session_2026_05_15_paverbd_v378_v380_pausa.md` (memoria Opus)
- **Informe ejecutivo completo**: `F:\PaverBD\memory\OPUS_INFORME_V378_V380_GOBIERNO_2026_05_15.md`
- **Migraciones afectadas**: `F:\PaverBD\production\database\migrations\V378_compat_views_alias_for_legacy_backend.sql`, `V380_compat_view_cam_programs_pew.sql`
- **V379 (nunca aplicada)**: planeada pero abandonada — comentario en V378 línea 18-23
- **Cláusula corpus aplicable**: `Caja08_GMAO_Biblia.md` sección 7 (Deudas Técnicas Documentadas)
- **Cláusula que NO aplica** (autocorrección 3er round): `Corpus_IA/05_Conciencia_Ecosistema.txt:95` — pertenece al Manifiesto Paver Mind sobre datos TISAX/LOPD, no a migraciones de schema
- **Concilio formal 47**: `SIGNOFF_FORMAL_47_EXPERTOS_BD_PERFECTA_2026_05_08.md` (E1=10 + E2=12 + E3=8 + E4-7=17 = 47)

## Próximos pasos

1. Director vota A / B / C+ en próxima sesión
2. Esta sección "Decisión" se completa con la opción elegida + fecha decisión + Status pasa a `accepted`
3. Si se elige C+: crear ADR-002 (política de hotfix/parche), ADR-003 (política vistas/compat layers)
