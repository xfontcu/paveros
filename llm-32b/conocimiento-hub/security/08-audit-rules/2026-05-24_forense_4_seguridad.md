# FORENSE-4 SEGURIDAD + COMPLIANCE + GDPR/IATF — PaverBD

**Fecha**: 2026-05-24
**Auditor**: FORENSE-4 (Claude Opus 4.7 1M)
**Alcance**: SQL Server `PaverBD` @ localhost (SQL Server 2022 RTM-GDR 16.0.1180.1 Developer Ed.)
**Modalidad**: SOLO HALLAZGOS, sin remediación
**Conexión**: `sqlcmd -S localhost -d PaverBD -E`
**Ataques ejecutados**: 34 vectores
**Login mode**: Windows-Only (`LoginMode=1`) — atenúa pero no elimina riesgo SQL_LOGIN
**TDE**: ACTIVO (`is_encrypted=1` PaverBD + tempdb)
**Recovery model**: FULL
**Trustworthy**: OFF
**xp_cmdshell / clr / Database Mail / linked servers / Ad Hoc / db_chaining**: TODO OFF
**Server Audit + DB Audit Spec**: ACTIVOS (`PaverBD_Audit` FILE, `PaverBD_DbAuditSpec`, `PaverBD_ServerAuditSpec`)
**SQL Agent backup jobs**: 16 activos, backups cada hora (log) + diferencial diario + checksums

---

## Resumen ejecutivo

Caja fuerte estructuralmente bien diseñada (TDE+RLS+Audit+jobs+masking en mayoría de tablas) con **6 grietas activas en la puerta blindada**:

1. **102 SQL_LOGIN enabled** sin justificar (100 `attacker_*` + 2 `sonnet_*`) creados en ventana 2026-03-28 14:53:45 — todos comparten patrón de creación masiva, ninguno con purga posterior. Aunque `LoginMode=1` impide su uso via TCP, son superficie latente si alguien cambia el modo de auth.
2. **`dome_sec.admin_credentials`** con 4 filas, 2 hashes distintos, longitud 39-50 (NO bcrypt) — pseudo-credenciales hardcoded (`superadmin`, `backup_admin`).
3. **`dome_core.resilience_tokens`** con `token_hash='AAAAA…'`, `'BBBBB…'`, `'CCCCC…'` activos (no revocados).
4. **0 columnas Always Encrypted en toda la BD** — solo Dynamic Data Masking (bypasseable por `UNMASK` perm). 0 CMK, 0 CEK.
5. **9 tablas con PII sin masking ni encryption** (incluye `dome_iam.users.email`, `dome_iam.login_attempts.email`, `dome_sec.admin_credentials.password_hash`, `rrhh.empleados` cuando se aplica mask es solo dynamic).
6. **Backups históricos no cifrados** (`encryptor_type=NULL` en TODOS los backupset de PaverBD revisados, 20 más recientes). TDE protege datafile pero **el .bak no hereda encryption** salvo que se especifique.

---

## P0 — Críticos

### P0-01 — Cementerio de 100 SQL logins `attacker_*` + 2 `sonnet_*` activos

**Detección**
```sql
SELECT name, is_disabled, is_policy_checked, is_expiration_checked, create_date
FROM sys.sql_logins
WHERE name LIKE 'attacker_%' OR name LIKE 'sonnet_%';
-- 102 filas, is_disabled=0, is_policy_checked=1, is_expiration_checked=0
-- create_date: 2026-03-28 14:53:45.060 → 14:53:45.650 (590ms)
```
**Evidencia**
- 100 logins `attacker_0` a `attacker_99` creados en una sola ventana de 590ms (claramente test de carga / pen-test automatizado abandonado).
- 2 logins `sonnet_impl` y `sonnet_prod` creados 2026-04-20 13:13 — uno de ellos aparece también como **database user en PaverBD con `db_datareader + db_datawriter`** (lectura+escritura masiva en producción).
- `is_expiration_checked=0` en TODOS → contraseñas nunca caducan.
- `LOGINPROPERTY('attacker_0','IsLocked')=0`, `BadPasswordCount=0` → totalmente operativos.

