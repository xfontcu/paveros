# Análisis Ciberseguridad PaverOS — Horizonte 50 años (2026 → 2076)

**Fecha:** 2026-06-03
**Autor:** Experto 3 (Ciberseguridad Industrial) + Experto 47 (SecOps OT/IT, CISSP/IEC 62443) — Concilio PaverOS
**Sponsor:** Director Xavier Fontcuberta
**Ámbito:** PaverBD (967 tablas) + filesystem F:\PaverOS\ + LLM stack Ollama + mesh enjambre 38 cajas + cadena suministro
**Marco normativo:** NIST CSF 2.0, IEC 62443-3-3 SL2, ISO/IEC 27001:2022, IATF 16949 §7.5.3, NIST SP 800-208 (stateful hash-based sig), NIST FIPS 203/204/205 (Kyber/Dilithium/SPHINCS+ 2024), GDPR/LOPD, NIS2, AI Act EU
**Constraint:** observación read-only — sin modificaciones BD ni código

---

## 0. Veredicto global

**Nivel actual:** **MEDIO con bolsas CRÍTICAS aisladas**.

Puntuación CVSS 4.0 ponderada (10 dimensiones, peso uniforme):

| Dimensión | Score | Veredicto |
|---|---:|---|
| 1. Cripto post-quantum | 7.5 | **HIGH** (RSA-2048 expuesto Harvest-Now-Decrypt-Later) |
| 2. Key rotation 50 años | 8.1 | **HIGH** (security.cryptographic_keys 0 filas, JWT en .env) |
| 3. RLS 4-dim | 6.4 | MEDIUM (fail-open en SESSION_CONTEXT NULL) |
| 4. Mesh enjambre ataques | 5.2 | MEDIUM (mesh aún greenfield, design sound) |
| 5. Supply chain | 6.8 | MEDIUM (sin SBOM, sin cosign de paquetes) |
| 6. Audit chain integrity | 7.9 | **HIGH** (21 hashes NULL recientes; chain rota) |
| 7. Zero-trust 50 años | 5.5 | MEDIUM (perimétrico + RLS; falta service mesh mTLS) |
| 8. Biometría | 6.2 | MEDIUM (SHA-512 no es FIDO2-grade; 28 staff biom histórico, 3 activas) |
| 9. GDPR/LOPD evolución | 5.0 | MEDIUM (bien cubierto hoy; AI Act gap) |
| 10. DR + ransomware | 4.8 | LOW-MEDIUM (drills PASS, falta WORM offsite real) |
| **Compuesto** | **6.3** | **MEDIO** |

**Justificación nivel MEDIO:** PaverOS hoy es **greenfield seguro perimetralmente** (0 staff real activo además del Director, 0 cajas reales, 0 disputas/incidentes registrados). Las arquitecturas (RLS 4-dim, ADR-042 6 patrones mesh, TDE AES-256, cert hasta 2076) son sólidas en el papel. Las grietas críticas son **inventario/operativa** (cripto-keys no inventariadas, hash chain rota, MFA cero, JWT secret no rotado), no estructurales. Migración a NORMAL con operarios reales sin cerrar las grietas críticas elevaría el score a **CRÍTICO** en H3.

**Brecha 50 años:** la postura es defendible 5-7 años con hardening del listado de quick wins. Sin **migración cripto post-quantum 2030-2034** y **service mesh zero-trust 2028-2030**, el sistema pasa a **CRÍTICO** alrededor de 2032-2035 (NIST recomienda completar transición PQC antes de 2035 — CNSA 2.0).

---

## 1. Dimensión 1 — Cripto post-quantum

### Inventario actual

| Componente | Algoritmo | Tamaño | Vulnerable PQ |
|---|---|---:|---|
| TDE Database Encryption Key (PaverBD + STAGING) | AES-256 (simétrica) | 256 | **NO** (Grover halves → 128 bit effective, aún seguro) |
| TDE Certificate `PaverBD_TDE_Cert` | RSA (sys.certificates) | n/a | **SÍ** — RSA roto por Shor |
| Backup Cert `PaverBD_Backup_Cert_2026` (expira 2076-05-28) | RSA-2048 (implícito) | 2048 | **SÍ** — vulnerable |
| `compliance.key_management.tls_certificate` | RSA | 2048 | **SÍ** |
| JWT secret HS256 | HMAC-SHA-256 | 256 | NO (simétrica) |
| Biometric hashes | SHA-512 | 512 | NO (hash, Grover→256) |
| Audit hash chain | SHA-256 | 256 | NO (Grover→128, debilitado pero aún seguro) |

### Riesgo HNDL (Harvest-Now-Decrypt-Later)

Los `.bak` cifrados con cert RSA-2048 vigente hasta 2076 son **vulnerables a HNDL hoy**. Adversario nation-state que copie backups de F:\PaverOS\GrupoPaver\core\database\backups\full\PaverBD_FULL_ENC_20260603083034.bak (1.31 GB) podría descifrarlos cuando un Cryptographically Relevant Quantum Computer (CRQC) esté disponible — NIST estima ventana 2030-2040, Mosca's theorem `(X+Y > Z)` ya se cumple para datos con retención >10 años.

### Recomendación NIST PQC 2024 (FIPS 203/204/205)

| Caso de uso PaverOS | Algoritmo PQC propuesto | Migrar antes de |
|---|---|---|
| Backup cert (RSA-2048) | ML-DSA-65 (Dilithium-3, FIPS 204) firma + ML-KEM-768 (Kyber, FIPS 203) wrap KEK | **2030** |
| TLS cert nginx (RSA-2048) | Hybrid X25519+ML-KEM-768 (RFC 9370) | **2029** (Cloudflare/Google ya en producción) |
| Cosign signatures (mesh ADR-031, ADR-042) | Ed25519 → ML-DSA-65 o hybrid SPHINCS+-128s (stateless hash-based) | **2030** |
| Cosign HSM Hub firmas BTG (ADR-042 PATRÓN-4) | Hybrid Ed25519+ML-DSA-65 | **2031** |
| Long-term archive (50 años) | SPHINCS+-256s (stateless, hash-based, post-quantum) | **2030** |

### Roadmap propuesto

```
2026 Q4: PoC openssl 3.5 con OQS provider en backend dev — hybrid TLS test
2027 Q2: nginx TLS hybrid X25519+ML-KEM-768 (Cloudflare-style canary)
2028 Q1: WebAuthn upgrade a passkey FIDO2-PQ (cuando los authenticators lo soporten)
2029 Q4: Reemitir TDE backup cert con ML-DSA-65 + SPHINCS+-256s archival
2030 Q4: Re-cifrar TODOS los .bak históricos con hybrid envelope (RSA + ML-KEM)
2032 Q4: Auditoría externa NIST SP 800-208 compliance
2035 Q4: Decommission RSA-2048 / ECDSA-P256 — solo PQC
```

### CVSS 4.0 / IEC 62443-3-3

CVSS: AV:N/AC:H/AT:P/PR:N/UI:N/VC:H/VI:H/VA:N/SC:H/SI:H/SA:H → **7.5 HIGH**
IEC 62443-3-3 SR 4.1 (information confidentiality) viola SL 2 para datos retención >10y.

---

## 2. Dimensión 2 — Key Rotation 50 años

### Estado real BD (read-only verificado 2026-06-03)

