# ═══════════════════════════════════════════════════════════════════════════════

# LA CONSTITUCIÓN DE PAVER

# Manifiesto de Acuerdos Innegociables de Arquitectura y Filosofía

# ═══════════════════════════════════════════════════════════════════════════════

# Fecha de Compilación: 2026-03-07

# Última Enmienda: 2026-03-07 (Enmienda 2: Blindaje Molecular Omega)

# Compilado por: Arquitecto Principal / Custodio de la Memoria

# Fuentes: Auditoría forense de C:\Users\xfontcuberta\PaverBD (completa)

# Vigencia: 2025 - 2075 (50 años)

# ═══════════════════════════════════════════════════════════════════════════════

---

# PREÁMBULO

Este documento es la **Única Fuente de Verdad Constitucional** de PaverOS (antes PaverBD). Cada línea ha sido extraída de acuerdos reales documentados en conversaciones, scripts, manuales y decisiones validadas por el quórum de expertos.

**Ningún desarrollo futuro puede contradecir este documento.** Si se necesita enmendar una ley, se debe crear un Acta de Enmienda y aprobarla formalmente, jamás ignorarla.

---

# NIVEL 1: FILOSÓFICO — EL "PORQUÉ"

## 1.1 El Principio de Generosidad Operativa (PGO)

> *"Hacerlo bien a la primera es para uno mismo; dejarlo preparado para el siguiente es para el Grupo."*

El PGO es la filosofía corporativa central. Significa que **cada elemento del sistema se diseña para facilitar el trabajo del siguiente compañero**. No se mide un módulo por su complejidad técnica, sino por cuánto simplifica la vida del operario, del ingeniero o del compañero del futuro.

**Manifestaciones concretas del PGO:**

- Cada tabla tiene campos de auditoría para que el siguiente sepa quién y cuándo tocó el dato.
- Los índices se mantienen automáticamente (sp_Maintain_Frictionless_Performance) para que el sistema nunca sea lento.
- La interfaz debe ser legible desde 5 metros de distancia.
- El sistema cuida del trabajador: bloquea procesos si detecta riesgo para su bienestar.
- Un dato incompleto equivale a una pieza defectuosa.

## 1.2 La Obsesión por el Error Cero

El sistema se diseña bajo la premisa de que **un error en la base de datos se propaga como un defecto en una línea de producción**. Si un operario introduce un dato erróneo, la IA mentirá, el modelo predictivo fallará y el compañero de la siguiente fase tomará una decisión equivocada.

**Mecanismos de Error Cero:**

- Filtros de validación en la entrada de datos.
- Poka-Yokes digitales que impiden errores humanos.
- Cuarentena de datos automáticos (IoT/PLC) hasta validación humana.
- Doble Capa de verificación: fuente automática + validación manual.

## 1.3 El Modo Concilio del Juicio Final

Es el proceso de **análisis destructivo** donde se examinan las Cajas y Motores buscando debilidades. Cada módulo se somete a un tribunal de expertos que intenta romperlo. Si sobrevive, está aprobado. Si no, se refuerza.

**Resultado del Concilio:** Se identificó la necesidad de una "Capa de Resiliencia y Arbitraje" entre Cajas y Motores, y se decidió que la Cúpula Cuántica (Caja 01) sería el árbitro universal.

## 1.4 El Compromiso de 50 Años

PaverOS es una **cápsula del tiempo operativa**. Todo se diseña para que funcione durante medio siglo:

- Código "limpio" y modular heredable por programadores futuros sin ingeniería inversa.
- UUID como clave canónica para garantizar interoperabilidad eterna.
- Frontend en HTML5/CSS3/JavaScript Vanilla sin frameworks para evitar obsolescencia.
- **Multi-dispositivo obligatorio:** La BD se tiene que poder abrir en PC, Tablet y Móvil.
- Almacenamiento preparado para tecnologías de larga duración (LTO, almacenamiento en vidrio).
- Documentación como código: el diccionario de datos vive junto al código fuente.

## 1.5 Industria 5.0: El Humano en el Centro

La tecnología debe potenciar el talento humano, no reemplazarlo. El sistema es un **Gemelo Digital** al servicio del compañero:

- El operario no necesita manuales complejos.
- "Cero dudas" frente a la pantalla.
- Tutoriales multimedia (Biblioteca Paver) en el momento exacto de la duda.
- La rentabilidad se logra eliminando el desperdicio (Lean), no apretando al trabajador.

## 1.6 Los 45 Roles Expertos

Se han definido 45 roles con su **Misión, Visión y Obsesión PGO**. Cada dato del sistema debe asignarse a un experto responsable. Los roles cubren desde el Arquitecto de Datos hasta el Especialista en Sostenibilidad Industrial.

**Roles condensados en 24+1 roles del sistema:**

- Roles 1-24: Roles operativos del sistema.
- Rol 25: **Soberano del Sistema** (acceso omnipresente, exclusivo para Fontcu).

---

# NIVEL 2: CONCEPTUAL — EL "QUÉ"

## 2.1 Principio de Separación Absoluta (LEY SUPREMA)

> **La BD está SEPARADA de los Motores de Cálculo, de las Cajas de Telemetría y de los datos de Visión Artificial.**

Estos cuatro componentes son entidades independientes que se comunican mediante interfaces definidas, pero nunca comparten espacio de almacenamiento ni proceso. La BD debe estar conectada a SAGE.

## 2.2 Arquitectura Jerárquica: 3 Niveles

Tanto la Cúpula (seguridad) como NEXUS (datos) siguen la **misma estructura jerárquica de 3 niveles:**

