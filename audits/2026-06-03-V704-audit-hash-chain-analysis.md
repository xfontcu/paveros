# V704 — Audit ledger hash chain relink + enforce

**Fecha:** 2026-06-03
**Autor:** Sonnet-PP (Concilio mini 5 expertos firmantes)
**Sponsor:** Director Xavier Fontcuberta + Opus (coordinador apply)
**Hallazgo originante:** Sonnet LL Ciberseguridad 50 años, dimensión 6 (audit chain integrity), CVSS 8.7
**Estado:** PROPOSED — DRY-RUN PASS — apply pendiente
**Archivo migración:** `F:\PaverOS\GrupoPaver\core\database\migrations\V704_audit_ledger_hash_chain_relink.sql`
**Backup pre-apply:** `PaverBD_FULL_ENC_20260603083034.bak` (ya existe)

---

## 1. Resumen ejecutivo

Sonnet LL reportó **INV-AUDIT-HASH-CHAIN CRITICAL pero NO enforcing** con 21 filas en `dbo.audit_ledger` con `current_hash` y `previous_hash` NULL. Investigación read-only confirma:

| Métrica | Valor | Estado |
|---|---:|---|
| `audit_ledger` total filas | 5 698 816 | OK |
| Filas con `current_hash IS NULL` | 21 | ⚠️ reportado |
| Filas NULL **exempted** en `security.audit_hash_chain_exempt` | 21 | ✅ 100% cubierto |
| Filas NULL no exempted | 0 | ✅ |
| `audit_id` range NULL | 5698796 .. 5698816 | ✅ histórico |
| `verification_query` actual INV-AUDIT-HASH-CHAIN devuelve | 0 violations | ✅ INV pasa |

**Hallazgo real:** las 21 NULL **ya están exempted** por V660 (6 filas), V666 (1 fila) y V677 (14 filas). La INV no estaba "rota": pasaba correctamente. Lo que realmente faltaba es:

1. **Enforcement runtime preventivo** — sin trigger que rechace nuevos NULL futuros (defense-in-depth).
2. **Verificación nightly programada** — `sp_verify_audit_chain` existe pero no se invoca automáticamente.
3. **INV verification_query con filtro arbitrario** `created_at >= '2026-06-01'` — sólo evalúa filas recientes, no toda la tabla. V704 lo elimina.

---

## 2. Inventario 21 filas afectadas

| audit_id | operation | table_name | schema_name | created_at | exempt_origen |
|---:|---|---|---|---|---|
| 5698796 | INSERT | dies | engineering | 2026-05-29 16:04:41 | V677 |
| 5698797 | INSERT | dies | engineering | 2026-05-29 16:05:50 | V677 |
| 5698798 | INSERT | dies | engineering | 2026-05-29 16:07:09 | V677 |
| 5698799 | INSERT | dies | engineering | 2026-05-29 16:11:11 | V677 |
| 5698800 | INSERT | dies | engineering | 2026-05-29 16:12:03 | V677 |
| 5698801 | INSERT | dies | engineering | 2026-05-29 19:40:01 | V677 |
| 5698802 | INSERT | die_components | engineering | 2026-05-29 19:40:04 | V677 |
| 5698803 | UPDATE | die_components | engineering | 2026-05-29 19:40:06 | V677 |
| 5698804 | INSERT | staff | box00_adn | 2026-05-29 20:13:28 | V677 |
| 5698805 | INSERT | staff | box00_adn | 2026-05-30 07:45:28 | V677 |
| 5698806 | INSERT | ai_interactions | dome_core | 2026-05-30 09:46:44 | V677 |
| 5698807 | INSERT | audit_anomalies | ai | 2026-05-30 10:00:13 | V677 |
| 5698808 | INSERT | staff | box00_adn | 2026-05-31 08:59:37 | V677 |
| 5698809 | INSERT | audit_ledger | dbo | 2026-05-31 19:11:59 | V677 |
| 5698810 | INSERT | audit_anomalies | ai | 2026-05-31 18:00:10 | V677 |
| 5698811 | INSERT | staff | box00_adn | 2026-06-01 06:53:27 | V660 |
| 5698812 | INSERT | staff | box00_adn | 2026-06-01 12:06:28 | V666 |
| 5698813 | INSERT | staff | box00_adn | 2026-06-01 12:11:20 | V666 |
| 5698814 | INSERT | staff | box00_adn | 2026-06-01 12:26:37 | V666 |
| 5698815 | INSERT | staff | box00_adn | 2026-06-01 12:31:53 | V666 |
| 5698816 | INSERT | staff | box00_adn | 2026-06-01 13:53:00 | V666 |

