---
type: knowledge_base
category: recambios
subcategory: grietas_y_mejoras
quality_score: 5
human_validated: pending
date: 2026-05-16
related: [[README]], [[00_inventario_paverbd_actual]], [[05_patrones_heredables]]
---

# Grietas detectadas + Mejoras propuestas para PaverOS

## Fuente

`F:/PaverBD/production/docs/legacy/Knowledge_Base/01-Documentacio/Analisis_Destructivo/Fase_02_Recambios_Troqueles.txt`

Análisis Destructivo de la **Caja 16 (Recambios)** por el Concilio 45 expertos, 17-feb-2026.

## 11 Críticas estructurales + Refuerzos propuestos

### Roles Técnicos

#### #1 — Rol 26 (Mecanización): Smart-Code no refleja Estado Físico tras afilado
> *"Si decrementamos la longitud de un punzón, el código original sigue siendo el mismo pero la pieza físicamente ha cambiado. El LOTE no es suficiente para reflejar el 'Estado Físico' tras rectificado."*

**Mejora PaverOS**:
- Añadir `grinding_offset_mm` en `engineering.component_instances`
- Añadir `current_length` actualizado en cada `regrind` event
- Vincular grinding_offset al Smart-Coding para rastrear vida útil física
- **Estado**: ⚠️ `sharpening_records` existe (mig180) PERO sin offset físico

#### #2 — Rol 27 (Mantenimiento): Falta Intercambiabilidad Crítica cross-troquel
> *"A veces un componente del troquel 2251 me sirve para el 2252 si el punzón es el mismo. Si la BD es rígida por Smart-Code de troquel, perderemos agilidad."*

**Mejora PaverOS**:
- Tabla `engineering.component_interchangeable` (CREADA mig179 con 10 cols)
- Búsqueda por **dimensiones geométricas**, no solo código
- Workflow aprobación Ingeniería antes de activar intercambiabilidad
- **Estado**: ✅ INFRA CREADA mig179 — falta poblar con datos reales

#### #3 — Rol 3 (Ciberseguridad): Planner externo → risk injection/espionaje
> *"Si las tareas de Planner son accesibles externamente (Power Automate), alguien podría inyectar tareas falsas para sabotear o ver planos adjuntos."*

**Mejora PaverOS**:
- Encriptación de adjuntos en origen (clave Fernet o equivalente)
- Validación firma digital CÚPULA antes de sincronizar con Planner
- Auditoría log `ai.copilot_audit_log` (ya existe)
- **Estado**: ⚠️ PENDIENTE verificar implementación

#### #4 — Rol 6 (PLC/SCADA): Latencia transacción stock crítico
> *"Si la BD tarda en registrar movimiento, el operario no sabe si tiene el recambio listo ya."*

**Mejora PaverOS**:
- Caché local stock crítico en terminales planta (**Edge Computing**)
- Sincronización eventual (eventual consistency) tras movimiento
- Heartbeat IoT 30s + reconciliación al recuperar conexión
- **Estado**: ❌ NO IMPLEMENTADO — requiere Sprint 0 hardware

### Roles Calidad e Integridad

#### #7 — Rol 24 (Calidad Automotriz IATF): Sin check calidad → trazabilidad rota desde nacimiento
> *"Si un componente se instala sin el check de calidad previo, la trazabilidad está rota desde el nacimiento."*

**Mejora PaverOS**:
- **Estado `Quality_Hold` por defecto** para nuevas instancias
- Solo Rol 24/8 puede liberar (`released_by_quality = TRUE`)
- TR_PreventUnsafeInstallation bloquea install si `quality_hold` activo
- **Estado**: ⚠️ Triggers blindaje existen (mig180) — PENDIENTE verificar Quality_Hold default

#### #8 — Rol 29 (Consultor Calidad): No diferencia origen externo vs interno
> *"¿Cómo diferenciamos un recambio fabricado por proveedor externo de uno interno?"*

**Mejora PaverOS**:
- Atributo obligatorio `manufacturer_id` en instancia
- FK a `master.suppliers` (externos) o `engineering.internal_workshops` (internos)
- Certificado calidad obligatorio adjunto para externos
- **Estado**: ⚠️ PENDIENTE verificar — `quality.certificates` tiene FK spare_part_id (mig180) pero ¿manufacturer_id obligatorio?

### Roles Logística y Personas

#### #9 — Rol 9 (Logística): Min-Max estático ignora Estacionalidad de Rotura
> *"Hay meses donde estampamos materiales más duros que rompen más punzones. El sistema será reactivo, no preventivo."*

**Mejora PaverOS**:
- Vincular `spare_part_minimum_stock` con **Motor 13 (Estampación Dinámica)**
- Min-Max dinámico desde:
  - Golpes previstos próximos 30 días (planning Comercial)
  - Material chapa (duro vs blando)
  - Histórico estacionalidad
- **Estado**: ❌ NO IMPLEMENTADO — Min-Max sigue estático

#### #10 — Rol 15 (Gestión Cambio): Matricero NO rellena 10 campos → sistema muere
> *"Si el matricero tiene que rellenar 10 campos en pantalla, simplemente no lo hará. Usará el recambio y no lo registrará. El sistema morirá por falta de datos reales."*

