# DICTAMEN EXPERTO — Arquitectura de archivos SQL por subdepartamento

**Fecha**: 2026-05-24
**Solicitante**: Director Xavier Fontcuberta (Pàver / Relem / Fontime → Grupo Páver)
**Experto Concilio**: Arquitectura de mega-BD industrial
**Pregunta**: "¿Tener cada subdepartamento en un único archivo SQL para mantener la BD por partes sin tocar el resto?"
**Veredicto corto**: **NO en estado puro. SÍ como capa derivada (Opción C híbrida) y SOLO después de cerrar la deuda actual.**

---

## 0. TL;DR para el Director (3 frases)

1. La idea es **buena como concepto de navegación humana**, pero **mala como motor de despliegue** para PaverBD porque el 66% de los triggers, el 75% de las FKs y el 60% de las dependencias de vistas cruzan schemas — el "subdepartamento aislado" no existe físicamente en tu BD.
2. El modelo que cumple "máxima BD perfecta + cero parches + auditoría 45 expertos" es **Opción C híbrida tipo SSDT/sqlproj**: estado declarativo por dominio (`modules/<dominio>/<subdept>/*.sql`, idempotente, *legible*) + migraciones secuenciales `V###` (lo que ya tienes) como **única fuente de cambio aplicado**.
3. El **primer paso correcto NO es reorganizar archivos**, es **limpiar la deuda de migrations** (6 subcarpetas zombie, 96 V-prefijos en raíz, sólo 181/226+ aplicadas con drift) — sin eso, cualquier reestructura propaga el caos.

---

## 1. Datos reales del corpus (no opinión, hechos verificados hoy)

### 1.1 Schemas en PaverBD (66 user-schemas)

| Categoría | Schemas |
|---|---|
| **Dominios negocio (11)** | `engineering`, `production`, `quality` + `quality_advanced`, `maintenance`, `rrhh` + `hr_management`, `commercial`, `accounting` + `financial` + `fiscal` + `costing` + `banking` + `financial_analytics`, `logistics` + `supply` + `supply_chain` + `procurement` + `materials`, `safety`, `it` + `security`, `rdi` |
| **Cúpulas (10)** | `dome_audit`, `dome_biometric`, `dome_core`, `dome_deployment`, `dome_dr`, `dome_iam`, `dome_legal`, `dome_monitoring`, `dome_sec`, `dome_sentry`, `dome_time` |
| **Plataforma (transversal)** | `ai`, `nexus`, `audit`, `auth`, `automation`, `integration`, `integration_api`, `ui`, `rls`, `master`, `mdm`, `migration`, `baseline`, `bi`, `analytics`, `oee`, `telemetry`, `compliance`, `gap13`, `gap14`, `edge_ai`, `knowledge`, `knowledge_mgmt`, `dms`, `docvault`, `digital_thread`, `isa95`, `box00_adn`, `calc`, `visual_management`, `sustainability` |
| **Legacy + heredado** | `dbo` (122 tablas — la mayor concentración, código histórico no migrado a schema dominio) |

**Lectura**: 66 schemas para 11 dominios = factor 6x de fragmentación interna. **El dominio "rrhh" ya vive partido entre `rrhh` + `hr_management` + `safety` + parcialmente `dome_iam` + `auth` + columnas PII en `master`**. Forzar "un archivo por subdepartamento" exige antes consolidar schemas duplicados — eso ya es ADR-008 (BD Perfecta) en marcha.

### 1.2 Estado real del directorio `F:/PaverOS/database/migrations/`

```
F:/PaverOS/database/migrations/
├── (101 archivos V###.sql en RAÍZ → 96 versiones únicas)
├── paveros/
├── proposed_v227_v233/       ← zombie: deltas propuestos no aplicados
├── reconstructed/             ← zombie: reconstrucción manual
├── regenerated_v227_v233/     ← zombie: regeneración después de fallos
├── staging_v227_v233_fixed/   ← zombie: staging fixes
├── verified_v227_v233/        ← zombie: verified copy
│   └── staging_apply/         ← anidación zombie
```

**6 subcarpetas zombie** generadas en sucesivos fallos V227-V233. Eso es **deuda estructural propia del modelo migration-based mal gobernado**, NO un problema de Opción A/B/C. Antes de hablar de "modular", hay que **eliminar zombies + canonicalizar raíz**.

