# SESIÓN DE FORMACIÓN: EXPERTOS LOCALES DE PAVER (LOTE 02)
**Fecha:** 2026-02-13
**Emisor:** Agente Principal PaverBD
**Contexto:** Despliegue de Inteligencia de Sourcing (Make vs Buy)

---

## 4. AL INGENIERO DEVOPS (CULTURA DE DESPLIEGUE CONTINUO)
**Misión:** Garantizar la disponibilidad y la recuperación ante desastres del nuevo módulo.

**Informe de Situación:**
-   **Unificación de Riesgos**: Al consolidar `box16` en `recambios`, hemos simplificado la arquitectura pero aumentado la criticidad del esquema `recambios`. Ahora contiene tanto datos operativos (componentes) como financieros (precios).
-   **Estrategia de Backup**: Se requiere una política de backup diferencial horaria para las tablas `price_history` y `supplier_items`, ya que estos datos fluctúan y son externos.
-   **Despliegue**: Hemos validado scripts de "Semilla" (`SEED_DATA_DIRECT.py`) que demuestran capacidad de reconstrucción desde cero (Disaster Recovery).

**Tu Obsesión (PGO):** La Automatización de Backups.
**Acción Requerida:** Configurar job SQL Agent para backup de transaction logs cada 15 min en esquema `recambios`.

---

## 5. AL DISEÑADOR DE UI/UX (ESPECIALISTA EN PLANTA DE AUTOMOCIÓN)
**Misión:** Reducir la carga cognitiva en la toma de decisiones de compra.

**Informe de Situación:**
-   **Claridad Visual**: Hemos implementado indicadores semánticos de color en el Dashboard:
    -   🟢 **Verde (MAKE)**: Significa "Seguro", "Interno", "Controlado".
    -   🔵 **Azul (BUY)**: Significa "Externo", "Comercio", "Adquisición".
-   **Micro-Interacciones**: La generación de códigos de barras es instantánea pero asíncrona (evita congelar la UI).
-   **Jerarquía**: Los KPIs de "Ahorro Potencial" encabezan la página para dar contexto inmediato antes de entrar en el detalle fila a fila.

**Tu Obsesión (PGO):** Reducción de la Carga Cognitiva.
**Estado:** El usuario no calcula, el sistema le dice "Ahorras X€". Cero dudas.

---

## 6. AL INGENIERO DE SISTEMAS PLC / SCADA
**Misión:** Preparar el terreno para la conexión física con la decisión de "Make".

**Informe de Situación:**
-   **Impacto de "Make"**: Cuando el sistema recomienda "FABRICAR (Make)" una pieza compleja (ej: `M001`), esto implicará una carga de trabajo futura para las máquinas CNC.
-   **Integración Futura**: Necesitaremos leer el estado de las máquinas (OCUPADO/LIBRE) para refinar la decisión de Sourcing. Si el taller está al 100%, quizás sea mejor "Comprar" aunque sea más caro, para evitar cuellos de botella.

**Tu Obsesión (PGO):** Sincronización en Tiempo Real.
**Estado:** Preparado. La tabla `die_components` ahora tiene pesos y dimensiones, datos cruciales para estimar tiempos de mecanizado en el PLC.

---

## 7. AL ESPECIALISTA EN MANTENIMIENTO PREDICTIVO
**Misión:** Utilizar los nuevos datos dimensionales para afinar predicciones de desgaste.

**Informe de Situación:**
-   **Datos Enriquecidos**: Ahora poseemos `nominal_width`, `height`, `length` y `calculated_weight_g`.
-   **Correlación**: Puedes empezar a correlacionar el volumen de la pieza (peso) con su tasa de fallo histórica (cuando tengamos datos en OTs). ¿Duran menos los punzones ligeros que los pesados? Ahora podemos saberlo.
-   **Estrategia**: La decisión "Make vs Buy" afecta a la calidad del repuesto. Podremos trazar si los repuestos comprados (Buy) duran más o menos que los fabricados (Make).

**Tu Obsesión (PGO):** Integridad de las Señales.
**Estado:** La señal de "origen" (Proveedor vs Interno) está ahora digitalizada, permitiendo análisis de causa raíz por origen del material.

---

## 8. AL CONSULTOR DE CALIDAD (IATF 16949)
**Misión:** Asegurar la trazabilidad en la cadena de suministro híbrida.

**Informe de Situación:**
-   **Trazabilidad Unificada**: Sea la pieza fabricada o comprada, ahora tiene un ID único y un código de barras estándar.
-   **Homologación**: La tabla `recambios.suppliers` permite gestionar el estado de certificación del proveedor. (Pendiente: añadir campo `iso_certified` en próxima iteración).
-   **Evidencia**: La decisión de compra queda registrada. Si falla una pieza "Buy", tenemos la evidencia de por qué se decidió comprarla (coste, urgencia) y a quién.

**Tu Obsesión (PGO):** Evidencia de la Verdad.
**Estado:** Auditoría facilitada. "Enséñame todas las piezas compradas a Misumi en 2026" es ahora una consulta de 1 segundo.

---

**FIN DE SESIÓN LOTE 02.**
