# Concilio PaverOS — Bloque D: Calidad, Metrología, Compliance y Sostenibilidad
## `engineering.die_components` — Gaps desde perspectiva Calidad-Regulación-Carbono
**Fecha:** 2026-05-31 | **Sesión:** Bloque D post-V602 | **Director:** Xavier Fontcuberta

---

## 1. Panel de Expertos

| # | Experto | Marco de referencia |
|---|---------|---------------------|
| E1 | Quality Manager | ISO 9001:2015 §8.5, IATF 16949:2016, AIAG-VDA FMEA 2019, PPAP 4ª ed. |
| E2 | Metrólogo | ISO 17025:2017 §6.4+§7.5, AIAG MSA 4ª ed., VIM 2012, trazabilidad CEM |
| E3 | Compliance Officer | REACH EC 1907/2006, RoHS 2011/65/EU, Reg. Minerales Conflicto EU 2017/821, EUDR EU 2023/1115, CBAM EU 2023/956 |
| E4 | Sostenibilidad | ISO 14067:2018, EN 15804:2012+A2:2019, ISO 14040/14044, SBTi, GHG Protocol |

---

## 2. Análisis por Experto

### E1 — Quality Manager (ISO 9001:2015 §8.5 / IATF 16949:2016)

**Diagnóstico:** La BD tiene `hardness_spec`, `material_id`, `coating_id` y el dominio FMEA via `engineering.amfe_*`. Sin embargo `die_components` carece de toda la dimensión metrológica de la característica individual: tolerancias dimensionales declaradas, nivel de control y vinculación directa al plan de control IATF.

#### Gaps identificados

**G-Q-01 — Tolerancias dimensionales por característica (KPC/CTQ)**
IATF 16949:2016 §8.5.1.1 exige identificar y documentar las Características Especiales de Producto (KPC) y Proceso. No existe ningún campo en `die_components` que persista:
- `nominal_dimension_mm` + `tolerance_plus_mm` + `tolerance_minus_mm` para cada característica crítica.
- `kpc_flag` ENUM('KPC','KCC','SPC','STANDARD') distinguiendo si es característica especial cliente, de proceso o estándar.
- Referencia al plano: `drawing_revision` y `drawing_balloon_number` para trazar qué cota del plano VISI corresponde.

Sin esto, el plan de control (referenciado externamente) no puede ser autovalidable desde la BD.

**G-Q-02 — Control Method declarado por característica**
ISO 9001:2015 §8.5.1 y el Control Plan IATF exigen declarar el método de control: 100% inspection, SPC (carta X-R / IMR), Sampling (nivel AQL 1 / 2.5 / 4.0). No existe campo `control_method` ENUM('100PCT','SPC','SAMPLING_AQL25','SAMPLING_AQL40','NONE') vinculado al componente. Sin él, un operario no sabe si debe medir todos o solo el primer artículo.

**G-Q-03 — Non-Conformity History vinculado al componente**
`audit_ledger` registra cambios de campo, pero no existe una tabla `quality.nonconformities` con FK a `die_component_id`. Un defecto detectado en producción por un punzón (ej. position_code 3250) debería generar un NC que quede vinculado a ese componente, alimentando el AMFE real con ocurrencias históricas. Sin esto el `rpn` del AMFE es teórico, no actualizado por evidencia.

**G-Q-04 — 8D Reports vinculados**
IATF 16949:2016 §10.2.3 exige 8D para NCs de cliente. No existe `quality.eight_d_reports` con FK a `die_component_id`. Los 8D viven en Word/Excel fuera de la BD, rompiendo trazabilidad y el principio de Generosidad Operativa (PGO Constitución §1.1).

