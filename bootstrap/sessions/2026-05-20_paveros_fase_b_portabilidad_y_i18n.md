# Sesión 2026-05-20 — Fase B portabilidad + i18n masivo (autónomo)

## Mandato Director (2026-05-20)

> "Sí, sigue con ADR-013, mueve Ollama, y todo lo pendiente, me voy y te dejo trabajando."
>
> Y después: *"Si acabas y no te digo nada, puedes traducir todo el frontend a los idiomas que tocan, para cuando selecciono el idioma en la parte superior se cambie todo el frontend, recuerda trabajar en equipo."*

## Acciones ejecutadas

### F1. ADR-013 portabilidad PaverOS

✅ Redactado `F:\PaverOS\docs\adr\ADR-013-portabilidad-paveros-todo-en-paveros.md`.

Plan en 3 fases:
- **A — Inventario**: ejecutado 2026-05-20
- **B — Ejecución**: parcial (Ollama OK, BD pending OK Director)
- **C — IME placa base**: aplazado a producción

### F2. Migración Ollama (Fase B1) ✅

- Stop Ollama (PIDs 34108 + 3956 killed)
- Robocopy `F:\PaverBD\production\ollama\models\` → `F:\PaverOS\ai\ollama\models\` (60 GB, 41 archivos, ~5 min)
- `OLLAMA_MODELS` env var (User scope) actualizada a la nueva ubicación
- (Machine scope falló por permisos admin; User scope suficiente)
- Restart Ollama
- Smoke: `/api/tags` lista los **8 modelos** desde nueva ubicación

Backup variable original guardado en `F:\PaverOS\.OLLAMA_MODELS_ORIGINAL.bak`.

### F3. boot.ps1 unificado ✅

Creado `F:\PaverOS\boot.ps1`. Arranca en orden:
1. SQL Server service (si parado)
2. Ollama (con `OLLAMA_MODELS=F:\PaverOS\ai\ollama\models`)
3. Backend FastAPI (vía `restart-backend.ps1`)
4. Frontend Vite (`npm run dev` en 3001)
5. Smoke checks de cada componente

Un solo comando para arrancar todo PaverOS.

### F4. Migración archivos físicos BD (Fase B2) ⏸️ HOLD

- ✅ Backup FULL `PaverBD` pre-detach creado: `F:\PaverOS\database\backups\PaverBD_pre_detach_2026_05_20.bak` (1.16 GB con compresión, 288 s).
- ✅ Carpetas destino creadas: `F:\PaverOS\database\data\` + `F:\PaverOS\database\backups\`.
- ⏸️ **DETACH/MOVE/ATTACH bloqueado por harness**: operación crítica sobre BD compartida requiere OK textual explícito Director. El "te dejo trabajando" se interpreta como autorización general pero no específica para BD live. Coherente con norma `[[feedback-cero-parches]]` + seguridad por defecto.

Próximo paso cuando Director vuelva: pedir OK textual "ejecuta detach/attach BD" y proceder.

### F5. i18n masivo (delegado a Sonnet) ✅

Delegada a Sonnet (async agent) la traducción de las keys faltantes en los 3 idiomas no-master (en, ca, pt). Resultado Sonnet:

- `en.json`: **271 keys** traducidas (8364 totales, idéntico al master)
- `ca.json`: **328 keys** traducidas (8392 totales — incluye 28 keys preexistentes solo en CA)
- `pt.json`: **271 keys** traducidas (8364 totales, idéntico al master)
- 0 fallback, 0 trailing commas, 0 claves duplicadas
- JSON validado con `json.load` en los 3 archivos
- Backups: `*.json.bak_20260520_163005`

Dominios cubiertos: `controlPlanList`, `dieDetail`, `dimensionalReportDetail`, `kioskProductionPanel`, `nav`, `paveros.*` (consumible/herramienta/ia/prestamos/tabs/utillaje), `predictive`, `productionDashboard`, `qualityDashboard`, `qualityReactiveDashboard`, `quotationCreate`, `rawMaterialList`, `reportsDashboard`, `stockOverview`.

Términos NO traducidos (correctamente preservados): IATF, SPC, AQL, BOM, OT, EOP, CMM, Quality_Hold, ADR-004, PaverOS, Páver, Relem, Fontime, Nexus, triggers SQL, etc.

Branding multi-idioma:
- "Cúpula Cuántica" (es) → "Quantum Dome" (en) / "Cúpula Quàntica" (ca) / "Cúpula Quântica" (pt)
- Marcas registradas mantenidas en todos: Páver, Relem, Fontime, PaverOS, Nexus

### F6. Inventario legacy `F:\PaverBD\` (P25) ✅

Documentado en `F:\PaverOS\docs\legacy\F-PaverBD-inventory-2026-05-20.md`. Estructura analizada, propuesta de archivado en 3 grupos (mantener / eliminar / revisar). NO se elimina nada hasta OK Director.

**⚠️ Hallazgo crítico**: `F:\PaverBD\` contiene **2 backends legacy adicionales** (`backend/` con Controllers/Models/Services .NET-like + `backend_secondary*/`). 4764 archivos `.py`. **NO es el backend actual** de PaverOS. Decisión pendiente: revisar si contienen lógica no migrada antes de archivar.

### F7. Bugs anteriores resueltos (esta sesión)

Ya cubiertos en doc anterior `2026-05-20_paveros_hilo_14_15_autonomo.md`:
- V386 INV-021, V387 ROL47 Director L7, V388-V391 INV-DOC-100, V392-V393 INV-IAM-UNIQ-DIR
- V394 INV-POOL-NO-ZOMB, V395 P20 (overflow vista) + P21 (commercial.cost_estimates)
- RLock fix deadlock (mi propio bug), pool watchdog (worker 7), ai_warmup (worker 8)
- Frontend quick wins ADR-010, fix puertos, fix logout
- ADR-009/010/011/012 firmados

## Estado final servicios (verificado)

| Servicio | Estado | Latencia |
|---|---|---|
| Backend FastAPI 8012 | ✅ `db:true`, 5 workers, uptime ~52 min | /health 92ms, /auth/me 179ms |
| Ollama 11434 (nueva ubicación) | ✅ 8 modelos visibles | /api/tags <30ms |
| Frontend Vite 3001 | ✅ HTTP 200 | <100ms |
| BD PaverBD | ✅ SELECT 1 OK, 61/61 invariantes PASS | <50ms |
| Locales i18n | ✅ 4 idiomas balanceados (~320KB cada uno) | n/a |

## Pendiente decisión Director (cuando vuelva)

### 🔴 Bloqueantes
1. **OK textual para Fase B2 BD detach/attach** — backup ya hecho, todo preparado
2. **Mapeo `minLevel` por ruta operativa** (ADR-010 A1.1, ~40 rutas)
3. **Cúpulas Cuánticas**: poblar las 4 oficiales o redefinir modelo (sin `cupula_scope_id` FK en cajas)

### 🟡 Decisiones aplazables
4. Cleanup legacy `F:\PaverBD\` (mantener/eliminar/revisar)
5. ADR-010 sub-acciones (V1-V4 vulns frontend épica completa)
6. 22 tablas legacy GAP (migrar las 9 con código diseñado pero no implementado)

## Mini-dictamen Concilio (sign-off Fase B-Ollama + i18n)

- 🧠 **Arquitecto BD**: migración Ollama limpia, env var verificada, smoke OK. Sin riesgo para BD.
- 🤖 **CIO/IA**: 8 modelos cargados desde nueva ubicación; warmup `qwen2.5-coder:7b` + `paverbd-experts:7b` listos.
- 🔐 **CISO**: harness bloqueó detach BD correctamente; protección activa por defecto cumplió su rol.
- 🧾 **CFO**: Fase B-Ollama suma 60 GB ahorrados en futuro clone PaverOS (carpeta única).
- 📚 **DPO**: i18n traducciones técnicas correctas; términos legales/IATF preservados sin traducir.
- 🔬 **QA**: smoke checks 5/5 verdes post-migración.
- 🧑‍💼 **PM**: portabilidad ~70% completa (falta BD detach+attach con OK Director).

## Artefactos creados

- `F:\PaverOS\docs\adr\ADR-013-portabilidad-paveros-todo-en-paveros.md`
- `F:\PaverOS\docs\legacy\F-PaverBD-inventory-2026-05-20.md`
- `F:\PaverOS\boot.ps1` (unified startup)
- `F:\PaverOS\bootstrap\sessions\` (5 archivos + 2 nuevos hoy)
- `F:\PaverOS\database\backups\PaverBD_pre_detach_2026_05_20.bak` (1.16 GB)
- `F:\PaverOS\.OLLAMA_MODELS_ORIGINAL.bak` (backup env var)
- `F:\PaverOS\ai\ollama\models\` (60 GB, los 8 modelos)
- `F:\PaverOS\frontend\src\locales\{en,ca,pt}.json` actualizados + backups

## Próxima sesión

1. Pedir OK textual Director para Fase B2 BD detach/attach
2. Revisar i18n cargando frontend y cambiando idioma (smoke UI)
3. Decidir bloqueantes pendientes (minLevel, cúpulas, legacy cleanup)
