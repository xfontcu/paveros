# paverbd-pre-paveros — Snapshot pre-Big-Bang ADR-002

## Qué es este directorio

Este directorio es el archivo de reversibilidad del **Big Bang ADR-002**
(`ADR-002-monorepo-paveros.md`), que migra la estructura de código fuente de
`F:/PaverBD/production/` a la estructura canónica de PaverOS (`F:/PaverOS/`).

Contiene únicamente metadatos de integridad (no copias de archivos): el
manifiesto SHA-256 de todos los archivos de código fuente tal como existían en
`F:/PaverBD/production/` **antes** de la migración.

## Fecha del Big Bang

**2026-05-18** — migración autorizada por el Director.

## Archivos en este directorio

| Archivo | Descripción |
|---|---|
| `MANIFEST_SHA256.txt` | SHA-256 de cada archivo de código fuente pre-migración |
| `README.md` | Este documento |

## Cómo verificar integridad post-migración

Una vez completada la migración a `F:/PaverOS/`, para verificar que un archivo
no ha sido alterado ni perdido:

```powershell
# 1. Obtener el hash esperado del manifiesto (ejemplo para un archivo concreto)
$relpath = "backend/app/models/recambios.py"
$expected = (Select-String -Path "F:\PaverOS\archive\paverbd-pre-paveros\MANIFEST_SHA256.txt" `
    -Pattern "  $relpath$").Line.Substring(0,64)

# 2. Calcular hash del archivo migrado (ajustar ruta según estructura PaverOS)
$actual = (Get-FileHash "F:\PaverOS\...\$relpath" -Algorithm SHA256).Hash.ToLower()

# 3. Comparar
if ($expected -eq $actual) { Write-Host "OK" } else { Write-Host "MISMATCH" }
```

Para verificar el lote completo de archivos migrados de forma automatizada,
ejecutar el script de verificación que genera el equipo de infraestructura como
Paso 5 del Big Bang ADR-002.

## Estado de F:/PaverBD/

`F:/PaverBD/` **permanece intacto** y sirve como referencia completa hasta que
se realice el backup frío externo (disco duro externo o NAS). No se elimina
ningún archivo de `F:/PaverBD/` durante el Big Bang.

Una vez confirmado el backup frío externo, el Director autorizará el archivo
definitivo o eliminación de `F:/PaverBD/`.

## Contexto ADR-002

- ADR: `F:/PaverOS/docs/adr/ADR-002-monorepo-paveros.md`
- Big Bang Paso 2 (este manifiesto): generado por agente Sonnet 4.6
- Exclusiones del manifiesto: `node_modules`, `.venv`, `__pycache__`,
  `.pytest_cache`, `.ruff_cache`, `dist`, `.vite`, `.git`, `storage`,
  `backups`, `logs`, `ollama` (blobs binarios de modelos IA, no código fuente),
  y extensiones `.bak`, `.old`, `.log`, `.pyc`, `.lock`
- Nota: `F:/PaverBD/production/ollama/` contiene blobs de modelos Ollama
  (~61 GB en total: 4 blobs de 45 GB, 7.5 GB, 4.5 GB y 4.2 GB). Estos se
  excluyen del manifiesto por ser binarios no-código. El directorio `ollama/`
  permanece intacto en `F:/PaverBD/production/` y deberá gestionarse por
  separado como artefacto de infraestructura IA.
