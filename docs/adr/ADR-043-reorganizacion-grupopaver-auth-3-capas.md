# ADR-043 — Reorganización monorepo en `F:\PaverOS\GrupoPaver\` + auth 3 capas + cajas departamentales como nodos enjambre

- **Status:** `accepted` (Director Xavier Fontcuberta ratificó 2026-06-02 con condición non-negociable: comunicación entre LLMs en mesh enjambre — ver §"Principio non-negociable LLM mesh" abajo). Apply runbook pendiente ventana mantenimiento.
- **Sponsors:** Director Xavier Fontcuberta (2026-06-02 directiva permanente) · Opus consolidación + mini-Concilio expertos Q8
- **Date:** 2026-06-02
- **Supersedes:** parcial sobre [[paveros-arquitectura-enjambre-objetivo]] (vista organizativa) — la arquitectura runtime mesh sigue intacta
- **Superseded by:** N/A
- **Bibliografía:** ADR-005 RLS doble marca · ADR-025 enjambre Hub-Cajas air-gapped · ADR-029 matriz réplica · ADR-030 Hub Sync Service · ADR-031 TDE cert distro · ADR-033 OWASP · ADR-036 mesh federated learning bidireccional · ADR-042 mesh degraded mode + offline outbox (sesión 2026-06-02)

---

## Contexto

Director Xavier Fontcuberta dictó 2026-06-02 (cita literal consolidada de 3 mensajes consecutivos):

> "La ubicación de todo PaverOs tiene que estar dentro de la carpeta GrupoPaver, la base de datos tiene que estar en la carpeta principal que es GrupoPaver, junto con 32b y todo lo que conlleva. dentro de esta carpeta tiene que existir las tres empresas, y dentro de las tres empresas sus departamentos, estos departamentos tienen sus propias llm con su fuente de conocimiento, todos los llm y fuentes de conocimientos son clonicos, lo que aprende una llm lo aprende el resto el milisegundos, si hay una desconexion los departamentos o empresas pueden continuar trabajando de forma autonoma, cuando se recupera la conexión se actuliza la información, lo mismo hacia la 32b, cuando registre un usuario se vinculara a un departamento y entrara a PaverOs a traves del departamento para llevar a la PaverOs tiene que pasar por el departamento, la empresa y el Grupo, con todas las seguridades de cada caja"

