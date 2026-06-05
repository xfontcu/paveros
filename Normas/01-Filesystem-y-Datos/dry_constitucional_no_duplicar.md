---
name: feedback-dry-constitucional-no-duplicar
description: "Director 2026-06-01 PERMANENTE - en PaverOS NO se duplican ni nombres de carpeta ni contenido. DRY constitucional. Single source of truth en BD y filesystem. Una sola Administracion/, una sola Calidad/, un solo Organigrama/, etc."
metadata: 
  node_type: memory
  type: feedback
  originSessionId: 2fadb703-9d1e-4c3d-84bd-bafcd22c1841
---

# DRY constitucional - cero duplicacion (Director 2026-06-01 PERMANENTE)

**Regla**: en PaverOS no se duplican carpetas ni contenido.

- Una carpeta `Administracion/` en TODO el monorepo (no Paver/Administracion + Relem/Administracion + Fontime/Administracion).
- Una carpeta `Calidad/`, una `Organigrama/`, una `Procesos/`, etc.
- Un proceso definido una sola vez. Si Paver y Relem comparten el mismo proceso, vive en un solo archivo. Si difieren, dos archivos con identificacion clara.
- Aplica a BD igual: no columna repetida en dos tablas con el mismo concepto.

**Why** (Director 2026-06-01): tras crear GrupPaver/<empresa>/<departamento>/<21 bloques>/ Director identifico violacion masiva del principio: cada bloque (00-Organigrama, 01-Procesos, 02-Runbooks, etc.) aparece 13 veces solo en Paver (4 cajas + 9 subcajas) y se replica en Relem y Fontime. Cero coherencia con el principio "no repetimos campos".

Es DRY constitutional + 3NF llevado al sistema completo.

**How to apply**:

1. **Antes de crear carpeta nueva**:
   - Buscar si ya existe ese nombre en cualquier parte del monorepo:
     `Get-ChildItem 'F:\PaverOS' -Recurse -Directory -Filter '<nombre>' -ErrorAction SilentlyContinue`
   - Si existe, NO crear nueva. Usar la existente con scope interno (subcarpeta).

2. **Antes de crear archivo nuevo**:
   - Comprobar contenido con hash:
     `Get-FileHash <archivo-nuevo> -Algorithm SHA256` vs hashes existentes.
   - Si contenido identico, NO duplicar. Usar el existente.
   - Si contenido similar (>80%), evaluar si refactorizar a uno con diferencias minimas.

3. **Estructura recomendada para multi-empresa**:
   ```
   GrupPaver/
   |- empresas/
   |  |- Paver/             (solo metadata de la empresa)
   |  |- Relem/
   |  \- Fontime/
   |- departamentos/        (UNO por concepto, sin duplicar)
   |  |- Administracion/
   |  |  |- procesos/       (lo comun)
   |  |  |- Paver-particular/
   |  |  |- Relem-particular/
   |  |  \- Fontime-particular/
   |  |- Calidad/
   |  |- Ingenieria/
   |  |- Produccion/
   |  \- ...
   \- README.md
   ```
   Las particularidades por empresa viven dentro de cada departamento como subcarpetas identificadas.

4. **Estructura alternativa por dimension** (matriz empresas x bloques):
   ```
   GrupPaver/
   |- empresas/
   |- bloques/
   |  |- 00-Organigrama/
   |  |  |- Paver-Administracion.md
   |  |  |- Paver-Calidad.md
   |  |  |- Relem-Administracion.md
   |  |  \- ...
   |  |- 01-Procesos/
   |  \- ...
   ```

5. **Verificacion automatica via pre-commit hook**:
   - Hook `check-dry-folders`: lista todas las carpetas y detecta duplicados de nombre (excepto rutas estandar como `node_modules/`, `__pycache__/`).
   - Hook `check-dry-files`: hashes SHA256 - si dos archivos tienen identico contenido, fallo.

6. **Excepciones explicitas**:
   - `node_modules/`, `__pycache__/`, `.git/`, `dist/`, archivos generados: no aplica.
   - `README.md` puede existir en muchas carpetas (norma 5S - una README por carpeta).
   - `.gitkeep`, `MANIFEST.yaml`: aplicables en cada caja del enjambre porque cada caja es nodo independiente (esa es excepcion documentada de arquitectura mesh).
   - Carpetas estandar del proyecto (`backend/`, `frontend/`, `database/`, `docs/`, etc.) por convencion monorepo.

**Aplicacion retroactiva al GrupPaver creado 2026-06-01**:
- La estructura `<empresa>/<departamento>/<bloque>/` viola la norma masivamente.
- Decision Director: mover la version actual a `obsoleto/2026-06-01-sprint-5s/from-GrupPaver-v2/` y rehacer con norma DRY.

**Memoria relacionada**:
- [[constitucion-paveros-operativa]] - PGO Generosidad
- [[feedback-protocolo-barrido-obligatorio]] - barrido antes de proponer tabla nueva en BD (mismo principio aplicado a BD)
- [[feedback-nunca-borrar-mover-a-obsoleto]] - version anterior a obsoleto/
- [[feedback-cero-parches]] - solucion de raiz (refactor, no parche)
