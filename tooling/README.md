# PaverOS — Tooling

Scripts CLI para tareas de desarrollo, mantenimiento y diagnóstico. Son herramientas auxiliares, no parte del sistema productivo.

## Qué entra aquí

- Generadores de código (scaffolding de nuevos endpoints, schemas, componentes)
- Linters y formatters personalizados
- Migradores de datos one-off (ej. extractor anonimizado de `PaverBD_legacy.GCT_*`)
- Diagnósticos: comprobaciones de salud rápidas, exporte de métricas, etc.
- Scripts de productividad para el equipo

## Qué NO entra aquí

- Pipelines de despliegue → `database/tools/` (BD) o `infrastructure/` (sistema)
- Migraciones de BD → `database/migrations/`
- Tests → carpeta `tests/` de cada subproyecto

## Principios

1. **Idempotencia**. Cada script puede ejecutarse N veces con el mismo resultado.
2. **Sin efectos sobre PROD por defecto**. Cualquier script destructivo requiere flag explícito (`--apply` / `--commit`); por defecto es modo `--dry-run` que solo reporta.
3. **Documentación inline obligatoria**. Cada script empieza con docstring explicando qué hace, parámetros, ejemplos.
4. **Salida en texto plano legible**, no JSON críptico (salvo si se pide explícitamente).