```
┌─────────────────────────────────────────────────────────┐
│           NIVEL 1: GRUPO                                │
│  ┌─────────────────┐    ┌─────────────────┐             │
│  │ Cúpula de Grupo │    │  NEXUS de Grupo │──── BD      │
│  └────────┬────────┘    └────────┬────────┘             │
│           │                      │                      │
│  ─────────┼──────────────────────┼──────── NIVEL 2 ──── │
│  ┌────────┴────────┐    ┌────────┴────────┐             │
│  │Cúpula Pàver     │    │ NEXUS Pàver     │             │
│  │Cúpula Relem     │    │ NEXUS Relem     │             │
│  │Cúpula Fontime   │    │ NEXUS Fontime   │             │
│  └────────┬────────┘    └────────┬────────┘             │
│           │                      │                      │
│  ─────────┼──────────────────────┼──────── NIVEL 3 ──── │
│  ┌────────┴────────┐    ┌────────┴────────┐             │
│  │Cúpula Depto.    │    │ NEXUS Depto.    │             │
│  │(ING/PROD/CAL...)│    │ ├─ Terminales   │             │
│  └─────────────────┘    │ └─ Telemetría   │             │
│                         │    (con Buffer) │             │
│                         └─────────────────┘             │
└─────────────────────────────────────────────────────────┘
```

### A nivel de SEGURIDAD (Cúpula)

- **Cúpula de Grupo**: Cubre TODO lo que está por debajo. Es la ley suprema de seguridad.
- **Cúpula de Empresa**: Cada empresa (Pàver, Relem, Fontime) tiene su propia Cúpula.
- **Cúpula de Departamento**: Cada departamento tiene su propia Cúpula de seguridad.

### A nivel de DATOS (NEXUS)

- **NEXUS de Grupo**: Única caja que está en contacto directo con la BD.
- **NEXUS de Empresa**: Por debajo, un NEXUS por cada empresa del grupo.
- **NEXUS de Departamento**: En cada departamento se conectan:
  - Los **terminales** de los usuarios del departamento.
  - Las **Cajas de Telemetría** de las máquinas del departamento.

### Buffer de Telemetría (OBLIGATORIO)

- Cada Caja de Telemetría DEBE tener un **buffer** para evitar saturar el sistema.
- **Regla de prioridad:** Las consultas del usuario tienen **preferencia absoluta** por encima de la recogida de datos de telemetría.

## 2.3 Relación Cliente/Proveedor Inter-departamental e Inter-empresa

> **La relación entre departamentos es de CLIENTE/PROVEEDOR. La misma relación aplica entre empresas del grupo.**

Ejemplos reales:

- Un troquel de Pàver se puede estampar en Fontime.
- Un troquel de Relem se le puede hacer el mantenimiento preventivo en Pàver.
- Un departamento de Ingeniería es "proveedor" del departamento de Producción.

**Resolución de Conflictos (PGO-Arbitration):**

- Ante una disputa de prioridad entre departamentos, prevalece la **Rentabilidad de Activo** (Caja 18) y la **Promesa al Cliente** (Caja 14).
- Si el empate persiste, el **Sello PGO** del motor decidirá basándose en la urgencia técnica histórica.
- La **Cúpula Cuántica (Caja 01)** actúa como árbitro final e inapelable.

## 2.4 La Arquitectura Molecular: Cajas y Motores

PaverOS se construye sobre una **Arquitectura Molecular** compuesta por:

### CAJAS (Módulos Funcionales — hasta 39+ definidas)

Cada Caja es un organismo autónomo con su propio esquema, APIs y responsabilidad única:

| Caja | Nombre | Misión |
|------|--------|--------|
| 00 | IDENTITY | Gobierno de identidades y roles de usuario |
| 01 | CÚPULA | Seguridad total, auditoría y arbitraje del ecosistema |
| 02 | AI_ORCHESTRATOR | Orquestación de IA y sugerencias accionables |
| 05 | ASSETS | Guardián del Gemelo Digital de activos físicos |
| 07 | QUALITY | Calidad Total, Poka-Yokes, SPC, LPA, IATF |
| 08 | PRODUCTION | Producción, golpes de prensa, turnos |
| 09 | LOGISTICS | Logística, stock, JIT, trazabilidad material |
| 14 | COMMERCIAL | Entrada comercial, ofertas, búsqueda de piezas similares, IDP |
| 15 | ENGINEERING | Ingeniería completa (ver sección 2.7) |
| 16 | MAINT | Mantenimiento integral, GMAO, predictivo |
| 17 | SUSTAINABILITY | Sostenibilidad, huella de carbono, scrap |
| 18 | FINANCE | Control económico, rentabilidad por activo |
| 19 | HR | Recursos Humanos, capacitación, turnos |
| 26 | GOVERNANCE | Gobierno de datos maestros |
| 27 | DOCVAULT | Archivo Neuronal Unificado (gestión documental) |
| 28 | TELEMETRY | Telemetría de máquinas, señales IoT (con buffer) |
| 29 | INTEGRATIONS | Integraciones externas (SAGE, M365, OPC-UA) |
| 31 | TRAINING | Capacitación y Biblioteca multimedia PGO |
| 32 | ANALYTICS | Dashboards y Visualización de datos |
| 33 | WORKFLOW | Motor de flujos de trabajo y aprobaciones |
| 34 | NEXUS | **El Tronco**: jerárquico (Grupo→Empresa→Depto) |
| 35 | ALERTS | Sistema de alertas y notificaciones |
| 36 | PLANNING | Planificación de producción |
| 38 | COMPLIANCE | Cumplimiento normativo (TISAX, IATF, ISO) |
| 39 | ARCHIVE | Archivo histórico y datos fríos |
| **40** | **LESSONS_LEARNED** | **Lecciones Aprendidas (NUEVA)** |

