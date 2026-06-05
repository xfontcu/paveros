# Runbook — DR failover a caja-16 Relem (catastrófico Pàver)

**Severidad**: P0 — disaster recovery
**ADR-029**: Matriz Réplica Cross-Caja
**ADR-027**: RTO 60min · RPO 0 (sync) / 5min (async)
**Última revisión**: 2026-05-30 por Experto 11 ISO 22301 + 32 DevOps

## Trigger

Escenarios que activan failover:
- Pàver site físico inaccesible (incendio, inundación, ciberataque)
- Hardware caja-16 Pàver irrecuperable (disk fail + backup corrupto)
- Director declara DR oficialmente (decisión humana, no automática)

## Pre-requisitos

Caja-16 Relem debe estar provisionada como "gemela" de caja-16 Pàver:
- Estructura folder idéntica
- Modelos IA TIER 0+1 idénticos versión
- BD réplica async desde Hub (RPO 5min)
- Capacidad cómputo equivalente

## Acción failover (máximo 60min RTO)

1. **Director declara DR oficial** (audit_ledger event signed)
   ```
   POST /hub/dr/declare
   {
     "affected_caja": "paver/caja-16-recambios",
     "failover_to": "relem/caja-16-recambios",
     "reason": "<descripción>",
     "director_signature": "..."
   }
   ```

2. **Hub redirige tráfico** mesh peers Pàver → caja-16 Relem
   - Update `peers_authorized.json` mesh
   - DNS update interno

3. **Caja-16 Relem activada modo "serving for Pàver too"**:
   - Carga RLS context dual: Pàver + Relem
   - Modelos IA disponibles ambos (homogéneos TIER 0+1)
   - Lag sync diferido pero ≤5min RPO

4. **Operarios Pàver redirigidos a UI Relem instance**:
   - Login Pàver credentials sigue funcionando (Hub auth)
   - Branding UI muestra "OPERANDO DESDE RELEM (DR)"

5. **Audit_ledger** registra cada operación con `dr_active=true + original_caja=paver`

## Operación durante DR

- Producción Pàver continúa via caja-16 Relem
- Telemetría push label `dr_mode=true`
- Federated learning suspendido (esperar recovery)
- Workers Python en caja-16 Relem cargan workload doble
- Performance esperado degraded 20-40% (caja sirve doble carga)

## Recovery a Pàver

Cuando hardware Pàver listo + verificado:

1. **Re-provisioning caja-16 Pàver** desde Hub:
   - Restore BD desde último backup encrypted
   - Verify cosign modelos IA
   - Smoke E2E + invariantes test
   - Director firma OK

2. **Migración inversa**:
   - Sync delta operaciones DR → caja-16 Pàver
   - Verificar consistencia ambas BD
   - Cutover atómico (5min ventana planificada)
   - Audit_ledger: `DR_ENDED + recovery_to=paver/caja-16`

3. **Caja-16 Relem vuelve a single-tenant** (solo Relem)

4. **Post-DR review** obligatoria:
   - RTO/RPO real medidos vs target
   - Lecciones aprendidas
   - Update ADR-027 si threshold incumplido
   - Drill DR re-scheduled para verificar fix

## Backup escenario: ambas cajas-16 (Pàver+Relem) caídas

Activar caja-16 Fontime (3ª réplica). Performance degraded 60-80%
(caja sirve triple workload). Solo escenario extremo.

## Compliance

- ISO 22301 §8.4.5 BCP testing + DR drill mensual
- IATF 16949 §6.1.2.3 análisis riesgos
- TISAX L4 BCP demostrable

## Última verificación DR drill

| Fecha | RTO real | RPO real | Verdict |
|---|---|---|---|
| _<pending DR drill schedule>_ | — | — | — |