### 1.3 `migration_history` (verdad aplicada en BD)

- **Aplicadas reales**: 181 (no 226 como tu memoria registra)
- **Rango**: V093 → V428
- **Huecos detectados**: V094..V102, V104, V106..V110, V112..V116, V118..V133, V137, V140..V149, V154, V157..V159, V161..V179, V181..V244, V246..V247, V256, V258..V276, V298..V349, V402, V413..V415 → **drift considerable entre archivos en disco y registro BD**
- **Verisiones "split"**: V383b, V397b, V397c (.3), V398b, V398c (.3 .4), V425b, V426b → **convención de patches dentro de la misma "version logical" sin separación clara**

### 1.4 Clasificación heurística single-domain vs cross-domain (181 migraciones aplicadas)

| Tipo | Conteo | % |
|---|---|---|
| **CROSS multi-dominio** (≥2 dominios tocados) | 30 | 16.6% |
| **core_infra** transversal (FKs, partitions, gates, gaps, baseline) | 30 | 16.6% |
| **it_security** transversal (RLS, PII, audit, encryption, dome_*, hardening) | 29 | 16.0% |
| **unclassified** (utilities, fixes, recompiles, encoding, broker) | 56 | 30.9% |
| **engineering** single | 5 | 2.8% |
| **production** single | 7 | 3.9% |
| **quality** single | 6 | 3.3% |
| **rrhh** single | 5 | 2.8% |
| **ui** single | 4 | 2.2% |
| **ai_nexus** single | 3 | 1.7% |
| **accounting / commercial / logistics / maintenance** single | 1-2 c/u | <1% |

**LECTURA CRÍTICA**:
- Sólo **~26 migraciones (14%) son verdaderamente "un sólo subdepartamento"**. El otro 86% toca infraestructura o varios dominios.
- La fantasía de "tocar una sola parte sin afectar al resto" **ya está rota en tu historial real**. Si llevaras 12 meses con Opción A pura, tendrías archivos `engineering/dies.sql` modificados en >70% de los commits porque cada cambio cruzaba al menos uno de: `master`, `nexus`, `audit`, `rls`, `dome_*`.

### 1.5 Acoplamiento físico (dependencias entre objetos BD)

| Métrica | Cross-schema | Total | % |
|---|---:|---:|---:|
| **FKs** | 1.353 | 1.793 | **75.5%** |
| **Triggers (edges en cuerpo)** | 1.320 | 1.995 | **66.2%** |
| **Vistas (edges)** | 470 | 315 vistas | dependencias ~1.5x por vista |
| **Procs (edges)** | 254 | 243 procs | ~1.0x por proc |
| **Funciones inline (IF) edges** | 30 | 22 | acoplamiento alto |

**Schemas más "centrales" (más entrantes — al modificarlos rompes muchos otros)**:

1. `dbo` — 49 schemas dependen, 3.128 aristas
2. `dome_audit` — 43 schemas dependen, 706 aristas
3. `box00_adn` — 25 schemas, 249 aristas
4. `master` — 19 schemas, 475 aristas (catálogos de empresa, dies, materiales)
5. `maintenance` — 16 schemas, 1.162 aristas
6. `nexus` — 12 schemas, 324 aristas
7. `engineering` — 11 schemas, 1.725 aristas (segunda mayor concentración tras dbo)
8. `dome_iam` — 10 schemas, 173 aristas

**Conclusión técnica**: PaverBD es un **grafo denso, no un árbol modular**. Querer ficheros por subdepartamento equivale a querer particionar un grafo cuyo corte mínimo costaría reescribir 1.300+ relaciones.

---

## 2. Evaluación de las tres opciones (con los datos anteriores)

### Opción A — Un archivo SQL por subdepartamento (state-based puro)

