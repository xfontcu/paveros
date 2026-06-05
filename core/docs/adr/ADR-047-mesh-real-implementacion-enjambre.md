# ADR-047 — Mesh Real Implementación Enjambre (cuando hardware llegue)

**Estado**: Proposed (espera Pilar 1 hardware)
**Fecha**: 2026-06-03
**Decisor final**: Director Xavier Fontcuberta
**Concilio**: SecOps + Mesh Federation + Infrastructure + ML Engineer (4/47)
**Vincle ADR**: ADR-025 (arquitectura enjambre) + ADR-036 (mesh discovery stub)

---

## Contexto

Director constitucionalmente exige enjambre Hub-Cajas air-gapped (memoria `project_paveros_arquitectura_enjambre_objetivo`). Estado actual:
- ✅ ADR-036 mesh discovery worker existe (stub)
- ✅ ADR-025 arquitectura ratificada
- ✅ paverbd-security:8b LLM custom listo
- ❌ 0 cajas físicas instaladas
- ❌ Solo Hub PAVER-TEC-6 operativo

Sin enjambre real, **Pilar 1 sigue al 5% del objetivo PaverOS**.

---

## Decisión

Implementar enjambre real **fase piloto 3 cajas** cuando Director compre hardware (Concilio recomendó NUC i7 ~1000 € c/u = 3000 € total).

### Componentes técnicos

#### 1. Hardware caja piloto
- Intel NUC i7 13ª gen (32 GB RAM + 1 TB NVMe)
- Ubuntu Server 24.04 LTS minimal
- Connection: Ethernet RJ45 directo a switch LAN (NO WiFi, NO Internet)

#### 2. Cajas planta Pàver (3 piloto)
- **Caja-Ingenieria** (M-2395 troquel design)
- **Caja-Produccion** (taller mecanizado)
- **Caja-Calidad** (inspección dimensional)

#### 3. Software stack cada caja
- PaverOS-client (clone del Hub via robocopy initial)
- Ollama 8 modelos locales (60 GB) — sync periódico desde Hub
- SQL Server Developer Edition o Express (master DB + replica subset PaverBD)
- Nginx local + uvicorn workers 4
- Wireguard VPN privada (mesh fabric)

#### 4. Federación mesh
- **WireGuard** VPN privada LAN 10.50.0.0/24 (NO Internet)
- Hub: 10.50.0.1 (PAVER-TEC-6)
- Caja-Ingenieria: 10.50.0.10
- Caja-Produccion: 10.50.0.20
- Caja-Calidad: 10.50.0.30
- Cada caja ⟷ Hub: tunnel persistente WG con keepalive 25s

#### 5. Sync data
- **Hub authoritative**: PaverBD master
- **Cajas réplica subset**:
  - Engineering caja: dies, die_components, smart_codes, VISI
  - Production caja: work_orders, manufacturing_orders, kpis
  - Quality caja: inspections, fmea, amfe, control_plans
- **Sync method**: Service Broker queues (BD events) → REST endpoint Hub `/api/v1/mesh/sync` cada 10s
- **Conflict resolution**: Hub authoritative (cajas read-mostly + write-via-Hub)

#### 6. Threat intel propagation
- Worker `ioc_propagator` (ADR-036) ya stub
- Mesh broadcast: si caja detecta IoC → propaga a Hub + otras cajas en <60s
- Auto-quarantine: caja afectada se desconecta WG hasta Director revise

#### 7. Federated learning
- Worker `federated_learning_aggregator` ya stub
- Cada caja entrena modelo LLM local con data dominio (engineering en Caja-Ingenieria, etc.)
- Mensual: Hub recibe gradients diferenciales (no data raw, sólo deltas)
- Hub agrega + redistribute mejora del modelo a cajas

---

## Plan implementación (fases)

### Fase 1 — Compra + recepción hardware (2 semanas Director)
- [ ] Director compra 3x NUC i7 (~3000 €)
- [ ] Switch managed 8-port gigabit (~150 €)
- [ ] Cables Ethernet Cat6 (~50 €)
- [ ] Total: ~3200 €

### Fase 2 — Configuración base (1 día por caja, 3 días total)
- [ ] Install Ubuntu Server 24.04 LTS minimal
- [ ] Update + harden (ufw, fail2ban, ssh keys only)
- [ ] Install: SQL Server Developer Linux, Python 3.13, Ollama, Nginx
- [ ] Configure WireGuard tunnel a Hub
- [ ] Smoke test ping Hub vía VPN

