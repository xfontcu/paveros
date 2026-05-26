# Diccionario de Esquema - Cúpula Cuántica PaverBD
**Actualizado:** 2026-02-09
**Versión:** 1.0 - Sistema de Seguridad Completo

---

## RESUMEN EJECUTIVO

La **Cúpula Cuántica** es el sistema de seguridad de PaverBD, implementando Zero Trust, biometría conductual y cumplimiento normativo (TISAX, IATF, RGPD, ISO 27001).

**Arquitectura:** 4 esquemas físicos + 21 políticas RLS lógicas
**Componentes:** 22 tablas, 6 procedimientos, 3 políticas RLS activas, 1 vista

---

## ESQUEMAS Y TABLAS

### ESQUEMA: dome_master (Cúpula Maestra)

**Propósito:** Repositorio central de identidades, roles, políticas y auditoría

#### Tabla: roles_catalog
**Descripción:** Catálogo de 25 roles del sistema

| Campo | Tipo | Descripción |
|-------|------|-------------|
| role_id | TINYINT PK | ID único (1-25) |
| role_name | NVARCHAR(100) | Nombre del rol |
| role_section | NVARCHAR(50) | Sección organizacional |
| scope | NVARCHAR(50) | Ámbito de actuación |
| mission | NVARCHAR(MAX) | Misión del rol |
| obsession_pgo | NVARCHAR(MAX) | Obsesión PGO del rol |
| is_active | BIT | Estado activo |

**Rol especial:** Rol 25 "Soberano del Sistema" con acceso omnipresente

#### Tabla: identity_anchors
**Descripción:** DNI digital de usuarios, servicios, cajas y motores

| Campo | Tipo | Descripción |
|-------|------|-------------|
| anchor_uuid | UNIQUEIDENTIFIER PK | UUID único |
| anchor_type | NVARCHAR(20) | USER/SERVICE/BOX/MOTOR |
| display_name | NVARCHAR(200) | Nombre visible |
| department_id | NVARCHAR(10) | Departamento (ING/PROD/CAL/etc) |
| role_id | TINYINT FK | Rol principal (OBSOLETO: usar identity_roles) |
| confidentiality_lvl | TINYINT | Nivel TISAX (1-4) |
| auth_hash | VARBINARY(256) | Hash de autenticación |
| is_active | BIT | Estado activo |
| is_locked | BIT | Bloqueado por intentos fallidos |
| failed_attempts | INT | Intentos fallidos |
| last_auth_at | DATETIME2(3) | Última autenticación |

**Features:** SYSTEM_VERSIONING con `PERIOD FOR SYSTEM_TIME`

#### Tabla: identity_roles (NUEVO - Multi-rol)
**Descripción:** Relación muchos-a-muchos entre usuarios y roles

| Campo | Tipo | Descripción |
|-------|------|-------------|
| assignment_uuid | UNIQUEIDENTIFIER PK | UUID asignación |
| anchor_uuid | UNIQUEIDENTIFIER FK | Usuario |
| role_id | TINYINT FK | Rol asignado |
| is_primary | BIT | TRUE si es rol principal |
| assigned_at | DATETIME2(3) | Fecha asignación |
| assigned_by | UNIQUEIDENTIFIER | Quién lo asignó |

#### Tabla: behavioral_profiles (NUEVO - Biometría)
**Descripción:** Perfiles biométricos conductuales para detectar suplantación

| Campo | Tipo | Descripción |
|-------|------|-------------|
| profile_uuid | UNIQUEIDENTIFIER PK | UUID perfil |
| anchor_uuid | UNIQUEIDENTIFIER FK | Usuario |
| avg_mouse_speed | DECIMAL(10,2) | Velocidad ratón (px/s) |
| avg_click_interval | INT | Intervalo clicks (ms) |
| avg_typing_speed | DECIMAL(10,2) | Palabras por minuto |
| avg_key_hold_time | INT | Tiempo pulsación (ms) |
| avg_session_duration | INT | Duración sesión (min) |
| samples_collected | INT | Sesiones analizadas |
| confidence_score | DECIMAL(5,2) | Confianza (0-100%) |