Plus clarificaciones Q1–Q9:
- Q1 raíz: `F:\PaverOS\GrupoPaver\` (PaverOS mantiene mayúsculas; GrupoPaver con "o" intermedia).
- Q2 BD: `.mdf/.ldf` se mueven físicamente a `F:\PaverOS\GrupoPaver\PaverBD\`.
- Q3 32b: vive solo en `F:\PaverOS\GrupoPaver\llm-32b\`; su **fuente de conocimiento** se comparte (federa) con las LLM departamentales — los pesos del 32b NO se clonan a las cajas.
- Q4 "milisegundos" = forma de hablar → mantenemos SLA <60 s ADR-036 + objetivo <1 s LAN.
- Q5 auth: 3 capas en cascada Departamento → Empresa → Grupo.
- Q6 enjambre: NO se pierde — se materializa con cajas departamentales reales.
- Q7 estructura: filesystem en árbol (un solo árbol jerárquico) + conexión runtime entre LLMs en mesh peer-to-peer.
- Q8 nombre carpeta backend/frontend/workers: **`core/`** (4-2 mini-Concilio: Roles 23/38/11/1 vs Roles 14/5).
- Q9 path raíz: NO renombrar `PaverOS` → `PaverOs`. Mantener `F:\PaverOS\` con `GrupoPaver\` subcarpeta.

---

## Decisión

### Principio non-negociable LLM mesh (Director 2026-06-02 ratificación)

> **La comunicación entre todas las LLM del Grupo es OBLIGATORIAMENTE en enjambre (mesh peer-to-peer + federación bidireccional con el Hub 32b). NUNCA jerárquica unidireccional, NUNCA estrella centralizada, NUNCA cliente-servidor.**

Este principio está por encima del resto de decisiones de este ADR. Si alguna decisión futura entra en conflicto, **el mesh enjambre gana**. Materialización:

- **Mesh peer-to-peer obligatorio** entre todas las cajas departamentales (`<Empresa>/<Departamento>/llm/` ↔ `<Empresa>/<Departamento>/llm/` cross-empresa). Cualquier caja puede iniciar conversación con cualquier otra; no hay nodo coordinador único.
- **Federación bidireccional Hub ↔ cajas** obligatoria: la 32b en `GrupoPaver/llm-32b/` se alimenta del conocimiento agregado de TODAS las cajas (Flower/FedProx upload) Y TODAS las cajas se alimentan del conocimiento agregado de la 32b (broadcast). Cero asimetría.
- **Si Hub cae** (degraded mode ADR-042 PATRÓN-6): las cajas siguen comunicando entre sí en mesh peer-to-peer y aprendiendo entre ellas. La 32b se incorpora al volver el enlace. NUNCA bloqueo operativo por Hub offline.
- **Cross-empresa permitido**: `Paver/Calidad/llm/` ↔ `Relem/Calidad/llm/` ↔ `Fontime/Calidad/llm/` comparten aprendizaje del dominio Calidad (con respeto GDPR — solo weights/gradients, nunca datos crudos).
- **Cross-departamental permitido**: `Paver/Calidad/llm/` ↔ `Paver/Mantenimiento/llm/` cuando el dominio se solape (ej: SPC defectos + análisis fallas).
- **WireGuard VPN mesh** + cosign verify cada paquete + IoC propagación <30 s (ADR-036 §D ciberseguridad mesh).

### Estructura canónica filesystem

Se establece la siguiente estructura canónica del monorepo PaverOS bajo `F:\PaverOS\GrupoPaver\`. Las 41 cajas constitucionales del enjambre se materializan ahora como nodos reales (Empresa/Departamento[/SubDepartamento]). La dualidad anterior `enjambre/<empresa>/caja-NN-<dominio>/` paralela al árbol organizativo se **elimina**: el árbol nuevo es la única fuente de verdad.

### Estructura canónica filesystem

```
F:\PaverOS\GrupoPaver\
├── PaverBD\                         ← BD SQL Server (.mdf/.ldf) raíz Grupo
│   ├── data\                        ← archivos físicos
│   └── logs\                        ← transaction log
├── llm-32b\                         ← LLM principal del Grupo (única instancia)
│   ├── paverbd-unified-32b\         ← pesos cosign-firmados
│   ├── conocimiento-hub\            ← caja de conocimiento Hub (federa ↔ todas las cajas dept)
│   ├── federation\                  ← Flower/FedProx aggregator + rounds + checkpoints
│   └── ollama-runtime\              ← runtime Ollama compartido (60 GB modelos descargados)
├── core\                            ← backend + frontend + workers + migrations + tests
│   ├── backend\                     ← FastAPI + workers Python
│   ├── frontend\                    ← Vite + React + shadcn
│   ├── database\
│   │   └── migrations\              ← V001..V661+ scripts SQL
│   ├── tests\
│   └── infrastructure\              ← boot.ps1, NSSM service_install.bat, nginx confs
├── docs\                            ← ADRs + Biblias V27 + Constitución + glossary.md
├── audits\                          ← informes Concilio + verificaciones INV
├── security\                        ← .secrets/ (Director-only ACL [[feedback-secrets-solo-director]])
├── obsoleto\                        ← histórico ([[feedback-nunca-borrar-mover-a-obsoleto]])
├── _seguridad-grupo\                ← capa auth nivel Grupo (3ª puerta cascade)
├── Paver\                           ← EMPRESA 1 = nodo enjambre nivel empresa
│   ├── _seguridad-empresa\          ← capa auth nivel Empresa (2ª puerta cascade)
│   ├── Administracion\              ← DEPARTAMENTO = nodo enjambre (caja departamental)
│   │   ├── llm\                     ← stack LLM clónico (idéntico a todos los dept)
│   │   │   ├── paverbd-experts\     ← TIER 0 base
│   │   │   ├── paverbd-vision\
│   │   │   ├── paverbd-security\
│   │   │   ├── translator\
│   │   │   ├── embeddings\
│   │   │   └── <TIER-1-segun-dominio>\
│   │   ├── conocimiento\            ← caja de conocimiento PROPIA del dept (federa ↔ resto + Hub)
│   │   │   ├── memoria\
│   │   │   ├── embeddings-vector-db\
│   │   │   ├── lecciones-aprendidas\
│   │   │   └── sync-state.yaml
│   │   ├── usuarios\                ← vinculación staff_id ↔ dept (auth nivel 1)
│   │   ├── seguridad\               ← capa auth nivel Departamento (1ª puerta cascade)
│   │   ├── outbox\                  ← cola offline ADR-042 (cuando dept aislado del mesh)
│   │   └── mesh-config\             ← peers + claves cosign + heartbeat
│   ├── Calidad\                     ← (misma estructura interna)
│   ├── Ingenieria\
│   │   ├── (todo lo anterior) +
│   │   ├── Recambios\               ← sub-departamento (sub-caja)
│   │   ├── Mant-Troqueles\
│   │   └── Mecanizados\
│   └── Produccion\
├── Relem\                           ← EMPRESA 2 (misma estructura interna que Paver)
│   ├── _seguridad-empresa\
│   ├── Administracion\
│   ├── Calidad\
│   ├── Mantenimiento\
│   └── Produccion\
└── Fontime\                         ← EMPRESA 3 (misma estructura interna)
    ├── _seguridad-empresa\
    ├── Administracion\
    ├── Calidad\
    ├── Mantenimiento\
    └── Produccion\