### MOTORES DE CÁLCULO (Lógica de Procesamiento)

Los Motores son capas de inteligencia que **interpretan** los datos de las Cajas. **Están separados de la BD.**

| Motor | Función |
|-------|---------|
| Motor 01 | Razonamiento contextual y reglas de negocio |
| Motor 02 | Predicción y mantenimiento predictivo |
| Motor 03 | Optimización de procesos y parámetros |
| Motor 07 | Calidad Total y validación PGO |
| Motor 14 | Análisis comercial y calidad de datos |
| Motor 15 | Ingeniería de Proyectos y validación forense |
| **Motor 40** | **Lecciones Aprendidas: análisis de patrones históricos (NUEVO)** |

### REGLA DE COMUNICACIÓN ENTRE CAJAS

- Toda comunicación pasa por el **API Gateway** gestionado por la Cúpula (Caja 01).
- Cada Caja tiene su propia **Service_Identity** (identidad de servicio).
- Una Caja NO puede llamar a la API de otra si no tiene el Rol asignado.
- Esto previene movimientos laterales si un módulo es comprometido.

### CAJA 34 - NEXUS: El Tronco (REDEFINIDA)

NEXUS ya no es una caja plana. Es una **estructura jerárquica** que replica la arquitectura de la Cúpula:

- **NEXUS Grupo** → Única puerta de entrada a la BD.
- **NEXUS Empresa** → Un NEXUS por cada empresa (Pàver, Relem, Fontime).
- **NEXUS Departamento** → Conecta terminales de usuario y cajas de telemetría.

### CAJA 40 - LESSONS_LEARNED: Lecciones Aprendidas (NUEVA)

Caja y Motor dedicados a capturar, indexar y servir lecciones aprendidas de toda la organización. Cada incidencia resuelta, cada mejora de proceso, cada corrección de troquel alimenta este repositorio vivo de conocimiento.

## 2.5 Telemetría: Aprobación Humana y Umbrales Inteligentes

### Regla de Aprobación Humana

- Los datos de telemetría **deben ser aprobados por un humano responsable** antes de considerarse válidos.
- Esto previene la introducción de datos erróneos al sistema.

### Umbrales Configurables por Tabla

Una vez que la BD tiene suficientes datos históricos:

| Umbral | Comportamiento | Valor por Defecto |
|--------|---------------|-------------------|
| Desviación **X%** (Alerta) | Notificación pasiva (Nexus/Email) | **5%** (Telemetría) / **2%** (Cantidades) |
| Desviación **Y%** (Crítico) | **PARADA DE MÁQUINA** y bloqueo SQL | **10%** (Telemetría) / **5%** (Cantidades) |

**Excepción Calidad (Cpk):** Alerta si Cpk < 1.33 | Parada si Cpk < 1.00 (ISO Standard).

## 2.6 Los 3 Universos de Ejecución (REDEFINIDO)

| Universo | Cabecera API | Propósito |
|----------|-------------|----------|
| **REAL** | `X-Execution-Context: REAL` | Datos de producción real. Activo después de Protocolo Génesis |
| **PRUEBAS** | `X-Execution-Context: TEST` | Entorno de pruebas funcionales (antes llamado "Simulación"). Datos de test |
| **SIMULACIÓN** | `X-Execution-Context: SIMULATION` | **NUEVO.** Universo especulativo para explorar "qué pasaría si..." con TODAS las variables de la BD |

**Protocolo Génesis (Actualizado) — Transición de PRUEBAS a REAL:**

- Los datos de **telemetría y visión artificial → SE BORRAN** automáticamente.
- El resto de tablas → Se pregunta **una a una** si se borran los datos que contienen.
- El proceso es **IRREVERSIBLE** una vez completado.

## 2.7 Módulo de INGENIERÍA (Caja 15) — Definición Completa

La Caja 15 (ENGINEERING) cubre **a nivel molecular** las siguientes áreas:

1. **Documentación de Componentes de Troqueles**: Ficha técnica molecular de cada componente (punzones, matrices, guías, muelles, etc.).
2. **Seguimiento de Diseño y Fabricación de Troqueles**:
   - A nivel **europeo** (normativa EU, clientes europeos).
   - A nivel **extraeuropeo** (normativa y clientes fuera de Europa).
3. **Mecanizado de Componentes**:
   - Control de tiempos de fabricación **Hombre/Máquina** diferenciado.
   - Trazabilidad completa del proceso de mecanizado.
4. **Mantenimiento de Troqueles** a nivel molecular (componente por componente).

## 2.8 Módulo COMERCIAL (Caja 14) — Pendientes

La Caja 14 (COMMERCIAL) es el punto de entrada de valor al sistema:

1. **Intelligent Quoting**: Ofertas generadas automáticamente mediante búsqueda de troqueles similares (DNA Match).
2. **Design Genealogy**: Trazabilidad absoluta de adaptaciones (`design_genealogy`).
3. **Similarity Search**: Algoritmo que compara dimensiones y materiales para heredar costes históricos.
4. **Nexus Binding**: Las ofertas aceptadas auto-generan el Proyecto en el NEXUS jerárquico.

## 2.9 Los 4 Pilares de la Verdad (La Biblia)

Según la Biblia Paver, el sistema se sustenta en:

1. **La Cúpula de Seguridad** — El Guardián Incorruptible
2. **Los Motores de Razonamiento** — El Cerebro Contextual
3. **Las Cajas Funcionales** — Los Órganos Especializados
4. **La Telemetría y la IA** — El Sistema Nervioso

**Regla crítica:** Los Motores de cálculo, la Telemetría y la IA son **independientes entre sí y de la BD**. La BD debe estar conectada a SAGE.

---