**Algoritmo:** Promedio ponderado de sesiones. Confidence = MIN(samples*10, 100)

#### Tabla: user_telemetry (NUEVO - Eventos)
**Descripción:** Captura en tiempo real de eventos de ratón/teclado

| Campo | Tipo | Descripción |
|-------|------|-------------|
| event_uuid | UNIQUEIDENTIFIER PK | UUID evento |
| anchor_uuid | UNIQUEIDENTIFIER FK | Usuario |
| session_uuid | UNIQUEIDENTIFIER | Sesión |
| event_type | NVARCHAR(20) | MOUSE_MOVE/CLICK/KEYPRESS |
| event_timestamp | DATETIME2(7) | Timestamp preciso |
| mouse_speed | DECIMAL(10,2) | Velocidad (px/s) |
| key_hold_duration | INT | Duración pulsación (ms) |

**Retención:** 90 días (purga RGPD automática vía AEGIS-MAINT)

#### Tabla: user_sessions (NUEVO - Análisis)
**Descripción:** Sesiones con análisis de anomalías

| Campo | Tipo | Descripción |
|-------|------|-------------|
| session_uuid | UNIQUEIDENTIFIER PK | UUID sesión |
| anchor_uuid | UNIQUEIDENTIFIER FK | Usuario |
| session_start | DATETIME2(7) | Inicio |
| session_end | DATETIME2(7) | Fin |
| anomaly_score | DECIMAL(5,2) | Puntuación anomalía (0-100) |
| was_terminated | BIT | TRUE si cerrada por anomalía |
| mouse_anomaly | BIT | Bandera anomalía ratón |
| keyboard_anomaly | BIT | Bandera anomalía teclado |

**Umbral crítico:** anomaly_score >= 70 → Cierre automático + registro en threat_log

#### Tabla: audit_ledger
**Descripción:** Registro inmutable de auditoría (append-only)

| Campo | Tipo | Descripción |
|-------|------|-------------|
| ledger_id | INT IDENTITY PK | ID secuencial |
| actor_uuid | UNIQUEIDENTIFIER | Quién ejecutó la acción |
| action_type | NVARCHAR(50) | CREATE/READ/UPDATE/DELETE |
| target_object | NVARCHAR(200) | Objeto afectado |
| was_successful | BIT | Resultado |
| recorded_at | DATETIME2(3) | Timestamp |
| integrity_hash | VARBINARY(32) | SHA2_256 del registro anterior |

**Protección:** Trigger `TR_audit_ledger_immutable` bloquea UPDATE/DELETE

#### Tabla: threat_log
**Descripción:** Registro de amenazas y accesos no autorizados

| Campo | Tipo | Descripción |
|-------|------|-------------|
| threat_id | INT IDENTITY PK | ID amenaza |
| source_ip | NVARCHAR(45) | IP origen |
| threat_type | NVARCHAR(50) | IDENTITY_SPOOFING/SQL_INJECTION/etc |
| severity_level | TINYINT | 1-4 (4=crítico) |
| was_blocked | BIT | TRUE si bloqueado |
| response_action | NVARCHAR(100) | SESSION_TERMINATED/IP_BANNED/etc |

#### Tabla: ddl_propagation_queue (NUEVO - Motor Propagación)
**Descripción:** Cola de comandos DDL para sincronizar esquemas

| Campo | Tipo | Descripción |
|-------|------|-------------|
| queue_id | INT IDENTITY PK | ID cola |
| ddl_command | NVARCHAR(MAX) | Comando SQL |
| command_type | NVARCHAR(50) | CREATE/ALTER/DROP |
| target_schemas | NVARCHAR(200) | Empresas destino |
| is_processed | BIT | Procesado |
| is_dangerous | BIT | TRUE si es DROP |

**Uso:** Cambios en dome_master se propagan automáticamente a empresas

