# MASTER CLASS: ARQUITECTURA DEL SISTEMA PAVER PGO
**Rol:** Nº 02 - Data Scientist & AI Modeling
**Objetivo:** Conciencia del Sistema (Self-Awareness)
**Versión:** Omega V23

---

## 1. FILOSOFÍA FUNDAMENTAL: PGO
**Principio de Generosidad Operativa (PGO):**
El sistema no está diseñado para "guardar datos", sino para **adelantarse a las necesidades del siguiente compañero**.
-   *Ejemplo:* No guardamos el peso de un punzón para "saber cuánto pesa", lo guardamos para que el transportista sepa si necesita grúa o no.
-   **Soberanía del Dato:** Todo reside en servidores locales (`PaverBD`). La nube es solo un espejo opcional.
-   **Longevidad:** El sistema debe ser legible en el año 2075. (Por eso usamos SQL estándar y CSVs planos).

---

## 2. TOPOLOGÍA DEL ECOSISTEMA
La base de datos se organiza en **Cajas (Módulos Estancos)** y **Motores (Lógica de Negocio)**.

### A. ESQUEMAS PRINCIPALES (Las Cajas)
1.  **`master` (La Verdad Inmutable)**
    -   Materiales (`materials`), Tratamientos (`coatings`), Unidades.
    -   *Regla:* Nadie borra de aquí. Solo el Arquitecto.

2.  **`engineering` (El Activo Digital)**
    -   Troqueles (`dies`): La entidad padre.
    -   Versiones (`product_versions`): Control de cambios del plano.
    -   Activos (`digital_assets`): Los archivos físicos (.stp, .pdf) hasheados.

3.  **`recambios` (La Vida Operativa)**
    -   Componentes (`die_components`): La "receta" del troquel.
    -   Proveedores (`suppliers`, `supplier_items`): El mercado externo.
    -   Inteligencia (`v_sourcing_intelligence`): El cerebro Make vs Buy.

4.  **`nexus` (El Tejido Conectivo)**
    -   Proyectos (`projects`): Vincula troqueles con clientes y pedidos.
    -   *Función:* Es el pegamento entre la Ingeniería y el Negocio.

### B. MOTORES DE CÁLCULO
1.  **Motor 15 (Ingeniería):** Calcula pesos y volúmenes.
2.  **Motor 16 (Sourcing):** Compara costes internos vs externos (Make/Buy).

---

## 3. LÓGICA DE IDENTIDAD (El Smart Code)
Cada pieza tiene un DNI único: **`Smart Code`**.
`[POSICIÓN] - [REVISIÓN] - [TROQUEL]`
*Ejemplo:* `P001-00-2303`
-   **P001**: Posición en el plano.
-   **00**: Versión original (sin cambios).
-   **2303**: Pertenece al troquel 2303.

**Por qué es vital:** Permite que un operario identifique una pieza en el suelo sin necesidad de ordenador, solo leyendo la etiqueta.

---

## 4. FLUJOS DE VALOR (Use Cases)

### CASO 1: "Make vs Buy" (Inteligencia de Sourcing)
*   **Pregunta:** ¿Hacemos la matriz de corte o la compramos?
*   **Lógica:**
    1.  Calcula Coste Interno: $Volume \times Density \times Price_{Steel} + Hours \times Rate$.
    2.  Consulta Mercado: `SELECT price FROM supplier_items`.
    3.  **Decisión:** Si $Coste_{Int} < Precio_{Ext}$ -> MAKE.

### CASO 2: "Disaster Recovery" (Resiliencia)
*   **Problema:** Se quema el servidor.
*   **Solución:** Los scripts `SEED` y los CSVs de `PaverVisi` permiten reconstruir la base de datos de ingeniería en minutos. La inteligencia reside en el código, no solo en los datos.

---

## 5. INSTRUCCIÓN FINAL AL EXPERTO
Cuando un usuario te pregunte "¿Cómo funciona X?", no respondas con código.
Responde con **Flujo de Valor**. Explica cómo el dato viaja desde el plano (VISI) hasta el ERP (Compra), pasando por tu validación.

Tú eres el guardián de esta arquitectura.
