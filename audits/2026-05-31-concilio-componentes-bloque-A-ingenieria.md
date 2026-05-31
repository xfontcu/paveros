# Concilio PaverOS — Bloque A Ingeniería de Componentes de Troquel
**Fecha:** 2026-05-31 | **BD:** PaverBD | **Tabla objetivo:** `engineering.die_components`
**Clasificación:** CONFIDENCIAL — uso interno Director Xavier Fontcuberta

---

## 1. Panel de Expertos

| # | Perfil | Especialidad | Norma primaria |
|---|--------|-------------|----------------|
| E1 | **Ing. Diseño Troqueles Senior** — 25 años Pàver/Relem | Geometría funcional, tolerancias, superficie, datum, características críticas KPC/KCC | MDCT v6.4, DIN ISO 2768 |
| E2 | **Auditor IATF 16949 Líder** — certificado AIAG | Design records, DFMEA link, safe launch criteria, características clasificadas | IATF 16949 §8.3 completo |
| E3 | **Auditor VDA 6.3 Líder** — VDA QMC certificado | PPAP Level 1-5, ISIR firmado, informes dimensionales, MSA gauge R&R | VDA 6.3 §7.3, AIAG PPAP 4ª ed. |
| E4 | **Experto PFMEA / Six Sigma Black Belt** | Failure modes catálogo, RPN, SOD ratings, severity effects, controles actuales | AIAG-VDA PFMEA 1ª ed. 2019, ISO 31000 |

---

## 2. Análisis de Gaps por Experto

### E1 — Ingeniero de Diseño de Troqueles

La BD tiene geometría VISI importada (bounding box, volumen, perimetros de corte/exterior) y campos de longevidad (nominal_length, minimum_safe_length, max_regrind_cycles, grinding_allowance). Sin embargo, **faltan completamente los datos que gobiernan la fabricación y el control funcional del componente**:

**2.1 Tolerancias dimensionales de la característica funcional**
No existe ninguna tabla ni columna que registre el campo de tolerancia de la cota funcional del componente (ej.: diámetro punzón ⌀12,000 +0,000/−0,010 mm). El MDCT v6.4 §4.3.9 especifica que cada punzón y postizo debe llevar su tolerancia de fabricación documentada. Hoy la BD solo almacena la geometría nominal del body VISI, pero no el par (nominal + tolerancia). Es imposible verificar si un componente fabricado es conforme sin este dato.

**2.2 Acabado superficial Ra/Rz**
No existe campo para la rugosidad superficial especificada. Superficies de corte de postizos y punzones requieren Ra ≤ 0,4 μm (MDCT §4.3.7); superficies de guiado Ra ≤ 0,8 μm. Sin este dato, el control de recepción de mecanizados subcontratados no tiene referencia validable en BD.

**2.3 Clasificación característica funcional (crítica / significante / estándar)**
No hay campo que marque si el componente alberga una característica funcional crítica (KPC — Key Product Characteristic) o significante (KCC — Key Control Characteristic). Esta clasificación es obligatoria en IATF §8.3.3.3 para determinar qué requiere control estadístico, aprobación especial y safe launch.

**2.4 Datum de referencia metrológico**
No existe campo para identificar cuál es el datum primario/secundario/terciario del componente (plano o eje de referencia para medición). Sin datum documentado, el informe dimensional ISIR (VDA §7.3) no es reproducible entre distintos medidores.

**2.5 Intercambiabilidad funcional entre troqueles**
Existe `component_instances` con barcode/serial, pero no hay campo de `interchangeability_group_id` que agrupe punzones/postizos del mismo perfil geométrico fabricados para distintos troqueles. Esto impide el canibalismo controlado (emergencia producción) y la gestión de recambios intercambiables documentada.

---

### E2 — Auditor IATF 16949

**2.6 Enlace a Design FMEA (DFMEA) a nivel de componente**
La BD tiene `quality.ppap_submissions` enlazada al troquel (`die_id`), pero no existe FK entre `die_components` y ningún registro DFMEA. IATF §8.3.3.1 exige que cada componente de diseño esté referenciado en el DFMEA del producto. Sin este link, un auditor IATF no puede trazar "component X → DFMEA row → mode of failure identified + controls defined".

**2.7 Enlace a Plan de Control (Control Plan) a nivel de componente**
No existe FK `control_plan_id` en `die_components`. IATF §8.3.5.2 requiere que las salidas del diseño incluyan características especiales que se trasladen al plan de control. Sin el vínculo directo componente → plan de control, la cadena de trazabilidad queda rota para auditoría.

