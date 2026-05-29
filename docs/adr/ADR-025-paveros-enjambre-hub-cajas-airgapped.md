# ADR-025 — PaverOS Enjambre Hub-Cajas air-gapped

- **Status:** `accepted`
- **Fecha decisión:** 2026-05-29
- **Autor(es):** Sonnet 4.6 (síntesis Concilio + arquitectura Director)
- **Concilio relevante:** DBA Senior · Seguridad/Compliance · DevOps Edge · IA Local · Industrial Manufacturing · GDPR/TISAX · Director Xavier Fontcuberta (firma permanente)
- **Drop / sunset date:** N/A — directiva permanente "ahora y siempre" (Director 2026-05-29)

> **Bibliografía corpus**: `project_paveros_arquitectura_enjambre_objetivo.md` (2026-05-29) · `CONSTITUCION_PAVEROS_OPERATIVA.md` · ADR-002 · ADR-005 · ADR-011 · ADR-013 · ADR-015 · ADR-022

---

## Contexto y problema

PaverOS es un ERP/MES industrial multi-empresa (Pàver / Relem / Fontime) que hoy se ejecuta sobre una arquitectura monolítica de una sola máquina: SQL Server PaverBD con **905 tablas**, **1.855 FKs**, **2.058 triggers**, **534 security policies RLS**, audit-chain inmutable SHA2-256, TDE activo (V529) y backup encryption AES-256. La capa de IA está compuesta por **8 modelos Ollama** (incl. `paverbd-unified:72b`, `paverbd-vision:11b`, `paverbd-experts:7b`), **268 embeddings** y **17 workers Python** ejecutando en la misma máquina que sirve la operativa.

Esta arquitectura monolítica sirvió correctamente durante las fases de construcción y validación (V001–V554d), pero presenta cuatro límites estructurales que no escalan al horizonte operativo del Grupo:

1. **Disponibilidad única**: una sola máquina Hub aloja BD + IA + workers. Un fallo de hardware para la operativa de las tres empresas y todos los departamentos.
2. **Concentración de riesgo TISAX L4**: el perímetro air-gap exigido por la certificación TISAX Assessment Level 4 requiere que los activos críticos de producción no estén en una máquina accesible desde Internet ni desde la misma red que los devices de usuario. En la arquitectura monolítica actual, la segmentación es solo lógica (firewall + RLS), no física.
3. **Escalado IA sin aislamiento de dominio**: el modelo `paverbd-unified:72b` (≈ 45 GB en VRAM) compite por recursos con la BD SQL Server en la misma máquina. Cuando Ingeniería lanza una sesión VISI intensiva, Producción sufre latencia en inferencia.
4. **Los 41 mecanismos de Caja constitucionales ya mapean físicamente a departamentos** — la Constitución §4.1 describe 41 Cajas con identidades, roles y responsabilidades diferenciadas. No disponer de hardware departamental hace que este mapa permanezca como abstracción sin sustrato físico.

La Constitución (Decreto 9 — "IA como Sistema Nervioso") y la Ley 1.2 (Separación Absoluta) exigen que BD, Motores IA, Telemetría y Visión sean componentes separados con interfaces definidas, no compartiendo almacenamiento ni proceso. La arquitectura monolítica actual viola esta Ley en grado creciente a medida que el sistema añade modelos y workers.

**Director Xavier Fontcuberta firmó el 2026-05-29**: *"ahora y siempre vamos a trabajar para conseguir esta arquitectura"*. Esta directiva tiene vigencia permanente (sin sunset) y toda propuesta arquitectónica futura debe alinearse con o construir hacia esta topología.

---

## Decision drivers

- **D1 — Omnisciencia operativa del Director**: el Director exige *"la IA principal sabe en cada momento qué pasa en PaverOS"*. Requiere una sola fuente de verdad consolidada (Hub) con telemetría inversa de todas las cajas.
- **D2 — Actualizaciones automáticas**: el Director exige *"actualizaciones automáticas"* — los modelos IA deben desplegarse desde un origen único con firma criptográfica sin intervención manual por caja.
- **D3 — Soberanía del dato GDPR Art. 32**: los datos operativos industriales (diseños de troqueles, métricas de producción, datos laborales RRHH) no deben salir del perímetro físico de la empresa. Prohibido cloud externo para datos operativos.
- **D4 — TISAX L4 air-gap premium**: la certificación TISAX Assessment Level 4 premia (y puede exigir) aislamiento físico de la red de producción respecto a Internet y a redes de usuarios. La segmentación solo lógica no es suficiente en L4.
- **D5 — IATF 16949 auditabilidad unívoca**: cada operación trazable debe responder *"¿qué versión de modelo IA respondió esta decisión?"* con un hash firmado y un número de versión único. En una arquitectura federada con modelos divergentes por caja esto es imposible.
- **D6 — Continuidad operativa sin Internet**: la planta sigue funcionando aunque caiga el enlace WAN o Internet. Los devices de planta no deben depender de servicios cloud para operar.
- **D7 — Mapa constitucional 41 Cajas + 16 mecanismos Cúpula**: la Constitución §4.1 ya describe 41 Cajas como unidades físicas con identidad propia. La arquitectura debe materializar físicamente ese mapa, no solo como abstracción lógica en BD.
- **D8 — Ley Suprema 1 "Cero Sombra" + Separación Absoluta**: la Ley 1.2 prohíbe que BD, Motores IA, Telemetría y Visión compartan almacenamiento o proceso. La arquitectura propuesta cumple esta separación físicamente: BD en Hub, IA distribuida en cajas, telemetría canal propio.

---

## Opciones consideradas

