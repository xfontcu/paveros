# Concilio PaverOS — Bloque B: Logística, Stock, Compras y Kraljic
## `engineering.die_components` — Gaps desde perspectiva Supply Chain
**Fecha:** 2026-05-31 | **Sesión:** V609-V612 post-sprint | **Director:** Xavier Fontcuberta

---

## 1. Panel de Expertos

| # | Experto | Caja | Marco de referencia |
|---|---------|------|---------------------|
| E1 | Responsable Recambios | Caja 16 (Mantenimiento/MRO) | ABC-XYZ, VARI-metric, IATF 16949 §8.5.1 |
| E2 | Logística Almacén | Caja 18 (Logística) | 5S, FIFO/FEFO, ISO 28000:2022 |
| E3 | Compras Industrial | Caja 18 / Compras | UNE-EN ISO 9001 §8.4, IFPSM best practices |
| E4 | Kraljic Strategist | Transversal | Kraljic 1983 HBR, Van Weele 2010, dual-sourcing theory |

---

## 2. Análisis por Experto

### E1 — Responsable Recambios (Caja 16)

**Diagnóstico:** `die_components` tiene flags `is_spare_part` y `wear_class (A/B/C)` pero son etiquetas estáticas. Falta toda la dimensión cuantitativa dinámica para gestionar el stock de recambios de forma científica.

#### Gaps identificados

**G-REC-01 — Lead time real (días) por componente**
La tabla `master.suppliers` tiene `lead_time_days` genérico del proveedor, pero el lead time efectivo de un componente concreto puede diferir enormemente del lead time de catálogo del proveedor. Un muelle normalizado Meusburger llega en 3 días desde almacén ES; un punzón fabricado especial puede tardar 45 días. Sin `lead_time_days_real` a nivel de `die_component`, la fórmula de safety stock es inválida.

**G-REC-02 — Safety stock calculado (unidades)**
Fórmula Hadley-Whitin simplificada: `SS = Z × σ_demand × √LT` donde Z es el factor de nivel de servicio (Z=1.65 para 95%, Z=2.33 para 99%). Actualmente no existe ningún campo que persista este cálculo. El `min_stock_level` actual es un umbral manual estático, no un safety stock dinámico recalculable.

**G-REC-03 — Variabilidad de demanda (σ, CV)**
ABC clasifica por valor/consumo; XYZ clasifica por variabilidad (X = demanda constante CV<0.5, Y = variable 0.5-1.0, Z = errática CV>1.0). Sin los campos `demand_avg_monthly`, `demand_std_dev`, `demand_cv` (coeficiente de variación) no es posible asignar clase XYZ ni calcular safety stock correcto. Componentes Z (desgaste errático por lote de producción atípico) necesitan stock de emergencia superior.

**G-REC-04 — MTBR (Mean Time Between Replacements)**
Métrica MRO fundamental. En troquelería el MTBR se mide en golpes de prensa (número de golpes entre sustituciones). Sin `mtbr_strokes` (o `mtbr_days` para componentes no ligados a ciclos) el planning de mantenimiento preventivo es reactivo. Referencia: IATF 16949 §8.5.1 "planned maintenance".

**G-REC-05 — POU (Point Of Use) y política de reposición**
Los kits de mantenimiento preventivo agrupan componentes que se sustituyen simultáneamente (ej. todos los muelles de una placa). Sin un campo `maintenance_kit_group_id` o FK a una tabla de kits, Caja 16 no puede generar órdenes de preparación anticipada. Se sustituyen componentes sueltos cuando la práctica óptima es sustituir el kit completo (coste revisión > coste componente).

**G-REC-06 — Clasificación ABC-XYZ combinada**
Actualmente solo existe `wear_class (A/B/C)` que es clasificación ABC por consumo/criticidad. Falta `demand_class` ENUM('X','Y','Z') para la dimensión variabilidad. La combinación AX/AY/AZ/BX... genera 9 cuadrantes con política de stock diferenciada (Tersine 1994).