**G-Q-05 — Cp/Cpk targets y SPC resultado**
AIAG-VDA FMEA 2019 §5.4 y PPAP 4ª ed. §2.2.11 exigen Cpk ≥ 1.33 para KPCs en producción serie. No existe ningún campo que persista:
- `cpk_target` DECIMAL(4,2) DEFAULT 1.33
- `cpk_actual` (último cálculo SPC)
- `cpk_status` ENUM('CAPABLE','MARGINAL','NOT_CAPABLE','NOT_MEASURED')

**G-Q-06 — Certificate of Conformity por componente (CoC)**
Para componentes normalizados (DIN 912, pasadores, muelles) el proveedor emite un CoC. No existe FK a ninguna tabla de CoCs con `lot_number`, `cert_number`, `cert_date`, `cert_scan_sha256`. IATF 16949:2016 §8.4.3 exige conservar evidencia de conformidad del componente comprado.

**G-Q-07 — Gauge R&R plan por instrumento**
V593 crea `quality.calibration_records` con MSA R&R pero no hay FK desde `die_components` (o desde la característica KPC del componente) al instrumento que debe usarse para medirla. Un plan de control incompleto no especifica "qué instrumento mide qué cota de qué componente".

---

### E2 — Metrólogo (ISO 17025:2017 §6.4 + §7.5)

**Diagnóstico:** `quality.calibration_records` (V593) cubre los instrumentos, pero no existe ningún registro de **mediciones acumuladas** por componente individual. La BD sabe cuándo se calibró el micrómetro, pero no sabe qué midió ese micrómetro ni con qué resultado.

#### Gaps identificados

**G-M-01 — Tabla de mediciones dimensionales por instancia de componente**
ISO 17025:2017 §7.5 "Technical records" exige conservar todos los datos de medición originales. No existe `quality.component_measurements` con:
- `component_id` FK → `engineering.die_components`
- `instrument_id` FK → `maintenance.calibration_instruments`
- `characteristic_name` NVARCHAR(100) — ej. "Diámetro filo corte"
- `measured_value_mm` DECIMAL(10,4)
- `nominal_mm` + `tolerance_plus_mm` + `tolerance_minus_mm`
- `measurement_date` DATETIME2
- `operator_id` FK → `master.staff`
- `environmental_temp_c` DECIMAL(4,1) + `environmental_humidity_pct` DECIMAL(4,1)
- `verdict` ENUM('CONFORM','NON_CONFORM','BORDERLINE')

Sin esta tabla es imposible calcular Cp/Cpk real, detectar deriva del proceso ni generar SPC automático.

**G-M-02 — Incertidumbre de medida declarada (k=2)**
VIM 2012 §2.26 e ISO 17025:2017 §7.6 exigen expresar la incertidumbre expandida U (k=2, ~95% cobertura) para cada resultado de medición. No existe campo `measurement_uncertainty_k2_mm` en ningún nivel de la BD de medición de componentes. Un resultado "10.000 mm" sin "±0.002 mm (k=2)" no es metrológicamente válido.

**G-M-03 — Trazabilidad NMI (Centro Español de Metrología)**
ISO 17025:2017 §6.4.7 exige cadena documentada de trazabilidad al patrón nacional. `quality.calibration_records.traceability_chain` existe (V593) pero es texto libre NVARCHAR. Falta estructura:
- `nmi_reference` — institución nacional (CEM España, PTB Alemania, INTA)
- `accreditation_body` — ENAC código concreto (ya existe `calibration_lab_enac` en V593, pero no si es verificado contra registro ENAC API)
- `calibration_hierarchy_level` INT — nivel en la pirámide de trazabilidad (1=NMI, 2=lab acreditado, 3=in-house calibrated)

**G-M-04 — Número acumulado de mediciones por componente**
Una vista o campo materializado `total_measurements_count` por `die_component_id` permitiría al metrólogo saber si un componente tiene historial suficiente para análisis estadístico (mínimo n=25 para carta X-R inicial según AIAG MSA 4ª ed.). Actualmente la BD no puede responder cuántas veces se ha medido el punzón 3250.

