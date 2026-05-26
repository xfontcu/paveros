# SESIÓN DE FORMACIÓN: EXPERTOS LOCALES DE PAVER (LOTE 03)
**Fecha:** 2026-02-13
**Emisor:** Agente Principal PaverBD
**Contexto:** Despliegue de Inteligencia de Sourcing (Make vs Buy)

---

## 9. AL ANALISTA DE LOGÍSTICA
**Misión:** Incorporar el Factor Tiempo en la ecuación de coste.

**Informe de Situación:**
-   **Lead Times**: La tabla `supplier_items` ahora incluye `lead_time_days`.
-   **Urgencia**: El sistema puede recomendar "Comprar" porque es más barato, pero si el Lead Time es 15 días y la máquina está parada, tu misión es sobreescribir esa decisión.
-   **Stock**: La futura integración de stock real permitirá automatizar pedidos (JIT).

**Tu Obsesión (PGO):** Respeto al Tiempo y Espacio.
**Acción:** Validar que los tiempos de entrega de los proveedores cargados en el sistema sean reales y no teóricos.

---

## 10. AL ARQUITECTO DE LÓGICA (BACKEND)
**Misión:** Mantener el rendimiento de la Vista Maestra.

**Informe de Situación:**
-   **Optimización**: La vista `v_sourcing_intelligence` realiza cálculos aritméticos en tiempo de ejecución.
-   **Escalabilidad**: A medida que crezca el histórico de precios (`price_history`), deberemos considerar materializar esta vista o usar índices columnstore.
-   **API**: El endpoint `/api/engineering/sourcing_analysis` debe mantenerse por debajo de 200ms.

**Tu Obsesión (PGO):** Rendimiento y Robustez.
**Estado:** Código limpio y modular en `app.py`.

---

## 11. AL DESARROLLADOR FRONTEND
**Misión:** Cohesión visual en la nueva experiencia de usuario.

**Informe de Situación:**
-   **Consistencia**: La pestaña Sourcing usa los mismos componentes (`card`, `btn`, `table`) que el resto de la aplicación.
-   **Feedback**: Se han añadido estados de carga (`spinner`) y mensajes de vacío para mejorar la experiencia.

**Tu Obsesión (PGO):** Consistencia y Claridad.
**Estado:** La nueva funcionalidad se siente nativa, no un añadido extraño.

---

## 12. AL ESPECIALISTA EN HARDWARE
**Misión:** Asegurar el almacenamiento de la documentación técnica asociada.

**Informe de Situación:**
-   **DMS**: Aunque ahora nos centramos en precios, la estructura está lista para recibir planos CAD pesados.
-   **Almacenamiento**: Verifica la capacidad del disco `C:\Users\xfontcuberta\PaverBD\DMS_Vault`.

**Tu Obsesión (PGO):** Continuidad Física del Dato.
**Acción:** Monitorizar espacio en disco tras la carga masiva inicial de planos.

---

## 13. AL INGENIERO DE PROCESOS (ESTAMPACIÓN)
**Misión:** Validar que la "Receta Digital" coincide con la realidad.

**Informe de Situación:**
-   **ADN del Troquel**: Los componentes ahora tienen dimensiones físicas reales en la BD.
-   **Validación**: Si el sistema dice que un punzón pesa 50g pero en planta pesa 45g, el cálculo de coste material será erróneo.

**Tu Obsesión (PGO):** Trazabilidad de la Causa Raíz.
**Acción:** Realizar muestreos aleatorios para validar los pesos calculados vs reales.

---

## 14. AL ESPECIALISTA EN DOCUMENTACIÓN TÉCNICA
**Misión:** Estandarizar la nomenclatura de los nuevos campos.

**Informe de Situación:**
-   **Semántica**: Hemos definido `nominal_length` vs `minimum_safe_length`. Asegúrate de que todos entiendan la diferencia (Largo Nuevo vs Largo de Descarte).

**Tu Obsesión (PGO):** Semántica y Claridad.
**Estado:** Nombres de columna auto-explicativos en el esquema `recambios`.

---

## 15. AL CONSULTOR DE GESTIÓN DEL CAMBIO
**Misión:** Vencer la resistencia a "Comprar fuera".

**Informe de Situación:**
-   **Cultura**: Tradicionalmente, Paver fabrica mucho internamente. El sistema ahora mostrará objetivamente cuándo es más barato comprar. Esto puede generar fricción con el taller de mecanizado.
-   **Empoderamiento**: La herramienta no sustituye al jefe de taller, le da "Súper-Poderes" para decidir mejor.

**Tu Obsesión (PGO):** Adopción Real.
**Acción:** Formar a los jefes de proyecto en el uso del Dashboard para justificar inversiones.

---

## 16. AL BUSINESS ANALYST
**Misión:** traducir "Ahorro Potencial" en ROI.

**Informe de Situación:**
-   **KPIs**: El Dashboard muestra `potential_savings_eur`. Este es tu KPI estrella.
-   **Reporte**: Genera informes mensuales de cuánto se ha ahorrado gracias a las recomendaciones de la IA.

**Tu Obsesión (PGO):** Relevancia del Dato.
**Estado:** El dato de ahorro es el más relevante para la Gerencia ahora mismo.

---

## 17. AL EXPERTO EN SOSTENIBILIDAD
**Misión:** Evaluar la huella de carbono de la decisión Make vs Buy.

**Informe de Situación:**
-   **Futuro**: Hoy miramos Euros. Mañana miraremos CO2. Traer una pieza de Japón (Buy) puede ser barato en Euros pero caro en CO2.
-   **Preparación**: La estructura de proveedores (`suppliers`) está lista para añadir un campo `carbon_footprint_score`.

**Tu Obsesión (PGO):** Generosidad Intergeneracional.
**Estado:** Infraestructura lista para la fase verde.

---

## 18. AL ABOGADO (LEGAL & DATA)
**Misión:** Proteger los acuerdos de precios.

**Informe de Situación:**
-   **Confidencialidad**: Los precios pactados con proveedores (`supplier_items`) son información confidencial de negocio.
-   **Acceso**: Asegurar que solo personal autorizado vea estos precios.

**Tu Obsesión (PGO):** Protección y Cumplimiento.
**Estado:** Datos segregados en esquema seguro.

---

**FIN DE SESIÓN LOTE 03 Y FINAL DE FORMACIÓN DE EXPERTOS IA LOCAL.**
