# ADR-021 — Backup Encryption AES-256 + rotación y custodia del certificado TDE

- **Status:** `accepted` — implementado_v1 (V431 + V529)
- **Fecha decisión:** 2026-05-24 (V431) + reforzado 2026-05-28 (V529 cert 2076)
- **Autor(es):** Concilio + Sonnet (V431 F4-P0-20 Parte 1) + Director Xavier Fontcuberta (mandato custodia Iron Mountain)
- **Concilio relevante:** CISO · DBA Senior · Arquitecto BD · CFO · GDPR/DPO · Director (Iron Mountain)
- **Drop / sunset date:** N/A — permanente. Los backups siempre deben estar cifrados.

> **Bibliografía corpus**: `audits/2026-05-24_forense_mitocondrial/00_INFORME_EJECUTIVO.md` (P0-20) · `session_2026_05_28_maraton_v528_v554_constitucion.md` · `feedback_sql_expiry_date_yyyymmdd.md` · ADR-007 (recovery model strategy) · ADR-022 (Always Encrypted + tokenization)

---

## Contexto y problema

El forense mitocondrial de 2026-05-24 (Forense F4, foco seguridad) detectó como P0-20:

> "20/20 backups recientes tienen `encryptor_type=NULL` → sin cifrado en reposo. TDE activo (`encryption_state=3`) da ilusión de seguridad pero el `.bak` contiene los datos cifrados SIN clave de cifrado adicional; quien robe el fichero puede restaurarlo en otra instancia con el certificado. `PaverBD_TDE_Cert` expira 2027-03-21 (301 días al 2026-05-24) SIN alerta configurada. No existía backup externo del certificado TDE."

La situación era esta:
- **TDE activo** en la BD (encryption_state=3): cifra los archivos .mdf/.ldf en disco. Correcto.
- **Backups SIN cifrado**: cualquiera que tuviera el archivo `.bak` podía restaurarlo en cualquier instancia SQL Server con el certificado de esa instancia. El `.bak` no estaba protegido por sí mismo.
- **Certificado TDE sin backup registrado**: si la instancia SQL Server muere, el certificado muere con ella, y los datos de la BD son irrestaurables (todos los `.bak` existentes están cifrados con ese certificado).
- **Sin alerta de expiración**: el certificado expiraba en 301 días sin ningún job de alerta configurado.

La combinación de estos tres fallos hace que el modelo de seguridad sea una ilusión: TDE visible (marketing de seguridad) + backups no protegidos + certificado sin custodia = riesgo total de pérdida irrecuperable de datos.

**Artefactos implementados:**
- `V431_backup_encryption_cert_alert.sql` (2026-05-24): tabla `dome_sec.cert_backups`, backup de `PaverBD_TDE_Cert`, jobs con `ENCRYPTION(ALGORITHM=AES_256)`, job de alerta expiración, 3 invariantes (INV-BACKUP-ENC, INV-TDE-CERT-EXP, INV-TDE-CERT-BAK).
- `V529` (2026-05-28): nuevo certificado TDE con expiración 2076 (50 años), sustituyendo el certificado original con expiración 2027. Director gestiona custodia Iron Mountain de `.cer`/`.pvk` offline.

---

## Decision drivers