| Tabla | Filas | Cobertura |
|---|---:|---|
| `security.cryptographic_keys` | **0** | ❌ tabla canónica creada pero VACÍA |
| `compliance.key_management` | 4 | Solo TDE cert, DEK, JWT secret, TLS cert |
| `dome_sec.cert_backups` | 1 | Solo `PaverBD_TDE_Cert` (no incluye Backup_Cert_2026 ni Backup_Cert 10y) |
| `sys.certificates` (master DB) | 13 | 11 MS sistema (1y) + 3 PaverBD (1y) + 1 Backup (10y) + 1 Backup_Cert_2026 (50y) |

### Hallazgos

| # | Hallazgo | Severidad | Evidencia |
|---|---|---|---|
| KR-01 | `security.cryptographic_keys` con `INV-CRYPTO-KEYS-SCHEMA CRITICAL` pero **0 filas** | CRITICAL | sqlcmd verificado |
| KR-02 | JWT secret en .env (env-var) — sin rotación ni log; `dbo.jwt_rotation_audit` tabla existe pero no se usa | HIGH | `compliance.key_management.protection_method='Environment variable (.env)'` |
| KR-03 | TDE cert original `PaverBD_TDE_Cert` expira 2027-03-21 — 9 meses, sin procedimiento auto-rotación | HIGH | sys.certificates |
| KR-04 | Backup cert antiguo `PaverBD_Backup_Cert` (2026-2036) NO está en cert_backups; sucesor 2076 sí pero ruta vieja `F:\PaverOS\security\certs\` (Director cambió a `.secrets/tde/` 2026-06-01) | HIGH | Discrepancia BD vs filesystem; norma `secrets_solo_director.md` |
| KR-05 | Cero cosign keys (NATS payload signing) inventariadas | HIGH | grep en BD no encuentra cosign en cert_backups |
| KR-06 | Cero biometric template encryption keys inventariadas (templates SHA-512 hashed pero ¿key?) | MEDIUM | staff_biometrics.biometric_hash sin clave HMAC visible |

### Procedimiento ausente

No existe procedure SQL Server periodic JOB para:

- `sp_rotate_tde_certificate` (cada 2 años según norma `compliance.key_management.notes`)
- `sp_rotate_jwt_secret` (anual según norma)
- `sp_rotate_cosign_keys` (mesh — no documentado)
- `sp_backup_master_key` (Service Master Key — sin evidencia de backup periódico)

### Plan 50 años

| Año | Acción | Owner |
|---|---|---|
| 2026 Q4 | V701: poblar `security.cryptographic_keys` con TODOS los keys (cert + DEK + JWT + cosign + biometric HMAC + cualquier futuro PQC); job nightly INV-CRYPTO-KEYS-COMPLETE | Exp 46+47 |
| 2027 Q1 | Rotación TDE cert (sucesor 10y) + procedure sp_rotate_tde + INV-TDE-CERT-EXP-30D + alert | DBA |
| 2027 Q2 | Migración JWT secret a HashiCorp Vault o Windows Credential Manager + rotación auto 90d | SecOps |
| 2028 Q1 | Backup Master Key custodia notarial Iron Mountain (offsite cifrado) | Director |
| 2030 Q1 | Re-emisión PQC (ver dim 1) | Concilio |
| 2036 Q1 | Backup_Cert original expira — sucesor debe estar ya en producción cifrando .bak | DBA |
| 2076 Q1 | Backup_Cert_2026 expira (50 años) — sucesor PQC debe llevar décadas en producción | Sucesor Director |

---

## 3. Dimensión 3 — RLS 4-dim

### Cobertura actual (verificada 2026-06-03)

| Predicate function | Tablas | Predicates | Tipo |
|---|---:|---:|---|
| `fn_rls_filter_by_company_guid` (1-dim company GUID) | ~405 | 1610 | BLOCK + FILTER |
| `fn_rls_company_and_demo` (2-dim) | ~244 | 282 | FILTER + BLOCK |
| `fn_demo_filter` (1-dim demo) | ~108 | 108 | FILTER |
| `fn_rls_dept_company_demo` (4-dim NEW) | ~25 | 123 | FILTER + BLOCK |
| `ai.fn_rls_audit_anomalies` (custom) | 1 | 5 | FILTER + BLOCK |
| **Total** | **573 policies** | **2341 predicates** | |

### Análisis código `fn_rls_dept_company_demo`

```sql
-- Capa demo
(@is_demo_data = 0
 OR SESSION_CONTEXT(see_demo_data) = 'true'
 OR SESSION_CONTEXT(see_demo_data) IS NULL)  -- FAIL-OPEN si SESSION_CONTEXT no seteado
AND
-- Capa company
(SESSION_CONTEXT(user_company_id_guid) = @company_id
 OR SESSION_CONTEXT(effective_token_level) = 'GRUPO'
 OR SESSION_CONTEXT(user_company_id_guid) IS NULL)  -- FAIL-OPEN
AND
-- Capa department
(@department_id IS NULL
 OR SESSION_CONTEXT(user_department_id_guid) = @department_id
 OR effective_token_level IN ('EMPRESA','GRUPO')
 OR user_security_level >= 7  -- Director L7 override
 OR SESSION_CONTEXT(user_department_id_guid) IS NULL);  -- FAIL-OPEN
