# Normas de obligado cumplimiento - PaverOS

**Esta carpeta es la fuente unica de verdad (SSoT) de las normas constitucionales del sistema.**

Todo operador (humano o IA, Director, Sonnet, futuro operario) **debe** leer y cumplir las normas aqui colgadas antes de operar sobre PaverOS.

## Convencion

- Las normas vienen del **Director** (Xavier Fontcuberta).
- Cada norma vive en un solo archivo `.md` (DRY constitucional).
- Cada norma se clasifica en una de las 6 carpetas (ver indice abajo).
- Cada archivo tiene cabecera estandar: que regla / por que / como aplicar / excepciones / referencias.
- Versionado via `.git` (cambios trazables).

## Indice

| Carpeta | Contenido |
|---|---|
| `00-Forma-de-Trabajar/` | Metodologia. 10 opciones, perfeccion primero, verificar todo, valorar 18 dimensiones, team Opus/Sonnet/Haiku, etc. |
| `01-Filesystem-y-Datos/` | Estructura filesystem y BD. Nunca borrar, DRY, ASCII puro PowerShell, protocolo barrido antes de proponer tabla |
| `02-Sistema-PaverOS/` | Modos del sistema y arquitectura. SYSTEM_MODE NORMAL definitivo, enjambre mesh, IA TIER 0+1, serve produccion Nginx+NSSM |
| `03-Comunicacion-Director/` | Como comunicar con el Director. Preguntas SI/NO, no acumular abiertas, no parar sin orden, NO usar F12 |
| `04-Seguridad-Compliance/` | Seguridad SOC2/GDPR/IATF. Claude sin Admin, .secrets/ Director only, Zero-Typing, is_demo_data filter, leer memoria antes de cada operacion |
| `99-Decretos-Constitucionales/` | Lo que dicta el Director directamente. Constitucion PaverOS operativa, decretos puntuales |

## Como anadir una norma nueva

1. El Director redacta o dicta la norma.
2. Se clasifica en una de las 6 carpetas (la mas adecuada). Si ninguna encaja, `99-Decretos-Constitucionales/`.
3. Nombre archivo: `<slug-de-la-norma>.md` (ASCII puro, kebab-case).
4. Contenido minimo: que regla / por que / como aplicar / excepciones / referencias a otras normas.
5. Commit con mensaje `norma: <slug>`.

## Cumplimiento

- **Antes de cada operacion no trivial**: el operador (humano o IA) repasa las normas relevantes al dominio.
- **Si una norma contradice una memoria previa**: la norma de esta carpeta gana (es SSoT).
- **Si una norma esta obsoleta o necesita actualizarse**: el Director la modifica o la marca `[OBSOLETA]` en la cabecera.

## Sincronizacion con memoria Claude

Las memorias de Claude (`~/.claude/projects/.../memory/feedback_*.md`) son **una copia local** de estas normas para uso interno de la IA. La fuente unica de verdad sigue siendo esta carpeta.

Cuando el Director añade una norma aqui, Claude sincroniza su memoria. Cuando Claude crea una memoria sobre una directiva del Director, la cuelga aqui tambien (o pregunta al Director donde colgarla).

## Memorias pre-cargadas (2026-06-01)

49 normas constitucionales ya en memoria del Director copiadas a esta carpeta tras su creacion. Ver siguiente seccion.

## Referencias

- `F:\PaverOS\GrupoPaver\docs\biblias\CONSTITUCION_PAVEROS_OPERATIVA.md` - Constitucion completa (PGO + 4 Leyes Supremas + 3 Universos + 5 Niveles + 10 Decretos + 16 mecanismos Cupula + 41 Cajas + 42 Motores).
- `F:\PaverOS\GrupoPaver\docs\STRUCTURE.md` - Estructura monorepo.
- `F:\PaverOS\GrupoPaver\docs\adr\` - Architecture Decision Records.
