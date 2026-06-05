---
name: feedback-secrets-solo-director
description: "Director 2026-06-01 PERMANENTE - F:/PaverOS/.secrets/ ACL Director-only. Sin SYSTEM, sin Administradores. Recovery via takeown si emergencia."
metadata: 
  node_type: memory
  type: feedback
  originSessionId: 2fadb703-9d1e-4c3d-84bd-bafcd22c1841
---

# F:/PaverOS/.secrets/ - ACL Director-only (Director 2026-06-01 PERMANENTE)

**Regla**: la carpeta `F:\PaverOS\.secrets\` (y todo lo que contenga: cert TDE, claves cosign, JWT secrets futuros, vault local) tiene **una sola identidad con acceso**: `DOMINIO\xfontcuberta`.

NO:
- `NT AUTHORITY\SYSTEM`
- `BUILTIN\Administradores`
- `NT AUTHORITY\Authenticated Users`
- ni heredada del padre

Sola entrada: el Director, `FullControl`, recursivo `(OI)(CI)F`.

**Why** (Director 2026-06-01): tras mover el cert TDE a `.secrets/tde/` con ACL Director + SYSTEM + Administradores, el Director respondio textualmente "Solo tiene que haber un unico usuario, que soy yo". Decision soberana: cero superficie de exposicion. Ningun proceso runtime accede a estos archivos:

- SQL Server NO los lee (los cert TDE estan en `master` BD encryptadas por Master Key; los .cer/.pvk en disco son backups exportados solo para disaster recovery).
- Tareas Scheduled de SYSTEM NO acceden a `.secrets/` (watchdog, backups, jobs leen otros paths).
- Los procesos NSSM corren con StartName configurable - ninguno necesita .secrets/ runtime.

Por tanto SYSTEM y Administradores son superficie innecesaria. Quitar.

**How to apply**:

1. **Script de lockdown** (requiere Admin):
   ```
   F:\PaverOS\GrupoPaver\core\infrastructure\windows-service\LOCKDOWN_SECRETS_DIRECTOR_ONLY.ps1
   ```
   Usa `icacls /inheritance:r /grant:r "DOMINIO\xfontcuberta:(OI)(CI)F"` que sobrescribe ACL y elimina herencia.

2. **Verificacion post**:
   ```powershell
   (Get-Acl 'F:\PaverOS\.secrets').Access | Select IdentityReference, FileSystemRights
   ```
   Debe mostrar SOLO `DOMINIO\xfontcuberta - FullControl`.

3. **NO restaurar SYSTEM** "porque hace falta para algo": Si algun proceso runtime
   futuro necesita acceso a un secret, mejor mover ese secret fuera de .secrets/
   a una ubicacion con politica adecuada (p.ej. SecretStore del usuario service).
   `.secrets/` queda exclusivamente para credenciales operadas por el Director.

4. **Recovery scenario** (Director incapacitado o se pierde el dominio):
   ```powershell
   # Como Administrador local:
   takeown /F F:\PaverOS\.secrets /R /D Y
   icacls F:\PaverOS\.secrets /grant Administradores:F /T
   ```
   Esto es un break-glass documentado. Quien lo ejecute deja huella en Event Log.

5. **NO commitear archivos de .secrets/ a git**: `.gitignore` debe excluir `.secrets/` (verificar).

6. **Backup independiente**: los certs en `.secrets/tde/` deben copiarse a Iron Mountain
   o vault offline del Director periodicamente (norma ADR-031 cert distribution sneakernet).

**Histórico aplicaciones de esta regla**:
- 2026-06-01: cert TDE (`PaverBD_Backup_Cert_2026.{cer,pvk}`) movido a `.secrets/tde/` con ACL Director-only via Sprint 5S BLOQUE A.2.

Ver tambien:
- [[feedback-claude-code-sin-admin-separation-of-duties]] - Claude no Admin
- [[feedback-nunca-borrar-mover-a-obsoleto]] - cero perdida historica
- ADR-031 TDE/Backup cert distribution sneakernet
- ADR-041 Concilio 5S
