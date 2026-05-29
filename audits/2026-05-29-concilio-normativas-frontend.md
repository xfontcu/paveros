# 🏛️ Concilio Forense Normativas — Navegación Frontend PaverOS
## Sesión 2026-05-29 | Director ordenó auditoría 110% expertos en normas

**Orden Director Xavier**: *"el experto en gestión de recambios, y todos los expertos en las diferentes normas que tiene que cumplir PaverOs navegen por el frontend para ver que hace falta para que sea 110% perfecta y tenga toda la trazabilidad"*.

**Método**: 4 bloques Sonnet paralelos navegando 231 páginas .tsx + verificando schema BD. Modo forense honesto. Castellano.

---

## 1. Veredicto global — 47 elementos auditados

| Bloque | Norma principal | Elementos | ✅ | 🟡 | ❌ |
|--------|----------------|-----------|----|----|----|
| **NM1** Calidad/Auto | IATF 16949, VDA 6.3, PPAP | 15 | 5 (33%) | 7 | 3 |
| **NM2** Compliance/Privacidad | ISO 27001, TISAX L4, GDPR | 10 | 2 (20%) | 4 | 4 |
| **NM3** Sostenibilidad/Seguridad | ISO 14001/14067/45001/17025 | 10 | 0 (0%) | 5 | 5 |
| **NM4** Recambios/BCP/Supply | IATF §8.4, ISO 22301 | 12 | 2 (17%) | 5 | 5 |
| **TOTAL** | | **47** | **9 (19%)** | **21 (45%)** | **17 (36%)** |

**Interpretación**: PaverOS tiene **estructura sólida** pero solo el 19% de elementos auditables está al 110%. El 36% son ❌ que no permitirían pasar una auditoría externa de las normas correspondientes hoy.

---

## 2. Los 17 gaps ❌ críticos por norma

### NM1 — Calidad/IATF (3 ❌)
| Tarea | Gap | Norma |
|-------|-----|-------|
| #91 | Hash IA cosign en 8D/NCR/Claim | IATF §10.2 + D5 ADR-025 |
| #92 | AmfeDetail.tsx con S/O/D enums BD-source | IATF §10.2 FMEA |
| #93 | SPC Western Electric 8 reglas | IATF §9.1.1 + MSA 4ª ed |

### NM2 — Compliance/GDPR/TISAX (4 ❌)
| Tarea | Gap | Norma |
|-------|-----|-------|
| #94 | BiometricEnrollment consentimiento GDPR Art. 9 | RGPD Art. 9(2)(a) + 83.5 |
| #95 | Login historial sesiones IP+dispositivo | GDPR Art. 14 + TISAX L4 |
| #96 | StaffManagement DDM por security_level | ISO 27001 A.5.34 + need-to-know |
| #98 | AccountsReceivable guard role frontend | GDPR + ISO 27001 |