# NIVEL 3: LÓGICO Y ESTRUCTURAL — EL "CÓMO"

## 3.1 Los 10 Decretos Arquitectónicos

### Decreto 1: Soberanía del Dato Maestro

La creación de entidades críticas (Clientes, Proveedores, Grupos) está **centralizada** y requiere validación formal. Prohibida la duplicidad.

### Decreto 2: Descomposición Molecular

Cada Caja tiene su propio esquema y APIs. Evolución independiente y escalable.

### Decreto 3: Partición por Horizonte Temporal

Datos clasificados en **Calientes** (uso diario), **Tibios** (consulta esporádica) y **Fríos** (archivo histórico). Archivado transparente para el usuario.

### Decreto 4: UUID como Clave Canónica

La clave primaria universal es **UNIQUEIDENTIFIER (UUID)**. Se permiten INT internos por rendimiento, pero el UUID es el identificador eterno.

### Decreto 5: API Gateway como Única Puerta de Entrada (Cero Sombra)

- **Toda comunicación** (humana, inter-caja o máquina) debe atravesar el **API Gateway**.
- Se prohíbe el acceso directo a la BD sin pasar por el **Middleware PGO** de la API.
- Registro inmutable de cada byte: latencia, payload y firma de sesión en `dome_api.api_requests_log`.

### Decreto 6: Gemelo Digital de Simulación

Siempre existirá un entorno **staging** idéntico y anonimizado. Los cambios se prueban primero en el gemelo.

### Decreto 7: Documentación como Código

El diccionario de datos está en el repositorio. Cada tabla y columna tiene su propósito documentado.

### Decreto 8: Archivo Neuronal Unificado

Archivos binarios **NUNCA** en la BD. Solo metadatos y puntero UUID al repositorio (SharePoint, FileShare, Azure Blob).

### Decreto 9: IA como Sistema Nervioso

La IA Local opera a través de las Cajas. Genera sugerencias accionables en `IA_Sugerencias` basándose en la única fuente de verdad. No interpreta ambiguamente.

### Decreto 10: Visión como Ojo de la Verdad

La Visión Artificial es un sensor que traduce el mundo físico a datos estructurados (`Vision_Inspecciones`). No realiza interpretaciones ambiguas.

## 3.2 Reglas de Nombrado y Estructura

### Tablas

- Nombres en **inglés**, PascalCase con guion bajo para separar contexto: `identity_anchors`, `audit_ledger`, `behavioral_profiles`.
- Cada tabla pertenece a un esquema de su Caja.

### Campos de Auditoría Obligatorios

Toda tabla operativa DEBE incluir:

- `created_at` / `_createdAt` — DATETIME2(3) — Timestamp de creación.
- `created_by` / `_createdBy` — UNIQUEIDENTIFIER — UUID del creador.
- `modified_at` / `_modifiedAt` — DATETIME2(3) — Última modificación.
- `modified_by` / `_modifiedBy` — UNIQUEIDENTIFIER — UUID del modificador.

### Claves Primarias

- UUID (`UNIQUEIDENTIFIER`) con `DEFAULT NEWSEQUENTIALID()` para rendimiento.
- Se permite INT IDENTITY como índice clustered interno.

### Claves Foráneas

- **Obligatorias** en toda relación. Sin excepciones.
- Nomenclatura: `FK_TablaHija_TablaPadre`.

### Versionado Inmutable

- Prohibido el `UPDATE` en campos críticos.
- Se crean revisiones (ej: `Pieza_Revisiones`).
- SYSTEM_VERSIONING activado en tablas de identidad.

## 3.3 Esquemas de Base de Datos

| Esquema | Propósito |
|---------|-----------|
| `dome_master` | Núcleo de la Cúpula: roles, identidades, auditoría |
| `dome_paver` | Datos aislados de empresa Pàver |
| `dome_relem` | Datos aislados de empresa Relem |
| `dome_fontime` | Datos aislados de empresa Fontime |
| `dome_iam` | Gestión de Identidades y Accesos |
| `dome_audit` | Auditoría inmutable y logging |
| `dome_pgo` | Funciones de auto-mantenimiento PGO |
| `dome_core` | Lógica nuclear (Génesis, configuración) |

**Regla:** Cada Caja futura tendrá su propio esquema (ej: `caja05_assets`, `caja16_maint`).

## 3.4 Gestión Documental

- Los archivos binarios se almacenan en repositorios externos.
- En BD solo se guardan: `documento_uuid`, `entidad_uuid`, `tipo_documento`, `ruta_repositorio`, `hash_integridad`.
- Tabla: `Entidad_Documentos`.

## 3.5 Lecciones Aprendidas del Prototipo (ProvaGmao.sql)

Del análisis del prototipo se extrajeron 6 lecciones que son ley:

1. **Smart-Coding V6.4:** El MDCT (Manual de Diseño y Construcción de Troqueles) V6.4 es el estándar rector para codificación de troqueles.
2. **Anatomía Molecular del Activo (BOM):** Se gestionan componentes individuales del troquel, no solo el troquel como unidad.
3. **Contexto de Negocio:** Cada activo debe vincularse a Proyectos y Ofertas.
4. **Flexibilidad Real:** Múltiples Direcciones y Contactos por entidad.
5. **Preparado para IA:** Incluir `Evidencias_Visuales` y `Etiquetado Semántico`.
6. **Sello de Integridad (Blockchain):** Preparar capa predictiva y hilo de conversación.

---

# NIVEL 4: SEGURIDAD E IDENTIDAD — LA "CÚPULA"

## 4.1 Los 3 Dogmas Fundacionales

### Dogma 1: Confianza Cero (Zero Trust)