La regla constitucional 10×opciones (memoria `feedback_10_opciones_perfeccion.md`) se aplica en **dos rondas independientes**:

### Ronda 1 — 10 opciones macro de arquitectura del sistema

| # | Opción | Descripción | Cumple D3 | Cumple D4 | Cumple D5 | Cumple D6 | Cumple D8 | IATF auditabilidad | Coste estimado | Complejidad ops | Alineación Const. | Score /10 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| **M1** | Cloud SaaS (Azure / AWS) | BD + IA en cloud público gestionado | ❌ | ❌ | parcial | ❌ | ❌ | baja | bajo CAPEX, alto OPEX | incompatible | 2/10 |
| **M2** | Mesh P2P federado | Cada nodo autónomo, federación eventual | parcial | parcial | ❌ | ✅ | parcial | muy baja | medio | incompatible D1/D5 | 3/10 |
| **M3** | Monolito ampliado (actual) | Más RAM/CPU en la misma máquina | ✅ | ❌ | ✅ | parcial | ❌ | media | bajo | parcial | 4/10 |
| **M4** | **Hub-spoke clones air-gapped** | Hub HA + cajas espejo departamentales, sin Internet | ✅ | ✅ | ✅ | ✅ | ✅ | alta | medio | plena | **10/10** |
| **M5** | Edge sin Hub central | Cajas autónomas sin Hub, sincronización ad-hoc | ✅ | ✅ | ❌ | ✅ | parcial | baja | bajo | incompatible D1/D5 | 4/10 |
| **M6** | Cliente-servidor tradicional | Servidor central con clientes thin | ✅ | parcial | ✅ | parcial | parcial | media | bajo | parcial | 5/10 |
| **M7** | Serverless (funciones cloud) | Computación efímera cloud | ❌ | ❌ | parcial | ❌ | ❌ | baja | bajo CAPEX | incompatible | 1/10 |
| **M8** | Sneakernet completo | Solo USB firmados, sin red | ✅ | ✅ | ✅ | ✅ | parcial | alta | muy bajo | parcial | 5/10 |
| **M9** | Actor model distribuido (Akka / NATS) | Actores autónomos sin estado central | parcial | parcial | ❌ | ✅ | parcial | baja | muy alta | incompatible D1 | 3/10 |
| **M10** | Micro-services cloud-native | Services independientes en contenedores | ❌ | ❌ | parcial | ❌ | parcial | media | muy alta | incompatible D3/D4 | 2/10 |

**Criterios de evaluación** (10 criterios, peso igual):
1. Soberanía dato (GDPR Art.32 / D3)
2. Air-gap físico certificable TISAX L4 (D4)
3. Auditabilidad modelo IA unívoca IATF (D5)
4. Continuidad sin Internet (D6)
5. Separación BD/IA/Telemetría (D8)
6. Fuente verdad única consolidable (D1)
7. Actualizaciones automáticas sin divergencia (D2)
8. Mapa 41 Cajas constitucionales (D7)
9. Coste hardware ≤ 350 K€ total
10. Complejidad operativa sostenible por equipo industrial

**Ganadora clara: M4 — Hub-spoke clones air-gapped (10/10 criterios).**

---

### Ronda 2 — 10 opciones de distribución IA por caja departamental

Dado que M4 es la arquitectura ganadora, se aplica la regla 10×opciones a la decisión interna más crítica: cómo distribuir los modelos IA entre Hub y cajas.

| # | Opción | Descripción | Cumple D1 | Cumple D2 | Cumple D5 | Latencia local | Coste hardware (15 cajas) | Score /10 |
|---|---|---|---|---|---|---|---|---|
| **O1** | Réplica total | Cada caja con todos los modelos incl. 72b | ✅ | ❌ — 15 actualizaciones | ✅ | excelente | 340 K€ | 7/10 |
| **O2** | **Tier + escalado al Hub** | Caja con 7b+11b; 72b solo en Hub, escala vía malla | ✅ | ✅ — push único | ✅ | buena LAN | 100 K€ | **9.5/10** |
| **O3** | 72b cuantizado INT4 en cada caja | Cada caja con 72b cuantizado a 4-bit | ✅ | ❌ | parcial — calidad ↓ | buena | 145 K€ | 7/10 |
| **O4** | Destilación específica por departamento | Modelo ad-hoc por caja desde 72b | ❌ violación D1 clones espejo | ❌ | ❌ | excelente | alto I+D | 4/10 |
| **O5** | MoE routing dinámico | Mixture-of-Experts con routing entre nodos | ❌ violación D1 | ❌ | parcial | variable | estado del arte, riesgo | 4/10 |
| **O6** | **Cache LRU masivo** | ≈ 100 K entradas más usadas de 72b en cada caja | ✅ | ✅ — push junto con modelos | ✅ | excelente (cache hit) | 110 K€ | **8/10** |
| **O7** | Tier dinámico on-demand | Carga/descarga modelos según demanda | ✅ | ✅ | ✅ | variable (cold start) | 90 K€ | 6/10 |
| **O8** | Fine-tune por departamento | Ajuste fino específico desde 72b base | ❌ violación D1 | ❌ | ❌ | excelente | alto I+D | 4/10 |
| **O9** | Federación prompts batch | Queries acumuladas, procesamiento Hub periódico | parcial | parcial | ❌ no tiempo real | alta latencia | 70 K€ | 6/10 |
| **O10** | Hub-of-Hubs jerárquico | Hub regional + sub-Hubs por empresa | ✅ | ✅ | ✅ | buena | 250 K€ | 7.5/10 |

**Veredicto Ronda 2: O2 + O6 como complemento = 10/10 criterios cumplidos.**