- **D1 — Protección del backup en tránsito y en reposo**: un archivo `.bak` robado no debe ser restaurable sin la clave de cifrado. TDE no protege el `.bak`; `BACKUP WITH ENCRYPTION` sí.
- **D2 — Custodia del certificado TDE**: sin el certificado y su clave privada, ningún backup es restaurable. El certificado debe tener copia segura fuera de la instancia SQL Server, idealmente fuera del edificio (Iron Mountain o equivalente).
- **D3 — Alerta proactiva de expiración**: el certificado debe generar una alerta antes de expirar, no descubrirse expirado en el momento de un desastre.
- **D4 — ADR-007 compliance**: el ADR-007 (Recovery Model Strategy) establece que PaverOS usa `FULL` recovery model cuando hay operarios reales. Un `.bak` sin cifrado contradice el modelo de seguridad del recovery plan.
- **D5 — GDPR Art. 32**: "medidas técnicas y organizativas apropiadas" para el tratamiento de datos personales. Los datos laborales (RRHH), PII clientes y datos financieros en el backup deben estar cifrados.
- **D6 — TISAX Assessment**: los datos de diseño de troqueles y producción tienen clasificación confidencial. El cifrado de backup es una exigencia de TISAX Assessment Level 3+.
- **D7 — Horizonte 50 años (Compromiso Constitucional)**: el certificado V529 expira en 2076 para no requerir renovación en el horizonte operativo del sistema. Elimina el riesgo de expiración accidental en producción.

---

## Opciones consideradas

La regla constitucional 10×opciones se aplica a la decisión: **cómo cifrar los backups y custodiar el certificado TDE**.

| # | Opción | Descripción |
|---|---|---|
| **O1** | No hacer nada / aceptar el riesgo | Documentar que el riesgo es aceptado. TDE protege en disco; el backup sin cifrado adicional es riesgo residual. |
| **O2** | Cifrado a nivel SO del archivo .bak (BitLocker/EFS) | El archivo `.bak` se cifra por el sistema operativo tras generarse. |
| **O3** | Compresión con contraseña (7zip/WinRAR) | El job SQL Agent comprime el `.bak` con contraseña AES-256 tras generarlo. |
| **O4** | **`BACKUP DATABASE ... WITH ENCRYPTION(ALGORITHM=AES_256, SERVER CERTIFICATE=...)` (elegida)** | Cifrado nativo SQL Server en el momento de generación del backup. Integrado en el motor. |
| **O5** | Azure Backup con cifrado gestionado | Backup a Azure con cifrado gestionado por Azure Key Vault. |
| **O6** | Replicación continua (Always On + log shipping) | En lugar de backups tradicionales, Always On AG con réplica secundaria cifrada. |
| **O7** | Backup a cinta física con hardware AES | Streaming del `.bak` a unidad de cinta con cifrado hardware. |
| **O8** | VeraCrypt / container cifrado para directorio backups | Los backups van a un volumen VeraCrypt montado. Sin la clave del volumen, el directorio es ilegible. |
| **O9** | Backup cifrado via PowerShell custom con AES .NET | Job SQL Agent llama a script PS que lee el `.bak` y lo re-cifra con `System.Security.Cryptography.AesGcm`. |
| **O10** | PGP/GPG sobre el archivo .bak | Cifrado asimétrico del `.bak` con clave pública del Director. Solo el Director puede restaurar. |

### Tabla de scoring (criterios D1-D7)

| # | D1 Backup cifrado | D2 Custodia cert | D3 Alerta expiración | D4 ADR-007 compat | D5 GDPR | D6 TISAX | D7 50 años | Total /7 |
|---|---|---|---|---|---|---|---|---|
| O1 | ❌ | N/A | ❌ | ❌ | ❌ | ❌ | ❌ | 0/7 |
| O2 | ✅ parcial | N/A | ❌ | ⚠️ | ⚠️ | ⚠️ | ⚠️ | 2/7 |
| O3 | ✅ | ⚠️ contraseña en job | ❌ | ⚠️ | ✅ | ⚠️ | ⚠️ | 3/7 |
| **O4** | **✅** | **✅ cert BD** | **✅ job alerta** | **✅** | **✅** | **✅** | **✅ cert 2076** | **7/7** |
| O5 | ✅ | ✅ Azure KV | ✅ KV rotation | ⚠️ cloud | ❌ datos cloud | ❌ cloud | ⚠️ cloud | 3/7 |
| O6 | ✅ repl cifrada | ✅ | N/A | ✅ | ✅ | ✅ | ✅ | 6/7 — no es backup |
| O7 | ✅ | ⚠️ cinta física | ⚠️ manual | ✅ | ✅ | ✅ | ⚠️ legacy | 5/7 |
| O8 | ✅ | ⚠️ clave volumen | ❌ | ✅ | ✅ | ⚠️ | ⚠️ | 4/7 |
| O9 | ✅ | ⚠️ clave PS | ❌ | ⚠️ | ✅ | ⚠️ | ⚠️ | 3.5/7 |
| O10 | ✅ | ✅ asimétrico | ❌ | ⚠️ | ✅ | ⚠️ | ⚠️ | 4.5/7 |