---

### E2 — Logística Almacén (Caja 18)

**Diagnóstico:** `maintenance.spare_part_locations` da la ubicación pero falta toda la información necesaria para el almacén físico: dimensiones de embalaje comercial, peso, condiciones de conservación y gestión de caducidad.

#### Gaps identificados

**G-LOG-01 — Dimensiones embalaje comercial (L×A×H cm) y peso bruto (kg)**
Imprescindible para el slotting del almacén: asignar el hueco correcto al artículo correcto. Un punzón de 300mm no cabe en la misma estantería que un retén de goma. Las dimensiones técnicas del componente existen en VISI; las dimensiones de la caja de embalaje del proveedor (lo que realmente ocupa en almacén) no están modeladas. Referencia: método CUBE (Cube Utilization Before Everything) de gestión de espacio.

**G-LOG-02 — Shelf life / vida útil en almacén (días)**
Componentes con polímeros (retenes, juntas, topes de poliuretano), lubricantes encapsulados o tratamientos de superficie (DLC, TiN) tienen vida útil limitada en almacén. Un retén NBR almacenado más de 5 años puede haber envejecido y no cumplir función. Sin `shelf_life_days` y `shelf_life_control` ENUM('FIFO','FEFO','NONE') el almacén no puede gestionar rotación por caducidad. ISO 2230 regula almacenamiento de elastómeros.

**G-LOG-03 — Condiciones de conservación**
Algunos componentes (aceros sin recubrimiento, moldes de latón) requieren almacenamiento en ambiente controlado (HR < 60%, temperatura 15-25°C). Otros son insensibles. Sin campos `storage_humidity_max_pct` y `storage_temp_min_c` / `storage_temp_max_c` el almacén trata igual a todos los componentes y se generan óxidos no detectados hasta el montaje.

**G-LOG-04 — Unidad de embalaje mínima del proveedor (UoM packaging)**
Un proveedor como Meusburger puede vender muelles solo en bolsas de 10 unidades. Si el stock mínimo calculado es 3 unidades pero el MOQ de embalaje es 10, siempre se compran de 10 en 10. Sin `packaging_unit_qty` la discrepancia entre unidades lógicas y físicas genera errores en el picking y en el inventario cíclico.

**G-LOG-05 — Peso unitario neto (kg)**
Para calcular la carga de una estantería, el coste de transporte urgente y la logística interna. Diferente del peso bruto de embalaje.

---

### E3 — Compras Industrial

**Diagnóstico:** El modelo actual captura el proveedor primario y alternativas pero carece de los parámetros contractuales que definen la política de compras real: MOQ, escalado de precios, incoterm, lead time comprometido vs real, y tipología de contrato.

#### Gaps identificados

**G-COM-01 — MOQ (Minimum Order Quantity) a nivel componente-proveedor**
`engineering.component_supplier_alternatives` tiene el proveedor alternativo pero no el MOQ específico de ese proveedor para ese componente. El MOQ es determinante para el cálculo EOQ real: si MOQ > EOQ_calculado, el lote mínimo es MOQ. Sin este dato el SP `sp_optimize_eoq_and_reorder` (GAP-13) produce resultados erróneos. Referencia: Harris (1913) EOQ con restricción de lote mínimo.

**G-COM-02 — Pricing tiers (escalado de precio por cantidad)**
La mayoría de proveedores industriales ofrecen descuentos por volumen: precio unitario distinto según tramos (ej. 1-9 uds / 10-49 uds / 50+ uds). Sin una tabla `engineering.component_price_tiers` (o campos `price_tier_1_qty`, `price_tier_1_price`, `price_tier_2_qty`, `price_tier_2_price`) el sistema no puede calcular el coste real de cada lote ni optimizar el punto de ruptura de precio.

