# ADR-001: Base de Datos Única con STAGING Efímero On-Demand

| Campo               | Valor                                                              |
|---------------------|--------------------------------------------------------------------|
| **Estado**          | Aceptado                                                           |
| **Fecha**           | 2026-05-13                                                         |
| **Decisor**         | Xavier Fontcuberta (propietario técnico)                           |
| **Equipo consultor**| Concilio de 3 expertos consultados (DBA Senior, SRE/DevOps, Auditor IATF/VDA) |
| **Voto del Concilio**| 3/3 unánime a favor de Opción A                                   |
| **Vinculación normativa** | IATF 16949 §7.5.1 + §7.5.3.2; VDA 6.3 P7.3; ISO 27001; GDPR Art. 25 |
| **Supersedes**      | —                                                                  |
| **Superseded by**   | —                                                                  |

---

## 1. Contexto

Hasta 2026-05-13 el sistema PaverBD mantenía dos bases de datos permanentes en la misma instancia SQL Server (PAVER-TEC-6, localhost):

- `PaverBD` — productiva, en uso por operarios de Grupo Páver (Páver, Fontime, Relem).
- `PaverBD_STAGING` — entorno de pruebas, refrescado manualmente desde backup cuando se requería validar una migración.

Esta arquitectura presentaba tres problemas estructurales:

1. **Deriva entre entornos.** STAGING se refrescaba manualmente; entre refrescos divergía de PROD, generando falsa sensación de seguridad: el espejo de ayer no equivale a PROD de hoy.
2. **Superficie de ataque duplicada.** Dos bases de datos persistentes con los mismos datos sensibles (operarios, finanzas, calidad) contradicen ISO 27001 minimización y GDPR Art. 25 (privacy by design).
3. **Falta de evidencia auditable.** No existía un artefacto formal de validación previa a cada migración exigido por IATF 16949 §7.5.3.2 y VDA 6.3 P7.3.

El incidente V358 (2026-05-12) demostró simultáneamente la necesidad de mantener un entorno de prueba (la regresión fue detectada en STAGING antes de PROD) y la insuficiencia del modelo manual (STAGING se había refrescado horas antes; la validación dependía de criterio humano sin trazabilidad).

El propietario técnico solicitó el día 2026-05-13: *"Quiero tener una sola base de datos. Organización profesional. Debe durar 50 años."*

## 2. Decisión

Se adopta **Opción A: STAGING efímero on-demand**.

A partir de la implementación de este ADR:

- **Solo `PaverBD` existe permanentemente** en la instancia SQL Server.
- **`PaverBD_STAGING` deja de existir entre sesiones.** Se materializa exclusivamente como artefacto de proceso durante la ventana de aplicación de una migración, y se destruye al cierre de la misma.
- Cada aplicación de migración (a partir de V381) se ejecuta vía un **script único, idempotente y versionado en Git**, que es el único camino autorizado a PROD.

## 3. Diseño de implementación (sinergia de los 3 expertos)

### 3.1 Pipeline de migración (5 pasos automatizados)

| Paso | Acción | Salida |
|------|--------|--------|
| 1. Trigger | `git push` a rama `migrations/V###` o `deploy.ps1 --migration V###` | Lock de despliegue |
| 2. Materializar STAGING | `RESTORE DATABASE PaverBD_STAGING FROM` último backup nocturno + `sp_gdpr_anonymize_staff` | Instancia STAGING anonimizada (<3 min) |
| 3. Validar en STAGING | Flyway aplica V### + `sp_check_all_invariants` + tests de regresión Python | `migration_V###_evidence.json` |
| 4. Gate humano (30s) | Xavier revisa resumen + confirma `[Y/N]` + firma WebAuthn | MVR firmado |
| 5. Apply PROD + cleanup | Backup COPY_ONLY de PROD → Flyway en PROD → `DROP DATABASE PaverBD_STAGING` → insertar MVR en `notary_validations` | Migración aplicada + evidencia inscrita en cadena SHA-256 |

Si cualquier paso falla, el pipeline aborta y PROD no se toca. Si el paso 5 falla en PROD, restore automático desde el backup COPY_ONLY tomado segundos antes.

### 3.2 Migration Validation Record (MVR)

Cada migración genera un MVR inmutable que contiene:

- Hash SHA-256 del script de migración (pre y post aplicación)
- Timestamp y hash del backup desde el que se materializó STAGING
- Log Flyway completo (PASS/FAIL por invariante)
- Resultado de `sp_check_all_invariants` (debe ser 100%)
- Run-id de `sp_gdpr_anonymize_staff` + filas afectadas
- Firma WebAuthn del DBA responsable
- Timestamp de creación y destrucción de STAGING
- Hash del bloque previo en `notary_validations` (cadena)

El MVR se inserta en `notary_validations` como evento `migration_validated`, encadenado SHA-256 con el bloque anterior. Esta tabla ya existe desde V238 y es append-only.

### 3.3 Métricas operativas

- **MTTR de migración fallida** < 15 minutos (desde detección hasta PROD restaurado).
- **% migraciones con MVR completo** = 100% (cualquier migración sin MVR es no conformidad mayor).
- **Tiempo medio de validación** medido en `dbo.deployment_log`.