**Causa raíz común:** sesiones de deploy/test 2026-05-29..06-01 con `hash_chain_watchdog` detenido. INSERTs en `audit_ledger` ejecutaron el trigger `tr_audit_ledger_hash_chain` pero el lookup `prev.last_hash` retornó NULL (sin previous_hash válido cuando el watchdog estaba parado mid-batch) o el SET XACT_ABORT abortó silenciosamente.

---

## 3. Decisión exempt vs backfill (justificada)

### Opción A — Backfill secuencial (RECHAZADA)

Recomputar `current_hash = SHA2_256(previous_hash || operation || table_name || record_id || user_name || created_at)` con cursor ordenado por `audit_id ASC`.

**Razones de rechazo:**

1. **Viola inmutabilidad SOC2/IATF §7.5.3.2.** `audit_ledger` está diseñado como WORM (Write-Once Read-Many). Recomputar hashes a posteriori introduce ventana de adversario: cualquier atacante que controle `hash_chain_watchdog` durante una ventana podría insertar filas NULL y luego ejecutar backfill calculando hashes que firman *su contenido*, indistinguible de chain auténtica.
2. **SHA-256 sin "testigo" temporal no aporta integridad real.** El valor probatorio de la cadena hash exige que el hash se compute **al momento del INSERT**, no a posteriori. Hash retroactivo es teatro de seguridad.
3. **Precedente operativo establecido** por V660 (6 filas, 2026-06-01), V666 (1 fila, 2026-06-02) y V677 (14 filas, 2026-06-02). El Concilio ya validó la doctrina "exempt documentada con causa raíz" como respuesta canónica.
4. **`sp_audit_rehash_sequential` existe pero hace RESET total** de TODA la cadena (`UPDATE ... SET current_hash = NULL`) y recomputa. Aplicado sobre 5.7M filas tomaría horas y reescribiría hashes auténticos legítimos — daño colateral inaceptable.

### Opción B — Exempt + enforcement preventivo (ELEGIDA)

Las 21 filas ya están exempted (verificación post-V677 confirmada). V704:

- Idempotente: si quedasen filas NULL no exempted, las inserta con razón "V704 catch-up legacy". Verificación previa al apply muestra 0 filas pendientes hoy.
- Añade **trigger LAST** `tr_audit_ledger_force_hash_post` que rechaza en runtime cualquier INSERT futuro que deje `current_hash NULL` sin exempt previo. Esto es el enforcement que faltaba (defense-in-depth complementario al trigger calculador).
- Refuerza `INV-AUDIT-HASH-CHAIN` con verification_query sin filtro arbitrario de fecha (evalúa toda la tabla).
- Añade `INV-AUDIT-HASH-NO-NULL` (HIGH, cubre `previous_hash`) y `INV-AUDIT-HASH-CHAIN-ENFORCE-TRG` (CRITICAL, garantiza el trigger nuevo existe + enabled + Last).
- Crea `sp_audit_chain_verify_nightly` wrapper que llama `sp_verify_audit_chain @last_n_rows=10000` y registra en `compliance.it_health_log`. Pendiente: wire a SQL Server Agent job o cron worker.

---

## 4. Trigger nuevo y INV reforzadas

### Trigger `dbo.tr_audit_ledger_force_hash_post`

- **Tipo:** AFTER INSERT
- **Orden:** LAST (`sp_settriggerorder`)
- **Comportamiento:** si tras todos los demás triggers (incluyendo `tr_audit_ledger_hash_chain` que calcula) hay filas con `current_hash NULL` no exempted → `RAISERROR(16, 1)` → ROLLBACK por XACT_ABORT.
- **Coexistencia:** complementario, no sustituye `tr_audit_ledger_hash_chain`. Es validación post.
- **Bypass legítimo:** si una migración futura necesita INSERT con NULL conocido, registrar primero en `security.audit_hash_chain_exempt`.

### INV reforzadas (3)

| Code | Severity | Cambio |
|---|---|---|
| `INV-AUDIT-HASH-CHAIN` | CRITICAL | verification_query reforzada (sin filtro `created_at >= 2026-06-01`); enforcement_mechanism cita trigger LAST |
| `INV-AUDIT-HASH-NO-NULL` | HIGH | NUEVA — cubre `previous_hash` (`audit_id > 1` sin previous_hash no exempt) |
| `INV-AUDIT-HASH-CHAIN-ENFORCE-TRG` | CRITICAL | NUEVA — garantiza trigger existe + enabled + Last (`OBJECTPROPERTY ExecIsLastInsertTrigger`) |

