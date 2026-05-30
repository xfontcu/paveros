# Concilio 46 Expertos — Contenido Operativo Cajas Enjambre

**Pregunta Director 2026-05-30**: *"¿qué proponen los expertos, qué deberían contener las cajas para que PaverOS funcione perfectamente?"*

**Marco**: ADR-025 enjambre Hub-Cajas air-gapped + ADR-036 mesh + Constitución PaverOS.

---

## Resumen ejecutivo

Propuesta consolidada Concilio: **15 carpetas operativas** por caja (vs 6 actuales scaffolder) + plantilla README enriquecida + mapeo "qué experto firma qué".

**Cambio clave**: pasar de esqueleto burocrático a **caja funcional autocontenida** que pueda operar air-gapped 24/7 si el Hub cae 60min (RTO ADR-027).

---

## Estructura propuesta por caja (15 subdirs)

```
caja-NN-<departamento>/
├── README.md                  Contract público + estado migración H3
├── MANIFEST.yaml              Metadata estructurada (machine-readable)
├── config/                    Parámetros runtime + secretos (cifrados TDE)
├── secrets/                   Claves locales + tokens (sealed-secrets pattern)
├── modelos-ia/                Modelos Ollama locales del dominio
├── datos-locales/             Réplicas RO del Hub (RLS preservado)
├── telemetria-push/           Schemas + rutinas para canal inverso
├── canales-mesh/              Configuración peers + subscriptions NATS
├── runbooks/                  Operativa diaria + incidentes + DR
├── experts/                   Biblias normativas + firmas concilio
├── invariantes/               Checks BD + smoke tests caja-específicos
├── scripts/                   Workers Python + cronjobs locales
├── compliance/                Evidence packs auditor (IATF/ISO/TISAX)
├── ui-overrides/              Layout específico caja (ui.device_profiles)
└── logs/                      Loki forwarder + filtros locales
```

---

## Detalle qué meter en cada subdir (Concilio firma)

### 1. `README.md` (Experto 30 Arquitecto SW + 46 PGO)

Contract público de la caja. Plantilla actual válida + añadir:
- **Diagrama secuencia** entradas/salidas Hub-mesh
- **Lista invariantes BD** que esta caja garantiza (`INV-CAJA-NN-*`)
- **SLO operativos**: RTO, RPO, p95 latencia, disponibilidad esperada
- **Last drill date** (cuando última vez se simuló failover)

### 2. `MANIFEST.yaml` (Experto 30 + 32 DevOps)

Machine-readable para automation:
```yaml
caja:
  numero: 16
  slug: recambios
  empresa: paver
  version: 1.0
responsable:
  staff_id: <uuid>
  email: jefe.recambios@paver.es
hardware_h3:
  cpu_min: 4
  ram_gb_min: 16
  gpu: optional
  disk_gb_min: 500
network:
  vpn_peers: [hub, caja-15-ingenieria, caja-09-calidad, caja-19-gmao-utillaje]
  ports_in: [8443, 4222]
  ports_out: [443, 4222]
modelos_ia:
  primary: paverbd-experts-recambios:7b
  secondary: paverbd-vision:7b
  fallback: paverbd-experts-base:7b
canales_subscripcion:
  - enjambre.models.update
  - enjambre.security.ioc
  - enjambre.recambios.events
canales_publish:
  - telemetria.recambios.metrics
  - telemetria.recambios.alerts
```

### 3. `config/` (Experto 32 DevOps + 31 DBA + 33 SecOps)

- `runtime.env` — variables operativas (NO secretos)
- `db_replica.conf` — conexión BD réplica RO (read-only Hub)
- `mesh_peers.json` — lista cajas vecinas autorizadas mesh
- `feature_flags.yaml` — toggles funcionalidades locales
- `rls_filters.sql` — política RLS específica caja

### 4. `secrets/` (Experto 33 SecOps + 13 ISO 27001)

⚠️ **NUNCA en git** — solo placeholders + scripts que rellenan al provisioning:
- `.cosign_pub.key.placeholder` — clave pública verify
- `.tde_cert.placeholder` — certificate TDE
- `.gpg_pub.placeholder` — clave GPG firmar telemetría
- `unsealing-instructions.md` — cómo recuperar secretos sneakernet ADR-031

### 5. `modelos-ia/` (Experto 43 IA Local Ollama + 34 Data Scientist)