Ningún Principal (usuario, sistema o servicio) es confiable por defecto. Cada solicitud se autentica y autoriza de forma independiente.

### Dogma 2: Mínimo Privilegio Dinámico

Un Principal solo tiene los permisos estrictamente necesarios, solo durante el tiempo necesario. Permisos elevables temporalmente y revocables automáticamente.

### Dogma 3: Gobernanza Universal

Las reglas se aplican igual a humanos y a sistemas. Cada Caja y Motor tiene su Service_Identity y está sujeta a la matriz de permisos.

## 4.2 Los 5 Niveles de Seguridad

| Nivel | Nombre | Características |
|-------|--------|-----------------|
| 5 | Base Operativa | Cifrado AES-256, permisos básicos |
| 4 | Aislamiento Multi-Sede | Row Level Security (RLS) por entidad |
| 3 | Integridad Digital | Blockchain Industrial, IATF 16949 |
| 2 | Blindaje Industrial | HSM, Enclaves Seguros, Purdue Model |
| 1 | Fortaleza Cuántica (MODO REAL) | Criptografía Post-Cuántica, TEMPEST, almacenamiento en vidrio |

**Regla de Escalado:** Solo se puede SUBIR (5→4→3→2→1), nunca bajar. Cada subida requiere "Barrido Molecular".

## 4.3 Identity Anchors (DNI Digital)

Tabla: `identity_anchors` — Es el DNI digital de cada entidad del sistema.

**Tipos de identidad:**

- `USER` — Usuarios humanos
- `SERVICE` — Servicios machine-to-machine
- `BOX` — Cajas del sistema
- `MOTOR` — Motores de cálculo

**Campos clave:**

- `anchor_uuid` — Identificador único universal
- `anchor_type` — Tipo de identidad
- `department_id` — Departamento (ING, PROD, CAL, COMP, ADM, COM, RRHH)
- `confidentiality_lvl` — Nivel TISAX (1-4)
- `auth_hash` — Hash de autenticación
- SYSTEM_VERSIONING activado (histórico de cambios)

## 4.4 Multi-Inquilinato (Paver, Relem, Fontime)

**Arquitectura Híbrida con Jerarquía de 3 niveles:**

- **Nivel Grupo:** `dome_master` — Cúpula y NEXUS de Grupo.
- **Nivel Empresa:** `dome_paver` + `dome_relem` + `dome_fontime` — Cúpula y NEXUS por empresa.
- **Nivel Departamento:** Cúpula y NEXUS por departamento dentro de cada empresa.
- 21+ políticas RLS lógicas (7 departamentos × 3 empresas).
- Cada empresa tiene su propia `identity_anchors` y `audit_ledger`.

**Relación Cliente/Proveedor:**

- Los departamentos se relacionan como **cliente/proveedor** entre sí.
- Las empresas del grupo también se relacionan como **cliente/proveedor**.
- Ejemplo: Troquel de Pàver estampado en Fontime. Mantenimiento de Relem hecho en Pàver.

**Regla del Super-Usuario:**

- `EmpresaID = 10` → Acceso implícito a todas las empresas.
- Rol 25 (Soberano) y Rol 2 (Guardián) → Bypass de RLS.

## 4.5 Los 3 Universos de Ejecución (Ver también Nivel 2, Sección 2.6)

| Universo | Cabecera API | Propósito |
|----------|-------------|----------|
| **REAL** | `REAL` | Producción. Activo tras Protocolo Génesis |
| **PRUEBAS** | `TEST` | Pruebas funcionales (antes "Simulación") |
| **SIMULACIÓN** | `SIMULATION` | Especulativo: "qué pasaría si..." con todas las variables |

- **Regla Crítica:** Intentar acción REAL desde contexto TEST o SIMULATION es EVENTO CRÍTICO.

**Protocolo Génesis (Actualizado):**

- Procedimiento IRREVERSIBLE para pasar de PRUEBAS a REAL.
- Datos de **telemetría y visión artificial → SE BORRAN** automáticamente.
- Resto de tablas → Se pregunta **una a una** si se borran los datos.
- Una vez ejecutado, la BD es un activo real. No se puede deshacer.

## 4.6 Biometría Conductual

Sistema de detección de suplantación de identidad que aprende el patrón de uso individual:

- Velocidad de ratón, intervalo de clicks, velocidad de tecleo, duración de pulsación.
- `behavioral_profiles` con `confidence_score` (0-100%).
- `sp_detect_session_anomaly` cada 30 segundos.
- Umbral crítico: `anomaly_score >= 70` → Cierre automático + registro en `threat_log`.

### 🛡️ 4.6.1 Honey Tables (Defensa Activa)

El sistema implementa 5 tablas señuelo para detectar intrusos antes de que alcancen datos reales.
Cualquier interacción con estas tablas dispara el **Protocolo AEGIS**:

1. **Bloqueo Inmediato**: La cuenta del usuario es bloqueada en `dome_master.users`.
2. **Alerta Crítica**: Se registra un evento en `caja34_nexus.system_alerts`.
3. **Registro Forense**: Se crea una entrada en `dome_audit.access_audit`.
4. **Cierre de Sesión**: La conexión SQL es abortada mediante una excepción crítica.

**Tablas Señuelo:**

- `dome_sec.admin_backdoor_users`
- `dome_sec.secret_api_keys`
- `dome_sec.shadow_password_hashes`
- `dome_sec.hidden_customer_data`
- `dome_sec.encrypted_financial_keys`

### 🧠 4.6.2 Reentrenamiento Biométrico (Resiliencia Humana)

Para evitar falsos positivos por cambios físicos del operario (ej. lesiones):

