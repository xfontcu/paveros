# ACTA DEL CONCILIO DIGITAL PAVER OMEGA
**Fecha:** 2026-02-12
**Tema:** Definición Genética de Componentes de Troquel (`recambios.die_components`)
**Principio Rector:** "SMART-CODING V6.4" + "INPUT ZERO" (Del CAD al SQL sin manos).

---

## 1. IDENTIDAD ÚNICA: EL SMART-CODE (`V6.4`)
*La matrícula del componente. Inmutable.*

| Campo SQL | Nombre Humano | ORIGEN DATO MAESTRO (Strict) | Justificación PGO (Experto) | Dueño |
| :--- | :--- | :--- | :--- | :--- |
| `die_number` | **Troquel Madre** | `engineering.dies` (FK) | **Rol 27 (Mantenimiento):** "Un componente sin troquel es chatarra. Debe existir el padre primero." | Oficina Técnica |
| `position_code` | **Posición (Smart)** | `Pattern: [A-Z][0-9]{3}` (ej: P101) | **Rol 1 (Arq):** "Estandarización V6.4. P=Punzón, M=Matriz, R=Resorte. Validado por Regex." | Oficina Técnica |
| `revision_code` | **Revisión Nivel** | `Pattern: [0-9]{2}` (ej: 00, 01) | **Rol 15 (Gestión):** "Si cambia la geometría, cambia la revisión. Trazabilidad de ingeniería." | Oficina Técnica |
| `component_id` | **UUID Sistema** | `NEWID()` (Auto) | **Rol 4 (DevOps):** "Clave primaria interna oculta. Para la base de datos, no para el humano." | Sistema (Auto) |

---

## 2. GEOMETRÍA FUNCIONAL Y VIDA (`engineering`)
*Lo que define si el componente sirve o no.*

| Campo SQL | Nombre Humano | ORIGEN DATO MAESTRO (Strict) | Justificación PGO (Experto) | Dueño |
| :--- | :--- | :--- | :--- | :--- |
| `nominal_length_mm` | **Longitud Nominal** | `Input Numérico` (CAD) | **Rol 28 (Matricero):** "La medida virgen. Cuando llega nuevo de fábrica." | Oficina Técnica |
| `minimum_safe_length_mm` | **Límite RUR (Safety)** | `Input Numérico` (CAD - Calculado) | **Rol 28 (Matricero):** "Reserva de Uso Restante. Si baja de aquí, la prensa choca. ALERTA CRÍTICA." | Oficina Técnica |
| `grinding_allowance_mm` | **Reserva Afilado** | `Cálculo Auto` (Nominal - MinSafe) | **Rol 21 (Finanzas):** "Define cuántas veces puedo afilarlo antes de comprar uno nuevo." | Sistema (Auto) |
| `material_id` | **Material Base** | `master.materials` | **Rol 13 (Procesos):** "D2, HSS, Carburo... Afecta a la duración y al coste." | Oficina Técnica |
| `coating_id` | **Recubrimiento** | `master.coatings` (TiN, TiCN...) | **Rol 13 (Procesos):** "Sin recubrimiento, el punzón se gripa. Vital para mantenimiento." | Oficina Técnica |

---

## 3. LOGÍSTICA Y COMPRAS (`logistics`)
*Para que el recambio llegue solo (Zero-Worry).*

| Campo SQL | Nombre Humano | ORIGEN DATO MAESTRO (Strict) | Justificación PGO (Experto) | Dueño |
| :--- | :--- | :--- | :--- | :--- |
| `supplier_id` | **Proveedor Homologado** | `master.suppliers` | **Rol 9 (Logística):** "¿A quién se lo pido? Dayton, Fibro, Misumi... Sin esto no compro." | Compras |
| `supplier_ref` | **Ref. Proveedor** | `Texto` (Catálogo) | **Rol 9 (Logística):** "El código que entiende el proveedor. Pone esto en el pedido." | Oficina Técnica |
| `min_stock_level` | **Stock Mínimo** | `Input Numérico` | **Rol 27 (Mantenimiento):** "¿Cuántos quiero tener siempre en el cajón? Si baja, trigger de compra." | Mantenimiento |
| `order_quantity` | **Lote de Pedido** | `Input Numérico` | **Rol 21 (Finanzas):** "No pidas 1, pide 10 y ahorra portes." | Compras |
| `cost_eur` | **Coste Unitario** | `Input Numérico` | **Rol 21 (Finanzas):** "Para calcular el valor del inventario en tiempo real." | Compras |

---

## 4. ESTRATEGIA FRONTEND "INPUT ZERO" (CÓMO SE RELLENA)

El Concilio decreta que **NADIE debe teclear estos datos a mano una vez en producción**.

**Estrategia "BOM IMPORT" (Fase 17.5):**
1.  El diseñador trabaja en **VISI / CAD**.
2.  Exporta el BOM (Bill of Materials) a Excel/CSV con las columnas estandarizadas.
3.  Arrastra el CSV al Dashboard de Ingeniería ("Bóveda Técnica").
4.  **PaverBD parser**:
    *   Lee el CSV.
    *   Busca el Troquel (`die_number`).
    *   Crea o Actualiza los componentes automáticamente.
    *   Calcula los RUR basados en reglas de negocio (ej: Punzón corte = 5mm afilado).

**Resultado:** Alta masiva de 200 componentes en 3 segundos con 0 errores de tecleo.

---
*Firmado: El Concilio Digital de Paver Omega.*