**G-COM-03 — Lead time comprometido por contrato vs catálogo vs real**
Existen tres tipos de lead time: (a) el publicado en catálogo del proveedor, (b) el comprometido en el contrato marco o acuerdo de suministro, (c) el real medido en histórico de pedidos. El GAP-13 (`supply_chain.supplier_kpi.lead_time_actual_avg`) mide el real pero a nivel proveedor, no a nivel componente. Falta `lead_time_contracted_days` en la relación componente-proveedor.

**G-COM-04 — Incoterm**
El incoterm determina quién asume el coste de transporte y el riesgo durante el envío. EXW (el comprador recoge en fábrica) implica que el proveedor AT/DE tiene un coste de transporte adicional no capturado en `unit_cost_eur`. DDP (entrega en destino pagada) incluye transporte. Sin `incoterm_code` ENUM('EXW','FCA','DAP','DDP',...) la comparativa de costes entre proveedores es incorrecta.

**G-COM-05 — Tipo de contrato (spot vs marco) y fechas**
La compra spot tiene precio de mercado variable; el contrato marco asegura precio y disponibilidad durante un periodo. Sin `contract_type` ENUM('spot','marco','consignacion') y `contract_valid_until` el sistema no sabe cuándo caduca un precio acordado ni puede alertar de renovaciones necesarias.

**G-COM-06 — Lead time urgente (express) y coste adicional**
Cuando hay avería de troquel y el componente no está en stock, la compra urgente puede tener un lead time radicalmente distinto (ej. 24-48h con recargo del 40%). Sin `lead_time_express_days` y `express_surcharge_pct` el sistema no puede estimar el coste real de una rotura de stock.

---

### E4 — Kraljic Strategist

**Diagnóstico:** Sin la clasificación Kraljic de cada componente, la política de compras es uniforme para todos. Esto es ineficiente: malgasta recursos negociando artículos rutinarios y subestima la criticidad de artículos estratégicos (Kraljic, HBR 1983).

La matriz Kraljic tiene dos ejes:
- **Impacto en beneficio** (bajo/alto): refleja el gasto relativo en el componente y su importancia para la calidad del producto final.
- **Riesgo de suministro** (bajo/alto): refleja la complejidad del mercado, el número de proveedores disponibles y el riesgo de substitución.

Los cuatro cuadrantes son: **Rutinario** (bajo/bajo), **Apalancamiento** (alto/bajo), **Cuello de botella** (bajo/alto), **Estratégico** (alto/alto).

#### Gaps identificados

**G-KRA-01 — Posición Kraljic del componente**
`ENUM('rutinario','apalancamiento','cuello_botella','estrategico')`. Ningún componente tiene esta clasificación hoy. Es la base de toda la estrategia de compras: los artículos de apalancamiento se gestionan con licitaciones competitivas; los estratégicos con relaciones de partnership a largo plazo; los cuellos de botella con stock de seguridad elevado y dual-sourcing obligatorio; los rutinarios con automatización y VMI (Vendor Managed Inventory).

**G-KRA-02 — Supply Risk Score (0-100)**
Puntuación cuantitativa del riesgo de suministro: número de proveedores calificados en mercado, concentración geográfica (riesgo geopolítico), facilidad de sustitución, tiempo de calificación de nuevo proveedor. Los proveedores japoneses (FUTABA) o US (DME, DANLY) tienen riesgo geopolítico superior a los europeos; los componentes con un único fabricante mundial tienen riesgo máximo. Referencia: ISO 28000:2022 Supply Chain Security Management.

**G-KRA-03 — Profit Impact Score (0-100)**
Puntuación del impacto en beneficio: ratio gasto_anual_componente / gasto_total_compras + factor criticidad calidad (rechazos imputables al componente). Un punzón de corte defectuoso puede generar scrap del 100% de la serie; su profit impact es alto aunque su precio unitario sea bajo.

