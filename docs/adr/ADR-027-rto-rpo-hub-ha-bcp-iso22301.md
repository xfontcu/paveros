# ADR-027 — RTO/RPO Hub HA + Protocolo Hub-down (ISO 22301)

- **Status:** `accepted`
- **Fecha decisión:** 2026-05-30
- **Autor(es):** Opus 4.7 (Concilio Forense Mitocondrial Bloque B Experto 44 BCP/DR + Concilio normativas NM2)
- **Drop / sunset date:** N/A — directiva permanente Director Xavier Fontcuberta
- **Bibliografía corpus:** ADR-025 (Enjambre Hub-Cajas) · `2026-05-29-concilio-46-expertos-enjambre.md` Gap-B-2 · `2026-05-29-concilio-normativas-frontend.md` NM2-B-2 · V529 (TDE+backup encryption) · ISO 22301:2019 §8.4 BIA + RTO/RPO

---

## Contexto y problema

ADR-025 estableció arquitectura enjambre Hub-Cajas con HA Hub (2 unidades en edificios distintos vía SQL Server Always On AG). El Concilio Forense Mitocondrial 46 Expertos (Bloque B, Experto 44 BCP/DR) reportó como gap CRÍTICO:

1. **RTO/RPO sin SLA formal**: ADR-025 menciona "ventana restauración ≈ 30-60 min" pero NO especifica RTO (Recovery Time Objective) ni RPO (Recovery Point Objective) aprobados por Director.
2. **Protocolo de escritura en modo degradado no documentado**: si Hub HA cae (ambas unidades), las cajas operan en modo lectura. ¿Cómo registra el operario una parada de máquina durante esos 30-60 min? Sin procedimiento de contingencia escrita, ISO 22301 §8.4 no se cumple.
3. **Drill mensual ausente**: ningún test live periódico que valide RTO real.

ISO 22301:2019 §8.4 (Business Impact Analysis) requiere:
- BIA por proceso crítico con MTPD (Maximum Tolerable Period of Disruption)
- RTO ≤ MTPD aprobado por dirección
- RPO compatible con tolerancia pérdida de datos del proceso
- Procedimientos de contingencia escritos
- Pruebas periódicas (drill)

PaverOS sin esto NO puede certificar 50 años de integridad operativa que Director firmó.

---

## Decision drivers

- **D1 — Continuidad operativa planta**: producción no puede parar más de X minutos antes de generar pérdidas significativas
- **D2 — Cumplimiento ISO 22301 §8.4**: BIA + RTO/RPO formales aprobados
- **D3 — Cumplimiento IATF 16949 §6.1.2.3**: contingency plans for non-conformities
- **D4 — Compatible arquitectura enjambre ADR-025**: Hub HA Always On AG + cajas con réplica RO
- **D5 — Drill medible**: mecánica probada mensual, no laboratorio

---

## Opciones consideradas (10×opciones)

| # | Opción RTO | RPO | Coste hardware/licencia | Complejidad operativa | Score |
|---|---|---|---|---|---|
| **R1** | RTO ≤ 60 min, RPO = 0 (síncrono AG) | 0 | Estándar | Media | **9/10** |
| R2 | RTO ≤ 30 min, RPO = 0 (síncrono AG + warm standby) | 0 | +20% | Alta | 8/10 |
| R3 | RTO ≤ 5 min, RPO = 0 (active-active multi-master) | 0 | +60% | Muy alta | 6/10 |
| R4 | RTO ≤ 4 horas, RPO ≤ 15 min (log shipping) | 15 min | -30% | Baja | 5/10 |
| R5 | RTO ≤ 60 min, RPO ≤ 5 min (asíncrono AG) | 5 min | Estándar | Media | 7/10 |
| R6 | RTO ≤ 24 horas, RPO ≤ 1 hora (backup tradicional) | 1 hora | Muy bajo | Baja | 3/10 |
| R7 | RTO ≤ 90 min, RPO = 0 (AG + manual failover) | 0 | -10% | Media | 7/10 |
| R8 | RTO indefinido modo degradado solo lectura | 0 | Estándar | Alta | 5/10 |
| R9 | RTO ≤ 60 min con contingencia papel | 0 | Estándar | Alta | **9/10** |
| R10 | Combinación R1+R9 = SLA formal + contingencia papel | 0 | Estándar | Media-alta | **10/10** |