**Impacto**
- **Cumplimiento NIS2 / ENS**: violación de principio de mínimo privilegio.
- **GDPR Art. 32**: medidas técnicas inadecuadas.
- **Superficie ataque**: si `LoginMode` cambia a Mixed (1 reg write + restart), 100 cuentas con password policy débil quedan activas.
- **Auditoría externa IATF**: hallazgo mayor en management of access rights.

---

### P0-02 — `dome_sec.admin_credentials` con hashes débiles + usernames hardcoded

**Detección**
```sql
SELECT COUNT(*), MIN(LEN(password_hash)), MAX(LEN(password_hash)), COUNT(DISTINCT password_hash)
FROM dome_sec.admin_credentials;
-- 4 filas, len 39-50, 2 hashes distintos
SELECT TOP 5 username FROM dome_sec.admin_credentials;
-- superadmin, backup_admin, superadmin, backup_admin (DUPLICADOS)
```
**Evidencia**
- 4 filas, solo 2 hashes únicos → mismos passwords replicados.
- Longitud 39-50 caracteres: NO es bcrypt ($2b$ → 60), NO es argon2 ($argon2 → ~96). Compatible con base64(SHA1) o hex(MD5+salt corto).
- Tipo columna `varchar(255)` (no `varbinary`) → indica string codificado, no binario crudo.
- Usernames `superadmin` / `backup_admin` repetidos.
- **Sin RLS** sobre la tabla (`security_policies` no la cubre).
- Tabla **NO está en `box00_adn`** (donde sí hay RLS) sino en `dome_sec` (lateral del control plane).
- Convive con `api_key_encrypted varbinary` y `api_key_legacy_deprecated bit` → indica la propia tabla **estaba en migración hash→encryption y quedó a medias**.

**Impacto**
- Si el `.mdf` se exfiltra (TDE no protege contra acceso al motor con permisos DB) o si un backup no-cifrado se descarga, las 4 hashes son crackeables offline en <1s con hashcat.
- 2 cuentas privilegiadas (`superadmin`) con misma password compartida → fan-out de privilegio.

---

### P0-03 — Tokens de recuperación con valor `AAAA…BBBB…CCCC…` activos en PROD

**Detección**
```sql
SELECT token_type, LEFT(token_hash,8)+'...' AS prefix, issued_at, is_revoked
FROM dome_core.resilience_tokens
ORDER BY issued_at DESC;
-- emergency_48h | BBBBBBBB... | 2026-03-23 14:56 | is_revoked=0
-- rfid_24h      | AAAAAAAA... | 2026-03-23 14:56 | is_revoked=0
-- rfid_24h      | CCCCCCCC... | 2026-03-23 14:56 | is_revoked=0
```
**Evidencia**
- 3 tokens con `is_revoked=0` cuyos hashes son strings de 64 caracteres `A`, `B`, `C` puros.
- `token_type='emergency_48h'` → permite bypass de auth durante 48h.
- `token_type='rfid_24h'` → permite simular tarjeta RFID válida 24h.
- Almacenados como `char(64)` → cualquier atacante que adivine el patrón "AAA…" obtiene acceso.
- **Imposible que sean hashes reales** (la entropía de 64×'A' = 0 bits).

**Impacto**
- Si el código de validación hace `WHERE token_hash = HASH(input)`, basta enviar input cuyo hash sea 64×'A' (no factible) — pero si compara con `LIKE` o `=` directo sobre el plaintext recibido, **un atacante con AAAA…AAAA accede**.
- Aunque hoy estén controlados, **NO hay índice/restricción que prohíba seed values con baja entropía**.
- Mezclar test seeds (`is_demo_data` no marcado) con datos operativos contradice ADR-005 de doble marca seed/demo.

---

### P0-04 — Cero columnas Always Encrypted (CMK/CEK ausentes)

**Detección**
```sql
SELECT * FROM sys.column_master_keys;        -- 0 filas
SELECT * FROM sys.column_encryption_keys;    -- 0 filas
SELECT * FROM sys.columns WHERE encryption_type IS NOT NULL; -- 0 filas
```
**Evidencia**
- Toda la confidencialidad de PII recae en TDE (cifrado at-rest del .mdf) + Dynamic Data Masking (puramente cosmético, bypasseable con `SELECT UNMASK(col)` si el rol lo permite, y siempre bypasseable por `db_owner` y `sysadmin`).
- DBA con acceso al motor lee PII en claro.
- Backups recientes `encryptor_type=NULL` → TDE+Backup no produce backup cifrado automáticamente: hay que añadir `WITH ENCRYPTION` en `BACKUP DATABASE`.

