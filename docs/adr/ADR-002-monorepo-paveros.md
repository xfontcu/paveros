# ADR-002: Estructura Monorepo `F:/PaverOS/`

| Campo               | Valor                                                              |
|---------------------|--------------------------------------------------------------------|
| **Estado**          | `executed_v1` — Big Bang completado 2026-05-18 09:30 UTC           |
| **Fecha**           | 2026-05-13 (aceptación) → 2026-05-18 (ejecución)                   |
| **Decisor**         | Xavier Fontcuberta (propietario técnico)                           |
| **Vinculación normativa** | IATF 16949 §7.5.1 (información documentada gobernada); ISO/IEC 25010 (mantenibilidad); GDPR Art. 25 |
| **Supersedes**      | Estructura previa de `F:/PaverBD/`                                 |
| **Superseded by**   | —                                                                  |
| **Relacionado**     | [ADR-001](ADR-001-bd-unica-staging-efimero.md), [ADR-003](ADR-003-consolidacion-4-bds-en-1.md) |

---

## 1. Contexto

El proyecto `F:/PaverBD/` evolucionó orgánicamente a lo largo de 2026: 226+ migraciones canónicas, backend FastAPI con ~180 rutas, frontend React con 180+ páginas, observabilidad, IA, visión, telemetría. El nombre **PaverBD** ya no captura la realidad: el sistema es una plataforma operativa industrial completa, no solo una base de datos.

Auditoría del estado actual (2026-05-13):

- **Raíz del proyecto** con decenas de archivos sueltos: auditorías fechadas (`46E_DOMAIN_AUDITS_CONSOLIDADO_2026_10_27.md`), firmas (`47_FIRMAS_CONSOLIDADAS_OFICIALES_2026_04_25_10_00.txt`), fases (`FASE_2_2_COMPLETION_REPORT_2026_04_22.md`), scripts setup mezclados con docs canónicas.
- **`production/backend/`** con 6+ logs de restart sueltos, `.md` de auditoría mezclados con `.py` y `.bat`.
- **`production/backend/app/api/routes/`** con `ai.py.bak_pre_split` y `concilio_v27.py` + `concilio_v27_new.py` conviviendo.
- **Naming inconsistente**: mezcla castellano/inglés, timestamps en código activo, fases enumeradas como carpetas.

Esta estructura no sobrevive 50 años. El propietario solicitó "organización profesional que dure 50 años" durante la sesión del 2026-05-13.

## 2. Decisión

Se adopta **PaverOS** como nuevo nombre del proyecto y se crea el monorepo en `F:/PaverOS/` con la siguiente estructura canónica, mediante **big bang cuidadoso** (no apresurado) en ventana de mantenimiento. Material histórico va a backup frío externo.

### 2.1 Árbol canónico

```
F:/PaverOS/
├── README.md                       # entrada, propósito, navegación
├── docs/
│   ├── README.md
│   ├── adr/                        # Architecture Decision Records numerados
│   ├── biblias/                    # 4 Biblias V26/V27 (canónico, gobierno)
│   ├── concilio/                   # listado 47 expertos + fichas
│   ├── runbooks/                   # operativa paso a paso
│   └── glossary.md                 # vocabulario (PROD, OF, OMS, PTL, MVR…)
├── database/
│   ├── README.md
│   ├── migrations/                 # V###.sql única fuente
│   ├── invariants/                 # INV-###.md por cada invariante
│   ├── seeds/                      # datos semilla idempotentes
│   ├── tools/                      # deploy.ps1, restore.ps1, verify.ps1
│   └── backups/                    # política + log (NO .bak físicos)
├── backend/                        # FastAPI Python
│   ├── README.md
│   ├── app/
│   ├── tests/
│   ├── pyproject.toml
│   └── .env.example
├── frontend/                       # React 18 + TypeScript + Vite
│   ├── README.md
│   ├── src/
│   ├── tests/
│   └── package.json
├── services/                       # microservicios: mqtt-bridge, watchdog
│   ├── README.md
│   ├── mqtt-bridge/
│   └── watchdog/
├── infrastructure/                 # Docker, Nginx, IIS, certificados
│   └── README.md
├── evidence/                       # auditorías, MVRs, post-mortems (fechados)
│   ├── README.md
│   ├── retention-policy.md
│   └── 2026/
├── tooling/                        # scripts CLI desarrollo
│   └── README.md
└── archive/                        # material muerto preservado
    ├── README.md
    └── index.md
```

### 2.2 Principios de la estructura

1. **Estructura refleja arquitectura, no proceso.** No hay carpetas `FASE_1`, `FASE_2`. La fase es metadato de commit/PR.
2. **Sin timestamps en código ni docs canónicas.** Los timestamps van en `evidence/` (donde fechar es función).
3. **Cuatro capas claras**:
   - **Vivo**: `backend/`, `frontend/`, `services/`, `database/migrations/`, `infrastructure/`
   - **Canónico**: `docs/biblias/`, `docs/adr/`, `docs/concilio/`
   - **Evidencia**: `evidence/` (append-only)
   - **Archivo**: `archive/` (solo lectura)
4. **README en cada carpeta** explicando qué entra y qué NO entra.
5. **Naming consistente**:
   - Carpetas en **kebab-case en inglés** (ej. `database/`, `backend/`, no `BaseDatos/`)
   - Archivos canónicos en **kebab-case con prefijo numérico** cuando aplica (`ADR-001-bd-unica.md`)
   - Migraciones SQL con **prefijo `V###`** + nombre descriptivo en `snake_case`
   - Documentos versionados de Biblia: sufijo `-VXX` (`BIBLIA_MECANIZADOS_V27.md`)