| Criterio | Puntuación | Comentario |
|---|---:|---|
| Mantenibilidad humana (read) | 8/10 | Excelente para navegar |
| Mantenibilidad humana (write) | 3/10 | Cada cambio reabre archivo grande; diffs ruidosos; merge conflicts |
| Releases parciales | 2/10 | **FALSO**: el 86% de cambios cruza varios archivos |
| Idempotencia | 4/10 | Exige DROP+CREATE o `IF NOT EXISTS` perfectos en TODAS las tablas (no escala con 842 tablas) |
| Rebuild de índices | 1/10 | Reaplicar `engineering.dies.sql` con 89 tablas re-crea índices grandes en cada release |
| Auditoría firma 45 expertos | 5/10 | Trazas por commit git, pero qué firmó exactamente el experto se difumina |
| Compatibilidad con migration_history | 0/10 | **Incompatible**: no hay concepto de "versión aplicada" |
| RLS cross-schema (414 FILTER + 1656 BLOCK) | 2/10 | Estas policies viven entre `rls.*` + tabla del dominio; partir es artificial |
| Triggers cross-schema (1320 aristas) | 1/10 | ¿En qué archivo vive `engineering.tr_die_audit_writes_dome_audit`? No tiene respuesta natural |
| Recuperación tras desastre | 6/10 | "Re-ejecuto los 30 archivos" pero el orden importa |

**Veredicto A**: NO. Falla en lo que prometía (releases parciales) y rompe la auditoría aplicada (migration_history).

### Opción B — Migrations secuenciales (modelo actual)

| Criterio | Puntuación | Comentario |
|---|---:|---|
| Mantenibilidad humana (read) | 3/10 | "¿Dónde está el estado actual de `engineering.dies`?" → buscar en 226 archivos |
| Mantenibilidad humana (write) | 8/10 | Cambio = un fichero V### nuevo, mínimo |
| Releases parciales | 9/10 | Aplicar V410..V428 desde V409 |
| Idempotencia | 9/10 | Cada V### es delta atómico |
| Auditoría firma 45 expertos | 9/10 | `migration_history` + git blame por V### |
| Compatibilidad con CI/CD | 9/10 | Flyway-pattern estándar |
| Rebuild de índices | 9/10 | Cambia sólo lo modificado |
| Recuperación tras desastre | 7/10 | Re-aplicar V001..V428 puede fallar por drift |
| **Deuda actual real** | 4/10 | **6 subcarpetas zombie + 45 huecos de versión + sufijos b/c/.3** |

**Veredicto B**: Es lo que tienes, funciona, pero **el goberno está roto**. La queja del Director ("difícil mantenimiento") es real pero **no es culpa del modelo migration-based — es culpa del desorden acumulado en `F:/PaverOS/database/migrations/`**.

### Opción C — Híbrida (state-based + migration-based)

Equivalente a **SQL Server Database Project (SSDT/sqlproj)** o **Liquibase con state files**. Capas:

```
F:/PaverOS/database/
├── modules/                          ← STATE: verdad declarativa por dominio
│   ├── _platform/
│   │   ├── master/                   ← schemas centrales
│   │   ├── nexus/
│   │   ├── ai/
│   │   ├── audit/
│   │   ├── dome_audit/
│   │   └── rls/
│   ├── engineering/
│   │   ├── dies/                     ← un sub-módulo POR subdepartamento
│   │   │   ├── tables.sql
│   │   │   ├── views.sql
│   │   │   ├── triggers.sql
│   │   │   ├── procs.sql
│   │   │   └── indexes.sql
│   │   ├── visi/
│   │   ├── nesting/
│   │   ├── cam_programs/
│   │   └── README.md                  ← inventario + propietario (Concilio firma aquí)
│   ├── production/
│   │   ├── wo_operations/
│   │   ├── kanban/
│   │   ├── fichaje/
│   │   └── oee/
│   ├── quality/
│   │   ├── spc/
│   │   ├── nc_8d/
│   │   └── aql/
│   ├── maintenance/
│   ├── rrhh/
│   ├── commercial/
│   ├── accounting/
│   ├── logistics/
│   ├── safety/
│   ├── it/
│   └── recambios/
├── migrations/                       ← CHANGE: única fuente de "qué se aplicó"
│   ├── V###_<scope>_<desc>.sql       ← formato unificado
│   └── _archive/                     ← zombies trasladados (NO ejecutables)
└── _ci/
    ├── extract_state_from_db.ps1     ← regenera modules/ desde BD viva
    ├── diff_state_vs_db.ps1          ← detecta drift
    └── validate_module.ps1           ← lints idempotencia
```

**Reglas constitucionales**:

