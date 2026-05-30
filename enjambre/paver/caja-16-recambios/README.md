# Caja 16 — Recambios (Pàver)

**Empresa**: Pàver Plàstics SA
**Caja constitucional**: 16
**Slug**: `recambios`
**Empresa folder**: `paver`
**Responsable**: _Jefe de Recambios (pendiente asignar staff_id)_
**Estado**: `poblada-modelo` (esqueleto + contenido demostrativo 2026-05-30)
**Última actualización**: 2026-05-30

---

## Misión

Caja operativa Fase 1 PaverOS. Gestiona el ciclo completo de recambios (spare parts) para troqueles del Grupo Pàver: detección de necesidad, predicción consumo, reposición, recepción, trazabilidad lote (smart-code MDCT), instalación, retirada por desgaste/rotura, y archivo histórico.

Núcleo del modelo de mantenimiento preventivo + correctivo (Caja08 GMAO Biblia).

---

## Diagrama secuencia I/O (mesh)

```mermaid
sequenceDiagram
    participant Op as Operario
    participant C16 as Caja-16 Recambios
    participant C19 as Caja-19 GMAO-Utillaje
    participant C17 as Caja-17 Stock
    participant C15 as Caja-15 Ingeniería
    participant C05 as Caja-05 Compras
    participant Hub
    Op->>C16: Solicita recambio M-2395/POS01-00
    C16->>C15: Validar smart-code MDCT
    C15-->>C16: OK + spec técnica
    C16->>C17: Reserva stock
    alt Stock insuficiente
        C16->>C05: Reorder draft
        C05->>Hub: Aprobación compra (>5k€)
    end
    C16->>C19: Asigna a OT mantenimiento
    C19-->>Hub: Telemetría inversa (uso real)
    Hub-->>C16: Update modelo predicción consumo
```

---

## Contratos I/O

### Entradas (INPUTS)

| Fuente | Tipo | SLA | Descripción |
|---|---|---|---|
| Hub Sync Service | datos master | <60s | Catálogo `master.spare_parts` (smart-code MDCT) |
| Hub Sync Service | modelos IA | <60s | `paverbd-sku-classifier`, `paverbd-wear-prediction` updates |
| caja-15 Ingeniería | validación smart-code | <2s | API REST `/engineering/validate-smart-code` |
| caja-17 Stock | disponibilidad real | <500ms | API REST `/stock/availability` |
| caja-19 GMAO-Utillaje | telemetría uso | event-driven | Cada vez componente instalado/retirado |
| caja-08 GMAO | predicciones fallo | batch 4h | Componentes próximos a sustituir |
| Hub (Cúpula M9) | hash chain integrity | continuo | Verify audit_ledger eslabón |

### Salidas (OUTPUTS)

| Destino | Tipo | Frecuencia | Descripción |
|---|---|---|---|
| Hub telemetría | métricas | continua | KPIs spare consumption, lead times, scrap |
| caja-05 Compras | reorder drafts | event-driven | Cuando stock < safety_stock (V590 BCP) |
| caja-17 Stock | reservas | sync | Block stock pre-instalación |
| caja-19 GMAO-Utillaje | confirmación lote | sync | Smart-code lot trazabilidad |
| Hub Loki | logs estructurados | continuo | Eventos auditables |
| Hub federated_learning | gradients locales | batch nocturno | FedProx training corpus local |

---

## APIs expuestas (operación caja física H3)

```yaml
# Spare parts CRUD
GET    /api/v1/spare-parts/                  Listar con filtros
GET    /api/v1/spare-parts/{id}              Detalle individual
POST   /api/v1/spare-parts/                  Crear nuevo (Director only)
PATCH  /api/v1/spare-parts/{id}              Update (optimistic lock concurrency_token)

# Operativos
GET    /api/v1/spare-parts/low-stock-alerts  Stock bajo safety_stock
POST   /api/v1/spare-parts/{id}/reorder      Generar draft compra
GET    /api/v1/spare-parts/wear-prediction/{die_id}  ML predicción

# Trazabilidad
GET    /api/v1/spare-parts/{id}/history      Historial completo
GET    /api/v1/spare-parts/lot/{smart_code}  Trazabilidad por smart-code

# Health
GET    /api/v1/health                        Healthcheck caja
GET    /api/v1/health/integrity              Audit chain + RLS verify
```

---

## Modelos IA

### TIER 0 (obligatorio TODAS las cajas)
| Modelo | Versión | Tamaño | Cosign hash | Uso |
|---|---|---|---|---|
| `paverbd-experts:7b` | 1.2.0 | 4.8 GB | sha256:f3a2... | RAG Q&A operario |
| `paverbd-vision` | 0.9.1 | 7.2 GB | sha256:a1b9... | OCR + QR + defectos visual |
| `paverbd-security` | 0.7.0 | 2.4 GB | sha256:c4d8... | IoC + anomaly local |
| `paverbd-translator` | 1.0.0 | 1.5 GB | sha256:9e2f... | i18n offline es/en/ca/pt |
| `embeddings-model` | 1.0.0 | 1.2 GB | sha256:7b3c... | RAG FAISS index |

### TIER 1 (primaria caja-16 + replicada cross-caja)
| Modelo | Primaria | Versión | Tamaño | Cosign | Uso |
|---|---|---|---|---|---|
| `paverbd-sku-classifier` | caja-16 ★ | 0.8.0 | 1.8 GB | sha256:5d1e... | Clasifica recambios entrantes |
| `paverbd-wear-prediction` | caja-19 | 0.6.2 | 2.1 GB | sha256:bc7a... | Vida útil componentes |
| `paverbd-mdct-classifier` | caja-15 | 0.7.5 | 3.0 GB | sha256:2f9b... | Smart-code validation |
| `paverbd-tonnage-validator` | caja-10 | 0.5.0 | 1.0 GB | sha256:8a4c... | Cross-check tonnage |

