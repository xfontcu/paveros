---
name: feedback-powershell-ascii-puro-o-bom-utf8
description: "Scripts PowerShell deben ser ASCII puro o BOM UTF-8 — PS5.1 sin BOM lee como Win1252 y corrompe em-dashes, tildes, ñ, box-drawing chars hasta romper el parser. Concilio 2026-06-01."
metadata: 
  node_type: memory
  type: feedback
  originSessionId: 2fadb703-9d1e-4c3d-84bd-bafcd22c1841
---

# Scripts PowerShell — encoding seguro (Concilio 2026-06-01 PERMANENTE)

**Regla**: cualquier `.ps1` que se vaya a ejecutar en el Hub (PowerShell 5.1 default en Windows 11) debe ser:
- **ASCII puro** (sin caracteres > 0x7F), o
- **UTF-8 con BOM** (BOM = `EF BB BF` en bytes 0-2).

**Why**: el 2026-06-01 el Director ejecutó `DEPLOY_ALL_ADMIN.ps1` como Admin y el parser PowerShell 5.1 reventó con:
```
PASO {0} â€" {1}
Token '{' inesperado en la expresión o la instrucción.
```
El em-dash `—` (U+2014) que el Sonnet Concilio había puesto se guardó como UTF-8 sin BOM (3 bytes `E2 80 94`) y PS5.1 lo interpretó como Win1252 (`â€"`), rompiendo la sintaxis. Mismo problema con tildes (`á`, `é`, `í`, `ó`, `ú`, `ñ`) y box-drawing (`─`, `│`, `═`).

PowerShell 7 (`pwsh.exe`) sí lee UTF-8 sin BOM correctamente, pero PaverOS opera en PS 5.1 estándar Windows.

**How to apply**:
1. Cuando escribas un script `.ps1` nuevo (humano o Sonnet), usa SOLO ASCII puro:
   - Em-dash `—` → guión `-`
   - Comillas curvas `"` `"` → comillas rectas `"`
   - `á é í ó ú` → `a e i o u` (sin acento)
   - `ñ` → `n` o `ny`
   - Box-drawing `─ │ ═` → `- |`
2. Si necesitas caracteres especiales por usabilidad, guarda explícitamente con BOM UTF-8: `[System.IO.File]::WriteAllText($path, $content, [System.Text.UTF8Encoding]::new($true))`.
3. **Validación obligatoria post-edit**: tras cualquier modificación de `.ps1` que se ejecute en producción/deploy:
   ```powershell
   $bytes = [System.IO.File]::ReadAllBytes($path)
   $nonAscii = ($bytes | Where-Object { $_ -gt 127 }).Count
   if ($nonAscii -gt 0) { throw "Script tiene $nonAscii bytes non-ASCII" }
   $err = $null
   [System.Management.Automation.Language.Parser]::ParseFile($path, [ref]$null, [ref]$err) | Out-Null
   if ($err.Count -gt 0) { throw "Sintaxis incorrecta" }
   ```
4. **NO toleres** la excusa "yo lo veo bien en VS Code" — VS Code muestra UTF-8 nativo; el problema es la decodificación en runtime PS5.1.

**Aplica a TODOS los `.ps1` en**:
- `F:/PaverOS/boot.ps1`
- `F:/PaverOS/infrastructure/windows-service/*.ps1`
- `F:/PaverOS/tooling/**/*.ps1`
- `F:/PaverOS/backend/scripts/maintenance/*.ps1`
- Cualquier `.ps1` que se ejecute en Hub.

**No aplica** a `.ps1` en `archive/` (legacy read-only) ni de exploración temporal.

**Histórico bugs ya cerrados por esta norma** (2026-06-01):
- `DEPLOY_ALL_ADMIN.ps1` em-dash en función `Step` línea 30
- `DEPLOY_BD_MIGRATIONS.ps1` em-dash en comentarios + Write-Host
- `firewall_open_ports.ps1` em-dash en header
- `start-watchdog.ps1` em-dash en header + comentario línea 75
- `smoke_lan.ps1` em-dash en header + RESULTADO
- `boot.ps1` em-dash + box-drawing chars en 5 secciones

Ver también:
- [[feedback-arquitectura-serve-produccion-nginx-nssm]] — boot.ps1 v3 PS5.1 compat
- [[feedback-cero-parches]] — solución de raíz (no parchear con dos puntos)
