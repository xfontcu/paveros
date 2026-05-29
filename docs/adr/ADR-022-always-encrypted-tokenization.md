# ADR-022 — Always Encrypted + Tokenization para datos sensibles

**Status:** PROPUESTO (pendiente firma Director)
**Fecha:** 2026-05-25
**Autor:** Concilio + Opus (en respuesta a pregunta Director "¿puede una IA externa NO ver los datos?")
**Bibliografía:** ADR-005 doble marca seed/demo · ADR-010 vulnerabilidades · ADR-013 portabilidad · F4 forense seguridad

---

## 1. Contexto

El Director preguntó si es posible guardar los datos de las tablas de forma que una IA externa no pueda ver la información sensible. Hoy PaverBD tiene:

- ✅ **TDE** (Transparent Data Encryption) activo — encripta archivos .mdf/.ldf/.bak at-rest
- ✅ **RLS** (Row-Level Security) — 1664 BLOCK predicates V423 — filtra filas cross-tenant
- ✅ **BACKUP WITH ENCRYPTION AES_256** — V431 — backups cifrados
- ✅ **DDM** (Dynamic Data Masking) — parcial en customer_contacts, suppliers, rrhh.empleados
- ❌ **Always Encrypted** — 0 columnas (F4 P0-20 abierto)
- ❌ **Tokenization vault** — no implementada

**Vector amenaza identificado**: IA externa con conexión SQL legítima (driver pyodbc/sqlcmd) ve plaintext de columnas PII. TDE no protege contra esto.

---

## 2. Modelo de amenaza

| Amenaza | TDE | RLS | DDM | Always Encrypted | Tokenization |
|---|---|---|---|---|---|
| Robo disco físico | ✅ | — | — | ✅ | ✅ |
| Backup robado | ✅ | — | — | ✅ | ✅ |
| sysadmin malicioso | ❌ | ❌ | ❌ | ✅ | ✅ |
| Conexión SQL legítima de IA externa | ❌ | parcial | parcial | ✅ | ✅ |
| Logs/profiler | ❌ | ❌ | ❌ | ✅ | ✅ |
| Exfiltración vía API REST | ❌ | ✅ | ✅ | ✅ | ✅ |

**Conclusión**: para "IA externa no ve PII" hay que añadir Always Encrypted en columnas core + tokenization para datos compliance.

---

## 3. Decisión propuesta

### Fase A — Always Encrypted en 8 columnas PII core (1 sprint)

| Schema.Tabla.Columna | Tipo | Motivo |
|---|---|---|
| `box00_adn.staff.email` | nvarchar(200) | PII directa identificadora |
| `box00_adn.staff.dni_nif` | varchar(20) | PII GDPR sensible |
| `box00_adn.staff.iban` | varchar(34) | PII financiera |
| `rrhh.empleados.salary_eur` | decimal(10,2) | Confidencial laboral |
| `rrhh.empleados.medical_notes` | nvarchar(max) | PII GDPR especial categoría |
| `commercial.customer_contacts.email` | nvarchar(200) | PII cliente |
| `commercial.customer_contacts.phone` | varchar(30) | PII cliente |
| `dome_sec.admin_credentials.password_hash` | varchar(255) | Aunque bcrypt, defensa profundidad |

**Tipo encryption**:
- **Deterministic** para columnas que se usan en WHERE (email, dni, iban) — permite búsqueda exacta encriptada
- **Randomized** para columnas que NO se buscan (salary, medical_notes) — máxima seguridad

**CMK (Column Master Key)**:
- Almacenada en Windows Certificate Store del servidor Pàver
- Backup en KeePass del Director + USB cifrado offline
- NUNCA en BD ni filesystem accesible al SQL Server service account

**CEK (Column Encryption Key)**:
- 1 por familia de columnas con misma sensibilidad
- Encriptada por CMK

### Fase B — Tokenization vault para datos compliance (1 trimestre)

| Categoría | Hoy | Después tokenization |
|---|---|---|
| customer_contacts.email reales | plaintext (con DDM mask) | `tok_email_a1b2c3d4` en BD, real en vault |
| rrhh.empleados.dni_nif | Always Encrypted (Fase A) | adicionalmente token en BD si requerimiento >7 años retención |
| audit_ledger PII en row_data JSON | plaintext | tokens en JSON |

