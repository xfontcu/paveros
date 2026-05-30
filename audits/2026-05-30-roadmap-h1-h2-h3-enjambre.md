# Roadmap H1 → H2 → H3 — Migración Enjambre PaverOS

**Documento maestro consolidado** — visión 18-24 meses Director 2026-05-29.
**Última actualización**: 2026-05-30 17:30 UTC.
**Alineación**: ADR-025 + ADR-036 directivas permanentes.

---

## Visión global

Migración PaverOS desde **MVP centralizado** (F:/PaverOS/ dev) hacia **enjambre Hub-Cajas air-gapped distribuido** (cluster H3 producción).

```
H1 (actual 2026-05-30)        H2 (3-6 meses)              H3 (12-24 meses)
├── F:/PaverOS/ dev local     ├── Hub HA staging          ├── Hub HA producción
├── BD única ~34 GB           ├── BD 50-100 GB            ├── BD 200-500 GB + archive
├── 1 instancia código        ├── 5-10 cajas piloto       ├── 88-123 cajas físicas
├── Modelos IA descargados    ├── Federated learning POC  ├── Federated FedProx live
├── 1 backend monolítico      ├── Mesh networking POC     ├── Mesh full + IoC propagation
└── Demo + dev datos          └── Pilotaje grupo Pàver    └── 3 empresas operativas
```

---

## H1 — Estado actual (2026-05-30)

### Codebase
- ✅ 905+ tablas BD · 24 workers Python · 18 migraciones V584-V602
- ✅ 10 ADRs estratégicos (026-034 + 036)
- ✅ 88 cajas folder structure (enjambre/ scaffolder)
- ✅ caja-16-recambios modelo poblado completo (36 archivos)
- ✅ 22 Biblias deployed a cajas correspondientes
- ✅ Frontend 245+ páginas + WCAG 2.1 AA refactor

### BD
- 14 GB data + 20 GB log = 34 GB físico
- 911 tablas user + 11.95M filas
- 57% audit_ledger (511 MB + 120 MB biometric + 89 MB dome_audit)
- Embeddings AI sub-poblado (828 vectores · capacity para corpus completo)

### Hardware
- F:\ dev local 293 GB · 36 GB libres (**crítico** sin SHRINKFILE)
- 8 modelos Ollama descargados ai/ollama 60 GB
- 1 instancia SQL Server Express
- Backups locales 24 GB

