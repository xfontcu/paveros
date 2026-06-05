---
name: paveros-equivale-paverbd-constitutional
description: "NORMA CONSTITUCIONAL (revisada 2026-05-19): PaverOS ≡ PaverBD. El Big Bang ADR-002 fue rename de carpetas + reorganización de gobierno, NO una BD nueva. Deroga el principio 'BD desde cero' del 2026-05-16."
metadata: 
  node_type: memory
  type: feedback
  severity: constitutional
  supersedes: 2026-05-16 "PaverOS = NUEVA BD desde cero"
  originSessionId: c847b650-ff5a-412b-b1e4-c1f85a57355b
---

# ⚠️ NORMA CONSTITUCIONAL — PaverOS ≡ PaverBD (revisión 2026-05-19)

## Decisión Director 2026-05-19

Tras análisis del estado real de la BD (sesión 2026-05-19), el Director eligió la opción **"PaverOS ≡ PaverBD: aceptar la equivalencia y actualizar gobierno"** frente a las alternativas (crear BD nueva, o backfill V001-V008).

> Pregunta: "¿Renombrar oficialmente: aceptar que PaverOS ≡ PaverBD y actualizar memorias/CLAUDE.md?" → **SÍ (opción 2)**

## Regla absoluta (nueva)

**`PaverOS` = `PaverBD` con nombre nuevo y gobierno reorganizado**:

- **BD SQL Server**: sigue siendo `PaverBD` en `PAVER-TEC-6`. **NO se renombrará el catálogo SQL.**
- **Carpetas proyecto**: `F:/PaverOS/` es la única carpeta activa. `F:/PaverBD/` quedó como legacy read-only el 2026-05-18.
- **Gobierno**: el nombre "PaverOS" representa el conjunto BD + carpetas + ADRs + Biblias + corpus IA que conforman el sistema. La BD es un componente, no el todo.

## Por qué se cambió

Análisis 2026-05-19 mostró que tras 9 días de declaración "PaverOS = BD desde cero":

- 0 tablas creadas en BD nueva separada (no existe BD `PaverOS` en SQL Server)
- 8 migraciones V001-V008 PaverOS-Fase1-Recambios fueron **aditivas sobre PaverBD** (master.*, engineering.*, maintenance.*)
- Las V001-V008 ni siquiera quedaron registradas en `dbo.migration_history` (última V380, 2026-05-13)
- Big Bang ADR-002 (2026-05-18) fue **rename de carpetas**, no rename de BD
- Mantener el principio "BD desde cero" activo significaría seguir violándolo cada sprint

**Lección**: el principio nació de "PaverBD tiene grietas estructurales graves" (Concilio 45, Feb 2026), pero la solución elegida en la práctica fue **arreglar las grietas in-place vía migraciones aditivas + invariantes**, no reconstruir. 60/60 invariantes en verde a 2026-05-15 valida la viabilidad del enfoque aditivo.

## Cómo aplicar

### Reglas operativas (nuevas)

1. **"PaverBD" y "PaverOS" son sinónimos operativos**. Usar "PaverOS" en documentación nueva, "PaverBD" cuando se refiera al nombre técnico del catálogo SQL.
2. **Todas las migraciones nuevas → `PaverBD` (catálogo) bajo `F:/PaverOS/database/migrations/`**. Sin BD secundaria.
3. **Las V001-V008 paveros existentes son válidas pese a no estar en migration_history**. No backfill (decisión Director).
4. **Numeración de migraciones**: respetar el sistema unificado. Próxima migración después de V380 va con V381+ o como Vxxx_paveros_*. Decidir convención cuando toque.
5. **Lecciones PaverBD pasado**: siguen aplicando. Las 7 grietas Análisis Destructivo Feb 2026 se resuelven con migraciones nuevas, no con BD nueva.

### Marco mental correcto

```
F:/PaverOS/  ← carpeta activa (post Big Bang 2026-05-18)
    ├── database/migrations/   → aplicar contra PaverBD
    ├── backend/               → conecta a PaverBD
    ├── frontend/              → consume backend que conecta a PaverBD
    └── docs/                  → gobierno + ADRs + Biblias

SQL Server PAVER-TEC-6:
    PaverBD            ← BD viva, única operativa
    PaverBD_legacy     ← histórica
    PaverBD_STAGING    ← clon staging
    PaverBD_Monitoring ← observabilidad
```

## Deudas de gobierno abiertas (a cerrar)

1. **`F:/PaverOS/CLAUDE.md` cabecera aún dice "PaverBD - Proyecto Principal"** → actualizar a PaverOS
2. **V001-V008 paveros sin trazabilidad en migration_history** → Director decidió NO backfill, pero queda como deuda documentada
3. **CLAUDE.md cita 189 tablas / 538 / 32 schemas** → realidad: 827 tablas / 56 schemas (2026-05-19) — actualizar cifras

## Implicaciones para memorias y artefactos

- **Deroga**: la versión anterior de esta memoria (2026-05-16 "PaverOS = NUEVA BD desde cero")
- **No invalida**: [[feedback-perfection-paveros]] (perfección 50 años sigue), [[feedback-ia-ubicua-aprendiendo]], [[normas-oro-paveros]], [[feedback-zero-typing-constitutional]] — todos siguen vigentes pero referidos a PaverOS ≡ PaverBD
- **Reformula**: [[feedback-claude-es-ia-local-interim]] — el corpus bootstrap entrena IA para PaverOS, que en la práctica es la BD operativa actual

## Acción inmediata para futuras sesiones

Antes de cualquier propuesta arquitectónica:

1. ✅ Aplicar migración aditiva contra `PaverBD` (catálogo SQL)
2. ✅ Documentar en `F:/PaverOS/...` (carpeta activa)
3. ✅ Respetar Biblias V26/V27 + MDCT + invariantes existentes
4. ✅ Considerar 7 grietas Concilio Feb 2026 (resolver in-place si la migración las toca)
5. ❌ NO proponer "BD nueva" o "schema 'paveros' separado"

Ver también [[session-2026-05-19-paveros-equiv-paverbd]] (sesión de la decisión), [[session-2026-05-18-big-bang-adr002]] (rename de carpetas), [[project-paverbd-estado-real]].