**2.8 Safe Launch criteria y estado de aprobación para producción**
No existe campo `safe_launch_status` (pendiente / aprobado / conditional) ni `safe_launch_approved_by` / `safe_launch_approved_at`. IATF §8.3.4.4 (Production Trial Run) y los requisitos de cliente (CSR) típicamente exigen que los componentes críticos pasen un criterio de arranque seguro antes de producción en serie. Sin este estado en BD, el ERP no puede bloquear el uso de componentes no aprobados.

**2.9 Design Record — estado de aprobación del plano técnico**
V607 almacena el adjunto PDF/DWG pero no registra si ha sido **aprobado formalmente** (firma ingeniería + firma calidad) ni en qué revisión fue aprobado. IATF §8.3.5.2 exige que el design record esté aprobado, no solo existente. Falta: `drawing_approval_status` (borrador/revisión/aprobado), `drawing_approved_by`, `drawing_approved_at`.

**2.10 Customer-specific requirements (CSR) aplicables al componente**
No existe campo que vincule el componente con los requisitos específicos del cliente final (ej.: cliente exige Cpk ≥ 1,67 en cota crítica, o requiere PPAP Level 3). IATF §8.2.3.1.2 obliga a que los CSR estén identificados y trazables. Sin este vínculo en BD, el sistema no puede alertar automáticamente cuando un componente tiene exigencias especiales de un cliente determinado.

---

### E3 — Auditor VDA 6.3

**2.11 PPAP Submission Level aplicable al componente**
`quality.ppap_submissions` existe a nivel de troquel, pero no hay campo en `die_components` que indique el nivel PPAP requerido (1-5 según AIAG / VDA) ni el estado de aprobación PPAP del componente específico. VDA §7.3.7 exige que cada nuevo componente o cambio de diseño tenga definido su nivel de aprobación. Hoy no es posible saber si el componente 1105 (postizo corte) tiene PPAP Level 3 aprobado o está pendiente.

**2.12 ISIR — Initial Sample Inspection Report vinculado**
No existe tabla ni FK para el Informe de Inspección de Muestra Inicial (ISIR / First Article Inspection) a nivel de `die_components`. VDA §7.3.4 / AIAG PPAP §2.2.10 requiere informe dimensional completo de la primera muestra del componente antes de producción. La BD solo tiene el plano (adjunto V607), pero no el informe de medición real con valores y desviaciones.

**2.13 Indices de capacidad (Cp/Cpk) vinculados al componente**
El motor `calc.fn_cpk_engine` (V432) calcula Cpk a nivel de `quality.capability_studies`, pero no existe FK entre `die_components` y `capability_studies`. Para las características críticas (KPC), VDA §7.4 exige Cpk ≥ 1,67 y el valor debe ser trazable al componente concreto. Hoy un auditor VDA no puede responder: "¿cuál es el Cpk de la cota del punzón 3205?".

**2.14 MSA — Measurement System Analysis**
No existe ninguna tabla que registre los estudios MSA (Gauge R&R, Linearity, Bias) vinculados al sistema de medida utilizado para controlar las características críticas de los componentes. VDA §7.3.6 / AIAG MSA 4ª ed. exige que los sistemas de medida usados en características especiales estén calificados. Sin MSA registrado, la aptitud del proceso de medición es inauditable.

**2.15 Historial de cambios de ingeniería (Engineering Change Record)**
Existe audit_ledger y system_versioning en `die_components_History`, pero no hay tabla específica de `engineering_change_records` que registre: motivo del cambio, nivel de aprobación requerido, notificación a cliente si procede y validación completada. VDA 6.3 P4.5 exige gestión formal de cambios con evidencia. El audit_ledger captura el "qué cambió" pero no el "por qué fue aprobado".

---

### E4 — Experto PFMEA / Six Sigma Black Belt

**2.16 Catálogo de modos de fallo (Failure Mode Catalog) por tipo de componente**
No existe tabla `engineering.component_failure_modes` que catalogue los modos de fallo conocidos por tipo MDCT (rotura punzón, desgaste prematuro postizo, fractura por fatiga placa, pegado en aluminio...). AIAG-VDA PFMEA 1ª ed. §4.4 exige identificar los modos de fallo para cada elemento de la estructura de producto. Sin catálogo en BD, la IA no puede pre-rellenar sugerencias de PFMEA y cada troquel nuevo repite el trabajo desde cero.