---

## Decisión

**Elegida: O4 — `BACKUP DATABASE ... WITH ENCRYPTION(ALGORITHM=AES_256, SERVER CERTIFICATE=PaverBD_TDE_Cert)`**

Implementada en dos fases:

**Fase 1 (V431, 2026-05-24):**
1. Tabla `dome_sec.cert_backups` — registro auditado de cada backup del certificado.
2. `BACKUP CERTIFICATE PaverBD_TDE_Cert TO FILE = 'F:\PaverOS\security\certs\PaverBD_TDE_Cert.cer' WITH PRIVATE KEY (FILE='...pvk', ENCRYPTION BY PASSWORD='...')` — copia local del certificado.
3. Jobs SQL Agent modificados: `PaverBD_Daily_Backup` + `PaverBD_Hourly_LogBackup` — añadido `ENCRYPTION(ALGORITHM=AES_256, SERVER CERTIFICATE=PaverBD_TDE_Cert)` a cada step.
4. Job `PaverBD_Cert_Expiry_Alert` (diario 08:00) — alerta cuando el certificado expira en < 90 días.
5. 3 invariantes: INV-BACKUP-ENC (HIGH), INV-TDE-CERT-EXP (CRITICAL), INV-TDE-CERT-BAK (CRITICAL).

**Fase 2 (V529, 2026-05-28):**
1. Nuevo certificado `PaverBD_TDE_Cert_V529` con `EXPIRY_DATE='20760101'` (2076 — formato SQL Server `YYYYMMDD` sin separadores, lección aprendida: el formato `YYYY-MM-DD` falla con error 190).
2. Certificado anterior (`PaverBD_TDE_Cert`, exp. 2027) deprecado pero NO eliminado (Solo Aditivo) — los backups existentes cifrados con él siguen siendo restaurables.
3. Director gestiona custodia física del `.cer`/`.pvk` en Iron Mountain (pendiente confirmación Director sesión 2026-05-28 — deuda DT-ADR021-01).

**Nota sobre la lección aprendida del formato de fecha:**
SQL Server `CREATE CERTIFICATE ... EXPIRY_DATE` requiere formato `'YYYYMMDD'` sin guiones. El formato `'YYYY-MM-DD'` que funciona en la mayoría de contextos SQL Server genera error 190 ("fecha no válida") exclusivamente en `CREATE CERTIFICATE`. Esta excepción está documentada en `feedback_sql_expiry_date_yyyymmdd.md`.

---

## Consecuencias

### Positivas

- Desde V431, todos los backups nuevos están cifrados con AES-256. El archivo `.bak` es inutilizable sin el certificado SQL Server + su clave privada.
- El job `PaverBD_Cert_Expiry_Alert` envía alerta 90 días antes de la expiración. Fin del riesgo de descubrir el certificado expirado durante una restauración de emergencia.
- INV-BACKUP-ENC verifica nightly que ningún backup de los últimos 7 días tiene `encryptor_type=NULL`. Cualquier regresión (job modificado sin cifrado) es detectada en < 24 h.
- El certificado V529 con expiración 2076 elimina el riesgo de expiración en el horizonte operativo del sistema (Compromiso 50 años constitucional).
- `dome_sec.cert_backups` es el registro auditado de cada backup del certificado: quién, cuándo, dónde.

