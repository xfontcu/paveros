# BIBLIA DE MECANIZADOS V26: EXCELENCIA "CERO CERO"

Versión: 1.1
Autoría: Concilio de los 45 Expertos
Estado: ACTIVO - INAMOVIBLE

---

## CORAZÓN DEL SISTEMA: LA ORDEN DE FABRICACIÓN (OF)

Para evitar la fragmentación de datos y las enmiendas operativas, el Concilio establece: **NADA EXISTE FUERA DE LA OF.** La Orden de Fabricación es el eje gravitacional que atrae y vincula cada bit de información generado en el taller.

---

## 1. IMPUTACIÓN ATÓMICA Y TRAZABILIDAD (LA OF COMO PADRE)

**Expertos Responsables:** Roles 1, 5, 13, 26.

### Procedimiento "Cero Cero"

- **ID Único:** Ninguna pieza se inicia sin un `AssetID` vinculado.
- **Trazabilidad del Taco:** Obligatoriedad de registrar la dureza real (HRC) y el lote de colada del taco de materia prima antes de la primera viruta.
- **Obsesión (Rol 26):** "Estabilidad Térmica". El sistema valida que el sobre-stock definido en el CSV de VISI es suficiente para absorber las deformaciones del tratamiento térmico.

### Análisis Destructivo

- *Riesgo:* Mezcla accidental de tacos de acero similar (ej: D2 vs 1.2379).
- *Contramedida:* Verificación obligatoria de composición química mediante espectrometría portátil vinculada a la `Caja 05` antes del mecanizado crítico.

---

## 2. AUTOMATIZACIÓN "INPUT ZERO" (VISI CORE)

**Expertos Responsables:** Roles 33, 45.

### Procedimiento "Cero Cero"

- **Cortex_Bridge:** Automatización mediante Python para leer atributos de VISI y asignar estrategias de corte automáticas.
- **Validación de Almacén:** El sistema bloquea el programa si la fresa cargada en el cargador de la máquina no coincide con la vida útil restante registrada en la `Caja 18`.

### Análisis Destructivo

- *Riesgo:* Error en la exportación del archivo *.NC por corrupción de datos.
- *Contramedida:* Checksum (algoritmo SHA-256) generado por el script de Python y verificado por el control numérico antes de iniciar el ciclo.

---

## 3. SEGURIDAD BIOMETRIZADA Y "BIO-FRENAZO"

**Expertos Responsables:** Roles 3, 44, 18.

### Procedimiento "Cero Cero"

- **Token de Vida:** El programa CNC es un "cadáver digital" hasta que un Experto (Rol 26) lo firma mediante biometría geolocalizada.
- **El Frenazo:** Si se detecta un cambio manual de corrector > 0.05mm fuera de protocolo, la `Caja 01` dispara una Alerta Roja y bloquea el flujo administrativo de la Orden de Fabricación.

---

## 4. RENTABILIDAD DINÁMICA (MOTOR HERMES)

**Expertos Responsables:** Roles 33, 10, 21.

### Procedimiento "Cero Cero"

- **Costing en Vivo:** El coste de la pieza fluye en tiempo real. Si el mecanizado se alarga por dureza excesiva del material, el Motor HERMES recalcula el margen financiero de la OF al instante.
- **Monitorización IoT:** Toma de datos de potencia de husillo para detectar desgaste prematuro de herramienta y prever averías.

---

## 5. CALIDAD FORENSE (LA DICTADURA DEL MICRÓN)

**Expertos Responsables:** Roles 7, 17, 13, 19.

### Procedimiento "Cero Cero"

- **Autocorrección:** Integración de sondas Renishaw. La diferencia entre el teórico (VISI) y el real (Sonda) se inyecta como corrector automático en la máquina.
- **Cierre de OF:** El `Quality_Score` debe ser impecable para permitir que la pieza pase a la sección de Montaje/Ajuste.

### Análisis Destructivo

- *Riesgo:* Desgaste silencioso del husillo de la máquina CNC.
- *Contramedida:* Alarma proactiva del **Motor Predictivo (Caja 16)** al detectar vibraciones anómalas fuera del patrón de éxito.

---

## 6. OEE REAL Y CICLO DE VIDA DE LA OF (TIEMPOS)

**Expertos Responsables:** Roles 30, 35, 12, 16.

### Procedimiento "Cero Cero"