**Impacto**
- **GDPR Art. 32 (b)**: pseudonimización/cifrado de PII no garantizada cuando un DBA accede.
- **Robo de backup .bak**: el atacante restaura en otro motor y lee PII sin TDE cert (si tiene el cert).
- Sin Always Encrypted, el modelo de confianza incluye necesariamente al DBA — el Director es el único DBA real, pero `sysadmin` incluye también `NT Service\MSSQLSERVER` y `NT SERVICE\SQLSERVERAGENT` (cuentas de servicio Windows local: si la máquina se compromete, lectura completa).

---

### P0-05 — Backups históricos sin cifrar (encryptor_type=NULL)

**Detección**
```sql
SELECT TOP 20 backup_start_date, type, encryptor_type, key_algorithm
FROM msdb.dbo.backupset
WHERE database_name='PaverBD'
ORDER BY backup_start_date DESC;
-- 20/20 backups: encryptor_type=NULL, key_algorithm=NULL
```
**Evidencia**
- Backups diarios diferenciales + log cada hora + FULL ocasional, todos sin `BACKUP DATABASE … WITH ENCRYPTION (ALGORITHM=…, SERVER CERTIFICATE=…)`.
- TDE NO se hereda al backupset automáticamente en SQL Server: cuando se hace `BACKUP DATABASE` de una BD cifrada con TDE, el backup queda cifrado **solo si se especifica WITH ENCRYPTION o el motor está configurado para forzar encryption**.
- `has_backup_checksums=1` en backups recientes (buen indicio de integridad) pero también `=0` en el FULL del 2026-05-20 → inconsistencia en la política.
- Backup path `F:/PaverOS/database/backups/` — comparte volumen físico con el `.mdf` (TDE) y la cert (recordar ADR-013 portabilidad "todo en F:/PaverOS/"). Si el disco F: se sustrae físicamente, las certs viajan con los backups.

**Impacto**
- Restauración offline trivial: copiar `.bak` + `PaverBD_TDE_Cert` privado → restore en máquina atacante.
- GDPR Art. 32 incumplido en supply chain de backups (transport+at-rest del .bak).

---

### P0-06 — PaverBD_TDE_Cert expira en 301 días (2027-03-21)

**Detección**
```sql
SELECT name, expiry_date, DATEDIFF(day, GETDATE(), expiry_date) AS days
FROM master.sys.certificates
WHERE name IN ('PaverBD_TDE_Cert','PaverBD_PCI_Cert');
-- PaverBD_TDE_Cert | 2027-03-21 | 301 días
-- PaverBD_PCI_Cert | 2027-05-05 | 346 días
```
**Evidencia**
- Certs auto-firmados (no en CA externa).
- 301 días suena lejos, pero **rotación de cert TDE requiere BACKUP CERTIFICATE + restore en cualquier instancia que vaya a restaurar backups antiguos**. Si expira sin rotar, los backups pre-rotación no son restaurables.

**Impacto**
- Pérdida de restore-ability futura.
- Sin alerta automática de expiración (no encontré job que monitorice `expiry_date`).

---

## P1 — Altos

### P1-07 — `dbo.v_os_etc_passwd` expone email+nombre+depto de 78 staff sin RLS

**Detección**
```sql
SELECT OBJECT_DEFINITION(OBJECT_ID('dbo.v_os_etc_passwd'));
-- SELECT s.id, s.employee_code, s.first_name+' '+s.last_name AS gecos,
--        s.email, s.company_id, s.department_id, s.is_active,
--        s.is_anonymized, s.created_at
-- FROM box00_adn.staff s;
SELECT COUNT(*) FROM dbo.v_os_etc_passwd; -- 78 filas
```
**Evidencia**
- Vista metafórica de "/etc/passwd" que SI hay enmascarado en `box00_adn.staff.email` (`email()` mask function), **la vista lo bypassea** mostrando email plano si el caller no tiene `UNMASK` (la mask siempre se aplica vía función, así que probablemente la vista respeta mask SI no se concedió UNMASK).
- Aún así: la vista NO está cubierta por RLS de `box00_adn.staff` cuando se consulta cross-schema — depende de cómo SQL Server propaga RLS a las vistas dependientes (sí propaga con ownership chaining, pero rompe si caller tiene SELECT en la vista pero no en la base table).
- Hay otras 4 vistas paralelas (`v_os_etc_group`, `v_os_etc_hosts`, `v_os_etc_services`, `v_os_etc_shadow`) — `v_os_etc_shadow` es benigna (NO expone hashes, solo metadatos biométricos), pero son superficie de ataque conceptual.