```

### Plano runtime mesh (ortogonal al filesystem)

```
                ┌──────────────────────────────────────┐
                │   F:\PaverOS\GrupoPaver\llm-32b\     │
                │   paverbd-unified-32b + conoc-hub    │
                └─────────────────┬────────────────────┘
                                  │ Flower/FedProx federation
                                  │ (bidireccional, SLA <60s)
   ┌──────────────────────────────┼─────────────────────────────┐
   │                              │                             │
   ▼                              ▼                             ▼
┌──────────────┐  mesh P2P  ┌──────────────┐  mesh P2P  ┌──────────────┐
│Paver\Calidad │◄──────────►│Relem\Calidad │◄──────────►│Fontime\Calidad│
│ llm+conoc    │            │ llm+conoc    │            │ llm+conoc    │
└──────────────┘            └──────────────┘            └──────────────┘
        ▲                          ▲                          ▲
        │                          │                          │
        └─────── mesh P2P cross-departamental ─────────────────┘
```

Las **conexiones runtime** entre cajas departamentales son **mesh peer-to-peer**, no jerárquicas. El árbol filesystem refleja **ownership y auth**; el mesh refleja **aprendizaje colectivo**.

### Modelo LLM por departamento (clónico runtime + memoria propia)

- **Stack LLM idéntico** en cada departamento: `paverbd-experts` + `paverbd-vision` + `paverbd-security` + `translator` + `embeddings` + TIER 1 especializadas según dominio. Los **pesos** son clónicos (replicados desde catálogo master `llm-32b/` con cosign verify).
- **Caja de conocimiento propia** por departamento: memoria operativa, embeddings vector DB, lecciones aprendidas locales. Sincroniza tiempo real (mesh P2P + federación Hub) con el resto pero refleja la realidad del dept.
- **Continuidad offline garantizada** (PATRÓN-1 + PATRÓN-6 ADR-042): si dept aislado del Grupo, sigue operando autónomo con su LLM local y outbox local. Reconcilia al volver enlace.
- **32b solo en Hub**: la LLM principal de 32 mil millones de parámetros NO se clona a los departamentos (peso prohibitivo). Su **fuente de conocimiento** (no sus pesos) se federa bidireccionalmente vía Flower/FedProx con las cajas departamentales.

### Auth 3 capas en cascada

Flujo de un usuario para entrar a PaverOS:

```
1. UI Login (usuario tipea email/biometría)
        │
        ▼