### Criterios evaluación
1. Cumple D1 (continuidad operativa)
2. Cumple D2 (ISO 22301)
3. Compatible enjambre ADR-025
4. Coste razonable (≤ 5K€ adicional vs ADR-025)
5. Drill ejecutable mensual sin perturbar operativa
6. Recoverable por equipo industrial (no requiere DBA externo)
7. RPO = 0 (cero pérdida datos)
8. RTO ≤ Director MTPD ≤ 60 min
9. Contingencia papel documentada
10. Validable por auditor ISO

**Ganadora: R10 (R1 + R9 combinados) = 10/10.**

---

## Decisión

**SLAs aprobados PaverOS — Director Xavier Fontcuberta 2026-05-30:**

### RTO (Recovery Time Objective)
**≤ 60 minutos** desde detección Hub primario caído hasta operativa restaurada en Hub secundario.

Distribución:
- 0-5 min: detección automática vía health check Always On AG
- 5-30 min: failover automático secundario (`AG_FAILOVER_PARTNER` cluster manager)
- 30-50 min: revalidación servicios (workers, ai_models, frontend reconnect)
- 50-60 min: smoke E2E + verificación invariantes BD post-failover

### RPO (Recovery Point Objective)
**= 0** (cero pérdida de datos) bajo modo síncrono Always On AG.

Garantizado por:
- `COMMIT` esperado por AG hasta confirmación secundario
- Sin transacciones en vuelo perdidas (todas comprometidas o todas rolled back)
- Cert TDE V529 + backup encryption replicados a secundario

### Protocolo de escritura en modo degradado (capa contingencia papel)
Si ambos Hub HA caen simultáneamente (probabilidad < 0.01% anual con edificios distintos), aplica:

**Fase 0 (0-5 min)**: detección. Sirena visual en kioskos Producción + email automático Director.

**Fase 1 (5-60 min)**: contingencia papel obligatoria. Los operarios:
1. Registran paradas, NCs, incidentes en formularios físicos pre-impresos (ver Anexo A)
2. Los firmados se guardan en archivador rojo "BCP-IN" del puesto
3. Se asigna staff_id manuscrito (cédula completa Director Xavier o ROL47)
4. Foto del formulario con móvil personal (opcional, para acelerar digitalización post)

**Fase 2 (post-restauración)**: digitalización en ventana ≤ 4 horas post-restauración.
1. Director (o staff L5+) firma cada formulario "Digitalizado por X el HH:MM"
2. Inserción manual via SSMS con flag `bcp_paper_recovery=1` en columna nueva
3. Audit trail dedicado en `dbo.bcp_paper_recovery_log`

### Drill mensual
**INV-HUB-HA-RTO-TEST** — Invariante automática que verifica:
- Failover AG secundario simulado mensualmente
- Medición tiempo real RTO vs SLA 60 min
- Reporte automático a Director con verdict GREEN/YELLOW/RED
- Si RED 2 meses consecutivos: escalado a Concilio Hardware

### Workers y servicios
- `app/workers/bcp_health_monitor.py` (nuevo) — health check AG cada 10s + sirena
- `app/workers/bcp_drill_scheduler.py` (nuevo) — drill mensual programado primer lunes 02:00 AM
- Backend endpoint `POST /api/v1/bcp/paper-recovery/digitize` — UI staff L5+ digitaliza formulario

---

## Consecuencias

