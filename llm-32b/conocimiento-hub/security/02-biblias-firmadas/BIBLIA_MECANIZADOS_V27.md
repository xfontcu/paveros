# BIBLIA DE MECANIZADOS V27: EXCELENCIA "CERO CERO"
## APROBADA y FIRMADA por Concilio 2026-06-02 — Roles 1, 26, 35

Versión: 1.3 (V27 FIRMADA)
Autoría: Concilio de los 47 Expertos (innovaciones V356-V367 + mesh ADR-042)
Estado: APROBADA — todos los gaps cerrados por ADR-042

**Innovaciones V27 incorporadas en este documento:**
- Innovación #1: `work_instruction_version_id` en phase_time_logs (V356)
- Innovación #3: IFC 12 vars (ambient_lux, co2_ppm, vibration_ms2) en phase_time_logs (V365)
- Innovación #4: Energía/CO2 en operator_machine_sessions + ISO 50001 (V248/V363)
- Innovación #5: Trigger trg_ptl_lessons_on_anomaly (duración > 200% estimado) (V366/V376)
- Innovación #6: Vista SPC v_spc_phase_durations (Shewhart x-barra/sigma/UCL/LCL/CV) (V367)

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

<!-- NUEVO V27: Energía e impacto ambiental -->
### Sostenibilidad y Huella de Carbono

- **Tabla `operator_machine_sessions` (V363/V248):** El sistema registra automáticamente `energy_kwh_consumed` (energía consumida en kWh) y `co2_kg_estimated` (CO2 estimado generado) para cada sesión de operador en máquina.
- **Alineación ISO 50001:** Estos datos alimentan los reportes de auditoría energética obligatorios y cálculos de huella de carbono del producto.
- **Obsesión (Rol 10):** "Margen Verde". El Motor HERMES incorpora el coste de carbono en la rentabilidad dinámica; si la OF excede un techo de CO2 estimado, se dispara alerta de revisión de ruta de mecanizado.

---

## 5. CALIDAD FORENSE (LA DICTADURA DEL MICRÓN)

**Expertos Responsables:** Roles 7, 17, 13, 19.

### Procedimiento "Cero Cero"

- **Autocorrección:** Integración de sondas Renishaw. La diferencia entre el teórico (VISI) y el real (Sonda) se inyecta como corrector automático en la máquina.
- **Cierre de OF:** El `Quality_Score` debe ser impecable para permitir que la pieza pase a la sección de Montaje/Ajuste.

### Análisis Destructivo

- *Riesgo:* Desgarre silencioso del husillo de la máquina CNC.
- *Contramedida:* Alarma proactiva del **Motor Predictivo (Caja 16)** al detectar vibraciones anómalas fuera del patrón de éxito.

<!-- NUEVO V27: Monitoreo ambiental integral en máquina -->
### Monitoreo Ambiental Integral (IFC 12 Vars — V365)

- **Tabla `phase_time_logs` (V365):** El sistema captura automáticamente 12 variables ambientales en cada fase de mecanizado:
  - `ambient_lux` (iluminación en lux) — validar visibilidad operador.
  - `co2_ppm` (concentración CO2 en ppm) — alerta si > 1000 ppm (fatiga cognitiva riesgo).
  - `vibration_ms2` (vibración máquina en m/s²) — detección avería por desviación > 2σ histórica.
  - Y 9 vars más de temperatura, humedad, presión, ruido, alineación, desgaste herramienta previstos.

- **Contramedida Forense:** Cualquier desviación de IFC fuera del patrón de éxito genera automáticamente un archivo de diagnóstico (diag_ifc_anomaly_OFID.json) acoplado a la OF para auditoría post-cierre.

---

## 6. OEE REAL Y CICLO DE VIDA DE LA OF (TIEMPOS)

**Expertos Responsables:** Roles 30, 35, 12, 16.

### Procedimiento "Cero Cero"

- **Apertura de OF:** El inicio de la jornada o cambio de referencia exige la activación de una OF.
- **Tiempos de Preparación (Set-up):** Imputación automática a la OF desde su activación hasta el primer "Husillo en Marcha".
- **Tiempos de Fabricación:** Imputación directa al `OF_ID` durante el régimen de corte activo.
- **Desviación de Costing (Rol 16):** El sistema alerta si el coste temporal de la OF supera el ROI previsto en la **Caja 33**.

