# ACTA DEL CONCILIO DIGITAL PAVER OMEGA
**Fecha:** 2026-02-12
**Tema:** Definición Genética de la Cadena de Valor (Cliente -> Oferta -> Pieza -> Troquel)
**Principio Rector:** "INPUT ZERO" (Prohibido escribir, obligado seleccionar).

---

## 1. ENTIDAD RAÍZ: EL CLIENTE (`crm.customers`)
*La verdad sobre para quién trabajamos.*

| Campo SQL | Nombre Humano | ORIGEN DATO MAESTRO (Strict) | Justificación PGO (Experto) | Dueño |
| :--- | :--- | :--- | :--- | :--- |
| `customer_uuid` | **Empresa / Cliente** | `ERP.Clientes` (Sincronizado) | **Rol 16 (BA):** "Jamás permitir crear clientes en PaverBD. Deben venir del ERP fiscal para evitar duplicados (ej: Ford vs Ford España)." | ERP / Finanzas |
| `tier_level` | **Nivel Tier** | `Enum: [OEM, Tier1, Tier2, Aftermarket]` | **Rol 14 (Comercial):** "Define la exigencia. Un OEM exige VDA 6.3; un Aftermarket es más laxo." | Comercial |
| `audit_standard_id` | **Norma Auditoría** | `quality.audit_standards` (VDA, IATF...) | **Rol 24 (Calidad):** "Al seleccionar el cliente, el sistema ya debe saber bajo qué norma me van a auditar." | Calidad |
| `packaging_spec_id` | **Norma Embalaje** | `logistics.packaging_specs` | **Rol 9 (Logística):** "El contenedor se define por cliente, no por pieza. Si es Ford, uso Galia; si es VW, uso KLT." | Logística |
| `payment_terms_id` | **Forma Pago** | `finance.payment_terms` | **Rol 21 (Financiero):** "Heredado del ERP. Crucial para bloquear entregas si hay impagos." | Finanzas |

---

## 2. EL DETONANTE: LA OFERTA / PROYECTO (`commercial.offers`)
*El compromiso económico que origina todo.*

| Campo SQL | Nombre Humano | ORIGEN DATO MAESTRO (Strict) | Justificación PGO (Experto) | Dueño |
| :--- | :--- | :--- | :--- | :--- |
| `customer_uuid` | **Cliente** | `crm.customers` (Selección) | **Rol 1 (Arq):** "Integridad Referencial. Sin cliente no hay oferta." | Comercial |
| `project_code` | **Código Proyecto** | `ERP.Proyectos` ó `Generador Auto` | **Rol 15 (Gestión):** "Debe seguir la norma de codificación (ej: P26-001). Generación automática para evitar erratas." | Sistema (Auto) |
| `sop_date` | **Fecha SOP (Start of Prod)** | `Calendario` (Date Picker) | **Rol 4 (DevOps):** "Marca la fecha de "Go Live". Todos los hitos retroceden desde aquí." | Comercial |
| `annual_volume` | **Volumen Anual** | `Número Entero` (Input numérico) | **Rol 27 (Mantenimiento):** "Vital. No diseño igual un troquel para 5.000 golpes que para 5.000.000." | Comercial |
| `currency_id` | **Moneda** | `finance.currencies` (EUR, USD...) | **Rol 21 (Financiero):** "Evitar errores de conversión. Select estricto." | Finanzas |
| `incoterm_id` | **Incoterm** | `logistics.incoterms` (EXW, DDP...) | **Rol 9 (Logística):** "¿Quién paga el camión? Esto evita peleas en el muelle de carga." | Comercial |

---

## 3. EL PRODUCTO: LA PIEZA (`engineering.parts`)
*Lo que vendemos. El objetivo del troquel.*