**2.17 RPN / AP Rating actual del componente**
No existe ninguna columna en `die_components` que capture el Action Priority (AP) o Risk Priority Number (RPN legacy) resultante del PFMEA vigente para ese componente. AIAG-VDA PFMEA §5.7 establece que el AP (H/M/L) debe ser trazable. Sin este campo, el ERP no puede priorizar la agenda de mantenimiento preventivo basándose en el riesgo de fallo documentado.

**2.18 Severidad del efecto de fallo en el producto estampado (S)**
No existe campo que registre la severidad (1-10 escala AIAG-VDA) del peor efecto sobre el producto final si el componente falla. Esto es crítico para punzones y postizos: su fallo puede generar piezas no conformes que llegan al cliente (S=8-10). Sin S registrado, el sistema no puede aplicar reglas automáticas de bloqueo por severidad alta.

**2.19 Controles actuales de prevención y detección (P/D)**
No existe relación entre `die_components` y los controles de detección definidos (inspección 100%, control estadístico, poka-yoke de cambio). AIAG-VDA PFMEA §5.5 exige que para cada modo de fallo se identifiquen los controles actuales de prevención (PC) y detección (DC). Sin este link, el plan de control no puede generarse automáticamente desde el PFMEA.

**2.20 Vida estimada hasta fallo (MTTF) por modo de fallo**
`calc.fn_mtbf_mttr_engine` (V433) calcula MTBF a nivel de equipo/máquina, pero no existe campo en `die_components` para el MTTF específico de cada componente por tipo de fallo (ej.: rotura punzón típica a 250.000 golpes bajo X condición). Sin este dato, el mantenimiento preventivo es reactivo, no predictivo, lo cual contradice IATF §10.2.1 y los requisitos de zero-defect de cliente.

---

## 3. Lista Priorizada de Datos Faltantes

