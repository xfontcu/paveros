# ADR-036 — Mesh + Federated Learning + IoC Propagation Bidireccional Hub↔Cajas

- **Status:** `accepted`
- **Fecha:** 2026-05-30
- **Autor:** Director Xavier Fontcuberta (directiva permanente) + Opus 4.7 (formalización)
- **Bibliografía**: ADR-025 enjambre Hub-Cajas air-gapped · ADR-029 matriz réplica · ADR-030 Hub Sync Service · ADR-033 OWASP

---

## Contexto

Director 2026-05-30 (cita literal):
> *"todas las cajas tienen que estar conectadas en modo enjambre, si se actualiza la caja principal el resto de cajas se actualizan, todas las IAs de todas las cajas aprenden unas de otras y la IA principal aprende de ellas y ellas de las principal, también en temas de ciberseguridad"*

Esto formaliza tres principios constitucionales para la arquitectura enjambre PaverOS:

1. **Topología MESH (no estrella)**: cualquier caja puede comunicar con cualquier otra
2. **Propagación automática actualizaciones**: cambio en caja principal → resto sincronizan sin intervención manual
3. **Aprendizaje federado bidireccional**: Hub IA aprende de cajas + cajas aprenden entre sí + cajas aprenden de Hub
4. **Ciberseguridad mesh**: IoC, threat intel y reglas se propagan igual que modelos+datos

ADR-025 estableció el objetivo "enjambre Hub-Cajas air-gapped" pero NO especificó topología (mesh vs estrella) ni federación de aprendizaje. Este ADR cierra el gap.

---

## Decisión

### A) Topología mesh-with-Hub

Topología híbrida:
- **Hub central** (1 instancia HA activa-pasiva ADR-027) — coordina, no monopoliza
- **Mesh full peer-to-peer** entre todas las cajas — cualquier caja puede hablar con cualquier otra
- **Hub no es SPOF de comunicación**: si Hub cae, cajas siguen comunicando entre sí (degraded but operational)

```
   ┌─────┐ ┌─────┐ ┌─────┐
   │Caja1│↔│Caja2│↔│Caja3│
   └──↕──┘ └──↕──┘ └──↕──┘
      ↕  ┌─────┐    ↕
      ↕  │ HUB │↔   ↕
      ↕  └──↕──┘    ↕
   ┌──↕──┐ ↕  ┌──↕──┐
   │CajaN│↔   │Caja4│
   └─────┘    └─────┘
       \   ↕    /
         mesh full
```

### B) Propagación automática actualizaciones

**Mecanismo**: pull-based + notification push.

1. Caja principal commits cambio (modelo IA cosign-firmado, regla, config)
2. Hub Sync Service detecta + broadcast notification por canal "modelos" o "datos" (ADR-025)
3. Cada caja recibe notification → pull cifrado del payload
4. Verifica cosign signature (defense-in-depth ADR-031)
5. Aplica cambio + emite ACK telemetría inversa
6. SLA target: **<60 segundos** desde commit hasta aplicación última caja

**Atomicidad**: si <90% cajas aplican en 60s, rollback automático con alerta Director.

### C) Federated Learning bidireccional

**Framework**: Flower (Python, MIT, BSD-friendly, air-gap compatible).

**Patrón**: FedProx (más estable que FedAvg con datos heterogéneos cajas).

**Flujo**:
1. **Cajas → Hub** (upload): cada caja envía weights/gradients (NO raw data — GDPR preserved)
2. **Hub aggregates**: FedProx con regularización μ para heterogeneidad
3. **Hub → Cajas** (download): nuevos weights agregados broadcast a todas
4. **Cajas peer-to-peer** (opcional): cajas con domain similar pueden inter-learning directo (caja-09 calidad + caja-19 GMAO utillaje)

**Frecuencia**:
- Batch nocturno (2-4 AM cuando producción para)
- Emergencia (incidente crítico → re-train + propagate <30 min)

**Modelos federados**:
- `paverbd-experts:7b` (corpus específico cada caja → versión federada Hub)
- `paverbd-vision` (defectos detectados visión → enriquece todas las cajas)
- `paverbd-security` (anomaly detection + IoC patterns)

**Modelos NO federados** (siguen central Hub):
- `unified:72b` (top-tier solo en Hub por requirements GPU)
- Modelos audit_anomaly (necesitan vista completa cross-empresa)

### D) Ciberseguridad mesh — propagación IoC

**Indicador compromiso** (IoC) detectado en cualquier caja:
- Hash malicioso, IP sospechosa, patrón ataque, signature CVE
- Auto-publish a mesh dentro de <30s
- Todas las cajas aplican block/quarantine
- Hub correlaciona + escala si patrón multi-caja