⚠️ **CORRECCIÓN Director 2026-05-30**: TIER 0 + TIER 1 obligatorios en TODAS las cajas (no solo caja específica del dominio). Ver [[ia-secundaria-todas-cajas-tier-completo]].

Estructura:
```
modelos-ia/
├── manifest.yaml                   Lista TODOS los modelos TIER 0 + TIER 1
├── tier0/                          TODAS las cajas OBLIGATORIO
│   ├── paverbd-experts-7b.cosign       (4-5GB · conocimiento general)
│   ├── paverbd-vision.cosign           (6-8GB · OCR+QR+defectos)
│   ├── paverbd-security.cosign         (2-3GB · IoC + anomaly)
│   ├── paverbd-translator.cosign       (1-2GB · i18n offline)
│   └── embeddings-model.cosign         (1-2GB · RAG FAISS)
├── tier1/                          TODAS las cajas (replicadas para cross-caja capability)
│   ├── paverbd-spc-western-electric.cosign    (primaria: caja-09)
│   ├── paverbd-sku-classifier.cosign          (primaria: caja-16)
│   ├── paverbd-wear-prediction.cosign         (primaria: caja-19)
│   ├── paverbd-msa-gauge-rr.cosign            (primaria: caja-21)
│   ├── paverbd-failure-prediction.cosign      (primaria: caja-08)
│   ├── paverbd-mdct-classifier.cosign         (primaria: caja-15)
│   ├── paverbd-drawing-analyzer.cosign        (primaria: caja-15)
│   ├── paverbd-amfe-rpn-calculator.cosign     (primaria: caja-09)
│   ├── paverbd-kraljic-classifier.cosign      (primaria: caja-05)
│   └── paverbd-tonnage-validator.cosign       (primaria: caja-10)
├── prompts/                        Prompts dominio (uso caja-específico, modelo igual)
└── fine_tuning_corpus/             Corpus local FedProx training (Federated Learning)
```

**TIER 2 NO en cajas — solo Hub:**
- `unified:72b` (GPU enterprise A100/H100 requerido)
- `audit_anomaly_aggregator` (vista cross-empresa)
- `concilio-46-orchestrator`
- `federated-aggregator-fedprox`

Los blobs físicos (.gguf) viven en `hub/modelos-ia/blobs/` y se replican via canal "modelos" mesh con cosign verify ADR-031.

**Hardware H3 implicado por caja**: 100-150GB SSD + 32-64GB RAM + RTX 4070+ (12-16GB VRAM).

### 6. `datos-locales/` (Experto 31 DBA + 7 GDPR)

Réplicas RO del Hub + cache hot:
- `replicas/` — vistas BD canónicas replicadas (RLS preservado)
- `cache_hot/` — top 100 consultas frecuentes preagregadas
- `master_data_snapshot.sqlite` — copy local universalss seeds (Director ROL47, prensas, etc.)
- `gdpr_retention_policy.yaml` — TTL por tipo dato (GDPR Art. 5.1.e)

### 7. `telemetria-push/` (Experto 28 SPC + 32 DevOps + 14 SOC2)

- `metrics_schema.json` — JSON schema de métricas emitidas
- `push_intervals.yaml` — frecuencia por métrica (continua/batch/event)
- `loki_pipeline.yaml` — config forwarding logs estructurados
- `audit_ledger_local.sqlite.placeholder` — local audit antes sync Hub
- `kpis_local.yaml` — KPIs específicos caja (OEE local, scrap rate, etc.)

### 8. `canales-mesh/` (Experto 30 Arquitecto + 33 SecOps)

ADR-036 mesh configuration:
- `nats_subjects.yaml` — publish/subscribe topics
- `peers_authorized.json` — lista cajas con quien puede hablar directo
- `quarantine_rules.yaml` — qué hacer si peer comprometido (IoC propagado)
- `federated_learning_role.yaml` — rol esta caja en FedProx (cliente/agregador)

### 9. `runbooks/` (Experto 18 GMAO + 45 Auditor interno + 11 ISO 22301)

OBLIGATORIOS (Concilio firma):
- `operacion-diaria.md` — qué se hace cada día en esta caja
- `incidente-comm-hub-down.md` — qué hacer si Hub cae <60min (RTO)
- `incidente-network-mesh-split.md` — split-brain mesh
- `incidente-modelo-ia-corrupto.md` — rollback cosign-firmado
- `incidente-disk-full.md` — backup local + escalada
- `dr-failover.md` — failover a caja gemela (ADR-029 matriz réplica)
- `restart-cold.md` — boot tras corte luz / mantenimiento
- `escalada-onsite.md` — números de teléfono + procedimientos físicos

