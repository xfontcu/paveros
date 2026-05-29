# ADR-002 — Política "cero parches" del proyecto PaverOS

- **Status:** `accepted` — **FIRMADO TEXTUALMENTE POR DIRECTOR 2026-05-15**
- **Firma textual del Director (cita literal):** *"Firmo ADR-001 opción A, ADR-002, ADR-003 oleadas 1-4"*
- **Fecha propuesta:** 2026-05-15
- **Autor(es):** Opus 4.7 (síntesis de la preferencia documentada del Director)
- **Concilio relevante:** Director (firma dirimente), Arquitecto BD, Backend Dev, Escriba Documentación
- **Drop / sunset date:** N/A — política permanente, revisable solo por nuevo ADR que lo supersede

## Contexto y problema

Hasta esta sesión (2026-05-15), el proyecto PaverOS operaba bajo una preferencia personal del Director — registrada en mi memoria de conversación como `feedback_perfection_paveros.md` — pero **no formalizada en el corpus del proyecto**:

> "Cero parches", "perfección no velocidad", "100% perfección", "no tenemos prisa"

Esto era una preferencia, no una regla escrita. Como tal:

- Cualquier nuevo desarrollador o agente IA que llegara al proyecto sin acceso a la memoria personal del Director NO sabría que esa es la regla
- Las excepciones se decidían caso por caso sin criterio compartido
- Sesiones nocturnas (ej. V378/V380) podían introducir parches con buena fe documental pero violando un principio implícito que no estaba escrito en ningún sitio del proyecto

El **gap de gobierno G2** (detectado en sesión 2026-05-15) consistía precisamente en esto: la política "cero parches" no era recuperable desde el corpus, solo desde la memoria personal del Director con un agente concreto.

Este ADR codifica formalmente la regla y sus excepciones, eliminando dependencia de memoria externa.

## Decision drivers

1. **Preferencia del Director documentada en memoria** (`feedback_perfection_paveros.md` — sesión 2026-05-13)
2. **Estado del proyecto en desarrollo** (`project_paverbd_estado_real.md`) — sin presión operacional permite priorizar perfección
3. **Patrón formal del corpus** — `Caja08_GMAO_Biblia.md` sección 7 "Deudas Técnicas Documentadas" como mecanismo legítimo cuando una excepción es inevitable
4. **Jurisprudencia interna** — el Concilio sentó precedente al rechazar 5/7 votos la opción "ratificar V378/V380 como permanentes" en sesión 2026-05-15

## Decisión

**Se establece como regla constitucional del proyecto PaverOS la política "Cero Parches".**

### Definición operativa de "parche"

Una intervención técnica es un **parche** cuando cumple uno o más de los siguientes:

- **Adapta el sistema correcto al sistema incorrecto** en lugar de corregir el incorrecto. Ej: crear vista alias en BD para que el backend mal escrito no necesite refactorizarse.
- **Tapa el síntoma sin tratar la causa raíz**. Ej: añadir `ELSE 'NOOP'` a un trigger con CASE roto sin auditar por qué dispara con `inserted`/`deleted` vacíos.
- **Introduce columnas placeholder con `DEFAULT 0`/`NULL`** sin trigger calculador o invariante que garantice consistencia futura. Ej: `accounting.asiento.total_debe DEFAULT 0` esperando una tabla `linea_asiento` que aún no existe.
- **Crea código compat sin fecha explícita de retirada** ni causa raíz registrada. Ej: vistas alias `rrhh.staff` permanentes para tapar 100+ usos no canónicos en backend.
- **Bypassa controles de calidad/seguridad** "temporalmente" sin owner ni fecha de cierre. Ej: deshabilitar trigger `trg_protect_critical_tables` en migración productiva sin restaurarlo.

### Regla principal

**Toda intervención técnica debe atacar la causa raíz, no el síntoma.** Si la causa raíz está en el backend, se corrige el backend. Si está en la BD, se corrige la BD. Si está en el contrato BD↔backend, se corrige donde el corpus marque como canónico.

