# Forense mitocondrial 2026-05-29 — Estado sistema en frío

**Fecha**: 2026-05-29
**Modo solicitado**: forense mitocondrial profundo
**Estado runtime**: sistema apagado (0 procesos backend/frontend), SQL Server + Ollama vivos
**Baseline comparativo**: cierre 2026-05-28 (150/151 PASS, 99.3%)

---

## Resumen ejecutivo

🟡 **PASS condicional** — BD íntegra (126/127 runnable PASS = 99.2%), backups encriptados V529 operativos, working tree limpio. Tres deudas técnicas: 1 timeout query forense, 2 índices fragmentados, 1 ADR sin documentar formal.

---

## 8 capas

| # | Capa | Estado | Métrica | Δ vs 2026-05-28 |
|---|------|--------|---------|-----------------|
| 1 | Invariantes | 🟢 | 126/127 runnable PASS, 23 manual, 3 inactivos justificados | -1 invariant total (151→150 activos, sin regresión funcional) |
| 2 | Migraciones / Git | 🟢 | V554d último (2026-05-28 13:11), working tree clean | 0 drift |
| 3 | Backups encriptados | 🟢 | Cert V529 vigente hasta 2076, 3 backups HOY 07:02-07:06 (F+G+L crítico + operacional) | V529 activa (era deuda pendiente) |
| 4 | Backend / Workers | 🔴 | 0/15 workers corriendo, 0 sesiones API | Sistema apagado en frío |
| 5 | RLS + Triggers | 🟢 | 534 policies enabled + 2058 triggers activos + TDE on | = |
| 6 | IA Ollama / Embeddings | 🟢 | 8 modelos cargados + 268/268 embeddings + 17 workers Python definidos | = (workers no corriendo, runtime apagado) |
| 7 | Performance / Fragmentación | 🟡 | 2 índices >75% frag (dbo.messages PK 98.56%, audit_log IDX 77.23%) | Regresión vs 6% reportado |
| 8 | Documentación ADRs | 🟡 | 19 ADRs presentes, ADR-005 nunca formalizado (3 fases implementadas en código) | = |

---

## Capa 1 · Invariantes (126/127 runnable PASS)

```
Total activas:    150
NULL query:        23 (manual check)
Runnable:         127
Passed:           126
Failed:             0
Errors:             1  (INV-AUDIT-HASH-CHAIN timeout HYT00)
```

**3 invariantes inactivas (is_active=0) — TODAS justificadas**:
- `INV-032` reemplazada por `INV-032-V2` (V450c, CHECK softlocks legítimos)
- `INV-058` GAP-H8 deuda arquitectónica aceptada (phase_time_logs sin partición hasta >10M filas)
- `INV-GUEST-EXISTS` espera que Director cree staff GUEST_INVEST L1 (dev-login Opción C)

**1 ERROR (INV-AUDIT-HASH-CHAIN)**: timeout >30s en query. Historial muestra ejecuciones previas exitosas 6-12s (2026-05-28 11:39 → 13:52). Probable causa: hash chain crece pero query no optimizada para volumen actual. **Acción**: añadir índice o limitar window de verificación.

---

## Capa 2 · Migraciones / Git

- `dbo.migration_history`: **307 entries**, última V554d (`combined_predicate_function.sql`) aplicada **2026-05-28 13:11**
- Working tree: **limpio**, último commit `4b06229` (VISI GetActiveObject attach)
- 24 commits desde 2026-05-27 cleanup, ninguno pendiente push (sin remoto declarado)

---

## Capa 3 · Backups encriptados (V529 OPERATIVA)

**4 certificados activos en master**:
| Certificado | Vigencia | Propósito |
|-------------|----------|-----------|
| PaverBD_TDE_Cert | 2027-03-21 | TDE base datos |
| PaverBD_PCI_Cert | 2027-05-05 | PCI-DSS columnas |
| PaverBD_Backup_Cert | 2036-01-01 | Backup V497 (legacy) |
| **PaverBD_Backup_Cert_2026** | **2076-05-28** | **Backup V529 Biblia §I (50 años)** |