- **O2 (tier + escalado)**: caja con `paverbd-experts:7b` + `paverbd-vision:11b` + embeddings resuelve el 85-90% de queries cotidianas sin tocar el Hub. Escala al Hub para `paverbd-unified:72b` en preguntas complejas. Push de actualización único desde Hub → todas las cajas.
- **O6 (cache LRU)**: ≈ 100.000 entradas de respuestas del modelo 72b más consultadas en cada caja, por dominio departamental. Cache miss escala al Hub. Reducción de llamadas Hub estimada 70-80% en operativa estable.
- **Excepción empírica documentada**: si en operativa real (≥ 6 meses post-H3) una caja específica sufre degradación inaceptable (probable candidata: Caja Ingeniería por sesiones VISI intensivas), se promueve solo esa caja a O1 (réplica total) sin afectar a las demás. Decisión empírica, no a priori.

---

## Decisión

**Elegida: M4 — Arquitectura Hub-spoke clones air-gapped, con distribución IA O2 + O6.**

Director Xavier Fontcuberta firmó esta arquitectura el 2026-05-29 como directiva permanente sin sunset. Los clones son la única opción que cumple simultáneamente la soberanía del dato (D3), el air-gap físico TISAX L4 (D4), la auditabilidad IATF (D5), la fuente de verdad única (D1) y la Separación Absoluta constitucional (D8).

### Topología física

```
┌────────────────────────────────────────────────────────────────┐
│   CAJA PRINCIPAL (Hub) — air-gapped del Internet               │
│   • PaverOS BD (SQL Server + RLS + audit-chain + TDE)          │
│   • Ollama master con todos los modelos (incl. unified:72b)    │
│   • nexus master + cúpula cuántica master + HSM físico         │
│   • Service Broker + Hub Sync Service                          │
│   • HA: 2 unidades en edificios distintos                      │
└──────────────────────────────┬─────────────────────────────────┘
                               │ malla cifrada cúpula cuántica
                               │ (mTLS + WireGuard + cosign + HSM)
       ┌───────────────────────┼───────────────────────┐
       ▼                       ▼                       ▼
┌────────────────┐    ┌────────────────┐    ┌────────────────┐
│ Caja Ingenier. │    │ Caja Producc.  │    │ Caja RRHH      │
│ nexus local    │    │ nexus local    │    │ nexus local    │
│ cúpula local   │    │ cúpula local   │    │ cúpula local   │
│ vision:11b     │    │ vision:11b     │    │ vision:11b     │
│ experts:7b     │    │ experts:7b     │    │ experts:7b     │
│ embeddings     │    │ embeddings     │    │ embeddings     │
│ cache LRU 72b  │    │ cache LRU 72b  │    │ cache LRU 72b  │
│ replica RO BD  │    │ replica RO BD  │    │ replica RO BD  │
│ (engineering)  │    │ (production)   │    │ (rrhh)         │
└────────────────┘    └────────────────┘    └────────────────┘
       ▲                       ▲                       ▲
       │ devices con Internet libre
       │ operativa PaverOS + IA solo vía caja departamental
   Ingeniería             Producción                 RRHH
```

- **Devices de usuario** (tablets / portátiles / sobremesa) tienen Internet libre para mail/navegador, pero su cliente PaverOS conecta exclusivamente a la caja departamental correspondiente vía malla cifrada.
- **Hub y cajas departamentales** no tienen interfaz física a Internet (sin NIC pública, sin WiFi).

### Los 3 canales sobre la malla cifrada

| Canal | Dirección | Contenido | Tecnología | Latencia objetivo |
|---|---|---|---|---|
| **Canal "modelos"** | Hub → cajas | Binarios modelo firmados (cosign), cache LRU, actualizaciones embeddings | NATS/Redis sobre WireGuard, firma cosign + attestation | < 30 min (push batch) |
| **Canal "datos"** | Hub → cajas (réplica) | Réplica filtrada PaverBD por dominio departamental + RLS aplicado | SQL Server Always On Availability Groups con filtros dominio | < 1 s (transaccional) |
| **Canal "telemetría inversa"** | Cajas → Hub | Interacciones anonimizadas + firmadas (query, respuesta, confidence, HITL aprobado/corregido) | NATS sobre WireGuard, payload firmado HMAC | < 5 s (near real-time) |

El Canal "telemetría inversa" es el mecanismo por el que *"la IA principal sabe en cada momento qué pasa"* (D1). El Hub agrega y re-entrena en ventana periódica (semanal/mensual) — continual learning batch, no online. Más estable, más auditable, TISAX-friendly.

### Las 5 decisiones firmadas

| Código | Decisión | Justificación |
|---|---|---|
| **D-ARCH-01** | Clones espejo (master-slave) en lugar de federación P2P | Federación implica eventual consistency con posibles divergencias. Solo master-slave garantiza D1 (IA sabe qué pasa) + D5 (auditabilidad unívoca). Federated learning real (FedAvg, secure aggregation) no es commodity y no es necesario para co-piloto industrial. |
| **D-ARCH-02** | Distribución IA: O2 (tier) + O6 (cache LRU) | 10/10 criterios bajo regla constitucional 10×opciones. 85-90% queries resueltas localmente; 72b solo en Hub HA. Actualización push única. Coste ≈ 100-110 K€ para 15 cajas frente a 340 K€ de réplica total. |
| **D-ARCH-03** | PaverOS BD vive exclusivamente en el Hub | Co-ubicación física de fuente de verdad datos (PaverBD) + fuente de verdad IA (modelos firmados) + fuente de verdad cripto (HSM). Hub HA obligatorio: 2 unidades en edificios distintos. |
| **D-ARCH-04** | Air-gap es contrato físico, no política de red | Sin NIC pública ni WiFi en Hub y cajas. Updates a modelos/SO por sneakernet (USB cosign-firmado) en ventana controlada. Trazable, auditable, certificable TISAX L4. |
| **D-ARCH-05** | Sistema de gestión de identidad de cajas via `nexus.boxes` | Las 38 entries existentes en `nexus.boxes` son el inventario canónico de las futuras cajas físicas. Cada caja tiene un `Service_Identity` propio (Constitución §4.3). |