### Excepciones permitidas (estrictamente acotadas)

Se permite un parche **solo si TODAS las siguientes condiciones se cumplen**:

1. **Emergencia operacional documentada** (no aplica al proyecto en desarrollo — ver `project_paverbd_estado_real.md`). Ejemplos válidos en producción real: bug que bloquea checkout para >100 operarios en planta, brecha de seguridad activa, pérdida de datos en curso.
2. **Plan de cierre formal** redactado y aplicado simultáneamente o inmediatamente después: causa raíz identificada, fecha objetivo, owner asignado, criterio de retirada del parche.
3. **Documentación obligatoria** siguiendo el patrón `Caja08_GMAO_Biblia.md` sección 7 — Deudas Técnicas Documentadas:

   ```
   | Deuda | Descripción | Para versión destino | Owner | Fecha objetivo |
   | DT-XXX-NN | <qué hace el parche y por qué fue necesario> | V### | <persona/rol> | YYYY-MM-DD |
   ```

4. **ADR específico** redactado para parches que afecten arquitectura o múltiples módulos (ej: ADR-001 V378/V380). Los parches puntuales locales pueden documentarse solo con DT-XXX si su alcance es 1 archivo o 1 trigger.

5. **Firma del Director** explícita autorizando la excepción. Sin firma, el parche no se aplica.

### Lo que NUNCA se permite

- **Parches sin documentación**: cualquier intervención que cumpla la definición de "parche" sin DT-XXX correspondiente queda sujeta a remoción inmediata si se detecta.
- **Parches "temporales" sin fecha**: la palabra "temporal" sin `Fecha objetivo` concreta es sinónimo de permanente. No aceptado.
- **Parches que silencien bugs sin investigar causa**: ej. añadir try/except que se traga errores. La auditoría debe siempre poder ver qué falló.
- **Parches en horario nocturno sin Concilio mínimo**: si el Concilio relevante no puede ser convocado, la migración espera al día siguiente. La excepción "ya estaba aquí, lo aplico ahora" no es válida.

### Solución correcta vs parche — contrato del proyecto

Para cada problema, el orden de preferencia obligatorio:

1. **Solución arquitectónica completa** — rediseño del componente con causa raíz cerrada (ej. ADR-003 audit redesign)
2. **Refactor focalizado** — corrección quirúrgica del componente roto (ej. fix backend Python para usar nombres canónicos)
3. **Excepción documentada con DT-XXX** — solo si 1 y 2 son inviables Y se cumplen las 5 condiciones de excepción
4. **Parche sin documentar** — **PROHIBIDO**

## Consecuencias

### Positivas

- Cualquier desarrollador o agente IA nuevo lee este ADR y conoce la regla sin necesidad de acceso a memoria personal del Director
- Las excepciones tienen criterio formal, no son discrecionales
- El gap G2 detectado en sesión 2026-05-15 queda cerrado
- El patrón Caja08 §7 + DT-XXX se eleva de "convención de la Biblia GMAO" a "convención global del proyecto"

### Negativas / Trade-offs

- **Velocidad reducida en situaciones que tradicionalmente justificarían parche rápido**. Trade-off explícito y aceptado: la velocidad no es prioridad mientras el proyecto esté en desarrollo
- **Más trabajo documental**: cada excepción requiere DT-XXX redactado y firmado. Para parches locales triviales esto puede sentirse pesado, pero es deliberado — el coste documental disuade del parche cuando hay alternativa correcta

### Deuda técnica generada

Ninguna. Este ADR es regla de gobierno, no introduce nuevas tablas/triggers/código.

## Pros y cons de las opciones consideradas

### Opción α — Mantener como preferencia personal sin formalizar (status quo previo)
- ✅ Cero coste documental
- ❌ G2 sigue abierto: cualquier nuevo agente o desarrollador no conoce la regla
- ❌ Discrecionalidad permite parches con "buena fe" como V378/V380

