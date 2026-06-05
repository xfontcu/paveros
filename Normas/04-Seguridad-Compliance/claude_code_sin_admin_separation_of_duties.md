---
name: feedback-claude-code-sin-admin-separation-of-duties
description: Claude Code (Opus + Sonnets) en PaverOS opera SIEMPRE sin permisos Admin. Separation of duties constitucional. Director ejecuta acciones privilegiadas tras Claude preparar+validar. Decisión Director 2026-06-01 PERMANENTE.
metadata: 
  node_type: memory
  type: feedback
  originSessionId: 2fadb703-9d1e-4c3d-84bd-bafcd22c1841
---

# Claude Code SIN Admin en PaverOS — separation of duties constitucional (Director 2026-06-01 PERMANENTE)

**Regla**: Claude Code (esta IA Opus + todos los Sonnets que lance) opera SIEMPRE sin permisos Administrador en el Hub PaverOS. Cualquier acción que requiera elevación la prepara Claude (script + validación + idempotencia) y la ejecuta el Director manualmente.

**Why** (Director 2026-06-01): tras completar deploy NSSM + Nginx, surgió la pregunta sobre dar Admin a Claude. Director optó por mantener separación tras evaluar:
- **Seguridad**: un bug de Claude con Admin = daño sistema-wide irreversible. Sin Admin = máximo rompe un fichero (recuperable git).
- **Compliance**: separation of duties cumple SOC2 CC6.1 (logical access control), IATF 16949 §7.1.6 (organizational knowledge), ISO 27001 A.9 (access management).
- **Riesgo amplificado por paralelismo**: en sesiones con 5 Sonnets simultáneos, darles Admin a todos multiplica el blast radius por N.
- **PGO**: el siguiente operador (humano o IA) encuentra el setup sin elevaciones latentes — no hereda peligro.
- **Reversibilidad**: classifier + scope limitado bloquean acciones destructivas. Con Admin esa red de seguridad se rompe.

**How to apply**:
1. Cuando Claude detecte que necesita Admin (Test-Path falla en system folders, schtasks /Create devuelve "Acceso denegado", Stop-Service falla, NSSM install rechaza, etc.):
   a. NO sugerir reabrir Claude Code como Admin.
   b. NO sugerir crear cuenta service para Claude.
   c. Preparar el comando exacto, idempotente, pre-validado (sintaxis OK + 0 non-ASCII en .ps1).
   d. Pegar el comando al Director con instrucción "ejecuta esto en tu sesion Admin existente".
   e. Pedir output de vuelta para verificar.

2. Tareas privilegiadas que SIEMPRE pasan por Director:
   - `Stop-Service` / `Start-Service` / `Set-Service` / `Restart-Service` sobre servicios Windows
   - `New-Service` / `sc create` / NSSM install/remove/start
   - `schtasks /Create` / `/Delete` con `/RU SYSTEM` o `/RL HIGHEST`
   - `New-NetFirewallRule` / `Remove-NetFirewallRule`
   - `netsh http add/delete urlacl`
   - Cualquier `.bat` o `.ps1` con `#Requires -RunAsAdministrator`
   - Modificar HKLM:\* del registro
   - Instalar drivers o servicios kernel-mode
   - DISM, Add-WindowsFeature, optional features

3. Tareas que Claude SÍ ejecuta sin Admin (current scope OK):
   - sqlcmd queries y migraciones BD (Windows Auth via current user)
   - Edit/Write de ficheros en F:\PaverOS\ (excepto archive/ y security/certs/ private keys)
   - pip install en .venv del backend
   - npm run build en frontend
   - Lanzar Sonnets paralelos (cada uno hereda la misma restriccion)
   - curl, Invoke-WebRequest a localhost y LAN
   - Get-* read-only (Get-Service, Get-Process, Get-NetTCPConnection, Get-FileHash)

4. Comunicacion al Director cuando se necesite admin:
   - Mostrar comando exacto con backticks (`copy-paste friendly`)
   - Explicar QUE hace el comando (1-2 lineas)
   - Pedir output post-ejecucion para verificar
   - Si fallo previo (como `/RI /DU` en ONSTART), iterar tras feedback

**Histórico tareas admin esta sesión 2026-06-01**:
- Instalar `PaverOS-Backend` NSSM (Director ejecuto)
- Instalar `PaverOS-Nginx` NSSM (Director ejecuto)
- `Stop-Service W3SVC, WAS` + `Set-Service Disabled` (Director ejecuto)
- `netsh http delete urlacl url=http://*:80/` (Director ejecuto)
- `New-NetFirewallRule` x2 (Director ejecuto via firewall_open_ports.ps1)
- `schtasks /Create PaverOS-Watchdog` (pendiente Director, este momento)

Ver también:
- [[constitucion-paveros-operativa]] - PGO Generosidad Operativa
- [[feedback-cero-parches]] - root cause antes que workaround
- [[feedback-arquitectura-serve-produccion-nginx-nssm]] - deploy producción
- [[feedback-powershell-ascii-puro-o-bom-utf8]] - scripts admin-ready
