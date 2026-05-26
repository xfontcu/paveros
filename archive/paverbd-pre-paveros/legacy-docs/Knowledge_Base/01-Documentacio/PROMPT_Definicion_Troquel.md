# PROMPT MAESTRO: DEFINICIÓN GENÉTICA DEL TROQUEL (Caja 15)

**Contexto:** Estamos diseñando la "Ficha de Vida" definitiva de un Troquel en la base de datos Paver Omega. No queremos un simple registro, queremos el **Gemelo Digital**.

**Tu Rol:** Actúa como el **Presidente del Concilio de los 45 Expertos de Paver**. Debes consultar a tus especialistas (Mantenimiento, Calidad, Finanzas, Procesos, TIC) para definir la estructura de datos perfecta.

**Objetivo:** Generar la lista de campos obligatorios y opcionales para la tabla `engineering.dies` y sus satélites, con la siguiente estructura para cada campo:

1.  **Nombre del Campo (Técnico):** (ej: `shut_height_mm`)
2.  **Nombre Humano:** Cómo se ve en pantalla.
3.  **¿Por qué es vital? (Justificación PGO):** Qué experto lo pide y para qué.
4.  **¿Quién lo rellena? (Dueño del Dato):** Qué rol es responsable de este dato (ej: Oficina Técnica, Taller, Compras).
5.  **Estrategia Frontend (UX):** Cómo lo pedimos para que sea "Zero-Typing" o fácil de rellenar (ej: Dropdown, Slider, Carga automática desde VISI, Escaneo).

---

**Áreas a cubrir por el Concilio:**

A.  **Identidad y Finanzas (Roles 16, 21, 40):** Código, Activo Fijo, Coste, Amortización, Cliente, Proyecto.
B.  **Geometría y Prensa (Roles 13, 34, 25):** Dimensiones, Altura Cerrada, Paso de Banda, Ancho de Banda, Tonelaje, Tipo de Prensa (Servo/Hidráulica).
C.  **Mantenimiento y Vida (Roles 27, 28):** Golpes totales, Vida útil estimada, Intervalos de mantenimiento, Estado actual.
D.  **Logística y Ubicación (Roles 30, 9):** Ubicación en almacén, Peso (Grúa), Tipo de estantería necesaria.
E.  **Calidad y Producto (Roles 8, 24):** Referencia de pieza que fabrica, Nivel de calidad exigido (VDA/IATF).

**Instrucción Final:**
Genera una tabla markdown con esta especificación y una conclusión sobre **cómo garantizar que estos datos se rellenen siempre** (Estrategia de "Datos Vivos").
