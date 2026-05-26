# 01 - ARQUITECTURA MOLECULAR PAVER OMEGA V3.2 (CONSOLIDADA)

Esta es la configuración maestra tras la unificación "Cero Parches" de 2026.

## El Núcleo: 41 Cajas / 42 Motores

El sistema se organiza en esquemas PostgreSQL estrictos:

### 1. Gobernanza e Identidad (Cúpula)

- **`dome_sec`**: Gestión de accesos, roles y el nuevo `threat_log` (ADN V11).
- **`dome_identity`**: Tabla maestra de usuarios y anclajes de identidad (`identity_anchors`).
- **`dome_audit`**: Libro mayor inmutable (`ledger_hash`) y trazabilidad forense.
- **`dome_pgo`**: Motores de mantenimiento del sistema (Vacuum inteligente, Archivador).

### 2. Operaciones (Motores de Negocio)

- **`caja34_nexus`**: El tronco. Contiene `users`, `assets`, `dies` y la lógica de sincronización centralizada.
- **`caja15_engineering`**: Ingeniería de productos, versiones de troqueles y parámetros de prensa.
- **`caja32_production`**: Órdenes de fabricación, captación de tiempos y materiales.
- **`caja16_gmao`**: Mantenimiento, órdenes de trabajo y gestión de activos.
- **`caja17_quality`**: Planes de control, poka-yokes y auditorías LPA.
- **`caja18_logistics`**: Almacén, recambios (`spare_parts`) y trazabilidad de bobinas.
- **`caja14_commercial`**: Clientes, ofertas y catálogo de materiales técnicos.

### 3. ADN Perdido (Motores Aditivos Inyectados)

- **`caja02_ai`**: Cerebro de la IA. Tablas: `expert_personas`, `reasoning_chains`, `knowledge_vectors`.
- **`caja25_telemetry`**: Telemetría avanzada. Tablas: `machine_stress_histogram`, `cell_heartbeat`.
- **`caja16_gmao` (Expansión)**: `operational_friction_logs` (Registro de frustraciones operativas).
- **`dome_sec` / `dome_audit` (Expansión)**: `war_room_events`, `reputation_ledger`.
- **`caja99_archivo_historico`**: Almacenamiento JSONB de larga duración (50 años) para datos fríos.

## Reglas de Integridad Críticas

1. **Escudo de Inmutabilidad**: Prohibición física de `DELETE` en tablas maestras. Solo Soft-Delete permitido.
2. **Naming Convention**: Esquemas en minúsculas (ej: `cajaXX_name`), tablas en inglés minúsculas, columnas descriptivas.
3. **PGO por Diseño**: Cada tabla debe permitir la trazabilidad para que la IA pueda explicar el "por qué" de un dato al siguiente departamento.