**Mejora PaverOS**:
- **Interfaz One-Click** en tabletas planta:
  - Escaneo QR troquel + Escaneo QR componente = Cambio registrado automáticamente
  - Cero escritura manual
- Pre-rellenado contextual desde OF activa + ubicación + usuario biometric
- **Estado**: ⚠️ `kiosk.py` existe en backend PERO sin hardware QR + sin Edge + sin bluetooth

#### #11 — Rol 14 (Escriba Conocimiento): Nombres componentes no siguen MDCT 4.3.1
> *"Si llamamos 'Punzón 1' a lo que el manual llama '3120', el sistema fallará en formación de nuevos compañeros."*

**Mejora PaverOS**:
- Diccionario semántico embebido en metadatos tablas
- Naming convention: MDCT 4.3.1 (rangos posición INFERIOR 1000s / INTERMEDIA 2000s / SUPERIOR 3000s)
- Validación regex en `position_code` + alias humano legible
- **Estado**: ⚠️ Smart-Coding V6.4 usa `[A-Z][0-9]{3}` (no MDCT) — coexistencia ya documentada en [[01_modelo_conceptual]]

## 3 Grietas operativas REALES (PaverOS DEBE corregir)

### Grieta operativa A — `grinding_offset` no existe (de #1)
- **Severidad**: ALTA
- **Impacto**: Rectificados sin traza física → predicción wear MC-42 falsa
- **Acción PaverOS**: añadir columna + actualización obligatoria en evento `regrind`
- **ADR pendiente**: ADR-recambios-001 (grinding offset + actualización wear)

### Grieta operativa B — Min-Max sin estacionalidad (de #9)
- **Severidad**: ALTA
- **Impacto**: Roturas no previstas (stock-out) o stock muerto (overstock)
- **Acción PaverOS**: integrar Motor 13 + forecast Comercial + histórico estacional
- **ADR pendiente**: ADR-recambios-002 (Min-Max dinámico)

### Grieta operativa C — Kiosk sin hardware Edge (de #4 + #10)
- **Severidad**: CRÍTICA (sistema "morirá" según Rol 15)
- **Impacto**: Sin Input Zero → matriceros no registran → BD se desactualiza → sistema inútil
- **Acción PaverOS**: Sprint 0 hardware (QR readers + bluetooth + edge cache)
- **ADR pendiente**: ADR-recambios-003 (Edge hardware planta)

## Grietas Análisis Destructivo Feb 2026 (verificación pendiente)

Las grietas globales detectadas en Feb 2026 que afectan recambios:

| Grieta | Severidad | Estado |
|---|---|---|
| 1.2 Duplicidad `engineering.products` ↔ `engineering.parts` | CRÍTICA | PENDIENTE verificar tras V228-V248 |
| 1.5 Troquel sin pieza obligatoria (`part_uuid NULL`) | MEDIA | PENDIENTE verificar |
| 1.6 Materia prima sin proveedor FK | MEDIA | PENDIENTE verificar |
| `engineering.die_components.normalized_component_id` mayoritariamente NULL | ALTA | CONFIRMADO abierto |
| Duplicación EN/ES `master.normalized_components` (spring/muelle) | ALTA | CONFIRMADO abierto |

## Priorización mejoras PaverOS Fase 1

| # | Mejora | Sprint | Severidad |
|---|---|---|---|
| 1 | One-Click QR Edge hardware | Sprint 0 + 1 | CRÍTICA |
| 2 | grinding_offset + actualización wear | Sprint 1 | ALTA |
| 3 | Quality_Hold por defecto | Sprint 1 | ALTA |
| 4 | manufacturer_id obligatorio | Sprint 1 | MEDIA |
| 5 | Dedup EN/ES master.normalized_components | Sprint 1 | ALTA |
| 6 | Fix die_components.normalized_component_id NULL | Sprint 1 | ALTA |
| 7 | Min-Max dinámico (Motor 13 integration) | Sprint 2 | ALTA |
| 8 | Telemetría IoT vibration_readings | Sprint 2-3 | MEDIA |
| 9 | Encriptación adjuntos + firma CÚPULA | Sprint 2 | MEDIA |
| 10 | Calibración MC-42/43 con datos reales | Sprint 3+ | MEDIA |
| 11 | Diccionario semántico MDCT 4.3.1 | Sprint 1 | BAJA |

## Patrones a NO heredar (antipatrones)

Ver [[../../lessons_learned/README.md]] sección `antipatrones_evitar`:

- **`spare_code` COMPUTED estático** sin offset físico (Grieta A)
- **Min-Max estático** sin contexto (Grieta B)
- **Kiosk sin hardware real** (Grieta C — sistema muere)
- **`master.normalized_components`** con duplicación EN/ES sin master único
- **`die_components.normalized_component_id`** NULL en 1222/1222 filas

Ver también [[01_modelo_conceptual]] (modelo base), [[03_motores_predictivos]] (motores afectados), [[05_patrones_heredables]] (qué SÍ hereda PaverOS).