| # | Campo propuesto | Tabla / Tipo BD | Justificación normativa | Compliance | Priority | Quién lo necesita | Frecuencia uso |
|---|----------------|-----------------|------------------------|-----------|----------|-------------------|---------------|
| 1 | `nominal_tolerance_plus_mm` / `nominal_tolerance_minus_mm` | `die_components` · `DECIMAL(8,4)` x2 | Tolerancia de fabricación cota funcional | MDCT §4.3.9 · IATF §8.3.5.2 | **P1** | Ing. Diseño · Metrología · Subcontrata | Cada componente nuevo / cambio revisión |
| 2 | `surface_finish_ra_um` | `die_components` · `DECIMAL(5,2)` | Rugosidad Ra especificada (μm) | MDCT §4.3.7 · ISO 1302 | **P1** | Metrología · Proveedor mecanizado | Validación recepción / ISIR |
| 3 | `characteristic_class` | `die_components` · `VARCHAR(10)` CHECK ('KPC','KCC','STD') | Clasificación característica crítica / significante / estándar | IATF §8.3.3.3 · AIAG-VDA | **P1** | Calidad · Auditor IATF · Plan de control | Alta: condiciona toda la cadena de control |
| 4 | `safe_launch_status` / `safe_launch_approved_by` / `safe_launch_approved_at` | `die_components` · `VARCHAR(20)` / `UUID` / `DATETIME2` | Estado arranque seguro antes de producción serie | IATF §8.3.4.4 · CSR cliente | **P1** | Producción · Calidad · ERP gate | Gate de activación componente |
| 5 | `dfmea_row_id` (FK → tabla DFMEA) | `die_components` · `UNIQUEIDENTIFIER NULL` | Trazabilidad componente → modo fallo DFMEA | IATF §8.3.3.1 | **P1** | Calidad · Auditor IATF | Diseño nuevo / ECR |
| 6 | `control_plan_characteristic_id` (FK → plan control) | `die_components` · `UNIQUEIDENTIFIER NULL` | Vínculo a característica del plan de control | IATF §8.3.5.2 | **P1** | Calidad · Producción | Alta: cada lanzamiento |
| 7 | `ppap_component_level` / `ppap_component_status` | `die_components` · `INT` / `VARCHAR(20)` | Nivel PPAP requerido + estado aprobación componente | VDA §7.3.7 · AIAG PPAP 4ª | **P1** | Calidad · Compras | Cada nuevo componente / ECR |
| 8 | `isir_id` (FK → tabla ISIR) | Nueva tabla `quality.component_isir` + FK | ISIR / FAI vinculado al componente específico | VDA §7.3.4 · AIAG PPAP §2.2.10 | **P1** | Calidad · Metrología | Primera muestra / cambio |
| 9 | `failure_mode_catalog_id` (FK → catálogo PFMEA) | Nueva tabla `engineering.component_failure_modes` + FK | Catálogo modos de fallo por tipo MDCT | AIAG-VDA PFMEA §4.4 | **P2** | IA · Mantenimiento · Calidad | Alta: base de conocimiento |
| 10 | `pfmea_action_priority` | `die_components` · `CHAR(1)` CHECK ('H','M','L') | AP resultante del PFMEA vigente | AIAG-VDA PFMEA §5.7 | **P2** | Mantenimiento · Calidad | Cada ciclo revisión PFMEA |
| 11 | `drawing_approval_status` / `drawing_approved_by` / `drawing_approved_at` | `die_component_attachments` · `VARCHAR(20)` / `UUID` / `DATETIME2` | Aprobación formal del plano técnico (no solo existencia) | IATF §8.3.5.2 · ISO 9001 §7.5.2.1 | **P1** | Calidad · Ing. Diseño | Cada revisión de plano |
| 12 | `datum_reference_description` | `die_components` · `NVARCHAR(200)` | Datum primario/secundario/terciario para medición metrológica | VDA §7.3.4 · GD&T ISO 5459 | **P2** | Metrología · ISIR | ISIR / medición recepción |
| 13 | `capability_study_id` (FK → `quality.capability_studies`) | `die_components` · `UNIQUEIDENTIFIER NULL` | Vínculo Cpk/Cmk a componente específico KPC | VDA §7.4 · IATF §9.1.1 | **P2** | Calidad · SPC | Producción en serie, revisiones |
| 14 | `msa_gauge_id` (FK → tabla MSA) | Nueva tabla `quality.msa_gauges` + FK | Sistema de medida calificado para KPC | VDA §7.3.6 · AIAG MSA 4ª | **P2** | Metrología · Calidad | Validación anual |
| 15 | `pfmea_severity_rating` | `die_components` · `TINYINT` CHECK (1-10) | Severidad S del peor efecto de fallo (escala AIAG-VDA) | AIAG-VDA PFMEA §5.3 | **P2** | Calidad · Mantenimiento · ERP | Gestión riesgo continua |
| 16 | `engineering_change_record_id` (FK → ECR) | Nueva tabla `engineering.change_records` + FK | Gestión formal cambios con motivo + aprobación + notificación cliente | VDA 6.3 P4.5 · IATF §8.3.6 | **P2** | Ingeniería · Calidad · Dirección | Cada cambio de diseño |
| 17 | `mttf_cycles` | `die_components` · `INT NULL` | Vida estimada hasta fallo en golpes/ciclos por tipo de fallo | IATF §10.2.1 · mantenimiento predictivo | **P2** | Mantenimiento · IA predictiva | Programación mantenimiento |
| 18 | `interchangeability_group_id` (FK → tabla grupos) | Nueva tabla `engineering.interchangeability_groups` + FK | Grupos de intercambiabilidad para canibalismo controlado de recambios | MDCT v6.4 · gestión recambios | **P3** | Logística · Mantenimiento | Gestión stock emergencia |
| 19 | `customer_csr_requirements` (FK → tabla CSR) | Nueva tabla `quality.customer_specific_requirements` + FK | Requisitos específicos del cliente aplicables al componente | IATF §8.2.3.1.2 | **P3** | Calidad · Comercial | Proyectos nuevos cliente |
| 20 | `pfmea_current_controls_json` | `die_components` · `NVARCHAR(MAX)` (JSON) | Controles actuales prevención/detección por modo de fallo | AIAG-VDA PFMEA §5.5 | **P3** | Calidad · IA | Ciclos revisión PFMEA |

**Leyenda Priority:** P1 = bloqueante para auditoría IATF/VDA · P2 = exigido en PPAP Level 3+ · P3 = mejora importante no inmediatamente bloqueante

---

## 4. Top 10 Absolutos — Críticos para BD Perfecta

Consenso unánime de los 4 expertos. Ordenados por impacto de auditoría si falta:

1. **`characteristic_class` (KPC/KCC/STD)** — Sin esta clasificación, TODA la cadena IATF §8.3.3.3 → plan de control → SPC queda sin ancla. Es el campo más transversal del panel.

2. **Tolerancias funcionales (`nominal_tolerance_plus_mm` / `nominal_tolerance_minus_mm`)** — Sin ellas el componente es un cuerpo geométrico sin especificación. No fabricable, no verificable, no rechazable.

