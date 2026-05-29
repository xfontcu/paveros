# ADR-003: Consolidación de 4 Bases de Datos en 1 Sola

| Campo               | Valor                                                              |
|---------------------|--------------------------------------------------------------------|
| **Estado**          | Propuesto — pendiente firma del Concilio                           |
| **Fecha**           | 2026-05-13                                                         |
| **Decisor**         | Xavier Fontcuberta (propietario técnico)                           |
| **Vinculación normativa** | GDPR Art. 5 (minimización), Art. 25 (privacy by design); ISO 27001 A.8.10; IATF 16949 §7.5.1 |
| **Supersedes**      | —                                                                  |
| **Superseded by**   | —                                                                  |
| **Relacionado**     | [ADR-001](ADR-001-bd-unica-staging-efimero.md), [ADR-002](ADR-002-monorepo-paveros.md) |

---

## 1. Contexto

En el inventario SSMS puro del 2026-05-13 (descubrimiento Fase 0 de PaverOS) se detectaron **4 bases de datos** en la instancia local `PAVER-TEC-6`:

| BD | Tamaño | Creación | Contenido |
|----|--------|----------|-----------|
| `PaverBD` | 22 GB | 2026-03-19 | Productiva: V380, 130 migraciones, 60/60 invariantes verde. Operarios fichando en tiempo real. |
| `PaverBD_STAGING` | 22 GB | 2026-05-09 | Espejo de PROD a nivel V380, refrescada manualmente cuando se requería validar migración. |
| `PaverBD_legacy` | 16 MB | 2026-03-19 | Schema `caja16_maint` (sistema anterior, residual) + tablas `dbo.GCT_Hoja1-4` con datos del antiguo Gestor de Costes y Tiempo. Incluye 250 nombres + salarios. |
| `PaverBD_Monitoring` | 16 MB | 2026-05-05 | 31 tablas de observabilidad (Prometheus/Grafana/Elasticsearch/Logstash/Kibana/Watcher). 20+ vacías; el resto contienen configuración y métricas técnicas, sin dato de negocio. |

El propietario solicitó **"una sola base de datos"**. La consolidación tiene tres motivaciones convergentes:

1. **Operativa**: una única superficie a vigilar, respaldar y migrar.
2. **Normativa**: GDPR Art. 5 (minimización) prohíbe mantener datos personales en sistemas sin justificación de negocio; `PaverBD_legacy` los contiene en una BD sin proceso operativo activo.
3. **Forense**: cada BD adicional es una superficie de pérdida o exfiltración (ISO 27001 A.8.10).

## 2. Decisión

Se adopta el siguiente plan de consolidación, en orden secuencial y dependencias declaradas:

### 2.1 `PaverBD` → **MANTENER** (única BD permanente del sistema)

Sin cambios. Es la BD viva del negocio. Toda la lógica futura se concentra aquí.

### 2.2 `PaverBD_STAGING` → **DROP** (tras implementar pipeline ADR-001)

Se elimina cuando el pipeline efímero de [ADR-001](ADR-001-bd-unica-staging-efimero.md) (5 pasos automatizados con MVR) esté operativo. Hasta entonces se conserva como red de seguridad pre-pipeline.

**Disparador del drop:** primera migración aplicada exitosamente vía `deploy.ps1` con MVR firmado en `notary_validations`.

### 2.3 `PaverBD_legacy` → **EXTRACTO ANONIMIZADO + BACKUP FRÍO + DROP**

Tratamiento en 3 pasos:

1. **Extracto histórico anonimizado** (no destructivo):
   - `GCT_Hoja2_Personal` (250 filas con `Nombre + SueldoBrutoAnual`) → exportar a `evidence/2026/historico-gct/personal_anonimizado.csv` aplicando hash SHA-256 sobre `Nombre` para conservar el valor histórico de salarios sin identificar personas.
   - `GCT_Hoja1/3/4` (26 filas de parámetros y costes) → exportar tal cual (no contienen PII).
   - `caja16_maint.*` (30 filas residuales) → exportar tal cual como referencia del sistema previo.
2. **Backup frío completo** de `PaverBD_legacy` a volumen externo (NAS o disco dedicado a archivo de proyectos `paveros-archive`), con `RESTORE VERIFYONLY` validado.
3. **DROP DATABASE `PaverBD_legacy`** tras confirmación del backup frío.

**Justificación GDPR**: el extracto anonimizado conserva el valor histórico (salarios para análisis de evolución de costes laborales) sin retener identificadores personales en sistemas vivos. El backup frío con cifrado conserva el original para cumplimiento de obligaciones legales (acceso a datos del trabajador a petición, prescripción laboral).

### 2.4 `PaverBD_Monitoring` → **INTEGRAR como esquemas `monitoring_*` en `PaverBD`** (o **DESCARTAR** si todo es placeholder no usado)

