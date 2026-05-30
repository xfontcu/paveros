# Propuesta estructura `F:/PaverOS/enjambre/` — Simulación Cajas+Cúpula+Hub

**Estado**: BORRADOR Director propuso 2026-05-30 (tarea #130 cola)
**Alineación**: ADR-025 enjambre Hub-Cajas air-gapped (directiva permanente) + Constitución 41 Cajas + 16 mecanismos Cúpula + ADR-036 Mesh bidireccional (2026-05-30 directiva permanente)
**Pre-flight necesario**: Concilio Forense decisión (Concilio 46 expertos cajas-numeración + cuáles compartidas vs por-empresa)

> ⚠️ **DIRECTIVA MESH (Director 2026-05-30)**: todas las cajas conectadas modo enjambre mesh.
> Actualización en caja principal → propagación automática al resto.
> Aprendizaje IA bidireccional Hub↔Cajas + Cajas↔Cajas.
> Mismo principio para ciberseguridad (IoC propagation + quarantine auto).
> Cada caja en esta estructura debe diseñarse para mesh (no estrella).
> Ver [[enjambre-mesh-aprendizaje-bidireccional-seguridad]]

---

## Motivación

Director 2026-05-30: *"construir juego de carpetas dentro de PaverOs que simulen las cajas nexus / Cúpula cuántica de cada departamento de cada empresa, para ir poniendo dentro de estas todo lo necesario para que funcionen en la vida real"*.

Beneficios:
1. **Preanuncia despliegue H3 enjambre físico**: cada carpeta → futura caja física (mapeo 1:1 carpeta → host físico)
2. **Contratos I/O explícitos** por caja (qué entradas/salidas, qué APIs expone)
3. **Poblado gradual**: Director añade modelos IA, runbooks, configs durante H2 (sin hardware aún)
4. **PGO** (Principio Generosidad Operativa): siguiente compañero sabe dónde está todo
5. **Onboarding**: nuevo desarrollador/Sonnet ve estructura física → entiende arquitectura
6. **Concilio paralelo** posible: cada experto puede revisar "su" caja sin contaminar otras
7. **Datos clasificados**: separación physical de información sensible por empresa (Pàver vs Relem vs Fontime)

---

## Arquitectura carpetas propuesta

```
F:/PaverOS/enjambre/
├── README.md                          Manual del enjambre + mapa cajas
├── ARCHITECTURE.md                    ADR-025 resumen + roadmap H1→H3
│
├── hub/                               Hub central (single instance HA activa-pasiva)
│   ├── README.md
│   ├── cupula-cuantica/               16 mecanismos constitucionales
│   │   ├── mecanismo-01-gobernanza/
│   │   ├── mecanismo-02-rls-policy/
│   │   ├── mecanismo-03-audit-chain/
│   │   ├── ...
│   │   └── mecanismo-16-...
│   ├── modelos-ia/                    Modelos compartidos enjambre
│   │   ├── paverbd-experts-7b/        Manifest + cosign hash + entrenamiento metadata
│   │   ├── unified-72b/               Modelo top-tier solo Hub
│   │   └── vision/                    Modelo visión compartido
│   ├── sync-service/                  Hub Sync Service (ADR-030)
│   │   ├── config/
│   │   ├── runbook-ha-failover.md
│   │   └── canales-malla-cifrada/     3 canales (modelos+datos+telemetría)
│   ├── backups/                       Backups encriptados AES-256 (ADR-031)
│   └── observabilidad/                Grafana+Prometheus+Loki (ADR-032)
│
├── grupo/                             Compartido por las 3 empresas
│   ├── README.md
│   ├── caja-15-ingenieria/            Compartida (memoria: project_paverbd_estructura_organizativa)
│   │   ├── README.md                  Contratos I/O + responsabilidades
│   │   ├── config/
│   │   ├── modelos-ia/                Modelos específicos ingeniería
│   │   ├── datos-locales/
│   │   ├── telemetria-push/
│   │   ├── runbooks/
│   │   ├── experts/                   Consultores normativos
│   │   │   ├── iatf-16949.md
│   │   │   ├── vda-2-ppap.md
│   │   │   ├── iso-17025.md
│   │   │   └── ...
│   │   └── plano-tecnico-master/      MDCT manual oficial v6.3+
│   └── cupula-grupo/                  Gobernanza grupo (DPO, legal, fiscal compartido)
│
├── paver/                             Empresa Páver (Pàver Plàstics SA)
│   ├── README.md
│   ├── cupula/                        Mecanismos Cúpula Pàver-específicos
│   ├── caja-01-direccion/
│   ├── caja-02-rrhh/
│   ├── caja-03-finanzas/
│   ├── caja-04-comercial/
│   ├── caja-05-compras/
│   ├── caja-06-logistica/
│   ├── caja-07-mantenimiento-gmao/
│   ├── caja-08-gmao/                  (Caja08_GMAO_Biblia.md como master)
│   ├── caja-09-calidad/
│   ├── caja-10-produccion/
│   ├── caja-11-iso-14001/
│   ├── caja-12-iso-45001/
│   ├── caja-13-tisax/
│   ├── caja-14-gdpr-dpo/
│   ├── caja-16-recambios/             Núcleo Fase 1 PaverOS
│   ├── caja-17-stock-almacen/
│   ├── caja-18-logistica-output/
│   ├── caja-19-gmao-utillaje/
│   ├── ...
│   └── caja-41-...
│
├── relem/                             Empresa Relem SA
│   ├── README.md
│   ├── cupula/
│   ├── caja-01-direccion/
│   ├── caja-02-rrhh/
│   ├── ...                            (estructura idéntica a paver/)
│   └── caja-41-...
│
└── fontime/                           Empresa Fontime SA
    ├── README.md
    ├── cupula/
    ├── caja-01-direccion/
    ├── ...                            (estructura idéntica a paver/)
    └── caja-41-...
```

---

## Plantilla `README.md` por caja (contract template)

Cada caja debe tener un README.md con esta plantilla:

```markdown
# Caja NN — <Nombre Departamento>

**Empresa**: <Pàver | Relem | Fontime | Grupo>
**Caja constitucional**: NN
**Responsable**: <staff_id Director del departamento>
**Estado**: <empty | poblando | operativa | migrada-H3>

## Misión

<1 frase qué hace esta caja>

## Contratos I/O

### Entradas (INPUTS desde otras cajas o Hub)
- de Hub: <qué recibe del Hub Sync Service>
- de caja-XX-otro: <flujo cross-caja>

### Salidas (OUTPUTS a otras cajas o Hub)
- a Hub: <telemetría push, datos consolidados>
- a caja-XX-otro: <flujo cross-caja>

## APIs expuestas (cuando caja física exista)

- GET /api/v1/...
- POST /api/v1/...

## Modelos IA locales

- <modelo>: propósito + última versión + cosign hash

## Normativas aplicables

- IATF 16949 §X.X
- ISO XXXX §Y.Y
- VDA <quaderno>

## Runbooks

- `runbooks/operacion-diaria.md`
- `runbooks/incidente-XX.md`
- `runbooks/dr-failover.md`

## Telemetría push (canal inverso a Hub)

- Métricas que envía: <lista>
- Frecuencia: <continua | batch X min>

## Estado migración H3

- [ ] Estructura folder definida
- [ ] Configs poblados
- [ ] Modelos IA seleccionados
- [ ] Runbooks redactados
- [ ] Probado contra simulador Hub
- [ ] Hardware H3 asignado (caja física)
- [ ] Deploy producción enjambre
```

---

## Decisiones pendientes Concilio Forense

| # | Decisión | Opciones |
|---|---|---|
| 1 | Numeración cajas | (a) 1-41 secuencial (b) por dominio funcional (c) por orden cronológico Constitución |
| 2 | Cajas compartidas vs por-empresa | Lista compartidas: [Ingeniería 15] + ¿qué más? (Finanzas/Calidad/Compras subset?) |
| 3 | Cúpula granularidad | Una sola `cupula/` por empresa o sub-carpetas por mecanismo (1-16) |
| 4 | Datos sensibles encriptados | ¿Cada caja debe tener .keystore o usar Hub TDE central? |
| 5 | Versionado en git | ¿Todas las cajas commiteadas a repo o solo estructura + datos en blob storage? |
| 6 | Plantilla README contract | ¿Plantilla rígida (esta propuesta) o flexible por dominio? |
| 7 | Caja Recambios (16) | ¿Compartida (catálogo grupo) o por-empresa (stocks locales)? |
| 8 | Caja IA Local | ¿Carpeta `modelos-ia/` en cada caja o central en `hub/modelos-ia/` con simlinks? |

---

## Roadmap implementación

### H2 (próximas 2 semanas)
- Decisiones Concilio 8 pendientes
- Script generador: `python scripts/enjambre/scaffold_caja.py --empresa paver --caja 16 --nombre recambios`
- Poblado prioritario: caja-15-ingenieria (compartida) + caja-16-recambios (3 empresas)
- README contracts firmados por experto de cada dominio

### H3 (cuando hardware llegue)
- Cada caja folder → host físico real (mapping 1:1)
- Sync via canales malla cifrada (3 canales ADR-025)
- DR drill: parar caja física, verificar Hub redirige a réplica
- Carbon footprint reportado por caja (ISO 14067 ADR-032)

---

## Costes operativos estimados

- **Generación inicial estructura**: 1 día Sonnet scaffolder + 2 días Director valida
- **Poblado readmes contracts**: 1-2 semanas (experto por dominio firma)
- **Sin coste hardware adicional**: estructura vive en F:/PaverOS/ existente
- **Beneficio principal**: documentación viva auto-organizada por arquitectura objetivo

---

## Riesgos identificados

| Riesgo | Mitigación |
|---|---|
| Duplicación info entre BD y carpetas | Carpetas son "vista física" — BD sigue siendo SoT. README enlaza a tablas BD |
| Drift entre arquitectura objetivo y carpetas | Invariante automático: comparar estructura folder vs Constitution.md (script CI) |
| 123 README.md huérfanos | Plantilla rígida + script lint enforced en pre-commit |
| Confusión Pàver vs Páver vs Paver | Convención: minúsculas sin tilde en folder names (`paver/`) |

---

## Aprobación Director pendiente

- [ ] Plantilla README contract aprobada
- [ ] Numeración cajas decidida
- [ ] Lista cajas compartidas vs por-empresa cerrada
- [ ] Generar script scaffolder
- [ ] Empezar poblado caja-15 + caja-16 (Recambios pilot)

**Firma propuesta requerida**: Director Xavier Fontcuberta + Concilio 46 expertos.

---

## Referencias

- [[paveros-arquitectura-enjambre-objetivo]]
- ADR-025 Enjambre Hub-Cajas air-gapped (directiva permanente)
- ADR-030 Hub Sync Service interno HA
- ADR-029 Matriz Réplica Cross-Caja
- Constitution.md §41-Cajas + §Cúpula-16-mecanismos
- F:/PaverOS/docs/Caja08_GMAO_Biblia.md (referencia caja existente, formato Biblia)