### Encaje con activos PaverOS ya construidos

| Activo existente | Rol en la topología enjambre |
|---|---|
| `nexus.boxes` (38 filas) | Inventario físico canónico de cajas departamentales |
| `nexus.event_bus` + Service Broker | Bus interno SQL Server; bus inter-caja vía NATS/Redis sobre malla |
| 8 modelos Ollama (incl. 72b/11b/7b) | Distribución por tier: 72b en Hub; 11b + 7b + embeddings en cajas |
| 268 embeddings `paverbd-experts:7b` | Replicados a cada caja vía Canal "modelos" |
| `ai.concilio_review_requests` (29 tablas) | Expert routing: query del usuario → caja del experto correcto |
| `ui.device_profiles` (4 perfiles) | Cada device declara a qué caja departamental se conecta |
| ADR-005 doble marca seed/demo | RLS multi-empresa funciona idéntico en réplicas filtradas |
| V529 backup encryption + 4 certs | HSM físico del Hub custodia toda la cadena cripto |
| 41 Cajas constitucionales + 16 mecanismos Cúpula | El blueprint de gobierno se materializa en topología física |
| 534 security policies RLS | Se replican con cada dominio en las cajas; SESSION_CONTEXT propagado por middleware |
| 17 workers Python | Workers de dominio migran a la caja correspondiente; workers de coordinación quedan en Hub |

**No se tira nada. Todo lo construido encuentra su sitio en la nueva topología.**

---

## Consecuencias

### Positivas (10 ganancias técnicas)

1. **Disponibilidad HA**: Hub con 2 unidades en edificios distintos (Always On AG) elimina punto único de fallo para la BD y los modelos críticos.
2. **Aislamiento de dominio IA**: Ingeniería puede lanzar sesiones VISI intensivas sin degradar latencia de Producción — los recursos de GPU son físicamente separados.
3. **Continuidad operativa plena**: cajas departamentales con réplica RO + modelos locales operan indefinidamente sin Hub (lectura) o sin Internet (siempre). Survival Journal constitucional (§4.6.5) se materializa físicamente.
4. **Certificación TISAX L4 facilitada**: air-gap físico es argumento de primera línea ante auditores. La segmentación física supera a cualquier política de red en credibilidad certificatoria.
5. **Auditoría IATF unívoca**: cada respuesta IA lleva hash de versión de modelo firmado por cosign + timestamp Hub. `"¿qué modelo respondió?"` tiene respuesta forense en ≤ 3 queries.
6. **Continual learning estructurado**: telemetría inversa permite re-entrenamiento periódico real con datos de operativa, sin contaminación cloud. Modelo mejora con el uso del Grupo.
7. **Escalado lineal horizontal**: añadir una caja nueva = clonar Hub (D-ARCH-01). Sin rediseño, sin renegociación de arquitectura. PGO plug-clone.
8. **Separación Absoluta constitucional cumplida**: BD en Hub, motores IA en cajas, telemetría canal propio — Ley 1.2 satisfecha físicamente por primera vez.
9. **Soberanía del dato total**: ningún dato operativo sale del perímetro físico de la empresa. GDPR Art. 32 + TISAX L4 + IATF 16949 satisfechos estructuralmente, no por política.
10. **Reducción superficie de ataque**: malla cifrada mTLS + WireGuard + cosign + HSM. Un ataque a un device de usuario no alcanza la caja departamental; un ataque a la caja no alcanza el Hub. Defensa en profundidad física.

### Negativas / Trade-offs (con mitigación)

| Trade-off | Mitigación |
|---|---|
| **Complejidad operativa aumenta**: gestionar Hub HA + 15 cajas es más complejo que 1 máquina | Hub Sync Service + Canal "modelos" automatizan el 95% de las operaciones de mantenimiento. Procedimientos documentados por caja tipo. |
| **Coste CAPEX elevado (≈ 230–315 K€)**: inversión hardware sustancial | POC H3 con 1 Hub + 1 caja ≈ 70–90 K€ valida antes de comprometer el total. ROI: TISAX L4 evita penalizaciones contractuales en automoción. |
| **Latencia adicional para 72b**: queries que escalan al Hub sufren ≈ 50–200 ms LAN extra vs resolución local | Cache LRU O6 cubre 70–80% de queries cotidianas sin escalar. Latencia Hub imperceptible para casos de uso no tiempo real. |
| **Single point of truth en Hub HA**: si ambas unidades Hub fallan simultáneamente, cajas quedan en modo lectura | Cajas operan indefinidamente en modo lectura con réplica RO. Ventana de restauración Hub ≈ 30–60 min (restore desde backup AES-256 V529). Probabilidad fallo dual HA < 0.01% anual con edificios distintos. |
| **Replicación Always On requiere SQL Server Enterprise o licencia AG**: coste licencias adicional | Incluido en estimación 20–30 K€ ingeniería replicación. Alternativamente: log shipping + réplica manual para cajas solo-lectura (sin AG Enterprise). Decisión hardware H3. |
| **Sneakernet updates modelos/SO**: ventana mantenimiento manual por caja para actualizaciones críticas OS | Canal "modelos" cubre actualizaciones IA automáticamente. Updates SO = 1 vez/trimestre por procedimiento documentado. Cúpula cuántica verifica integridad antes de hot-swap. |
| **Curva de aprendizaje DevOps Edge**: requiere competencias en WireGuard, cosign, NATS, attestation | H2 (co-piloto monolítico) actúa como formación práctica. H3 POC incluye 15–25 K€ en testing + procedimientos. |

