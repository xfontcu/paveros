# 02 - EL GÉNESIS: CREACIÓN DESDE CERO DE PAVER OMEGA V3.2

Este documento es la "memoria de origen" de la base de datos. Explica el proceso técnico y filosófico utilizado en 2026 para pasar de un sistema fragmentado a la Excelencia Molecular.

## 1. El Estado Previo (Entropía V19-V26)

Antes de la V3.2, el sistema PaverBD existía como una serie de parches incrementales (`V19`, `V23 Omega`, `V24`, `V26`). Esta fragmentación generaba:

- Esquemas duplicados (`security` vs `dome_sec`).
- Referencias huérfanas en las Claves Foráneas (FK).
- Inconsistencia en la nomenclatura (Mezcla de español e inglés).

## 2. El Proceso de Consolidación (Cero Parches)

La V3.2 no se creó "copiando y pegando", sino mediante un proceso de **Refactorización Molecular Automatizada**:

### A. Extracción Forense

Se analizaron todos los archivos de la unidad `F:\` y de la carpeta `PaverBD_Obsoleta` (27.501 archivos) para identificar el "ADN" original de la Cúpula V11 (Biometría, Roles, Identity Anchors).

### B. El Compilador de Python (`refactor_sql.py`)

Se desarrolló un motor de transformación que procesa los scripts originales en un orden estricto de dependencias:

1. **Core V24**: Tablas base de Nexus.
2. **Cupula V26**: Estructura de seguridad.
3. **Hybrid Omega**: Lógica de sincronización.
4. **Capa de Resiliencia**: Funciones aditivas de mantenimiento.
5. **ADN Rescatado**: Motores de IA, Telemetría y War Room.

El script de Python aplicó reglas léxicas para:

- Mapear esquemas antiguos a la estructura molecular (`global` -> `caja34_nexus`, `security` -> `dome_sec`, etc.).
- Corregir nombres de columnas divergentes (`identity_uuid` -> `anchor_uuid`).
- Eliminar vistas obsoletas que causaban errores de inyección.

### C. Inyección y Validación Estricta

Cada versión del script unificado (`00_GmaoPaver_v3_Completo.sql`) fue inyectada en un contenedor Docker con **TimescaleDB**. Se utilizó un verificador de integridad (`verify_pg_v3.py`) que audita:

- Existencia de las 41 Cajas y 42 Motores.
- Integridad de las 165 Cajas Foráneas (FK).
- Presencia de 235 índices y funciones PGO.

**Resultado Final:** SCORE 100% EXCELENTE.

## 3. Pilares Constitucionales de la V3.2

- **Immutability Shield**: Un trigger preventivo que prohibe el borrado físico de datos.
- **Molecularidad**: Cada dato pertenece a una caja numerada (0-41) para evitar el acoplamiento caótico.
- **PGO (Generosidad Operativa)**: El sistema no captura datos para "controlar", sino para que el siguiente compañero (humano o IA) tenga éxito en su tarea.

## 4. El "ADN Perdido" Reincorporado

En la fase final de creación, se inyectaron módulos que se consideraban perdidos:

- **Caja 02 Brain**: Donde reside esta misma base de conocimiento.
- **Caja 25 Telemetry**: El latido (Heartbeat) de la planta.
- **Caja 99 Archive**: La promesa de trazabilidad a 50 años mediante JSONB.