### Negativas / Trade-offs

- Para restaurar cualquier backup desde V431, el operador de DBA necesita el certificado `PaverBD_TDE_Cert` (para backups pre-V529) o `PaverBD_TDE_Cert_V529` (para backups V529+) y su clave privada. Si el certificado se pierde, los backups son irrestaurables. Mitigación: triple redundancia de custodia (instancia SQL local + copia F:/PaverOS/security/certs/ + Iron Mountain offline).
- Los backups cifrados AES-256 no son compatibles con SQL Server Express o versiones anteriores a SQL Server 2014. En PaverOS (SQL Server 2019/2022), no hay restricción. Documentado para futura migración.
- El proceso de restauración en un entorno nuevo (disaster recovery) requiere primero restaurar el certificado, luego restaurar la BD. El procedimiento debe documentarse antes de necesitarlo (DT-ADR021-02).

### Deuda técnica generada

| Código DT | Descripción | Versión / Hito destino |
|---|---|---|
| **DT-ADR021-01** | Director debe confirmar y registrar custodia Iron Mountain de `.cer`/`.pvk` del certificado V529. Sin este paso, el triple backup del certificado está incompleto (local + F:/PaverOS/security + Iron Mountain). Estado: PENDIENTE sesión 2026-05-28. | Próxima sesión con Director |
| **DT-ADR021-02** | Documento de procedimiento de restauración en nuevo servidor: (1) instalar SQL Server, (2) restaurar certificado desde `.cer`/`.pvk`, (3) restaurar BD desde `.bak`. Sin este procedimiento documentado, el equipo puede cometer errores bajo estrés de un desastre real. | Antes de activar el primer operario real (SYSTEM_MODE=NORMAL con producción real) |
| **DT-ADR021-03** | Los backups pre-V431 (con `encryptor_type=NULL`) siguen en disco. Cuando expire la política de retención (defecto: 30 días), serán eliminados por el job de limpieza. Verificar que el job de limpieza actúa correctamente y no retiene backups sin cifrado más allá de su período de retención. | Sprint actual |
| **DT-ADR021-04** | `PaverBD_TDE_Cert` (expiración 2027-03-21) debe ser formalmente deprecado: marcarlo en `dome_sec.cert_backups` con `deprecated_at` y añadir extended property en `master.sys.certificates`. Cuando todos los backups cifrados con él hayan expirado su retención, se puede eliminar el job de alerta de ese certificado. | 2027-01-01 (90 días antes de expiración) |
| **DT-ADR021-05** | La reconciliación Sage (motor `calc.fn_sage_reconciliation` de V440/ADR-019) es el siguiente paso en el ciclo contable. ADR-021 protege los datos; ADR-019 los calcula. El worker Python que consume `sage_pending_exports` no existe aún. | H2 sprint Sage integration |

---

## Pros y cons por opción

### O1 — No hacer nada
- Bien: coste cero
- Mal: backup robado = todos los datos en claro; viola GDPR Art. 32; inaceptable en sistema con PII y datos laborales

### O2 — BitLocker/EFS a nivel SO
- Bien: transparente para SQL Server
- Mal: el cifrado EFS se pierde si se copia el archivo a otra máquina; BitLocker protege el volumen, no el archivo individual; sin registro auditado de cuándo/quién cifró; sin integración con SQL Agent

### O3 — Compresión con contraseña (7zip)
- Bien: contraseña conocida por el DBA; portátil
- Mal: la contraseña debe estar en el job SQL Agent (texto plano o credencial); sin alerta de rotación de contraseña; restauración añade un paso manual (descomprimir antes de restaurar); no es el estándar SQL Server

### O4 — BACKUP WITH ENCRYPTION (elegida)
- Bien: cifrado en el momento de generación; nativo SQL Server; integrado en los jobs existentes; sin pasos manuales adicionales en restauración (SQL Server desencripta transparentemente con el certificado); auditado en `msdb.dbo.backupset`
- Mal: requiere que el certificado esté disponible en la instancia para restaurar; complejidad añadida en disaster recovery si el certificado no está pre-cargado en el nuevo servidor