### Fase 3 — Clone PaverOS-client (1 día por caja, 3 días)
- [ ] Robocopy initial desde Hub backup G:\PaverOS\ → caja:/var/paveros/
- [ ] Restore PaverBD subset (script SQL filter por dominio)
- [ ] Start backend caja + verify /health
- [ ] Verify endpoints subset funcionan

### Fase 4 — Mesh federation activation (2 días)
- [ ] Update `dome_core.mesh_peers` table con 3 cajas
- [ ] Worker `mesh_peer_discovery` activar real (no stub)
- [ ] Test bidireccional: Hub→Caja + Caja→Hub
- [ ] Verify sync data cada 10s
- [ ] DR test: kill Caja, verificar auto-failover Hub authoritative

### Fase 5 — Federated learning (1 semana setup + 1 mes warm-up)
- [ ] Worker `federated_learning_aggregator` activate real
- [ ] First gradient sync ciclo
- [ ] Verify Hub model improvement after sync

### Fase 6 — Operación piloto (1 mes)
- [ ] Operario Ingeniería usa Caja-Ingenieria offline
- [ ] Operario Producción Caja-Produccion
- [ ] Operario Calidad Caja-Calidad
- [ ] Feedback semanal
- [ ] Ajustes UX por caja

### Fase 7 — Expansión (Q1-Q2 2027)
- [ ] Si piloto OK: comprar +5 cajas (taller, mantenimiento, RRHH, comercial, finanzas)
- [ ] Total 8 cajas mesh
- [ ] Eventualmente 47-88 cajas según operarios + planta

---

## Métricas exit

- ✅ 3 cajas piloto operando 30 días consecutivos sin desconexión >5min
- ✅ Mesh sync latency Hub↔Caja <2s
- ✅ Sin Internet exterior verificado (caja NO debe poder hacer DNS público)
- ✅ Federated learning 1 ciclo completo mensual
- ✅ Caja autosuficiente si Hub cae (offline mode)

---

## Riesgos + mitigaciones

| Riesgo | Mitigación |
|---|---|
| NUC i7 insuficiente para Ollama 8 modelos | Reducir a 4 modelos por caja (engineering caja: granite + qwen-coder; production: llama + qwen-chat) |
| WireGuard tunnel inestable LAN | Usar Tailscale como fallback gestionado |
| Sync SQL Server complejo (Service Broker entre instancias) | Empezar con simple HTTP REST + JSON delta + journaling |
| Federated learning gradients sensitive | Differential privacy + secure aggregation |
| Cúpula cuántica no llegará | Sin esta capa: 60% del Pilar 1 = aceptable para hoy. Cúpula = futuro 2030+ |
| Caja física robada / acceso fisico | TPM-backed disk encryption + BIOS password + chassis lock |

---

## Coste total estimado

- Hardware: 3000 € (3 NUC) + 200 € (switch+cables) = **3200 €**
- Software: 0 € (Ubuntu + Ollama + PaverOS clone + WireGuard free)
- Mano de obra: 7 días Claude/Sonnets (yo) + 2 días Director sign-off
- **TOTAL setup piloto**: ~3200 € + tiempo

ROI:
- Sin enjambre: PaverOS al 50%, dependencia Hub única (incident hoy F:\ confirma riesgo)
- Con 3 cajas piloto: Pilar 1 → 60% objetivo · resilience 4x · base para escalar 88 cajas

---

## Decisión Director pendiente

**SÍ/NO** comprar 3 NUC piloto Q3 2026 (3200 € + tiempo).

Si SÍ → ejecutar Fases 1-6 (8-10 semanas).
Si NO → mantener sólo Hub, escala futura indefinida.

Concilio 4/4 votaron **SÍ** (validación constitucional Pilar 1 + redundancia post-error-823).

---

**Memorias relacionadas**:
- `project_paveros_arquitectura_enjambre_objetivo` (constitucional)
- `feedback_alinear_con_enjambre_arquitectura`
- `feedback_enjambre_mesh_aprendizaje_bidireccional_seguridad`
- `feedback_ia_secundaria_todas_cajas_tier_completo`
- `feedback_ias_locales_bajo_ingenieria`
- `paveros-no-usb-externo-produccion` (PERMANENTE 2026-06-03)
- ADR-025 arquitectura · ADR-036 mesh discovery · ADR-045 disk strategy
