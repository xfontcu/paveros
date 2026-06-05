# ADR-041: Concilio 5S — Ordenar y Estandarizar el Monorepo PaverOS

| Campo | Valor |
|-------|-------|
| **ID** | ADR-041 |
| **Titulo** | Concilio 5S — Ordenar y Estandarizar el Monorepo PaverOS |
| **Estado** | Accepted |
| **Fecha** | 2026-06-01 |
| **Autores** | Concilio 5S (8 expertos) + Director Xavier Fontcuberta |
| **Documentos derivados** | `docs/STRUCTURE.md`, `docs/runbooks/5s-mantenimiento-mensual.md` |
| **Normas** | 5S Toyota, IATF 16949 §7.5, ISO 9001 §7.5.3, SOC2 CC6.1 |

---

## Contexto

El monorepo PaverOS ha crecido organicamente durante la fase de desarrollo intensivo (V001-V654, 2026-03 a 2026-05-31). El resultado es un sistema funcional al 100% (188/188 invariantes PASS, 52/52 bugs, 11 normas audit-ready), pero con deuda de organizacion estructural:

1. **Chatarra en raiz**: ficheros `.log`, `.txt` y `.md` de analisis temporal conviven con los ficheros canonicos del monorepo.
2. **Nomenclatura inconsistente**: las auditorias usaban formatos de fecha mixtos (YYYYMMDD vs YYYY-MM-DD).
3. **Ausencia de politica de mutabilidad**: no estaba declarado formalmente que `database/migrations/` es append-only ni que `archive/` es read-only.
4. **Crecimiento no supervisado de `logs/`**: mas de 60 ficheros `.log` sin rotacion formal.
5. **Sin ciclo Shitsuke**: no existia procedimiento mensual de revision y limpieza.
6. **Sin source of truth de estructura**: CLAUDE.md y README.md documentaban la estructura de forma parcial e inconsistente entre si.

El momento de aplicar 5S es despues de cerrar una fase de estabilizacion, antes de incorporar nuevos operarios y antes de escalar el enjambre a hardware H3. La sesion 2026-05-31 certifica el sistema como 100% HEALTHY: es el momento correcto.

---

## Concilio 5S — Dictamenes

El Concilio reune 8 expertos con perspectivas complementarias. Cada experto firmó el presente ADR.

### Experto 1: Sensei 5S Toyota

**Dictamen**: La metodologia 5S es una disciplina circular, no un evento puntual. La fase mas importante es Shitsuke (Mantener): sin ella, Seiri y Seiton degeneran en semanas. Apruebo la estructura propuesta con la condicion de que el ciclo mensual sea ejecutable por cualquier operador sin conocimiento previo del sistema. Los runbooks deben ser autocontenidos.

**Voto**: APROBADO

### Experto 2: Programador Senior MegaBD

**Dictamen**: El esquema de nomenclatura `V<NNN>_<snake_case>.sql` ya es una convencion establecida y probada en 654 migraciones. No cambiarla es correcto. Lo critico es que `database/migrations/` sea formalmente append-only y que ningun script pueda modificar una migracion existente. Propongo que el hook pre-commit incluya una verificacion `git diff --name-only | grep database/migrations/ | xargs -I{} git log --oneline {}` para detectar ediciones de migraciones ya committeadas.

**Voto**: APROBADO con recomendacion tecnica

### Experto 3: Arquitecto Enjambre (ADR-025)

**Dictamen**: La separacion `enjambre/<empresa>/` con subcarpetas `hub/`, `paver/`, `relem/`, `fontime/`, `grupo/` es coherente con la topologia Hub-Cajas. Cada caja del enjambre debera tener su propia subcarpeta de configuracion cuando se materialice el hardware H3. La estructura propuesta escala a 88 cajas sin ambiguedad. Apruebo.

**Voto**: APROBADO

### Experto 4: DevOps / CI-CD

**Dictamen**: El decision tree de "busqueda en < 30 segundos" es la herramienta mas valiosa de este ADR para un DevOps. La separacion `tooling/ops/` vs `tooling/ci/` vs `tooling/visi/` elimina la ambiguedad actual donde scripts de muy distinta naturaleza conviven en el mismo directorio. El hook `check-root-clutter` es esencial y debe implementarse como primera accion del sprint de limpieza. Recomiendo ademas que los workflows en `.github/workflows/` usen nombres con el patron `<dominio>-<evento>.yml` (ej. `backend-ci.yml`, `database-invariants.yml`).

**Voto**: APROBADO con recomendacion

### Experto 5: Compliance / IATF 16949

**Dictamen**: IATF 16949 §7.5 exige que la informacion documentada sea "legible e identificable" y "protegida contra perdida de integridad". La politica de mutabilidad declarada en este ADR cumple directamente ese requisito. La distincion append-only / mutable / read-only es exactamente el nivel de control que exige una auditoria IATF. La convencion de nombres con fecha ISO 8601 para auditorias garantiza trazabilidad temporal. Apruebo sin reservas.

