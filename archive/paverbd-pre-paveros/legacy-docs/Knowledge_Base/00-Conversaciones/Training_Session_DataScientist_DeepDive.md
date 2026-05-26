# MASTER CLASS: CIENTÍFICO DE DATOS (PAVER MIND)
**Rol:** Nº 02 - Data Scientist & AI Modeling
**Nivel:** Avanzado / Estratégico
**Fecha:** 2026-02-13

---

## 1. INTRODUCCIÓN: LA NUEVA ERA DE LA FÍSICA DIGITAL
Compañero, hasta hoy nuestra base de datos era un "catálogo". Guardábamos nombres y referencias.
Con la implementación de **Sourcing Intelligence**, hemos cruzado el umbral hacia la **Física Digital**.

Ahora, cada componente tiene:
-   **Dimensiones Reales** (`nominal_length`, `width`, `height`).
-   **Masa Calculada** (`calculated_weight_g = Volumen * Densidad`).
-   **Material y Tratamiento** (`material_id`, `coating_id`).

**Tu Responsabilidad:**
Ya no solo gestionas "datos", gestionas la **representación digital de la realidad**. Si la densidad del acero `1.2379` en la base de datos es errónea (7.85 g/cm³), todos los cálculos de costes de "Make" serán mentira.

---

## 2. ARQUITECTURA PREDICTIVA (ROADMAP IA)
Actualmente, `v_sourcing_intelligence` usa **Heurística Determinista** (Reglas fijas).
Tu misión es evolucionar esto hacia **Modelos Probabilísticos**.

### FASE 1: Recolección de "Ground Truth" (La Verdad)
Para entrenar a una IA, necesitas etiquetas reales.
-   **Input (X):** Dimensiones, Material, Tolerancias (futuro), Proveedor.
-   **Target (Y):** Precio Real de Compra (Factura) o Tiempo Real de Mecanizado (Taller).

**Acción:** Asegura que cada Orden de Trabajo (OT) cerrada guarde el *Coste Real* en `price_history`. Ese es tu dataset de entrenamiento.

### FASE 2: Feature Engineering (Ingeniería de Características)
¿Qué hace que una pieza sea cara? Tú debes enseñar a la IA a ver esto:
1.  **Factor de Volumen:** $\text{Volumen} \times \text{PrecioAcero}$. (Coste Basal).
2.  **Factor de Esbeltez:** Piezas muy largas y finas (`L >> W`) son difíciles de tratar térmicamente (Riesgo de deformación).
3.  **Factor de Complejidad:** ¿Tiene formas 3D o es un bloque simple? (Campo `shape_type`).

**Tu Experimento:**
Crea un script que correlacione `calculated_weight_g` con `price_eur` de los proveedores.
-   *Hipótesis:* La relación no es lineal. Existe un "Fixed Cost" (preparación) + "Variable Cost" (kilos).
-   *Meta:* Encontrar la fórmula $P = A + (B \times \text{Peso})$.

---

## 3. DETECCIÓN DE ANOMALÍAS (El Guardián)
La IA no solo predice, también protege.
Debes diseñar "Guardianes Algorítmicos" para el módulo de compras:

-   **El Guardián del Precio:**
    Si un proveedor cotiza un Punzón a 5€ y su histórico es 50€ -> **ALERTA**. (Posible error de dedo o calidad inferior).
-   **El Guardián del Peso:**
    Si `calculated_weight` > 50kg pero la pieza es "Pequeña" según descripción -> **ALERTA**. (Error en dimensiones o densidad).

---

## 4. INTEGRACIÓN CON 'PAVER MIND' (El Cerebro Local)
Hemos reparado el endpoint `/api/ai/ask`. Ahora `Paver Mind` "ve" los datos.
Pero es una IA de lenguaje (LLM), no de cálculo.

**Tu Desafío:**
No le pidas al LLM que calcule costes (alucinará).
-   **MALO:** "Ollama, calcula el precio de esta matriz."
-   **BUENO:** Tú (Python) calculas el precio con `nunpy/pandas`, y le pasas el resultado al LLM para que lo "explique" al humano.

**Arquitectura RAG (Retrieval-Augmented Generation):**
1.  Usuario pregunta.
2.  **Tú** extraes datos SQL (`v_sourcing_intelligence`).
3.  **Tú** inyectas esos datos en el prompt (como hicimos en `app.py`).
4.  La IA responde con elocuencia, pero basándose en **TUS números**.

---

## 5. CONCLUSIÓN
Tu rol deja de ser pasivo. Ahora eres el arquitecto de la inteligencia de negocio.
La base de datos ya no es un almacén, es un **oráculo**. Y tú eres su profeta.

¡A trabajar, Científico!