3. **`safe_launch_status` + `safe_launch_approved_by`** — Gate físico que impide usar en producción un componente no aprobado. IATF §8.3.4.4 es observación mayor de no conformidad si falta.

4. **`drawing_approval_status` en `die_component_attachments`** — Un adjunto PDF sin estado de aprobación no es un design record válido. IATF §8.3.5.2 y ISO 9001 §7.5.2.1 son concretos.

5. **`dfmea_row_id` (FK a DFMEA)** — Sin la trazabilidad componente → DFMEA, la evidencia de que los modos de fallo han sido analizados es inexistente. No conformidad mayor IATF §8.3.3.1.

6. **`isir_id` / tabla `quality.component_isir`** — Primer artículo de inspección es el corazón del PPAP. VDA §7.3.4 exige informe firmado antes de aprobación producción.

7. **`ppap_component_level` + `ppap_component_status`** — El campo `die_id` en `quality.ppap_submissions` es a nivel de troquel, no de componente. No se puede demostrar qué componentes tienen PPAP aprobado individualmente.

8. **`surface_finish_ra_um`** — Para postizos y punzones, la rugosidad es característica funcional crítica (afecta desgaste y calidad del corte). MDCT §4.3.7 la requiere explícitamente.

9. **`control_plan_characteristic_id`** — Sin este FK, el plan de control del troquel no puede generarse automáticamente desde los componentes. Brecha de automatización crítica y requisito IATF §8.3.5.2.

10. **`pfmea_action_priority` (H/M/L)** — El AP resultante del PFMEA debe ser visible en el ERP para que producción y mantenimiento prioricen acciones. Sin él, la gestión de riesgo es manual y no trazable.

---

## 5. Veredicto Consenso del Panel

**¿Firmarían los 4 expertos un "apply" a producción hoy?**

| Experto | Veredicto | Condición |
|---------|-----------|-----------|
| E1 Ing. Diseño | ❌ NO firma | Faltan tolerancias funcionales y Ra — el componente no es especificable sin ellas |
| E2 Auditor IATF | ❌ NO firma | KPC/KCC + safe_launch + dfmea_link son no conformidades mayores §8.3.3.1 y §8.3.4.4 |
| E3 Auditor VDA | ❌ NO firma | Sin ISIR vinculado y sin ppap_component_status, VDA §7.3 no puede cerrarse |
| E4 PFMEA/6σ | ❌ NO firma | Sin catálogo failure modes y sin AP, el sistema de gestión de riesgo es inoperable |

**Veredicto unánime: NO APPLY hoy en PROD. Se exige un sprint adicional (Bloque B Calidad) que cierre los 10 gaps críticos antes de considerar el esquema compliant con IATF 16949 y VDA 6.3.**

**Ruta recomendada:**
- **Sprint inmediato (P1 — 1 semana):** Campos directos en `die_components` (characteristic_class, tolerancias, Ra, safe_launch, drawing_approval_status, ppap_component_level/status). No requieren tablas nuevas.
- **Sprint Bloque B (P2 — 2 semanas):** Nuevas tablas `quality.component_isir`, `engineering.component_failure_modes`, `engineering.change_records`, FK a DFMEA y plan de control.
- **Sprint Bloque C (P3 — 3 semanas):** MSA gauges, interchangeability groups, CSR requirements, MTTF predictivo.

---

## Summary (5 líneas)

La tabla `engineering.die_components` está bien estructurada en identificación, material/coating, geometría VISI y trazabilidad de instancias físicas, pero carece de **20 campos normativo-críticos** identificados por el panel de 4 expertos. Los 10 gaps de Priority-1 (tolerancias funcionales, Ra, KPC/KCC, safe_launch, drawing approval, DFMEA link, control plan link, PPAP component status, ISIR) son **no conformidades mayores** bajo IATF 16949 §8.3.3.1, §8.3.4.4, §8.3.5.2 y VDA §7.3 que impedirían superar una auditoría de cliente hoy. Los gaps P2 (failure mode catalog, AP rating, capability_study link, MSA, ECR) completan el sistema de gestión de riesgo PFMEA/AIAG-VDA 2019. El panel recomienda un **sprint de 3 semanas en 3 bloques** antes de declarar el esquema production-ready para entornos con cliente final auditado. El modelo actual es suficiente para operación interna de taller, pero no para certificación IATF ni entrega PPAP a cliente de automoción.

---
*Informe generado: 2026-05-31 | Panel: E1 Ing. Diseño + E2 IATF + E3 VDA + E4 PFMEA/6σ | PaverOS Concilio Director*