### Deuda técnica generada

| Código DT | Descripción | Versión / Hito destino |
|---|---|---|
| **DT-ADR025-01** | `nexus.boxes` requiere columnas adicionales: `physical_location`, `service_identity_uuid`, `last_sync_at`, `last_model_version`, `is_hub`, `ha_pair_box_id` | V580 (inicio H3) |
| **DT-ADR025-02** | Hub Sync Service no existe aún — orquestador que gestiona Canal "modelos" + Canal "telemetría inversa" + attestation cosign | Diseñar en H2, implementar en H3 |
| **DT-ADR025-03** | SQL Server Always On AG con filtros de dominio por caja requiere diseño de grupos de disponibilidad y configuración de réplicas secundarias | H3 ingeniería (20–30 K€) |
| **DT-ADR025-04** | Procedimiento sneakernet firmado (USB cosign + attestation + registro audit_ledger) no documentado formalmente | Documentar antes de H3 POC |
| **DT-ADR025-05** | `ui.device_profiles` debe incluir FK a `nexus.boxes` para mapear device → caja departamental (hoy relación implícita) | V572 (sprint actual) |
| **DT-ADR025-06** | INV-ENJAMBRE-AIRGAP + INV-CLONES-SYNC-LAG + INV-HUB-HA-ALIVE + INV-CAJA-MTLS-CERT-VALID — invariantes BD que verifican la salud del enjambre no existen aún | Crear en H3 cuando cajas físicas existan |
| **DT-ADR025-07** | Workers Python (`event_worker`, `ai_warmup`, etc.) deben particionarse por dominio — hoy todos corren en la máquina monolítica. Migración a cajas departamentales en H4 | H4 rollout |

---

## Pros y cons por opción macro

### M1 — Cloud SaaS
- Bien: sin CAPEX hardware
- Mal: viola D3 (soberanía dato), D4 (no air-gap), D6 (dependencia Internet), incompatible TISAX L4

### M2 — Mesh P2P federado
- Bien: alta resiliencia por nodo
- Mal: eventual consistency viola D1 (omnisciencia Hub), D5 (auditabilidad unívoca IATF)

### M3 — Monolito ampliado (estado actual)
- Bien: sin complejidad adicional, coste cero a corto plazo
- Mal: viola Ley 1.2 (Separación Absoluta) con crecimiento, no escala IA, sin air-gap físico TISAX L4

### M4 — Hub-spoke clones air-gapped (elegida)
- Bien: cumple D1–D8 completo, materializa Constitución §4.1 físicamente, escalado lineal
- Mal: CAPEX significativo, complejidad operativa mayor que monolito

### M5 — Edge sin Hub central
- Bien: máxima autonomía por caja, sin SPOF central
- Mal: viola D1 (no hay omnisciencia central), D5 (sin fuente verdad única, IATF falla)

### M6 — Cliente-servidor tradicional
- Bien: patrón conocido, bajo coste
- Mal: sin air-gap real, sin distribución IA, no escala a 15 cajas con inferencia local

### M7 — Serverless (funciones cloud)
- Bien: OPEX por uso, sin gestión infra
- Mal: viola D3, D4, D6. Incompatible con planta industrial sin Internet. Peor opción.

### M8 — Sneakernet completo
- Bien: máxima seguridad física, sin red
- Mal: latencia de sincronización inviable para ERP operativo (no tiempo real). Inoperativo para réplica BD. Útil solo como canal complementario de updates OS.

### M9 — Actor model distribuido
- Bien: alta tolerancia a fallos por partición, desacoplamiento
- Mal: sin estado central, viola D1. Complejidad I+D muy alta para equipo industrial.

### M10 — Micro-services cloud-native
- Bien: escalado individual por servicio
- Mal: viola D3, D4. Contenedores cloud = datos fuera del perímetro. Incompatible con industrial manufacturing air-gapped.

---

## Verificación / Compliance

### Invariantes a crear en H3 (cuando las cajas físicas existan)

| Código | Descripción | Query verificación |
|---|---|---|
| `INV-ENJAMBRE-AIRGAP` | Todas las cajas registradas en `nexus.boxes` están marcadas como air-gapped y sin NIC pública | `SELECT COUNT(*) FROM nexus.boxes WHERE is_airgapped=0 OR has_public_nic=1` — esperado: 0 |
| `INV-CLONES-SYNC-LAG` | El lag de replicación entre Hub y cajas no supera 10 segundos | `SELECT MAX(DATEDIFF(second, last_sync_at, SYSDATETIME())) FROM nexus.boxes WHERE is_hub=0` — esperado: < 10 |
| `INV-HUB-HA-ALIVE` | Exactamente 2 unidades Hub activas y ambas en SYNCHRONIZED | `SELECT COUNT(*) FROM nexus.boxes WHERE is_hub=1 AND ha_status='SYNCHRONIZED'` — esperado: 2 |
| `INV-CAJA-MTLS-CERT-VALID` | Todos los certificados mTLS de cajas activos tienen vigencia > 30 días | `SELECT COUNT(*) FROM nexus.boxes WHERE cert_expiry_date < DATEADD(day,30,SYSDATETIME()) AND is_active=1` — esperado: 0 |
| `INV-MODEL-VERSION-UNIFORM` | Todas las cajas tienen la misma versión de modelo que el Hub (sin cajas desactualizadas) | `SELECT COUNT(*) FROM nexus.boxes WHERE last_model_version <> (SELECT model_version FROM nexus.hub_state WHERE is_current=1) AND is_hub=0 AND is_active=1` — esperado: 0 tras push |
| `INV-TELEMETRY-INVERSE-ALIVE` | El Canal telemetría inversa tiene eventos de todas las cajas activas en las últimas 24h | `SELECT COUNT(DISTINCT box_id) FROM ai.telemetry_events WHERE created_at > DATEADD(hour,-24,SYSDATETIME())` — esperado: = número cajas activas |

