# Politica de Codigos PAV-N/F/S — Recambios

## Proposito

Definir las reglas de asignacion de codigos internos Paver para referencias
de recambios y componentes de troquel.

## Tipos de codigo (V609)

### PAV-N — Normalizado

Componentes de catalogo estandar de fabricantes reconocidos:
- Meusburger, Hasco, Fibro, Dadco, Misumi, Wilson Tool
- Codigo: PAV-N-NNNNNN (contador atomico, 6 digitos, cero-rellenado)
- Ejemplo: PAV-N-000042

### PAV-F — Fabricado

Componentes fabricados internamente por Paver o subcontratados segun plano propio:
- Geometria propia Paver, no disponible en catalogo estandar
- Codigo: PAV-F-NNNNNN
- Requiere plano DWG aprobado en BD (`engineering.die_component_attachments`)

### PAV-S — Servicio / Subconjunto

Servicios de mecanizado, tratamiento termico, recubrimiento o subconjuntos:
- No son piezas individuales, son operaciones o conjuntos
- Codigo: PAV-S-NNNNNN

## Regla de unicidad

Un codigo PAV es UNICO en todo el Grupo Paver (Paver + Relem + Fontime).
La tabla `master.normalized_components` tiene constraint UNIQUE en `paver_internal_code`.
El contador es atomico con UPDLOCK (SP dedicado, V609) — sin gaps, sin duplicados.

## Cuando usar que prefijo

```
Es pieza de catalogo comercial? --> PAV-N
    |
    NO
    v
Lo fabrica Paver con su propio plano? --> PAV-F
    |
    NO (es servicio, tratamiento, subconjunto)
    v
PAV-S
```

## Referencia BD

```sql
-- Generar nuevo codigo PAV-N (uso exclusivo del SP)
EXEC master.sp_generate_paver_code @prefix = 'N', @new_code OUTPUT;

-- Nunca insertar manualmente en la secuencia
```

## Retencion

Los codigos PAV son permanentes. Una referencia dada de baja se marca
`is_active = 0` (ADR-005 soft-delete), el codigo no se reutiliza.

## Referencias

- project_paveros_paver_internal_code_v609.md
- V609 migracion BD
- ADR-005 soft-delete
