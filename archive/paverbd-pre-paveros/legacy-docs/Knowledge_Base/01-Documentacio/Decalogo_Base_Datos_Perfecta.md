# DECÁLOGO DE LA BASE DE DATOS PERFECTA (BLOQUE 1/4)

## I. INFRAESTRUCTURA Y LONGEVIDAD (EL GUARDIÁN DE LOS 50 AÑOS)

### 1. Motor Agnóstico y Modularidad Molecular

- **Independencia del Motor**: El diseño debe permitir migrar entre tecnologías SQL o futuras sin pérdida de semántica.
- **Arquitectura de Cajas**: Cada módulo funcional (Cajas 00-39) debe tener su propio esquema y API. Prohibida la interdependiencia directa a nivel de tablas.
- **Separación de Lógica (Motores)**: Los Motores de cálculo deben estar físicamente separados del almacenamiento de datos. La BD almacena verdades; los Motores interpretan contextos.

### 2. Canonicidad del Identificador (UUID v4)

- **UUID como Clave Primaria**: Todas las tablas de negocio deben usar `UNIQUEIDENTIFIER` como PK única y eterna.
- **Índices Secuenciales**: Se permite el uso de `INT IDENTITY` o `NEWSEQUENTIALID()` para optimización de fragmentación, pero el UUID es la referencia canónica para integraciones externas y fusiones de empresas.

### 3. La Regla del "Binario Cero"

- **Almacenamiento Externo**: Prohibido guardar archivos (PDF, CAD, Imágenes) como BLOBs en la base de datos.
- **Punteros Inteligentes**: La BD solo almacena el UUID del documento, metadatos y la ruta al repositorio (SharePoint, Azure Blob, FileShare).

### 4. Aditividad Estrictamente Permanente

- **Prohibición de DROP/DELETE**: El modo de operación es solo aditivo. Se utiliza `is_active` o estados de versión.
- **Depreciación**: Las columnas obsoletas se marcan como `deprecated`, nunca se eliminan.

---

## II. ESTRUCTURA Y ÉTICA PGO (LA CONCIENCIA DEL DATO)

### 5. Bloque Forense Obligatorio ("The Chronicle")

- **Auditoría Inmutable**: Toda tabla operativa DEBE contener campos de auditoría (`created_at`, `created_by`, `modified_at`, `modified_by`).
- **Audit Ledger**: Las acciones críticas deben registrarse en una tabla `audit_ledger` de tipo APPEND_ONLY.

### 6. Aislamiento Multi-Sede (RLS)

- **Seguridad por Diseño**: Uso obligatorio de RLS para aislar datos entre empresas.
- **Acceso Privilegiado**: Los usuarios con privilegios especiales pueden acceder a datos multi-sede bajo supervisión de la Cúpula.

---

## III. INTELIGENCIA Y TELEMETRÍA (EL SISTEMA NERVIOSO)

### 9. Validación Humana (Doble Capa)

- **Cero Verdad Automática**: Ningún dato de telemetría o IA es definitivo hasta ser validado por un humano responsable.

### 12. Contexto de Universos

- **Separación Estricta**: Entornos REAL, TEST y SIMULACIÓN aislados para evitar contaminación de datos de producción.

---

## IV. ECOSISTEMA E INTEGRACIONES (LA RED PAVER)

### 13. Compatibilidad SAGE (Vínculo Contable)

- **Sincronización de Costes**: La BD debe ser compatible con SAGE para asegurar la integridad financiera del Grupo.

### 14. Integración Microsoft 365 (Simbiosis Digital)

- **Planner y SharePoint**: Integración nativa para la gestión de tareas de mantenimiento y almacenamiento de evidencias.
 para asegurar que el código de hace 20 años siga siendo ejecutable.