2. Capa Departamento (_seguridad/)
        - verifica staff.id vinculado a este departamento
        - aplica FIDO2 + biometría + sign_count rollback check (INV-017)
        - emite token-dept con TTL 8h
        │
        ▼
3. Capa Empresa (_seguridad-empresa/)
        - verifica token-dept válido + departamento pertenece a esta empresa
        - aplica políticas RLS company_id (ADR-005)
        - emite token-empresa con TTL 8h
        │
        ▼
4. Capa Grupo (_seguridad-grupo/)
        - verifica token-empresa + empresa pertenece al Grupo (Paver/Relem/Fontime)
        - aplica políticas cross-empresa (acceso datos compartidos engineering)
        - emite token-grupo con TTL 8h
        │
        ▼
5. PaverOS-core (acceso completo según ROL del staff + tokens cascade válidos)
```

**Cada token llava cosign-signature de la capa que lo emite**. Token-grupo final tiene 3 firmas anidadas verificables (defense-in-depth ADR-031).

**RLS BD**: cada query a tabla con `company_id` se filtra automáticamente por el token-empresa; queries cross-empresa (vista Director, vista Compliance) exigen token-grupo + rol específico.

### Mapping cajas constitucionales (41) → estructura nueva

Las 41 cajas constitucionales se materializan así (mapping orientativo):

| Concepto constitucional | Materialización nueva |
|---|---|
| Caja 01 Supervisión | `core\backend\supervisor\` + dashboard Director |
| Caja 05 Activos/Troqueles | `Paver\Ingenieria\Mant-Troqueles\` + `Relem\Mantenimiento\` + `Fontime\Mantenimiento\` |
| Caja 06 IoT Sensores | `Paver\Produccion\iot-sensores\` + análogos |
| Caja 15 Ingeniería | `Paver\Ingenieria\` (compartida cross-empresa per [[paverbd-estructura-organizativa]]) |
| Caja 16 Motor Predictivo IA | `llm-32b\` + módulos en cada `<emp>\<dept>\llm\` |
| Caja 18 Almacén Repuestos | `Paver\Ingenieria\Recambios\` |
| Caja 19 GMAO | `Paver\Ingenieria\Mant-Troqueles\` |
| Caja 33 Costing | `core\backend\costing\` |
| Caja 38 RRHH | `<emp>\Administracion\rrhh\` |
| ... (resto) | (mapeo detallado en runbook + ADR-044 futuro si necesario) |

Los 16 mecanismos Cúpula y los 42 motores funcionales constitucionales **NO se ven afectados** — son módulos lógicos dentro de `core/` y de las LLM. Su materialización es trabajo futuro (decreto 42 motores, fuera del scope de este ADR — Director 2026-06-02 "los motores de cálculo los hacemos más adelante").

---

## Implementación (resumen — detalle en runbook)

### Fases de migración

**Fase 0 — Pre-flight + Backup**
- Inventario archivos actuales `F:\PaverOS\` (size, hash SHA-256).
- Backup full BD `BACKUP DATABASE PaverBD WITH COPY_ONLY, COMPRESSION, CHECKSUM` → `F:\PaverOS\security\backups\2026-06-02-pre-migration\`.
- ZIP corpus completo `F:\PaverOS\GrupPaver\` actual (antes de renombrado).

**Fase 1 — Stop services en orden**
1. NSSM PaverOS-Backend stop.
2. NSSM PaverOS-Nginx stop.
3. Watchdogs (worker_leadership_lock release).
4. Ollama serve stop.
5. SQL Server MSSQLSERVER stop (last — BD freeze).

**Fase 2 — Mover BD físicamente**
1. `DETACH` PaverBD (script SQL preparado).
2. `Move-Item` `.mdf` + `.ldf` → `F:\PaverOS\GrupoPaver\PaverBD\data\` / `\logs\`.
3. `ATTACH` PaverBD con nuevas rutas.
4. Smoke `SELECT @@VERSION + COUNT(*) FROM nexus.boxes`.

**Fase 3 — Crear estructura GrupoPaver y mover core/**
1. `New-Item F:\PaverOS\GrupoPaver\` (raíz).
2. `Move-Item F:\PaverOS\GrupoPaver\core\backend\` → `GrupoPaver\core\backend\`.
3. `Move-Item F:\PaverOS\GrupoPaver\core\frontend\` → `GrupoPaver\core\frontend\`.
4. `Move-Item F:\PaverOS\GrupoPaver\core\database\` → `GrupoPaver\core\database\`.
5. `Move-Item F:\PaverOS\GrupoPaver\core\infrastructure\` → `GrupoPaver\core\infrastructure\`.
6. `Move-Item F:\PaverOS\GrupoPaver\core\tooling\` → `GrupoPaver\core\tooling\`.
7. `Move-Item F:\PaverOS\GrupoPaver\docs\` → `GrupoPaver\docs\`.
8. `Move-Item F:\PaverOS\GrupoPaver\audits\` → `GrupoPaver\audits\`.
9. `Move-Item F:\PaverOS\security\` → `GrupoPaver\security\`.

**Fase 4 — Mover LLMs + crear estructura empresas**
1. `Move-Item F:\PaverOS\GrupPaver\empresas\Paver\Ingenieria\IAs-Locales\paverbd-unified-32b\` → `F:\PaverOS\GrupoPaver\llm-32b\paverbd-unified-32b\`.
2. `Move-Item ...\IAs-Locales\ollama\models\` → `F:\PaverOS\GrupoPaver\llm-32b\ollama-runtime\models\`.
3. `Move-Item F:\PaverOS\GrupPaver\empresas\Paver\` → `F:\PaverOS\GrupoPaver\Paver\`.
4. `Move-Item F:\PaverOS\GrupPaver\empresas\Relem\` → `F:\PaverOS\GrupoPaver\Relem\`.
5. `Move-Item F:\PaverOS\GrupPaver\empresas\Fontime\` → `F:\PaverOS\GrupoPaver\Fontime\`.
6. Crear `_seguridad-grupo\` + `_seguridad-empresa\` + `seguridad\` por dept.
7. Provisionar `llm\` + `conocimiento\` + `mesh-config\` + `outbox\` por cada departamento.
8. `Move-Item F:\PaverOS\GrupPaver\` (carcasa vacía) → `F:\PaverOS\obsoleto\2026-06-02-pre-grupopaver-reorg\from-GrupPaver\` (norma "nunca borrar").

**Fase 5 — Reapuntar junctions, env vars, configs**
1. Junction Ollama: `[System.IO.Directory]::Delete("$env:USERPROFILE\.ollama\models")` + `New-Item Junction -Target F:\PaverOS\GrupoPaver\llm-32b\ollama-runtime\models`.
2. Env var: `[Environment]::SetEnvironmentVariable('OLLAMA_MODELS', 'F:\PaverOS\GrupoPaver\llm-32b\ollama-runtime\models', 'User')`.
3. NSSM service args: `nssm set PaverOS-Backend AppDirectory F:\PaverOS\GrupoPaver\core\backend`.
4. Nginx confs: replace `F:\PaverOS\` → `F:\PaverOS\GrupoPaver\core\` en root paths.
5. `boot.ps1`: actualizar paths (versionar como v4 + dejar v3 en obsoleto).
6. CLAUDE.md: actualizar paths.

**Fase 6 — Start services en orden inverso**
1. SQL Server MSSQLSERVER start.
2. Smoke sqlcmd connectivity.
3. Ollama serve (no `ollama app.exe` — [[feedback-ollama-junction-y-serve-vs-app]]).
4. Smoke `curl localhost:11434/api/tags`.
5. NSSM PaverOS-Backend start.
6. Smoke `curl https://localhost/health`.
7. NSSM PaverOS-Nginx start.
8. Watchdogs reinicio + worker_leadership_lock claim.