**G-KRA-04 — Dual Sourcing Flag + segundo proveedor cualificado**
`is_dual_sourced BIT` + `secondary_supplier_id FK`. Aunque existe `component_supplier_alternatives`, no hay un campo explícito que indique si el componente tiene un segundo proveedor CUALIFICADO y ACTIVO para suministro inmediato. La diferencia entre "alternativa teórica" y "segundo proveedor homologado" es crítica: activar un proveedor alternativo no homologado puede tardar 3-6 meses (auditoría IATF). Para componentes cuello_botella y estratégicos, el dual-sourcing cualificado es requisito, no opción.

**G-KRA-05 — Single Source Risk Flag y plan de contingencia**
`is_single_source BIT` + `single_source_risk_review_date`. Para componentes con un único proveedor mundial (ej. algunos elementos Fibro específicos o diseños propios fabricados en exclusiva), debe existir un flag explícito y una fecha de revisión del riesgo. Actualmente este dato no existe y se mezclan componentes con 20 proveedores alternativos con componentes en exclusiva mundial.

**G-KRA-06 — Tiempo de calificación de nuevo proveedor (semanas)**
`supplier_qualification_lead_weeks`. El tiempo necesario para homologar un nuevo proveedor varía de 2 semanas (componente normalizado de catálogo) a 52 semanas (componente especial con auditoría IATF y pruebas dimensionales en taller). Este dato condiciona el safety stock mínimo en caso de fallo del proveedor principal: si la calificación tarda 26 semanas, el stock de emergencia debe cubrir ese horizonte.

---

## 3. Tabla Priorizada — Datos Faltantes

| Prioridad | Código | Campo / Dato | Tabla destino | Tipo SQL sugerido | Impacto | Experto |
|-----------|--------|--------------|---------------|-------------------|---------|---------|
| P0 | G-REC-01 | `lead_time_days_real` por componente-proveedor | `engineering.component_supplier_alternatives` | `SMALLINT NULL` | Safety stock inválido sin él | E1 |
| P0 | G-KRA-01 | `kraljic_position` | `engineering.die_components` | `VARCHAR(20)` CHECK | Base política compras | E4 |
| P0 | G-KRA-04 | `is_dual_sourced` + `secondary_supplier_id` | `engineering.die_components` | `BIT + FK` | Continuidad suministro | E4 |
| P0 | G-REC-04 | `mtbr_strokes` (golpes entre sustituciones) | `engineering.die_components` | `INT NULL` | Planning preventivo IATF | E1 |
| P1 | G-REC-02 | `safety_stock_units` (calculado, persistido) | `maintenance.spare_part_minimum_stock` | `SMALLINT NOT NULL DEFAULT 0` | Stock de seguridad científico | E1 |
| P1 | G-REC-03 | `demand_avg_monthly` + `demand_std_dev` + `demand_cv` | `engineering.die_components` o tabla satélite | `DECIMAL(8,2)` × 3 | Clasificación XYZ + EOQ | E1 |
| P1 | G-COM-01 | `moq` (minimum order quantity) por componente-proveedor | `engineering.component_supplier_alternatives` | `SMALLINT NOT NULL DEFAULT 1` | EOQ real correcto | E3 |
| P1 | G-KRA-02 | `supply_risk_score` (0-100) | `engineering.die_components` | `TINYINT NULL` | Posicionamiento Kraljic | E4 |
| P1 | G-KRA-03 | `profit_impact_score` (0-100) | `engineering.die_components` | `TINYINT NULL` | Posicionamiento Kraljic | E4 |
| P1 | G-KRA-05 | `is_single_source` + `single_source_risk_review_date` | `engineering.die_components` | `BIT + DATE` | Gestión riesgo crítico | E4 |
| P2 | G-COM-02 | `price_tier_*` (escalado precio por cantidad) | Nueva tabla `engineering.component_price_tiers` | Ver nota | Optimización coste lote | E3 |
| P2 | G-COM-04 | `incoterm_code` por componente-proveedor | `engineering.component_supplier_alternatives` | `CHAR(3)` CHECK | Coste real comparativa | E3 |
| P2 | G-COM-05 | `contract_type` + `contract_valid_until` | `engineering.component_supplier_alternatives` | `VARCHAR(12) + DATE` | Alertas renovación contrato | E3 |
| P2 | G-LOG-02 | `shelf_life_days` + `shelf_life_control` | `engineering.die_components` | `SMALLINT + VARCHAR(5)` | FEFO/FIFO gestión caducidad | E2 |
| P2 | G-LOG-03 | `storage_humidity_max_pct` + `storage_temp_min_c` / `max_c` | `engineering.die_components` | `TINYINT × 3` | Condiciones conservación | E2 |
| P2 | G-REC-05 | `maintenance_kit_group_id` | `engineering.die_components` | `FK → nueva tabla kits` | Sustitución kit vs suelto | E1 |
| P2 | G-KRA-06 | `supplier_qualification_lead_weeks` | `master.suppliers` | `TINYINT NULL` | Horizonte stock emergencia | E4 |
| P3 | G-REC-06 | `demand_class` ENUM('X','Y','Z') | `engineering.die_components` | `CHAR(1)` CHECK | Política stock diferenciada | E1 |
| P3 | G-COM-03 | `lead_time_contracted_days` por componente-proveedor | `engineering.component_supplier_alternatives` | `SMALLINT NULL` | SLA contractual vs real | E3 |
| P3 | G-COM-06 | `lead_time_express_days` + `express_surcharge_pct` | `engineering.component_supplier_alternatives` | `SMALLINT + DECIMAL(5,2)` | Coste rotura stock | E3 |
| P3 | G-LOG-01 | `pkg_length_cm` + `pkg_width_cm` + `pkg_height_cm` + `pkg_weight_kg` | `engineering.die_components` | `DECIMAL(6,1) × 4` | Slotting almacén | E2 |
| P3 | G-LOG-04 | `packaging_unit_qty` | `engineering.component_supplier_alternatives` | `SMALLINT NOT NULL DEFAULT 1` | UoM física vs lógica | E2 |
| P3 | G-LOG-05 | `weight_kg` neto componente | `engineering.die_components` | `DECIMAL(6,3) NULL` | Logística transporte | E2 |