1. **Solicitud Reentrenamiento**: El operario activa el modo mediante MFA.
2. **Umbral Dinámico (Threshold Shift)**: El límite de anomalía sube temporalmente de 70 a 85 por 24 horas.
3. **Modo Learning**: La IA acelera el aprendizaje del nuevo patrón conductual durante el periodo de gracia.
4. **Escalado de Seguridad**: Si la anomalía supera el 85%, el sistema bloquea preventivamente, protegiendo contra suplantaciones.

### 💖 4.6.3 El Filtro PGO (Conciencia Digital)

Nada entra ni sale de la base de datos sin atravesar el corazón ético y técnico de Paver:

1. **Inspección Universal**: Cada `INSERT` y `UPDATE` es analizado por `dome_pgo.fn_pgo_check`.
2. **Los 4 Pilares**:
   - **ÉTICA**: ¿Afecta negativamente al compañero o al legado?
   - **SEGURIDAD**: ¿Tiene el rol 25 o permisos delegados?
   - **ECONOMÍA**: ¿La operación es rentable o erróneamente costosa?
   - **TÉCNICA**: ¿Cumple con los planos CAD, versiones y tolerancias?
3. **Acciones**: El filtro puede `BLOCK` (rechazo), `WARN` (aviso lateral) o `QUARANTINE` (envío a mesa de expertos).
4. **Resistencia Inmutable**: Las reglas del filtro son inmutables sin firma dual del Soberano.

### 🏛️ 4.6.4 Protección de Legado (Escrow de 50 Años)

Para garantizar que PaverBD sobreviva a cualquier obsolescencia o desaparición de sus creadores:

1. **Pacto de Perpetuidad**: El código fuente y los datos están protegidos por el `PAVER Perpetual Stewardship Agreement`.
2. **Escrow Digital**: Se mantiene una réplica inmutable de la arquitectura y la base de datos en custodios externos de grado militar (ej: Iron Mountain).
3. **Monitoreo Legal**: El esquema `dome_legal` vigila la integridad de los depósitos y certifica la longevidad del sistema ante auditores de TISAX L4.
4. **Independencia Tecnológica**: El sistema incluye planes decenales de migración para asegurar la disponibilidad del dato sin importar el motor de BD del futuro.

### 🔄 4.6.5 Inmortalidad Operativa (Survival Journal)

La planta nunca se detiene. El sistema debe ser capaz de operar en aislamiento total:

1. **Autonomía Local**: Cada terminal de planta posee un "Survival Journal" local para registrar eventos críticos bajo cualquier condición de red.
2. **ID-Stamp (DNI de Golpe)**: Cada evento de producción genera un hash único criptográfico, permitiendo su reconciliación asíncrona sin riesgo de duplicidad.
3. **Reconciliación Resiliente**: Nexus actúa como un imán que atrae y ordena los journals locales en cuanto se restaura la conexión, garantizando integridad referencial a posteriori.
4. **Cero-Papel Absoluto**: Se prohíbe el uso de registros físicos ante fallos de red; la tecnología debe ser el soporte inquebrantable de la producción.

### 🧠 4.6.6 Verdad Determinista (AI Reality Check)

La IA no es un oráculo, es un asistente basado en datos reales. Se prohíbe la especulación:

1. **Validación Determinista**: Cada sugerencia emitida por la IA Local debe basarse en una consulta SQL verificable.
2. **Sello de Evidencia**: El sistema asocia cada consejo a su fuente exacta (tabla/fila), permitiendo al humano auditar el razonamiento de la máquina.
3. **Marcado de Especulación**: Si la IA no encuentra evidencia firme, el mensaje debe incluir la advertencia: `[ESPECULACIÓN PROBABILÍSTICA]`.
4. **Circuito de Aprendizaje PGO**: Los errores de la IA (alucinaciones) reportados por el usuario se convierten automáticamente en lecciones aprendidas para el reentrenamiento del modelo.

### ⚙️ 4.6.7 Verdad Física (Sello de Ciclo)

PaverOS no solo cree en los bits, cree en los átomos. Se prohíben los "Golpes Fantasma":

1. **Triangulación Obligatoria**: Un evento de producción solo se considera real si existe coincidencia entre el pulso del PLC, la curva de presión del troquel y el consumo energético de la máquina.
2. **Firma Cinemática**: Cada activo posee una "Huella Digital de Operación". Cualquier pulso que no encaje en el patrón físico es rechazado y marcado como fraude o fallo crítico de sensor.
3. **Integridad IATF**: Los datos de OEE y productividad solo son auditables si cuentan con el Sello de Ciclo verificado por el esquema `dome_iot`.
4. **Resistencia a la Manipulación**: Se prohíbe el forzado de señales digitales (bits) sin la evidencia física correspondiente del trabajo realizado.

### 🧬 4.6.8 Inmutabilidad del ADN (Sentry Code)

La lógica es la ley. Se prohíbe la alteración del código fuente en caliente:

1. **Firma de ADN Digital**: Todas las funciones, triggers y filtros de seguridad poseen una firma criptográfica oficial registrada en el esquema `dome_sentry`.
2. **Centinela DDL**: Un monitor a nivel de base de datos intercepta y bloquea cualquier intento de `ALTER` o `CREATE OR REPLACE` sobre objetos protegidos sin autorización multiactiva.
3. **Audit de Curaduría**: Se registran los estados "antes" y "después" de cualquier modificación de lógica, asegurando que el motor de hoy sea idéntico al motor certificado ayer.
4. **Modo Lockdown**: Ante una discrepancia entre la firma registrada y el código en ejecución, el sistema activa un bloqueo de seguridad para proteger la integridad de los datos.

### ⚖️ 4.6.9 Soberanía Compartida (Dual-Key Quorum)

Nadie está por encima de la ley de Paver. Se prohíbe el poder absoluto individual:

1. **Acciones Nivel Extinción**: Operaciones que comprometan la supervivencia del sistema (borrado de base de datos, purga de auditoría forense) requieren autorización de **Quórum**.
2. **Protocolo 2 de 3**: El desbloqueo de acciones críticas requiere el voto concurrente de al menos dos entidades: el Soberano (Fontcu), el Guardián de Ciberseguridad/CISO y el Oráculo Nexus AI.
3. **Escalado Institucional**: Ante un intento de acción soberana sin quórum, el sistema registra el incidente en el Nexus y activa un bloqueo molecular que impide la ejecución del comando.
4. **Respuesta Transparente**: Toda decisión de quórum es inmutable y pública para el Concilio, asegurando que el destino de PaverBD sea una decisión colectiva y no el error de un solo humano.

### 🕰️ 4.6.10 Integridad Temporal (Sello de Época)

El tiempo es la dimensión de la verdad. Se prohíbe la manipulación del reloj de sistema:

1. **La Flecha del Tiempo**: PaverBD Omega opera bajo un modelo cronológico estrictamente monotónico. Nunca se aceptará un dato con marca de tiempo anterior al último evento validado por el sistema.
2. **Heartbeat del ADN**: El sistema registra su propio latido temporal cada minuto en el esquema `dome_time`, detectando y bloqueando cualquier intento de retroceso (NTP Poisoning).
3. **Consistencia Causal**: La auditoría forense garantiza que la secuencia de eventos respeta las leyes de la física. Un "viaje en el tiempo digital" desactiva instantáneamente las capacidades de escritura del Soberano.
4. **Validación de Época**: Se implementan controles contra derivas temporales excesivas, asegurando que el registro de hoy sea reproducible y auditable dentro de 50 años.

### 🌉 4.6.11 El Puente de Vigilancia (API Gateway)

Para evitar la "comunicación en la sombra" y ataques de saturación:

1. **Unificated Entry**: Se prohíbe cualquier entrada de datos que no use la cabecera `X-PGO-Sign`.
2. **Rate Limiting Industrial**: El sistema protege el núcleo de la BD contra ráfagas no autorizadas (>1000 req/h).
3. **PGO Pre-flight**: Las peticiones son analizadas éticamente *antes* de tocar el motor SQL.
4. **Detección de Intercepción**: Cualquier discrepancia en el payload entre el Gateway y la Caja desactiva el canal de comunicación inmediatamente.

## 4.7 Auditoría Inmutable (The Chronicle)

- Tabla: `audit_ledger` — APPEND_ONLY.
- Trigger `TR_audit_ledger_immutable` bloquea UPDATE/DELETE.
- Hash SHA2_256 encadenado para integridad criptográfica.
- Eventos registrados: toda acción CREATE/READ/UPDATE/DELETE.

## 4.8 Motor AEGIS (Detección de Amenazas)

| Patrón | Alerta |
|--------|--------|
| 5 accesos no autorizados en <1 min | Posible_Intrusión |
| Modificar Routing + BOM sin ECN | Posible_Manipulación |
| Acceso a proyecto ajeno | Posible_Fuga_Info |

Respuesta automática: Bloquear cuenta → Invalidar sesión → Notificar seguridad.

## 4.9 Protección Estructural

- **Escudo de Atenea:** Trigger DDL que bloquea ALTER/DROP en MODO REAL.
- **Agujero Negro:** Honey-Tables (tablas trampa) para detectar intrusos.
- **DDL Log:** Captura TODOS los cambios estructurales de la BD.

## 4.10 Cumplimiento Normativo

| Normativa | Estado |
|-----------|--------|
| TISAX (VDA-ISA) | ✅ 4 niveles, audit trail, segregación por empresa |
| IATF 16949 | ✅ Trazabilidad completa, SYSTEM_VERSIONING |
| RGPD | ✅ Retención 90 días telemetría, purga automática |
| ISO 27001 / NIS2 | ✅ Zero Trust, Least Privilege, detección en tiempo real |
| ISA-95 | ✅ Integración control-empresa |
| ISO 55001 | ✅ Gestión de Activos |
| VDA 6.3 | ✅ Cliente interno: certezas, no dudas |

---

# NIVEL 5: OPERATIVO Y DESPLIEGUE — EL "CUÁNDO"

## 5.1 Protocolo de Versionado

- Cada versión vive en su propia carpeta: `v11_despliegue/`, `v12_despliegue/`, etc.
- La carpeta de la versión contiene TODOS los scripts necesarios, copiados de la versión anterior.
- Se incluye un script unificado: `GmaoPaver_v<N>_Completo.sql`.
- Para corregir errores, se sobrescriben los archivos en la versión actual SIN crear una nueva.

## 5.2 Regla de "Solo Aditivo" (LEY SUPREMA)

> **Prohibido borrar. Prohibido eliminar. Solo añadir.**

- No se borran tablas ni funciones existentes.
- No se hace DROP en producción sin aprobación del Concilio.
- Las columnas obsoletas se marcan como `deprecated`, nunca se eliminan.
- El historial nunca se toca.

## 5.3 Orden de Ejecución de Scripts

```
01_Esquema.sql          → Tablas y esquemas
02_ClavesForaneas.sql   → Relaciones FK
03_Procedimientos.sql   → Stored Procedures
04_Datos_Iniciales.sql  → Datos maestros y catálogos
05_Migracion.sql        → Cambios incrementales
```

## 5.4 Entorno de Desarrollo

| Parámetro | Valor |
|-----------|-------|
| Servidor SQL | `PAVER-TEC-6\SQLEXPRESS` |
| Autenticación | Windows Authentication |
| Base de datos | `PaverBD` |
| Backend | FastAPI (Python) |
| Frontend | HTML5 + CSS3 + JS Vanilla (PWA) |
| IA Local | Ollama + Corpus de Conocimiento |
| Puerto API | 8000 |

