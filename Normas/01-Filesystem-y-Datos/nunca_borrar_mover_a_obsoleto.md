---
name: feedback-nunca-borrar-mover-a-obsoleto
description: "Director 2026-06-01 PERMANENTE - NUNCA borrar archivos en PaverOS. Todo lo que sobre se mueve a obsoleto/YYYY-MM-DD-evento/from-X/. Recuperable, trazable, append-only."
metadata: 
  node_type: memory
  type: feedback
  originSessionId: 2fadb703-9d1e-4c3d-84bd-bafcd22c1841
---

# NUNCA borrar - mover a obsoleto/ (Director 2026-06-01 PERMANENTE)

**Regla**: en PaverOS NUNCA se borran archivos. Lo que sobre, se chatarra o se obsoletice, se mueve a `F:\PaverOS\obsoleto\YYYY-MM-DD-evento\from-X\` manteniendo path origen reconstruible.

**Why** (Director 2026-06-01): tras la auditoria 5S, Claude propuso borrar 14 GB en lotes (chatarra root + logs sesion + archive exploratorias + backups BD sueltos + migraciones no canonicas). Director respondio textualmente: "no se borra nada, muevelo a una carpeta de obsoleto".

Decision constitucional: cero perdida historica. Cualquier archivo puede ser util para una auditoria forense futura, un Concilio retrospectivo, una restauracion de hito. La generosidad operativa (PGO) exige preservar el contexto.

**How to apply**:

1. **Estructura obligatoria**:
   ```
   F:\PaverOS\obsoleto\
   ├── README.md              <- politica + indice por fecha
   ├── 2026-06-01-sprint-5s\  <- evento con fecha + descripcion
   │   ├── README.md          <- razon del movimiento + lista archivos
   │   ├── from-root\         <- mantiene path origen reconstruible
   │   ├── from-logs\
   │   ├── from-archive\
   │   ├── from-database-backups\
   │   └── from-database-migrations\
   └── YYYY-MM-DD-otro-evento\
   ```

2. **Convencion path origen**: cada subcarpeta `from-X\` espeja la ruta relativa desde F:\PaverOS\. Ejemplo: `F:\PaverOS\logs\inv_v500.txt` → `F:\PaverOS\obsoleto\2026-06-01-sprint-5s\from-logs\inv_v500.txt`. Restauracion = mover de vuelta.

3. **Cada evento incluye README.md** con:
   - Fecha del movimiento.
   - Quien lo ordeno (Director, sprint X, ADR-Y).
   - Lista de archivos movidos con path origen.
   - Razon (chatarra detectada, archivo huerfano, duplicado, sesion cerrada).
   - Restauracion: comando concreto para volver al estado anterior.

4. **NO comprimir** archivos en obsoleto/ inmediatamente. Solo despues de >180 dias y solo si pesa >1 GB. Comprimir con `.tar.gz` (Unix universal) o `.zip` (Windows nativo).

5. **NO mover** a obsoleto/:
   - Archive canonico read-only: `archive/paverbd-pre-paveros/` (Big Bang ADR-002, fuente unica historica).
   - BD viva: `database/data/*.mdf *.ldf *.ndf` (NO TOCAR jamas).
   - .git, .secrets/, security/ (datos sensibles - manejo separado).
   - Codigo aplicacion en uso (backend/, frontend/, services/).

6. **Si se identifica archivo obsoleto en obsoleto/** (mete-obsoleto > 1 ano sin consulta): se mueve a `obsoleto/archive-comprimido/YYYY-Q.zip` agrupado por trimestre.

7. **Pre-commit hook futuro**: validar que ningun PR borre archivos via `git status --porcelain | grep '^ D'` debe ser cero (excepto refactor especifico autorizado por Director).

**Excepciones explicitas autorizadas**:
- Archivos generados (dist/, node_modules/, __pycache__/, .pytest_cache/, *.pyc) pueden borrarse libremente.
- Logs de servicio con rotacion automatica via NSSM/Nginx.
- BD inmemoria/temporal (tempdb, sesion).
- Builds intermedios.

**Comando estandar para mover**:
```powershell
$src = 'F:\PaverOS\<path-origen>'
$evento = '2026-06-01-sprint-5s'
$rel = $src -replace [regex]::Escape('F:\PaverOS\'), ''
$rel = $rel -replace '^([^\\]+)', 'from-$1'
$dst = "F:\PaverOS\obsoleto\$evento\$rel"
$dstDir = Split-Path $dst -Parent
if (-not (Test-Path $dstDir)) { New-Item -ItemType Directory -Path $dstDir -Force | Out-Null }
Move-Item $src $dst
```

**Histórico aplicaciones de esta regla**:
- 2026-06-01: sprint 5S+megaBD. Movidos a `obsoleto/2026-06-01-sprint-5s/` archivos chatarra root + logs sesion + archive exploratorias + backups BD sueltos + migraciones no canonicas. Total: ~9.7 GB preservados.

Ver tambien:
- [[constitucion-paveros-operativa]] - PGO Generosidad Operativa
- [[feedback-cero-parches]] - solucion de raiz, no destruccion
- [[feedback-claude-code-sin-admin-separation-of-duties]] - acciones destructivas necesitan Director