---

## 4. Top 10 Absolutos Críticos

1. **G-REC-01 — Lead time real por componente** (`lead_time_days_real` en `component_supplier_alternatives`): sin él, toda fórmula de safety stock es incorrecta. El lead time del proveedor genérico no representa la realidad de cada SKU.

2. **G-KRA-01 — Posición Kraljic** (`kraljic_position`): determina la estrategia de compras completa. Sin ella, todos los componentes reciben el mismo tratamiento administrativo, desperdiciando capacidad negociadora en rutinarios y subestimando riesgo en estratégicos.

3. **G-REC-04 — MTBR en golpes** (`mtbr_strokes`): base del mantenimiento preventivo IATF 16949 §8.5.1. Sin él, Caja 16 no puede calcular cuándo pedir el recambio antes de la avería.

4. **G-KRA-04 — Dual sourcing cualificado** (`is_dual_sourced`): la diferencia entre "hay alternativa" y "alternativa homologada activa" puede ser 6 meses de calificación. Para cuellos de botella y estratégicos, es un requisito de continuidad de negocio.

5. **G-REC-02/03 — Safety stock calculado y variabilidad** (`safety_stock_units`, `demand_std_dev`): el stock mínimo actual es una estimación manual. La fórmula `Z × σ × √LT` requiere σ para ser válida; sin ella la empresa opera con exceso de stock en componentes X y rotura en componentes Z.

6. **G-COM-01 — MOQ por componente** (`moq`): el SP de EOQ (GAP-13) calcula el lote óptimo teórico pero si MOQ > EOQ, el lote real es MOQ. Sin este dato los resultados del algoritmo son inaplicables.