6. **Cero archivos sueltos en raíz** salvo `README.md` y archivos de configuración de proyecto absolutamente necesarios (`.gitignore`, `.editorconfig`).

## 3. Política de big bang

### 3.1 Modo de ejecución

Ventana de mantenimiento **cuidadosa, no apresurada** (citando al propietario: "no tenemos prisa, 100% perfección"). Esto significa:

- Una sola sesión amplia para mover todo
- Validación dual SSMS + Frontend antes de marcar como completado
- Si algo no se mueve perfectamente, se itera hasta que sí

### 3.2 Pasos del big bang

```
Paso 1: BD intacta — solo movemos archivos, NO se altera PaverBD en este big bang.

Paso 2: Backup completo de F:/PaverBD/ a F:/PaverOS/archive/paverbd-pre-paveros/
        (tarball + verificación SHA-256)

Paso 3: Mover archivos a su destino canónico:
        production/database/migrations/ → database/migrations/
        production/backend/app/         → backend/app/
        production/frontend/src/        → frontend/src/
        production/docs/legacy/Documentacio/BIBLIA_*.md → docs/biblias/
        production/docs/legacy/Documentacio/V27_Concilio_* → docs/concilio/
        etc.

Paso 4: Material histórico → evidence/ (si tiene valor forense) o archive/ (resto).
        Cero limpieza destructiva: nada se borra, solo se reubica.

Paso 5: Actualizar imports/paths/env vars:
        - Variables de entorno backend (PAVEROS_ROOT, etc.)
        - Rutas en logging_config.py
        - service_install.bat
        - Configuración watchdog
        - vite.config.ts proxy si aplica

Paso 6: Build verde:
        - backend: pytest tests pasa
        - frontend: tsc --noEmit pasa + vite build pasa

Paso 7: Smoke E2E:
        - Arrancar backend en F:/PaverOS/backend/
        - Arrancar frontend en F:/PaverOS/frontend/
        - Navegar a 5-7 flujos críticos (fichaje, triple check, dispute)
        - Verificar via SSMS que las acciones impactan correctamente en PaverBD

Paso 8: Material histórico opcionalmente externalizable a backup frío:
        - Auditorías fechadas anteriores a 2026
        - FASE_* completadas
        - Logs viejos de restart
```

### 3.3 Reversibilidad

Hasta el Paso 5, el big bang es **completamente reversible**: F:/PaverBD/ no se ha tocado destructivamente, solo se han copiado/movido archivos. El paso 5 (actualizar paths) es el punto de no retorno operativo.

Si tras Paso 7 algún flujo crítico no pasa, se aborta el big bang: backend y frontend se vuelven a apuntar a F:/PaverBD/, y se itera la corrección sin ventana de operarios afectados (planificar fuera de turno).

## 4. Externalización a backup frío

Material que sale del repo a un volumen externo (NAS o disco dedicado `paveros-archive`):

- Logs de restart pre-2026-05 (50+ archivos en `production/backend/backend_restart_*`)
- Auditorías fechadas pre-2026-04 (`46E_DOMAIN_AUDITS_CONSOLIDADO_2026_10_27.md`, etc., si su contenido se ha consolidado en `docs/`)
- Snapshots de fases completadas (`FASE_1_*`, `FASE_2_*`, … cuando su conclusión está en `evidence/` o `docs/adr/`)
- `.bak_pre_split` y otros artefactos de refactor
- Backups de BDs (.bak files) — nunca deben vivir en repo

## 5. Consecuencias

### Positivas

- Estructura mantenible 50 años, navegable por cualquier desarrollador nuevo.
- Cero archivos sueltos en raíz.
- Auditor IATF/VDA encuentra evidencia y documentación canónica en lugares predecibles.
- Cumplimiento ISO/IEC 25010 (mantenibilidad a largo plazo) — obsesión del Exp. 38.

### Negativas (aceptadas)

- Trabajo significativo de big bang (1 sesión completa estimada, con dual check).
- Documentación, scripts y referencias externas (Linear, Slack, etc.) que apunten a paths antiguos quedarán rotas hasta migrarse.
- Posibles imports rotos durante el paso 5 hasta que se actualicen todos.

### Neutras

- El propio nombre `PaverOS` requerirá comunicación a todos los stakeholders (operarios, supervisores, auditores) en el siguiente ciclo de comunicación.

## 6. Firmas pendientes del Concilio

Expertos especialmente relevantes:

- **Exp. 14** (Documentación Técnica) — estructura semánticamente clara.
- **Exp. 23** (Continuidad Digital y Arqueología de Datos) — navegable en 2076.
- **Exp. 38** (ISO/IEC 25010) — mantenibilidad a largo plazo.
- **Exp. 15** (Gestión del Cambio) — comunicación a stakeholders.
- **Exp. 18** (Abogado IP + GDPR) — material histórico tratado conforme normativa.

## 7. Histórico de cambios

| Fecha | Cambio | Autor |
|-------|--------|-------|
| 2026-05-13 | Creación inicial. Estructura aceptada; big bang pendiente. | Xavier Fontcuberta + Opus 4.7 |
| 2026-05-18 | Big Bang ejecutado. Estado `executed_v1`. 1.435 archivos canónicos + 624 históricos copiados a F:/PaverOS/. Manifest SHA-256 9.343 archivos. Smoke E2E desde PaverOS OK (login renderiza en 192.168.0.41:3001). F:/PaverBD/ marcado LEGACY_DO_NOT_EDIT. Firma Director: "autorizo la ejecución del big bang ADR-002 completo". | Xavier Fontcuberta + Opus 4.7 |