```

### Vectores de ataque identificados

| # | Vector | Probabilidad | Impacto | Mitigación |
|---|---|---|---|---|
| RLS-01 | **Fail-open en SESSION_CONTEXT NULL** — comentario en código dice "sandbox/dev — ve todo". Si middleware backend olvida setear SESSION_CONTEXT (ej. nuevo endpoint, refactor, job interno), TODA query ve todas las empresas y deptos | ALTA (regresión refactor) | CRÍTICO (cross-tenant total) | Crear `fn_rls_dept_company_demo_strict` fail-closed + INV-RLS-FAIL-CLOSED-COVERAGE; gate CI que prohíba fail-open en tablas nuevas |
| RLS-02 | SQL injection en `SESSION_CONTEXT` — si attacker logra inyectar SET SESSION_CONTEXT(N'user_security_level', 7) puede escalarse a L7 | MEDIA (requiere acceso parametrizado) | CRÍTICO (privilege escalation) | Backend setea SESSION_CONTEXT via sp_set_session_context con `@read_only=1` — verificar 100% endpoints; INV-SESSION-CTX-READONLY |
| RLS-03 | `effective_token_level='GRUPO'` bypassa company filter — si attacker compromete user con token GRUPO ve cross-empresa | BAJA | ALTO | Auditar quién tiene GRUPO; default debe ser DEPARTAMENTO; logging de cada token GRUPO emitido |
| RLS-04 | Pool reuse cross-tenant — conexión pyodbc que cambia tenant sin `SET SESSION_CONTEXT` clear puede ver datos prev tenant | ALTA (bug pyodbc) | CRÍTICO | El sprint 2.A test pool-reset es **gate PR obligatorio** — confirmar |
| RLS-05 | Cobertura desigual: solo 25 tablas usan 4-dim, ~244 siguen 2-dim, ~405 solo 1-dim — RRHH/médico/biométrico aún sin department dimension | ALTA | ALTO | Sprint 1.C V679 + 2.B V680 extender 4-dim a 100% tablas con `department_id` |
| RLS-06 | `audit_ledger` NO tiene RLS — cualquier user puede leer toda la audit chain (incluyendo audit de otras empresas) | ALTA | MEDIO (audit ledger expone metadatos cross-tenant) | INV-AUDIT-RLS proponer; aplicar `fn_rls_filter_by_company_guid` |
| RLS-07 | History tables (`_History`) algunas sin RLS — INV-RLS-HISTORY-DENY-DIRECT existe pero ¿cobertura?  | MEDIA | MEDIO | Auditar todas las temporal History tables |

### Privilege escalation L1→L7

`user_security_level >= 7` es el override Director. Path típico:
1. Attacker compromete account L1 (operario)
2. Si logra controlar input que termine en `SESSION_CONTEXT('user_security_level')`, escala a L7
3. Necesita: middleware backend que NO valide/clamp el nivel (vulnerabilidad SSRF-like)
4. Defense in depth: `dome_iam.users.security_level` debe ser sole source of truth; middleware lee BD y setea SESSION_CONTEXT (nunca claim del JWT directamente)

**Recomendación:** auditar **TODOS** los puntos donde `sp_set_session_context('user_security_level', X)` se invoca. X debe venir de query a `dome_iam.users.security_level WHERE id=@user_id_from_validated_jwt`. NUNCA del JWT payload directamente.

---

## 4. Dimensión 4 — Mesh enjambre — Threat models

### Estado actual (verificado 2026-06-02 radiografía)

- 38 cajas (todas demo, `is_demo_data=1`)
- 0 cajas reales (`is_demo_data=0`)
- 0 mensajes en `mesh_offline_queue`
- 0 BTG redemptions
- 0 escalations
- **Mesh es greenfield diseñado pero no operativo**

### Threat models por patrón ADR-042

| Threat | Patrón afectado | Probabilidad H3 | Impacto | Mitigación actual | Gap |
|---|---|---|---|---|---|
| **Sybil attack** (caja maliciosa se hace pasar por N cajas) | PATRÓN-1, 2, 4, 6 | MEDIA | CRÍTICO | cosign signature por caja + cert único por caja_id | Falta CA interna PaverOS + cert rotation per box + INV-CAJA-CERT-UNIQUE |
| **Byzantine fault** (caja comprometida envía datos malformados al gossip protocol) | PATRÓN-6 (split-brain quorum) | BAJA-MEDIA | ALTO | Quorum mayoritario | Falta BFT consensus (Tendermint, HotStuff) — gossip protocol no es BFT robust |
| **Replay attack** (attacker replay NATS message firmado pero antiguo) | PATRÓN-1, 2 | ALTA | ALTO | UUID UNIQUE idempotencia | OK pero requiere INV-OUTBOX-NONCE-WINDOW (ej. <24h) — actualmente no documentado |
| **MITM federation** (Flower/FedProx federated learning — attacker intercepta gradientes) | ADR-036 federated learning | MEDIA | CRÍTICO (model poisoning) | TLS + cosign | Falta secure aggregation (Bonawitz et al. SecAgg) — gradientes hoy viajan en plano cifrado pero no agregados secret-shared |
| **BTG abuse** (attacker con biometría secuestrada redime BTG para override LOTO) | PATRÓN-4 | BAJA | CRÍTICO (override safety) | Quorum doble + IoC AMBER si ≥2 BTG/30min + Director escalado P0 | Falta liveness detection biométrica anti-spoofing (foto/máscara) + INV-BTG-LIVENESS |
| **NATS topic injection** (caja publica en topic ajeno) | PATRÓN-1, 2, 3 | MEDIA | ALTO | cosign verify Hub | Falta authz per-topic (NATS account isolation) — todos los caja_id usan misma cuenta NATS |
| **Cache LRU poisoning** (caja A inyecta blob malicioso a cache LRU de caja B) | PATRÓN-2 | BAJA | ALTO | cosign verify obligatoria | OK por diseño — confirmar implementación |
| **Mesh quorum split** (attacker provoca particion red para forzar minoría a read-only) | PATRÓN-6 | MEDIA | MEDIO (DoS) | Director Override L7 | Falta runbook P0 con tiempo decisión <15min |
| **Heartbeat starvation DoS** | PATRÓN-6 | ALTA | MEDIO | timeout 30s | Falta rate-limit por caja + alerta SIEM |

### BTG break-the-glass — abuse scenarios detallados

1. **Insider threat Director ROL47 L7**: el Director tiene override absoluto + es el único usuario real. Single point of failure humano. Mitigación: M-of-N quorum para BTG (e.g. Director + 1 testigo nombrado). Coste social: lentitud crítico. Trade-off pendiente decisión.
2. **Biometría coerced**: ataque físico Director firma BTG bajo coacción. Mitigación: panic-PIN (PIN diferente que registra BTG como `coerced=1` y dispara silent alarm).
3. **BTG offline persistente**: si Hub cae >15min y caja tiene fallback sneakernet, attacker que controle físicamente el sobre USB puede emitir BTG sin Hub. Mitigación: SBOM trimestral + auditoría sobres + INV-BTG-SNEAKERNET-INVENTORY.
4. **Token reuse cross-caja**: cosign signature válido para caja A redimido en caja B. Mitigación PATRÓN-4 §5 `caja_id_target` local verify — OK por diseño.

---

## 5. Dimensión 5 — Supply chain

### Python (FastAPI backend)

| Package | Versión | Riesgo conocido | Acción |
|---|---|---|---|
| fastapi==0.115.0 | 2026 H2 | CVE futuras posibles | Renovate auto-bump |
| python-jose[cryptography]==3.3.0 | **OBSOLETO** | CVE-2024-33663 (algorithm confusion), CVE-2024-33664 (DoS via crafted JWT) | **CRÍTICO: bumpear a 3.5+ o migrar a pyjwt[crypto]** |
| bcrypt==4.2.1 | 2025 | OK | Mantener |
| cryptography>=42.0.0 | 2025+ | Auto-upgrade | OK |
| pyodbc==5.1.0 / 5.2.0 | 2025 | OK | Mantener |
| msal==1.35.1 | 2025+ | OK (Microsoft Graph) | Mantener |
| paho-mqtt==2.1.0 | 2025 | OK | Mantener |
| webauthn>=2.0.0 | floating | OK | **Pin exacto + auto-bump** |
| numpy>=1.26.0 | floating | OK | Pin |

**Gaps supply chain Python:**

- ❌ **No hay SBOM** (CycloneDX o SPDX) generado en builds
- ❌ **No hay cosign signatures** de la imagen FastAPI/uvicorn
- ❌ **No hay pip-audit** en CI
- ❌ **No hay hashes pin** (`--require-hashes` no usado en requirements.txt)
- ❌ **Auto-bump no implementado** (Dependabot/Renovate)
- ❌ **`python-jose 3.3.0` es vulnerable a CVE-2024 conocidas**

### npm (frontend React)

| Package | Versión | Riesgo conocido | Acción |
|---|---|---|---|
| react==18.3.1 | 2024 | OK | Mantener |
| antd==5.21.0 | 2025 | OK | Mantener |
| axios==1.7.0 | 2024 | CVE-2024 SSRF — verificar | Bump 1.7.4+ |
| vite==5.3.4 | 2024 | OK | Bump 5.4+ |
| eslint==9.39.4 | 2026 | OK | Mantener |
| **react-is==19.2.6** | INCOHERENTE | React 18 con react-is 19 = peligroso | **Bumpear react 19 O downgrade react-is 18** |

**Gaps supply chain npm:**

- ❌ Sin `npm audit --production` en CI
- ❌ Sin `lockfile-lint` (validar resolved URLs e integrity hashes)
- ❌ Sin Sigstore cosign de bundles
- ❌ `node_modules` sin política de retención (~250 packages mínimo)

### Ollama LLM models

| Modelo custom | Hash registry | Cosign |
|---|---|---|
| `paverbd-unified:72b` | ? | ❌ sin cosign |
| `paverbd-experts:7b` | ? | ❌ sin cosign |
| `paverbd-security:8b` | ? | ❌ sin cosign |
| `paverbd-mantenimiento:7b` | ? | ❌ sin cosign |

**Gap crítico LLM:** un modelo LLM compromised (poisoned via training data exfil) podría:
- Producir queries SQL maliciosas (NL→SQL via INV-NLSQL-VALID protege)
- Recomendar acciones inseguras (override safety, bypass calibración)
- Filtrar datos sensibles en `ai.messages` (5.6M tokens almacenados)

Mitigación propuesta:
- SHA-256 hash de cada model file
- Cosign signature emitida en `paverbd-experts` build pipeline
- INV-LLM-MODEL-INTEGRITY: verifica hash antes de cargar
- Air-gap network egress de cajas con LLM (sin Internet, ya implícito en ADR-025)

### Tampering detection 50 años

Propuesta: registry inmutable interno (similar Sigstore Rekor) — append-only ledger de TODOS los SBOM + signatures + hashes desde día 0 hasta 2076. Una entrada en blockchain interna PaverOS (PoS, no PoW) ancla cada release. Sucesor del Director puede verificar bit-a-bit que un binario 2076 deriva de un build 2026 firmado.

---

## 6. Dimensión 6 — Audit chain integrity

### Estado verificado (2026-06-03)

| Métrica | Valor | Estado |
|---|---:|---|
| `dbo.audit_ledger` total | 5 628 913 | OK |
| Con `current_hash` poblado | 5 628 892 | OK 99.9996% |
| Con `current_hash IS NULL` | **21** | ❌ últimos 21 audits sin hash |
| Con `previous_hash IS NULL` (audit_id > 1) | **21** | ❌ cadena rota en últimos 21 |
| Hash algoritmo | SHA-256 (64 hex chars verificado) | OK |
| `INV-AUDIT-HASH-CHAIN` severity | CRITICAL | OK config |
| **¿INV pasando?** | NO — 21 violaciones detectables | ❌ CRITICAL |

### Problema raíz

Los 21 últimos audits incluyen INSERT en `box00_adn.staff`, `ai.audit_anomalies`, `dbo.audit_ledger` y son auto-referentes (audit_ledger auditando inserts en audit_ledger crea recursión). El trigger genera la fila pero el hash no se computa — probable TRY/CATCH silencioso o trigger order bug.

### Recomendación

- INV `INV-AUDIT-HASH-CHAIN` debe estar **ENFORCING** (bloquear inserts si hash chain rota), no solo informativo
- Procedure `sp_audit_chain_verify` nightly que recomputa SHA-256 de TODA la cadena y compara hash final con anchor
- **Blockchain anchoring** (opcional, alto valor): cada 24h, publish hash chain head en blockchain pública (Bitcoin OP_RETURN o Ethereum L2) — coste ~5€/día, valor probatorio AEPD/IATF/legal

### SHA-256 vs Post-quantum (Grover)

SHA-256 → 128 bit effective security cuántica. Suficiente para 30-50 años. Pero si se requiere security level 256 cuántico:

- SHA-384 (FIPS 180-4) → 192 bit cuántico
- SHA-3-512 (FIPS 202) → 256 bit cuántico
- BLAKE3 (no FIPS pero performance superior)

**Decisión propuesta:** migrar audit_ledger a SHA-3-512 en 2030 (junto con migración PQC general).

---

## 7. Dimensión 7 — Zero-trust 50 años

### Hoy (perimétrico + RLS)

- Nginx HTTPS TLS 1.3 en perimeter (HTTP/2)
- FastAPI uvicorn singleton tras nginx
- Auth 3-capas (Sprint 1.A BD lista; 1.B/1.C/2.A/2.B/3 en flight)
- RLS 4-dim por SESSION_CONTEXT (dim 3)
- WebAuthn FIDO2 implementado (`webauthn` package + `auth.webauthn_challenges`)
- 0 enrollments MFA actuales (`dome_iam.mfa_enrollments` 0 rows)

### Gaps zero-trust

| Gap | Severidad | Propuesta |
|---|---|---|
| **Sin service mesh mTLS rotativo** entre microservicios | MEDIO | SPIFFE/SPIRE + Envoy sidecars (cuando microservicios surjan) |
| **Inter-worker comunicación sin auth** (27 workers Python) | ALTO | mTLS o JWT short-lived per worker — INV-WORKER-AUTH |
| **Direct DB Windows Auth** desde FastAPI | MEDIO (single tenant OK) | Migrar a Managed Service Account o gMSA |
| **Sin device posture validation** | MEDIO | Endpoint integrity check antes de issue JWT |
| **JWT TTL no documentado** (norma exige "corto") | ALTO | TTL=15min + refresh token rotativo |
| **No hay continuous authentication** | MEDIO | Re-validate cada 5min con behavioral_profiles (ya existe schema!) |

### Roadmap zero-trust 50 años

```
2026 Q4: Activar dome_iam.behavioral_profiles realtime; INV-AUTH-BEHAVIORAL
2027 Q2: SPIFFE/SPIRE PoC para mesh inter-box (cuando 5+ cajas reales)
2028 Q1: Service mesh Linkerd o Istio entre worker pods (si k8s)
2029 Q4: Continuous adaptive trust score por session
2030: zero-trust migrar a PQC-resistant tokens
2035+: passwordless 100% (FIDO2 + biometric + hardware key)
```

---

## 8. Dimensión 8 — Biometría

### Estado actual (2026-06-03)

| Métrica | Valor |
|---|---|
| `box00_adn.staff_biometrics` filas activas | 3 (revoked_at IS NULL) |
| `dbo.biometric_audit_log` eventos | 5 536 304 |
| `dbo.biometric_audit_log` distinct staff | 28 |
| Hash algoritmo biométrico | SHA-512 |
| `dome_iam.mfa_enrollments` activas | **0** |
| `auth.webauthn_challenges` (FIDO2) | tabla existe |

### Issues identificados

1. **Templates SHA-512 plano**: el campo `biometric_hash VARCHAR(128)` almacena SHA-512 hex (128 chars). NO es FIDO2-grade (FIDO2 usa CTAP2 + secure element). Si la BD se filtra, los hashes biométricos son útiles para template reconstruction attacks (Maiorana et al. demostraron template reversal). Mitigación:
   - **Salt + HMAC-SHA-512** con key en HSM (separado de BD)
   - **Cancelable biometrics** (transformación irreversible randomizada por staff)
   - **Liveness detection** a nivel hardware (3D Face ID, FAP60+)

2. **Cero MFA enrollments en NORMAL**: 0 staff tiene MFA activado en `dome_iam.mfa_enrollments`. Cuando entren operarios reales, debe ser **obligatorio**.

3. **Anti-spoofing 50 años**: hoy SHA-512 hash con algoritmo proprietary. En 50 años los lectores biométricos cambiarán 5-10 veces. Template format obsoletion. Necesita:
   - **ISO/IEC 19794** template format (estándar internacional)
   - **CBEFF** wrapping (Common Biometric Exchange File Format)
   - **Versioning explícito** `template_format_version` (no existe en schema actual)

4. **GDPR Art. 9** datos especiales — biometría es categoria especial. Hoy:
   - ✅ RLS por company
   - ✅ Audit log
   - ❌ Sin justificación legal explícita stored (consentimiento + finalidad)
   - ❌ Sin retención policy (no se borran templates revoked >X años)

### Recomendaciones

- V702 ALTER `staff_biometrics` ADD `template_format_version`, `template_format_standard='ISO19794-2'`, `cancelable_seed_uuid`, `liveness_score`, `gdpr_consent_id`
- INV `INV-BIOM-TEMPLATE-FORMAT-V1` enforced
- INV `INV-BIOM-LIVENESS-MIN-SCORE` >= 0.85
- Procedure `sp_purge_revoked_biometrics` after 90 days revoked

---

## 9. Dimensión 9 — GDPR / LOPD evolución

### Estado actual

| Item | Estado |
|---|---|
| RLS company-level | ✅ |
| Audit log accesos sensibles | ✅ (`rrhh.sensitive_data_access_log` + `_outbox` por ADR-042 PATRÓN-5) |
| GDPR purge (Art. 17) | ✅ `INV-GDPR-PURGE-OK` + `INV-GDPR-OVERDUE` |
| Pseudonimización | ✅ (`security.gdpr_pseudo_salt` + INV-018 preserva id) |
| Consent log | ✅ `compliance.gdpr_consent_log` |
| DPIA (Art. 35) | ⚠️ no encontrado documento DPIA formal |
| DPO designado | ⚠️ no encontrado registro |
| Data transfer impact (SCCs) | ⚠️ no aplica si todo on-prem |
| **AI Act EU 2024** | ❌ no cubierto (schema `ai.*` con 46 tablas — high-risk system?) |

### AI Act gap análisis

EU AI Act (Reglamento 2024/1689) clasifica sistemas IA por riesgo. PaverOS schema `ai.*` con:
- `ai.predictions` (decisiones automatizadas)
- `ai.messages` 36k conversations (procesamiento dato personal RRHH)
- NL→SQL predictions afectan workforce management
- Mantenimiento predictivo afecta safety (alto riesgo)

→ Probablemente **HIGH-RISK AI system** según Annex III. Requiere:
- Sistema gestión riesgos (Art. 9) — no documentado
- Data governance (Art. 10) — parcial
- Documentación técnica (Art. 11) — Biblias OK
- Transparencia (Art. 13) — ❌
- Human oversight (Art. 14) — HITL ✅
- Accuracy/robustness (Art. 15) — INV existen
- Registro UE (Art. 49) — ❌
- CE marking — ❌
- Post-market monitoring (Art. 72) — `audit_anomalies` parcial

### Evolución 50 años

- 2026-2030: AI Act enforce (Aug 2026), DSA, DMA
- 2030-2040: GDPR 2.0 esperado, federated learning regulado
- 2040-2050: derechos cognitivos/neurológicos (proyectos de ley UN); biometría comportamental
- 2050-2076: marco totalmente diferente — diseño futuro-proof requiere abstracciones (consent vault, purpose binding, retention policy as code)

### Recomendaciones quick wins

- Crear `compliance.ai_act_registry` + worker AI Act self-assessment
- `compliance.dpia_records` table + DPIA inicial documentado
- Designar DPO formalmente en `compliance.role_assignments` (rol DPO)
- INV `INV-AI-ACT-HIGH-RISK-DOC` enforce documentación

---

## 10. Dimensión 10 — Disaster Recovery + Ransomware

### Estado verificado (2026-06-03)

| Item | Estado |
|---|---|
| Último FULL backup | 2026-06-02 06:59 UTC (msdb.backupset) |
| Último DIFF | 2026-06-03 09:02 UTC |
| Último LOG backup | 2026-06-03 09:41 UTC |
| FULL ENC file local | `F:\PaverOS\GrupoPaver\core\database\backups\full\PaverBD_FULL_ENC_20260603083034.bak` 1.31 GB |
| Last DR drill | 2026-06-03 (passing) |
| Drill types | PITR PASSED, FAILOVER PASSED, full restore PASSED |
| Cert backup `.cer/.pvk` en `.secrets/tde/` | ✅ 1026 + 1788 bytes |
| Master key v529 backup | ✅ 2367 bytes en `.secrets/` |
| `compliance.it_health_log` last 7d | **0 entries** ❌ |
| Iron Mountain offsite | ❌ pending (radiografía sec 8) |
| WORM storage | ❌ no implementado |
| Air-gapped backup | ❌ todo en F:\ misma máquina (PAVER-TEC-6) |

### Vectores ransomware

| # | Vector | Probabilidad | Impacto | Mitigación |
|---|---|---|---|---|
| RW-01 | Encrypt local F:\ — ALL backups en F:\ + BD en F:\ → ransom totalfallo | ALTA | CRÍTICO | **3-2-1 rule: offsite immutable backup mandatory** (Iron Mountain o Cloudflare R2 + Object Lock) |
| RW-02 | Compromise Director account (única L7 real) | MEDIA | CRÍTICO | Director MFA obligatorio (hoy 0 enrollments) + hardware key Yubikey + escrow recovery codes |
| RW-03 | Compromise NSSM service account → stop services + corrupt DB | MEDIA | ALTO | Servicios con dedicated low-privilege gMSA; LOLBins blocked; AV+EDR baseline |
| RW-04 | Encrypt `.bak` files con sus propias keys (TDE bypassed si attacker controla SQL server) | MEDIA | CRÍTICO | **Immutable backup storage** + integrity hash external + early detection canary files |
| RW-05 | LLM model files encrypted (Ollama) | BAJA | MEDIO | Models en air-gap dedicated storage + hash registry |
| RW-06 | Backup encryption cert lost → backups unreadable | BAJA | CRÍTICO | `PaverBD_Backup_Cert_2026` `.pvk` en `.secrets/` Director-only + Iron Mountain + procedure sneakernet trimestral |
| RW-07 | NTFS perms compromised + attacker `takeown` | BAJA | CRÍTICO | Filesystem audit logs + alerting | 

### RTO/RPO breakdown (plan response ransomware)

| Fase | Objetivo | Acción |
|---|---|---|
| T+0 (detección) | <5min | EDR alert + worker `ransomware_canary` (proponer V703) detecta encryption file canaries en F:\PaverBD\* |
| T+5min (containment) | <10min total | Stop-Service `PaverOS-Backend`, `PaverOS-Nginx`, `SQLSERVER`; disconnect F:\ shares; aislar PAVER-TEC-6 de LAN |
| T+15min (assessment) | <30min total | Inventory affected files (Director); confirm BD integrity via DBCC CHECKDB tail-log backup |
| T+30min (recovery prep) | <1h total | Hub Sync Service confirm cajas mesh status (modo DEGRADED_OPERATIONAL); director_escalations P0 abierto |
| T+1h (restore) | <4h RTO | Restore último FULL+DIFF+LOG en máquina alternativa (PAVER-DR o equivalente); reconnect cajas mesh; smoke INV |
| T+4h (resume) | <8h RTO total | SYSTEM_MODE=IMPLEMENTACION mientras forense; gradual return NORMAL |
| RPO | <15min | LOG backups cada 15min mínimo (verify hoy) |

### Defensas faltantes críticas

1. **Offsite immutable backup** (Iron Mountain o S3 Object Lock): radiografía 2026-06-02 sección 8 lo lista como pending
2. **Canary files** + worker detection
3. **EDR baseline** (CrowdStrike, SentinelOne, Defender ATP) — sin evidencia instalado
4. **Network segmentation OT/IT** (norma Exp 47 — sin evidencia mqtt-bridge whitelist activo)
5. **Recovery testing** mensual (drill 2026-06-03 PASS pero ¿periodicidad?)
6. **Communications plan** P0 (notificación cliente, AEPD, INCIBE)

---

## TOP 10 vectores de ataque (probabilidad × impacto × tiempo)

| # | Vector | Prob | Imp | Tiempo a explotación | CVSS 4.0 | Acción |
|---|---|---|---|---|---:|---|
| 1 | **RLS-01 fail-open SESSION_CONTEXT NULL** (cross-tenant total) | ALTA | CRÍTICO | inmediato regresión | **9.1** | Quick win 1 |
| 2 | **Audit hash chain 21 NULL recientes** | confirmado | CRÍTICO | inmediato | **8.7** | Quick win 2 |
| 3 | **`python-jose==3.3.0` CVE-2024-33663/33664** | ALTA | CRÍTICO | inmediato (público) | **8.6** | Quick win 3 |
| 4 | **JWT secret en .env, never rotated** | ALTA | ALTO | meses | **8.2** | Quick win 4 |
| 5 | **HNDL backups RSA-2048** (50y data) | MEDIA | CRÍTICO | 2030-2040 | **8.0** | Roadmap PQC |
| 6 | **`security.cryptographic_keys` 0 filas + JWT no inventariado** | ALTA | ALTO | meses | **7.8** | Quick win 5 |
| 7 | **Offsite immutable backup ausente** (ransomware single-site) | MEDIA | CRÍTICO | meses | **7.7** | Quick win 6 |
| 8 | **Cero MFA enrollments** (Director cuenta única L7) | ALTA | CRÍTICO si compromise | meses | **7.6** | Quick win 7 |
| 9 | **Pool reuse cross-tenant SESSION_CONTEXT leak** | MEDIA | CRÍTICO | refactor regresión | **7.5** | Gate Sprint 2.A |
| 10 | **LLM model integrity sin cosign + sin hash registry** | BAJA-MEDIA | ALTO | 1-2 años | **6.8** | Inversión 5y |

---

## TOP 10 quick wins 6 meses (esfuerzo bajo, impacto alto)

| # | Quick win | Esfuerzo | Impacto | Owner | Norma |
|---|---|---|---|---|---|
| 1 | Crear `fn_rls_dept_company_demo_strict` (fail-closed) + INV-RLS-FAIL-CLOSED-COVERAGE + gate CI | 2d | CRÍTICO | DBA + SecOps | NIST CSF PR.AC-4 |
| 2 | Reparar 21 hashes NULL en audit_ledger + procedure sp_audit_chain_verify nightly + INV ENFORCING | 1d | CRÍTICO | DBA | IATF §7.5.3.2 |
| 3 | Bumpear `python-jose` a 3.5+ o migrar a `pyjwt[cryptography]==2.10+` | 1d | CRÍTICO | Backend dev | NIST SP 800-218 SSDF |
| 4 | Rotar JWT secret + procedure sp_rotate_jwt_secret + log en `dbo.jwt_rotation_audit` | 2d | ALTO | SecOps | ISO 27001 A.9.4.3 |
| 5 | Poblar `security.cryptographic_keys` con TODOS los keys + INV-CRYPTO-KEYS-COMPLETE | 2d | ALTO | SecOps | ISO 27001 A.10.1 |
| 6 | Configurar Iron Mountain (o equivalente offsite immutable) + procedure semanal | 5d | CRÍTICO | Director + SecOps | NIS2 Art. 21 |
| 7 | Activar MFA obligatorio Director + Yubikey hardware + escrow recovery | 1d | CRÍTICO | Director | NIST CSF PR.AC-7 |
| 8 | Implementar SBOM CycloneDX en CI (pip-audit + npm audit) | 3d | ALTO | DevOps | NIST SP 800-218 SSDF |
| 9 | INV-LLM-MODEL-INTEGRITY (SHA-256 hash de model files + cosign) | 2d | ALTO | AI ops | EU AI Act Art. 15 |
| 10 | EDR baseline en PAVER-TEC-6 (Defender ATP mínimo) + filesystem audit log | 2d | ALTO | Director + IT | IEC 62443-3-3 SR 6.2 |

**Total estimado:** ~21 días persona, alcanzable en 6 meses con 1 SecOps + Director.

---

## TOP 10 inversiones 5 años (hardware/software/training)

| # | Inversión | Coste estimado | Plazo | ROI seguridad |
|---|---|---|---|---|
| 1 | **HSM físico** (Thales Luna o YubiHSM2) para cosign keys + master key escrow | 3-15 K€ | 2027 Q1 | CRÍTICO — elimina master key disk exposure |
| 2 | **Iron Mountain custodia trimestral** (sneakernet certs + USB) | 1 K€/año | 2026 Q4 | CRÍTICO — DR pre-quantum |
| 3 | **EDR enterprise** (CrowdStrike Falcon o SentinelOne) | 2-5 K€/año | 2026 Q4 | ALTO — ransomware detection + IR |
| 4 | **SIEM/SOAR** (Wazuh OSS o Microsoft Sentinel) | 0-10 K€/año | 2027 H1 | ALTO — correlation 38 cajas |
| 5 | **PQC openssl OQS provider** + 1 cert hybrid PoC | dev 10d | 2027 Q2 | ALTO — Mosca's theorem coverage |
| 6 | **Service mesh** (Linkerd o Istio) cuando microservicios surjan | dev 30d | 2028 Q1 | MEDIO — zero-trust real |
| 7 | **DR site secundario** (PAVER-DR — replica BD + cajas espejo) | 20-40 K€ hw + 5 K€/y | 2027-2028 | CRÍTICO — single-site eliminate |
| 8 | **Penetration testing externo** anual (CREST o OSCP firm) | 8-15 K€/año | 2026 Q4 | ALTO — red team validation |
| 9 | **Training SecOps + DBA** (SANS GIAC, CISSP renewal Director) | 5 K€/año | continuo | ALTO — competencia interna |
| 10 | **Quantum-safe TDE migration project** (re-encrypt 50y archives) | dev 60d + audit | 2030-2032 | CRÍTICO — futuro-proof |

**Total 5 años:** ~80-150 K€ inversión OPEX + CAPEX. Alineado con presupuesto 230-315 K€ enjambre objetivo (project_paveros_arquitectura_enjambre_objetivo.md).

---

## Roadmap post-quantum migration con fechas

```
2026 Q3 ────────────────────────────────────────────────────────────────────────
        Inventory dim 1+2: poblar security.cryptographic_keys (Quick win 5)
        SBOM en CI (Quick win 8)