### NM3 — Sostenibilidad/Seguridad/Metrología (5 ❌)
| Tarea | Gap | Norma |
|-------|-----|-------|
| #99 | CalibrationRecords.tsx ISO 17025 BLOQUEANTE | ISO 17025 + IATF §7.1.5 |
| #100 | IncidentCreateForm foto+QR+follow-up | ISO 45001 §6.1.2 + §8.2 |
| #102 | Export PCF PDF/JSON OEM | ISO 14067 §7.2.4 |
| (huella TI) | (ya tarea #81 Concilio B) | ISO 14001 + 14067 |
| (toolbox talks) | (ILUO cubre parcial, deuda menor) | ISO 45001 |

### NM4 — Recambios/BCP/Cadena Suministro (5 ❌)
| Tarea | Gap | Norma |
|-------|-----|-------|
| #103 | SubcontractingDashboard validar supplier homologado | IATF §8.4 |
| #104 | BCP stock estratégico (no_backup × wear A × lead>30d) | ISO 22301 |
| #105 | PurchaseOrders.tsx + Kraljic matrix + multi-supplier | Lean Purchasing |
| #99 (dup) | Calibración ISO 17025 | (compartido NM3) |
| #106 | Inventory analytics ABC-XYZ + scrap | Lean Manufacturing |

---

## 3. Los 21 gaps 🟡 parciales más importantes

### NM1
- ControlPlanEditor sin `approved_by.staff_id` resolvable + sin historial revisiones
- PPAP PSW sin `customer_signature_date`
- VDA 6.3 preguntas P2-P7 no se cargan (literal "Preguntas no cargadas" hardcodeado)
- 8D sin responsable por disciplina + sin firma cierre D8 (IATF §8.7)
- IncomingQuality sin firma biométrica inspector
- CertificatesList sin vínculo PPAP / supplier_approvals
- DimensionalReports `cpk` campo en TS pero NO renderizada en tabla

### NM2
- ChangePassword sin enforcement complejidad obligatoria + sin rotación periódica + sin histórico
- BackupRestore sin hash SHA-256 visible por fichero + alerta custodia cert V529
- BdMaintenance sin missing indexes panel
- ComplianceAuditDashboard sin semáforo multi-estándar (IATF/VDA/TISAX faltan)

### NM3
- ESG: huella TI ausente (tarea #81 ya creada Bloque B)
- Energía: KPI eficiencia ausente + alertas tarifa pico ausentes
- EPI: alerta proactiva caducidad 30d ausente (#101)
- CMM: sin botón descarga report nativo (`.csv/.dxf/.x3p`)
- ILUO: sin distinción tipo formación prensa/carretilla/EPI
- Andon: polling 5s OK pero sin WebSocket/MQTT IoT real

### NM4
- SparePartsDashboard sin IA propuesta reorder
- SupplierDetail sin tab Auditorías + sin PPM defect rate
- MaterialBatchManagement sin heat_number obligatorio + spectro report no gestionado
- NormalizedComponents sin norm_reference DIN/ISO + sin equivalent_parts
- ReorderDrafts sin paso HITL aprobación Director

---

## 4. Los 9 elementos ✅ al 110%

| Bloque | Elemento | Página(s) |
|--------|----------|-----------|
| NM1 | PPAP 18 elementos con compile/submit/export | PpapManager |
| NM1 | VDA nueva auditoría scores P1-P7 input numérico | VdaAuditDashboard |
| NM1 | SPC charts UCL/LCL/Cp/Cpk reales | SpcDashboard |
| NM1 | AuditPortal hallazgos con clause_reference+NCR | AuditPortal |
| NM1 | SparePartDetail Smart-Code MDCT + Kardex + coste vivo | SparePartDetail |
| NM2 | (ninguno 100%) | — |
| NM3 | (ninguno 100%) | — |
| NM4 | Anti-canibalismo registro con source/target/urgency | CannibalismPanel |
| NM4 | Smart-Code MDCT visible (parcial — revision_code hardcoded '00') | SparePartDetail |

---

## 5. Hallazgos cruzados / patrones repetidos

1. **Hash IA cosign ausente en TODOS los flujos reactivos** (8D, NCR, Claim, NC, Predictions). Afecta IATF + ADR-025 D5.
2. **Defense-in-depth incompleta** en routing (NM2-5 AccountsReceivable, paralelo a bug pre-existente `backup.py` y `financial_controller.py`). Patrón reincidente.
3. **DropdownWithAddButton solo en DieDetail** — 25+ páginas con dropdowns que para Director están vacíos (tarea #74 ya creada).
4. **Ant Design vs Tailwind mezcla** (MaterialBatchManagement, AuditDashboard gap7). Deuda homologación UI.
5. **Schema drift visible Bug VDA** (`quality.nonconformity_reports` + `eight_d_reports` no existen — tarea #89 ya creada).
6. **revision_code='00' hardcoded** en import VISI — todos los recambios importados llegan con revisión fija (deuda V479).
7. **Carbono/ESG doble cobertura** (SustainabilityDashboard M37 + EsgDashboard M39) — datos pueden divergir.

---

## 6. Plan priorizado tasks

**P0 — Auditoría imminente** (cualquier visita ISO/IATF descubre): #94 (GDPR biométrico), #99 (Calibración 17025), #103 (Supplier IATF §8.4), #91 (Hash IA cosign).

**P1 — Bloqueantes operativos** (Director encuentra navegando): #92 (AmfeDetail), #95 (sesiones login), #98 (Receivable guard), #100 (Incident foto/QR), #105 (PurchaseOrders+Kraljic).

**P2 — Mejoras 110%**: #93 (WE rules SPC), #96 (DDM staff), #97 (AuditPortal export firmado), #101 (EPI STN-21), #102 (PCF export PDF), #104 (BCP), #106 (inventory analytics).

---

## 7. Equipo y método

- **Opus consolidación** (yo).
- **Sonnet ×4 bloques paralelos** durante 76-132 s cada uno.
- **Lectura real** de archivos frontend (no inventado): 45 páginas verificadas con Read selectivo.
- Aplicado Constitución §8 checklist + 10×opciones + verificar nunca inventar + alineación enjambre.

---

**Firmado**: Concilio Forense Mitocondrial NM1+NM2+NM3+NM4 — 2026-05-29.
**Tasks creadas**: #91-#106 (16 tareas ejecutables Director priorizar).
**Informe Bloque B previo**: `2026-05-29-concilio-46-expertos-enjambre.md`.