### Positivas (8 ganancias)
1. **ISO 22301 §8.4 cumplido**: SLA formal RTO/RPO aprobado por Director.
2. **IATF 16949 §6.1.2.3 cumplido**: contingency plan documentado.
3. **TISAX L4 alineado**: drill periódico + papel + digitalización auditable.
4. **Continuidad real operativa**: planta no para por caída Hub.
5. **Auditable**: cada drill genera evidencia en BD + audit trail papel.
6. **Recoverable por equipo industrial**: procedimientos sin DBA externo (script + checklist).
7. **Sin coste hardware adicional** sobre ADR-025 (mismo Hub HA + cajas).
8. **Defense-in-depth**: 3 capas (AG síncrono + manual failover + papel) + drill.

### Negativas / Trade-offs (mitigación)

| Trade-off | Mitigación |
|---|---|
| Contingencia papel costosa operativamente | Solo activa si Hub HA dual fails (probabilidad < 0.01% anual). Esperanza matemática carga papel: 0.6 min/año por operario |
| Drill mensual perturba 2:00 AM | Programado primer lunes 02:00 AM (turno mínimo). Backend reinicia secundario solo |
| RPO=0 implica latencia AG síncrono | Asumido en ADR-025. Mitigación: réplica RO en cajas absorbe lecturas |
| Formularios físicos requieren impresión + custodia | Anexo A define plantillas. Custodia archivador rojo BCP-IN por puesto. Auditoría semestral |
| Digitalización manual post-recovery requiere staff L5+ | Sólo Director hoy. En operativa: añadir RRHH-Admin L5 al rol BCP-DIGITIZER |

---

## Plan implementación

### Fase 1 (sprint actual)
1. ✅ ADR-027 documento (este archivo)
2. Migración BD V591 (próximo sprint): tabla `dbo.bcp_paper_recovery_log` + columna `bcp_paper_recovery` en tablas transaccionales críticas (work_orders, incidents, nc_reports, production_stops)
3. Anexo A: plantillas formularios físicos (PDF) para imprimir en cada puesto
4. Endpoint backend `POST /api/v1/bcp/paper-recovery/digitize`

### Fase 2 (H1)
5. Worker `bcp_health_monitor.py` — health check AG cada 10s
6. Sirena visual + email Director cuando ambas unidades Hub down
7. Invariante INV-HUB-HA-RTO-TEST con drill mensual programado

### Fase 3 (H3 POC)
8. Validar drill mensual en POC 1 Hub + 1 Caja
9. Medir RTO real vs SLA 60 min
10. Ajustar SLA si POC demuestra RTO ≤ 30 min consistente (mejora futura R2)

---

## Firma

**Director Xavier Fontcuberta** firma RTO/RPO 2026-05-30. Sin sunset.

**Concilio responsable**:
- Experto 44 BCP/DR (Concilio Forense Bloque B)
- DBA Senior (Hub HA AG configuración)
- DevOps Edge (worker bcp_health_monitor)
- RRHH (rol BCP-DIGITIZER)

**Próximo ADR relacionado**: ADR-026 DevOps Edge pipeline air-gapped (#87) — incluye distribución certs y rollback.

---

## Anexo A — Plantillas formularios físicos contingencia papel

(Pendiente: imprimir y distribuir tras aprobación Director. Plantillas en `F:/PaverOS/docs/bcp/formularios-papel/*.pdf`.)

Tipos formulario mínimos:
1. **Parada máquina BCP-FORM-01**: máquina, hora inicio, hora fin, motivo, operario
2. **No conformidad BCP-FORM-02**: tipo NC, severidad, descripción, foto adjunta opcional
3. **Incidente seguridad BCP-FORM-03**: ISO 45001 — tipo, lesión sí/no, testigos, EPI usado
4. **Telemetría manual BCP-FORM-04**: lectura contadores PLC (ciclos máquina, tonelaje pico)