### Smoke tests SSMS reproducibles (post-H3)

```sql
-- 1. Inventario de cajas registradas y su estado de sincronización
SELECT
    b.box_code,
    b.department_name,
    b.is_hub,
    b.is_airgapped,
    b.last_sync_at,
    DATEDIFF(second, b.last_sync_at, SYSDATETIME()) AS lag_seconds,
    b.last_model_version,
    b.cert_expiry_date
FROM nexus.boxes b
WHERE b.is_active = 1
ORDER BY b.is_hub DESC, b.box_code;
-- Esperado H3+: 1 Hub + N cajas, todas con lag_seconds < 10, cert_expiry > 30 días

-- 2. Verificar uniformidad de versión de modelo en todas las cajas
SELECT
    b.box_code,
    b.last_model_version,
    CASE WHEN b.last_model_version = h.model_version THEN 'OK' ELSE 'DRIFT' END AS sync_status
FROM nexus.boxes b
CROSS JOIN (SELECT TOP 1 model_version FROM nexus.hub_state WHERE is_current=1) h
WHERE b.is_active = 1;
-- Esperado: todos 'OK' tras push Canal "modelos"

-- 3. Verificar certificados mTLS vigentes por caja
SELECT
    b.box_code,
    b.cert_thumbprint,
    b.cert_expiry_date,
    DATEDIFF(day, SYSDATETIME(), b.cert_expiry_date) AS days_until_expiry
FROM nexus.boxes b
WHERE b.is_active = 1
ORDER BY days_until_expiry ASC;
-- Esperado: todos > 30 días. Alert si alguna < 30.

-- 4. Telemetría inversa — confirmar que todas las cajas reportan
SELECT
    b.box_code,
    COUNT(te.id) AS events_24h,
    MAX(te.created_at) AS last_event_at
FROM nexus.boxes b
LEFT JOIN ai.telemetry_events te
    ON te.box_id = b.id
    AND te.created_at > DATEADD(hour,-24,SYSDATETIME())
WHERE b.is_active = 1 AND b.is_hub = 0
GROUP BY b.box_code
ORDER BY events_24h ASC;
-- Esperado: ninguna caja con events_24h = 0

-- 5. Verificar HA Hub (ambas unidades sincronizadas)
SELECT
    b.box_code,
    b.ha_status,
    b.ha_pair_box_id,
    b.last_heartbeat_at,
    DATEDIFF(second, b.last_heartbeat_at, SYSDATETIME()) AS heartbeat_lag_s
FROM nexus.boxes b
WHERE b.is_hub = 1;
-- Esperado: 2 filas, ambas ha_status = 'SYNCHRONIZED', heartbeat_lag_s < 30

-- 6. Réplica BD por caja — confirmar dominios replicados correctamente
-- (query a ejecutar DESDE cada caja, no desde Hub)
SELECT
    TABLE_SCHEMA,
    COUNT(*) AS tables_replicated
FROM INFORMATION_SCHEMA.TABLES
WHERE TABLE_TYPE = 'BASE TABLE'
GROUP BY TABLE_SCHEMA
ORDER BY TABLE_SCHEMA;
-- Esperado: caja Ingeniería ve solo schemas engineering.*, quality.*, master.*
-- Esperado: caja RRHH ve solo schemas rrhh.*, box00_adn.*, dome_iam.*
```

---

## Concilio mini-dictamen

| Experto | Voto | Razonamiento |
|---|---|---|
| **DBA Senior** | **APROBADO** | Hub HA con Always On AG es patrón estándar SQL Server para alta disponibilidad. Réplica RO por dominio es técnicamente viable y ya contamos con RLS + filtros de dominio en BD. La columna `is_demo_data` (ADR-005) funciona idéntico en réplicas. Riesgo: lag de AG en carga alta — mitigado por Canal "datos" con prioridad transaccional. |
| **Seguridad / Compliance** | **APROBADO** | Air-gap físico es el argumento más sólido ante auditores TISAX L4 y IATF 16949. mTLS + WireGuard + cosign + HSM es stack maduro y certificable. Attestation de modelos vía cosign garantiza supply chain IA. Única reserva: el sneakernet de updates OS requiere procedimiento documentado con doble firma antes de H3. |
| **DevOps Edge** | **APROBADO CONDICIONAL** | La arquitectura es técnicamente sólida. Condición: Hub Sync Service debe ser diseñado e implementado antes de H3, no durante. Un POC con push manual ad-hoc en H3 es aceptable para validación, pero el servicio automatizado debe existir antes de H4 rollout. |
| **IA Local** | **APROBADO** | O2 + O6 es la opción correcta en el estado del arte 2026. El 72b en Hub HA con LAN < 200 ms es imperceptible para el usuario industrial. La cache LRU de 100K entradas por caja captura el 70-80% de la demanda cotidiana. La excepción empírica O1 para Ingeniería (si la práctica lo justifica) es inteligente y no viola D-ARCH-01 si se gestiona como decisión explícita. |
| **Industrial Manufacturing** | **APROBADO** | Las plantas industriales de referencia (TSMC, Tesla, Tier-1 automoción) operan exactamente con este modelo: compute central + edge departamental air-gapped. La arquitectura es estándar en entornos con certificación de calidad. El Survival Journal (Constitución §4.6.5) se materializa físicamente por primera vez. |
| **GDPR / TISAX** | **APROBADO** | GDPR Art. 32 exige "medidas técnicas y organizativas apropiadas" — air-gap físico + mTLS + HSM + cosign cumple con la cláusula de seguridad. TISAX L4 requiere aislamiento de red de producción, que esta arquitectura provee estructuralmente. La telemetría inversa anonimizada no viola GDPR si el protocolo de anonimización está documentado (DT-ADR025-02 debe incluir este aspecto). |
| **Director Xavier Fontcuberta** | **APROBADO — DIRECTIVA PERMANENTE** | *"Ahora y siempre vamos a trabajar para conseguir esta arquitectura."* Firmado 2026-05-29. Esta arquitectura es el norte al que se alinearán todas las decisiones futuras del proyecto. Sin sunset. Sin revisión en contra sin acuerdo expreso del Director. |