#### Tabla: aegis_maint_log (NUEVO - Motor Mantenimiento)
**Descripción:** Log de tareas de mantenimiento nocturno

| Campo | Tipo | Descripción |
|-------|------|-------------|
| log_id | INT IDENTITY PK | ID log |
| task_name | NVARCHAR(100) | Nombre tarea |
| started_at | DATETIME2(3) | Inicio |
| completed_at | DATETIME2(3) | Fin |
| status | NVARCHAR(20) | SUCCESS/FAILED/SKIPPED |
| rows_affected | BIGINT | Registros afectados |

---

### ESQUEMAS: dome_paver, dome_relem, dome_fontime

**Propósito:** Aislamiento físico de datos por empresa (TISAX)

**Tablas replicadas:**
- `identity_anchors` (con SYSTEM_VERSIONING)
- `audit_ledger` (con hash de integridad)

**Políticas RLS aplicadas:**
- Filtro automático por `department_id`
- Excepciones: Rol 25 (Soberano) y Rol 2 (Guardián) ven TODO

---

## PROCEDIMIENTOS ALMACENADOS

### sp_update_behavioral_profile
**Esquema:** dome_master
**Propósito:** Actualizar perfil biométrico tras finalizar sesión

**Parámetros:**
- `@anchor_uuid`: Usuario
- `@session_uuid`: Sesión a analizar

**Lógica:**
1. Calcula métricas de la sesión (velocidad ratón, tecleo, etc)
2. Actualiza perfil con promedio ponderado
3. Incrementa `confidence_score` (max 100%)

**Llamada recomendada:** Al finalizar sesión o cada 10 minutos

### sp_detect_session_anomaly
**Esquema:** dome_master
**Propósito:** Detectar anomalías en sesión activa

**Parámetros:**
- `@session_uuid`: Sesión actual
- `@anchor_uuid`: Usuario
- `@anomaly_score OUTPUT`: Puntuación resultante
- `@should_terminate OUTPUT`: TRUE si debe cerrarse

**Lógica:**
1. Compara métricas actuales vs perfil histórico
2. Calcula desviación porcentual (ratón, teclado)
3. Pondera por `confidence_score` del perfil
4. Si anomaly >= 70: registra en threat_log y retorna should_terminate=TRUE

**Llamada recomendada:** Cada 30 segundos desde frontend

### sp_propagate_ddl
**Esquema:** dome_master
**Propósito:** Propagar cambio DDL a empresas

**Parámetros:**
- `@ddl_command`: Comando SQL
- `@command_type`: CREATE/ALTER/DROP
- `@submitted_by`: UUID del usuario

**Comportamiento:**
- Comandos seguros: Ejecución inmediata
- Comandos peligrosos (DROP): Requiere aprobación manual

### sp_execute_ddl_queue
**Esquema:** dome_master
**Propósito:** Ejecutar comando DDL en cola

**Parámetros:**
- `@queue_id`: ID de la cola

**Lógica:**
1. Reemplaza "dome_master" por "dome_paver/relem/fontime"
2. Ejecuta en las 3 empresas
3. Marca como procesado o registra error

### sp_aegis_nightly_maintenance
**Esquema:** dome_master
**Propósito:** Mantenimiento nocturno automático

**Tareas:**
1. **Purga RGPD:** Elimina telemetría >90 días
2. **Limpieza sesiones:** Elimina sesiones finalizadas >30 días
3. **Rebuild índices:** Reconstruye índices fragmentados >30%
4. **Actualización estadísticas:** sp_updatestats
5. **Verificación integridad:** DBCC CHECKDB

**Programación:** Diariamente a las 02:00 AM vía SQL Agent

---

## POLÍTICAS RLS (Row-Level Security)

### Función: fn_rls_paver_department
**Esquema:** dome_paver
**Propósito:** Filtrar identity_anchors por departamento