<!-- NUEVO V27: Trazabilidad de versión de instrucción + Lecciones aprendidas automáticas -->
### Trazabilidad de Versión de Instrucción de Trabajo (V356)

- **Columna `work_instruction_version_id` en `phase_time_logs` (V356):** Cada fase de mecanizado queda ligada al `work_instruction_versions.id` en vigor en ese momento.
- **Auditoría de Cambios:** Si una instrucción se actualiza mid-lote, el sistema registra la versión anterior en las fases ya completadas y valida que las pendientes cumplen con la versión nueva.
- **Obsesión (Rol 35):** "Consistencia Documental". Garantiza que no hay discrepancia entre el diseño seguido y el doc vigente; facilita auditoría de desviaciones.

### Lecciones Aprendidas Automáticas (V366/V376)

- **Trigger `trg_ptl_lessons_on_anomaly` (V366/V376):** Si una OF supera el 200% del tiempo estimado (fase_duracion_real > fase_duracion_estimada * 2.0), el sistema genera automáticamente un registro en la tabla `process_traceability_lessons`:
  - `lesson_generated_at` = fecha/hora del cierre de la fase.
  - `anomaly_type` = 'OVERRUN_DURATION' | otros tipos futuros.
  - `suggested_action` = recomendación IA basada en causa raíz (vibración, HRC anómala, etc.).
  - `status` = 'PENDING_VALIDATION' → espera aprobación del Experto (Rol 35).

- **Beneficio:** Cierre automático del ciclo de mejora sin intervención manual; la BD captura el aprendizaje en el instante de la anomalía.

### Control Estadístico de Procesos (SPC) — v_spc_phase_durations (V367)

- **Vista `v_spc_phase_durations` (V367):** Calcula automáticamente para cada fase de mecanizado (agrupadas por `asset_id`, `work_instruction_id`, `phase_sequence`):
  - **x-barra** (media de duraciones últimas N fases, N=25 por defecto).
  - **sigma** (desviación estándar de N muestras).
  - **UCL** (Upper Control Limit = x-barra + 3*sigma).
  - **LCL** (Lower Control Limit = x-barra - 3*sigma).
  - **CV** (Coeficiente de Variación = sigma / x-barra).

- **Uso:** Dashboard de Rol 35 muestra gráfico Shewhart en tiempo real; detecta desplazamientos de media (causa sistémica) vs. variación pura (ruido).

- **Acción Preventiva:** Si CV > 15% o una fase sale de UCL/LCL, alerta de "Proceso Fuera de Control" → Rol 35 ordena inspección proctiva.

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

**REGISTRADO Y SELLADO EN EL CORAZÓN DE PAVER OMEGA V27.**

---

**NOTA DE EDITOR V27:** Este borrador incorpora 5 innovaciones posteriores a V26 verificadas en commits V356, V363, V365, V366, V376, V367. Requiere validación de Roles 1, 35, 26 antes de cierre.

---

## Actualización 2026-06-01: ADR-036 mesh propagation

**ADR-036** (aceptado 2026-05-30) impacta directamente el dominio de mecanizados. Las máquinas CNC (nodos IoT, Caja 01 supervisión, Caja 27 gateway IoT) son nodos del enjambre. El mecanizado 24/7 lights-out exige que cada caja opere autónomamente y comparta inteligencia colectiva con el resto.

### Puntos clave aplicables a esta Biblia

1. **Topologia mesh bidireccional:** Caja 01, Caja 05, Caja 18 y Caja 27 son nodos mesh. Si Hub cae durante un turno nocturno desatendido, la caja local de mecanizado sigue ejecutando: validación biométrica, verificacion SHA-256 del programa CNC (Sección 2, contramedida), heartbeat IoT (Ley del Latido, Sección 10). La sincronización con Hub se produce al recuperar conectividad (<60s post-reconexión).