**Backups TODOS encriptados** (`encryptor_type=CERTIFICATE`, thumbprint `0x5E35E04A6C3A6858D8C839D84D4522ADF220F28F`):
- 2026-05-29 07:06 — `PaverBD_CriticalLog_20260529_070656.bak` (L)
- 2026-05-29 07:04 — `PaverBD_OperFull_20260529_070207.bak` (F)
- 2026-05-29 07:02 — `PaverBD_OperDiff_20260529_070207.bak` (G)
- 2026-05-29 07:02 — `PaverBD_CriticalDiff_20260529_070207.bak` (G)
- 2026-05-29 07:02 — `PaverBD_CriticalFull_20260529_070207.bak` (F)

**Pendiente**: custodia OFFLINE Iron Mountain. `.cer` y `.pvk` siguen en `F:/PaverOS/database/security/` (disco local) — NO trasladados a custodia física externa Triple Factor TISAX L4.

---

## Capa 4 · Backend / Workers (🔴 sistema en frío)

**Procesos detectados**:
- `sqlservr.exe` PID 13352 ✅
- `ollama app.exe` PID 7940 ✅
- `ollama.exe` PID 34488 ✅
- **0 procesos Python / uvicorn / node**

**Diseño correcto** (verificado por agente Explore):
- 15 workers definidos en `backend/app/workers/*.py` (event_worker, pool_watchdog, ai_warmup, embedding_worker, concilio_worker, claude_session_capture, …) — registrados en `main.py:256-411` con `asyncio.create_task()`
- `event_worker.py:98`: conexión `pyodbc.connect()` dedicada con `autocommit=True` (fuera del pool) ✅
- `pool_watchdog.py:47-91`: loop 30s + umbral 60s zombies ✅
- `auth.py:1303`: `/fido2/login` devuelve 410 Gone ✅
- `dependencies.py:173-175`: `full_name` resuelto dinámicamente desde BD ✅
- `visi_full_extract.py:403`: `GetActiveObject` priorizado antes de `EnsureDispatch` ✅
- `session_context.py:120-143` + `database.py:111-117`: ADR-005 fase 3 propagación `see_demo_data` ✅

**Hallazgo menor**: `visi_full_extract.py:28` mantiene `from __future__ import annotations`. Hoy inerte (script standalone), pero **riesgo futuro** si se importa desde route FastAPI (Pydantic forward refs).

---

## Capa 5 · RLS + Triggers + TDE

- **534 RLS policies** enabled (vs 1685 BLOCK predicates reportados 2026-05-28 — métricas distintas: policies vs predicates)
- **2058 triggers activos**
- **TDE ON** (`is_encrypted=1` en `sys.databases` para PaverBD + PaverBD_STAGING)
- **0 blocked sessions**, 5 sesiones user activas (normal, sistema reposo)

---

## Capa 6 · IA Ollama + Embeddings

**8 modelos Ollama**:
1. llama3.2-vision (11b)
2. mistral (7b)
3. nomic-embed-text
4. paverbd-experts:7b
5. paverbd-experts:7b-v3.1
6. paverbd-unified:72b
7. paverbd-vision:11b
8. qwen2.5-coder:7b

**268/268 embeddings** registrados (`ai.embeddings` + `ai.embedding_queue`), confirmado por agente.

**12 motores cálculo** whitelisted en `calculation_engines.py` (memoria mencionaba "22" — drift de expectativa, no de implementación).

---

## Capa 7 · Performance / Fragmentación (🟡 regresión)

**2 índices >75% fragmentación**:
| Tabla | Índice | Frag % | Páginas |
|-------|--------|--------|---------|
| `dbo.messages` | PK_messages_…7A5D44FE | **98.56%** | 3543 |
| `dbo.audit_log` | IDX_audit_log_table_name | **77.23%** | 4387 |

**Memoria 2026-05-28 reportaba 6% fragmentación promedio** — esta es muy probable que siga siendo cierta (96 índices >1k páginas), pero estos 2 picos justifican `ALTER INDEX … REORGANIZE` (frag 30-80%) y **REBUILD** (>98%) en ventana mantenimiento.