Manifest detallado: `modelos-ia/manifest.yaml`.

---

## Normativas firmadas

| Norma | Sección | Experto firma | Evidencia |
|---|---|---|---|
| IATF 16949:2016 | §7.5.3 retention 5y | Experto 2 IATF | `compliance/iatf_evidence/` |
| IATF 16949:2016 | §8.5.2 trazabilidad | Experto 2 + 41 MDCT | `compliance/iatf_evidence/8_5_2_smart_code.md` |
| ISO 9001:2015 | §8.5.5 preservación | Experto 4 ISO 9001 | `compliance/iso_evidence/9001_preservacion.md` |
| ISO 22301:2019 | §8.4 BCP | Experto 11 ISO 22301 | `runbooks/dr-failover.md` |
| VDA 2 PPAP | trazabilidad lote | Experto 3 VDA | `compliance/vda_evidence/` |
| MDCT v6.3 | POSICIÓN-TROQUEL-REVISIÓN-LOTE | Experto 41 MDCT | `experts/BIBLIA_MANTENIMIENTO_TROQUELES_V26.md` |

---

## Runbooks index

Obligatorios (Concilio firma):
- [`operacion-diaria.md`](runbooks/operacion-diaria.md)
- [`incidente-hub-down-rto-60min.md`](runbooks/incidente-hub-down-rto-60min.md)
- [`incidente-stock-critico-componente-A.md`](runbooks/incidente-stock-critico-componente-A.md)
- [`dr-failover-a-caja-16-relem.md`](runbooks/dr-failover-a-caja-16-relem.md)
- [`recepcion-lote-recambios.md`](runbooks/recepcion-lote-recambios.md)

---

## Telemetría push (canal inverso a Hub)

| Métrica | Frecuencia | Loki label | Destino dashboard |
|---|---|---|---|
| `spare_parts.consumed_count` | continua | `caja=16,empresa=paver` | Grafana Spare KPI |
| `spare_parts.low_stock_count` | 5min | `severity=high` | Director alert |
| `spare_parts.reorder_drafts_pending` | 15min | `dept=compras` | Caja-05 dashboard |
| `spare_parts.wear_prediction_accuracy` | nocturno | `model=wear-prediction` | Data Science |
| `spare_parts.scrap_rate_pct` | batch 4h | `lean=true` | Director ESG |

KPIs locales: ver `telemetria-push/kpis_local.yaml`.

---

## Mesh + Federated (ADR-036)

- [x] Esta caja **publica weights** a federated learning (corpus SKU clasificación)
- [x] Esta caja **consume IoC threat intel** del mesh
- [x] **Peers directos** (sin pasar Hub): caja-15 ingeniería, caja-17 stock, caja-19 gmao-utillaje
- [x] **SLA propagación entrante**: <60s (ADR-036)
- [x] **SLA IoC**: <30s
- [ ] **Quarantine automática**: configurada (`canales-mesh/quarantine_rules.yaml`)

---

## Invariantes BD garantizadas

Esta caja garantiza (verificación nightly):

- `INV-CAJA-16-SMART-CODE` — 100% spare_parts activos tienen smart-code MDCT no-NULL
- `INV-CAJA-16-WEAR-A-STOCK` — wear_class A stock >= safety_stock
- `INV-CAJA-16-LOT-TRACEABILITY` — toda salida stock vincula a OT mantenimiento
- `INV-CAJA-16-REORDER-CADENCE` — no más de 1 draft compra/spare/24h (anti-spam)
- `INV-CAJA-16-AUDIT-CHAIN` — eventos CRUD spare_parts en audit_ledger continuo

SQL en `invariantes/INV-CAJA-16-*.sql`.

---

## Estado migración H3

- [x] Estructura folder definida (2026-05-30)
- [x] README contract enriquecido
- [x] MANIFEST.yaml machine-readable
- [x] Modelos IA TIER 0+1 manifest
- [x] Biblia MDCT copiada (`experts/`)
- [x] Runbooks obligatorios (5 redactados base)
- [x] Invariantes BD definidas
- [ ] Responsable staff_id asignado (pendiente Director)
- [ ] Smoke E2E vs simulador Hub (pendiente H2)
- [ ] Hardware H3 asignado (pendiente compra cluster)
- [ ] Deploy producción enjambre (pendiente H3)

---

## SLO operativos objetivo H3

| Métrica | Target | Crítico |
|---|---|---|
| Disponibilidad anual | 99.5% | 99.0% |
| RTO si Hub cae | <60min | <90min |
| RPO máximo | 0 (sync) | 5min (async) |
| p95 latencia GET /spare-parts | <100ms | <500ms |
| p99 latencia | <300ms | <1s |
| Predicción wear accuracy | >85% | >75% |

---

## Referencias

- Constitución PaverOS §16 (Recambios — núcleo Fase 1)
- ADR-004 PaverOS Recambios fundacional
- ADR-025 Enjambre Hub-Cajas air-gapped (directiva permanente)
- ADR-036 Mesh + Federated Learning + IoC propagation
- [[paveros-recambios-inventario]] (memoria larga duración)
- `experts/BIBLIA_MANTENIMIENTO_TROQUELES_V26.md`
- `experts/Caja08_GMAO_Biblia.md` (link relacionado)
