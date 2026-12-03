# ADR-039 — Corrección de afirmaciones de cumplimiento (Fase 0)

- **Status:** `accepted`
- **Fecha decisión:** 2026-12-03
- **Autor(es):** Equipo PaverOS (Fase 0 del plan de excelencia auditable)
- **Concilio relevante:** no requiere (corrección de hechos verificables)

## Contexto y problema

El repositorio presentaba como cumplidas normas que no tienen verificación externa: badges "IATF 16949 100%", tabla de normas con estado "PASS", "TISAX L4" en la UI y en manifiestos, y la migración 142 con el texto "TISAX Level 2 completo". Una auditoría TISAX o IATF no reconoce autoevaluaciones internas, y una afirmación falsa en un documento que se entrega a un auditor es un riesgo reputacional y contractual.

Las cifras de la sección "Estado interno" (188 checks, 52 bugs) son métricas de herramientas automatizadas, no prueba de cumplimiento.

## Decisión drivers

- Obligación de exactitud frente a auditores y clientes OEM.
- Trazabilidad: toda afirmación de cumplimiento debe enlazar una evidencia verificable.
- Integridad del historial: las migraciones aplicadas no se editan (cambiaría su checksum).

## Opciones consideradas

1. **Editar la migración 142** — descartada: rompe el historial aplicado.
2. **Borrar el registro de sesión de la BD** — descartada: pérdida de trazabilidad.
3. **Corregir texto visible y documentación, y registrar la corrección en este ADR** — elegida.

## Decisión

**Elegida: Opción 3 — corrección en documentación y UI, historial intacto, registro explícito.**

Razón corta: se corrige lo que el sistema comunica hoy, sin reescribir el historial aplicado, y queda constancia de qué afirmaciones eran incorrectas.

### Registro de afirmaciones corregidas

| # | Ubicación | Afirmación original | Estado tras la corrección |
|---|-----------|---------------------|---------------------------|
| 1 | `README.md` badge de estado | "100% HEALTHY" | Sustituida por "autoevaluacion_interna" |
| 2 | `README.md` badge de auditoría | "IATF 16949 100%" | Sustituida por "no certificado" |
| 3 | `README.md` cabecera de sesión | "100% HEALTHY" | Retitulada "Estado interno (no certificado)" con aviso |
| 4 | `README.md` tabla de normas | "PASS" / "PASS 100%" en 11 normas | "Implementado · sin verificación externa" |
| 5 | `README.md` checks | "188/188 PASS (100%)" | "Checks internos automatizados" |
| 6 | `README.md` historial | "100% HEALTHY" (2026-05-31) | "Cierre interno de checks" |
| 7 | `README.md` norma 3TG | "Dodd-Frank" (norma US) | "EU 2017/821" |
| 8 | `frontend/src/pages/MySessions.tsx` | Subtítulo y pie con "TISAX L4" | Eliminada la mención (solo GDPR) |
| 9 | `CLAUDE.md` | Identidad del administrador en texto | Referencia al gestor de credenciales |

### Afirmaciones que NO se modifican (pendientes de tratamiento)

| Ubicación | Motivo | Tratamiento previsto |
|-----------|--------|----------------------|
| `database/migrations/142_claude_session_sync.sql` (líneas 425 y 429) | Migración aplicada; editarla cambia el checksum | Este ADR documenta que la afirmación es incorrecta. No existe en BD un estado TISAX sembrado como "implementado". |
| `enjambre/*/caja-13-tisax/MANIFEST.yaml` y otros "TISAX L4" | Son objetivos de diseño, no certificaciones | Reetiquetar como "objetivo" en Fase 1 |
| `docs/adr/ADR-025`, `ADR-031` | Decisiones históricas que citan "TISAX L4" como meta | Añadir nota de estado en Fase 1 |
| `frontend/src/pages/ComplianceDashboard.tsx` (códigos `TISAX-L4`, `TISAX-L2`) | Códigos de catálogo, no afirmaciones | Revisar en Fase 3 con el mapa control → evidencia |

## Consecuencias

### Positivas

- El sistema ya no comunica certificaciones que no tiene.
- Existe un registro auditable de qué se corrigió y por qué.

### Negativas / Trade-offs

- Algunas afirmaciones incorrectas siguen en historial y en ADRs antiguos; quedan documentadas aquí, no borradas.
- La corrección no crea cumplimiento: sólo alinea la comunicación con la realidad.

## Verificación

- Búsqueda de `100%`, `PASS` y `TISAX L4` en README, frontend visible y CLAUDE.md tras la corrección.
- Sin cambios en migraciones ni en lógica de negocio.

## Pendientes de Fase 0 (no técnicos)

- Diagnóstico externo de línea base (consultor TISAX o auditor IATF).
- Congelación de la expansión funcional hasta cerrar Fases 1 y 2.