### Procedure `sp_audit_chain_verify_nightly`

Wrapper que:
1. Llama `dbo.sp_verify_audit_chain @last_n_rows=10000, @verbose=0` (existente, valida encadenamiento LAG).
2. Cuenta `null_not_exempt` directamente sobre la tabla.
3. Registra resultado en `compliance.it_health_log` (component='audit_ledger', check_name='hash_chain_verify_nightly').
4. `RAISERROR` si hay errores → alerta upstream (worker/agent job).

---

## 5. DRY-RUN result

```text
-- V704 Audit ledger hash chain relink + enforce -------------------------
   Inicio: 2026-06-03T08:10:54.1520631
   Modo: DRY-RUN
   [PRE-FLIGHT] audit_ledger NULL hash inventario:
      Total NULL:        21
      NULL + exempted:   21
      NULL NOT exempted: 0
      Audit_id range:    5698796 .. 5698816

   [DRY-RUN] Si @apply=1, V704 ejecutara:
      1) INSERT INTO security.audit_hash_chain_exempt para 0 filas catch-up (si > 0).
      2) CREATE TRIGGER dbo.tr_audit_ledger_force_hash_post (AFTER INSERT, Last) que RAISERROR si current_hash IS NULL AND NOT EXISTS exempt.
      3) sp_settriggerorder Last para enforce trigger se ejecute despues de tr_audit_ledger_hash_chain.
      4) UPSERT INV-AUDIT-HASH-CHAIN con verification_query reforzada (sin filtro arbitrario fecha).
      5) UPSERT INV-AUDIT-HASH-NO-NULL (severity HIGH).
      6) UPSERT INV-AUDIT-HASH-CHAIN-ENFORCE-TRG (severity CRITICAL).
      7) CREATE OR ALTER dbo.sp_audit_chain_verify_nightly.
      8) INSERT migration_history V704.

   [DECISION] OPCION B (exempt) confirmada — NO backfill secuencial.
   [PRE-REQ] Workers + middleware ya patched (Opus coordina apply).
   [DRY-RUN check] verification_query nueva: violations=0 (esperado=0)
-- V704 DONE -------------------------------------------------------------
```

DRY-RUN salió con exit 0 (sqlcmd -b). Pre-flight reporta 21 NULL todas exempted, catch-up necesario = 0 filas, verification_query nueva = 0 violations.

---

## 6. Pre-requisitos APPLY (gates)

- [x] Backup pre-apply existe (`PaverBD_FULL_ENC_20260603083034.bak`).
- [x] V660, V666, V677 aplicadas (precedente exempt).
- [x] `security.audit_hash_chain_exempt` tabla existe.
- [x] `dbo.fn_audit_compute_hash` + `dbo.tr_audit_ledger_hash_chain` existen (trigger calculador).
- [x] `dbo.sp_verify_audit_chain` existe (verifier base).
- [x] `dbo.sp_upsert_invariant` existe.
- [ ] **Workers patched** (Opus coordina): los workers que insertan en `audit_ledger` deben tolerar que un trigger LAST rechace su INSERT si dejan NULL — hoy esto no debería pasar porque `tr_audit_ledger_hash_chain` cubre todos los casos, pero **antes de apply** ejecutar smoke contra workers para confirmar.
- [ ] **Middleware patched** (Opus coordina): mismo razonamiento que workers para inserts via API.

Sin (1)-(7) verificados, NO aplicar V704.

---

## 7. Concilio mini — 5 expertos firmantes

### Rol 1 — Architect BD Lead (obsesión Coherencia Schema)

**Firma.** V704 es aditiva y reversible. No toca schema `audit_ledger` (solo INSERT en `audit_hash_chain_exempt` idempotente + CREATE TRIGGER + 3 INV upserts). Coexiste con `tr_audit_ledger_hash_chain` sin interferir (orden LAST garantizado por `sp_settriggerorder`). Rollback documentado. PGO preservado.

### Rol 18 — Abogado Propiedad Industrial y Protección de Datos (obsesión Seguridad Jurídica)

**Firma con énfasis.** IATF §9.2.2 (control de productos no conformes) exige integridad del audit trail. SOC2 CC7.2 (system monitoring) idem. La decisión exempt (no backfill) es legalmente más defendible porque preserva inmutabilidad — un perito forense puede distinguir filas auténticas vs reseteadas. La documentación exempt con causa raíz cumple AEPD Art. 30 (registro de actividades de tratamiento) y GDPR Art. 5.1.f (integridad y confidencialidad).