Evaluación previa exige resolver una duda factual: ¿hay algún proceso vivo (Prometheus exporter, Grafana, Watcher) que lea/escriba estas tablas hoy?

- **Si sí (procesos activos)**: migrar las tablas con datos (`Alert*`, `Grafana*Dashboard*`, `LogstashProductionPipelines`, `Prometheus*`, `Production*Metric*`, `Watcher*`) como esquemas dedicados en `PaverBD`:
  - `monitoring_prometheus`
  - `monitoring_grafana`
  - `monitoring_elk` (Elastic/Kibana/Logstash)
  - `monitoring_oncall` (con caveat: la tabla `ExpertOnCallRotation` no es el Concilio de los 47, sino rotación operativa simulada — ver `47_expertos_concilio_canonico.md`)
- **Si no (todo es placeholder de Fase 10 sin uso real)**: DROP DATABASE `PaverBD_Monitoring` directamente. El backup frío es opcional si se decide que el contenido nunca aportó valor.

**Acción previa**: ejecutar query SSMS sobre `sys.dm_exec_sessions` filtrando `database_id` correspondiente a `PaverBD_Monitoring` durante 24h para detectar conexiones reales antes de decidir.

## 3. Orden de ejecución (sin parches)

```
Día 0 (hoy):  ADR-003 firmado por Concilio
Día 0 + N:    Implementar pipeline ADR-001 en F:/PaverOS/database/tools/deploy.ps1
              Validar pipeline con V381 dummy (migración inocua)
              Primer MVR firmado en notary_validations

Día 1: 2.4   Vigilancia 24h sesiones PaverBD_Monitoring
              Decisión integrar vs descartar

Día 2: 2.3   Backup frío + extracto anonimizado PaverBD_legacy
              DROP DATABASE PaverBD_legacy

Día 3: 2.4   Integrar (o descartar) PaverBD_Monitoring

Día 4: 2.2   DROP DATABASE PaverBD_STAGING (tras primer MVR exitoso)

Resultado:    1 sola BD operativa = PaverBD
```

## 4. Consecuencias

### Positivas
- Una única superficie operativa, normativa y forense.
- GDPR Art. 5 cumplido: datos personales eliminados de sistemas vivos sin uso operativo.
- Backups consolidados: una sola política de retención y restore.
- Auditorías IATF/VDA simplificadas: el auditor solo necesita ver una BD.

### Negativas (aceptadas)
- Trabajo de migración (extracto + backup frío + integración) — estimado 1-2 días con validación dual SSMS + Frontend.
- Riesgo bajo de pérdida de datos históricos si el extracto anonimizado o el backup frío fallan; mitigado por validación `RESTORE VERIFYONLY` y verificación de hashes.

### Neutras
- Las observabilidad técnica (Prometheus/Grafana) sigue funcionando: simplemente apunta a `PaverBD` en vez de `PaverBD_Monitoring`.

## 5. Plan de validación (cero parches)

Cada paso de §3 incluye:

- **Pre-condición SSMS**: query que verifica estado antes (ej. `PaverBD_legacy` existe; `RESTORE VERIFYONLY` pasa).
- **Acción SSMS pura**: DROP/BACKUP/CREATE/INSERT con `sqlcmd -I`.
- **Post-condición SSMS**: query que verifica resultado esperado.
- **Dual check Frontend**: navegar a las pantallas relevantes y confirmar que la integración (o ausencia) de la BD no rompe ningún flujo. Para `PaverBD_legacy` no aplica (no hay UI). Para `PaverBD_Monitoring` validar dashboards Grafana si están en uso.
- **Inscripción en `notary_validations`** como evento `db_consolidation_step_N` encadenado SHA-256.

## 6. Firmas pendientes

Este ADR queda formalmente sellado cuando los 47 expertos del Concilio firmen su conformidad. Expertos especialmente relevantes para este ADR:

- **Exp. 1** (Arquitecto BD) — visión maestra de la consolidación.
- **Exp. 3** (Ciberseguridad Industrial) — superficie de ataque reducida.
- **Exp. 4** (DevOps) — pipeline de drop/integración.
- **Exp. 8** (Calidad IATF) — evidencia de cada paso.
- **Exp. 18** (Abogado IP + RGPD) — GDPR Art. 5/25 cumplido.
- **Exp. 23** (Continuidad Digital) — backup frío legible en 2076.
- **Exp. 38** (ISO/IEC 25010) — mantenibilidad a largo plazo.
- **Exp. 43** (VDA 6.3) — robustez del proceso.
- **Exp. 46** (DBA avanzado) — operativa SQL Server.
- **Exp. 47** (SecOps) — destrucción segura de datos personales.

## 7. Histórico de cambios

| Fecha | Cambio | Autor |
|-------|--------|-------|
| 2026-05-13 | Creación inicial. Pendiente firma del Concilio. | Xavier Fontcuberta + Opus 4.7 (coordinador) |