2027 Q1 ────────────────────────────────────────────────────────────────────────
        Rotación TDE cert (sucesor 10y) — todavía RSA pero documented procedure
        PoC openssl 3.5 OQS provider en dev env
        HSM físico operativo

2027 Q4 ────────────────────────────────────────────────────────────────────────
        Hybrid TLS X25519+ML-KEM-768 en nginx (canary mode, fallback RSA OK)
        Validation Sprint 2.A pool-reset CRITICAL

2028 H1 ────────────────────────────────────────────────────────────────────────
        WebAuthn passkey upgrade PQ-ready (cuando vendors ofrezcan)
        Service mesh zero-trust PoC

2029 Q4 ────────────────────────────────────────────────────────────────────────
        ⚠️  Cutoff: emit nuevos certs SOLO en PQC (ML-DSA-65 + SPHINCS+-256s
            archival). RSA-2048 ya legacy.
        Re-emit Backup Cert con hybrid PQ envelope.

2030 Q2 ────────────────────────────────────────────────────────────────────────
        Re-cifrar TODOS los backups históricos con ML-KEM-768 wrap.
        Audit chain migrate SHA-256 → SHA-3-512.

2032 Q4 ────────────────────────────────────────────────────────────────────────
        Auditoría externa NIST SP 800-208 compliance.
        Decommission de TODOS los keys RSA-2048 que no protejan datos
        retención <5 años.