**Vault candidate**:
- Opción A: **HashiCorp Vault** (self-hosted) — control total
- Opción B: **Azure Key Vault** (managed) — menos infra
- Opción C: **CyberArk Conjur** — más enterprise

**API tokenize/de-tokenize**:
- Backend FastAPI con permission check (solo roles con `pii.detokenize` ven plaintext)
- Audit log cada de-tokenize

---

## 4. Pre-requisitos técnicos

### Driver cliente compatible Always Encrypted

- **Python pyodbc ≥ 4.0.32** ✅ (verificado en requirements.txt — actual 5.x)
- Connection string: `ColumnEncryption=Enabled`
- Necesita acceso a CMK store desde proceso backend

### Cambios en backend

- `app/database.py`: añadir `Column Encryption Setting=Enabled` al conn string
- `app/security/pii_encryption_service.py` ya existe (V393?) — extender para validar AE columns
- Tests: pyodbc puede leer/escribir columnas AE solo si CMK accesible

### Cambios en BD

- `CREATE COLUMN MASTER KEY` (1 vez)
- `CREATE COLUMN ENCRYPTION KEY` × N (uno por familia)
- `ALTER TABLE ... ALTER COLUMN ... ENCRYPTED WITH (...)` × 8 columnas
- **Migración datos**: SQL Server hace re-encryption automático at-time-of-alter, pero requiere ventana mantenimiento (~minutos por columna según tamaño tabla)

---

## 5. Riesgos

| Riesgo | Mitigación |
|---|---|
| Pérdida CMK = pérdida total datos cifrados | Triple backup: Windows store + KeePass + USB cifrado offline |
| Driver cliente sin soporte AE | Ya validado pyodbc 5.x ✓ |
| Queries WHERE deterministic encryption rompe con random | Diseño cuidadoso por columna (ver tabla Fase A) |
| sysadmin no puede leer (es feature, no bug) | Director con role específico `pii_reader` con CMK access |
| Backup restore en entorno sin CMK | Documentar restore procedure + cert backup obligatorio |

---

## 6. Plan ejecución

### Sprint 1 (3-5 días)
1. CREATE CMK + 3 CEKs (PII_email, PII_financial, PII_medical)
2. ALTER 8 columnas con AE (ventana mantenimiento 2h)
3. Backend conn string `Column Encryption Setting=Enabled`
4. Tests E2E: login flow + RRHH query + commercial contact read

### Sprint 2 (1 semana)
1. Tokenization vault elección (HashiCorp recomendado)
2. Service `pii_tokenization_service.py`
3. Migración audit_ledger.row_data: 5.55M rows JSON → tokens
4. API tokenize/de-tokenize con audit

### Sprint 3 (continuo)
1. Rotación cert TDE + CMK cada 12 meses
2. Audit trail de-tokenize en `dome_audit.pii_access_log`
3. Invariantes: INV-AE-COVERAGE (8 columnas AE), INV-TOKEN-VAULT-OK

---

## 7. Invariantes nuevas propuestas

- `INV-AE-COVERAGE` — al menos 8 columnas con `encryption_type IS NOT NULL`
- `INV-CMK-BACKED-UP` — CMK con backup registrado <90 días
- `INV-TOKEN-NO-PLAINTEXT` — 0 PII en plaintext en tablas tokenizadas

---

## 8. Coste estimado

- **Tiempo**: 2-3 sprints (Fase A solo Always Encrypted ~1 sprint)
- **Hardware**: ninguno (CMK en Windows store existente)
- **Licencias**: 0 si Always Encrypted only. HashiCorp Vault community gratis.
- **Riesgo operativo**: medio (ventana mantenimiento + procedure restore claro)
- **Reversibilidad**: ALTER COLUMN DECRYPT en 5 min si Director decide rollback

---

## 9. Decisión Director (pendiente)

**SÍ →** Lanzar Sprint 1 Always Encrypted en próxima sesión
**NO →** Mantener TDE+RLS+DDM+Backup encryption como está
**DIFERIR →** Esperar a Sprint Fase B BD perfecta antes de añadir AE

---

## 10. Anexos

- Vector amenaza completo: ver tabla §2
- Catálogo PII actual: `SELECT * FROM dbo.pii_encryption_status` (memoria F4 INV-036)
- Driver pyodbc Always Encrypted docs: https://learn.microsoft.com/sql/connect/python/pyodbc/use-always-encrypted-with-pyodbc

---

*ADR firmado por: pendiente Director Xavier Fontcuberta.*