**Fase 7 — Smoke INV + UI**
1. Runner INV completo → target **189/189 PASS** (sin V661 todavía — V661 sigue requiriendo 3 deps faltantes).
2. Login UI Director real → ver 1 staff + 0 dies + 0 die_components (ADR-005 fase 3 verificado).
3. Sanity-check audit_ledger no roto.

### Compatibilidad backwards

- Durante fases 3–5, **toda la operativa está parada** (mantenimiento programado).
- Symlinks/junctions **NO** creados para "redirigir" referencias viejas — preferimos reescritura completa de paths (cero parches).
- Si algún script externo legacy referencia `F:\PaverOS\GrupoPaver\core\backend\`, falla → se localiza y se corrige (no se crea junction de compatibilidad).

### Reversibilidad

Backup full BD + ZIP corpus permite rollback completo en <30 min si la migración falla en Fase 7. Procedimiento de rollback documentado al final del runbook.

---

## Consecuencias

### Positivas

1. **Modelo organizativo refleja realidad**: Empresa/Departamento real, no abstracción `caja-NN`.
2. **Auth 3 capas materializa Cúpula constitucional**: las 3 puertas son tangibles (filesystem ACL + token cascade + cosign).
3. **Mesh enjambre se refuerza**: las cajas departamentales SON nodos reales del mesh (no abstracciones genéricas).
4. **DRY consolidado**: un solo árbol, sin dualidad `enjambre/` paralelo.
5. **Continuidad offline garantizada**: cada departamento opera 100% autónomo con su LLM clónica + outbox local (ADR-042).
6. **Onboarding clarificado**: nuevo colaborador ve `Paver\Calidad\` antes que `caja-09-calidad/`.
7. **ADR-029 matriz réplica simplificada**: la matriz ya hablaba de "caja Calidad" — ahora coincide con `Paver\Calidad\` literal.
8. **PGO cumplido**: cada departamento prepara su carpeta para el siguiente compañero (humano o IA).

### Negativas / Mitigación

| Trade-off | Mitigación |
|---|---|
| Migración disruptiva (downtime fases 1-6 estimado 4-8 h) | Backup full + runbook reversible + ventana planificada nocturna |
| Cientos de paths en código apuntan a `F:\PaverOS\GrupoPaver\core\backend\` etc. | Búsqueda+reemplazo masivo en Fase 5 antes de start services. Verificación: `Grep "F:\\PaverOS\\(backend|frontend|database)"` retorna 0 hits post-Fase 5 |
| Junctions Ollama deben re-apuntar | Procedimiento [[feedback-ollama-junction-y-serve-vs-app]] aplicado en Fase 5 |
| Backups antiguos referencian rutas viejas | Backup full Fase 0 + .bak files preservan integridad sin depender de paths |
| Migraciones SQL V001–V660 ya aplicadas no se re-aplican | DETACH/ATTACH preserva estado; smoke Fase 7 verifica `migration_history` íntegro |
| Auth 3 capas mass implementation | Implementación gradual H3: Fase A token-empresa (existente ADR-005), Fase B token-dept, Fase C token-grupo. Este ADR define modelo final; implementación funcional pendiente |

### Riesgos identificados

- **Riesgo R1 — DETACH/ATTACH BD falla**: BD tiene 60+ schemas y 700+ objetos. Mitigación: backup full COPY_ONLY antes; rollback inmediato si ATTACH falla.
- **Riesgo R2 — paths hardcoded en código fuente**: cientos de imports Python pueden tener rutas absolutas legacy. Mitigación: Grep masivo en Fase 5 + smoke completo Fase 7 antes de abrir UI usuarios.
- **Riesgo R3 — junction Ollama corrompe modelos**: si .ollama/models junction apunta a path inexistente, Ollama no encuentra modelos. Mitigación: orden estricto en Fase 5 (mover archivos físicos ANTES de re-apuntar junction).
- **Riesgo R4 — auth 3 capas vs sessions actuales en BD**: usuarios con sesión activa pre-migración pueden perderla. Mitigación: announcement Director + ventana mantenimiento ≥4 h + invalidar todos los JWT existentes antes del switch.

---

## Decisiones tomadas en este ADR

1. **Path raíz**: `F:\PaverOS\GrupoPaver\` (no `F:\PaverOs\` — Q9 confirma mantener mayúsculas `PaverOS` actual).
2. **Carpeta backend/frontend/workers**: `core/` (mini-Concilio Q8 4-2 votos: Roles 23/38/11/1 vs Roles 14/5).
3. **Sin `enjambre/` paralelo**: las cajas departamentales son los nodos del enjambre (Q7).
4. **32b solo en Hub**: la 32b física vive en `GrupoPaver/llm-32b/`. Su conocimiento se federa bidireccional, sus pesos NO se clonan a las cajas (Q3).
5. **SLA mesh**: <60 s ADR-036 vigente (Q4 "milisegundos" = forma de hablar).
6. **Auth**: 3 capas en cascada Dept → Empresa → Grupo (Q5).
7. **Sin renombre `PaverOS` → `PaverOs`** (Q9).

## Disenso documentado

**Rol 14 (Documentación Técnica — Escriba)** y **Rol 5 (UI/UX)** votaron por `motor/` (en lugar de `core/`) por coherencia con vocabulario constitucional "42 Motores". Mayoría 4-2 eligió `core/`. **Mitigación del disenso**: entrada en `docs/glossary.md` aclarando que `core/` (subsistema central PaverOS) ≠ "42 Motores constitucionales" (módulos funcionales — trabajo futuro).

## Voto del Concilio

- **Rol 1 Arquitecto BD**: firma — diccionario datos coherente (paths legibles, cero ambigüedad `caja-NN` vs depto real).
- **Rol 4 DevOps**: firma — backup full + DETACH/ATTACH + rollback documentado; cumple obsesión "Automatización Backups y Recuperación".
- **Rol 11 Frontend**: firma — `core/` reconocible Vite/React convención.
- **Rol 12 Infraestructura Hardware**: firma — junctions Ollama tratados según [[feedback-ollama-junction-y-serve-vs-app]].
- **Rol 14 Documentación Técnica**: firma con disenso documentado (preferiría `motor/`; acepta `core/` + glossary).
- **Rol 18 Abogado Protección Datos**: firma — auth 3 capas refuerza GDPR Art. 32 (medidas técnicas y organizativas).
- **Rol 23 Continuidad Digital**: firma — `core/` término estable 30+ años industria.
- **Rol 38 ISO/IEC 25010**: firma — mantenibilidad reforzada onboarding nuevos colaboradores.
- **Rol 44 Control Acceso Biométrico**: firma — auth 3 capas en cascada con cosign permite biometría en capa 1 (dept) + propagación firma a capas 2-3.

**Estado:** **ACEPTADO** por Director Xavier Fontcuberta 2026-06-02 con condición non-negociable: comunicación entre LLMs OBLIGATORIAMENTE en mesh enjambre (formalizada en §"Principio non-negociable LLM mesh"). Concilio 9 expertos firmas formales arriba.

**Pendientes**:
- **Apply runbook** por Director con privilegios en ventana mantenimiento programada (Claude prepara; Director ejecuta — [[feedback-claude-code-sin-admin-separation-of-duties]]).
- **Implementación auth 3 capas funcional**: modelo descrito aquí; código backend/frontend pendiente sprint post-migración.

## Runbook asociado

`F:\PaverOS\GrupoPaver\audits\2026-06-02-runbook-migracion-grupopaver.md` — runbook completo Fase 0–7 con comandos PowerShell+SQL exactos + rollback procedure.