**G-M-05 — Certificado de primera pieza (First Article Inspection — FAI)**
AS9102:2014 (industria aerospace, referencia para troquelería de alta precisión) y PPAP 4ª ed. exigen un FAI documentado con al menos 5 unidades medidas. No existe `quality.first_article_inspections` vinculada a `die_components`. El único FAI actual sería el CoC del proveedor que, como vimos en G-Q-06, tampoco existe estructurado.

---

### E3 — Compliance Officer (REACH / RoHS / Conflict Minerals / CBAM / EUDR)

**Diagnóstico:** La BD tiene `engineering.material_coating_compatibility` (V600) con familias de material (CARBON_STEEL, STAINLESS, ALUMINIUM, etc.) y `master.suppliers` con flags de certificación, pero no existe **ningún dato de sustancia química** a nivel de componente. Para clientes del sector automotriz (VW, Stellantis, BMW) los requisitos IMDS (International Material Data System) son obligatorios contractualmente.

#### Gaps identificados

**G-C-01 — REACH SVHC Declaration por material (Reglamento EC 1907/2006)**
REACH Art. 33 obliga a declarar presencia de SVHC (Substances of Very High Concern) > 0.1% en peso en artículos. La lista ECHA contiene actualmente 240 sustancias (actualización enero 2025). Los aceros tooling (1.2379, K340, Vanadis 8) pueden contener Cr(VI), Co, Ni, Pb en trazas. No existe:
- `compliance.reach_svhc_declarations` con FK a `master.materials`
- `svhc_cas_number` — número CAS de la sustancia
- `svhc_concentration_pct` — concentración en peso
- `svhc_declaration_date` + `svhc_declarant_staff_id`
- `echa_substance_list_version` — para saber contra qué versión se declaró

Sin esto la empresa no puede responder en 45 días a la solicitud de un cliente (REACH Art. 33.2, plazo obligatorio).

**G-C-02 — RoHS Exemptions aplicables (Directiva 2011/65/EU + 2015/863/EU)**
RoHS 2 prohíbe Pb, Hg, Cd, Cr(VI), PBBs, PBDEs en equipos eléctricos/electrónicos. Las piezas de troquel que acaban integradas en maquinaria con componentes eléctricos entran en ámbito RoHS si el equipo final es categoría 11 (otros). Las exemptions (Anexo III RoHS 2, revisadas periódicamente) pueden permitir uso de aleaciones de plomo en soldadura específica. No existe campo:
- `rohs_compliant` BIT + `rohs_exemption_code` NVARCHAR(20) (ej. '6(a)' Pb en aleaciones Cu)
- `rohs_assessment_date` DATE
- Vinculado tanto al material como al coating (DLC = amorfos carbono: conforme; CrN puede contener Cr en forma no hexavalente: requiere verificación).

**G-C-03 — Conflict Minerals 3TG (Reglamento EU 2017/821)**
El Reglamento EU 2017/821 sobre minerales de zonas de conflicto afecta importadores de Sn, Ta, W, Au (3TG). Los aceros de herramienta contienen W (Tungsteno): Vanadis 8 ~8%W, ASP 2023 ~6.4%W. Wolframio de RDC (República Democrática del Congo) debe declararse con RCOI (Reasonable Country of Origin Inquiry). No existe:
- `conflict_mineral_3tg_flag` BIT — el componente/material contiene 3TG?
- `conflict_mineral_smelter_id` FK → tabla maestra de smelters validados (lista RMAP/EICC)
- `country_of_origin` NVARCHAR(3) código ISO 3166-1
- `rcoi_completed` BIT + `rcoi_date` DATE

**G-C-04 — EUDR Deforestación (Reglamento EU 2023/1115)**
Aplicable desde diciembre 2024 (operadores grandes). Afecta: madera, caucho, soja, aceite de palma, ganado, cacao, café. Para troquelería metálica el riesgo directo es bajo excepto si algún componente incorpora juntas de caucho, elementos de madera en embalaje o lubricantes derivados de palma. No existe campo `eudr_due_diligence_required` BIT + `eudr_commodity` ENUM. Aunque el riesgo directo es bajo, la cadena de suministro de embalajes sí puede requerir due diligence.