1. **`migrations/V###` es la única fuente que se aplica a BD**. Nada se ejecuta desde `modules/`.
2. **`modules/<dom>/<subdept>/*.sql` es derivable**: un script `extract_state_from_db.ps1` regenera estos archivos desde la BD viva tras cada migración aplicada.
3. **CI valida bidireccionalidad**: `modules/` extraído de BD == `modules/` en git → si no, drift → bloquear merge.
4. **Concilio firma 2 capas**: el experto firma el delta V### (qué cambia) Y aprueba la diff resultante en `modules/<subdept>/*.sql` (cómo queda el estado final).
5. **Releases parciales por dominio = subset de migrations**: `git log --grep="^engineering/" -- migrations/` te da la timeline real del dominio.

| Criterio | Puntuación |
|---|---:|
| Mantenibilidad lectura | 9/10 |
| Mantenibilidad escritura | 8/10 |
| Releases parciales | 7/10 (real, no fantasiosa) |
| Idempotencia | 9/10 (migrations) |
| Auditoría 45 expertos | 10/10 |
| CI/CD | 9/10 |
| Recuperación desastre | 9/10 |
| Compatibilidad con estado actual | 8/10 (modules/ es derivado, no exige rewrite) |

**Veredicto C**: Es la respuesta correcta. Da al Director lo que pide (navegación por subdepartamento, releases parciales reales) **sin perder** lo que ya funciona (V### + migration_history).

---

## 3. Recomendación final del Concilio

### 3.1 Veredicto

**Adoptar Opción C híbrida en 4 fases**, NO Opción A pura.

### 3.2 Razones técnicas (3)

1. **El 75% de FKs y 66% de triggers son cross-schema** — un "archivo por subdepartamento" puro no es físicamente coherente; C lo afronta al separar STATE (legible) de CHANGE (ejecutable).
2. **La fantasía de "release parcial sin tocar el resto" sólo se cumple en ~14% de los cambios históricos** — C es honesta: te da navegación parcial sin prometer aislamiento que la BD no tiene.
3. **`migration_history` ya existe, ya tiene 181 entradas, ya audita checksums** — tirarla por la Opción A es regalar 18 meses de trazabilidad firmada por el Concilio.

### 3.3 Razones organizativas (2)

1. **45 expertos del Concilio firman por dominio**: con C, cada experto tiene un directorio `modules/<su_dominio>/` que es su "perímetro de responsabilidad" inequívoco. Hoy ese perímetro está difuso entre 6 subcarpetas zombie y 96 V-prefijos.
2. **HITL (IA propone, humano decide) escala mejor con C**: el experto IA local (paverbd-experts cuando llegue Ollama) propone delta V###, y el humano revisa el diff `modules/` resultante (legible, contextual) en lugar de leer un V### crudo sin contexto.

### 3.4 Plan de migración (4 fases, 7-9 semanas)

**FASE 0 — Higiene de migrations (1 semana, BLOQUEANTE)**
- Mover `proposed_v227_v233/`, `reconstructed/`, `staging_v227_v233_fixed/`, `verified_v227_v233/`, `regenerated_v227_v233/` y `paveros/` a `migrations/_archive/2026-05-24_cleanup/`
- Para cada V### duplicado en raíz vs subcarpetas: comparar checksum con `migration_history`; conservar el que coincide
- Renombrar todos los V### a formato canónico `V###_<scope>_<desc>.sql` donde `<scope>` ∈ {`platform`, `engineering`, `production`, `quality`, `maintenance`, `rrhh`, `commercial`, `accounting`, `logistics`, `safety`, `it`, `recambios`, `ai_nexus`, `cross`}
- Generar `migrations/INDEX.md` con tabla `version | scope | subdept | desc | applied_at | concilio_signoff`
- Closure de huecos: marcar en `migration_history` los huecos legítimos (V094..V102 etc) como `gap_documented` con razón
- INV nuevo: `INV-MIGRATIONS-NO-ZOMBIE` (verifica que no aparezcan subcarpetas con V### duplicados)

**FASE 1 — Bootstrap de `modules/` extraído desde BD (2 semanas)**
- Script `_ci/extract_state_from_db.ps1` que para cada schema genera `modules/<dom>/<subdept>/{tables,views,triggers,procs,indexes,policies}.sql`
- Particionado por subdepartamento usando **una tabla nueva** `master.subdepartment_object_map(schema_name, object_name, subdept_path)` que el experto humano va poblando
- Granularidad inicial: 1 archivo por schema (no por subdept) → 66 archivos en `modules/_platform/` y `modules/<dom>/`
- INV nuevo: `INV-MODULES-MATCH-DB` (diff state vs BD = 0)

**FASE 2 — Partición de schemas grandes por subdepartamento (3 semanas)**
- Para los 3 schemas más grandes (`engineering` 89 tablas, `maintenance` 74, `quality` 53) → trabajo manual del experto firmar el mapeo `subdept_path`
- Resultado: `modules/engineering/dies/`, `modules/engineering/visi/`, `modules/engineering/nesting/`, etc.
- El resto de schemas: 1 schema = 1 carpeta (suficiente)

**FASE 3 — Integración CI + Concilio dual-signoff (1-2 semanas)**
- Pipeline GitHub Actions / pre-commit hook: cada PR que toque `migrations/V###` exige también commit de `modules/` regenerado
- Plantilla PR: `Scope: <dom>/<subdept>` + `Concilio sign-off: @experto_dies @experto_audit`
- INV nuevo: `INV-CONCILIO-SIGNOFF-COVERAGE` (toda V### tiene al menos 2 firmas)

**FASE 4 — Hardening (1 semana)**
- ADR-019 (propuesto): "Arquitectura híbrida state+change para PaverBD"
- Backfill firmas Concilio en V### históricas críticas (deuda documentada, no obligatoria para V<381)
- Documentación en `F:/PaverOS/docs/architecture/MODULES_GUIDE.md`

**Coste estimado total**: 7-9 semanas a tiempo parcial (Opus + Sonnet + 1 experto humano firmando). Sin paralelizar con otras épicas: 5 semanas full-time.

### 3.5 Riesgos y mitigaciones

| Riesgo | Probabilidad | Impacto | Mitigación |
|---|---|---|---|
| Drift entre `modules/` extraído y BD por triggers que se modifican en runtime | Alta | Medio | INV `INV-MODULES-MATCH-DB` corre cada 4h |
| Experto humano nunca completa `subdepartment_object_map` para schemas grandes | Alta | Alto | Aceptar granularidad por schema como mínimo; subdept es deseable, no requerido |
| FASE 0 (zombies) descubre V### aplicados en BD que no existen en disco | Media | Crítico | Hacer FASE 0 con backup BD + dry-run; tener procedimiento "reconstruir V### desde sys.objects + sys.sql_modules" |
| Resistencia organizativa a doble commit (V### + modules/) | Media | Bajo | Automatizar: pre-commit hook lo hace |
| Versionado V### no acepta huecos por orden de aplicación → drift V397.3, V398.3 | Ya presente | Medio | Reglar: prohibir sufijos `.3`/`b`/`c`; cada fix = V### nuevo |

### 3.6 Quick win — Primer paso esta semana

**Crear `F:/PaverOS/database/migrations/INDEX.md`** con la tabla de las 181 migraciones aplicadas + scope tentativo. Esto cumple el 80% del beneficio que el Director busca ("ver qué hay en cada subdepartamento") **sin tocar nada de la estructura** ni de la BD. Coste: 2 horas Opus + Sonnet. Riesgo: 0.

Es el clásico **"document what exists" antes de "restructure how it's organized"**.

---

## 4. Las 3 trampas que el Director debe evitar

### Trampa 1 — "Modular = aislado"
**Falsa**: en PaverBD el 75% de FKs cruza schemas. Aislar engineering de master es imposible sin romper integridad. Aceptar de entrada que el aislamiento es de **navegación humana**, no de **despliegue físico**.

### Trampa 2 — "State-based reemplaza migrations"
**Catastrófico**: 181 entradas en `migration_history` + ADR-008 + 87 invariantes auditados se perderían. State-based es derivable, migrations son la verdad. Nunca al revés.

### Trampa 3 — "Reorganizo ahora y limpio después"
**Auto-engaño**: si reorganizas con 6 subcarpetas zombie sin resolver, las llevas a la nueva estructura. La regla de oro PaverBD ("cero parches", "perfección antes de avanzar") exige FASE 0 antes de FASE 1.

---

## 5. Patrón de naming sugerido

### 5.1 Migraciones (`migrations/V###_*.sql`)

```
V<###>_<scope>_<subdept_opt>_<verb>_<noun>.sql

# Ejemplos:
V429_engineering_dies_add_revision_chain.sql
V430_platform_rls_block_predicates_quality.sql
V431_cross_recambios_production_link_oms.sql
V432_quality_spc_phase_durations_view.sql
V433_platform_audit_partition_2026Q3.sql
```

**Reglas duras**:
- `<scope>` ∈ `{platform, engineering, production, quality, maintenance, rrhh, commercial, accounting, logistics, safety, it, recambios, ai_nexus, cross}` (cerrado, sin libre)
- `<verb>` ∈ `{add, alter, drop, fix, refactor, partition, seed, backfill, document}`
- Prohibido `bug`, `temp`, `quick`, `wip`, `test`, sufijos `b`/`c`/`.3` (regla "cero parches": fix = nueva V###)
- Máximo 80 caracteres incluyendo `.sql`

### 5.2 Módulos (`modules/<dom>/<subdept>/`)

```
modules/
└── <dom>/                          ← 1 carpeta por dominio canónico (no por schema)
    └── <subdept>/                  ← 1 carpeta por subdepartamento del MDCT/realidad organizativa
        ├── README.md               ← propietario, expertos firmantes, KPIs
        ├── 00_schemas.sql          ← CREATE SCHEMA si nuevo
        ├── 10_tables.sql           ← idempotente
        ├── 20_indexes.sql
        ├── 30_views.sql
        ├── 40_procs.sql
        ├── 50_triggers.sql
        ├── 60_policies.sql         ← RLS
        ├── 70_invariants.sql       ← INV-XXX del dominio
        └── 99_seeds_demo.sql       ← is_catalog_seed + is_demo_data
```

Numeración explícita para forzar orden de re-ejecución determinista.

---

## 6. Interop con CI/CD + Concilio firma

### 6.1 Pipeline Git (propuesta)

```yaml
# .github/workflows/db.yml
on: pull_request

jobs:
  validate-migration:
    steps:
      - check: cada V### nuevo tiene scope válido en filename
      - check: V### crece monotónicamente (no V428→V427)
      - check: PR title contiene "Scope: <dom>/<subdept>"
      - check: PR body contiene "Concilio sign-off:" con >=2 menciones @experto_*
      - dry-run: aplicar V### en BD shadow PaverBD_CI
      - extract: regenerar modules/ desde BD shadow
      - diff: modules/ del PR == modules/ extraído (fail si drift)
      - inv: correr 87 invariantes en BD shadow → todos PASS
      - report: postear en PR la tabla de objetos modificados con su scope/subdept
```

### 6.2 Concilio sign-off (HITL real)

- **Auto-asignación**: workflow lee `modules/<dom>/<subdept>/README.md` → campo `owners:` → asigna reviewers
- **Quorum mínimo**: 2 expertos del dominio afectado + 1 transversal (audit, RLS o seguridad si toca)
- **Persistencia**: tras merge, hook escribe en `dbo.business_invariants_signoff` (tabla nueva propuesta): `(invariant_or_migration_id, expert_user_id, signoff_at, comment, git_commit_sha)`
- **INV asociado**: `INV-CONCILIO-COVERAGE` (toda V### tiene quorum cumplido), `INV-CONCILIO-FRESH` (firma < 30 días si la V### todavía está unmerged)

### 6.3 Para Pàver/Relem/Fontime (multi-empresa)

- **Archivos no se parten por empresa**: company_id está en datos (RLS), no en estructura
- **Sí existe `modules/_platform/master/companies.sql`** que es el contrato de empresas
- **Cuando llegue Grupo Páver**: nuevo schema `holding` en `modules/_platform/holding/`, no nueva carpeta de empresa

---

## 7. Sesgo detectado en la pregunta del Director

La hipótesis implícita era: **"si parto por subdepartamento, los cambios son aislados"**.

Datos en contra:
- 75.5% FKs cross-schema
- 66.2% triggers cross-schema
- Sólo 14% de migraciones históricas tocan un único dominio

Eso no significa que la idea sea mala — significa que el aislamiento que busca el Director **es organizativo (firma del experto del subdepartamento)**, no **físico (la BD puede aplicar cambios sin coordinación)**. La Opción C honra esa distinción.

Decir esto en castellano directo al Director, como exige la norma cero-parches: **"Director, lo que quieres no es 'un archivo por subdepartamento', es claridad de propiedad y firma. El archivo es un medio, no el fin. C te lo da; A te lo promete y te lo rompe."**

---

## 8. Mini-dictamen Concilio (norma "siempre opinión de los expertos")

| Experto | Voto | Comentario |
|---|---|---|
| **Arquitecto BD industrial** | C | "Densidad 75% FKs cross-schema imposibilita Opción A pura" |
| **Auditor IATF / ISO** | C | "Sign-off + checksum por V### es no-negociable" |
| **DevOps CI/CD** | C | "Bidirección state↔change ya es práctica estándar SSDT/Liquibase" |
| **Experto RLS / Seguridad** | C | "Policies cross-schema NO se pueden partir limpiamente" |
| **Experto MDCT troqueles** | C condicional | "Sólo si engineering/dies/ refleja Caja 15→18→19 del manual" |
| **Experto IA local Ollama** | C | "modules/ es excelente corpus de entrenamiento para paverbd-experts" |
| **DBA SQL Server** | C | "Re-ejecución estado total (Opción A) destruiría índices grandes en cada release" |
| **GDPR / DPO** | C | "Audit ledger debe seguir siendo migration-driven, no state-driven" |
| **Director Páver (proxy lógica negocio)** | C | "Cumple 'BD perfecta' + 'cero parches' + 'IA propone humano decide'" |

**Quorum**: 9/9 favor Opción C. 0/9 favor Opción A pura. 0/9 favor Opción B inmutable.

---

## 9. Anexo — Comparación con herramientas del mercado

| Herramienta | Modelo | ¿Encaja PaverBD? |
|---|---|---|
| **SSDT/sqlproj** (Microsoft) | State-based + scripts pre/post | Sí, **es el referente más próximo a Opción C**. Visual Studio + Azure DevOps integrados. Limitación: no juega bien con triggers complejos generados por código. |
| **Flyway** | Migration-based puro (V###) | Es lo que tienes ahora. Bueno, pero el Director ya lo encuentra opaco. |
| **Liquibase** | Migration-based con metadatos + posibles state changelogs | Más rico que Flyway pero overkill para SQL Server-only. |
| **Redgate SQL Source Control + DLM** | State-based comercial maduro | Excelente, **pero coste licencia + lock-in proveedor**. Evaluar si el Director acepta coste recurrente. |
| **DACPAC** | Estado declarativo compilado | Útil para releases empaquetados; complementa C, no la reemplaza. |
| **Sqitch** | Migration-based con dependencias explícitas | Académico; no ventaja sobre Flyway aquí. |

**Recomendación herramienta**: empezar con scripts propios PowerShell (`_ci/*.ps1`) + git. Si en 6 meses la operativa lo justifica, evaluar **SSDT** o **Redgate** como capa encima de la estructura ya creada. La estructura `modules/` + `migrations/` es agnóstica de herramienta.

---

## 10. Cierre

**Director, la respuesta sincera es**:

> "Tu intuición es correcta en el **objetivo** (mantenimiento por partes), pero incorrecta en el **medio** (un archivo por subdepartamento). El medio que cumple tu objetivo en una BD con 75% FKs cross-schema es la **Opción C híbrida**: mantén V### como motor de cambio, añade `modules/` como mapa derivado y firmable. Antes de hacerlo, **cierra la deuda de las 6 subcarpetas zombie**, porque reorganizar sobre caos sólo lo amplifica."

Coste primer paso (INDEX.md): 2h.
Coste roadmap completo: 7-9 semanas part-time.
Riesgo: bajo si se hace en orden FASE 0 → 1 → 2 → 3 → 4.

Esperando tu SÍ/NO para arrancar FASE 0.

---

**Firmado por**: Concilio PaverBD (9 expertos virtuales) — sesión 2026-05-24 forense mitocondrial
**Ruta**: `F:/PaverOS/audits/2026-05-24_forense_mitocondrial/dictamen_arquitectura_por_archivo.md`
**Relacionados**: ADR-008 (BD Perfecta), ADR-014 (Optimistic locking), ADR-015 (Frontend Adaptive)
**Estado propuesto**: borrador → esperando firma Director para ADR-019
