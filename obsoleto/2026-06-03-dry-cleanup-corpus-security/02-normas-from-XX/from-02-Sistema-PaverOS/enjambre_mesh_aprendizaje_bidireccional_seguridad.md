---
name: enjambre-mesh-aprendizaje-bidireccional-seguridad
description: "Director 2026-05-30 norma constitucional enjambre — todas las cajas conectadas modo mesh, propagación automática actualizaciones desde caja principal, IAs aprenden bidireccional Hub↔Cajas + Cajas↔Cajas, mismo principio ciberseguridad. Sin caducidad."
metadata: 
  node_type: memory
  type: feedback
  originSessionId: ad68cf03-a019-4d29-bffa-34111c00e3d5
---

🕸️ Enjambre modo mesh — conectividad + aprendizaje + seguridad bidireccional (DIRECTIVA PERMANENTE)

# Norma

Director 2026-05-30: *"todas las cajas tienen que estar conectadas en modo enjambre, si se actualiza la caja principal el resto de cajas se actualizan, todas las IAs de todas las cajas aprenden unas de otras y la IA principal aprende de ellas y ellas de las principal, también en temas de ciberseguridad"*.

# Implicaciones (qué significa)

## 1. Topología MESH (no estrella)
Todas las cajas conectadas entre sí (mesh) — NO solo estrella Hub-Caja. Cada caja puede comunicar directamente con cualquier otra caja del enjambre.

## 2. Propagación automática actualizaciones
Cuando se actualiza la **caja principal** (=Hub o caja-master designada por departamento):
- Cambio propagado **automáticamente** al resto de cajas del enjambre
- Sin intervención manual
- Mecanismo: canal "modelos" + canal "datos" cifrados (ADR-025)
- Pull-based con notification push (caja avisa "hay actualización" → réplicas pull cifrado)

## 3. Aprendizaje federado bidireccional
- **Hub IA principal aprende de IAs cajas**: insights agregados, drift detection, casos especiales
- **IAs cajas aprenden de Hub IA**: modelos refinados, nuevas reglas, correcciones
- **IAs cajas aprenden entre sí**: federación P2P (caja-15 ingeniería puede aprender de caja-09 calidad y viceversa)
- Patrón: FedAvg / FedProx / similar, weights compartidos (no raw data) preserva GDPR
- Frecuencia: batch nocturno por caja + emergencia (incidente crítico)

## 4. Ciberseguridad mesh igual principio
- Indicador de compromiso (IoC) detectado en cualquier caja → propagado a todas
- Reglas de detección actualizadas en Hub → push automático a cajas
- Eventos sospechosos cajas → consolidados en Hub para correlación
- Threat intel compartida (CVEs, signatures, anomaly patterns)
- Quarantine automática: si caja-X comprometida, vecinas la aíslan automáticamente

# Por qué (motivación Director)

- **Resiliencia**: Hub offline → cajas siguen aprendiendo entre ellas
- **Velocidad**: nuevas reglas/modelos llegan a todas las cajas sin operación manual
- **Inteligencia colectiva**: 41+ cajas × 3 empresas = 123 nodos aprendiendo en paralelo > Hub solo
- **Defensa profunda**: ataque debe vencer mesh entero, no solo perímetro Hub
- **Alineado ADR-025 enjambre objetivo**: la arquitectura nunca fue estrella, siempre mesh

# Cómo aplicar (durante H2)

1. **Diseño**: todas las propuestas arquitectónicas asumen mesh (no estrella) por defecto
2. **ADR pendiente**: ADR-036 "Mesh networking + federated learning Hub-Cajas" formalizando esta directiva
3. **Hub Sync Service (ADR-030)** debe soportar propagación broadcast + mesh routing
4. **Modelos IA**: arquitectura debe soportar federated averaging (weights, no raw data)
5. **Ciberseguridad**: SIEM-like collector (Loki ADR-032) + correlador IoC + push rules engine
6. **Tests**: smoke E2E debe verificar "actualizo Hub → caja-X recibe en <60s" + "caja-X detecta IoC → caja-Y aplica regla en <30s"

# Cómo aplicar (durante H3 hardware)

- Configurar VPN mesh entre todas las cajas físicas (WireGuard / TailScale-like)
- Cada caja con peer list completa (no solo Hub gateway)
- FedML / Flower / similar framework para federated learning
- ML model serving con auto-update on weight commit (cosign hash verified)

# NO confundir con

- **No es replicación raw data**: aprendizaje federado comparte weights/gradients, no datos brutos (preserva GDPR + soberanía empresa)
- **No es eventual consistency relajada**: actualizaciones críticas (modelo IA cosign, regla seguridad) deben llegar todas las cajas en SLA <60s
- **No es estrella con cache**: cajas se hablan entre sí también, no solo a través de Hub

# Validación checklist (cualquier propuesta enjambre)

Antes de cerrar propuesta arquitectónica relacionada con enjambre, verificar:

- [ ] ¿La propuesta asume topología mesh (no estrella)?
- [ ] ¿Define propagación automática (sin intervención manual)?
- [ ] ¿Soporta aprendizaje bidireccional Hub↔Cajas + Cajas↔Cajas?
- [ ] ¿Aplica también a ciberseguridad (IoC, rules, threat intel)?
- [ ] ¿SLA de propagación definido (<60s típico)?
- [ ] ¿Preserva GDPR (weights compartidos, no raw data)?
- [ ] ¿Quarantine automática cuando caja comprometida?

Si falla cualquier check → STOP propuesta + redesign.

# Sin caducidad

Esta directiva es **permanente**. Aplicar siempre desde 2026-05-30 hasta nuevo aviso explícito del Director.

# Referencias memoria

- [[paveros-arquitectura-enjambre-objetivo]] (ADR-025 directiva objetivo)
- [[alinear-con-enjambre-arquitectura]] (norma alineación propuestas)
- [[constitucion-paveros-operativa]] (Constitución vinculante)
- ADRs relacionados: ADR-025 enjambre + ADR-029 matriz réplica + ADR-030 Hub sync + ADR-031 cert distribution

# Próximos pasos derivados

1. **ADR-036 formalizar mesh + federated learning + IoC propagation**
2. Actualizar **propuesta enjambre folders** (#130) con este principio mesh
3. Diseñar **mecanismo propagación** (NATS broadcast vs gossip protocol vs IPFS-like)
4. Diseñar **framework federated learning** (FedAvg vs FedProx, Flower vs PySyft)
5. Diseñar **SIEM mesh** (correlador IoC cross-caja)