**Caja-específico** (ejemplos):
- caja-08 GMAO: `mantenimiento-correctivo-no-planificado.md`
- caja-17 stock: `inventario-físico-cierre-mes.md`
- caja-12 ISO 45001: `accidente-grave-protocolo-72h.md`

### 10. `experts/` (Experto 2 IATF, 3 VDA, 4 ISO 9001, etc. — firma cada uno)

⭐ **Aquí van las Biblias.** Mapeo concreto del corpus existente PaverOS:

| Experto | Caja destino | Biblia/material |
|---|---|---|
| 41 MDCT | `grupo/caja-15-ingenieria/experts/` | Manual MDCT v6.3 oficial |
| 18 GMAO | `<empresa>/caja-08-gmao/experts/` | `docs/Caja08_GMAO_Biblia.md` |
| 19 Recambios | `<empresa>/caja-16-recambios/experts/` | `BIBLIA_MANTENIMIENTO_TROQUELES_V26_*.md` |
| 30 Arquitecto | `hub/cupula-cuantica/mecanismo-XX/experts/` | ADR-025 + ADR-036 |
| 20 RRHH | `<empresa>/caja-02-rrhh/experts/` | `BIBLIA_RRHH_GESTION_TALENTO_V26.md` |
| 23 Producción | `<empresa>/caja-10-produccion/experts/` | `BIBLIA_MECANIZADOS_V26_*.md` |
| 2 IATF | `<empresa>/caja-09-calidad/experts/` | IATF 16949:2016 § aplicables |
| 3 VDA | `<empresa>/caja-09-calidad/experts/` | VDA 2 PPAP + VDA 6.3 process audit |
| 9 ISO 45001 | `<empresa>/caja-12-iso-45001/experts/` | OHSAS migration + sectoriales |
| 10 ISO 17025 | `<empresa>/caja-21-metrologia/experts/` | Norma + MSA 4th Edition |
| 7 GDPR/DPO | `<empresa>/caja-14-gdpr-dpo/experts/` | Reglamento UE 2016/679 + LOPDGDD 3/2018 |
| 8 TISAX | `<empresa>/caja-13-tisax/experts/` | TISAX assessment requirements |
| 17 Tonnage | `<empresa>/caja-10-produccion/experts/` | Manual Bruderer + Arisa + tonnage formulas |
| 12 Sostenibilidad | `<empresa>/caja-XX-medio-ambiente/experts/` | ISO 14001 + ISO 14067 + SBTi |

**Formato dentro `experts/`** (cada Biblia):
- `BIBLIA_<nombre>.md` — contenido
- `BIBLIA_<nombre>.md.cosign` — firma cosign del autor
- `revisions/` — versiones anteriores (no se borra, append-only)
- `concilio-firmas.yaml` — qué expertos firmaron qué versión

### 11. `invariantes/` (Experto 31 DBA + 45 Auditor interno)

BD checks específicos caja:
- `INV-CAJA-NN-*.sql` — queries que deben devolver 0 violaciones
- `smoke_tests_local.py` — pytest del flujo principal de la caja
- `nightly_audit.yaml` — schedule + thresholds
- `business_invariants_subset.sql` — extract de `dbo.business_invariants` relevantes

**Ejemplo caja-16 recambios:**
```sql
-- INV-CAJA-16-001 todos los spare_parts activos tienen smart-code MDCT
SELECT CASE WHEN COUNT(*) > 0 THEN COUNT(*) ELSE 0 END AS violations
FROM master.spare_parts
WHERE is_active = 1 AND (smart_code IS NULL OR smart_code = '');

-- INV-CAJA-16-002 stock real >= safety_stock para wear_class A
SELECT COUNT(*) AS violations
FROM master.spare_parts sp
WHERE sp.wear_class = 'A' AND sp.current_stock < sp.safety_stock;
```

### 12. `scripts/` (Experto 32 DevOps + 30 Arquitecto)

- `workers/` — Python workers asyncio específicos caja (subset de los 22 globales)
- `cronjobs/` — schedule (Windows Task Scheduler o systemd timers H3)
- `migrations/` — DDL parciales de tablas exclusivas caja
- `backup_local.ps1` — backup local antes sync Hub
- `health_check.py` — endpoint /health caja-específico
- `boot.ps1` — startup local

### 13. `compliance/` (Experto 26 Auditor externo + 45 Auditor interno)