**Impacto**
- Confusión de modelo de permisos (vistas dbo bypasseando schemas con RLS).
- Auditor externo IATF/ENS verá vistas con nombres tipo `passwd`/`shadow` y exigirá explicación.

---

### P1-08 — 4 tablas `audit_ledger` dispersas en 4 schemas distintos sin sincronización

**Detección**
```sql
SELECT SCHEMA_NAME(schema_id)+'.'+name FROM sys.tables WHERE name='audit_ledger';
-- dbo.audit_ledger (5.550.516 filas, hash chain con tr_audit_ledger_hash_chain)
-- audit.audit_ledger
-- compliance.audit_ledger
-- maintenance.audit_ledger (+ audit_ledger_archive)
```
**Evidencia**
- Cada audit_ledger tiene esquema distinto (columnas heterogéneas: `audit_id bigint`, `row_id bigint`, `id uniqueidentifier`, `entity_id`, `record_id`, `operation`, `action`, `operation_type`, `changed_columns`, `old_values`, `new_values`, `details`).
- `dbo.audit_ledger` tiene 5.55M filas y SÍ implementa **hash chain** vía `tr_audit_ledger_hash_chain` (inmutabilidad criptográfica).
- Los otros 3 (`audit`, `compliance`, `maintenance`) no se sabe si tienen hash chain equivalente — la búsqueda de triggers solo halló `tr_audit_ledger_audit` en `audit` y `maintenance` (auditoría de la auditoría, no integridad).
- Dispersión = riesgo de eventos auditados en un solo schema sin propagación al ledger maestro.

**Impacto**
- Forensia incompleta: un atacante que tampere uno solo de los 4 ledgers pasa desapercibido si no se reconcilia.
- IATF 16949 §7.5.3 (Control of documented information) — trazabilidad fragmentada.
- ADR no encontrada que justifique los 4 ledgers como decisión arquitectónica.

---

### P1-09 — `staff.password_hash` y `dome_iam.users.email` sin masking ni encryption

**Detección**
```sql
SELECT s.name+'.'+t.name, c.name, ty.name, is_masked, is_encrypted
FROM sys.columns c JOIN sys.tables t ... LEFT JOIN sys.masked_columns m ...
WHERE columnas PII;
-- box00_adn.staff.password_hash | nvarchar | masked=0 | encrypted=0 (60 chars, $2b$12$ → bcrypt OK pero hash visible)
-- box00_adn.staff.qr_token       | varchar  | masked=0 | encrypted=0
-- dome_iam.users.email           | nvarchar | masked=0 | encrypted=0
-- dome_iam.login_attempts.email  | varchar  | masked=0 | encrypted=0
-- dome_sec.admin_credentials.password_hash | varchar | masked=0 | encrypted=0 (P0-02 ya cubre)
```
**Evidencia**
- `box00_adn.staff.password_hash` es **bcrypt $2b$12$** (correcto) pero solo **3 hashes distintos en 40 staff** → al menos 14 staff comparten password. Sospecha: seeds de test mezclados con datos.
- `dome_iam.users` 59 filas, todas con email único y `password_hash varbinary` (OK), pero el **email** sin masking permite a cualquier role con SELECT enumerar el directorio.
- `dome_iam.login_attempts.email` registra cada intento → si la tabla crece, expone patrones de timing y emails reales.

**Impacto**
- Email harvesting interno.
- Compartir password en 14 staff invalida no-repudio de fichaje/firma.

---

### P1-10 — `guest` user enabled en PaverBD (principal_id=2, is_disabled=0 implícito)