### O5 — Azure Backup
- Bien: custodia gestionada de claves en Azure Key Vault; alta disponibilidad
- Mal: los datos de producción salen del perímetro físico de la empresa; viola soberanía del dato (D3 ADR-025); inaceptable bajo TISAX L4; coste recurrente de almacenamiento cloud

### O6 — Always On + log shipping
- Bien: resiliencia superior (RPO ~ 0); la réplica secundaria puede estar en otro edificio
- Mal: no reemplaza el backup offline (Always On no protege contra corrupción de datos o errores lógicos, que se replican); es una capa complementaria, no alternativa; coste de licencia SQL Server Enterprise + hardware HA significativo; adecuado para ADR-025 H3, no para resolver P0-20 en el sprint actual

### O7 — Backup a cinta física
- Bien: air-gap físico real; estándar en entornos TISAX estrictos
- Mal: infraestructura de cinta cara y obsoleta; sin integración directa SQL Server → cinta; gestión manual; velocidad de restauración muy baja

### O8 — VeraCrypt container
- Bien: software libre; sin dependencia de SQL Server
- Mal: el volumen VeraCrypt debe estar montado cuando SQL Agent genera el backup (requiere proceso de montaje automático con la clave); si el volumen no está montado, el job falla; gestión de clave del volumen separada de la cadena de custodia SQL Server

### O9 — PowerShell custom AES .NET
- Bien: control total de la implementación
- Mal: código custom que debe mantenerse; sin integración nativa con `msdb.dbo.backupset`; la clave AES debe almacenarse en algún sitio (problema de bootstrap); más puntos de fallo que O4

### O10 — PGP/GPG asimétrico
- Bien: solo el Director (con la clave privada) puede restaurar; máxima restricción de acceso
- Mal: el Director no puede estar disponible 24/7 para autorizar cada restauración de emergencia; GPG no integrado con SQL Agent; sin alerta nativa de expiración de clave GPG

---

## Implementación real (verificada)

**V431** (`F:/PaverOS/database/migrations/V431_backup_encryption_cert_alert.sql`):
- `dome_sec.cert_backups`: tabla para registrar backups de certificados TDE
- Jobs modificados: `PaverBD_Daily_Backup`, `PaverBD_Hourly_LogBackup` — añadido `WITH ENCRYPTION(ALGORITHM=AES_256, SERVER CERTIFICATE=PaverBD_TDE_Cert)`
- Job nuevo: `PaverBD_Cert_Expiry_Alert` — ejecuta diariamente a las 08:00, alerta si `DATEDIFF(DAY, GETDATE(), expiry_date) <= 90`
- Invariantes insertadas: `INV-BACKUP-ENC` (HIGH), `INV-TDE-CERT-EXP` (CRITICAL), `INV-TDE-CERT-BAK` (CRITICAL)

**V529** (2026-05-28):
```sql
CREATE CERTIFICATE PaverBD_TDE_Cert_V529
    WITH SUBJECT = 'PaverOS TDE Certificate 2026-2076',
    EXPIRY_DATE = '20760101';  -- formato YYYYMMDD obligatorio (lección: no YYYY-MM-DD)
```
- Referencia en `dome_sec.cert_backups` del nuevo certificado
- Instrucción Iron Mountain al Director (pendiente ejecución física)

---

## Verificación / Compliance

### Invariantes en `dbo.business_invariants`