Evidence pack para auditor (machine-readable + PDF firmados):
- `audit_trail_export.template.json` — schema para export trazabilidad
- `cert_chain_verify.sh` — script verificación firmas cosign
- `iatf_evidence/` — evidencias por cláusula IATF 16949
- `iso_evidence/` — evidencias por ISO aplicable
- `tisax_evidence/` — evidencias TISAX (cuando aplica auto/automotive)
- `last_audit_report.pdf.placeholder` + signature_chain

### 14. `ui-overrides/` (Experto 6 Ergonomía Visual + 15 ADR-015 Frontend Adaptive)

Layout específico caja (ADR-015):
- `device_profile.yaml` — tipo dispositivo principal (kiosk industrial, tablet operario, desktop oficina)
- `widgets_pinned.json` — widgets siempre visibles en dashboard caja
- `i18n_overrides.json` — terminología local (algunos departamentos usan jergas)
- `colors_overrides.css` — colores branding empresa (Pàver vs Relem vs Fontime)

### 15. `logs/` (Experto 14 SOC2 + 13 ISO 27001 + 32 DevOps)

- `loki_forwarder.yaml` — config envío logs al Hub
- `local_retention_policy.yaml` — TTL logs locales (default 30d)
- `pii_scrub_rules.yaml` — reglas anonimización pre-envío (GDPR Art. 25)
- `log_levels.yaml` — niveles por componente

---

## Plantilla README enriquecida (vs actual)

Actual: 70 líneas con placeholders genéricos.

Propuesta enriquecida: **180 líneas** estructuradas en 12 secciones obligatorias:

1. **Identidad** (caja num + empresa + responsable + estado)
2. **Misión** (1 párrafo qué hace)
3. **Diagrama secuencia** (mermaid I/O Hub-mesh)
4. **Contratos I/O** (listas estructuradas inputs+outputs)
5. **APIs expuestas** (OpenAPI snippet)
6. **Modelos IA** (tabla con purpose + versión + cosign hash)
7. **Normativas firmadas** (lista por experto)
8. **Runbooks index** (links a `runbooks/*.md`)
9. **Telemetría** (qué métricas + frecuencia + Loki labels)
10. **Mesh + Federated** (subscriptions + role)
11. **Invariantes BD** (lista INV-CAJA-NN-*)
12. **Estado migración H3** (checklist 12 ítems)

---

## Casos especiales por dominio

### Cajas compartidas Grupo (15 Ingeniería)
- `experts/` consolida Biblias compartidas + firma representante cada empresa
- `datos-locales/` con master data común (MDCT, prensas, materiales)
- 3 telemetrías separadas (push a Hub cada empresa)

### Cajas Cúpula Hub (16 mecanismos)
- Sin `ui-overrides/` (no operario directo)
- `runbooks/` enfocados en DR + Hub coordination
- `compliance/` extra-extenso (responsabilidad gobierno)

### Cajas Producción (caja-10) vs Calidad (caja-09)
- Producción: `ui-overrides/` kiosk industrial táctil grande
- Calidad: `compliance/iatf_evidence/` exhaustivo
- Ambas pueden federar IA (vision defectos caja-09 → caja-10 corrección)

### Cajas Compras (caja-5) + Recambios (caja-16) + Stock (caja-17)
- Federated learning intensivo entre ellas (predicción demanda)
- Mesh peer-to-peer directo (sin pasar por Hub)
- `compliance/iatf_evidence/` para 8.4 cadena suministro

---

## Quick wins poblables HOY (sin esperar 8 decisiones Concilio)

Sin tocar la estructura propuesta scaffolder actual:

| Caja | Acción inmediata | Esfuerzo |
|---|---|---|
| `grupo/caja-15-ingenieria/experts/` | Copiar `docs/biblias/BIBLIA_MANTENIMIENTO_TROQUELES_V26_*.md` | 5 min |
| `<emp>/caja-08-gmao/experts/` | Copiar `docs/Caja08_GMAO_Biblia.md` × 3 empresas | 10 min |
| `<emp>/caja-02-rrhh/experts/` | Copiar `BIBLIA_RRHH_GESTION_TALENTO_V26.md` × 3 | 10 min |
| `<emp>/caja-10-produccion/experts/` | Copiar `BIBLIA_MECANIZADOS_V26_*.md` × 3 | 10 min |
| `hub/cupula-cuantica/mecanismo-01-gobernanza/experts/` | Copiar `Constitution.md` + ADR-025 + ADR-036 | 5 min |
| `<emp>/caja-12-iso-45001/runbooks/` | Crear `accidente-grave-protocolo-72h.md` | 1h experto PRL |
| `<emp>/caja-09-calidad/invariantes/` | Extraer `INV-IATF-*` de business_invariants | 30 min script |
| `<emp>/caja-16-recambios/compliance/iatf_evidence/` | Inventariar evidence actual + linkear | 2h |
| `hub/cupula-cuantica/mecanismo-09-hash-chain-integrity/scripts/` | Mover `hash_chain_watchdog.py` link simbólico | 5 min |