**G-C-05 — CBAM Carbon Border Adjustment Mechanism (Reglamento EU 2023/956)**
CBAM entra en vigor pleno 2026. Afecta: hierro, acero, aluminio, fertilizantes, cemento, electricidad, hidrógeno importados de fuera de la UE. Si Pàver importa acero tooling de fuera de la UE (Japón, Corea, India son grandes productores de aceros especiales), desde 2026 debe declarar la huella carbono embedded del acero importado y comprar certificados CBAM. No existe:
- `cbam_in_scope` BIT por material
- `cbam_embedded_carbon_tco2e_per_tonne` DECIMAL — huella CO2 del acero en origen
- `cbam_certificate_declared` BIT

**G-C-06 — IMDS (International Material Data System)**
IMDS es el sistema obligatorio de cadena de suministro automotriz (OEM BMW, VW, Stellantis, Renault). Los proveedores de herramientas de estampación que suministran al Tier-1 automotriz deben registrar sus materiales en IMDS. No existe `imds_module_id` NVARCHAR(50) que vincule `die_components` con el MDS (Material Data Sheet) publicado en IMDS. Sin esto Pàver no puede responder a auditorías de cliente OEM.

---

### E4 — Sostenibilidad (ISO 14067:2018 + EN 15804:2012)

**Diagnóstico:** El Worker 22 `pcf_carbon_batch.py` calcula PCF de infraestructura TI (Scope 2 electricidad enjambre). La tabla `sustainability.ti_infrastructure_devices` (V591) existe. Pero **no existe ningún campo de huella carbono por componente de troquel** (Scope 3 upstream: materiales y fabricación).

#### Gaps identificados

**G-S-01 — PCF cradle-to-gate por componente (kg CO2eq) — ISO 14067:2018 §6.3.2**
ISO 14067:2018 §6.3.2 define "cradle-to-gate" como límite del sistema desde extracción materias primas hasta salida de fábrica. Para un punzón de acero 1.2379+TiAlN los emisores principales son:
1. Extracción mineral de hierro y producción acero tooling (~1.85 kg CO2/kg acero, BF/BOF route)
2. Recubrimiento PVD TiAlN (proceso vacío, electricidad intensiva): ~0.3 kg CO2/kg
3. Mecanizado CNC (electricidad)
4. Transporte del proveedor

No existe campo `pcf_kg_co2eq` DECIMAL(10,4) + `pcf_calculation_date` DATE + `pcf_scope` ENUM('CRADLE_GATE','GATE_GATE','CRADLE_GRAVE').

**G-S-02 — Energía embebida (Embodied Energy, MJ)**
EN 15804:2012+A2:2019 §6.3.3 exige declarar la energía primaria total embebida (renovable + no renovable) en MJ/kg. Necesario para EPD (Environmental Product Declaration) si Pàver quiere acceder a concursos de construcción sostenible o supply chain de OEMs con compromisos SBTi. No existe campo `embodied_energy_mj` DECIMAL(10,2) por componente ni por material.

**G-S-03 — Contenido reciclado (recycled content %)**
ISO 14067:2018 §7.3.2 y EN 15804 §6.3.6 exigen declarar el porcentaje de contenido reciclado en materiales. Acero producido vía EAF (Electric Arc Furnace) a partir de chatarra tiene ~70-90% contenido reciclado vs BF/BOF con ~20-30%. Esta diferencia es de 1.0-1.5 kg CO2/kg acero (factor 2-3x). No existe campo `recycled_content_pct` DECIMAL(5,2) vinculado al material o al componente.

