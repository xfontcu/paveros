# Declaración de Honestidad — Cobertura IATF Recambios
**PaverOS / PaverBD | Fecha: 2026-06-05**
**Redactado para uso del auditor externo IATF 16949**

---

## 1. Propósito de este documento

Este documento complementa el dossier principal de auditoría IATF de Recambios
(ver `02-dossier-auditor-externo-iatf-recambios.md`). Su único objetivo es
exponer con exactitud la diferencia entre lo que está **implementado en
estructura** y lo que está **acreditado con evidencia operacional real**.
El auditor merece conocer ambas dimensiones sin ambigüedad.

Respeta la Regla de Oro 1 de la Constitución PaverOS §6.8: *Verdad Absoluta*.

---

## 2. Cobertura estructural: 18/18 ítems audit-ready

Las siguientes piezas están implementadas y verificables en el sistema:

| Pieza | Evidencia verificable |
|---|---|
| 18 ítems IATF Recambios mapeados | `04-ADR-044-recambios-iatf-cobertura-100-V681-V685.md` |
| Migraciones V681–V685 aplicadas | `SELECT version FROM dbo.migration_history WHERE version IN ('V681','V682','V683','V684','V685')` — verificar directamente en BD |
| Tablas estructurales presentes | `maintenance.spare_part_lot_traceability`, `engineering.spare_part_approvals`, `quality.ppap_submissions`, `quality.run_at_rate_cards`, `quality.eight_d_workflow` — todas existen con esquema completo |
| Endpoints REST implementados | Ficheros `spare_part_traceability.py`, `spare_part_approvals.py`, `ppap_retention.py`, `run_at_rate_cards.py` en `core/backend/app/api/routes/` |
| INV-IATF-R3/R9/R13/R14/R18 | 6/6 verde en última ejecución de invariantes |
| Worker `iatf_compliance_audit` activo | `SELECT worker_name, is_active, heartbeat_at FROM dome_core.worker_leadership_lock WHERE worker_name='iatf_compliance_audit'` — heartbeat cada <60 segundos |
| Dashboard auditor | `AuditorIATFDashboard.tsx` presente en `core/frontend/src/pages/` |

---

## 3. Cobertura operacional: situación honesta

**PaverBD se encuentra en fase de desarrollo activo.** A fecha 2026-06-05, el
sistema tiene un único usuario real (Director Xavier Fontcuberta) y cero
operarios de planta registrados en producción.

Esto tiene consecuencias directas en la evidencia de trazabilidad:

### 3.1 Tablas IATF clave con cero registros reales

| Tabla | Filas reales | Significado |
|---|---|---|
| `maintenance.spare_part_lot_traceability` | 0 | Ningún lote cradle-to-grave procesado aún |
| `engineering.spare_part_approvals` | 0 | Ninguna aprobación de ingeniería ejecutada |
| `quality.run_at_rate_cards` | 0 | Ninguna run-at-rate registrada |
| `quality.ppap_retention_overrides` | 0 | Sin overrides PPAP |
| `quality.eight_d_workflow` | 2 (seeds/test) | No son casos reales de producción |
| `quality.problem_reports_8d` | 16 (seeds/test) | No son casos reales de producción |

Las tablas `quality.ppap_elements` (216 filas) y `quality.ppap_submissions`
(12 filas) contienen datos de referencia y seeds, no flujos reales.

### 3.2 Resultado de las invariantes INV-IATF

Los checks INV-IATF-R3, R9, R13, R14 y R18 arrojan resultado verde porque
validan estructura (existencia de tablas, índices, retención configurada,
triggers activos) y no presencia de registros de negocio reales. En un sistema
con tablas vacías, las invariantes estructurales son trivialmente PASS.

Este hecho no anula la validez de las invariantes: su propósito es garantizar
que la arquitectura esté lista para recibir el primer caso real. Lo está.

### 3.3 UI específica de Calidad y Comercial para Recambios

El dashboard `AuditorIATFDashboard.tsx` existe. Los componentes genéricos de
calidad (`QualityDashboard.tsx`, `IncomingQuality.tsx`, `SparePartsDashboard.tsx`)
están implementados. La UI departamental específica de Calidad y Comercial
orientada al flujo cradle-to-grave de recambios IATF está **pendiente de
implementación** en las oleadas en curso.

---

## 4. Compromiso al auditor

Cuando entre el primer caso real de recambio cradle-to-grave — desde la
aprobación de ingeniería hasta la trazabilidad de lote y el cierre 8D — las
invariantes pasarán de "verde por tablas vacías" a "verde con evidencia real
probada".

El Director está dispuesto a invitar al auditor a presenciar ese primer caso
en tiempo real, con acceso directo a las consultas de BD que demuestren el
flujo completo.

---

## 5. Mapa de gaps remanentes

| Gap | Área | Estado esperado |
|---|---|---|
| Caso cradle-to-grave real en recambios | Operacional | Oleadas 1–4 en curso |
| UI Calidad dept específica Recambios IATF | Frontend | Oleadas 1–4 en curso |
| UI Comercial dept específica Recambios IATF | Frontend | Oleadas 1–4 en curso |
| Primer operario real registrado en sistema | RRHH / planta | Oleadas 1–4 en curso |
| Integración biométrica planta para trazabilidad | Infraestructura | Oleadas 1–4 en curso |

No se asignan fechas concretas a los gaps anteriores porque dependen de la
planificación de despliegue por fases que el Director está gestionando. La
denominación "Oleadas 1–4" corresponde al plan de implementación progresiva
documentado en el dossier principal.

---

## 6. Firma

Este documento ha sido preparado por el sistema PaverOS con supervisión del
Director.

**Director Xavier Fontcuberta**
Firma manuscrita: ___________________________

Fecha: 2026-06-05

---

*Referencia constitucional: Constitución PaverOS §6.8 Regla de Oro 1 (Verdad Absoluta) | Exp.8 IATF (evidencia de la verdad) | Exp.46 (legado legible al sucesor)*