**Total quick wins**: ~6h trabajo automatizable Opus + Sonnet × 3 paralelos → 1 sesión.

---

## Pendiente decisión Director (3 nuevas + 8 existentes propuesta #130)

Nuevas:
1. **¿15 subdirs propuestos vs 6 actuales?** (más completo vs más simple)
2. **¿MANIFEST.yaml obligatorio?** (machine-readable enabling automation)
3. **¿`secrets/` con placeholder pattern (sealed-secrets) vs Vault central?**

Existentes (de propuesta #130):
- Numeración cajas (1-41 secuencial vs dominio)
- Cajas compartidas (¿qué subset además Ingeniería 15?)
- Cúpula granularidad
- Datos sensibles `.keystore` por caja vs Hub central
- Versionado git todas vs structure+blob
- Plantilla README rígida vs flexible
- Caja Recambios compartida vs por-empresa
- Modelos IA carpeta por caja vs central Hub + simlinks

---

## Esfuerzo total estimación

### H2 (próximas 4-6 semanas)
- **Aplicar 15-subdirs structure**: 1 día Opus refactor scaffolder
- **Quick wins poblado Biblias**: 6h Sonnet paralelo
- **Plantilla README enriquecida** + MANIFEST.yaml por caja: 1 día
- **Expertos firmar README + revisar contracts**: 1 sem (depende disponibilidad expertos)
- **Runbooks obligatorios redactados**: 2 sem (Concilio paralelo por expertos dominio)
- **Invariantes BD por caja**: 1 sem (script Python autogenerar desde business_invariants)

**Total H2**: ~3-4 semanas con Sonnet × 3 paralelos + Director revisa.

### H3 (cuando hardware llegue)
- Cada folder → host físico 1:1
- Provisioning automatizado vía MANIFEST.yaml
- DR drill mensual (ADR-027/ADR-033)
- Federated learning real (ADR-036 + Flower)
- Auditoría TISAX/IATF certifica enjambre

---

## Firma Concilio

**Concilio Forense Mitocondrial 46 Expertos convocado simbólicamente 2026-05-30 16:30 UTC.**

Expertos consultados (subset relevante por dominio):
- Arquitectura SW (30) · DBA (31) · DevOps (32) · SecOps (33) · Data Scientist (34)
- IATF (2) · VDA (3) · ISO 9001 (4) · ISO 14001 (5) · ISO 45001 (9) · ISO 17025 (10)
- ISO 22301 (11) · ISO 14067 (12) · ISO 27001 (13) · SOC2 (14) · OWASP (15) · TISAX (8)
- GDPR/DPO (7) · MDCT (41) · GMAO (18) · Recambios (19) · Producción (23) · Calidad (24)
- Ergonomía Visual (6) · Auditor interno (45) · Auditor externo (26)
- IA Local Ollama (43) · Notario digital (44) · PGO (46)

**Director Xavier Fontcuberta** decisión pendiente:
- [ ] Aprobar 15-subdirs structure (vs 6 actuales)
- [ ] Aprobar MANIFEST.yaml obligatorio
- [ ] Aprobar pattern secrets/ sealed-secrets
- [ ] Autorizar quick wins poblado Biblias HOY (sin decisiones #130 pendientes)

---

## Referencias

- ADR-025 Enjambre Hub-Cajas air-gapped
- ADR-029 Matriz Réplica Cross-Caja
- ADR-030 Hub Sync Service interno HA
- ADR-031 TDE/Backup cert distribution sneakernet
- ADR-036 Mesh + Federated Learning + IoC propagation
- audits/2026-05-30-propuesta-enjambre-folders-structure.md (propuesta inicial scaffolder)
- [[paveros-arquitectura-enjambre-objetivo]]
- [[enjambre-mesh-aprendizaje-bidireccional-seguridad]]