- **Apertura de OF:** El inicio de la jornada o cambio de referencia exige la activación de una OF.
- **Tiempos de Preparación (Set-up):** Imputación automática a la OF desde su activación hasta el primer "Husillo en Marcha".
- **Tiempos de Fabricación:** Imputación directa al `OF_ID` durante el régimen de corte activo.
- **Desviación de Costing (Rol 16):** El sistema alerta si el coste temporal de la OF supera el ROI previsto en la **Caja 33**.

---

## 7. INCIDENCIAS VINCULADAS A LA OF

**Expertos Responsables:** Roles 32, 27, 2, 19.

### Procedimiento "Cero Cero"

- **ACR Obligatorio:** Ninguna máquina reinicia tras una parada no programada sin que el operario complete el **Análisis de Causa Raíz (ACR)**.
- **Sugerencia IA (Rol 2):** El sistema analiza los logs del CNC (alarmas de presión, temperatura, vibración) y sugiere la causa más probable al operario para agilizar el registro.

---

## 8. CÉLULAS DE TRABAJO Y GESTIÓN MULTITAREA

**Expertos Responsables:** Roles 30, 35, 16, 9.

### Procedimiento "Cero Cero"

- **Ratio de Saturación:** El sistema permite que un operario esté "vivido" en múltiples activos. La `Caja 33 (Costing)` reparte automáticamente el coste de la mano de obra entre las máquinas activas en ese intervalo temporal.
- **Validación MTM:** El **Rol 35** audita que la carga de trabajo no comprometa la seguridad ni la calidad micrónica de ninguna de las piezas de la célula.

---

## 9. MECANIZADO DESATENDIDO 24/7 (LIGHTS-OUT)

**Expertos Responsables:** Roles 12, 3, 17, 40.

### Procedimiento "Cero Cero"

- **Lanzamiento de Lote:** La firma biométrica inicial valida la estrategia para todo el lote desatendido.
- **Protocolo de Silencio Operativo:** Durante el turno desatendido, la **Caja 01** asume la monitorización total de sensores IoT (vibración, temperatura, humos). Ante cualquier desviación, se ejecuta una parada de emergencia y se notifica al Retén de Mantenimiento mediante la `Caja 35 (Comms)`.

### Análisis Destructivo

- *Riesgo:* Desconexión de red durante el turno nocturno.
- *Contramedida:* Almacenamiento local de logs en el gateway IoT (Caja 27) con sincronización prioritaria al recuperar la conexión y parada preventiva si el "heartbeat" de seguridad se pierde por > 30s.

---

## 10. PROTOCOLO DE RESILIENCIA Y BLINDAJE (ANÁLISIS DE FALLOS)

Para alcanzar el **Error Cero**, la base de datos implementa las siguientes **7 Leyes de Protección** innegociables:

1.  **Ley de la OF Eterna:** Se prohíbe el borrado físico de cualquier OF con sesiones activas. Solo se permite el *Soft-Delete* auditado.
2.  **Ley de la Verdad Física (IoT):** La BD ignorará cualquier dato IoT fuera de los límites de diseño de la máquina, usando el promedio histórico y disparando una alerta de mantenimiento.
3.  **Ley del Vínculo de Calibración:** Los datos de medición solo son válidos si existe un certificado de calibración de sonda vigente (< 24h) en la `Caja 05`.
4.  **Ley del Break-the-Glass:** Ante un fallo total del sistema biométrico, se habilita un código de emergencia de un solo uso autorizado por el Rol 1 (Arquitecto).
5.  **Ley del Latido (Heartbeat):** Si la BD no recibe un pulso del IoT cada 30s, la sesión se cerrará preventivamente para evitar desviaciones de coste por fallo eléctrico.
6.  **Ley de Atomicidad:** Se prohíbe el acceso concurrente masivo a la misma OF; el sistema aplicará bloqueos pesimistas para garantizar la integridad del stock y tiempos.
7.  **Ley de la Firma de Versión:** El programa CNC debe coincidir exactamente con el `VersionID` del diseño aprobado en VISI. Cualquier desincronización bloquea el inicio de ciclo.

---

**SENTENCIA FINAL DEL CONCILIO**

*"La fábrica puede fallar, pero la base de datos debe ser inmortal. La excelencia es nuestra única defensa."*

**REGISTRADO Y SELLADO EN EL CORAZÓN DE PAVER OMEGA V26.**
