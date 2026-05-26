========================================================================
ACTA SUPREMA DEL CONCILIO DE EXPERTOS: ARQUITECTURA SSOT (2026-02-23)
========================================================================

Por mandato del Arquitecto de Base de Datos y resolución conjunta de Ingeniería de Datos, Comercial, Calidad y Mantenimiento, queda dictada como Norma Constitucional de PaverBD la siguiente regla de diseño para todos los Motores (Cajas de Datos) de Paver Omega V23:

**PRINCIPIO DE LA ÚNICA FUENTE DE VERDAD (Single Source of Truth - SSoT)**

Queda estrictamente prohibido el diseño de tablas "planas" que dupliquen información residente en otras tablas para facilitar la visualización. El diseño universal a adoptar en todos los módulos de desarrollo futuro será:

1. **Almacenamiento Estricto Desacoplado**: Cada dato nace y vive únicamente en el "Motor" al que pertenece (Ej: `commercial` para Cliente, `engineering` para Pieza, `dbo` para Troquel/GMAO). La conexión entre estos motores se realizará EXCLUSIVAMENTE mediante Foreign Keys fuertes (UUIDs). Si un Cliente cambia su estatus legal, el dato solo se altera en un único lugar del sistema.

2. **Presentación mediante Vistas Maestras**: Para evitar que la UI o los informes interdepartamentales realicen consultas complejas a bajo nivel, la información se amalgama a través de Vistas Maestras (ej. `v_Master_Die_Context`). Esta capa de Software se sitúa sobre el Almacenamiento Estricto y permite recuperar el dato cruzado por transitividad (Troquel -> Pieza -> Cliente) en escasos milisegundos.

**Beneficio a Largo Plazo (Obsesión PGO):**
Protección absoluta frente a la desincronización y obsolescencia de los datos en toda la historia y vida útil de PaverBD durante los próximos 50 años. Al consultar la Orden de Trabajo de una pieza estresada de un cliente concreto de la base en 2040, sabremos qué nombre comercial exacto tenía el cliente el día anterior sin riesgo a haber consultado un registro duplicado o caduco.