2. **Aprendizaje federado Flower / FedProx:** Los corpus de `v_spc_phase_durations` (Innovación #6, V367) y `trg_ptl_lessons_on_anomaly` (Innovación #5, V366) generan patrones locales por activo. Esos patrones se federan al Hub IA (paverbd-experts:7b + paverbd-vision) y se redistribuyen: todas las cajas de mecanizados aprenden de las anomalías de vibración y HRC detectadas en otras cajas, sin compartir raw data de producción (GDPR). El modelo `paverbd-vision` para detección de defectos (Sección 5, sonda Renishaw) se enriquece federadamente.

3. **IoC propagacion <60s:** Las 12 variables IFC (Innovación #3, V365: ambient_lux, co2_ppm, vibration_ms2, etc.) son sensores IoC en la capa física. Un patron de vibracion anómalo o co2_ppm > 1000 ppm detectado en caja-X se publica al mesh: otras cajas con condiciones similares elevan su nivel de alerta preventiva en <30s. El mecanismo de heartbeat 30s (Ley del Latido, Sección 10) garantiza disponibilidad del nodo en el mesh.

4. **TIER 0+1 en todas las cajas de mecanizado:** Cada caja de mecanizado opera con TIER 0 base (experts + vision + security) para ejecutar análisis SPC, validación biométrica del programa CNC y análisis IFC completamente offline. TIER 1 especializada incluye modelos dominio (desgaste herramienta, vibracion, SPC Shewhart). TIER 2 (unified:72b) solo en Hub para análisis cross-empresa.

5. **SLA <60s actualizaciones:** Nueva versión de instruccion de trabajo firmada en Hub (`work_instruction_version_id`, Innovación #1, V356) → cajas de mecanizado reciben la actualización en <60s. La Ley de la Firma de Version (Sección 10, Ley 7) queda así garantizada sin depender de intervención manual: el mesh propaga automáticamente y las máquinas CNC rechazan la versión obsoleta antes del siguiente ciclo.

**Referencias:** ADR-036 · ADR-025 enjambre objetivo · ADR-029 matriz réplica · ADR-030 Hub Sync Service · ADR-031 cert distribution cosign.

---

## Cierre de gaps mesh (ADR-042 — 2026-06-02)

Los 2 gaps mesh de esta Biblia se cierran por referencia a **ADR-042** "Mesh Degraded-Mode + Offline Outbox + Replicación Selectiva". El ADR consolida los patrones canónicos transversales para no duplicarlos en las 3 Biblias V27 (DRY constitucional).

### C-G1 — Ley 3 Vínculo de Calibración en mesh → PATRÓN-3

- **PATRÓN-3 "Cert-Replicated TTL-Ladder"**: `quality.calibration_records` replicada vía AG SÍNCRONO (matriz ADR-029, junto con `quality.control_plans` y `quality.dimensional_measurements`). Ladder operativo:
  - `[0, degraded_threshold_utc)` → modo NORMAL.
  - `[degraded_threshold_utc, next_calibration_due)` → modo **DEGRADED-WARN**: alerta visible, umbral inspección reforzado, piezas tolerancia ≤ IT6 bloqueadas. Resto continúa con vigilancia IFC reforzada.
  - `>= next_calibration_due` → BLOQUEADO. Solo PATRÓN-4 (BTG) permite override.
- **Hub Sync NATS heartbeat de renovación**: topic `paveros.quality.v1.cert.refresh` cada 6 h. Caja pull + cosign verify + hot-swap atómico.
- **Federación deltas** (ADR-036 §C): cada renovación genera `metrology_drift_delta` que viaja por telemetría inversa al Hub. Flower/FedProx agrega → todas las cajas aprenden patrones cross-caja sin compartir datos crudos (GDPR preservado).
- **Default umbral degraded**: 4 h provisional (configurable `dome_core.config.calibration_degraded_window_hours`, ratificación Director pendiente con medición empírica H3).
- **Nota técnica**: la columna en `quality.calibration_records` se llama `next_calibration_due` (V593). El ADR-042 usa conceptualmente "cert_valid_until_utc" pero la INV materializa contra `next_calibration_due`. V662 puede añadir COMPUTED COLUMN alias si Director lo prefiere.
- INV asociada: `INV-MEC-CALIB-CERT-REPLICATED` (V661).

### C-G2 — Ley 4 Break-the-Glass en mesh → PATRÓN-4

- **PATRÓN-4 "BTG mesh-bound single-use cosign+biometric"**: tabla `dome_core.btg_redemption_log` (V661) con payload firmado de 5 campos: `caja_id_emitter`, `caja_id_target`, `nonce_uuid UNIQUE`, `ttl_utc` (máx 15 min), `reason_code IN ('CALIB_EXPIRED','BIOMETRIC_FAIL','HUB_UNREACHABLE','FORENSIC_OVERRIDE')`.
- **Quorum doble obligatorio**: firma biométrica Rol 1 (FIDO2/WebAuthn) + firma cosign HSM Hub. Si Hub no alcanzable, fallback paquete trimestral pre-firmado sneakernet (custodia dual USB + sobre, idéntica ADR-031 cert TDE) — solo activable tras biometría Rol 1 in-situ en caja target.
- **Mesh-bound, no mesh-wide**: la verificación `caja_id_target == caja_local.id` se hace localmente. Mismatch = rechazo + alerta forensic + `ai.audit_anomalies severity='CRITICAL'`.
- **Single-use absoluto**: UNIQUE sobre `nonce_uuid`. Segundo intento = bloqueo caja target + alarma P0 Director.
- **IoC propagation** (ADR-036 §D): cada redención publica evento `paveros.security.v1.btg.redeemed`. ≥2 BTG/30 min en una caja = mesh `AMBER` + re-confirmación Director.
- **Zero-Typing**: operario escanea QR firmado o pulsa botón pre-autorizado emitido por la sesión biométrica Rol 1.
- INV asociada: `INV-MEC-BTG-SINGLE-USE` (V661) — severity=critical, category=security.

**Decisiones operativas pendientes ratificación Director** (ver `F:\PaverOS\GrupoPaver\audits\2026-06-02-concilio-biblias-v27-decisiones-pendientes.md`): D3 (BTG sneakernet trimestral H3 vs H4), D4 (umbral degraded calibración 4 h provisional vs validación empírica).

---

## Firmas del Concilio (2026-06-02)

- **Rol 1 (Arquitecto BD — Normalización y Diccionario de Datos)** firma — (a) el certificado vive como objeto canónico en `quality.calibration_records` con AG síncrono (ADR-029), sin duplicación ni cache improvisado; (b) `dome_core.btg_redemption_log` (V661) modela la excepción Break-the-Glass como entidad de primera clase con FK a `nexus.boxes`, UNIQUE en `nonce_uuid`, audit-chain SHA-256, RLS ADR-005 y filtrado is_demo_data. Diccionario íntegro, 3NF respetado, cero campos huérfanos.
- **Rol 26 (Mecanización CNC — Precisión Micrónica. Cero margen)** firma — (a) el TTL ladder preserva "Estabilidad Térmica" sin sacrificar continuidad: IT6 críticas se bloquean en degraded-warn, resto sigue con control IFC reforzado; (b) Break-the-Glass mesh-bound no permite arranque husillo sin certificado válido salvo nonce single-use firmado Rol 1. Cero ciclo CNC sin trazabilidad cripto verificable.
- **Rol 35 (Mejora Continua y MTM — Economía de Movimientos)** firma — (a) replicación canónica del cert elimina viajes operario hacia Caja 05 para validar manualmente; (b) BTG con QR pre-autorizado mantiene Zero-Typing constitucional; (c) propagación federada `metrology_drift_delta` alimenta `v_spc_phase_durations` (V367) con corpus cross-caja sin movimiento físico de datos crudos.

**Estado final**: APROBADA V27 — todos los gaps cerrados.
**Versión**: 1.3 (V27 FIRMADA)
**Fecha firma**: 2026-06-02
**Firmantes**: Rol 1 · Rol 26 · Rol 35 (Concilio canónico `F:\PaverOS\GrupoPaver\docs\concilio\47_expertos_concilio_canonico.md`).
**ADR vinculante**: ADR-042 (`F:\PaverOS\GrupoPaver\docs\adr\ADR-042-mesh-degraded-mode-offline-outbox.md`).
**Migración pendiente apply**: V661 (`F:\PaverOS\GrupoPaver\core\database\migrations\V661_mesh_offline_outbox_pattern.sql`).