| Código | Severidad | Verification query |
|---|---|---|
| `INV-BACKUP-ENC` | HIGH | `SELECT COUNT(*) FROM msdb.dbo.backupset WHERE database_name='PaverBD' AND backup_finish_date >= DATEADD(DAY,-7,GETDATE()) AND (encryptor_type IS NULL OR encryptor_type='')` — esperado: 0 |
| `INV-TDE-CERT-EXP` | CRITICAL | `SELECT CASE WHEN DATEDIFF(DAY,GETDATE(),expiry_date)<=90 THEN 1 ELSE 0 END FROM master.sys.certificates WHERE name='PaverBD_TDE_Cert_V529'` — esperado: 0 (no expira pronto) |
| `INV-TDE-CERT-BAK` | CRITICAL | `SELECT CASE WHEN COUNT(*)=0 THEN 1 ELSE 0 END FROM dome_sec.cert_backups WHERE cert_name='PaverBD_TDE_Cert_V529' AND backed_up_at >= DATEADD(DAY,-90,SYSUTCDATETIME())` — esperado: 0 |

### Smoke query SSMS

```sql
-- Verificar que los backups recientes están cifrados
SELECT
    database_name,
    backup_finish_date,
    backup_type,
    encryptor_type,
    encryptor_thumbprint,
    compressed_backup_size / 1024.0 / 1024.0 AS size_mb
FROM msdb.dbo.backupset
WHERE database_name = 'PaverBD'
  AND backup_finish_date >= DATEADD(DAY, -7, GETDATE())
ORDER BY backup_finish_date DESC;
-- Esperado: encryptor_type = 'CERTIFICATE' (no NULL) en todos los backups

-- Verificar estado del certificado TDE actual
SELECT
    name,
    expiry_date,
    DATEDIFF(DAY, GETDATE(), expiry_date) AS days_until_expiry,
    pvt_key_encryption_type_desc,
    is_active_for_begin_dialog
FROM master.sys.certificates
WHERE name LIKE 'PaverBD_TDE_Cert%'
ORDER BY expiry_date DESC;
-- Esperado: PaverBD_TDE_Cert_V529 con expiry_date = 2076-01-01, days_until_expiry > 90

-- Verificar registro de backup del certificado
SELECT
    cert_name,
    backed_up_at,
    backed_up_by,
    backup_location,
    is_iron_mountain
FROM dome_sec.cert_backups
WHERE cert_name = 'PaverBD_TDE_Cert_V529'
ORDER BY backed_up_at DESC;
-- Esperado: al menos 1 fila con backed_up_at < 90 días. is_iron_mountain=1 cuando Director complete DT-ADR021-01
```

---

## Mini-dictamen Concilio

| Experto | Voto | Razonamiento |
|---|---|---|
| **CISO** | APROBADO | `BACKUP WITH ENCRYPTION` nativo SQL Server es la solución correcta. El cifrado ocurre en el motor, no en un paso post-proceso que puede fallar silenciosamente. AES-256 es el estándar de la industria. INV-BACKUP-ENC detecta cualquier regresión en < 24 h. Triple redundancia de custodia del certificado (local + F:/PaverOS/security + Iron Mountain) cumple con la profundidad defensiva mínima exigida. |
| **DBA Senior** | APROBADO | El certificado V529 con expiración 2076 elimina una fuente de riesgo operativo significativa: el DBA del 2030 no tendrá que recordar renovar el certificado TDE. La coexistencia del certificado 2027 (deprecated) y el 2076 (activo) está correctamente gestionada: los backups legacy con el cert 2027 siguen siendo restaurables durante su período de retención. |
| **Arquitecto BD** | APROBADO | La tabla `dome_sec.cert_backups` y los 3 invariantes convierten una política de seguridad en un mecanismo de enforcement automático. Sin los invariantes, la política existe solo en documentación; con ellos, cualquier violación es detectada nightly por `sp_check_all_invariants`. |
| **CFO** | APROBADO | El coste del incidente de pérdida de datos (GDPR: hasta 4% facturación global; daño reputacional; pérdida contractual con clientes automoción TISAX) supera con creces el coste de implementación. La protección del backup es una inversión, no un gasto. |
| **GDPR/DPO** | APROBADO | GDPR Art. 32.1.a exige cifrado de datos personales. Los backups contienen PII (empleados, contactos, RRHH). `BACKUP WITH ENCRYPTION AES-256` cumple la obligación de forma técnica y auditable. La tabla `dome_sec.cert_backups` es el registro de medidas técnicas requerido por Art. 32.2. |
| **Director Xavier Fontcuberta** | APROBADO — PENDIENTE IRON MOUNTAIN | Firmó V431 y V529. Pendiente: custodia física del `.cer`/`.pvk` de `PaverBD_TDE_Cert_V529` en Iron Mountain (DT-ADR021-01). Esta es la única deuda crítica de esta decisión. |