**Voto**: APROBADO

### Experto 6: PGO (Principio de Generosidad Operativa)

**Dictamen**: El PGO establece que cada elemento del sistema debe facilitar al siguiente compañero. La "Promesa de operabilidad" (cualquier fichero en < 30 segundos) es la expresion mas directa del PGO aplicada a la estructura. El decision tree es un regalo al siguiente operador. La politica de que los runbooks sean autocontenidos respeta el PGO. La regla de no eliminar ficheros sin aprobacion del Director respeta la historia del sistema. Apruebo con satisfaccion.

**Voto**: APROBADO

### Experto 7: SOC2 / Seguridad

**Dictamen**: SOC2 CC6.1 exige controles de acceso logico. La declaracion de ACL Director only para `.secrets/` y `security/` en el STRUCTURE.md es necesaria pero insuficiente: debe verificarse mediante `icacls` real en el proximo sprint de limpieza. La separacion de `database/security/` (certificados TDE) de `security/` (certificados TLS de aplicacion) es correcta. Recomiendo que el runbook mensual incluya una verificacion de que los ACLs de `.secrets/` y `security/` no han sido ampliados sin autorizacion.

**Voto**: APROBADO con recomendacion de seguridad

### Experto 8: Director Xavier Fontcuberta

**Dictamen**: El momento es correcto. El sistema esta en estado 100% HEALTHY y antes del escalado H3 es cuando hay que sentar las bases de orden. Apruebo el arbol target, las naming conventions y el ciclo Shitsuke mensual. La promesa de < 30 segundos es exactamente el nivel de servicio que espero. Firma: Xavier Fontcuberta, Director, 2026-06-01.

**Voto**: APROBADO

---

## Decision

**Aplicar la metodologia 5S Toyota al monorepo PaverOS**, formalizando:

1. Un arbol de carpetas canonico de nivel 2 con politica de mutabilidad por carpeta.
2. Naming conventions para migraciones, ADRs, runbooks, auditorias, scripts y i18n keys.
3. Un ciclo Shitsuke mensual ejecutable sin conocimiento previo del sistema.
4. Un source of truth unico: `docs/STRUCTURE.md`.
5. Un hook pre-commit `check-root-clutter` que rechaza commits con chatarra en raiz.

---

## Alternativas rechazadas

### Alternativa A: Estructura por equipo (backend-team/, frontend-team/, db-team/)

**Rechazada porque**: rompe el principio de cohesion funcional. Un fichero de migracion SQL y el worker Python que lo aplica son de distintos "equipos" pero del mismo dominio funcional. La busqueda por dominio es mas natural que la busqueda por equipo.

### Alternativa B: Estructura flat (todo en raiz con prefijos)

**Rechazada porque**: con 654 migraciones, 40 ADRs, 27 workers, 88 configs de cajas y 160 paginas frontend, una estructura flat es inmanejable. La profundidad de nivel 2 es el equilibrio optimo.

### Alternativa C: Estructura orientada a microservicios (un repo por servicio)

**Rechazada porque**: ADR-002 ya decidio el monorepo como estrategia definitiva. Revertirlo implicaria un Big Bang equivalente al de 2026-05-18 con riesgo alto y beneficio incierto. El enjambre Hub-Cajas se gestiona por configuracion, no por repos separados.

### Alternativa D: No hacer nada (postponer hasta H3)

**Rechazada porque**: el coste de aplicar 5S crece linealmente con el numero de ficheros. Aplicarlo ahora (654 migraciones, 40 ADRs) es mucho menos costoso que despues del escalado H3 (estimado: x3-x5 ficheros adicionales).

---

## Trade-offs

| Aspecto | Beneficio | Coste / Riesgo |
|---------|-----------|----------------|
| Estructura canonizada | Busqueda < 30s garantizada | Sprint de limpieza necesario para reubicar chatarra actual |
| Append-only en migrations/ | Integridad historica garantizada | Un error en una migracion require nueva migracion correctiva, no edicion |
| ACL en .secrets/ y security/ | Cumplimiento SOC2 CC6.1 | Verificacion manual de icacls en cada sprint de limpieza |
| Ciclo Shitsuke mensual | Degradacion controlada | 30-60 min/mes de overhead operativo |
| Catalan como master de i18n | Coherencia con identidad Grupo Paver | Riesgo de deuda si traducciones es/en/pt se retrasan |
| check-root-clutter hook | Prevencion automatica de chatarra | Friction en commits exploratorios de desarrollo rapido |

---

## Plan de aplicacion — 6 fases 5S

### Fase 1: Seiri (Clasificar) — Sprint inmediato post-ADR-041

Objetivo: identificar todo lo que no pertenece a su lugar actual.

