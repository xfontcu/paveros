# Caja 08 — Gmao

**Empresa**: Fontime
**Caja constitucional**: 08
**Descripción**: GMAO (Gestión Mantenimiento Asistida Ordenador)
**Responsable**: _<staff_id Director del departamento — pendiente asignación>_
**Estado**: `empty` (esqueleto generado 2026-05-30)

## Misión

_GMAO (Gestión Mantenimiento Asistida Ordenador) para empresa Fontime._

## Contratos I/O

### Entradas (INPUTS desde otras cajas o Hub)
- de Hub: _<qué recibe del Hub Sync Service — pendiente>_
- de caja-XX-otro: _<flujo cross-caja — pendiente>_

### Salidas (OUTPUTS a otras cajas o Hub)
- a Hub: _<telemetría push, datos consolidados — pendiente>_
- a caja-XX-otro: _<flujo cross-caja — pendiente>_

## APIs expuestas (cuando caja física exista)

- _<endpoints HTTP/MQTT/NATS — pendiente diseño>_

## Modelos IA locales

- _<modelo>: propósito + última versión + cosign hash — pendiente_

## Normativas aplicables

- _<IATF / ISO / VDA / GDPR — pendiente listado por experto normativo>_

## Runbooks

- `runbooks/operacion-diaria.md` (pendiente)
- `runbooks/incidente-XX.md` (pendiente)
- `runbooks/dr-failover.md` (pendiente)

## Telemetría push (canal inverso a Hub)

- Métricas que envía: _pendiente_
- Frecuencia: _pendiente (continua | batch)_

## Mesh + Federated (ADR-036)

- [ ] Esta caja participa en federated learning Hub↔Cajas
- [ ] Esta caja consume IoC threat intel del mesh
- [ ] SLA propagación entrante: <60s
- [ ] SLA IoC: <30s

## Estado migración H3

- [x] Estructura folder definida (2026-05-30)
- [ ] Responsable asignado
- [ ] Configs poblados
- [ ] Modelos IA seleccionados
- [ ] Runbooks redactados
- [ ] Probado contra simulador Hub
- [ ] Hardware H3 asignado
- [ ] Deploy producción enjambre

## Referencias

- Constitución PaverOS §<sección caja>
- ADR-025 Enjambre Hub-Cajas air-gapped (directiva permanente)
- ADR-036 Mesh + Federated Learning + IoC propagation

---
_Generado por scaffold_enjambre_folders.py 2026-05-30 — pendiente poblado experto del dominio_