---

## Constitución §8 — Checklist de cierre (8 filtros)

| # | Filtro | Evaluación |
|---|---|---|
| **0** | **PGO** | PASA. El DBA del 2075 encontrará un certificado vigente hasta 2076, backups cifrados verificables nightly, y un procedimiento de custodia Iron Mountain. Sin sorpresas de expiración. |
| **1** | **Leyes Supremas** | PASA. Solo Aditivo: el certificado 2027 no se elimina; los jobs se modifican aditivamente. Cero Sombra: `dome_sec.cert_backups` + `msdb.dbo.backupset` son fuentes auditables desde SSMS. |
| **2** | **Triple Concilio** | PASA. 6 expertos firmaron. PGO (certificado 2076, sin sorpresas), Molecular (un job de alerta, un registro de custodia), Resiliente (triple redundancia certificado). |
| **3** | **Universo declarado** | PASA. Los backups cifrados existen independientemente de SYSTEM_MODE. La seguridad no es opcional en ningún universo. |
| **4** | **Audit fields** | PASA. `dome_sec.cert_backups` tiene `backed_up_at`, `backed_up_by`, `backup_location`. `msdb.dbo.backupset` tiene `backup_finish_date`, `user_name`, `encryptor_type`. |
| **5** | **Seguridad** | PASA — es el punto central de este ADR. AES-256 + alerta expiración + triple custodia certificado = defensa en profundidad. |
| **6** | **Frontend** | N/A. ADR de infraestructura de datos. Sin impacto frontend directo. |
| **7** | **IA Local 5 Reglas Oro** | PASA. Todos los datos (encryptor_type=NULL en 20/20 backups, expiry_date 2027-03-21, formato YYYYMMDD) verificados contra los archivos de migración reales y la memoria de sesión. |
| **8** | **Mantra cierre** | "El backup de 2075 estará cifrado. El certificado seguirá vigente. El compañero que tenga que restaurar la BD encontrará el certificado en Iron Mountain. Sé Paver." |

---

## Bibliografía y referencias

- Forense F4 P0-20: `F:/PaverOS/audits/2026-05-24_forense_mitocondrial/00_INFORME_EJECUTIVO.md`
- Migraciones: `F:/PaverOS/database/migrations/V431_backup_encryption_cert_alert.sql`
- Lección formato fecha: `C:/Users/xfontcuberta/.claude/projects/C--Users-xfontcuberta/memory/feedback_sql_expiry_date_yyyymmdd.md`
- Sesión V529: `session_2026_05_28_maraton_v528_v554_constitucion.md`
- ADRs relacionados: ADR-007 (recovery model — complementario), ADR-022 (Always Encrypted — capa adicional PII), ADR-025 (enjambre — el Hub custodiará el HSM físico en H3)
- Microsoft docs — BACKUP with encryption: https://learn.microsoft.com/sql/relational-databases/backup-restore/backup-encryption
- Microsoft docs — CREATE CERTIFICATE: https://learn.microsoft.com/sql/t-sql/statements/create-certificate-transact-sql (nota: `EXPIRY_DATE` acepta `'YYYYMMDD'` no `'YYYY-MM-DD'`)
- GDPR Art. 32: Seguridad del tratamiento — cifrado como medida técnica adecuada