- Ejecutar inventario de raiz: detectar ficheros no canonicos.
- Inventariar `logs/` y catalogar los > 30 dias.
- Inventariar `evidence/` y verificar que todas las carpetas tienen formato de fecha correcto.
- Inventariar `tooling/` y separar ops / ci / visi / deprecated.
- Resultado esperado: lista de ~20-40 ficheros a reubicar.

### Fase 2: Seiton (Ordenar) — Sprint inmediato post-Seiri

Objetivo: mover cada fichero identificado en Seiri a su ubicacion correcta.

- Mover chatarra de raiz a sus carpetas destino.
- Comprimir logs > 30 dias.
- Crear subcarpeta `audits/2026/` si no existe y mover auditorias sin subcarpeta.
- Crear `tooling/ops/`, `tooling/ci/`, `tooling/visi/`, `tooling/deprecated/` y distribuir contenido.
- Verificar que `.secrets/` y `security/` tienen ACLs correctos via `icacls`.
- Registrar cada movimiento en `CHANGELOG.md`.

### Fase 3: Seiso (Limpiar) — Sprint inmediato post-Seiton

Objetivo: eliminar artefactos transitorios sin valor historico.

- Purgar `.txt` de diagnostico en `logs/` con edad > 90 dias (previa aprobacion Director).
- Verificar que `database/backups/` no supera 50 GB; purgar backups > 90 dias conservando ultimo semanal.
- Eliminar carpetas vacias.
- Resultado: reduccion estimada 2-5 GB en `logs/` y `database/backups/`.

### Fase 4: Seiketsu (Estandarizar) — Este ADR y STRUCTURE.md

Objetivo: documentar el estado limpio como norma permanente.

- `docs/STRUCTURE.md` publicado (ya creado en esta sesion).
- `docs/runbooks/5s-mantenimiento-mensual.md` publicado (ya creado en esta sesion).
- Hook `check-root-clutter` implementado en `.pre-commit-config.yaml`.
- `.editorconfig` actualizado con las normas de encoding PowerShell.
- Anuncio al equipo (cuando haya equipo): el arbol canonico es obligatorio.

### Fase 5: Shitsuke (Mantener) — Ciclo mensual permanente

Objetivo: mantener el estado 5S sin regresion.

- Ejecutar `docs/runbooks/5s-mantenimiento-mensual.md` el primer lunes de cada mes.
- Responsable: Director o Agente Claude Code designado.
- Resultado de cada ciclo: entrada en `CHANGELOG.md` + actualizacion de `docs/STRUCTURE.md` si la realidad ha cambiado.

### Fase 6: Auditoria 5S anual — Diciembre de cada año

Objetivo: verificar que el sistema sigue siendo 5S-compliant tras 12 meses de evolucion.

- Comparar arbol real vs `docs/STRUCTURE.md`.
- Revisar si nuevas carpetas han aparecido sin ADR que las justifique.
- Evaluar si el decision tree de busqueda < 30s sigue siendo valido.
- Emitir informe en `audits/YYYY/YYYY-12-XX-auditoria-5s-anual.md`.
- Si hay divergencias sustanciales: nuevo ADR de actualizacion estructural.

---

## Consecuencias

### Positivas

- Cualquier operador (humano o IA) puede orientarse en el monorepo en < 30 segundos.
- La deuda de organizacion acumulada en el sprint intensivo 2026-03 a 2026-05 queda saldada.
- El monorepo esta preparado para incorporar nuevos operarios sin confusion.
- La estructura escala sin ambiguedad al enjambre H3 (88+ cajas, estimado x3-x5 ficheros).
- Cumplimiento IATF 16949 §7.5, SOC2 CC6.1 reforzado por documentacion formal.

### Negativas / Riesgos gestionados

- El sprint de limpieza (Fases 1-3) requiere ~ 2-4 horas de trabajo no funcional.
- El hook `check-root-clutter` puede generar friction en sesiones de desarrollo exploratorio rapido: mitigacion mediante variable de entorno `SKIP_ROOT_CHECK=1` solo para ramas de experimento.
- La politica append-only de `database/migrations/` ya estaba en practica de facto; formalizarla no cambia nada operativo.

---

## Referencias

- `docs/STRUCTURE.md` — Arbol target y politicas (creado en esta sesion)
- `docs/runbooks/5s-mantenimiento-mensual.md` — Ciclo Shitsuke (creado en esta sesion)
- `ADR-002` — Monorepo PaverOS (Big Bang 2026-05-18)
- `ADR-013` — Portabilidad: todo en PaverOS
- `ADR-037` — BD Perfecta Consolidacion 2026-05-31
- `CONSTITUCION_PAVEROS_OPERATIVA.md` — PGO (Principio de Generosidad Operativa)

---

*ADR-041 — Concilio 5S — PaverOS 2026-06-01 — 8/8 votos APROBADO*