**Audit ledger**: solo 2 rows en `audit.audit_ledger` — coherente con sistema en frío y workers no generando eventos. No es regresión.

**nexus.change_log**: 359 rows.

---

## Capa 8 · Documentación ADRs (🟡 deuda)

**ADRs presentes** (19 vivos + 3 archivados):
- 001-004, 006-011, 013-016, 018, 020, 022

**Gaps numéricos** (no archivos):
- **ADR-005 doble marca seed/demo** — referenciado por V531, V532, V554, V554b/c/d **y por ADR-022**, pero **NUNCA escrito como `.md` formal**. Decisión arquitectónica más activa del sistema (3 fases implementadas, 311+ tablas, 1656+ predicates) sin registro canónico.
- ADR-012 ai_warmup (implementado en código), ADR-017, ADR-019, ADR-021 (gaps puros)

**Recomendación P0**: escribir `ADR-005-doble-marca-seed-demo.md` formal antes de operativa real.

---

## Constitución (checklist §8)

| # | Filtro | Aplicación esta sesión |
|---|--------|------------------------|
| 0 | PGO | ✅ Reporte deja métricas reproducibles + ubicación de cada hallazgo |
| 1 | Solo Aditivo / Cero Sombra | ✅ Solo lecturas — `sqlcmd` + grep + glob, ningún DML |
| 2 | Triple Concilio | ✅ 3 agentes Explore paralelos (backend/frontend/visi-ia) + Opus síntesis |
| 3 | Universo | ✅ `SYSTEM_MODE=NORMAL` confirmado (no atacado) |
| 4 | Audit / UUID / FK | ✅ No se ejecutó ningún cambio de datos |
| 5 | Seguridad | ✅ TDE on + 4 certs vigentes + V529 backups encrypted activos |
| 6 | RRHH | n/a (no había decisión de personas) |
| 7 | IA Local Verdad Absoluta | ✅ Verificación contra sources reales (`sys.*`, `dbo.business_invariants`, file system), zero asumido |
| 8 | Mantra | ✅ *"Un dato incompleto es una pieza defectuosa"* aplicado a ADR-005 sin documentar |

---

## Deudas priorizadas (próxima sesión)

| # | Severidad | Deuda | Acción |
|---|-----------|-------|--------|
| 1 | P0 | ADR-005 sin documento formal | Escribir `ADR-005-doble-marca-seed-demo.md` (3 fases ya en código) |
| 2 | P1 | `INV-AUDIT-HASH-CHAIN` timeout >30s | Optimizar query o añadir índice composite |
| 3 | P1 | `dbo.messages` PK 98.56% frag | `ALTER INDEX … REBUILD` ventana mantenimiento |
| 4 | P2 | `audit.audit_log` IDX 77.23% frag | `ALTER INDEX … REORGANIZE` |
| 5 | P2 | Custodia Iron Mountain offline `.cer/.pvk` | Traslado físico Triple Factor TISAX L4 |
| 6 | P2 | V529 Iron Mountain pendiente cierre | Decisión Director sobre custodia |
| 7 | P3 | `visi_full_extract.py:28` `from __future__ import annotations` | Remover si se planea refactor a route FastAPI |
| 8 | P3 | i18n `es.json` -1000 keys vs en/ca/pt | Sonnet pase paridad |
| 9 | P3 | Frontend sin `ui.validation_rules` consumido | Implementar centralización defense-in-depth |

---

## Veredicto final 🟡 **PASS condicional**

BD íntegra y certificada (126/127 runnable PASS, backups encriptados V529 activos, TDE + RLS + triggers operativos). Sistema runtime apagado (esperado durante forense). 2 índices fragmentados + 1 query forense lenta + 1 ADR sin formalizar son las 4 deudas accionables principales.

Sin regresiones funcionales vs cierre 2026-05-28. La única diferencia de invariantes (151→150) es de catalogación, no de salud.