**G-S-04 — Reciclabilidad al fin de vida (end-of-life recyclability %)**
ISO 14067:2018 §7.3.3 exige considerar el módulo D (beyond system boundary) para materiales reciclables. El acero tooling es 100% reciclable al fin de vida; los recubrimientos PVD (TiN, TiAlN) son separables en el proceso de fusión. No existe campo `eol_recyclability_pct` DECIMAL(5,2) ni `eol_treatment` ENUM('RECYCLE','LANDFILL','INCINERATE','REUSE').

**G-S-05 — EPD ID (Environmental Product Declaration)**
Una EPD registrada (base de datos IBU, INIES, ecoinvent) es el documento formal ISO 14025 que certifica los datos ambientales. Para materiales de troquel (acero 1.2379, K340, Vanadis 8) existen EPDs publicadas por los fabricantes (Uddeholm, Böhler, Assab). No existe `epd_id` NVARCHAR(100) que vincule al registro público verificado.

**G-S-06 — Huella hídrica (water footprint m³)**
ISO 14046:2014 define huella hídrica. La producción de 1 tonelada de acero especial consume aprox. 20-50 m³ agua (BF/BOF). Los recubrimientos PVD son relativamente secos. El cálculo es relevante en contextos de escasez hídrica (España — regulación Directiva Marco del Agua 2000/60/EC en revisión 2027). No existe campo `water_footprint_m3_per_kg` DECIMAL(8,4).

**G-S-07 — Score ecotoxicidad**
ReCiPe 2016 (metodología estándar LCA) calcula ecotoxicity en CTUe (Comparative Toxic Units eco). Los recubrimientos con Cr (CrN) tienen mayor potencial de ecotoxicidad que DLC o TiN. Sin este dato la BD no puede priorizar materiales menos tóxicos. Dato de entrada: extraído de ecoinvent 3.x por `material_id` + `coating_id`. No existe campo `ecotoxicity_ctue` DECIMAL(10,2).

---

## 3. Tabla Priorizada de Datos Faltantes