7. **G-KRA-05 — Single source risk** (`is_single_source`): los componentes con proveedor único mundial son los de mayor riesgo. Sin este flag explícito no hay visibilidad del riesgo concentrado.

8. **G-KRA-02/03 — Supply risk + profit impact scores**: los dos ejes cuantitativos de la matriz Kraljic. Sin puntuaciones numéricas la clasificación es subjetiva e inconsistente entre revisiones.

9. **G-LOG-02 — Shelf life** (`shelf_life_days`): retenes, juntas y componentes con tratamientos superficiales degradan en almacén. Sin fecha de caducidad y política FEFO, el sistema puede usar stock obsoleto en mantenimiento crítico.

10. **G-KRA-06 — Lead de calificación proveedor** (`supplier_qualification_lead_weeks` en `master.suppliers`): define el horizonte mínimo de stock de emergencia ante fallo del proveedor principal. Sin él, el plan de contingencia es indefinido.

---

## 5. Veredicto Consenso

**El modelo actual gestiona la dimensión estática del recambio (qué es, dónde está, cuánto cuesta) pero carece de la dimensión dinámica (cuánto se consume, con qué variabilidad, cuándo se agotará, quién puede suministrarlo si el proveedor falla).**

Los cuatro expertos convergen en tres déficits estructurales:

**Déficit 1 — Matemáticas de stock incorrectas.** El safety stock calculable hoy (`min_stock_level` manual) no está respaldado por datos de variabilidad de demanda ni lead time real por componente. El resultado es stock excesivo en componentes estables y roturas en componentes erráticos. Solución inmediata: añadir `lead_time_days_real`, `demand_std_dev` y persistir `safety_stock_units` calculado.

**Déficit 2 — Ausencia de estrategia de compras diferenciada.** Sin posición Kraljic, dual-sourcing flag y supply risk score, el departamento de Compras trata un muelle Meusburger de 2€ igual que un punzón especial Fibro de 800€ con proveedor único. El coste de esta indiferenciación es alto: exceso de esfuerzo administrativo en rutinarios, exposición a riesgo no gestionado en estratégicos. Solución: G-KRA-01 a G-KRA-06 en V613 o V614.

**Déficit 3 — Datos físicos de almacén inexistentes.** La Caja 18 no puede hacer slotting (asignación óptima de ubicación por rotación y tamaño), no puede gestionar caducidades de elastómeros, y no puede garantizar condiciones de conservación de componentes sensibles. Solución: G-LOG-01 a G-LOG-05 como extensión de `die_components` o tabla satélite `engineering.die_component_logistics`.

**Recomendación de implementación:**
- **V613** (sprint próximo): G-REC-01, G-REC-04, G-KRA-01, G-KRA-04, G-KRA-05, G-COM-01 — todos en `engineering.die_components` y `engineering.component_supplier_alternatives`.
- **V614**: G-REC-02/03, G-KRA-02/03, G-KRA-06, G-COM-02 (tabla `component_price_tiers`).
- **V615**: G-LOG-01 a G-LOG-05, G-COM-03/04/05/06, G-REC-05/06 (kits mantenimiento).

**Prioridad global Bloque B vs Bloque A:** Los gaps de logística-Kraljic son de severidad ALTA pero de implementación más compleja (requieren decisión de política, no solo columnas SQL). Los P0 listados arriba deben ir en la misma migración que los gaps de Bloque A para no crear un estado intermedio incoherente.

---

*Firmado: E1 Recambios · E2 Logística · E3 Compras · E4 Kraljic | Concilio PaverOS 2026-05-31*
*Referencias: Kraljic 1983 HBR "Purchasing must become supply management" · Tersine 1994 "Principles of Inventory and Materials Management" · ISO 28000:2022 · IATF 16949:2016 §8.5.1 · Harris 1913 EOQ · Van Weele 2010 "Purchasing & Supply Chain Management"*
