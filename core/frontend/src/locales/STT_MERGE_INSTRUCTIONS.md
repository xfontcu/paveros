# STT i18n Keys — Merge Instructions

**Patch**: `stt_keys_patch.json` (V710 speech.heard_audio, 108 strings, 4 idiomas)
**Autor**: Opus 2026-06-03 — preparado por Sonnet XX (UI STT)
**Status**: PENDIENTE merge — Director ejecutara tras backend RECOVERY

---

## TL;DR — comando rápido

Una sola linea PowerShell (Director, tras recovery):

```powershell
F:\PaverOS\GrupoPaver\core\frontend\src\locales\merge_stt_keys.ps1
```

(El script no existe todavia — sigue la opcion B si prefieres no crearlo y
ejecutar directamente Python).

---

## Opcion A — Python helper (recomendada)

Crear `F:\PaverOS\GrupoPaver\core\frontend\src\locales\merge_stt_keys.py`:

```python
"""
merge_stt_keys.py — merge stt_keys_patch.json en es.json/ca.json/en.json/pt.json
Uso:  python merge_stt_keys.py
Backup automatico .bak antes de tocar.
"""
import json
import shutil
from pathlib import Path

ROOT = Path(__file__).parent
PATCH = ROOT / "stt_keys_patch.json"

with PATCH.open(encoding="utf-8") as f:
    patch = json.load(f)

LANGS = ["es", "ca", "en", "pt"]
for lang in LANGS:
    target = ROOT / f"{lang}.json"
    if not target.exists():
        print(f"[SKIP] {target.name} no existe")
        continue
    if lang not in patch:
        print(f"[SKIP] patch sin clave '{lang}'")
        continue

    # Backup
    bak = target.with_suffix(f".json.bak_stt_{Path(__file__).stem}")
    shutil.copy2(target, bak)

    with target.open(encoding="utf-8") as f:
        current = json.load(f)

    # Merge: stt namespace (sobreescribe si ya existe)
    current["stt"] = patch[lang]["stt"]

    with target.open("w", encoding="utf-8") as f:
        json.dump(current, f, ensure_ascii=False, indent=2)
        f.write("\n")

    print(f"[OK]   {target.name} <- patch.{lang}.stt (backup {bak.name})")

print("\nMerge completo. Verifica claves via grep:")
print('  grep -l "\\"stt\\":" F:\\PaverOS\\GrupoPaver\\core\\frontend\\src\\locales\\*.json')
```

Ejecutar:

```powershell
cd F:\PaverOS\GrupoPaver\core\frontend\src\locales
python merge_stt_keys.py
```

---

## Opcion B — PowerShell one-liner (sin script Python)

```powershell
cd F:\PaverOS\GrupoPaver\core\frontend\src\locales
$patch = Get-Content stt_keys_patch.json -Raw -Encoding UTF8 | ConvertFrom-Json
foreach ($lang in @('es','ca','en','pt')) {
    $file = "$lang.json"
    if (-not (Test-Path $file)) { Write-Host "SKIP $file"; continue }
    if (-not $patch.$lang) { Write-Host "SKIP patch.$lang"; continue }
    Copy-Item $file "$file.bak_stt"
    $current = Get-Content $file -Raw -Encoding UTF8 | ConvertFrom-Json
    $current | Add-Member -Force -NotePropertyName 'stt' -NotePropertyValue $patch.$lang.stt
    $current | ConvertTo-Json -Depth 50 | Set-Content $file -Encoding UTF8
    Write-Host "OK $file"
}
```

Nota: `ConvertTo-Json -Depth 50` puede reformatear el archivo (perder
ordering original). Si te molesta, usa Opcion A (Python preserva mejor).

---

## Verificacion post-merge

```powershell
# Comprobar que la key stt existe en los 4 idiomas
Select-String -Path .\*.json -Pattern '"stt": \{' | Where-Object { $_.Path -notmatch 'patch|bak' }

# Comprobar parsing JSON valido
foreach ($f in 'es.json','ca.json','en.json','pt.json') {
    Get-Content $f -Raw | ConvertFrom-Json | Out-Null
    Write-Host "$f OK"
}
```

Y desde el frontend:

```powershell
cd F:\PaverOS\GrupoPaver\core\frontend
pnpm build  # debe pasar sin errores
```

---

## Rollback

Si algo va mal:

```powershell
cd F:\PaverOS\GrupoPaver\core\frontend\src\locales
foreach ($lang in 'es','ca','en','pt') {
    if (Test-Path "$lang.json.bak_stt") {
        Move-Item "$lang.json.bak_stt" "$lang.json" -Force
        Write-Host "restored $lang.json"
    }
}
```

---

## Keys finales accesibles

Tras merge, el frontend STT podra usar (108 strings total = 27 keys x 4 idiomas):

- `t('stt.title')`, `t('stt.subtitle')`
- `t('stt.upload.title')`, `t('stt.upload.drop_hint')`, `t('stt.upload.supported_formats')`, `t('stt.upload.button')`, `t('stt.upload.uploading')`, `t('stt.upload.queued')`
- `t('stt.list.title')`, `t('stt.list.filter_status')`, `t('stt.list.filter_all')`, `t('stt.list.empty')`, `t('stt.list.loading')`
- `t('stt.status.PENDING')` ... `t('stt.status.DELETED')` (6 estados)
- `t('stt.detail.title')`, `t('stt.detail.transcript')`, `t('stt.detail.confidence')`, `t('stt.detail.language')`, `t('stt.detail.duration')`, `t('stt.detail.recorded_at')`, `t('stt.detail.smart_code')`, `t('stt.detail.back')`, `t('stt.detail.delete')`, `t('stt.detail.confirm_delete')`
- `t('stt.errors.upload_failed')`, `t('stt.errors.file_too_large')`, `t('stt.errors.invalid_format')`, `t('stt.errors.model_unavailable')`, `t('stt.errors.not_found')`