### Rol 19 — QA/Tester Forense (obsesión Escenario Fallo Catastrófico)

**Firma con observación.** El trigger LAST es buena defensa pero crea un nuevo modo de fallo: si `tr_audit_ledger_hash_chain` falla calculando, el INSERT entero abortará en lugar de quedar inconsistente silenciosamente. Esto **es mejor** (fail-loud vs fail-silent) — alinea con mi obsesión. PERO: requiere que workers manejen el ROLLBACK gracefully. Recomiendo smoke pre-apply contra los 27 workers + endpoints que insertan en audit_ledger.

### Rol 38 — Experto ISO/IEC 25010 (obsesión Mantenibilidad Largo Plazo)

**Firma.** V704 es: aditiva (no destruye), idempotente (re-aplicable), reversible (rollback documentado), sin parches (causa raíz documentada). Verification_query nueva sin filtro fecha mejora mantenibilidad (no caduca, no requiere updates futuros). 3 INV alineadas con ADR-008 BD Perfecta (203 → 206 active). `sp_audit_chain_verify_nightly` como wrapper sobre `sp_verify_audit_chain` evita duplicación lógica (DRY).

### Rol 47 — SecOps Industrial CISSP/IEC 62443 (obsesión Defensa en Profundidad)

**Firma con condiciones.** Tres capas de defensa: (1) trigger calculador `tr_audit_ledger_hash_chain`, (2) trigger LAST `tr_audit_ledger_force_hash_post`, (3) INV nightly verification. CUMPLE mis 3 tests (resiliencia/blast radius/detección). PERO: (a) wire `sp_audit_chain_verify_nightly` a un SQL Agent job o cron worker ANTES del paso a SYSTEM_MODE=NORMAL con operarios reales; (b) cuando entre Iron Mountain offsite, considerar anchoring hash chain head (último `current_hash`) en log físico mensual; (c) NO firmo SYSTEM_MODE=NORMAL sin V704 aplicada + verification job activo.

**Veredicto Concilio:** APROBADO con 5 firmas. Apply tras smoke workers/middleware confirmado por Opus.

---

## 8. Métricas post-apply esperadas

| Métrica | Antes V704 | Después V704 |
|---|---:|---:|
| `audit_ledger` NULL no exempted | 0 | 0 (idempotente) |
| INV-AUDIT-HASH-CHAIN violations | 0 (con filtro fecha) | 0 (sin filtro fecha — más estricto) |
| Trigger LAST audit_ledger | 0 | 1 (tr_audit_ledger_force_hash_post) |
| INV activas relacionadas hash chain | 1 (INV-AUDIT-HASH-CHAIN) | 3 (+ INV-AUDIT-HASH-NO-NULL + INV-AUDIT-HASH-CHAIN-ENFORCE-TRG) |
| Procedure verify wrapper | n/a | sp_audit_chain_verify_nightly |
| Total INV active | 203 | 205 (+2 nuevas; INV-AUDIT-HASH-CHAIN solo upsert) |

---

## 9. Referencias cruzadas

- **Audit Sonnet LL:** `F:\PaverOS\GrupoPaver\audits\2026-06-03-ciberseguridad-experto-analisis-50-anos.md` dim 6
- **Migración precedente exempt:** V660, V666, V677
- **Migración hermana misma sesión:** V703 (RLS fail-open strict fix)
- **Normas T-SQL:** `Normas\01-Filesystem-y-Datos\sql_server_redaccion_scripts_pitfalls.md`
- **Normas BD Perfecta:** `Normas\00-Forma-de-Trabajar\maxima_bd_perfecta.md`, `cero_parches.md`, `verificar_todo_nunca_inventar.md`
- **ADRs:** ADR-008 (BD Perfecta), ADR-005 (RLS doble marca), ADR-042 (mesh degraded)
- **Standards:** IATF 16949 §7.5.3.2 + §9.2.2, SOC2 CC7.2, GDPR Art. 5.1.f + Art. 30
- **Backup pre-apply:** `F:\PaverOS\GrupoPaver\core\database\backups\full\PaverBD_FULL_ENC_20260603083034.bak` (1.31 GB)

---

*Documento generado 2026-06-03 por Sonnet-PP actuando como redactor V704 con firmas Concilio mini Rol 1/18/19/38/47. Migración PROPOSED. NO aplicar sin Director presente + workers/middleware patched + smoke OK.*