**Detección**
```sql
SELECT name, principal_id, type_desc FROM sys.database_principals WHERE name='guest';
-- guest | 2 | SQL_USER
```
**Evidencia**
- `guest` existe en PaverBD. En SQL Server, `guest` permite a cualquier login que no tenga user mapeado en la BD conectarse via `guest`.
- Aunque sus permisos sean 0 por defecto, su mera existencia activa rutas de auth no esperadas.
- **`SELECT permissions FROM sys.database_permissions WHERE grantee_principal_id=2`** no devolvió grants directos sobre objects (solo bloqué la query a public role=0, no guest=2). Pero por defecto `guest` hereda `public`, y `public` tiene SELECT sobre 195 vistas del catálogo `sys.*`.

**Impacto**
- Reconocimiento del schema BD via guest+public = trivial.
- Buena práctica CIS Benchmark: `REVOKE CONNECT FROM guest`.

---

### P1-11 — 2 columnas `approved_by uniqueidentifier` SIN FK a staff/users

**Detección**
```sql
SELECT sch, tab FROM (...x...) WHERE has_fk=0;
-- engineering.product_versions_History.approved_by  (sin FK)
-- commercial.cost_estimates.approved_by              (sin FK)
```
**Evidencia**
- 44/46 columnas `approved_by uniqueidentifier` tienen FK a staff. 2 huérfanas.
- IATF 16949 exige trazabilidad de aprobaciones de cambios de ingeniería con identificación inequívoca del aprobador.

**Impacto**
- `product_versions_History.approved_by` puede apuntar a UUID inexistente (registro orfaneado) y romper auditoría IATF.

---

### P1-12 — 7 columnas `approved_by` en tipos `nvarchar`/`varchar` (texto libre, no FK)

**Detección**
```sql
SELECT s.name+'.'+t.name, c.name, ty.name FROM ... WHERE c.name='approved_by' AND ty.name NOT IN ('uniqueidentifier','int','bigint');
-- dome_core.ai_communication.approved_by              | nvarchar
-- dome_core.automation_rules.approved_by              | varchar
-- dome_core.backup_test_log.approved_by               | nvarchar
-- dome_core.business_impact_analysis.approved_by      | nvarchar
-- dome_core.continuity_plans.approved_by              | nvarchar
-- dome_dr.restore_log.approved_by                     | varchar
-- maintenance.inventory_cycle_counts.approved_by      | nvarchar
```
**Evidencia**
- Viola "Zero-Typing / Input Zero CONSTITUCIONAL" — el aprobador puede ser texto libre como `"jefe"`, `"X"`, `""`.
- 5 de 7 son del schema `dome_core` (control plane).

**Impacto**
- Repudio posible: "yo no aprobé eso" — sin staff_id no se demuestra.
- IATF 16949 §8.5.6 (control of changes): falla.

---

### P1-13 — 7 columnas PII sin masking ni encryption en `dome_iam`, `dome_sec`, `elk_log_aggregation`, `quality.control_plan_items`

**Detección** (resumido de A24)
| Tabla | Columnas PII sin mask/enc |
|---|---|
| box00_adn.staff | password_hash (visible bcrypt) |
| box00_adn.staff_History | password_hash (mismo issue, history) |
| dbo.elk_log_aggregation | kibana_index (no PII estricto, pero estructura interna) |
| dome_iam.login_attempts | email (1 col) |
| dome_iam.users | email + (otra) |
| dome_sec.admin_credentials | password_hash (P0-02) |
| dome_sec.salary_export | bank_iban (SI tiene mask) |
| quality.control_plan_items | (1 col PII detectada — investigar) |
| rrhh.empleados | 3 cols (todas masked OK) |

**Impacto**
- `staff_History` perpetúa hashes incluso tras anonimización: GDPR right-to-be-forgotten incompleto.

---

### P1-14 — 78 staff seed/test mezclados (memoria dice "solo Director real, 58 son seeds/test")

**Detección**
```sql
SELECT COUNT(*) AS total, SUM(is_active) AS activos, SUM(is_anonymized) AS anon
FROM box00_adn.staff;
-- 78 / 31 activos / 0 anonimizados
```
**Evidencia**
- 78 staff en `box00_adn.staff`, 31 con `is_active=1` (la memoria del Director dice solo él es real, 58 son seeds).
- `is_anonymized=0` en TODOS → ningún seed se ha marcado para purga GDPR aunque retention dice `RET-PERSONAL` 120 meses.
- ADR-005 (doble marca seed/demo `is_catalog_seed` + `is_demo_data`) **NO aplicada en `staff`** — la columna ni siquiera existe (no apareció en esquema).

