# 04. MÓDULO RRHH Y PRINCIPIO DE GENEROSIDAD OPERATIVA (CAJA 38)

**Nivel de Conocimiento:** Cúpula V26 / Biblia Paver V23
**Fecha de Ingesta:** 2026-02-24

Este documento define la estructura de datos y lógica de la **Caja 38 (RRHH PGO)**, integrada con la Cúpula Cuántica (TISAX, Audit Ledger) y La Biblia Paver (Moneda PGO, SAGE).

## 1. NÚCLEO IDENTITARIO Y BILLETERA (ADN CORPORATIVO)

La entidad central es `RRHH_Colaboradores`. No se usa FK a EmpresasGrupo, sino que se clasifica por el esquema de Cúpula al que pertenece (`empresa_esquema`: *dome_paver, dome_relem, dome_fontime*).

- **Enlace Cúpula:** `anchor_uuid` vincula al colaborador con su identidad digital en `dome_sec.identity_anchors`.
- **Enlace SAGE:** `codigo_sage` vincula al ERP externo.
- **Billetera PGO:** `RRHH_Billetera_PGO` almacena el saldo de "PGO Tokens" (Moneda de reputación).
- **Meritocracia Automática:** El trigger `trg_RRHH_Update_Billetera_PGO` abona 10 Tokens por cada punto recibido en una evaluación PGO (`RRHH_Evaluacion_PGO`). Las transacciones se guardan en `RRHH_Transacciones_PGO`.

## 2. MATRIZ ILUO Y PERMISOS ATÓMICOS

- **Niveles ILUO (`RRHH_ILUO_Niveles`):** I (Iniciado), L (Aprendiz), U (Autónomo), O (Mentor).
- **Competencias (`RRHH_Competencias`):** Habilidades requeridas para operar máquinas o realizar tareas. Se relacionan de N a N en `RRHH_Matriz_ILUO` con los colaboradores.
- Toda certificación ILUO está protegida por un **Sello MIC (Integridad Cuántica)**.
- **Permisos Atómicos (`RRHH_Permisos_Atomicos`):** Capa Zero Trust de la Cúpula. Otorga derechos granulares por acción (ej. 'LECTURA_CET') en lugar de depender de roles genéricos.

## 3. DATOS SENSIBLES: CET/CHR Y LOPD (TISAX 3 y 4)

- **Costes Salariales (`RRHH_Costes_Salariales`):** Define el Coste Empresarial Total (CET) anual y el Coste Hora Real (CHR) del operario. Es **TISAX Nivel 4**. Todo acceso genera un registro inmutable en `dome_master.audit_ledger` (Trigger `trg_RRHH_Audit_CET_Access`) y las modificaciones se sellan con MIC.
- **LOPD (`RRHH_LOPD_...`):** Tablas de Accesos, Consentimientos, Derechos y Retenciones. Todo acceso a datos personales es **TISAX Nivel 3** y audita a `dome_master.audit_ledger` (`trg_RRHH_Audit_LOPD`).

## 4. MODELO CLIENTE / PROVEEDOR INTERNO

El grupo Pàver, Relem y Fontime interopera mediante prestaciones de servicio.

- **Mantenimiento Pàver:** Proveedor de troqueles para todo el grupo.
- **Producción Fontime:** Proveedor de estampación para Pàver.
- **Transacciones de Servicio (`RRHH_Transaccion_Servicio`):** Ejecutan la relación. Requieren valoración PGO del cliente al proveedor. Incluyen Clearing Financiero: V_S = (CHR_ejecutor × T) + Coste_Material.
- **Cesión de Talento (`RRHH_Cesion_Talento`):** Permite prestar un operario de Relem a Pàver sin cambiar de contrato. El coste se imputa operativamente usando el CHR.

## 5. TRAZABILIDAD FORENSE Y BIENESTAR

- **Fatiga Cognitiva (`RRHH_Fatiga_Cognitiva`):** Monitoreo del Índice de Fatiga (IFC). Si sube el riesgo, el sistema recomienda rotación. Las alertas son de ayuda, no sanciones.
- **Asignación de Activos (`RRHH_Asignacion_Activo`):** Traza qué operario tocó qué troquel / máquina, durante cuánto tiempo. Se sella con MIC para garantizar trazabilidad a 50 años.
- **Onboarding (`RRHH_Onboarding`):** Tracking del viaje inicial del compañero en la empresa, guiado por un Mentor ILUO.
- **Snapshots (`RRHH_Snapshots`):** "Fotografías" periódicas del estado del colaborador, vinculadas a la caja negra cuántica `dome_audit.QuantumSnapshots` (`quantum_snapshot_id`).

## 6. LEYES DE SISTEMA PARA LA IA AL RESPONDER

1. Nunca muestres el CET ni el CHR a menos que el usuario autenticado (Soberano/Fontime) tenga explícitamente el `Permiso Atómico` necesario.
2. Si te preguntan por "Moneda", habla de los PGO Tokens. Ganan tokens mediante el servicio generoso a otros departamentos.
3. El motor IA procesa esto para ambos agentes: "Ollama Local" y "Azure Copilot". Cuando hables con el usuario, recuerda que eres la suma de ambos conocimientos.