| ID | Dato | Experto | Normativa | Impacto | Prioridad |
|----|------|---------|-----------|---------|-----------|
| G-C-01 | REACH SVHC declaration por material | E3 | REACH EC 1907/2006 Art.33 | Legal — multa + reputación cliente | **CRÍTICO** |
| G-C-03 | Conflict Minerals 3TG (W en aceros tooling) | E3 | EU 2017/821 | Legal regulatorio — due diligence obligatorio | **CRÍTICO** |
| G-Q-01 | Tolerancias KPC/CTQ + nominal_dimension | E1 | IATF 16949 §8.5.1.1, PPAP | Plan de control inválido sin esto | **CRÍTICO** |
| G-M-01 | Tabla mediciones dimensionales por componente | E2 | ISO 17025:2017 §7.5 | Sin registros de medición no hay SPC ni FAI | **CRÍTICO** |
| G-C-05 | CBAM carbon embedded (acero importado) | E3 | EU 2023/956 | Obligatorio desde 2026 si importan acero extra-UE | **ALTO** |
| G-Q-03 | Non-conformity history FK die_component | E1 | ISO 9001:2015 §10.2, IATF | AMFE sin datos reales = RPN teórico | **ALTO** |
| G-Q-05 | Cp/Cpk target + actual per componente | E1 | AIAG-VDA FMEA §5.4, PPAP §2.2.11 | Sin Cpk ≥ 1.33 KPCs no aprobables | **ALTO** |
| G-M-02 | Incertidumbre medida k=2 por medición | E2 | ISO 17025:2017 §7.6, VIM §2.26 | Datos de medición no metrológicamente válidos | **ALTO** |
| G-S-01 | PCF kg CO2eq cradle-to-gate por componente | E4 | ISO 14067:2018 §6.3.2 | SBTi Scope 3 reporting imposible | **ALTO** |
| G-C-02 | RoHS compliance + exemption code | E3 | 2011/65/EU + 2015/863/EU | Requerido clientes electrónica/maquinaria EU | **ALTO** |
| G-Q-02 | Control method (SPC/100%/Sampling AQL) | E1 | ISO 9001:2015 §8.5.1 | Operario no sabe cómo controlar sin este dato | **MEDIO** |
| G-Q-06 | Certificate of Conformity (CoC) proveedor | E1 | IATF 16949:2016 §8.4.3 | Evidencia compra conforme inexistente | **MEDIO** |
| G-M-04 | Contador acumulado mediciones por componente | E2 | AIAG MSA 4ª ed. | n<25 → carta SPC estadísticamente inválida | **MEDIO** |
| G-M-05 | First Article Inspection (FAI) | E2 | PPAP 4ª ed., AS9102:2014 | FAI obligatorio en PPAP cliente | **MEDIO** |
| G-S-03 | Recycled content % (EAF vs BF/BOF) | E4 | ISO 14067:2018 §7.3.2 | Impacto CO2 x2-3 según ruta producción | **MEDIO** |
| G-C-04 | EUDR due diligence flag | E3 | EU 2023/1115 | Riesgo bajo en troquelería metálica pero auditable | **BAJO** |
| G-S-02 | Embodied energy MJ/kg | E4 | EN 15804:2012+A2:2019 §6.3.3 | Necesario para EPD formal | **BAJO** |
| G-S-05 | EPD ID referencia pública | E4 | ISO 14025:2006 | Diferenciador competitivo, no obligatorio hoy | **BAJO** |
| G-S-06 | Water footprint m³/kg | E4 | ISO 14046:2014 | Relevante en contexto sequía España | **BAJO** |
| G-S-07 | Ecotoxicity score CTUe | E4 | ReCiPe 2016 | LCA completo, no obligatorio regulatorio | **BAJO** |
| G-C-06 | IMDS module ID (automotriz) | E3 | IMDS v12.0 JAMA/JAPIA | Solo si clientes OEM automotriz directos | **BAJO** |
| G-Q-04 | 8D Reports FK die_component | E1 | IATF 16949:2016 §10.2.3 | Necesario si hay NCs de cliente | **BAJO** |
| G-M-03 | Traceability NMI estructurada (CEM) | E2 | ISO 17025:2017 §6.4.7 | Auditoria acreditación ENAC | **BAJO** |
| G-S-04 | EOL recyclability % + treatment | E4 | ISO 14067:2018 §7.3.3 | Módulo D LCA, ciclo vida completo | **BAJO** |

---

## 4. Top 10 Absolutos — Críticos Obligatorios

1. **G-C-01 REACH SVHC** — REACH Art. 33 plazo 45 días. W, Cr, Co, Ni en aceros tooling son candidatos. Multa + reputación cliente B2B. **Bloquea clientes europeos regulados.**
2. **G-C-03 Conflict Minerals 3TG** — EU 2017/821. Vanadis 8, ASP 2023 contienen 6-8% Wolframio. Due diligence obligatorio para importadores UE desde 2021. Gap verificable en auditoría.
3. **G-Q-01 Tolerancias KPC/CTQ** — Sin `nominal_dimension_mm` + tolerancias la BD no puede validar si un componente medido está dentro de especificación. El plan de control actual es solo texto externo.
4. **G-M-01 Tabla mediciones dimensionales** — Sin registros de medición no hay SPC, no hay Cpk, no hay FAI. Todos los análisis de calidad son teóricos. Gap bloqueante para PPAP.
5. **G-C-05 CBAM carbon embedded** — Reglamento EU 2023/956 obligatorio desde enero 2026 para acero importado extra-UE. Si Böhler/Uddeholm acero tooling viene de Austria (UE) el impacto es menor, pero debe verificarse el origen del lote.
6. **G-Q-03 Non-Conformity History** — Sin NC histórico vinculado al componente el AMFE es estático (no aprende de defectos reales). Viola el principio de mejora continua ISO 9001:2015 §10.3.
7. **G-Q-05 Cp/Cpk targets** — PPAP 4ª ed. §2.2.11 exige Cpk ≥ 1.67 (prebatch) y ≥ 1.33 (producción) para KPCs. Sin campo en BD el dato existe solo en hojas Excel del técnico de calidad.
8. **G-M-02 Incertidumbre medida k=2** — ISO 17025:2017 §7.6 es mandatorio en laboratorio acreditado. Un resultado de medición sin incertidumbre declarada no es aceptable en auditoría ENAC.
9. **G-S-01 PCF cradle-to-gate** — ISO 14067:2018 es marco ISO. El Worker 22 ya existe para TI (Scope 2). Scope 3 upstream (materiales) es la mayor parte de la huella real del producto (típicamente 70-80% huella total manufactura). SBTi exige Scope 3.
10. **G-C-02 RoHS compliance** — Directiva 2011/65/EU aplica a maquinaria con componentes eléctricos. Si los troqueles van integrados en prensas exportadas fuera de UE (mercados UK, US, Asia) la declaración RoHS es exigida por importadores.