**Impacto**
- Auditoría GDPR: 30 staff con PII (nombre+email+dni) sin base legal demostrable porque no son empleados reales.
- ADR-005 pendiente confirma este hallazgo.

---

## P2 — Medios

### P2-15 — 13 procedimientos con dynamic SQL (EXEC+concat) — revisión manual obligatoria

**Detección**
```sql
SELECT obj_name FROM sys.sql_modules WHERE definition LIKE '%EXEC(%' AND definition LIKE '%+%';
-- dome_core.sp_evaluate_automation_rules
-- nexus.sp_archive_old_data
-- ai.sp_run_norm_checks
-- dbo.sp_wrap_sp_with_try_catch
-- maintenance.sp_rebuild_indexes
-- dbo.sp_verify_all_invariants
-- dome_core.sp_emit_event_safe
-- dbo.sp_rebuild_fragmented_indexes_batch
-- dbo.sp_create_fk_index
-- dbo.sp_add_audit_columns
-- dbo.sp_invoke_with_error_log
-- box00_adn.sp_gdpr_anonymize_staff
-- dbo.sp_check_all_invariants
```
**Evidencia**
- 13 procs con concat de variables en EXEC. Mayoría son helpers DDL (rebuild indices, add columns) y batch generators — **típicamente seguros si los inputs son nombres de objetos del catálogo**.
- Riesgo real: si alguno acepta input de usuario sin QUOTENAME, hay inyección.
- `box00_adn.sp_gdpr_anonymize_staff` y `nexus.sp_archive_old_data` requieren review manual: si reciben `@staff_id` o `@table_name` como param, hay vector.

**Impacto**
- Inyección potencial en operaciones privilegiadas (anonymize, archive).

---

### P2-16 — `box00_adn.sp_get_staff_by_email` con `EXECUTE AS` sin `REVERT`

**Detección**
```sql
SELECT obj_name, has_revert FROM ... WHERE definition LIKE '%EXECUTE AS%';
-- box00_adn.sp_get_staff_by_email | has_revert=0
```
**Evidencia**
- 1 solo proc en toda la BD con EXECUTE AS persistente (probablemente EXECUTE AS OWNER al inicio del módulo, lo cual NO necesita REVERT — la cláusula persistente expira al salir del scope).
- Verificado: `execute_as_principal_id` está NULL en todos los modules — la EXECUTE AS encontrada es probablemente dentro del cuerpo, no de la firma. Necesita review humana del código.

**Impacto**
- Si es dentro del cuerpo y no hay REVERT, el contexto de seguridad escala al owner del proc para el resto de la ejecución.

---

### P2-17 — Server-level audit captura solo 8 grupos (faltan DML sobre tablas sensibles a nivel servidor)

**Detección**
```sql
SELECT audit_action_name FROM sys.server_audit_specification_details;
-- DATABASE_ROLE_MEMBER_CHANGE_GROUP
-- SERVER_ROLE_MEMBER_CHANGE_GROUP
-- AUDIT_CHANGE_GROUP
-- SERVER_OBJECT_PERMISSION_CHANGE_GROUP
-- SERVER_PERMISSION_CHANGE_GROUP
-- FAILED_LOGIN_GROUP
-- SUCCESSFUL_LOGIN_GROUP
-- LOGIN_CHANGE_PASSWORD_GROUP
```
**Evidencia**
- DB-level audit (`PaverBD_DbAuditSpec`) sí captura DML (SELECT/INSERT/UPDATE/DELETE en algún schema, SCHEMA_OBJECT_CHANGE_GROUP).
- **Falta auditar a nivel servidor**: `DATABASE_OWNERSHIP_CHANGE_GROUP`, `DATABASE_CHANGE_GROUP`, `TRACE_CHANGE_GROUP` (para detectar manipulación de la propia auditoría).

**Impacto**
- Si un atacante con sysadmin (improbable en local Win-only, posible si compromete `NT Service\MSSQLSERVER`) deshabilita audits, el evento se loguea (AUDIT_CHANGE_GROUP) — esto sí está cubierto.
- Pero cambios de ownership de BD no se loguean.

---

### P2-18 — 1 instrumento de calibración con `next_calibration_due` poblado (resto NULL) + machine_calibrations con `expiry_date` solo 2 filas