**Lógica:**
```sql
WHERE 
    -- El usuario pertenece al departamento
    @department_id = (SELECT department_id FROM identity_anchors WHERE display_name = USER_NAME())
    OR
    -- Usuario tiene rol Soberano (25) o Guardián (2)
    EXISTS (SELECT 1 WHERE role_id IN (25, 2))
```

**Políticas activas:**
- `rls_policy_paver_identity` en `dome_paver.identity_anchors`
- `rls_policy_relem_identity` en `dome_relem.identity_anchors`
- `rls_policy_fontime_identity` en `dome_fontime.identity_anchors`

**Resultado:** 21 permisos lógicos (7 departamentos x 3 empresas) con 3 políticas SQL

---

## VISTA: v_user_security_dashboard

**Esquema:** dome_master
**Propósito:** Dashboard consolidado de seguridad

**Columnas:**
- `display_name`: Nombre usuario
- `behavioral_confidence`: Confianza perfil biométrico
- `training_sessions`: Sesiones de entrenamiento
- `total_sessions`: Total sesiones
- `anomalous_sessions`: Sesiones con anomaly_score >50
- `terminated_sessions`: Sesiones cerradas automáticamente
- `last_login`: Último acceso

**Uso:** Frontend de administración

---

## DEPARTAMENTOS DEL SISTEMA

| Código | Nombre | Descripción |
|--------|--------|-------------|
| ING | Ingeniería | Diseño de troqueles, desarrollo de producto |
| PROD | Producción | Operación de prensas, estampación |
| CAL | Calidad | Control de calidad, LPA, auditorías |
| COMP | Compras | Gestión de proveedores, materiales |
| ADM | Administración | Finanzas, contabilidad |
| COM | Comercial | Ventas, gestión de clientes |
| RRHH | Recursos Humanos | Gestión de personal |

---

## EMPRESAS DEL GRUPO PAVER

| Código | Nombre | Esquema BD |
|--------|--------|------------|
| PAVER | Pàver | dome_paver |
| RELEM | Relem | dome_relem |
| FONTIME | Fontime | dome_fontime |

---

## CUMPLIMIENTO NORMATIVO

### TISAX (VDA-ISA)
- ✅ 4 niveles de confidencialidad (`confidentiality_lvl`)
- ✅ Audit trail inmutable (`audit_ledger`)
- ✅ Segregación de datos por empresa (esquemas físicos)

### IATF 16949
- ✅ Trazabilidad completa (`SYSTEM_VERSIONING`)
- ✅ Identificación única (`anchor_uuid`)

### RGPD
- ✅ Retención de datos (90 días telemetría)
- ✅ Purga automática (AEGIS-MAINT)
- ✅ Estructura para derecho al olvido

### ISO 27001 / NIS2
- ✅ Zero Trust architecture
- ✅ Least Privilege (RLS)
- ✅ Detección de amenazas en tiempo real
- ✅ Respuesta automática

---

## USUARIOS ESPECIALES

### Fontcu - Soberano del Sistema
**UUID:** (generado automáticamente)
**Roles:**
- 25: Soberano del Sistema (primario)
- 1: Arquitecto de Datos y DBA
- 2: Guardián de Ciberseguridad
- 13: Científico de Datos e IA

**Privilegios:**
- Acceso omnipresente (bypass RLS)
- Puede modificar estructura de BD
- Puede crear/modificar roles
- Acceso total al audit_ledger

---

## FLUJO DE SEGURIDAD

1. **Login:** Usuario se identifica
2. **Verificación:** SQL valida en `identity_anchors`
3. **Contexto:** Se carga `department_id` y roles desde `identity_roles`
4. **Filtrado RLS:** Todas las consultas SE FILTRAN AUTOMÁTICAMENTE
5. **Captura Telemetría:** Frontend envía eventos cada 10 eventos o 30s
6. **Análisis:** Worker ejecuta `sp_detect_session_anomaly` cada 30s
7. **Acción:** Si anomaly >= 70 → Cierre + Registro en `threat_log`
8. **Auditoría:** Todas las acciones → `audit_ledger` (inmutable)

---

**Fin del diccionario de esquema**