---

## 5. Veredicto Consenso — Regulatorios H2 vs Nice-to-Have

### Obligatorios H2 (bloquean auditorías o clientes antes de fin de 2026)

| Gap | Normativa | Motivo urgencia |
|-----|-----------|-----------------|
| G-C-01 REACH SVHC | EC 1907/2006 | Cualquier cliente europeo regulado puede pedir declaración; plazo legal 45 días |
| G-C-03 Conflict Minerals 3TG | EU 2017/821 | Due diligence obligatorio anual. Aceros tooling con W ya en scope |
| G-C-05 CBAM | EU 2023/956 | Obligatorio desde 2026 si origen acero extra-UE |
| G-Q-01 Tolerancias KPC | IATF 16949 §8.5.1.1 | Sin esto no se puede emitir PPAP válido a cliente automotriz |
| G-M-01 Mediciones componente | ISO 17025:2017 §7.5 | Sin registros de medición no hay evidencia objetiva de calidad |
| G-Q-05 Cpk BD | PPAP 4ª ed. §2.2.11 | Cpk fuera de BD = no auditable = PPAP rechazado |

### Importantes H3 (necesarios para certificaciones futuras)

| Gap | Normativa | Motivo |
|-----|-----------|--------|
| G-S-01 PCF cradle-to-gate | ISO 14067:2018 | SBTi Scope 3; presión futura OEMs automotriz |
| G-C-02 RoHS | 2011/65/EU | Maquinaria exportación |
| G-Q-03 NC History | ISO 9001:2015 §10.2 | AMFE real, mejora continua |
| G-M-02 Incertidumbre k=2 | ISO 17025:2017 §7.6 | Acreditación laboratorio |
| G-C-06 IMDS | IMDS v12 | Si supply chain automotriz OEM tier-1 |

### Nice-to-Have (diferenciación competitiva, no regulatorio inmediato)

- G-S-02 Embodied energy MJ, G-S-03 Recycled content, G-S-04 EOL recyclability, G-S-05 EPD ID, G-S-06 Water footprint, G-S-07 Ecotoxicity: todos alineados con Economía Circular y Taxonomía Europea (Reglamento EU 2020/852) pero sin obligación inmediata en sector troquelería.
- G-Q-04 8D Reports: deseable pero el cliente lo puede gestionar fuera de la BD mientras no haya reclamación formal.
- G-M-03 Trazabilidad NMI estructurada: campo de texto en V593 es suficiente hasta auditoría ENAC.
- G-C-04 EUDR: riesgo muy bajo en componentes metálicos de troquel.

---

**Firmado digitalmente por el panel:**
- E1 Quality Manager | E2 Metrólogo | E3 Compliance Officer | E4 Sostenibilidad
- Concilio PaverOS 2026-05-31 — Bloque D — 24 gaps identificados