2035 Q1 ────────────────────────────────────────────────────────────────────────
        CNSA 2.0 compliance: 100% PQC. RSA/ECDSA prohibido.
        Audit ledger ya 100% SHA-3-512 con anchoring blockchain.

2040 ──────────────────────────────────────────────────────────────────────────
        Revisión generacional: ¿NIST PQC round 5 nuevos algoritmos?
        Migración a sucesores si Kyber/Dilithium debilitados (improbable
        pero plan B obligatorio).

2050 ──────────────────────────────────────────────────────────────────────────
        Sucesor Director firmando bajo nueva CA PQC v3.
        50% del data corpus original encriptado por algoritmos PQ-2030.

2076 Q2 ──────────────────────────────────────────────────────────────────────
        PaverBD_Backup_Cert_2026 expira (50 años). Sucesor PQC opera
        desde décadas atrás. Backup original cifrado con RSA-2048 ya
        descifrable hace décadas — pero datos cifrados PQC desde 2030
        siguen seguros.
```

---

## Plan response ransomware — RTO breakdown

Ver dimensión 10 §RTO/RPO. Resumen:

| Fase | Objetivo tiempo | Owner |
|---|---|---|
| Detección | <5min | EDR + canary worker |
| Containment | <10min total | SecOps + Director |
| Assessment | <30min total | DBA |
| Recovery prep | <1h total | DBA + SecOps |
| Restore | <4h RTO | DBA |
| Resume | <8h RTO total | Director |
| RPO | <15min | LOG backup chain |

**Pre-requisitos críticos faltantes:** offsite immutable, EDR, canary, DR site, runbook drilled.

---

## INV ciberseguridad nuevas propuestas (V701+)

| Code | Severity | Category | Verification query (resumida) |
|---|---|---|---|
| `INV-RLS-FAIL-CLOSED-COVERAGE` | CRITICAL | seguridad | tablas críticas (rrhh/médico/biométrico/financiero) NO usan fn que tenga `OR ... IS NULL` |
| `INV-AUDIT-HASH-NO-NULL` | CRITICAL | security | `SELECT COUNT(*) FROM dbo.audit_ledger WHERE audit_id>1 AND (current_hash IS NULL OR previous_hash IS NULL)` esperado=0 |
| `INV-CRYPTO-KEYS-COMPLETE` | CRITICAL | security | `SELECT COUNT(*) FROM security.cryptographic_keys WHERE is_active=1` >= 10 (TDE+DEK+JWT+TLS+5×cosign+biom HMAC) |
| `INV-JWT-ROTATION-90D` | HIGH | security | `MAX(last_rotated_at)` JWT secret > GETDATE()-90d |
| `INV-TDE-CERT-EXP-30D` | CRITICAL | security | cert TDE no expira en <30 días sin successor planificado |
| `INV-MFA-DIRECTOR` | CRITICAL | iam | Director MUST have active MFA enrollment |
| `INV-BACKUP-OFFSITE-7D` | CRITICAL | dr | última copia Iron Mountain offsite <7 días |
| `INV-EDR-ACTIVE` | HIGH | security | EDR running con last heartbeat <5min |
| `INV-SBOM-FRESH` | MEDIUM | supply | SBOM CycloneDX generated <30 días |
| `INV-LLM-MODEL-INTEGRITY` | HIGH | ai | hash SHA-256 model files coincide con registry firmado |
| `INV-BIOM-LIVENESS-MIN` | HIGH | biom | promedio liveness_score últimos 100 logins >= 0.85 |
| `INV-BIOM-TEMPLATE-FORMAT` | MEDIUM | biom | TODOS los templates tienen template_format_version IS NOT NULL |
| `INV-PQC-INVENTORY` | MEDIUM | crypto | tabla pqc_migration_status mantiene un row por algoritmo legacy con fecha cutoff |
| `INV-AI-ACT-HIGH-RISK-DOC` | HIGH | compliance | si schema ai.* contiene high-risk system, doc DPIA presente |
| `INV-CAJA-CERT-UNIQUE` | HIGH | mesh | cada caja_id tiene cert único + cosign único |
| `INV-NATS-TOPIC-AUTHZ` | HIGH | mesh | NATS account isolation per box verificable |
| `INV-BTG-LIVENESS` | CRITICAL | mesh | BTG redenciones tienen liveness_score >= 0.85 |
| `INV-SESSION-CTX-READONLY` | CRITICAL | seguridad | sp_set_session_context invocations usan @read_only=1 |
| `INV-WORKER-AUTH` | HIGH | seguridad | inter-worker traffic JWT-authenticated |
| `INV-RANSOMWARE-CANARY` | HIGH | dr | canary files presentes + worker monitoring activo |

**Total propuesto:** 20 nuevas INV → llevaría 203 → 223 active.

---

## Migraciones V701+ propuestas para hardening

| Versión | Propósito | Esfuerzo | Prioridad |
|---|---|---|---|
| **V701** | Poblar `security.cryptographic_keys` + INSERT 10+ filas (TDE/DEK/JWT/TLS/cosign×5/biom HMAC); INV-CRYPTO-KEYS-COMPLETE | 2d | P0 |
| **V702** | Backfill audit_ledger 21 hashes NULL + procedure `sp_audit_chain_verify` + alter INV ENFORCING | 1d | P0 |
| **V703** | `dbo.ransomware_canary_files` registry + worker; INV-RANSOMWARE-CANARY | 2d | P0 |
| **V704** | `staff_biometrics` ADD template_format_version, cancelable_seed_uuid, liveness_score, gdpr_consent_id; INV-BIOM-TEMPLATE-FORMAT + INV-BIOM-LIVENESS-MIN | 3d | P1 |
| **V705** | `compliance.dpia_records` + `compliance.ai_act_registry` + INV-AI-ACT-HIGH-RISK-DOC | 2d | P1 |
| **V706** | `compliance.pqc_migration_status` registry + sentencia roadmap | 1d | P2 |
| **V707** | `fn_rls_dept_company_demo_strict` fail-closed + INV-RLS-FAIL-CLOSED-COVERAGE | 2d | P0 |
| **V708** | `dbo.jwt_rotation_audit` enforce uso + procedure `sp_rotate_jwt_secret` + INV-JWT-ROTATION-90D | 2d | P0 |
| **V709** | `dome_sec.cert_backups` actualizar paths (.secrets/tde/) + INSERT Backup_Cert_2026 + INV-CERT-BACKUP-PATH | 1d | P1 |
| **V710** | `dome_iam.mfa_enrollments_required` policy table + trigger force MFA Director | 1d | P0 |
| **V711** | `compliance.sbom_history` (CycloneDX JSON-LD storage) + INV-SBOM-FRESH | 2d | P1 |
| **V712** | `dome_sec.llm_model_registry` (hash + cosign + version) + INV-LLM-MODEL-INTEGRITY | 2d | P1 |
| **V713** | `dome_sec.edr_heartbeat` + INV-EDR-ACTIVE | 1d | P1 |
| **V714** | `dome_dr.offsite_backup_log` + INV-BACKUP-OFFSITE-7D | 2d | P0 |
| **V715** | `dome_sec.worker_auth_tokens` + INV-WORKER-AUTH | 3d | P2 |
| **V716** | `auth.session_context_audit` trigger sp_set_session_context override + INV-SESSION-CTX-READONLY | 3d | P0 |

**Total estimado:** 30 días persona; 16 migraciones; alineable Sprint 2026 Q3-Q4.

---

## Concilio mini — 7 expertos firmantes

### Rol 3 — Especialista en Ciberseguridad Industrial (obsesión IAM)

**Firma.** El análisis cubre las 10 dimensiones requeridas. RLS fail-open SESSION_CONTEXT NULL es el hallazgo más urgente (CVSS 9.1) — encaja con mi obsesión "Gestión de Identidades y Accesos" porque sin SESSION_CONTEXT estricto cualquier query queda sin identidad imputable. Quick win #1 (fn_rls_dept_company_demo_strict) debe priorizarse antes de aumentar staff real.

### Rol 18 — Abogado de Propiedad Industrial y Protección de Datos (obsesión Seguridad Jurídica)

**Firma con observación.** Cobertura GDPR/LOPD aceptable. AI Act gap es serio — la empresa puede ser sujeta a CE marking obligatorio. Recomiendo V705 (compliance.dpia_records + ai_act_registry) como P0, no P1, dada la fecha enforcement Agosto 2026. Necesitamos DPO formalmente designado en BD.

### Rol 19 — QA/Tester Forense (obsesión Escenario Fallo Catastrófico)

**Firma.** Plan response ransomware con RTO breakdown es realista. PERO el escenario "Director account compromise + único L7" es catastrófico y mi obsesión exige verificarlo: recomiendo Yubikey + 2-of-3 quorum para BTG (Director + testigo + sucesor) no solo Director solo. Quick win #7 insuficiente; necesita M-of-N quorum.

### Rol 23 — Arquitecto Continuidad Digital y Arqueología Datos (obsesión Obsolescencia Formatos)

**Firma con preocupación.** Roadmap PQC realista — `cutoff 2029 Q4` es buen target (CNSA 2.0 dice 2033 pero antes mejor). Biometría templates ISO/IEC 19794 P1 correcto — sin versioning no podemos leer templates 2026 en 2056. Añadir backward compatibility test suite anual.

### Rol 38 — Experto en ISO/IEC 25010 (obsesión Mantenibilidad Largo Plazo)

**Firma.** 16 migraciones V701-V716 son aditivas, reversibles, idempotentes. Cero parches, cero duplicación. 20 INV nuevas elevan total 203→223 — sigue patrón ADR-008 BD Perfecta. Mantenibilidad 50 años preservada.

### Rol 41 — Experto ISO/IEC 30186:2025 Gobernanza IA Gemelos Digitales (obsesión Fidelidad Gemelo)

**Firma con énfasis.** AI Act gap + LLM model integrity sin cosign es alineable con mi obsesión. Sin INV-LLM-MODEL-INTEGRITY, un attacker que reemplace `paverbd-unified:72b` puede corromper el "gemelo digital" decisional. V712 P1 debe ser P0 cuando entren cajas reales.

### Rol 47 — SecOps Industrial CISSP/IEC 62443 (obsesión Defensa en Profundidad)

**Firma con condiciones.** El análisis cumple mis 3 tests (resiliencia/blast radius/detección). PERO: (a) cero MFA enrollments es inaceptable — V710 P0 inmediato; (b) EDR ausente en PAVER-TEC-6 (mi obsesión IEC 62443-3-3 SR 6.2) — quick win #10 inmediato; (c) offsite immutable backup es bloqueante para SYSTEM_MODE=NORMAL operativa con operarios reales — sin esto, no firmo el paso a NORMAL.

---

## Veredicto final del Concilio

**APROBADO con 7 firmas.** Roadmap 50 años coherente con Constitución PaverOS + ADR-025 + ADR-042. Condiciones para SYSTEM_MODE=NORMAL con operarios reales:

1. Quick wins 1-3 (RLS strict + audit chain reparado + python-jose bump) — **antes de cualquier operario L1+**
2. Quick wins 4-7 (JWT rotation + crypto keys inventory + offsite + MFA) — **antes de cualquier operario L3+**
3. Quick wins 8-10 (SBOM + LLM integrity + EDR) — **antes de Hub hardware ramp-up**
4. V701-V710 P0 — **antes de H3 POC**

**Sin estas condiciones cumplidas, el Concilio NO firma el paso a NORMAL con operarios reales.** La postura actual `MEDIO con bolsas CRÍTICAS` es aceptable solo en SYSTEM_MODE=IMPLEMENTACION con Director como único usuario activo real (estado actual 2026-06-03).

---

## Referencias cruzadas

- `F:\PaverOS\GrupoPaver\docs\concilio\47_expertos_concilio_canonico.md`
- `F:\PaverOS\GrupoPaver\docs\concilio\47_expertos_fichas_46_47.md` (Exp 47 obsesiones)
- `F:\PaverOS\GrupoPaver\docs\adr\ADR-042-mesh-degraded-mode-offline-outbox.md`
- `F:\PaverOS\GrupoPaver\audits\2026-06-02-radiografia-bd-enjambre-completa.md`
- `F:\PaverOS\GrupoPaver\Normas\04-Seguridad-Compliance\*` (7 normas)
- `F:\PaverOS\GrupoPaver\audits\2026-05-29-analisis-informe-externo-seguridad.md` (predecesor)
- `F:\PaverOS\GrupoPaver\audits\2026-06-03-disaster-recovery-brief.md` (complementario)
- ADRs invocadas: 005 (RLS doble marca), 008 (BD Perfecta), 011 (Pool watchdog), 025 (enjambre Hub-Cajas), 029 (matriz réplica), 031 (TDE backup cert), 033 (OWASP A1-A10), 036 (mesh federated learning), 042 (mesh degraded mode)
- Standards: **NIST CSF 2.0** (PR.AC, PR.DS, PR.IP, DE.CM, RS.RP), **IEC 62443-3-3** (SL2 SR 1-7), **ISO/IEC 27001:2022** (A.5-A.18), **IATF 16949 §7.5.3** (control documents/registros), **NIST FIPS 203/204/205** (PQC), **NIST SP 800-208** (stateful hash sig), **NIST SP 800-218 SSDF**, **EU AI Act 2024/1689**, **GDPR Art. 9/17/30/35**, **NIS2 Art. 21**

---

*Documento generado 2026-06-03 por Sonnet-LL actuando como Experto 3 + Experto 47 del Concilio PaverOS. Read-only — sin modificaciones BD/código. Trabajo autónomo según mandato Director Xavier Fontcuberta.*