### Lo que FALTA H1 (gaps conocidos)
- SHRINKFILE log 20 GB (recupera 19 GB libres F:\)
- V598+V599+V600+V601+V602 apply (Director ejecuta runbook)
- Frontend 122 cajas populate contenido real
- 3 decisiones nuevas Director (15 subdirs vs 6, MANIFEST obligatorio, secrets pattern)
- 8 decisiones Concilio enjambre (#130)

---

## H2 — Pilotaje staging (3-6 meses, target Q4 2026)

### Milestones H2

| Mes | Hito | Owner |
|---|---|---|
| 1 | SHRINKFILE + apply V598-V602 BD | Director |
| 1 | Disco externo 4TB + mover legacy-history | Director compra |
| 1-2 | Hub server staging (SSD 2TB NVMe + GPU RTX 4070) | Director compra ~3K€ |
| 2 | Hub HA activa-pasiva configurado (ADR-027) | DevOps + Director |
| 2 | TDE + cosign keys provisioning Hub | Director custodian |
| 3 | Caja piloto física #1 (recambios Pàver) | Director compra ~1.5K€ |
| 3 | Mesh VPN WireGuard Hub ↔ caja-1 | DevOps |
| 3 | Federated learning POC paverbd-sku-classifier | Data Sci |
| 4 | Caja piloto #2 (calidad Pàver) + cross-caja test | Director |
| 4 | IoC propagation POC (worker 21 live) | SecOps |
| 5 | DR drill #1 documentado (compliance.dr_drills) | Director |
| 5 | TISAX assessment preliminar | Auditor externo |
| 6 | Decisión Go/No-Go H3 producción | Director |

### Hardware H2 (5-10 cajas piloto)

| Item | Coste | Notas |
|---|---|---|
| Hub server enterprise | ~3-4 K€ | Threadripper + 64GB RAM + RTX 4070 + 2TB NVMe |
| 5-10 cajas piloto (mini-PCs) | ~1.5K€ × N = 7.5-15K€ | Ryzen 7 + 32GB + RTX 4060 + 256GB |
| Switch industrial + UPS | ~1-2K€ | Cableado mesh + protección |
| Backup external 8TB | ~250€ | Encrypted + offsite Iron Mountain |
| **Total H2** | **~12-21K€** | Subset 230-315K€ presupuesto enjambre |

### Hitos técnicos H2

- [ ] Mesh networking <60s SLA verificado
- [ ] Federated learning aggregation FedProx funcional
- [ ] IoC propagation <30s SLA cross-caja
- [ ] Cosign verify obligatorio antes load modelo
- [ ] DR drill mensual cumpliendo RTO 60min
- [ ] Quarantine automática mesh demo
- [ ] Backup encrypted AES-256 funcional (ADR-031)
- [ ] Telemetría inversa cajas → Hub Grafana

### Workers Python H2 nuevos requeridos
- Provisioning automation (Ansible/Terraform)
- Mesh peer discovery
- Federated training scheduler integrado Flower real
- Loki forwarder por caja (cada caja física)
- Prometheus exporter caja-específico

---

## H3 — Producción enjambre completo (12-24 meses, target 2027-2028)

### Estructura objetivo H3

- **1 Hub central HA** (activa-pasiva ADR-027) + réplica DR
- **88 cajas físicas distribuidas** (30 × 3 empresas - subset compartido):
  - Pàver: ~28 cajas (todas departamentos)
  - Relem: ~28 cajas
  - Fontime: ~28 cajas
  - Grupo: caja-15 ingeniería compartida (1 réplica × 3)
- **3 empresas operativas** simultaneous
- **Mesh full peer-to-peer** entre todas las cajas

### Hardware H3 (presupuesto 230-315 K€)

| Componente | Cantidad | Coste unitario | Total |
|---|---|---|---|
| Hub server enterprise + HA réplica | 2 | 8-10 K€ | 16-20 K€ |
| Cajas físicas (mini-PC industrial) | 88 | 2-2.5 K€ | 176-220 K€ |
| Redes industriales (switches, UPS) | 10 sites | 1.5-2 K€ | 15-20 K€ |
| Cableado mesh + VPN appliances | 1 set | 5-10 K€ | 5-10 K€ |
| Backup enterprise (NAS RAID) | 2 sites | 4-5 K€ | 8-10 K€ |
| Software licenses (SQL Server enterprise) | — | 8-15 K€ | 8-15 K€ |
| Provisioning + deployment labor | — | 20-30 K€ | 20-30 K€ |
| **TOTAL H3** | | | **248-325 K€** |

Coincide con estimación Director original 230-315 K€.

### Roles cajas H3

**Cajas TIER FULL** (39 cajas — 13 dominios × 3 empresas):
- caja-05 compras, 07 mantenimiento, 08 GMAO, 09 calidad, 10 producción,
- caja-12 ISO 45001, 13 TISAX, 15 ingeniería (compartida), 16 recambios,
- caja-19 GMAO utillaje, 21 metrología, 26 TI infra, 27 TI apps, 28 IA modelos, 30 auditoría

**Cajas TIER STANDARD** (42 cajas — 14 dominios × 3):
- caja-01 dirección, 02 RRHH, 03 finanzas, 04 comercial, 06 logística,
- caja-11 ISO 14001, 14 GDPR, 17 stock, 18 logística output, 20 R+D,
- caja-22 postventa, 25 facility, 29 formación

**Cajas TIER MINIMAL** (6 cajas):
- caja-23 marketing, 24 legal (× 3 empresas)

### Federated Learning H3

- Hub agregador FedProx (Worker 20 producción)
- Cada caja con modelos primarios entrena local (paverbd-sku-classifier, wear-prediction, etc.)
- Sync nocturno 2-4 AM gradients only (GDPR Art. 25)
- Modelo agregado broadcast a TODAS las cajas <60s SLA
- Diff privacy ε=1.0 default
- Byzantine fault tolerance (Krum filter outliers)

### Mesh + IoC H3

- WireGuard VPN mesh full
- NATS broker centralizado Hub + replicas cajas
- IoC propagation <30s SLA
- Quarantine automática threshold 3 cajas corroborantes
- Compliance.iocs registry global

### Compliance H3 certificable

- ✅ IATF 16949:2016 (audit externo)
- ✅ ISO 9001:2015
- ✅ ISO 14001:2015 + ISO 14067 (carbon footprint reportado)
- ✅ ISO 22301:2019 (DR drill mensual demostrable)
- ✅ ISO 27001:2022 (cyber + cert rotation)
- ✅ ISO 17025 (metrología calibración)
- ✅ ISO 45001 (PRL + EPI trazabilidad)
- ✅ VDA 2 PPAP + VDA 6.3
- ✅ TISAX L4 (automotive)
- ✅ GDPR + LOPDGDD 3/2018
- ✅ SOC2 CC7.2 (logging integrity)

---

## Riesgos cross-H1→H3 (multi-direccional)

### Técnicos
- **Mesh networking complexity**: VPN mesh 88 nodos = ~7700 conexiones potenciales. Mitigación: hub-spoke híbrido inicial.
- **Modelo drift**: 88 cajas pueden diverger en versión modelo. Mitigación: cosign verify obligatorio + auto-rollback.
- **Split-brain mesh**: 2 sub-redes desconectadas. Mitigación: quorum decide autoridad.
- **Byzantine attack federated**: cliente malicioso envía weights tóxicos. Mitigación: Krum filter + diff privacy.

### Económicos
- **Coste hardware H3**: 248-325 K€ + 20% contingency = 300-390 K€. Mitigación: deploy escalonado por empresa.
- **Costes operativos**: mantenimiento 88 cajas × ~500€/año = 44 K€/año. Mitigación: monitoring automation.
- **Coste energético**: 88 cajas × 200-300W × 24h × 365d = 175-260 MWh/año = 35-52 K€/año. Mitigación: ISO 14067 + sostenibilidad reporting.

### Operativos
- **Drift estructura folder vs codebase**: 4428 archivos × 88 cajas. Mitigación: invariantes automatizadas + script lint.
- **Onboarding nuevo personal**: 88 cajas con runbooks específicos. Mitigación: PGO + caja-29 formación.
- **Mantenimiento cosign keys**: rotación 12 meses × 88 cajas × claves múltiples. Mitigación: Worker 23 + sneakernet protocol.

### Compliance / Legal
- **Cross-empresa data soberanía**: TIER 1 modelos compartidos cross-empresa. Mitigación: DPA Pàver-Relem-Fontime documentado + diff privacy.
- **TISAX L4 auditor exigirá visibilidad mesh**: ofrecer inventario completo via /enjambre/* endpoints.

### Estratégicos
- **Hardware suppliers**: 88 cajas mini-PC requiere supplier estable 18-24 meses. Mitigación: contrato framework + 2+ suppliers.
- **Personal disponible para drills DR mensuales**: 88 cajas × drill mensual = carga alta. Mitigación: drill sample rotation.

---

## Path mínimo viable (MVP H2 enjambre)

Si presupuesto limitado, MVP funcional:

1. **Hub + 1 caja piloto** (recambios Pàver) — ~5K€
2. **Mesh básico Hub ↔ caja-1** demuestra concepto
3. **Federated learning local** (1 cliente + Hub agregador)
4. **DR drill mensual** demuestra ADR-027 RTO 60min
5. **Compliance evidence** generation E2E para auditor

Si MVP exitoso → escalar a 3 empresas en H3.

---

## Dependencias críticas

| Dependencia | Bloquea | Owner |
|---|---|---|
| SHRINKFILE log + disco externo | Continuar H1 dev | Director |
| Apply V598-V602 BD | Workers 23-24 live | Director |
| Cosign keys provisioning Director | TODO cert verification | Director |
| Hardware Hub server | Empezar H2 | Director compra |
| 8 decisiones Concilio #130 | Populate cajas serio | Concilio |
| 3 decisiones nuevas (subdirs/MANIFEST/secrets) | Replicate structure | Director |
| DPA cross-empresa | Federated learning legal | Legal + Director |
| TISAX assessment | Marketing automotive | Auditor externo |

---

## KPIs roadmap

| KPI | H1 actual | H2 target | H3 target |
|---|---|---|---|
| Cajas físicas | 0 | 5-10 piloto | 88 producción |
| Federated learning models | 0 | 1 (sku-classifier) | 10+ (TIER 1) |
| RTO drill | no probado | ≤60min × 1/mes | ≤60min × 1/mes |
| ISO 22301 BCP drill compliance | no | parcial | 100% (12/12 meses) |
| TISAX maturity level | L1-L2 | L3 | L4 |
| Carbon footprint Hub+cajas | 1 servidor | +5 cajas | 88 cajas+2 Hubs |
| Cobertura tests automatizados | 51 tests | 100+ tests | 300+ tests E2E |
| Compliance certs activos | 0 | 2 (ISO 27001 + ISO 9001) | 11 (todas listadas) |

---

## Referencias

- ADR-025 enjambre objetivo (directiva permanente Director firmó 2026-05-29)
- ADR-027 RTO/RPO Hub HA + BCP ISO 22301
- ADR-029 matriz réplica cross-caja
- ADR-030 Hub Sync Service interno HA
- ADR-031 TDE/Backup cert distribution sneakernet
- ADR-032 métricas BD Grafana + Prometheus + Loki
- ADR-033 OWASP A1-A10 + DR drill mensual live
- ADR-036 mesh + federated learning + IoC propagation (directiva)
- audits/2026-05-30-propuesta-enjambre-folders-structure.md
- audits/2026-05-30-concilio-46-expertos-contenido-cajas-enjambre.md
- enjambre/paver/caja-16-recambios/ (caja modelo referencia)
- [[paveros-arquitectura-enjambre-objetivo]]
- [[enjambre-mesh-aprendizaje-bidireccional-seguridad]]
- [[ia-secundaria-todas-cajas-tier-completo]]