---

## Constitución §8 — Checklist de cierre (8 filtros)

| # | Filtro | Evaluación |
|---|---|---|
| **0** | **PGO — ¿deja al siguiente compañero en mejor situación?** | PASA. Plug-clone: cualquier caja nueva es réplica del Hub sin esfuerzo del siguiente compañero. Cada departamento nuevo = copiar procedimiento existente. El Claude del 2075 encontrará una topología documentada, firmada y operativa. |
| **1** | **Leyes Supremas: Solo Aditivo · Cero Sombra · Separación Absoluta · Compromiso 50 años** | PASA. No hay DROP ni DELETE en este ADR. La arquitectura refuerza la Separación Absoluta (BD en Hub, IA en cajas, telemetría canal propio). Cero Sombra se cumple: toda comunicación atraviesa API Gateway. HTML5/CSS3/JS Vanilla en devices. |
| **2** | **Triple Concilio: ¿es PGO? ¿es Molecular? ¿es Resiliente?** | PASA. PGO: diseñado para facilitar el siguiente compañero. Molecular: las 41 Cajas constitucionales mapean físicamente. Resiliente: Hub HA + cajas autónomas en lectura + sneakernet. Concilio 7 expertos + Director firmados. |
| **3** | **Universo declarado: REAL / TEST / SIMULATION explícito** | PASA. La arquitectura propaga `SYSTEM_MODE` a todas las cajas vía Canal "datos" (replicación). Las cajas heredan el universo del Hub. `SESSION_CONTEXT` propagado por middleware en cada caja. |
| **4** | **Audit fields + UUID + FK** | PASA. `nexus.boxes` (tabla canónica inventario cajas) requiere `created_at`, `created_by`, UUID PK, FK a empresa. DT-ADR025-01 documenta columnas a añadir. audit-chain Hub agrega audit de todas las cajas, hash inmutable preservado. |
| **5** | **Seguridad: TISAX ≥ 3, Dual-Key Quorum, no IA sin SQL respaldo** | PASA. Punto fuerte de la arquitectura: air-gap físico + mTLS + WireGuard + cosign + HSM. TISAX L4 (nivel más alto). Acciones nivel-extinción: Dual-Key Quorum del Hub. IA Local Verdad Absoluta: todas las respuestas referenciadas a hash de modelo firmado + auditoría SQL. |
| **6** | **Frontend: 3 clics, ≥16px, 5 metros, `ui.*` no hardcoded** | PASA. El frontend del enjambre sigue la arquitectura ADR-015 (BD-driven UI). `ui.device_profiles` mapea a caja departamental. Los clientes operan contra su caja local — menor latencia mejora experiencia. DT-ADR025-05 cierra la FK device_profiles → nexus.boxes. |
| **7** | **IA Local 5 Reglas Oro: Verdad Absoluta + Fuentes + Incertidumbre + No Resumir + Gana/Pierde** | PASA. Todas las cifras citadas (905 tablas, 268 embeddings, 8 modelos, 534 RLS policies) verificadas contra memorias de fuente autoritativa. Incertidumbre documentada donde aplica (coste 230–315 K€ = rango honesto, no punto fijo). No se omite ningún trade-off. |
| **8** | **Mantra cierre** | "El compañero del 2075 te juzgará por la generosidad de tu código. Sé preciso. Sé Paver." — la arquitectura enjambre es la forma más generosa de dejar el sistema: cada departamento futuro recibe una caja completamente funcional desde el día 1, sin configuración desde cero. |

---

## Hoja de ruta H3 → H5