### Opción β — Política "cero parches" SIN excepciones (literal)
- ✅ Máxima pureza arquitectónica
- ❌ Inviable en producción real con emergencias legítimas
- ❌ Crearía incentivo a no documentar parches inevitables → opacidad
- ❌ Ningún proyecto industrial real opera así

### Opción γ — Política "cero parches" CON excepciones acotadas (ELEGIDA)
- ✅ Codifica preferencia del Director sin ser dogmática
- ✅ Reusa patrón existente (Caja08 §7) sin inventar nuevo formalismo
- ✅ Define operacionalmente "parche" (cualitativo), no solo lo proscribe (binario)
- ✅ Excepciones documentadas son auditables y revisables
- ❌ Requiere disciplina de ejecución (si nadie verifica, las DT-XXX se vuelven papel mojado)

### Opción δ — Política diferida hasta que el proyecto entre en producción real
- ✅ Acepta que en desarrollo todo es experimentación
- ❌ Las excepciones acumuladas en desarrollo son arrastre permanente
- ❌ V378/V380 es ejemplo de cómo "preferencia no escrita" permite excepciones tóxicas

## Verificación / Compliance

Cuando este ADR pase a `accepted`:

- **Invariante INV-XXX1**: cualquier migración cuyo nombre o comentario contenga "compat", "alias", "patch", "hotfix", "fix" debe tener DT-XXX correspondiente registrado en algún archivo del corpus (ej. `Caja08_GMAO_Biblia.md` sección 7 o equivalente)
- **Invariante INV-XXX2**: cualquier ADR con `status: proposed` que documente parche debe tener `Drop / sunset date` no nulo
- **Auditoría meta periódica**: revisar 1 vez por release que las DT-XXX no han caducado sin cierre
- **Detección automática**: script que grep las migraciones por palabras-clave de parche (compat, alias, hotfix, transitorio) y compara contra el catálogo DT-XXX

## Aplicación retroactiva a casos abiertos

| Caso | Decisión por ADR-002 |
|---|---|
| **V378/V380** (vistas alias backend) | Caen en definición de "parche". Pendiente decisión Director en ADR-001 — si elige A (revertir) o C+ (transitorio con DT-VIEWS-XX), cumple ADR-002. Si elige B (ratificar permanente), **viola ADR-002** y requiere supersede explícito |
| **V381 propuesto** (fix trigger checkout, opción α/β) | Opción α (mínima, ELSE solo) cae en parche → prohibida. Opción β (fix los 5 bugs) NO es parche → permitida. Opción γ (rediseño audit) ya está cubierta por ADR-003 → preferida. Coherente con elección Director "perfección no velocidad" |
| **AuditMiddleware Bug 3** (no audita sin JWT) | El fix en ADR-003 condición A es solución correcta, no parche |
| **Endpoint zombie /access-log** | DELETE en ADR-003 condición → solución correcta |

## Más información

- **Memoria origen**: `feedback_perfection_paveros.md` (Director, 2026-05-13)
- **Sesión donde se detectó G2**: `session_2026_05_15_paverbd_v378_v380_pausa.md` adendum
- **Patrón formal aplicable**: `Caja08_GMAO_Biblia.md` sección 7 — Deudas Técnicas Documentadas
- **ADRs relacionados**: ADR-001 (V378/V380 — caso paradigmático de parche en debate), ADR-003 (audit redesign — solución correcta sin parche)

## Próximos pasos

1. Director firma este ADR (`status` → `accepted`)
2. Aplicar retroactivamente a casos abiertos (decisiones ADR-001 y ADR-003 deben ser coherentes con esta política)
3. Documentar en `Caja08_GMAO_Biblia.md` o equivalente que el patrón DT-XXX se eleva a estándar global del proyecto (no solo GMAO)
4. Crear los invariantes INV-XXX1 e INV-XXX2 mencionados en sección Verificación (en próxima sesión de invariantes)