## 4. Alternativas consideradas

### Opción B — Solo PROD con backup pre-migración (rechazada)

Aplicar cada migración directamente a PROD precedida de backup COPY_ONLY automático y restore inmediato si falla.

**Razón de rechazo:**
- **Auditor IATF:** "Un backup no es validación documentada. Pregunta del auditor: '¿dónde está la evidencia de que esta migración fue ejecutada y validada antes de PROD?' — sin entorno de prueba, no hay respuesta. Hallazgo mayor."
- **DBA:** "Plan de emergencia disfrazado de proceso. PROD con operarios fichando en tiempo real no puede recuperarse de un restore sin downtime visible."
- **SRE:** "Si V358 hubiera ocurrido en este modelo, MTTR real habría sido 2-4 horas. Operarios sin fichar en el turno de las 06:00."

### Opción C — STAGING permanente read-only espejo (rechazada)

Mantener STAGING permanente como espejo automático nocturno de PROD.

**Razón de rechazo:**
- **GDPR Art. 25 + ISO 27001:** datos personales reales persistentes fuera de PROD sin justificación de negocio = hallazgo mayor.
- **DBA:** "Burocracia corporativa Fortune 500. Dos superficies de ataque, dos sets de estadísticas que divergen, falsa sensación de seguridad cuando el espejo está N horas desfasado."
- **SRE:** "Coste de mantenimiento indefinido sin beneficio sobre el modelo efímero."

## 5. Consecuencias

### Positivas
- Una sola superficie de ataque persistente con datos sensibles.
- Evidencia auditable de cada cambio, sobreviviente a cambios de DBA/empresa/SQL Server.
- Imposibilidad estructural de aplicar una migración a PROD sin validación previa.
- Cumplimiento explícito IATF 16949 §7.5.1/§7.5.3.2 y VDA 6.3 P7.3.
- Stateless por diseño: el contrato (script + JSON + MVR) sobrevive cualquier cambio de infraestructura.

### Negativas (aceptadas)
- Cada migración añade ~5-10 minutos al ciclo (restore + validación + apply).
- Requiere infraestructura de automatización (script PowerShell + Flyway + integración WebAuthn) que hoy no existe en producción.
- Dependencia operativa: si el backup nocturno falla, no hay base para materializar STAGING — debe vigilarse.

### Neutras
- Las migraciones V001-V380 ya aplicadas no requieren re-validación retroactiva: la decisión aplica a partir de V381.

## 6. Plan de implementación

1. **Fase 1 (inmediata):** Documentar el script de despliegue actual y migrarlo al modelo de 5 pasos en `database/tools/deploy.ps1`. Validar contra una migración no productiva (V381 dummy).
2. **Fase 2:** Integrar firma WebAuthn al gate humano (paso 4). Reutilizar `security.session_signatures`.
3. **Fase 3:** Definir esquema del MVR en `notary_validations` (nuevo tipo de evento `migration_validated`).
4. **Fase 4:** Programar backup nocturno automático de `PaverBD` con verificación de integridad (`RESTORE VERIFYONLY`).
5. **Fase 5:** Una vez validado el pipeline en V381 dummy, eliminar `PaverBD_STAGING` actual de la instancia (su última utilidad fue 2026-05-12; ya no será vinculante).

## 7. Voto del Concilio

| Experto | Voto | Argumento decisivo único |
|---------|------|--------------------------|
| DBA Senior SQL Server (20 años PYME industrial) — Exp. 1 y 46 representados | **A** | "Los sistemas que duran décadas no son los más complejos, son los más honestos con su contexto real." |
| SRE/DevOps senior (CI/CD bases de datos OT/IT) — Exp. 4 representado | **A** | "Stateless por diseño. El contrato es un fichero JSON + un script en Git. Sobrevive cambios de DBA, SQL Server 2030 y nuevos auditores." |
| Arquitecto de Datos / Auditor IATF 16949 + VDA 6.3 — Exp. 8, 18, 23, 43 representados | **A** | "Cláusula IATF 16949 §7.5.1 + §7.5.3.2: la validación documentada es obligatoria. STAGING efímero es esa validación." |
| Coordinador (Opus 4.7) | **A** | "Es la única opción que pasa los tres tests: técnico, operativo y normativo." |

**Firmas adicionales del Concilio de los 47 pendientes de recoger** (este ADR queda formalmente sellado cuando los 47 firmen). Ver `47_expertos_concilio_canonico.md`.

## 8. Referencias normativas

- **IATF 16949:2016** §7.5.1 (Información documentada), §7.5.3.2 (Control de los registros).
- **VDA 6.3** Proceso P7.3 (Cambios de proceso - validación previa documentada).
- **ISO 27001:2022** A.8.10 (Eliminación de información), A.8.12 (Protección frente a fuga de datos).
- **GDPR** Artículo 25 (Protección de datos desde el diseño y por defecto).

## 9. Histórico de cambios

| Fecha | Cambio | Autor |
|-------|--------|-------|
| 2026-05-13 | Creación inicial. Decisión aprobada. Pendiente firmas restantes del Concilio de los 47. | Xavier Fontcuberta + Concilio de 3 expertos consultados |