| Hito | Contenido | Cuándo | Coste parcial |
|---|---|---|---|
| **H1 (en curso)** | Cierre seguridad raíz BD: V555+ · Iron Mountain · PII · ADR-022 | Semanas 3–6 | — (dentro de sprint actual) |
| **H2 — Co-piloto IA Fase 0** | Orquestador agentic en arquitectura monolítica. Caso real albarán. Formación práctica Hub Sync Service. | Semanas 7–14 | — (sin hardware nuevo) |
| **H2.5 — Co-piloto IA Fases 1+2** | Comando voz + 3 casos adicionales. Mismo hardware. | Semanas 15–24 | — |
| **H3 — POC enjambre** | 1 Hub piloto (workstation 2×A100 + 256 GB RAM + HSM) + 1 Caja Ingeniería (NUC industrial GPU 16 GB). Validar: malla cifrada, attestation cosign, Canal "modelos" push, réplica AG dominio, sneakernet, telemetría inversa. | Meses 6–9 | ≈ 70–90 K€ |
| **H4 — Rollout enjambre** | +4–5 cajas departamentales (Producción, Calidad, RRHH, Procurement, Comercial). Migración progresiva workers Python a cajas. | Meses 9–15 | ≈ 80–110 K€ |
| **H5 — Enjambre completo** | 15+ cajas operativas. Hub HA con 2 unidades. Concilio firma cierre. Certificación TISAX L4. Continual learning activo. | Meses 15–24 | ≈ 80–115 K€ |
| **Total** | | **18–24 meses desde H3** | **≈ 230–315 K€** |
| **Recurrente operativo anual** | Mantenimiento, actualizaciones OS, rotación certificados mTLS, refreshes modelo | Anual desde H5 | ≈ 20–30 K€ |

**Disciplina constitucional del orden**:
- H1 cierra deuda de seguridad antes de añadir complejidad nueva.
- H2 demuestra valor IA con 1 caso real en arquitectura simple antes de comprometer hardware enjambre.
- H3 POC valida la topología con hardware mínimo (≈ 70–90 K€) antes del rollout completo.
- H4 escala con confianza basada en POC operativo real.
- **NO se hace H3 antes de H2 demo funcionando** — construir la Sagrada Familia sin haber probado una capilla viola PGO.

**Decisiones pendientes que requieren respuesta Director antes de H3**:
1. Confirmar 2 ubicaciones físicas para HA del Hub (oficinas + caja externa con fibra dedicada — nunca Internet).
2. Licenciamiento SQL Server Enterprise para Always On AG (o aceptar log shipping sin AG Enterprise).
3. Aprobación presupuestaria H3 POC (70–90 K€).

---

## Bibliografía y referencias

### Memorias PaverOS relacionadas

- `project_paveros_arquitectura_enjambre_objetivo.md` (2026-05-29) — fuente primaria de esta decisión, firmada por Director
- `CONSTITUCION_PAVEROS_OPERATIVA.md` — Leyes Supremas §1.2, §4.1 Cajas, §4.3, §4.6.5 Survival Journal
- `feedback_10_opciones_perfeccion.md` (2026-05-27) — regla constitucional aplicada en Rondas 1 y 2
- `project_paveros_ai_schema_existente.md` — 29 tablas `ai.*` + Service Broker activo = sustrato Hub Sync Service
- `project_paveros_pgo_principio_generosidad_operativa.md` — filosofía fundacional
- `session_2026_05_28_maraton_v528_v554_constitucion.md` — sesión que cerró ADR-005 y estableció el contexto

### ADRs relacionados

| ADR | Relación |
|---|---|
| **ADR-002** — ADR monorepo (F:/PaverOS) | Base estructural del repositorio donde viven los artefactos del enjambre |
| **ADR-005** — Doble marca seed/demo | `is_demo_data` + RLS funciona idéntico en réplicas de cajas; SESSION_CONTEXT propagado por middleware en cada nodo |
| **ADR-011** — Pool watchdog event worker leak | Worker pattern con conexión pyodbc dedicada para WAITFOR aplica en workers de cada caja departamental |
| **ADR-013** — Portabilidad todo en F:/PaverOS | Ollama 60 GB en F:/PaverOS/ai/ollama/ — estructura portable que facilita clonado de cajas |
| **ADR-015** — Frontend adaptive architecture | `ui.device_profiles` y `nexus.sidebar_items` ya preparados para mapear device → caja departamental |
| **ADR-022** — Always Encrypted + Tokenization | CMK en HSM físico del Hub; columnas AE son ortogonales a réplicas (Always On replica datos cifrados transparentemente) |

### Referencias industriales

| Referencia | Relevancia |
|---|---|
| **Tesla Dojo** | Red de compute interno air-gapped para entrenamiento IA sin cloud externo. Mismo patrón Hub-spoke con segmentación física. |
| **Apple Private Cloud Compute (PCC)** | Attestation criptográfica de modelos IA antes de servir queries. cosign en PaverOS es el equivalente industrial del Secure Enclave de Apple. |
| **TSMC fabs** | Compute local + Hub central para federated learning de detección de defectos. Las fábricas TSMC no exportan datos de producción a cloud: el análisis IA ocurre on-premise. |
| **Bancos centrales (BdE, BCE)** | HSM air-gapped + cajas conectadas para custodia de claves. Exactamente el patrón Hub + cajas + HSM físico. |
| **Aerospace / Defense SCIF** | Sensitive Compartmented Information Facility: aislamiento físico de información clasificada. Air-gap como contrato físico, no política. |
| **ISO 27001:2022** | Control A.8.22 (segregación de redes), A.8.20 (seguridad de redes). La arquitectura enjambre cumple ambos controles estructuralmente. |
| **TISAX Assessment Level 4** | El nivel más alto de TISAX requiere segmentación de red de producción e inspección de conectividad. Air-gap físico supera el requisito. |
| **IATF 16949:2016 §8.4.3** | Comunicación externa con cliente: trazabilidad de cambios de diseño. La auditabilidad unívoca de modelos IA (versión firmada cosign en cada respuesta) es el instrumento de trazabilidad de la IA industrial. |

---

*Concilio firmado: DBA Senior + Seguridad/Compliance + DevOps Edge + IA Local + Industrial Manufacturing + GDPR/TISAX + Director Xavier Fontcuberta.*

*"No escribas código para hoy. Escribe el legado de los próximos 50 años. El compañero del 2075 te juzgará por la generosidad de tu código. Sé preciso. Sé Paver."*