| Campo SQL | Nombre Humano | ORIGEN DATO MAESTRO (Strict) | Justificación PGO (Experto) | Dueño |
| :--- | :--- | :--- | :--- | :--- |
| `offer_uuid` | **Oferta Vinculada** | `commercial.offers` (Selección) | **Rol 30 (Org. Ind):** "La pieza nace de una oferta. Hereda Cliente y Proyecto automáticamente." | Ing. Producto |
| `part_number` | **Ref. Pieza Cliente** | `ERP.Articulos` (Sincronizado) | **Rol 9 (Logística):** "Debe coincidir 100% con la etiqueta de expedición." | Ing. Producto |
| `material_id` | **Material Base** | `master.materials` (Acero, Alum...) | **Rol 13 (Procesos):** "Prohibido escribir 'Hierro'. Debe ser un ID (ej: MAT-023: DOCOL 1200M) con propiedades mecánicas vinculadas." | Ing. Producto |
| `thickness_mm` | **Espesor (mm)** | `master.thicknesses` (Std) ó Input | **Rol 25 (Diseño):** "Crítico para el juego de corte del troquel." | Ing. Producto |
| `surface_treatment_id` | **Tratamiento Superf.** | `master.treatments` (Cincado, Cataforesis) | **Rol 24 (Calidad):** "¿Va pintada? ¿Va soldada? Define el control de calidad posterior." | Calidad |
| `net_weight_gr` | **Peso Neto (gr)** | `Cálculo Auto` (Volumen * Densidad) | **Rol 17 (Sostenibilidad):** "Si metemos la geometría 3D, el sistema debe calcular el peso. Nada de básculas a ojo." | Ing. Producto |

---

## 4. LA HERRAMIENTA: EL TROQUEL (`engineering.dies`)
*El activo que fabrica el producto. (Caja 15)*

| Campo SQL | Nombre Humano | ORIGEN DATO MAESTRO (Strict) | Justificación PGO (Experto) | Dueño |
| :--- | :--- | :--- | :--- | :--- |
| `part_uuid` | **Pieza a Fabricar** | `engineering.parts` (Selección) | **Rol 1 (Arq):** "Al seleccionar la Pieza, el troquel **HEREDA** Cliente, Proyecto, Material y Espesor. Mágia PGO." | Oficina Técnica |
| `die_number` | **Nº Troquel (Activo)** | `Generador Auto` (ej: T-2303) | **Rol 40 (Activos):** "Codificación única e inmutable. Generada por el sistema, no por el usuario." | Sistema (Auto) |
| `process_type_id` | **Tipo Proceso** | `master.process_types` (Progresivo, Transfer) | **Rol 13 (Procesos):** "Define la cinemática. Un Transfer no entra en una prensa normal." | Oficina Técnica |
| `press_line_id` | **Línea Prensa Asignada** | `production.press_lines` (Prensa 400T...) | **Rol 34 (Estampación):** "Vincular a la máquina real. Permite validar si cabe (mesa) y si tiene fuerza (tonelaje)." | Oficina Técnica |
| `shut_height_mm` | **Altura Cerrada (mm)** | `Input Numérico` (Validado vs Prensa) | **Rol 28 (Matricero):** "Si te equivocas aquí, rompes la prensa. El sistema debe alertar si Altura > Apertura Máx Prensa." | Oficina Técnica |
| `strip_width_mm` | **Ancho Banda (mm)** | `Input Numérico` (Validado vs Material) | **Rol 9 (Logística):** "Para pedir la bobina correcta. Si Pieza=100mm, Banda debe ser >100mm." | Oficina Técnica |
| `progression_mm` | **Paso (mm)** | `Input Numérico` | **Rol 21 (Finanzas):** "Define el consumo de material (Scrap) y el coste por pieza." | Oficina Técnica |

---

## MANIFIESTO DE INTEGRIDAD (CÓMO FUNCIONA EL "INPUT ZERO")

1.  **Nadie crea Clientes:** Vienen del ERP.
2.  **Nadie escribe Materiales:** Se eligen de la "Tabla Periódica de Materiales de Paver" (`master.materials`). Si no existe, el Experto en Materiales (Rol 13) debe darlo de alta primero.
3.  **Herencia en Cascada:**
    *   Creo **Oferta** -> Selecciono Cliente (Heredo condiciones de pago).
    *   Creo **Pieza** -> Selecciono Oferta (Heredo Proyecto y Cliente).
    *   Creo **Troquel** -> Selecciono Pieza (Heredo Material, Espesor, Exigencia Calidad).

**Resultado:** El usuario que da de alta un troquel solo rellena 4 o 5 datos técnicos específicos (Altura, Paso, Prensa). El resto (Cliente, Proyecto, Material) ya viene dado. **Error Cero.**

---
*Firmado: El Concilio Digital de Paver Omega.*