**Threat intelligence**:
- Hub centraliza feeds externos (CVE database, SIEM rules) air-gap pull periódico (sneakernet)
- Hub broadcast a cajas las reglas actualizadas
- Cajas pueden contribuir reglas propias (IoC local → mesh share)

**Quarantine automática**:
- Si caja-X detectada comprometida (failed integrity check, anomaly behavior):
  - Hub revoca certificado caja-X
  - Mesh peers stop accepting traffic from caja-X
  - Caja-X aislada (red + canales) en <30s
  - Director notificado P0 inmediato

---

## Consecuencias

### Positivas

1. **Resiliencia**: Hub offline → cajas siguen aprendiendo entre sí (mesh degradado, no roto)
2. **Velocidad**: actualizaciones críticas en <60s a todas las cajas (vs deploy manual horas)
3. **Inteligencia colectiva**: 123 nodos (41 cajas × 3 empresas) aprendiendo en paralelo
4. **Defensa profunda ciberseguridad**: ataque debe vencer mesh entero, no solo perímetro Hub
5. **GDPR compliant**: federated learning comparte weights, no raw data — soberanía empresa preservada
6. **Audit trail completo**: cada propagación firmada cosign + registrada audit_ledger

### Negativas / Mitigación

| Trade-off | Mitigación |
|---|---|
| Complejidad mesh networking | WireGuard VPN mesh + peer discovery automático |
| FedML weights pueden filtrar info | Differential privacy + secure aggregation |
| Propagación corrupta = todas cajas afectadas | Cosign verify obligatorio + rollback automático <60s |
| Tráfico mesh exponencial N² | Gossip protocol con TTL + multicast canales |
| IoC false positive → quarantine cascada | Threshold 3 cajas confirman antes de quarantine |
| Coste hardware H3 (más bandwidth) | Compresión gradients (Top-K 90% reduction) |

### Riesgos identificados

- **Split-brain mesh**: 2 sub-redes desconectadas — cada una piensa que es autoridad
  - Mitigación: Hub elige autoridad con quorum, sub-red minoritaria entra read-only
- **Modelo IA tóxico se propaga rápido**: una caja corrompida envía weights malos
  - Mitigación: Byzantine-fault-tolerant aggregation (Krum, Median) descarta outliers
- **Quarantine cascada injustificada**: falso IoC bloquea producción
  - Mitigación: Director L7 puede override quarantine + revisión post-incidente obligatoria

---

## Implementación

### Pre-pilot H2 (próximas 4 semanas)

1. **ADR-036 (este archivo)** — aceptado
2. POC Flower framework + FedProx en 2 cajas simuladas (carpetas + Docker)
3. POC Hub Sync broadcast notification con NATS
4. POC IoC propagation con OpenCTI o similar
5. Test SLA <60s + <30s quarantine en lab

### Beta H2-H3 (mes 3-6)

6. Aplicación a propuesta enjambre folders (#130) — cada caja README incluye sección mesh+federated
7. Modelo paverbd-experts:7b primer ciclo federado
8. SIEM mesh básico (Loki + correlador Python custom)

### Producción H3 (mes 6+)

9. Hardware llegado, mesh físico WireGuard activo
10. DR drill mensual incluye scenario "caja-X comprometida"
11. Audit externo ISO 27001 + TISAX certifica mesh design

---

## Validación / Tests

Smoke E2E enjambre obligatorios:

```
TEST-MESH-01: actualizar Hub → todas cajas reciben <60s
TEST-MESH-02: Hub offline → cajas siguen comunicando peer-to-peer
TEST-MESH-03: caja envía gradients → Hub agrega + redistribuye <30min batch
TEST-MESH-04: caja detecta IoC → resto cajas aplican block <30s
TEST-MESH-05: caja comprometida → quarantine mesh + Hub <30s
TEST-MESH-06: split-brain scenario → quorum decide autoridad
TEST-MESH-07: weights tóxicos enviados → BFT descarta outlier
```

Cada test debe pasar en simulador antes despliegue H3 hardware.

---

## Firma

**Director Xavier Fontcuberta** firma 2026-05-30. Directiva **permanente** sin caducidad.

**Concilio implicado**: Experto 30 Arquitecto SW · 32 DevOps · 26 Auditor · 31 DBA · 33 SecOps · 34 Data Scientist.

**Reglas**:
- Toda nueva propuesta enjambre/ADR debe pasar checklist mesh ([[enjambre-mesh-aprendizaje-bidireccional-seguridad]])
- STOP propuesta si no cumple los 7 items checklist

**ADRs relacionados**:
- ADR-025 enjambre objetivo (este completa el "cómo")
- ADR-029 matriz réplica cross-caja (mesh routing rules)
- ADR-030 Hub Sync Service (motor propagación)
- ADR-031 cert distribution (cosign trust chain)
- ADR-032 Grafana metrics (mesh observability)
- ADR-033 OWASP suite (ciberseguridad mesh)