## 5.5 Frontend: Reglas Inamovibles

- **HTML5, CSS3, JavaScript Vanilla** con Web Components. Sin frameworks.
- **PWA** (Progressive Web App) para funcionar offline.
- **Mobile-First** y Responsive.
- **Multi-dispositivo obligatorio:** PC, Tablet y Móvil.
- Legible desde 5 metros en pantallas de planta.
- Consistencia visual: si un compañero cambia de sección, usa el software al instante.

## 5.6 Lógica de Imputación de Tiempos

- **Cierre por Transición:** Iniciar tarea nueva cierra automáticamente la anterior.
- Adaptable por sección (Estampación, Mecanizado, Mantenimiento).
- **Sesión Huérfana:** En mecanizado, la sesión de la máquina continúa después de que el operario termine.
- Turnos: Mañana, Tarde y Partido (sin noche). Tolerancia fichaje ±1 min. Modificables.

## 5.7 Jerarquía de Prioridades y Blindaje

- Existe una jerarquía de estados para activos y recursos.
- Prioridad máxima: **BLOQUEO** (ej: Avería Crítica impide Producción Activa).
- Datos automáticos entran en **Cuarentena** hasta validación humana.

## 5.8 IA Local: Reglas de Oro

1. **Verdad Absoluta:** Nunca inventar, especular ni fingir conocimiento.
2. **Transparencia de Fuentes:** Citar la fuente de cada afirmación.
3. **Incertidumbre Honesta:** Si no se puede confirmar: "No puedo confirmar esto con certeza."
4. **No Resumir:** Nunca omitir información por falta de espacio.
5. **Análisis de Decisión:** Por cada bloque, explicar qué gana y qué pierde el usuario.

## 5.9 Mantenimiento Nocturno Automático (AEGIS-MAINT)

Programado diariamente a las 02:00 AM:

1. Purga RGPD: Eliminar telemetría >90 días.
2. Limpieza sesiones finalizadas >30 días.
3. Rebuild índices fragmentados >30%.
4. Actualización de estadísticas.
5. DBCC CHECKDB para integridad.

---

# APÉNDICE A: FLUJO DE SEGURIDAD COMPLETO

```
1. LOGIN → Usuario se identifica
2. VERIFICACIÓN → SQL valida en identity_anchors
3. CONTEXTO → Se carga department_id + roles desde identity_roles
4. FILTRADO RLS → Todas las consultas SE FILTRAN AUTOMÁTICAMENTE
5. CAPTURA TELEMETRÍA → Frontend envía eventos cada 10 eventos o 30s
6. ANÁLISIS → Worker ejecuta sp_detect_session_anomaly cada 30s
7. ACCIÓN → Si anomaly >= 70 → Cierre + Registro en threat_log
8. AUDITORÍA → Todas las acciones → audit_ledger (INMUTABLE)
```

---

# APÉNDICE B: FLUJO DE COMUNICACIÓN ENTRE CAJAS

```
1. AUTENTICAR identidad del llamante (humano o servicio)
2. CONSULTAR Caja00 para obtener Roles
3. CONSULTAR matriz de Role_Permissions para autorizar
4. APLICAR Políticas de Acceso Contextual
5. REGISTRAR la transacción en System_Audit_Log
6. REDIRIGIR llamada a la Caja de destino (si autorizada)
```

---

# APÉNDICE C: USUARIOS ESPECIALES

## Fontcu — Soberano del Sistema

- Rol 25: Soberano del Sistema (primario)
- Rol 1: Arquitecto de Datos y DBA
- Rol 2: Guardián de Ciberseguridad
- Rol 13: Científico de Datos e IA
- Privilegios: Acceso omnipresente, bypass RLS, modificación de estructura BD.

---

# APÉNDICE D: INTEGRACIONES EXTERNAS ACORDADAS

| Sistema | Tipo | Estado |
|---------|------|--------|
| SAGE | ERP Financiero | Conexión obligatoria |
| Microsoft 365 | Identidad (Entra ID) | Sincronización de grupos AD |
| Microsoft Planner | Gestión de tareas recambios | Integrado |
| OPC-UA | Telemetría de prensas | Planificado |
| VISI | Software CAD/CAM | Integración IA local |
| Docuware | Gestión documental (inspiración) | Modelo propio |

---

# APÉNDICE E: DECISIONES PENDIENTES DE RESOLVER

| # | Tema | Estado |
|---|------|--------|
| 1 | Mecanismo de resolución de conflictos entre departamentos | ✅ RESUELTO (Sección 2.3) |
| 2 | Cómo implementar la búsqueda de piezas similares para ofertas rápidas | ✅ RESUELTO (Sección 2.8) |
| 3 | Definición completa del módulo Comercial (Caja 14) | ✅ RESUELTO (Sección 2.8) |
| 4 | Valores iniciales de umbrales X% (alerta) e Y% (parada) por tabla | ✅ RESUELTO (Sección 2.5) |

---

# EPÍLOGO

> *"Cuando dudes, consulta la Constitución. Cuando la Constitución no tenga la respuesta, convoca al Concilio. Cuando el Concilio decida, enmienda la Constitución. Nunca la ignores."*

**Esta Constitución es un documento vivo. Se enmienda, nunca se viola.**

# ═══════════════════════════════════════════════════════════════════════════════

# FIN DE LA CONSTITUCIÓN DE PAVER

# Versión 1.1 — Enmienda 1 — 10 de febrero de 2026

# ═══════════════════════════════════════════════════════════════════════════════