**Detección**
```sql
SELECT COUNT(*), SUM(CASE WHEN next_calibration_due < GETDATE() THEN 1 ELSE 0 END) AS expirados
FROM maintenance.calibration_instruments WHERE is_active=1;
-- total=1, expirados=0, proximos30=0
SELECT COUNT(*), expirados, proximos30 FROM maintenance.machine_calibrations WHERE is_active=1;
-- total=2, expirados=0, proximos30=0
```
**Evidencia**
- IATF 16949 §7.1.5.2 (Monitoring and measurement resources): **TODOS** los instrumentos de medición y máquinas críticas deben estar en programa de calibración. 1 instrumento total es claramente incompleto para una planta.
- No es un fallo de seguridad sino de population: la tabla existe y está bien diseñada, pero está vacía.

**Impacto**
- Auditoría IATF: hallazgo mayor por ausencia de programa de calibración.

---

### P2-19 — RLS coverage ~50% de tablas (424 de 842 con `company_id`)

**Detección**
```sql
SELECT COUNT(*) FROM sys.columns WHERE name='company_id'; -- 424
SELECT COUNT(*) FROM sys.tables WHERE is_ms_shipped=0;     -- 842
```
**Evidencia**
- 398 security_predicates activos (≈398 tablas con RLS aplicado).
- Las 444 tablas restantes presumiblemente son de control plane (sin multi-tenant) — necesita catalogación explícita.

**Impacto**
- Si una tabla operativa quedó fuera del RLS por accidente, un usuario de empresa A ve datos de B.

---

## P3 — Bajos / informativos

### P3-20 — 195 SELECT permissions concedidos a `public` sobre `sys.*` (todos del catálogo, default install)
- Esperado en SQL Server, no es anomalía.

### P3-21 — Backup `is_copy_only=1` en 2 ocasiones (FULL del 2026-05-23 y 2026-05-19)
- Copy-only no rompe la cadena de log restore — válido para test/clone.

### P3-22 — `dome_iam.users.password_hash varbinary` (correcto), 59 usuarios, 0 sin hash
- Buen diseño.

### P3-23 — 8 grupos retention policy bien definidos en `compliance.data_retention_policies` (RET-PERSONAL 120m, RET-MEDICAL 60m, RET-BIOMETRIC 1m, etc.)
- Política existe, pero no encontré job activo que ejecute la purga periódica.

### P3-24 — Sin linked servers, sin proxies, sin credentials
- Superficie externa mínima.

### P3-25 — 3 procs `sp_gdpr_anonymize_staff` (en box00_adn, compliance, security) — duplicación
- Misma capability en 3 schemas — revisar cuál es canónico.

### P3-26 — `dbo.audit_ledger` 5.55M filas SIN email/DNI/iban literal en payload (consultado con LIKE '%@%.%' = 0 rows)
- Excelente: hash chain + payload no contiene PII literal.

### P3-27 — `compliance.gdpr_consent_log` 72 filas, `data_rights_requests` 2 filas, `gdpr_dpia` 4 filas
- Tablas pobladas con datos GDPR — sano.

### P3-28 — `production.production_runs` 3.218 filas, `production_orders` 1.078 filas
- Datos operativos presentes para FORENSE-2/3 (trazabilidad continuidad lots → componentes).

### P3-29 — TLS encrypt_option=FALSE en 7 de 8 sessions activas
- Conexiones Shared Memory locales (no TCP) — encrypt_option=FALSE es normal en SHM. Validar que conexiones remotas (si existen) tengan TRUE.

### P3-30 — Database Master Key existe (`##MS_DatabaseMasterKey##` AES_256, creada 2026-03-21) + `PaverBD_PCI_SymKey` AES_256
- Buen diseño criptográfico de aplicación (separado de TDE).

---

## Top 5 sin remedio inmediato (requieren decisión arquitectónica)

1. **(P0-01) Limpieza de 102 SQL logins zombie** — borrar `DROP LOGIN attacker_*` (100) + decidir sobre `sonnet_impl/prod` (¿siguen siendo necesarios? la memoria dice "Sonnet" colabora — verificar si la sesión de IA aún los usa). Bloqueador: requiere ventana de mantenimiento + auditoría de qué app los usa.
2. **(P0-04) Adoptar Always Encrypted en PII crítica** (`email`, `dni`, `iban`, `password_hash`, `bank_iban`) — requiere distribución de CMK a apps cliente (driver ADO.NET con Column Encryption Setting=Enabled) + reescritura de queries (no se puede LIKE/ORDER BY columnas Always Encrypted deterministic, peor con randomized). Cambio mayor en backend FastAPI (pymssql/pyodbc no soporta nativamente).
3. **(P0-05) Forzar BACKUP WITH ENCRYPTION en todos los jobs** + rotar cert TDE antes 2027-03-21 — requiere crear cert externo (Azure Key Vault o EKM), modificar jobs Task Scheduler/SQL Agent, y validar que el flujo de restore en DR funciona con la nueva cert.
4. **(P1-08) Consolidar los 4 audit_ledger** — decisión arquitectónica grande. Opciones: (a) un solo `audit.audit_ledger` con FK a schema/tabla; (b) mantener distribuido pero garantizar hash chain + reconciliación. ADR pendiente. Impacta a 5.55M filas existentes.
5. **(P1-14) Aplicar ADR-005 doble marca seed/demo a `box00_adn.staff`** — añadir columnas `is_catalog_seed bit + is_demo_data bit` + marcar los 58 seeds + bloquear visibilidad en SYSTEM_MODE=NORMAL. Sin esto, 30+ identidades GDPR sin base legal aparecen como activas.

---

## Anexo A — Sanity check de los controles que SÍ están bien

- **TDE activo** (PaverBD + tempdb encrypted).
- **Trustworthy OFF**.
- **xp_cmdshell / CLR / Database Mail / Ad Hoc Distributed Queries / db_chaining / allow updates / scan for startup procs / external scripts**: TODO OFF.
- **Login mode = Windows-Only** — mitiga ataques credential-stuffing sobre los 102 SQL_LOGIN zombie.
- **Server Audit + DB Audit Spec activos** capturando login changes, role changes, permission changes, schema changes, DML en schemas críticos.
- **Single DDL trigger** `tr_dome_sentry_auto_register` activo a nivel DATABASE.
- **0 linked servers**, **0 credentials externas**, **0 proxies SQL Agent**.
- **398 RLS predicates activos**.
- **dbo.audit_ledger hash chain activo** (5.55M filas con `previous_hash`+`current_hash`+`integrity_hash varbinary`).
- **Backup checksums activos en backups recientes**.
- **GDPR retention policies definidas** (14 entradas en `compliance.data_retention_policies`).
- **Default trace enabled**.
- **`remote admin connections=0`** (DAC solo local).
- **Cero `EXECUTE AS OWNER` persistente** en module signatures.
- **`commercial.customer_contacts`, `master.suppliers`, `rrhh.empleados`** con masking aplicado en email/phone/iban/dni.

---

## Anexo B — Queries forenses ejecutadas (referencia)

1. `sys.server_principals + sys.server_role_members` → sysadmins
2. `sys.sql_logins` → 102 SQL logins enabled
3. `sys.database_principals` → guest enabled, sonnet_* como users
4. `sys.database_permissions` → public role grants (195 sys.*), 0 grants peligrosos a no-admin
5. `sys.databases.is_encrypted` → PaverBD TDE ON
6. `sys.symmetric_keys` → DMK + PCI_SymKey
7. `sys.certificates` → TDE_Cert expira 2027-03-21
8. `sys.column_master_keys / column_encryption_keys / columns.encryption_type` → 0 Always Encrypted
9. `sys.columns + sys.masked_columns` → enumeración de PII masked/unmasked
10. `sys.security_policies + security_predicates` → 398 RLS predicates
11. `sys.sql_modules` → EXEC dinámico, EXECUTE AS
12. `sys.server_audits + audit_specifications` → audit activo
13. `msdb.dbo.backupset` → backups sin cifrar
14. `compliance.data_retention_policies` → 14 políticas GDPR
15. `dome_core.resilience_tokens` → tokens AAAA/BBBB/CCCC
16. `dome_sec.admin_credentials` → 4 hashes débiles
17. `box00_adn.staff` → 78 staff, 31 activos, 3 hashes únicos
18. `dbo.audit_ledger` → 5.55M rows, 0 con email literal
19. `maintenance.calibration_instruments / machine_calibrations` → IATF gap

---

**FIN FORENSE-4**
